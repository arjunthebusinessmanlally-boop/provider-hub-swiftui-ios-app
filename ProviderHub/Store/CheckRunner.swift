import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct CheckOutcome: Equatable, Sendable {
    var passed: Bool
    var message: String
    var rewardDetail: String?
    var response: String?
}

/// Runs an automated check: POSTs the provider's spec to its endpoint and reads
/// `{status, message, reward_detail}` from the reply.
struct CheckRunner: Sendable {
    static let timeout: TimeInterval = 120
    static let maxResponseLength = 4_000

    var transport: HTTP.Transport = HTTP.live(timeout: CheckRunner.timeout)

    /// Returns nil when the check was cancelled.
    func run(_ spec: ProviderSpec, baseURL: String) async -> CheckOutcome? {
        do {
            var request = URLRequest(url: try Self.resolve(endpoint: spec.endpoint, baseURL: baseURL))
            request.httpMethod = "POST"
            request.timeoutInterval = Self.timeout
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.httpBody = try JSONCoding.encoder().encode(spec)

            let (data, response) = try await transport(request)
            guard let http = response as? HTTPURLResponse else {
                return CheckOutcome(passed: false, message: "The endpoint did not return an HTTP response.")
            }
            return Self.read(data, statusCode: http.statusCode)
        } catch {
            if HTTP.isCancellation(error) { return nil }
            return CheckOutcome(passed: false, message: HTTP.describe(error))
        }
    }

    static func read(_ data: Data, statusCode: Int) -> CheckOutcome {
        let body = String(decoding: data, as: UTF8.self)
        let reply = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let message = text(reply?["message"])
        var outcome = CheckOutcome(
            passed: false,
            message: "",
            rewardDetail: text(reply?["reward_detail"]),
            response: body.count > maxResponseLength ? body.prefix(maxResponseLength) + "…" : body
        )

        guard (200..<300).contains(statusCode) else {
            outcome.message = ["HTTP \(statusCode)", message].compactMap { $0 }.joined(separator: ": ")
            return outcome
        }
        guard let status = text(reply?["status"]) else {
            outcome.message = "The reply is not JSON with a \"status\"."
            return outcome
        }
        let normalized = status.lowercased()
        outcome.passed = normalized.hasPrefix("ok") || normalized.hasPrefix("created")
        outcome.message = message ?? "Status: \(status)"
        return outcome
    }

    static func resolve(endpoint: String?, baseURL: String) throws -> URL {
        guard let endpoint = endpoint?.trimmed, !endpoint.isEmpty else {
            throw SpecError(message: "This provider has no endpoint to check.")
        }
        if let absolute = WebURL.parse(endpoint) { return absolute }
        guard endpoint.hasPrefix("/") else {
            throw SpecError(message: "The endpoint is not a valid http(s) URL.")
        }
        var base = baseURL.trimmed
        guard !base.isEmpty else {
            throw SpecError(message: "Set the backend base URL in Settings first.")
        }
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = WebURL.parse(base + endpoint) else {
            throw SpecError(message: "The base URL and endpoint don't form a valid URL.")
        }
        return url
    }

    /// Non-empty text from a JSON value. Numbers and objects are kept as text too,
    /// because backends are not always strict about types.
    private static func text(_ value: Any?) -> String? {
        switch value {
        case nil, is NSNull:
            return nil
        case let string as String:
            return string.isBlank ? nil : string
        case let value?:
            if JSONSerialization.isValidJSONObject(value),
               let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]) {
                return String(decoding: data, as: UTF8.self)
            }
            return "\(value)"
        }
    }
}

/// Downloads a spec from a URL the user typed.
struct SpecFetcher: Sendable {
    static let timeout: TimeInterval = 30
    static let maxBytes = 1_000_000

    var transport: HTTP.Transport = HTTP.live(timeout: SpecFetcher.timeout)

    func fetch(_ address: String) async throws -> String {
        guard let url = WebURL.parse(address) else {
            throw SpecError(message: "Enter a full http(s) URL.")
        }
        let (data, response) = try await transport(URLRequest(url: url, timeoutInterval: Self.timeout))
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw SpecError(message: "The server answered HTTP \(http.statusCode).")
        }
        guard data.count <= Self.maxBytes else {
            throw SpecError(message: "That file is too large to be a provider spec.")
        }
        return String(decoding: data, as: UTF8.self)
    }
}

enum HTTP {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    /// Ephemeral, so requests share no cookies or cache with each other.
    static func live(timeout: TimeInterval) -> Transport {
        { request in
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = timeout
            let session = URLSession(configuration: configuration)
            defer { session.finishTasksAndInvalidate() }
            return try await session.data(for: request)
        }
    }

    static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }

    static func describe(_ error: Error) -> String {
        guard let error = error as? URLError else { return error.localizedDescription }
        switch error.code {
        case .timedOut: return "The server took too long to answer."
        case .notConnectedToInternet: return "No internet connection."
        case .networkConnectionLost: return "The connection was lost."
        case .cannotFindHost, .dnsLookupFailed: return "Host not found."
        case .cannotConnectToHost: return "Could not connect to the host."
        #if !canImport(FoundationNetworking)
        case .appTransportSecurityRequiresSecureConnection: return "iOS blocks plain http here. Use https."
        #endif
        default: return error.localizedDescription
        }
    }
}

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct CheckOutcome: Equatable {
    var passed: Bool
    var message: String

    static func pass(_ message: String) -> CheckOutcome { CheckOutcome(passed: true, message: message) }
    static func fail(_ message: String) -> CheckOutcome { CheckOutcome(passed: false, message: message) }
}

/// Manual checks never touch the network: the view opens the reference URL in the
/// browser and the user reports what they saw.
enum ManualRunner {
    static func outcome(worked: Bool) -> CheckOutcome {
        worked ? .pass("Confirmed by you") : .fail("Marked as not working by you")
    }
}

/// Sends one GET to the provider's endpoint. This is the app's only network call.
/// Passes on a 2xx status and, when the spec lists `success_text`, only if the
/// body contains at least one of those strings (ignoring case).
struct AutomatedRunner {
    typealias Transport = (URLRequest) async throws -> (Data, URLResponse)

    var transport: Transport = AutomatedRunner.liveTransport

    func run(_ spec: ProviderSpec, settings: AppSettings) async -> CheckOutcome {
        let url: URL
        switch Self.resolve(endpoint: spec.endpoint, baseURL: settings.endpointBaseURL) {
        case .success(let resolved): url = resolved
        case .failure(let error): return .fail(error.message)
        }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.httpMethod = "GET"

        let start = Date()
        do {
            let (data, response) = try await transport(request)
            let milliseconds = Int(Date().timeIntervalSince(start) * 1000)
            guard let http = response as? HTTPURLResponse else {
                return .fail("The endpoint did not return an HTTP response.")
            }
            guard (200..<300).contains(http.statusCode) else {
                return .fail("HTTP \(http.statusCode)")
            }
            let expected = (spec.successText ?? []).filter { !$0.isBlank }
            guard !expected.isEmpty else {
                return .pass("HTTP \(http.statusCode) in \(milliseconds) ms")
            }
            let body = String(decoding: data, as: UTF8.self)
            guard let match = expected.first(where: { body.range(of: $0, options: .caseInsensitive) != nil }) else {
                return .fail("HTTP \(http.statusCode), but no success_text was found")
            }
            return .pass("HTTP \(http.statusCode) in \(milliseconds) ms, found \"\(match)\"")
        } catch {
            return .fail(Self.describe(error))
        }
    }

    static func resolve(endpoint: String?, baseURL: String) -> Result<URL, SpecError> {
        guard let endpoint = endpoint?.trimmed, !endpoint.isEmpty else {
            return .failure(SpecError(message: "This provider has no endpoint to check."))
        }
        if let absolute = WebURL.parse(endpoint) { return .success(absolute) }
        guard endpoint.hasPrefix("/") else {
            return .failure(SpecError(message: "The endpoint is not a valid http(s) URL."))
        }
        var base = baseURL.trimmed
        guard !base.isEmpty else {
            return .failure(SpecError(message: "Set the endpoint base URL in Settings first."))
        }
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = WebURL.parse(base + endpoint) else {
            return .failure(SpecError(message: "The base URL and endpoint don't form a valid URL."))
        }
        return .success(url)
    }

    static func describe(_ error: Error) -> String {
        guard let error = error as? URLError else { return error.localizedDescription }
        switch error.code {
        case .timedOut: return "Timed out after 15 seconds"
        case .notConnectedToInternet: return "No internet connection"
        case .cannotFindHost, .dnsLookupFailed: return "Host not found"
        case .cannotConnectToHost: return "Could not connect to the host"
        #if !canImport(FoundationNetworking)
        case .appTransportSecurityRequiresSecureConnection: return "iOS blocks plain http here. Use https."
        #endif
        default: return error.localizedDescription
        }
    }

    /// Ephemeral, so checks share no cookies or cache with each other.
    static let liveTransport: Transport = { request in
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        return try await session.data(for: request)
    }
}

import Foundation

// MARK: - Provider spec

enum ProviderMode: String, Codable, CaseIterable {
    case manual
    case automated

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let mode = ProviderMode(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "must be \"manual\" or \"automated\", not \"\(raw)\"."
            )
        }
        self = mode
    }

    var label: String {
        switch self {
        case .manual: return "Manual"
        case .automated: return "Automated"
        }
    }
}

struct FieldSpec: Codable, Hashable {
    var key: String
    var type: String
    var selector: String?
}

struct ConsentSpec: Codable, Hashable {
    var key: String
    var label: String?
    var selector: String?
    var required: Bool?
}

struct ProviderSpec: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var mode: ProviderMode
    var url: String?
    var endpoint: String?
    var fields: [FieldSpec]?
    var consents: [ConsentSpec]?
    var submit: String?
    var successText: [String]?
    var rewardHint: String?
    var notes: String?

    enum CodingKeys: String, CodingKey {
        case id, name, mode, url, endpoint, fields, consents, submit, notes
        case successText = "success_text"
        case rewardHint = "reward_hint"
    }

    /// The reference URL, if the spec has a usable one.
    var referenceURL: URL? {
        url.flatMap(WebURL.parse)
    }

    /// Problems that make the spec unusable. Shown inline and block saving.
    func validationError() -> String? {
        if id.isBlank { return "\"id\" must not be empty." }
        if id.rangeOfCharacter(from: .whitespacesAndNewlines) != nil {
            return "\"id\" must not contain spaces (\"\(id)\")."
        }
        if name.isBlank { return "\"name\" must not be empty." }
        if let url, WebURL.parse(url) == nil {
            return "\"url\" must be a full http(s) URL, not \"\(url)\"."
        }
        if let endpoint, !endpoint.hasPrefix("/"), WebURL.parse(endpoint) == nil {
            return "\"endpoint\" must be a full http(s) URL, or a path starting with \"/\", not \"\(endpoint)\"."
        }
        return nil
    }

    /// Things worth knowing before saving that do not block it.
    var warning: String? {
        switch mode {
        case .automated where endpoint == nil:
            return "No endpoint, so an automated check can't pass."
        case .automated where endpoint?.hasPrefix("/") == true:
            return "Relative endpoint: needs the base URL in Settings."
        case .manual where url == nil:
            return "No reference URL to open during a check."
        default:
            return nil
        }
    }
}

// MARK: - Check result

/// The last check of one provider. `isActive` lives here because a provider can
/// only become active through a check, so every active provider has a result.
struct CheckResult: Codable, Hashable, Identifiable {
    var providerID: String
    var providerName: String
    var passed: Bool
    var message: String
    var lastChecked: Date
    var isActive: Bool = false

    var id: String { providerID }

    enum CodingKeys: String, CodingKey {
        case passed, message
        case providerID = "provider_id"
        case providerName = "provider_name"
        case lastChecked = "last_checked"
        case isActive = "is_active"
    }
}

// MARK: - Settings

struct AppSettings: Codable, Hashable {
    var endpointBaseURL = ""
    var emailDomain = ""
    var phone = ""

    enum CodingKeys: String, CodingKey {
        case phone
        case endpointBaseURL = "endpoint_base_url"
        case emailDomain = "email_domain"
    }

    /// Trims every value and drops a leading "@" from the domain.
    func normalized() -> AppSettings {
        var domain = emailDomain.trimmed.lowercased()
        if domain.hasPrefix("@") { domain.removeFirst() }
        return AppSettings(
            endpointBaseURL: endpointBaseURL.trimmed,
            emailDomain: domain,
            phone: phone.trimmed
        )
    }

    /// Every setting is optional, so empty values are always valid.
    func validationError() -> String? {
        let value = normalized()
        if !value.endpointBaseURL.isEmpty {
            guard let url = WebURL.parse(value.endpointBaseURL) else {
                return "Base URL must be a full http(s) URL."
            }
            if url.query != nil || url.fragment != nil {
                return "Base URL must not contain \"?\" or \"#\"."
            }
        }
        if !value.emailDomain.isEmpty {
            let parts = value.emailDomain.split(separator: ".", omittingEmptySubsequences: false)
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-."))
            let hasOnlyAllowed = value.emailDomain.unicodeScalars.allSatisfy(allowed.contains)
            if parts.count < 2 || parts.contains(where: \.isEmpty) || !hasOnlyAllowed {
                return "Email domain should look like example.com."
            }
        }
        if !value.phone.isEmpty {
            let allowed = CharacterSet(charactersIn: "0123456789+-(). ")
            let digits = value.phone.filter(\.isNumber).count
            if !value.phone.unicodeScalars.allSatisfy(allowed.contains) || !(4...15).contains(digits) {
                return "Phone should have 4 to 15 digits."
            }
        }
        return nil
    }
}

// MARK: - Parsing pasted JSON

struct SpecError: LocalizedError, Equatable {
    let message: String
    var errorDescription: String? { message }
}

enum SpecParser {
    /// Parses one spec object or an array of them, and validates each.
    static func parse(_ text: String) throws -> [ProviderSpec] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}")))
        guard !trimmed.isEmpty else { throw SpecError(message: "Paste a provider spec first.") }

        do {
            return try decode(trimmed)
        } catch {
            // The iOS keyboard types curly quotes, which JSON does not allow.
            // Only retry when the text failed as written, so valid text is never altered.
            let straightened = trimmed
                .replacingOccurrences(of: "\u{201C}", with: "\"")
                .replacingOccurrences(of: "\u{201D}", with: "\"")
            if straightened != trimmed, let specs = try? decode(straightened) { return specs }
            throw error
        }
    }

    private static func decode(_ text: String) throws -> [ProviderSpec] {
        guard let first = text.first, first == "{" || first == "[" else {
            throw SpecError(message: "Invalid JSON: expected an object { } or an array [ ].")
        }
        let isArray = first == "["
        let data = Data(text.utf8)
        let specs: [ProviderSpec]
        do {
            specs = isArray
                ? try JSONDecoder().decode([ProviderSpec].self, from: data)
                : [try JSONDecoder().decode(ProviderSpec.self, from: data)]
        } catch let error as DecodingError {
            throw SpecError(message: describe(error))
        }

        guard !specs.isEmpty else { throw SpecError(message: "The array has no providers in it.") }
        var seen = Set<String>()
        for (index, spec) in specs.enumerated() {
            let prefix = isArray ? "Provider \(index + 1): " : ""
            if let problem = spec.validationError() { throw SpecError(message: prefix + problem) }
            if !seen.insert(spec.id).inserted {
                throw SpecError(message: "\(prefix)the id \"\(spec.id)\" is used twice.")
            }
        }
        return specs
    }

    static func describe(_ error: DecodingError) -> String {
        switch error {
        case .keyNotFound(let key, let context):
            return location(context.codingPath) + "missing required field \"\(key.stringValue)\"."
        case .valueNotFound(_, let context):
            return location(context.codingPath) + "must not be null."
        case .typeMismatch(let type, let context):
            return location(context.codingPath) + "should be \(name(of: type))."
        case .dataCorrupted(let context):
            guard context.codingPath.isEmpty else {
                return location(context.codingPath) + context.debugDescription
            }
            let detail = (context.underlyingError as NSError?)?.userInfo["NSDebugDescription"] as? String
            return "Invalid JSON: " + (detail ?? context.debugDescription)
        @unknown default:
            return "Invalid provider spec."
        }
    }

    /// Turns a coding path into e.g. `Provider 2, "fields" item 1, "key": `.
    private static func location(_ path: [CodingKey]) -> String {
        guard !path.isEmpty else { return "" }
        var parts: [String] = []
        for (depth, key) in path.enumerated() {
            if let index = key.intValue {
                if depth == 0 {
                    parts.append("Provider \(index + 1)")
                } else {
                    parts[parts.count - 1] += " item \(index + 1)"
                }
            } else {
                parts.append("\"\(key.stringValue)\"")
            }
        }
        return parts.joined(separator: ", ") + ": "
    }

    private static func name(of type: Any.Type) -> String {
        if type == String.self { return "text in quotes" }
        if type == Bool.self { return "true or false" }
        if type is [Any].Type || "\(type)".hasPrefix("Array") { return "an array [ ]" }
        return "an object { }"
    }
}

// MARK: - Helpers

enum WebURL {
    /// Accepts only absolute http(s) URLs that have a host.
    static func parse(_ string: String) -> URL? {
        guard let url = URL(string: string.trimmed),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty
        else { return nil }
        return url
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var isBlank: Bool { trimmed.isEmpty }
}

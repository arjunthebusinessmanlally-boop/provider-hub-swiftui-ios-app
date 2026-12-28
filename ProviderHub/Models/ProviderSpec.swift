import Foundation

// MARK: - Provider spec

enum ProviderMode: String, Codable, CaseIterable, Sendable {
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

struct FieldSpec: Codable, Hashable, Sendable {
    var key: String
    var type: String
    var selector: String?
}

struct ConsentSpec: Codable, Hashable, Sendable {
    var key: String
    var label: String?
    var selector: String?
    var required: Bool?
}

struct ProviderSpec: Codable, Hashable, Identifiable, Sendable {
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
            return "No endpoint, so its check can't pass."
        case .automated where endpoint?.hasPrefix("/") == true:
            return "Relative endpoint: needs the base URL in Settings."
        case .manual where url == nil:
            return "No reference URL to open during a check."
        default:
            return nil
        }
    }

    /// The spec as readable JSON, for the editor.
    func prettyJSON() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return String(decoding: try encoder.encode(self), as: UTF8.self)
    }

    /// True when `other` could give a different check result than this spec.
    func checksDifferently(from other: ProviderSpec) -> Bool {
        var copy = self
        copy.id = other.id
        copy.name = other.name
        copy.notes = other.notes
        copy.rewardHint = other.rewardHint
        return copy != other
    }
}

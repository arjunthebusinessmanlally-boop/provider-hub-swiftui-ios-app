import Foundation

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

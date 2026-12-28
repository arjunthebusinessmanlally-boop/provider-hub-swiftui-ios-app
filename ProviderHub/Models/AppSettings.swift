import Foundation

struct AppSettings: Codable, Hashable, Sendable {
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

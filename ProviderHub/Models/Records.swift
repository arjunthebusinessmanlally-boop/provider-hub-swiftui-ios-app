import Foundation

/// One finished check.
struct CheckRecord: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var providerID: String
    var providerName: String
    var passed: Bool
    var message: String
    var date: Date
    var rewardDetail: String?
    /// The start of the response body. Automated checks only.
    var response: String?

    enum CodingKeys: String, CodingKey {
        case id, passed, message, date, response
        case providerID = "provider_id"
        case providerName = "provider_name"
        case rewardDetail = "reward_detail"
    }
}

/// A spec plus what the app knows about it. Kept apart from `ProviderSpec` so
/// pasted JSON can never set these values itself.
struct ProviderEntry: Codable, Hashable, Identifiable, Sendable {
    var spec: ProviderSpec
    var isActive = false
    var isBundled = false
    var dateAdded: Date
    /// Checks older than this no longer count: the provider was added, or its
    /// spec changed, after they ran.
    var resultsSince: Date

    var id: String { spec.id }

    init(spec: ProviderSpec, isActive: Bool = false, isBundled: Bool = false, dateAdded: Date) {
        self.spec = spec
        self.isActive = isActive
        self.isBundled = isBundled
        self.dateAdded = dateAdded
        resultsSince = dateAdded
    }

    enum CodingKeys: String, CodingKey {
        case spec
        case isActive = "is_active"
        case isBundled = "is_bundled"
        case dateAdded = "date_added"
        case resultsSince = "results_since"
    }
}

/// What "Export data" writes. Settings are left out because they can hold a phone number.
struct ExportDocument: Codable, Hashable, Sendable {
    var exportedAt: Date
    var providers: [ProviderEntry]
    var records: [CheckRecord]

    enum CodingKeys: String, CodingKey {
        case providers, records
        case exportedAt = "exported_at"
    }
}

/// Published once per finished check or bulk run, for haptics.
struct CheckFeedback: Hashable {
    let id = UUID()
    let passed: Bool
}

struct BulkProgress: Hashable {
    var done: Int
    var total: Int
    var currentName: String

    var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }
}

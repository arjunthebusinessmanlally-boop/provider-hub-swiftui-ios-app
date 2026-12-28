import Foundation

/// Reads and writes the app's JSON files. Holds no state of its own.
struct Persistence: Sendable {
    static let providersFile = "providers.json"
    static let recordsFile = "check_records.json"
    static let settingsFile = "settings.json"

    struct Snapshot: Sendable {
        var entries: [ProviderEntry] = []
        var records: [CheckRecord] = []
        var settings = AppSettings()
        /// True when the providers were just created and are not on disk yet.
        var isNew = false
        var problems: [String] = []
    }

    let directory: URL
    let bundledURL: URL?

    init(
        directory: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0],
        bundledURL: URL? = Bundle.main.url(forResource: "providers", withExtension: "json")
    ) {
        self.directory = directory
        self.bundledURL = bundledURL
    }

    // MARK: Loading

    /// Always returns something usable. Anything that went wrong is in `problems`.
    func load() -> Snapshot {
        var snapshot = Snapshot()
        func attempt<Value>(_ fallback: Value, _ read: () throws -> Value) -> Value {
            do { return try read() } catch {
                snapshot.problems.append(error.localizedDescription)
                return fallback
            }
        }

        snapshot.settings = attempt(AppSettings()) { try read(Self.settingsFile) ?? AppSettings() }
        snapshot.records = attempt([]) { try read(Self.recordsFile) ?? [] }

        if let saved: [ProviderEntry] = attempt(nil, { try read(Self.providersFile) }) {
            var seen = Set<String>()
            snapshot.entries = saved.filter { seen.insert($0.id).inserted }
            return snapshot
        }

        // First launch, or first launch after updating from version 1.
        snapshot.isNew = true
        let now = Date()
        let bundled = attempt([]) { try loadBundled() }
        let bundledIDs = Set(bundled.map(\.id))
        let userAdded = attempt([]) { try read(LegacyFile.providers) ?? [ProviderSpec]() }
            .filter { !bundledIDs.contains($0.id) }
        let results = attempt([:]) { try read(LegacyFile.results) ?? [String: LegacyResult]() }

        snapshot.entries = (bundled + userAdded).map { spec in
            var entry = ProviderEntry(
                spec: spec,
                isActive: results[spec.id]?.isActive == true,
                isBundled: bundledIDs.contains(spec.id),
                dateAdded: now
            )
            if let checked = results[spec.id]?.lastChecked { entry.resultsSince = min(now, checked) }
            return entry
        }
        if snapshot.records.isEmpty {
            snapshot.records = results.values.map(\.record).sorted { $0.date > $1.date }
        }
        return snapshot
    }

    func loadBundled() throws -> [ProviderSpec] {
        guard let bundledURL else { throw SpecError(message: "The bundled providers are missing from the app.") }
        return try JSONDecoder().decode([ProviderSpec].self, from: Data(contentsOf: bundledURL))
    }

    // MARK: Saving

    func save(_ entries: [ProviderEntry]) throws { try write(entries, to: Self.providersFile) }
    func save(_ records: [CheckRecord]) throws { try write(records, to: Self.recordsFile) }
    func save(_ settings: AppSettings) throws { try write(settings, to: Self.settingsFile) }

    /// Returns nil when the file does not exist yet. A file that cannot be read is
    /// renamed rather than left in place, so the next save cannot destroy it.
    private func read<Value: Decodable>(_ name: String) throws -> Value? {
        let url = directory.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            return try JSONCoding.decoder().decode(Value.self, from: Data(contentsOf: url))
        } catch {
            let backup = "\(name).unreadable-\(Int(Date().timeIntervalSince1970))"
            try FileManager.default.moveItem(at: url, to: directory.appendingPathComponent(backup))
            throw SpecError(message: "\(name) could not be read. It was kept as \(backup).")
        }
    }

    private func write<Value: Encodable>(_ value: Value, to name: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONCoding.encoder().encode(value).write(to: directory.appendingPathComponent(name), options: .atomic)
    }
}

/// Files written by version 1. Only read, never changed.
private enum LegacyFile {
    static let providers = "user_providers.json"
    static let results = "check_results.json"
}

private struct LegacyResult: Decodable {
    var providerID: String
    var providerName: String
    var passed: Bool
    var message: String
    var lastChecked: Date
    var isActive: Bool

    enum CodingKeys: String, CodingKey {
        case passed, message
        case providerID = "provider_id"
        case providerName = "provider_name"
        case lastChecked = "last_checked"
        case isActive = "is_active"
    }

    var record: CheckRecord {
        CheckRecord(
            providerID: providerID, providerName: providerName,
            passed: passed, message: message, date: lastChecked
        )
    }
}

/// JSON with ISO 8601 dates. Writes milliseconds, and also reads dates without them.
enum JSONCoding {
    private static let milliseconds = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let seconds = Date.ISO8601FormatStyle()

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(milliseconds.format(date))
        }
        return encoder
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            if let date = (try? milliseconds.parse(text)) ?? (try? seconds.parse(text)) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "is not a date: \(text)")
        }
        return decoder
    }
}

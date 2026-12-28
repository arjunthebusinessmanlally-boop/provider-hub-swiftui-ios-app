import Foundation

/// Reads and writes the app's JSON files. Holds no state of its own.
struct ProviderStore {
    static let userProvidersFile = "user_providers.json"
    static let checkResultsFile = "check_results.json"
    static let settingsFile = "settings.json"

    let directory: URL
    let bundledURL: URL?

    init(
        directory: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0],
        bundledURL: URL? = Bundle.main.url(forResource: "providers", withExtension: "json")
    ) {
        self.directory = directory
        self.bundledURL = bundledURL
    }

    // MARK: Providers

    func loadBundledProviders() throws -> [ProviderSpec] {
        guard let bundledURL else { throw SpecError(message: "providers.json is missing from the app.") }
        return try JSONDecoder().decode([ProviderSpec].self, from: Data(contentsOf: bundledURL))
    }

    func loadUserProviders() throws -> [ProviderSpec] {
        try load(Self.userProvidersFile) ?? []
    }

    func saveUserProviders(_ providers: [ProviderSpec]) throws {
        try save(providers, to: Self.userProvidersFile)
    }

    // MARK: Results

    /// Last result per provider, keyed by provider id.
    func loadResults() throws -> [String: CheckResult] {
        try load(Self.checkResultsFile) ?? [:]
    }

    func saveResults(_ results: [String: CheckResult]) throws {
        try save(results, to: Self.checkResultsFile)
    }

    // MARK: Settings

    func loadSettings() throws -> AppSettings {
        try load(Self.settingsFile) ?? AppSettings()
    }

    func saveSettings(_ settings: AppSettings) throws {
        try save(settings, to: Self.settingsFile)
    }

    // MARK: Files

    /// Returns nil when the file does not exist yet. A file that cannot be read is
    /// renamed rather than left in place, so the next save cannot destroy it.
    private func load<Value: Decodable>(_ name: String) throws -> Value? {
        let url = directory.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(Value.self, from: Data(contentsOf: url))
        } catch {
            let backup = "\(name).unreadable-\(Int(Date().timeIntervalSince1970))"
            try FileManager.default.moveItem(at: url, to: directory.appendingPathComponent(backup))
            throw SpecError(message: "\(name) could not be read. It was kept as \(backup).")
        }
    }

    private func save<Value: Encodable>(_ value: Value, to name: String) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try encoder.encode(value).write(to: directory.appendingPathComponent(name), options: .atomic)
    }
}

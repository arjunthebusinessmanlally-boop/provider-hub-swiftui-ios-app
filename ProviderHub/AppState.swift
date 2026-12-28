import Combine
import Foundation

/// Single source of truth for the UI. Changes are written to disk before they are
/// published, so what is on screen is always what is saved.
@MainActor
final class AppState: ObservableObject {
    @Published private(set) var bundled: [ProviderSpec] = []
    @Published private(set) var userAdded: [ProviderSpec] = []
    @Published private(set) var results: [String: CheckResult] = [:]
    @Published private(set) var settings = AppSettings()
    @Published private(set) var runningChecks: Set<String> = []
    @Published var errorMessage: String?

    private let store: ProviderStore
    private let runner: AutomatedRunner

    init(store: ProviderStore = ProviderStore(), runner: AutomatedRunner = AutomatedRunner()) {
        self.store = store
        self.runner = runner

        var problems: [String] = []
        func load<Value>(_ fallback: Value, _ read: () throws -> Value) -> Value {
            do { return try read() } catch {
                problems.append(error.localizedDescription)
                return fallback
            }
        }
        let bundled = load([], store.loadBundledProviders)
        let bundledIDs = Set(bundled.map(\.id))
        self.bundled = bundled
        userAdded = load([], store.loadUserProviders).filter { !bundledIDs.contains($0.id) }
        results = load([:], store.loadResults)
        settings = load(AppSettings(), store.loadSettings)
        errorMessage = problems.isEmpty ? nil : problems.joined(separator: "\n")
    }

    // MARK: Reading

    var providers: [ProviderSpec] { bundled + userAdded }
    var resting: [ProviderSpec] { providers.filter { !isActive($0.id) } }
    var active: [ProviderSpec] { providers.filter { isActive($0.id) } }

    /// Newest first.
    var history: [CheckResult] {
        results.values.sorted {
            ($0.lastChecked, $1.providerID) > ($1.lastChecked, $0.providerID)
        }
    }

    func provider(_ id: String) -> ProviderSpec? { providers.first { $0.id == id } }
    func isActive(_ id: String) -> Bool { results[id]?.isActive == true }
    func isUserAdded(_ id: String) -> Bool { userAdded.contains { $0.id == id } }

    // MARK: Adding and deleting

    /// Parses pasted JSON and rejects ids that are already in the app.
    func parse(_ text: String) throws -> [ProviderSpec] {
        let specs = try SpecParser.parse(text)
        try rejectExisting(specs)
        return specs
    }

    func add(_ specs: [ProviderSpec]) throws {
        try rejectExisting(specs)
        let updated = userAdded + specs
        try store.saveUserProviders(updated)
        userAdded = updated
    }

    func delete(_ id: String) {
        guard isUserAdded(id) else { return }
        attempt {
            let remaining = userAdded.filter { $0.id != id }
            try store.saveUserProviders(remaining)
            userAdded = remaining
            var updated = results
            updated[id] = nil
            try saveResults(updated)
        }
    }

    private func rejectExisting(_ specs: [ProviderSpec]) throws {
        if let clash = specs.first(where: { provider($0.id) != nil }) {
            throw SpecError(message: "A provider with the id \"\(clash.id)\" already exists.")
        }
    }

    // MARK: Checks

    func runAutomatedCheck(_ id: String) async {
        guard let spec = provider(id), !runningChecks.contains(id) else { return }
        runningChecks.insert(id)
        let outcome = await runner.run(spec, settings: settings)
        runningChecks.remove(id)
        record(outcome, for: id)
    }

    func recordManualCheck(_ id: String, worked: Bool) {
        record(ManualRunner.outcome(worked: worked), for: id)
    }

    private func record(_ outcome: CheckOutcome, for id: String) {
        // The provider may have been deleted while its check was running.
        guard let spec = provider(id) else { return }
        attempt {
            var updated = results
            updated[id] = CheckResult(
                providerID: id,
                providerName: spec.name,
                passed: outcome.passed,
                message: outcome.message,
                lastChecked: Date(),
                isActive: isActive(id)
            )
            try saveResults(updated)
        }
    }

    // MARK: Moving

    /// Only a provider whose last check passed can become active.
    func moveToActive(_ id: String) {
        guard results[id]?.passed == true else { return }
        setActive(true, id)
    }

    func moveToResting(_ id: String) { setActive(false, id) }

    private func setActive(_ value: Bool, _ id: String) {
        attempt {
            var updated = results
            updated[id]?.isActive = value
            try saveResults(updated)
        }
    }

    // MARK: Settings

    func save(_ newSettings: AppSettings) throws {
        if let problem = newSettings.validationError() { throw SpecError(message: problem) }
        let normalized = newSettings.normalized()
        try store.saveSettings(normalized)
        settings = normalized
    }

    // MARK: Helpers

    private func saveResults(_ updated: [String: CheckResult]) throws {
        try store.saveResults(updated)
        results = updated
    }

    private func attempt(_ work: () throws -> Void) {
        do { try work() } catch { errorMessage = "Could not save: \(error.localizedDescription)" }
    }
}

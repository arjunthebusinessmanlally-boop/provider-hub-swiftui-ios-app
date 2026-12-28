import Combine
import Foundation

/// Owns all app data. Changes show at once and are written to disk shortly after.
@MainActor
final class ProviderStore: ObservableObject {
    /// Older checks are dropped so the history file stays small.
    static let maxRecords = 500

    @Published private(set) var entries: [ProviderEntry] = []
    /// Newest first.
    @Published private(set) var records: [CheckRecord] = []
    /// The check that currently counts for each provider.
    @Published private(set) var lastResult: [String: CheckRecord] = [:]
    @Published private(set) var settings = AppSettings()
    @Published private(set) var runningChecks: Set<String> = []
    @Published private(set) var bulkProgress: BulkProgress?
    @Published private(set) var isLoaded = false
    @Published private(set) var feedback: CheckFeedback?
    @Published var toast: ToastItem?

    private enum Unsaved { case entries, records }

    private let persistence: Persistence
    private let runner: CheckRunner
    private let saveDelay: UInt64
    private let bulkDelay: UInt64
    private var unsaved: Set<Unsaved> = []
    private var saveTask: Task<Void, Never>?
    private var bulkTask: Task<Void, Never>?
    private var checkTasks: [String: Task<Void, Never>] = [:]

    init(
        persistence: Persistence = Persistence(),
        runner: CheckRunner = CheckRunner(),
        saveDelay: TimeInterval = 0.3,
        bulkDelay: TimeInterval = 1
    ) {
        self.persistence = persistence
        self.runner = runner
        self.saveDelay = UInt64(saveDelay * 1_000_000_000)
        self.bulkDelay = UInt64(bulkDelay * 1_000_000_000)
    }

    // MARK: Reading

    var providers: [ProviderSpec] { entries.map(\.spec) }
    var resting: [ProviderEntry] { entries.filter { !$0.isActive } }
    var active: [ProviderEntry] { entries.filter(\.isActive) }

    func entry(_ id: String) -> ProviderEntry? { entries.first { $0.id == id } }
    func provider(_ id: String) -> ProviderSpec? { entry(id)?.spec }

    func state(of id: String) -> CheckState {
        runningChecks.contains(id) ? .running : CheckState(passed: lastResult[id]?.passed)
    }

    // MARK: Loading and saving

    /// Reads everything from disk. Unsaved changes are written first, so none are lost.
    func load() async {
        flush()
        let persistence = self.persistence
        let snapshot = await Task.detached { persistence.load() }.value
        // Something changed while reading, or could not be saved: memory is newer than disk.
        guard unsaved.isEmpty else { return }

        entries = snapshot.entries
        records = snapshot.records
        settings = snapshot.settings
        refreshLastResults()
        isLoaded = true
        if snapshot.isNew {
            markUnsaved(.entries)
            markUnsaved(.records)
        }
        if !snapshot.problems.isEmpty {
            toast = ToastItem(snapshot.problems.joined(separator: "\n"), style: .error)
        }
    }

    /// Writes pending changes now. Called when the app leaves the foreground.
    func flush() {
        saveTask?.cancel()
        saveTask = nil
        do {
            if unsaved.contains(.entries) {
                try persistence.save(entries)
                unsaved.remove(.entries)
            }
            if unsaved.contains(.records) {
                try persistence.save(records)
                unsaved.remove(.records)
            }
        } catch {
            toast = ToastItem("Could not save: \(error.localizedDescription)", style: .error)
        }
    }

    private func markUnsaved(_ item: Unsaved) {
        unsaved.insert(item)
        saveTask?.cancel()
        saveTask = Task { [weak self, saveDelay] in
            try? await Task.sleep(nanoseconds: saveDelay)
            if !Task.isCancelled { self?.flush() }
        }
    }

    // MARK: Adding and editing

    /// Parses JSON and rejects ids that are already in the app.
    func parse(_ text: String) throws -> [ProviderSpec] {
        let specs = try SpecParser.parse(text)
        try rejectExisting(specs)
        return specs
    }

    func add(_ specs: [ProviderSpec]) throws {
        // Saving before the file has been read would overwrite it.
        guard isLoaded else { throw SpecError(message: "Your providers are still loading. Try again in a moment.") }
        try rejectExisting(specs)
        let now = Date()
        entries += specs.map { ProviderEntry(spec: $0, dateAdded: now) }
        entriesChanged()
    }

    /// Replaces a provider's spec. Changing what gets checked clears its last result.
    func update(_ id: String, to spec: ProviderSpec) throws {
        guard let index = entries.firstIndex(where: { $0.id == id }) else {
            throw SpecError(message: "This provider no longer exists.")
        }
        if let problem = spec.validationError() { throw SpecError(message: problem) }
        if spec.id != id { try rejectExisting([spec]) }

        if spec.checksDifferently(from: entries[index].spec) { entries[index].resultsSince = Date() }
        entries[index].spec = spec
        if spec.id != id {
            for position in records.indices where records[position].providerID == id {
                records[position].providerID = spec.id
            }
            markUnsaved(.records)
        }
        entriesChanged()
    }

    /// Adds a copy to Resting and returns its id.
    @discardableResult
    func duplicate(_ id: String) -> String? {
        guard var copy = provider(id) else { return nil }
        copy.id = "\(id)-copy"
        var number = 2
        while entry(copy.id) != nil {
            copy.id = "\(id)-copy-\(number)"
            number += 1
        }
        copy.name += " copy"
        entries.append(ProviderEntry(spec: copy, dateAdded: Date()))
        entriesChanged()
        return copy.id
    }

    /// Deletes at once and offers Undo.
    func remove(_ id: String) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        let removed = entries.remove(at: index)
        entriesChanged()
        toast = ToastItem("Deleted \(removed.spec.name)", actionTitle: "Undo") { [weak self] in
            self?.restore(removed, at: index)
        }
    }

    private func restore(_ removed: ProviderEntry, at index: Int) {
        guard entry(removed.id) == nil else {
            toast = ToastItem("Another provider now uses the id \"\(removed.id)\".", style: .error)
            return
        }
        entries.insert(removed, at: min(index, entries.count))
        entriesChanged()
    }

    /// Puts the bundled providers back as shipped. Providers you added are not touched.
    func resetBundled() {
        do {
            let bundled = try persistence.loadBundled()
            let kept = entries.filter { !$0.isBundled }
            let keptIDs = Set(kept.map(\.id))
            let now = Date()
            entries = bundled.filter { !keptIDs.contains($0.id) }
                .map { ProviderEntry(spec: $0, isBundled: true, dateAdded: now) } + kept
            entriesChanged()
            toast = ToastItem("Bundled providers reset", style: .success)
        } catch {
            toast = ToastItem("Could not reset: \(error.localizedDescription)", style: .error)
        }
    }

    private func rejectExisting(_ specs: [ProviderSpec]) throws {
        if let clash = specs.first(where: { entry($0.id) != nil }) {
            throw SpecError(message: "A provider with the id \"\(clash.id)\" already exists.")
        }
    }

    private func entriesChanged() {
        refreshLastResults()
        markUnsaved(.entries)
    }

    // MARK: Moving

    /// Only a provider whose last check passed can become active.
    func moveToActive(_ id: String) {
        guard lastResult[id]?.passed == true else {
            toast = ToastItem("It needs a passing check first.", style: .warning)
            return
        }
        setActive(true, id)
    }

    func moveToResting(_ id: String) { setActive(false, id) }

    private func setActive(_ value: Bool, _ id: String) {
        guard let index = entries.firstIndex(where: { $0.id == id }), entries[index].isActive != value else { return }
        entries[index].isActive = value
        entriesChanged()
        toast = ToastItem("\(entries[index].spec.name) moved to \(value ? "Active" : "Resting")", style: .success)
    }

    // MARK: Checks

    /// Starts an automated check that keeps running if its screen closes.
    func startCheck(_ id: String) {
        guard !runningChecks.contains(id), checkTasks[id] == nil else { return }
        checkTasks[id] = Task {
            await runCheck(id)
            let wasCancelled = Task.isCancelled
            checkTasks[id] = nil
            if wasCancelled { toast = ToastItem("Check cancelled") }
        }
    }

    func cancelCheck(_ id: String) { checkTasks[id]?.cancel() }

    /// False for checks started by "Check all", which has its own cancel button.
    func canCancelCheck(_ id: String) -> Bool { checkTasks[id] != nil }

    /// Runs an automated check. Returns nil if it was cancelled or could not start.
    @discardableResult
    func runCheck(_ id: String, announces: Bool = true) async -> CheckRecord? {
        guard let spec = provider(id), spec.mode == .automated, !runningChecks.contains(id) else { return nil }
        runningChecks.insert(id)
        let outcome = await runner.run(spec, baseURL: settings.endpointBaseURL)
        runningChecks.remove(id)

        // Deleted while running: nothing left to record.
        guard let outcome, let current = provider(id) else { return nil }
        guard !current.checksDifferently(from: spec) else {
            toast = ToastItem("\(current.name) changed during its check. Run it again.", style: .warning)
            return nil
        }
        return record(outcome, for: current, announces: announces)
    }

    /// Records what the user saw on a manual provider's page.
    func recordManualCheck(_ id: String, passed: Bool) {
        guard let spec = provider(id) else { return }
        let message = passed ? "Marked as passed by you" : "Marked as failed by you"
        record(CheckOutcome(passed: passed, message: message), for: spec, announces: true)
    }

    @discardableResult
    private func record(_ outcome: CheckOutcome, for spec: ProviderSpec, announces: Bool) -> CheckRecord {
        let record = CheckRecord(
            providerID: spec.id,
            providerName: spec.name,
            passed: outcome.passed,
            message: outcome.message,
            date: Date(),
            rewardDetail: outcome.rewardDetail,
            response: outcome.response
        )
        records.insert(record, at: 0)
        if records.count > Self.maxRecords { records.removeLast(records.count - Self.maxRecords) }
        recordsChanged()
        if announces { announce(record) }
        return record
    }

    private func announce(_ record: CheckRecord) {
        feedback = CheckFeedback(passed: record.passed)
        guard record.passed else {
            toast = ToastItem("\(record.providerName) failed: \(record.message)", style: .error)
            return
        }
        if entry(record.providerID)?.isActive == false {
            toast = ToastItem("Passed — move to Active?", style: .success, actionTitle: "Move") { [weak self] in
                self?.moveToActive(record.providerID)
            }
        } else {
            toast = ToastItem("\(record.providerName) passed", style: .success)
        }
    }

    // MARK: Bulk check

    func startBulkCheck(_ ids: [String]) {
        guard bulkProgress == nil else { return }
        bulkTask = Task { await bulkCheck(ids) }
    }

    func cancelBulkCheck() { bulkTask?.cancel() }

    /// Checks automated providers one at a time. Manual ones need a person, so they are skipped.
    func bulkCheck(_ ids: [String]) async {
        guard bulkProgress == nil else { return }
        let targets = ids.compactMap(provider).filter { $0.mode == .automated }
        guard !targets.isEmpty else {
            toast = ToastItem("Manual providers can't be checked in bulk. Open one to check it.")
            return
        }

        var passed = 0
        var failed = 0
        bulkProgress = BulkProgress(done: 0, total: targets.count, currentName: targets[0].name)
        for (index, spec) in targets.enumerated() {
            if index > 0 { try? await Task.sleep(nanoseconds: bulkDelay) }
            if Task.isCancelled { break }
            bulkProgress?.currentName = spec.name
            if let record = await runCheck(spec.id, announces: false) {
                if record.passed { passed += 1 } else { failed += 1 }
            }
            if !Task.isCancelled { bulkProgress?.done = index + 1 }
        }
        bulkProgress = nil

        let summary = "\(passed) passed, \(failed) failed"
        if Task.isCancelled {
            toast = ToastItem("Stopped. \(summary).", style: .warning)
        } else {
            feedback = CheckFeedback(passed: failed == 0)
            let skipped = ids.count - targets.count
            let suffix = skipped > 0 ? ", \(skipped) manual skipped" : ""
            toast = ToastItem(summary + suffix, style: failed == 0 ? .success : .warning)
        }
    }

    // MARK: History

    func deleteRecord(_ id: UUID) {
        records.removeAll { $0.id == id }
        recordsChanged()
    }

    func clearRecords() {
        records = []
        recordsChanged()
    }

    private func recordsChanged() {
        refreshLastResults()
        markUnsaved(.records)
    }

    private func refreshLastResults() {
        let since = Dictionary(entries.map { ($0.id, $0.resultsSince) }, uniquingKeysWith: { first, _ in first })
        var latest: [String: CheckRecord] = [:]
        for record in records where latest[record.providerID] == nil {
            if let start = since[record.providerID], record.date >= start {
                latest[record.providerID] = record
            }
        }
        lastResult = latest
    }

    // MARK: Settings and export

    func save(_ newSettings: AppSettings) throws {
        if let problem = newSettings.validationError() { throw SpecError(message: problem) }
        let normalized = newSettings.normalized()
        try persistence.save(normalized)
        settings = normalized
    }

    var exportDocument: ExportDocument {
        ExportDocument(exportedAt: Date(), providers: entries, records: records)
    }

    func exportJSON() throws -> Data { try JSONCoding.encoder().encode(exportDocument) }
}

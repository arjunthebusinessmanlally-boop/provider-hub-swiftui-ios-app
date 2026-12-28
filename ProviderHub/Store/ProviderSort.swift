import Foundation

enum ProviderSort: String, CaseIterable, Identifiable {
    case name = "Name"
    case dateAdded = "Date added"
    case lastChecked = "Last checked"
    case status = "Status"

    var id: String { rawValue }

    /// Newest first for dates; failed, then unchecked, then passed for status.
    /// Equal items fall back to name, then id, so the order never jumps around.
    func sorted(_ entries: [ProviderEntry], results: [String: CheckRecord]) -> [ProviderEntry] {
        func rank(_ entry: ProviderEntry) -> Double {
            switch self {
            case .name: return 0
            case .dateAdded: return -entry.dateAdded.timeIntervalSince1970
            case .lastChecked: return -(results[entry.id]?.date.timeIntervalSince1970 ?? 0)
            case .status:
                switch results[entry.id]?.passed {
                case .some(false): return 0
                case .none: return 1
                case .some(true): return 2
                }
            }
        }
        return entries.sorted { a, b in
            let (rankA, rankB) = (rank(a), rank(b))
            if rankA != rankB { return rankA < rankB }
            let names = a.spec.name.localizedCaseInsensitiveCompare(b.spec.name)
            return names == .orderedSame ? a.id < b.id : names == .orderedAscending
        }
    }
}

extension Array where Element == ProviderEntry {
    /// Entries whose name or id contains the text. A blank query matches everything.
    func matching(_ query: String) -> [ProviderEntry] {
        let query = query.trimmed
        guard !query.isEmpty else { return self }
        return filter {
            $0.spec.name.localizedCaseInsensitiveContains(query) || $0.id.localizedCaseInsensitiveContains(query)
        }
    }
}

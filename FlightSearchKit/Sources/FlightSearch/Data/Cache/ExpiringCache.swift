public struct ExpiringCache<Key: Hashable, Value> {
    private struct Entry {
        let value: Value
        let deadline: Duration
    }

    private var entries: [Key: Entry] = [:]

    private var earliestDeadline: Duration?

    public init() {}

    public mutating func insert(_ value: Value, for key: Key, until deadline: Duration) {
        earliestDeadline = min(earliestDeadline ?? deadline, deadline)
        entries[key] = Entry(value: value, deadline: deadline)
    }

    public mutating func value(for key: Key, at now: Duration) -> Value? {
        if let earliestDeadline, now >= earliestDeadline {
            entries = entries.filter { now < $0.value.deadline }
            self.earliestDeadline = entries.values.lazy.map(\.deadline).min()
        }
        return entries[key]?.value
    }

    mutating func removeValue(for key: Key) {
        entries.removeValue(forKey: key)
    }
}

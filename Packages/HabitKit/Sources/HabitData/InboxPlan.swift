import Foundation
import HabitDomain

/// Where a task sits in the Inbox.
public enum InboxPlace: Hashable, Sendable {
    case today, evening, day(Day), noDate
}

/// What the Inbox knows beyond the task itself: put off to this evening by hand, and the order things
/// were dragged into. Kept on this phone by task id, since the shared schema has no room for it.
public struct InboxPlan: Codable, Equatable, Sendable {
    struct Evening: Codable, Equatable, Sendable { var day: Int, on: Bool }
    /// By hand, for one day only: a task left undone starts the next day in Today.
    var evening: [Int64: Evening] = [:]
    var order: [Int64: Int] = [:]
    /// A reminder from here on is this evening's without being told.
    public static let eveningFrom = ClockTime(17, 0)

    public init() {}

    /// Overdue tasks are today's too.
    public func place(_ t: Task, today: Day) -> InboxPlace {
        guard let due = t.dueDate else { return .noDate }
        if due > today { return .day(due) }
        if due < today { return .today }
        if let id = t.id, let e = evening[id], e.day == today.epochDay { return e.on ? .evening : .today }
        return t.dueTime.map { $0 >= Self.eveningFrom } == true ? .evening : .today
    }

    /// The Inbox top to bottom, empty places left out. `tasks` come as `openTasks` sorts them; what was
    /// dragged goes first, in its order.
    public func sections(_ tasks: [Task], today: Day, todayFirst: Bool = false) -> [(place: InboxPlace, tasks: [Task])] {
        let late = { (t: Task) in t.dueDate.map { $0 < today } == true }
        let sorted = todayFirst ? tasks.filter { !late($0) } + tasks.filter(late) : tasks
        let by = Dictionary(grouping: sorted) { place($0, today: today) }
        let days = by.keys.compactMap { if case .day(let d) = $0 { d } else { nil } }.sorted()
        let places: [InboxPlace] = [.today, .evening] + days.map { InboxPlace.day($0) } + [.noDate]
        return places.compactMap { p in
            guard let items = by[p] else { return nil }
            let ranked = items.enumerated().sorted { a, b in
                (rank(a.element), a.offset) < (rank(b.element), b.offset)
            }
            return (p, ranked.map(\.element))
        }
    }
    private func rank(_ t: Task) -> Int { t.id.flatMap { order[$0] } ?? .max }

    /// `t` as it is saved once moved to `place`. A repeating task needs its day, so it can't go to No date.
    public static func moved(_ t: Task, to place: InboxPlace, today: Day) -> Task {
        var t = t
        switch place {
        case .today, .evening: t.dueDate = today
        case .day(let d): t.dueDate = d
        case .noDate where t.repeat == nil: t.dueDate = nil; t.dueTime = nil
        case .noDate: break
        }
        return t
    }

    /// Notes the move of task `id`: `row` is its new section in order, itself included; nil leaves the order alone.
    public mutating func move(_ id: Int64, to place: InboxPlace, today: Day, row: [Int64]? = nil) {
        evening = evening.filter { $0.value.day >= today.epochDay }
        evening[id] = switch place {
        case .today: Evening(day: today.epochDay, on: false)
        case .evening: Evening(day: today.epochDay, on: true)
        default: nil
        }
        order[id] = nil
        for (i, other) in (row ?? []).enumerated() { order[other] = i }
    }

    public mutating func keep(only ids: Set<Int64>) {
        evening = evening.filter { ids.contains($0.key) }
        order = order.filter { ids.contains($0.key) }
    }
    public mutating func clearOrder() { order = [:] }

    static let key = "inboxPlan"
    public static func load(_ d: UserDefaults = Shared.defaults) -> InboxPlan {
        d.data(forKey: key).flatMap { try? JSONDecoder().decode(InboxPlan.self, from: $0) } ?? InboxPlan()
    }
    public func save(_ d: UserDefaults = Shared.defaults) { d.set(try? JSONEncoder().encode(self), forKey: Self.key) }
}

import Foundation
import GRDB
import HabitData
import HabitDomain
import Synchronization

/// A habit as a widget draws it, read once per timeline.
struct HabitSnap: Hashable {
    let id: Int64
    let name: String
    let icon: String
    let target: Int
    let value: Int
    let progress: [Day: Double]
    let streak: Int
    /// Not due today (an off day, or the week's quota met).
    let off: Bool
    /// Off days of the last weeks, for the faint cells.
    let offDays: Set<Day>
    let monthDone: Int
    let monthDue: Int

    var done: Bool { value >= target }
    var partial: Double { done ? 0 : Double(value) / Double(max(target, 1)) }
}

enum Snapshot {
    static let weeks = 26

    static func habits(_ db: Database, today: Day) throws -> [HabitSnap] {
        let byHabit = Dictionary(grouping: try Entry.filter(Column("date") >= today - HabitStats.days).fetchAll(db), by: \.trackerId)
        return try HabitStore.trackers(in: db).map { t in snap(t, entries: byHabit[t.id ?? -1] ?? [], today: today) }
    }

    static func habit(_ db: Database, id: Int64, today: Day) throws -> HabitSnap? {
        guard let t = try Tracker.fetchOne(db, key: id) else { return nil }
        let entries = try Entry.filter(Column("trackerId") == id && Column("date") >= today - HabitStats.days).fetchAll(db)
        return snap(t, entries: entries, today: today)
    }

    private static func snap(_ t: Tracker, entries: [Entry], today: Day) -> HabitSnap {
        let s = HabitStats(t, entries: entries, today: today)
        let due = (today.withDay(1)...today).filter { s.done.contains($0) || !s.skip($0) }
        return HabitSnap(
            id: t.id ?? 0, name: t.name, icon: t.icon, target: t.target, value: s.todayCount,
            progress: s.progress, streak: s.currentStreak, off: s.offToday,
            offDays: Set((today - 7 * weeks...today).filter { !s.done.contains($0) && s.skip($0) && $0 != today }),
            monthDone: due.filter { s.done.contains($0) }.count,
            monthDue: due.count
        )
    }

    /// One-off tasks done today, newest first: the Inbox widget can keep them, struck through, until midnight.
    static func doneToday(_ db: Database, today: Day) throws -> [Task] {
        let since = Int64(today.start.timeIntervalSince1970 * 1000)
        return try Task.fetchAll(db, sql: "SELECT * FROM task WHERE done = 1 AND `repeat` IS NULL AND completedAt >= ? ORDER BY completedAt DESC", arguments: [since])
    }

    // ---- Examples for the widget gallery and placeholders ----

    static func sample(today: Day) -> [HabitSnap] {
        [("Read 20 pages", "book-open", 1, 1, 0.85), ("Drink water", "drop", 8, 5, 0.75), ("Morning run", "person-simple-run", 1, 0, 0.55),
         ("Meditate", "flower-lotus", 1, 0, 0.7)].enumerated().map { i, s in
            var seed = UInt64(i + 7)
            func roll() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 11) / Double(1 << 53) }
            var progress: [Day: Double] = [:]
            for ago in 1...(7 * weeks) where roll() < s.4 { progress[today - ago] = 1 }
            if s.3 > 0 { progress[today] = min(Double(s.3) / Double(s.2), 1) }
            let done = Set(progress.filter { $0.value >= 1 }.keys)
            return HabitSnap(id: Int64(-i - 1), name: s.0, icon: s.1, target: s.2, value: s.3, progress: progress,
                             streak: currentStreak(done, today: today), off: false, offDays: [], monthDone: 9, monthDue: today.day)
        }
    }

    static func sampleTasks(today: Day) -> [Task] {
        [("Call mom", ClockTime(18, 0)), ("Pay rent", nil), ("Buy groceries", nil), ("Book dentist", nil)].enumerated().map { i, s in
            var t = Task(title: s.0)
            t.id = Int64(-i - 1)
            t.dueDate = today
            t.dueTime = s.1
            return t
        }
    }
}

/// The shared database as widgets and intents open it: one connection per process, not one per
/// timeline or tap. A failed open isn't kept, so the next call tries again.
enum SharedStore {
    private static let kept = Mutex<HabitStore?>(nil)
    static func open() throws -> HabitStore {
        try kept.withLock { store in
            if let store { return store }
            let new = try HabitStore(path: Shared.databasePath)
            store = new
            return new
        }
    }
}

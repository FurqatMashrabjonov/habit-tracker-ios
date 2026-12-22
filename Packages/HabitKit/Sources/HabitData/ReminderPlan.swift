import Foundation
import GRDB
import HabitDomain

/// How a habit reminds: Normal is a banner with a sound, Loud rings like an alarm over the whole screen (AlarmKit, iOS 26) and gets through Silent and Focus.
public enum ReminderStyle: String, Codable, Sendable, CaseIterable {
    case normal, loud
    /// An unknown style reads as Normal (test builds had "quiet"): one bad value must not lose every saved time.
    public init(from decoder: Decoder) throws {
        self = Self(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .normal
    }
}

/// A habit's reminder times beyond the one the shared schema holds (`Tracker.reminder` keeps the first,
/// so Android, sync and backups still see a reminder) and how they ring.
/// ponytail: kept per phone in the App Group defaults, keyed by the habit's uuid; extra times and the
/// style don't sync or ride in backups. Move them into the schema with Android's next version bump.
public struct ReminderSetup: Codable, Sendable, Equatable {
    public var times: [ClockTime]
    public var style: ReminderStyle
    public init(times: [ClockTime] = [], style: ReminderStyle = .normal) { self.times = times; self.style = style }

    static let key = "reminderSetups"
    public static func all(_ d: UserDefaults = Shared.defaults) -> [String: ReminderSetup] {
        (d.data(forKey: key)).flatMap { try? JSONDecoder().decode([String: ReminderSetup].self, from: $0) } ?? [:]
    }
    public static func get(_ uuid: String, _ d: UserDefaults = Shared.defaults) -> ReminderSetup { all(d)[uuid] ?? ReminderSetup() }
    public static func set(_ s: ReminderSetup, for uuid: String, _ d: UserDefaults = Shared.defaults) {
        var a = all(d)
        a[uuid] = s.times.count > 1 || s.style != .normal ? s : nil
        d.set(try? JSONEncoder().encode(a), forKey: key)
    }

    // A task has one time and no uuid: only its style is kept, under "t:<id>".
    public static func taskStyles(_ d: UserDefaults = Shared.defaults) -> [Int64: ReminderStyle] {
        Dictionary(uniqueKeysWithValues: all(d).compactMap { k, v in k.hasPrefix("t:") && v.style != .normal ? Int64(k.dropFirst(2)).map { ($0, v.style) } : nil })
    }
    public static func setTask(_ id: Int64, _ style: ReminderStyle, _ d: UserDefaults = Shared.defaults) { set(ReminderSetup(style: style), for: "t:\(id)", d) }
    public static func clearTasks(_ d: UserDefaults = Shared.defaults) {
        d.set(try? JSONEncoder().encode(all(d).filter { !$0.key.hasPrefix("t:") }), forKey: key)
    }

    /// `n` times spread evenly from 08:00 to 21:00, on the quarter hour.
    public static func spread(_ n: Int, from: ClockTime = ClockTime(8, 0), to: ClockTime = ClockTime(21, 0)) -> [ClockTime] {
        guard n > 1 else { return [from] }
        let step = Double(to.secondOfDay - from.secondOfDay) / Double(n - 1)
        return (0..<n).map { i in ClockTime(secondOfDay: (from.secondOfDay + Int((Double(i) * step / 900).rounded()) * 900)) }
    }
}

/// One reminder to schedule: which notification, when, and what it says. The app turns these into
/// notification requests; keeping the choice here lets it be tested without a phone.
public struct ReminderPlan: Sendable, Equatable {
    public let id: String
    public let title: String
    public let body: String
    public let at: Date
    public let isTask: Bool
    /// "habit" + "day" (epoch day), or "task": the ids the Done button needs.
    public let info: [String: Int64]
    public var style: ReminderStyle = .normal

    /// iOS keeps 64 pending notifications per app; this leaves room for snoozes.
    public static let budget = 56

    /// Tasks once at their due time; habits on each of the next days they are due (fewer days when
    /// many habits remind), skipping today once it's done. Only times after `now`.
    public static func all(_ db: Database, today: Day, now: Date, calendar: Calendar,
                           setups: [String: ReminderSetup] = [:]) throws -> [ReminderPlan] {
        func date(_ day: Day, _ time: ClockTime) -> Date? {
            calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: time.hour, minute: time.minute))
        }
        var out: [ReminderPlan] = []
        for t in try Task.fetchAll(db, sql: "SELECT * FROM task WHERE done = 0 AND dueTime IS NOT NULL ORDER BY dueDate, dueTime") {
            guard let id = t.id, let time = t.dueTime, let at = date(t.dueDate ?? today, time), at > now else { continue }
            out.append(ReminderPlan(id: "t:\(id)", title: t.title, body: time.description, at: at, isTask: true, info: ["task": id],
                                    style: setups["t:\(id)"]?.style ?? .normal))
        }
        out = Array(out.prefix(budget / 2))
        let habits = try Tracker.fetchAll(db, sql: "SELECT * FROM tracker WHERE reminder IS NOT NULL AND archived = 0 ORDER BY sortOrder, id")
        guard !habits.isEmpty else { return out }
        func times(_ h: Tracker) -> [ClockTime] {
            let extra = setups[h.uuid]?.times ?? []
            return extra.count > 1 ? extra.sorted() : h.reminder.map { [$0] } ?? []
        }
        let total = habits.reduce(0) { $0 + times($1).count }
        let days = max(1, min(7, (budget - out.count) / max(total, 1)))
        for h in habits {
            guard let id = h.id else { continue }
            let style = setups[h.uuid]?.style ?? .normal
            let done = try HabitStore.doneDays(in: db, of: h, from: today.weekStart, to: today)
            let value = try Int.fetchOne(db, sql: "SELECT value FROM entry WHERE trackerId = ? AND date = ?", arguments: [id, today]) ?? 0
            for offset in 0..<days {
                let day = today + offset
                // ponytail: later days assume nothing more gets done; any check rebuilds the whole set.
                guard h.rule.due(day, done: done), !(offset == 0 && value == Entry.rest) else { continue }
                let times = times(h)
                for (i, time) in times.enumerated() {
                    // Today, each reminder stands for its share of the goal: with that much done it's dropped,
                    // and all of them are once the habit is.
                    guard !(offset == 0 && value * times.count >= (i + 1) * h.target), let at = date(day, time), at > now else { continue }
                    let progress = h.target > 1 && offset == 0 ? "\(value)/\(h.target)" : nil
                    let body = [h.cue, progress].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "  ·  ")
                    out.append(ReminderPlan(id: "h:\(h.uuid):\(day.epochDay)" + (i > 0 ? ":\(i)" : ""), title: h.name, body: body, at: at,
                                            isTask: false, info: ["habit": id, "day": Int64(day.epochDay)], style: style))
                }
            }
        }
        return Array(out.prefix(budget))
    }

    /// Pro's evening check-in, one per day for the next `days`: the habits still open then, or none at all
    /// on a day nothing is. Later days assume nothing more gets done; any check rebuilds them (the widget
    /// redoes today's).
    public static func nudges(_ db: Database, today: Day, at time: ClockTime, now: Date, calendar: Calendar, days: Int) throws -> [ReminderPlan] {
        let habits = try Tracker.fetchAll(db, sql: "SELECT * FROM tracker WHERE archived = 0 ORDER BY sortOrder, id")
        var out: [ReminderPlan] = []
        for offset in 0..<days {
            let day = today + offset
            guard let at = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: time.hour, minute: time.minute)),
                  at > now else { continue }
            var open: [String] = []
            for h in habits {
                guard let id = h.id else { continue }
                let value = offset == 0 ? try HabitStore.value(in: db, of: id, on: day) : 0
                let done = try HabitStore.doneDays(in: db, of: h, from: day.weekStart, to: today)
                if value != Entry.rest && !h.isDone(value) && h.rule.due(day, done: done) { open.append(h.name) }
            }
            guard !open.isEmpty else { continue }
            let (title, body) = open.count == 1 ? (open[0], "Still open today") : ("\(open.count) habits still open today", open.joined(separator: ", "))
            out.append(ReminderPlan(id: "n:\(day.epochDay)", title: title, body: body, at: at, isTask: false, info: [:]))
        }
        return out
    }
}

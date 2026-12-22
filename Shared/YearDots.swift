import Foundation
import GRDB
import HabitData
import HabitDomain

/// "Year in dots", as on Android's LockWallpaper: every day of the year a dot, as full as the share
/// of habits done that day; days to come (and days before the first habit) have no level. Shared by
/// the app and the lock-screen widgets.
struct YearDots: Hashable {
    let today: Day
    /// Per day of the year: the share done (0...1), or nil when nothing was due or the day is still to come.
    let levels: [Double?]
    let doneToday: Int
    let habits: Int

    var days: Int { levels.count }
    /// Days with anything done.
    var shown: Int { levels.count { ($0 ?? 0) > 0 } }
    /// The year to offer first: all January that's the one just finished, when it has something to show.
    static func toShare(_ years: [YearDots], today: Day) -> Int {
        today.month == 1 && years.contains { $0.today.year == today.year - 1 && $0.shown > 0 } ? today.year - 1 : today.year
    }
    /// 1-based, like "293 / 365".
    var dayOfYear: Int { today - Day(today.year, 1, 1) + 1 }

    /// `habit`: only that habit, archived or not (the first one when it's gone); `yearOnly`: every past day full, the year itself.
    static func load(_ db: Database, today: Day = .today, habit: Int64? = nil, yearOnly: Bool = false) throws -> YearDots {
        let first = Day(today.year, 1, 1)
        let length = Day(today.year + 1, 1, 1) - first
        let active = try HabitStore.trackers(in: db)
        let trackers = try habit.map { id in [try Tracker.fetchOne(db, key: id) ?? active.first].compactMap { $0 } } ?? active
        let entries = try Entry.filter(Column("date") >= first && Column("date") <= today).fetchAll(db)
        let byDay = Dictionary(grouping: entries, by: \.date)
        let levels: [Double?] = (0..<length).map { n in
            let date = first + n
            if date > today { return nil }
            if yearOnly { return 1 }
            // Habits that existed that day, or were filled in for it later; a rest day (−1) counts neither way.
            let e = Dictionary((byDay[date] ?? []).map { ($0.trackerId, $0.value) }, uniquingKeysWith: { a, _ in a })
            let due = trackers.filter { t in
                let v = e[t.id ?? -1]
                return (v != nil || Day.from(millis: t.createdAt) <= date) && (v ?? 0) >= 0
            }
            if due.isEmpty { return nil }
            return Double(due.filter { $0.isDone(e[$0.id ?? -1] ?? 0) }.count) / Double(due.count)
        }
        let todays = Dictionary((byDay[today] ?? []).map { ($0.trackerId, $0.value) }, uniquingKeysWith: { a, _ in a })
        return YearDots(today: today, levels: levels, doneToday: trackers.filter { $0.isDone(todays[$0.id ?? -1] ?? 0) }.count, habits: trackers.count)
    }

    /// The mean of each calendar week's past days (nil: none yet), Monday first, and today's week.
    var weeks: (levels: [Double?], now: Int) {
        let lead = Day(today.year, 1, 1).weekday - 1
        let byWeek = Dictionary(grouping: levels.indices, by: { (lead + $0) / 7 })
        let means: [Double?] = (0..<(lead + days + 6) / 7).map { w in
            let past = (byWeek[w] ?? []).compactMap { levels[$0] }
            return past.isEmpty ? nil : past.reduce(0, +) / Double(past.count)
        }
        return (means, (lead + dayOfYear - 1) / 7)
    }

    /// The year with no habits read; `yearOnly` needs none.
    static func blank(today: Day, yearOnly: Bool) -> YearDots {
        let first = Day(today.year, 1, 1)
        return YearDots(today: today, levels: (0..<Day(today.year + 1, 1, 1) - first).map { yearOnly && first + $0 <= today ? 1 : nil }, doneToday: 0, habits: 0)
    }

    /// A made-up year that looks lived in, for previews: patchy in January, steadier every month.
    static func sample(today: Day = .today) -> YearDots {
        let first = Day(today.year, 1, 1)
        let length = Day(today.year + 1, 1, 1) - first
        let doy = today - first
        var seed: UInt64 = 7
        let levels: [Double?] = (0..<length).map { n in
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            if n >= doy { return n == doy ? 2.0 / 3 : nil } // today: 2 of 3, as the words say
            let roll = Double(seed >> 11) / Double(1 << 53), slack = 1 - Double(n) / Double(length)
            return roll < 0.22 * slack * slack ? 0 : roll < 0.03 + 0.45 * slack * slack ? 2.0 / 3 : 1
        }
        return YearDots(today: today, levels: levels, doneToday: 2, habits: 3)
    }

    /// The widget gallery's year. Not the person's own: a new user's would be empty, and every December's
    /// nearly full; in August the done, the missed and the coming days all show.
    static var showcase: YearDots { sample(today: Day(Day.today.year, 8, 19)) }
}

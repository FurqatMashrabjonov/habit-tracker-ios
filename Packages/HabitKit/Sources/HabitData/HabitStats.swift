import HabitDomain

/// One habit's days worked out once, the same way for the home card, the habit's page and the widgets:
/// which days count as done, as rest or as off, and the streaks over them.
public struct HabitStats: Sendable {
    /// History a card or a widget reads: a year and a bit, so both show the same streak.
    public static let days = 400

    public let today: Day
    /// value / target, at most 1; a rest day stays negative (the dot wall draws its dash).
    public let progress: [Day: Double]
    public let done: Set<Day>
    public let rest: Set<Day>
    /// Times done today; a rest day counts as 0.
    public let todayCount: Int
    private let rule: Schedule

    public init(_ habit: Tracker, entries: [Entry], today: Day) {
        self.today = today
        rule = habit.rule
        progress = Dictionary(entries.map { ($0.date, min(Double($0.value) / Double(habit.target), 1)) }, uniquingKeysWith: { a, _ in a })
        done = Set(entries.filter { habit.isDone($0.value) }.map(\.date))
        rest = entries.restDays
        todayCount = max(entries.first { $0.date == today }?.value ?? 0, 0)
    }

    /// Not done, but no miss either: streaks step over it.
    public func skip(_ day: Day) -> Bool { rule.skip(day, done: done, today: today, rest: rest) }
    /// Nothing to do today: an off or rest day, or the week's quota is met.
    public var offToday: Bool { (!rule.due(today, done: done) || rest.contains(today)) && !done.contains(today) }
    public var currentStreak: Int { HabitDomain.currentStreak(done, today: today, skip: skip) }
    public var bestStreak: Int { HabitDomain.bestStreak(done, skip: skip) }
    public func mustNotMiss(since: Day) -> Bool { mustNotMissToday(done, today: today, since: since, skip: skip) }
}

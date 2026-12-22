import Testing
import HabitData
import HabitDomain
@testable import HabitDots

/// When the app celebrates, and when it doesn't.
struct NewsTests {
    private let today = Day(2026, 12, 22)
    private func row(_ id: Int64, done: Bool, streak: Int = 1, off: Bool = false) -> HabitRow {
        var t = Tracker(name: "\(id)", icon: "x")
        t.id = id
        return HabitRow(tracker: t, progress: done ? [today: 1] : [:], todayCount: done ? 1 : 0, streak: streak, mustNotMiss: false, off: off)
    }

    @Test func theLastCheckFinishesTheDay() {
        let before = [row(1, done: true), row(2, done: false), row(3, done: false, off: true)]
        #expect(HabitRow.news(before, [row(1, done: true), row(2, done: true), row(3, done: false, off: true)], today: today).dayDone)
        #expect(!HabitRow.news([row(1, done: false), row(2, done: false)], [row(1, done: true), row(2, done: false)], today: today).dayDone)
    }

    @Test func removingTheLastOpenHabitIsNoCelebration() {
        #expect(!HabitRow.news([row(1, done: true), row(2, done: false)], [row(1, done: true)], today: today).dayDone)
        #expect(!HabitRow.news([], [row(1, done: true, streak: 30)], today: today).dayDone)
    }

    @Test func aStreakReachingAMilestone() {
        #expect(HabitRow.news([row(1, done: false, streak: 29)], [row(1, done: true, streak: 30)], today: today).milestone?.streak == 30)
        #expect(HabitRow.news([row(1, done: false, streak: 30)], [row(1, done: true, streak: 31)], today: today).milestone == nil)
        #expect(HabitRow.news([row(1, done: true, streak: 31)], [row(1, done: false, streak: 30)], today: today).milestone == nil)
    }
}

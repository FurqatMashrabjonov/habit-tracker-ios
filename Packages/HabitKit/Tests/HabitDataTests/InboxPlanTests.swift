import Foundation
import Testing
@testable import HabitData
import HabitDomain

struct InboxPlanTests {
    let today = Day(2026, 12, 22)
    func task(_ id: Int64, _ due: Day?, _ time: ClockTime? = nil) -> Task {
        var t = Task(title: "\(id)"); t.id = id; t.dueDate = due; t.dueTime = time; return t
    }
    func ids(_ p: InboxPlan, _ tasks: [Task], todayFirst: Bool = false) -> [[Int64]] {
        p.sections(tasks, today: today, todayFirst: todayFirst).map { $0.tasks.compactMap(\.id) }
    }

    @Test func everythingHasItsPlace() {
        let all = [task(1, today - 1, ClockTime(18, 0)), task(2, today, ClockTime(10, 0)), task(3, today, ClockTime(18, 0)), task(4, today),
                   task(5, today + 1), task(6, today + 3), task(7, nil)]
        let s = InboxPlan().sections(all, today: today)
        #expect(s.map(\.place) == [.today, .evening, .day(today + 1), .day(today + 3), .noDate])
        #expect(ids(InboxPlan(), all) == [[1, 2, 4], [3], [5], [6], [7]]) // yesterday's evening is today's
        #expect(ids(InboxPlan(), all, todayFirst: true)[0] == [2, 4, 1])
    }

    @Test func theEveningIsForOneDay() {
        var p = InboxPlan()
        p.move(4, to: .evening, today: today)
        p.move(3, to: .today, today: today)
        #expect(p.place(task(4, today), today: today) == .evening)
        #expect(p.place(task(3, today, ClockTime(18, 0)), today: today) == .today)
        #expect(p.place(task(4, today), today: today + 1) == .today)
        #expect(p.place(task(4, today + 1), today: today + 1) == .today) // tomorrow's repeat isn't put off too
    }

    @Test func draggedOrderHolds() throws {
        let all = [task(1, today), task(2, today), task(3, today), task(4, today)]
        var p = InboxPlan()
        p.move(3, to: .today, today: today, row: [3, 1, 2])
        #expect(ids(p, all) == [[3, 1, 2, 4]]) // a new one goes last
        let d = try #require(UserDefaults(suiteName: "InboxPlanTests"))
        defer { d.removePersistentDomain(forName: "InboxPlanTests") }
        p.save(d)
        #expect(InboxPlan.load(d) == p)
        p.keep(only: [1])
        #expect(ids(p, all) == [[1, 2, 3, 4]])
    }

    @Test func movingSetsTheDay() {
        var t = task(1, today - 2, ClockTime(9, 0))
        #expect(InboxPlan.moved(t, to: .evening, today: today).dueDate == today)
        #expect(InboxPlan.moved(t, to: .day(today + 2), today: today).dueTime == ClockTime(9, 0))
        let free = InboxPlan.moved(t, to: .noDate, today: today)
        #expect(free.dueDate == nil && free.dueTime == nil)
        t.repeat = Repeat.daily.encode()
        #expect(InboxPlan.moved(t, to: .noDate, today: today) == t)
    }
}

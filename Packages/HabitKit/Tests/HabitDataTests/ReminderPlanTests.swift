import Foundation
import Testing
import HabitDomain
@testable import HabitData

@Suite struct ReminderPlanTests {
    let today = Day(2026, 10, 15) // a Thursday
    var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Tashkent")!; return c }
    func at(_ day: Day, _ h: Int, _ m: Int) -> Date { calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: h, minute: m))! }

    func plans(_ s: HabitStore, now: Date) async throws -> [ReminderPlan] {
        let (today, cal) = (today, calendar)
        return try await s.db.read { try ReminderPlan.all($0, today: today, now: now, calendar: cal) }
    }

    @Test func dailyHabitRemindsEachOfTheNextDaysUntilDone() async throws {
        let s = try HabitStore(path: nil)
        var t = Tracker(name: "Read", icon: "book-open")
        t.reminder = ClockTime(21, 0)
        t.cue = "Before bed"
        t = try await s.save(t)

        let morning = try await plans(s, now: at(today, 9, 0))
        #expect(morning.count == 7)
        #expect(morning.first?.at == at(today, 21, 0))
        #expect(morning.first?.body == "Before bed")
        #expect(morning.first?.info == ["habit": t.id!, "day": Int64(today.epochDay)])

        // Done today: today's goes, tomorrow's stays.
        try await s.quick(t, on: today)
        #expect(try await plans(s, now: at(today, 9, 0)).first?.at == at(today + 1, 21, 0))
        // Past today's time: from tomorrow.
        try await s.quick(t, on: today)
        #expect(try await plans(s, now: at(today, 22, 0)).first?.at == at(today + 1, 21, 0))
    }

    @Test func severalTimesADaySkipTheOnesAlreadyDoneAndKeepTheStyle() async throws {
        let s = try HabitStore(path: nil)
        var w = Tracker(name: "Water", icon: "drop")
        w.dailyTarget = 3
        w.reminder = ClockTime(8, 0)
        w = try await s.save(w)
        let setup = ReminderSetup(times: [ClockTime(14, 0), ClockTime(8, 0), ClockTime(20, 0)], style: .loud)
        let (today, cal, uuid) = (today, calendar, w.uuid)
        func todays(_ now: Date) async throws -> [ReminderPlan] {
            try await s.db.read { try ReminderPlan.all($0, today: today, now: now, calendar: cal, setups: [uuid: setup]) }
                .filter { cal.isDate($0.at, inSameDayAs: now) }
        }
        let early = try await todays(at(today, 7, 0))
        #expect(early.map(\.at) == [at(today, 8, 0), at(today, 14, 0), at(today, 20, 0)])
        #expect(early.allSatisfy { $0.style == .loud } && early.first?.body == "0/3")
        #expect(Set(early.map(\.id)).count == 3)
        // Done twice by 07:00: only the third time is left today.
        try await s.quick(w, on: today); try await s.quick(w, on: today)
        #expect(try await todays(at(today, 7, 0)).map(\.at) == [at(today, 20, 0)])
        // Two times for a habit done once: doing it drops both.
        var run = Tracker(name: "Run", icon: "x")
        run.reminder = ClockTime(9, 0)
        run = try await s.save(run)
        try await s.quick(run, on: today)
        let two = [run.uuid: ReminderSetup(times: [ClockTime(9, 0), ClockTime(18, 0)], style: .loud)]
        let left = try await s.db.read { try ReminderPlan.all($0, today: today, now: early[0].at, calendar: cal, setups: two) }
        #expect(!left.contains { $0.title == "Run" && cal.isDate($0.at, inSameDayAs: early[0].at) })
        #expect(ReminderSetup.spread(3) == [ClockTime(8, 0), ClockTime(14, 30), ClockTime(21, 0)])
    }

    @Test func offDaysAndArchivedHabitsDontRemind() async throws {
        let s = try HabitStore(path: nil)
        var gym = Tracker(name: "Gym", icon: "barbell")
        gym.reminder = ClockTime(7, 0)
        gym.schedule = Schedule.weekdays([1, 3, 5]).encode()
        try await s.save(gym)
        var old = Tracker(name: "Old", icon: "x")
        old.reminder = ClockTime(7, 0)
        old.archived = true
        try await s.save(old)
        // Thursday 06:00: Fri, Mon, Wed of the next seven days.
        let days = try await plans(s, now: at(today, 6, 0)).map { calendar.component(.weekday, from: $0.at) }
        #expect(days == [6, 2, 4]) // Calendar: Sunday = 1
    }

    @Test func aTaskKeepsItsOwnStyle() async throws {
        let s = try HabitStore(path: nil)
        var t = Task(title: "Call mom")
        t.dueDate = today
        t.dueTime = ClockTime(18, 0)
        let id = try await s.save(t).id!
        let d = UserDefaults(suiteName: "reminder-test")!
        defer { d.removePersistentDomain(forName: "reminder-test") }
        ReminderSetup.setTask(id, .loud, d)
        let (today, cal, now, setups) = (today, calendar, at(today, 9, 0), ReminderSetup.all(d))
        #expect(try await s.db.read { try ReminderPlan.all($0, today: today, now: now, calendar: cal, setups: setups) }.map(\.style) == [.loud])
        ReminderSetup.setTask(id, .normal, d)
        #expect(ReminderSetup.taskStyles(d).isEmpty)
    }

    @Test func tasksOnceAndTheBudgetHolds() async throws {
        let s = try HabitStore(path: nil)
        var call = Task(title: "Call mom")
        call.dueDate = today
        call.dueTime = ClockTime(18, 0)
        call = try await s.save(call)
        var past = Task(title: "Gone")
        past.dueDate = today - 1
        past.dueTime = ClockTime(9, 0)
        try await s.save(past)
        for i in 0..<20 {
            var t = Tracker(name: "H\(i)", icon: "drop")
            t.reminder = ClockTime(20, 0)
            try await s.save(t)
        }
        let all = try await plans(s, now: at(today, 9, 0))
        #expect(all.first == ReminderPlan(id: "t:\(call.id!)", title: "Call mom", body: "18:00", at: at(today, 18, 0), isTask: true, info: ["task": call.id!]))
        #expect(all.count <= ReminderPlan.budget)
        #expect(all.filter { !$0.isTask }.count == 20 * 2) // 55 left / 20 habits = 2 days each
    }

    @Test func eveningCheckInListsOnlyWhatIsStillOpen() async throws {
        let s = try HabitStore(path: nil)
        let read = try await s.save(Tracker(name: "Read", icon: "book-open"))
        _ = try await s.save(Tracker(name: "Run", icon: "person-simple-run"))
        let (today, cal) = (today, calendar)
        func nudges() async throws -> [ReminderPlan] {
            let now = at(today, 9, 0)
            return try await s.db.read { try ReminderPlan.nudges($0, today: today, at: ClockTime(21, 0), now: now, calendar: cal, days: 2) }
        }
        var n = try await nudges()
        #expect(n.first?.title == "2 habits still open today")
        #expect(n.first?.body == "Read, Run")
        #expect(n.first?.at == at(today, 21, 0))
        try await s.quick(read, on: today)
        n = try await nudges()
        #expect(n.first?.title == "Run")
        #expect(n.first?.body == "Still open today")
        // Everything done today: no check-in tonight, tomorrow's stays.
        let run = try await s.trackers().first { $0.name == "Run" }!
        try await s.quick(run, on: today)
        n = try await nudges()
        #expect(n.map(\.id) == ["n:\(today.epochDay + 1)"])
    }

    @Test func aStyleThatIsGoneKeepsTheTimes() throws {
        let d = try #require(UserDefaults(suiteName: "styles-\(UUID().uuidString)"))
        let setup = ReminderSetup(times: [ClockTime(8, 0), ClockTime(20, 0)], style: .loud)
        let json = try #require(String(data: JSONEncoder().encode(["a": setup, "t:1": setup]), encoding: .utf8))
        d.set(Data(json.replacingOccurrences(of: "\"loud\"", with: "\"quiet\"").utf8), forKey: "reminderSetups")
        #expect(ReminderSetup.get("a", d) == ReminderSetup(times: setup.times, style: .normal))
        #expect(ReminderSetup.taskStyles(d).isEmpty)
    }
}

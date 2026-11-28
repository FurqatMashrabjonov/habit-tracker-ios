import Foundation
import Testing
import HabitData
import HabitDomain
@testable import HabitDots

/// Year in dots counts days as Android's LockWallpaper.year does.
@Suite struct YearDotsTests {
    let today = Day(2026, 3, 10)

    @Test func levelsShareDoneAndSkipRestAndFuture() async throws {
        let s = try HabitStore(path: nil)
        var read = Tracker(name: "Read", icon: "book-open")
        read.createdAt = Int64(Day(2026, 3, 1).start.timeIntervalSince1970 * 1000)
        read = try await s.save(read)
        var run = Tracker(name: "Run", icon: "person-simple-run")
        run.createdAt = read.createdAt
        run = try await s.save(run)
        try await s.setValue(1, of: read.id!, on: Day(2026, 3, 2))
        try await s.setValue(1, of: run.id!, on: Day(2026, 3, 2))
        try await s.setValue(1, of: read.id!, on: Day(2026, 3, 3))
        try await s.toggleRest(run.id!, on: Day(2026, 3, 3)) // a rest day counts neither way
        try await s.setValue(1, of: read.id!, on: today)

        let today = self.today
        let y = try await s.db.read { try YearDots.load($0, today: today) }
        let index = { (d: Day) in d - Day(2026, 1, 1) }
        #expect(y.days == 365)
        #expect(y.dayOfYear == 69)
        #expect(y.levels[index(Day(2026, 2, 1))] == nil)         // before the habits
        #expect(y.levels[index(Day(2026, 3, 2))] == 1)           // both done
        #expect(y.levels[index(Day(2026, 3, 3))] == 1)           // Read done, Run resting
        #expect(y.levels[index(Day(2026, 3, 4))] == 0)           // nothing done
        #expect(y.levels[index(today + 1)] == nil)               // still to come
        #expect(y.doneToday == 1 && y.habits == 2)

        let runId = run.id
        let one = try await s.db.read { try YearDots.load($0, today: today, habit: runId) }
        #expect(one.levels[index(Day(2026, 3, 2))] == 1 && one.habits == 1)
        let bare = try await s.db.read { try YearDots.load($0, today: today, yearOnly: true) }
        #expect(bare.levels[index(Day(2026, 1, 5))] == 1)
    }
}

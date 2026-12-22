import Foundation
import SwiftUI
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

    /// Every look places every day once, inside the box, also in a leap year.
    @Test(arguments: [2027, 2028]) func everyDayHasItsPlace(year: Int) {
        let first = Day(year, 1, 1), days = Day(year + 1, 1, 1) - first
        for box in [CGSize(width: 126, height: 126), CGSize(width: 306, height: 104), CGSize(width: 306, height: 300)] {
            let side = min(box.width, box.height)
            let all: [[CGRect?]] = [
                YearPlace.classic(days: days, in: box),
                YearPlace.calendar(first: first, days: days, cols: box.width > box.height ? 6 : 4, label: 15, in: box).cells,
                YearPlace.spokes(first: first, days: days, in: side),
                YearPlace.ring(count: 53, in: side),
            ]
            for (n, cells) in all.enumerated() {
                let dots = cells.compactMap { $0 }
                #expect(dots.count == (n == 3 ? 53 : days))
                #expect(Set(dots.map { "\($0.midX.rounded(.down)) \($0.midY)" }).count == dots.count)
                #expect(dots.allSatisfy { CGRect(origin: .zero, size: box).insetBy(dx: -0.01, dy: -0.01).contains($0) })
            }
        }
        for month in 1...12 {
            let today = Day(year, month, 1)
            let dots = YearPlace.month(of: today, days: days, in: CGSize(width: 126, height: 99)).compactMap { $0 }
            #expect(dots.count == today.lengthOfMonth && dots.allSatisfy { $0.maxY <= 99 && $0.maxX <= 126 })
        }
    }

    @Test func newYearStartsEmpty() {
        let old = YearDots.blank(today: Day(2026, 12, 31), yearOnly: true), new = YearDots.blank(today: Day(2027, 1, 1), yearOnly: true)
        #expect(old.dayOfYear == 365 && old.levels.allSatisfy { $0 == 1 })
        #expect(new.dayOfYear == 1 && new.levels.compactMap { $0 }.count == 1)
        #expect(new.weeks.levels.count == 53 && new.weeks.now == 0)
        #expect(YearDots.blank(today: Day(2028, 12, 31), yearOnly: false).days == 366)
    }

    @Test func tonesFollowTheShareDone() {
        #expect(YearTone(nil) == .future && YearTone(0) == .missed && YearTone(1) == .done)
        #expect(YearTone(0.1) == .part(1) && YearTone(0.5) == .part(2) && YearTone(0.95) == .part(3))
    }

    @Test func anArchivedHabitSharesItsOwnYear() async throws {
        let s = try HabitStore(path: nil)
        var old = Tracker(name: "Old", icon: "book-open"), other = Tracker(name: "Other", icon: "book-open")
        old.archived = true
        old = try await s.save(old)
        other = try await s.save(other)
        try await s.setValue(1, of: old.id!, on: Day(2026, 3, 2))
        let id = old.id, today = self.today
        #expect(try await s.db.read { try YearDots.load($0, today: today, habit: id) }.shown == 1)
    }

    @Test func januaryOffersTheYearJustFinished() {
        let full = YearDots.sample(today: Day(2026, 12, 31)), new = YearDots.blank(today: Day(2027, 1, 5), yearOnly: false)
        #expect(YearDots.toShare([full, new], today: Day(2027, 1, 5)) == 2026)
        #expect(YearDots.toShare([new], today: Day(2027, 1, 5)) == 2027)
        #expect(YearDots.toShare([full, new], today: Day(2027, 2, 1)) == 2027)
    }

    /// The pictures come out at the size the apps ask for, and the month rows stay inside.
    @MainActor @Test func sharedPictures() {
        for (size, pixels) in [(ShareSize.story, 1920), (.post, 1350)] {
            for layout in ShareLayout.allCases {
                let r = ImageRenderer(content: ShareYearCard(year: .sample(), habit: nil, streak: 0, layout: layout, size: size,
                                                             p: .resolve(.dark, dots: .round, scheme: .dark, accented: false)))
                r.scale = 3
                #expect(r.cgImage?.width == 1080 && r.cgImage?.height == pixels)
            }
        }
        let box = CGSize(width: 304, height: 240)
        let rows = YearPlace.rows(first: Day(2028, 1, 1), days: 366, label: 32, in: box).cells.compactMap { $0 }
        #expect(rows.count == 366 && rows.allSatisfy { CGRect(origin: .zero, size: box).contains($0) })
    }
}

@MainActor struct MembershipTests {
    @Test func saysWhatHappensNext() {
        func status(ends: Date? = .now, renews: Bool = true, trial: Bool = false) -> String? {
            Store.Membership(since: nil, ends: ends, renews: renews, trial: trial, billingIssue: false, play: false).status
        }
        #expect(status(ends: nil) == nil)
        #expect(status()?.hasPrefix("Renews ") == true)
        #expect(status(renews: false)?.hasPrefix("Ends ") == true)
        #expect(status(trial: true)?.hasPrefix("Free trial ends ") == true)
        #expect(status(renews: false, trial: true)?.hasPrefix("Free trial ends ") == true)
    }
}

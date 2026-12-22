import Foundation
import GRDB
import Testing
import HabitDomain
@testable import HabitData

@Suite struct StoreTests {
    let today = Day(2026, 10, 15)

    func store() throws -> HabitStore { try HabitStore(path: nil) }

    @Test func schemaMatchesRoomVersion8() throws {
        let s = try store()
        try s.db.read { db in
            #expect(try Int32.fetchOne(db, sql: "PRAGMA user_version") == 8)
            #expect(try String.fetchOne(db, sql: "SELECT identity_hash FROM room_master_table WHERE id = 42") == Schema.roomIdentityHash)
            let cols = try db.columns(in: "tracker").map(\.name)
            #expect(cols == ["id", "name", "icon", "color", "type", "dailyTarget", "unit", "direction", "sortOrder", "archived", "createdAt", "cue", "identity", "reminder", "schedule", "uuid", "updatedAt"])
            #expect(try Schema.accepts(db))
        }
    }

    @Test func raisingTheDailyGoalKeepsDoneDaysDone() async throws {
        let s = try store()
        var water = try await s.save(Tracker(name: "Water", icon: "drop"))
        try await s.setValue(1, of: water.id!, on: today.advanced(by: -1))
        try await s.toggleRest(water.id!, on: today.advanced(by: -2))
        water.dailyTarget = 3
        water = try await s.save(water)
        #expect(try await s.value(of: water.id!, on: today.advanced(by: -1)) == 3) // still done
        #expect(try await s.value(of: water.id!, on: today.advanced(by: -2)) == Entry.rest) // rest day untouched
        water.dailyTarget = 1
        water = try await s.save(water) // lowering changes nothing: 3 ≥ 1 is still done
        #expect(try await s.value(of: water.id!, on: today.advanced(by: -1)) == 3)
    }

    @Test func quickTogglesAndCounts() async throws {
        let s = try store()
        let read = try await s.save(Tracker(name: "Read", icon: "book-open"))
        try await s.quick(read, on: today)
        #expect(try await s.value(of: read.id!, on: today) == 1)
        try await s.quick(read, on: today)
        #expect(try await s.value(of: read.id!, on: today) == 0)

        var water = Tracker(name: "Water", icon: "drop")
        water.dailyTarget = 3
        water = try await s.save(water)
        for _ in 0..<3 { try await s.quick(water, on: today) }
        #expect(try await s.value(of: water.id!, on: today) == 3)
        try await s.quick(water, on: today) // done: back to 0
        #expect(try await s.value(of: water.id!, on: today) == 0)
        #expect(try await s.trackers().map(\.sortOrder) == [0, 1])
    }

    @Test func doneCounterClearsAndCompleteFillsTheDay() async throws {
        let s = try store()
        var glasses = Tracker(name: "Glasses", icon: "drop")
        glasses.type = .count
        glasses.dailyTarget = 8
        glasses = try await s.save(glasses)
        for _ in 0..<8 { try await s.quick(glasses, on: today) }
        try await s.quick(glasses, on: today) // done: back to 0, not a hidden 9
        #expect(try await s.value(of: glasses.id!, on: today) == 0)
        try await s.quick(glasses, on: today - 1)
        try await s.complete(glasses, on: today - 1) // "Complete yesterday" fills it, not +1
        #expect(try await s.value(of: glasses.id!, on: today - 1) == 8)
    }

    @Test func deletedHabitComesBackWithItsHistory() async throws {
        let s = try store()
        var t = Tracker(name: "Run", icon: "person-simple-run")
        t.reminder = ClockTime(7, 30)
        t.cue = "After coffee"
        t = try await s.save(t)
        try await s.quick(t, on: today - 1)
        try await s.saveNote(Note(trackerId: t.id!, date: today - 1, text: "5 km"))

        let item = try #require(try await s.delete(t))
        #expect(try await s.trackers().isEmpty)
        #expect(try await s.db.read { try Tombstone.fetchCount($0) } == 1)

        let back = try await s.restore(item)
        #expect(back.id == t.id)
        #expect(back.uuid == t.uuid)
        #expect(back.reminder == ClockTime(7, 30))
        #expect(back.cue == "After coffee")
        #expect(try await s.value(of: t.id!, on: today - 1) == 1)
        #expect(try await s.notes(of: t.id!).map(\.text) == ["5 km"])
        #expect(try await s.db.read { try Tombstone.fetchCount($0) } == 0)
        #expect(try await s.trash().isEmpty)
    }

    /// A trash copy written by the Android app (org.json, nulls left out) still restores.
    @Test func androidTrashSnapshotReads() throws {
        let old = #"{"habit":{"name":"Read","icon":"book","color":4281808175,"type":"BOOLEAN","dailyTarget":2,"unit":"","direction":"MORE_IS_BETTER","sortOrder":3,"archived":false,"createdAt":1700000000000,"reminder":27000,"deleted":false},"id":7,"days":[[20374,2]],"notes":[[20374,"good, \"quoted\""]]}"#
        let (t, days, notes) = try Trash.unpack(TrashedHabit(uuid: "u1", name: "Read", deletedAt: 0, data: old))
        #expect(t.id == 7)
        #expect(t.color == 0xFF37352F)
        #expect(t.dailyTarget == 2)
        #expect(t.reminder == ClockTime(7, 30))
        #expect(t.cue == nil)
        #expect(days(9) == [Entry(trackerId: 9, date: Day(epochDay: 20374), value: 2, updatedAt: days(9)[0].updatedAt)])
        #expect(notes(9).first?.text == "good, \"quoted\"")
    }

    @Test func recurringTaskMovesOn_oneOffCompletes() async throws {
        let s = try store()
        var weekly = Task(title: "Water plants")
        weekly.dueDate = today - 3
        weekly.repeat = Repeat.weekly([1, 5]).encode() // today is a Thursday: next is Friday
        weekly = try await s.save(weekly)
        let moved = try await s.complete(weekly, today: today)
        #expect(moved.done == false)
        #expect(moved.dueDate == Day(2026, 10, 16))

        let once = try await s.save(Task(title: "Call mom"))
        #expect(try await s.complete(once, today: today).done)
        #expect(try await s.db.read { try HabitStore.openTasks(in: $0) }.map(\.title) == ["Water plants"])
    }

    /// A backup file written by the Android app opens here, and one we write opens there (same schema).
    @Test func doneHistoryIsOneOffNewestFirst_andReopens() async throws {
        let s = try store()
        let older = try await s.complete(try await s.save(Task(title: "Older")), today: today)
        let olderId = older.id!
        try await s.db.write { try $0.execute(sql: "UPDATE task SET completedAt = completedAt - 86400000 WHERE id = ?", arguments: [olderId]) }
        var newer = try await s.save(Task(title: "Newer"))
        newer = try await s.complete(newer, today: today)
        var repeating = Task(title: "Water plants")
        repeating.repeat = Repeat.daily.encode()
        repeating.dueDate = today
        repeating.done = true // a repeating task never sits in the history
        _ = try await s.save(repeating)

        let done = try await s.db.read { try HabitStore.doneTasks(in: $0, limit: 30) }
        #expect(done.map(\.title) == ["Newer", "Older"])
        #expect(try await s.db.read { try HabitStore.doneTaskCount(in: $0) } == 2)
        #expect(try await s.db.read { try HabitStore.doneTasks(in: $0, limit: 1) }.map(\.title) == ["Newer"])

        let back = try await s.reopen(newer)
        #expect(!back.done && back.completedAt == nil)
        #expect(try await s.db.read { try HabitStore.openTasks(in: $0) }.map(\.title).contains("Newer"))
        #expect(try await s.db.read { try HabitStore.doneTaskCount(in: $0) } == 1)
    }

    @Test func activeDaysCountsDistinctCheckedDays() async throws {
        let s = try store()
        let read = try await s.save(Tracker(name: "Read", icon: "book-open"))
        let run = try await s.save(Tracker(name: "Run", icon: "person-simple-run"))
        try await s.quick(read, on: today)
        try await s.quick(run, on: today)
        try await s.quick(read, on: today - 1)
        #expect(try await s.activeDays() == 2)
    }

    @Test func androidBackupFileOpens() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let android = dir.appendingPathComponent("habits-2026-10-15.db")
        // What Room leaves on disk: its tables, its master table and user_version 8, no GRDB bookkeeping.
        let q = try DatabaseQueue(path: android.path)
        try await q.write { db in
            for sql in Schema.statements { try db.execute(sql: sql) }
            try db.execute(sql: "PRAGMA user_version = 8")
            try db.execute(sql: "INSERT INTO tracker (name, icon, color, type, dailyTarget, unit, direction, sortOrder, archived, createdAt, uuid) VALUES ('Read', 'book-open', 0, 'BOOLEAN', 1, '', 'MORE_IS_BETTER', 0, 0, 1, 'abc')")
            try db.execute(sql: "INSERT INTO entry (trackerId, date, value) VALUES (1, \(today.epochDay), 1)")
        }
        #expect(HabitStore.isBackup(android))

        let s = try HabitStore(path: android.path)
        #expect(try await s.trackers().map(\.name) == ["Read"])
        #expect(try await s.db.read { try Int32.fetchOne($0, sql: "PRAGMA user_version") } == 8)

        // Exporting while a live query is open (as in the app) still works.
        let live = _Concurrency.Task { for try await _ in s.observe({ try Tracker.fetchCount($0) }) {} }
        defer { live.cancel() }
        try await _Concurrency.Task.sleep(for: .milliseconds(50))
        let copy = dir.appendingPathComponent("export.db")
        try s.export(to: copy)
        #expect(HabitStore.isBackup(copy))
        #expect(!FileManager.default.fileExists(atPath: copy.path + "-shm"))
        #expect(!HabitStore.isBackup(dir.appendingPathComponent("missing.db")))
    }

    @Test func aRestoreReplacesEverythingWhileTheAppReads() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("backup.db")
        let old = try store()
        try await old.save(Tracker(name: "From the backup", icon: "x"))
        try old.export(to: file)

        let path = dir.appendingPathComponent("live.db").path
        let s = try HabitStore(path: path)
        try await s.save(Tracker(name: "Here now", icon: "x"))
        let widget = try HabitStore(path: path) // another connection, as the widget's
        _ = try await widget.trackers()
        let live = _Concurrency.Task { for try await _ in s.observe({ try Tracker.fetchCount($0) }) {} }
        defer { live.cancel() }

        let backup = try HabitStore.openBackup(file)
        try FileManager.default.removeItem(at: file) // pruned by the "before restore" copy
        try s.replaceAll(with: backup)
        #expect(try await s.trackers().map(\.name) == ["From the backup"])
        #expect(try await widget.trackers().map(\.name) == ["From the backup"])
        try await widget.save(Tracker(name: "After", icon: "x")) // still writable, still WAL
        #expect(try await s.trackers().count == 2)
        #expect(try await s.db.read { try String.fetchOne($0, sql: "PRAGMA journal_mode") } == "wal")
        #expect(try await HabitStore(path: path).trackers().count == 2)
    }

    @Test func aDamagedBackupIsRefused() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let s = try store()
        for i in 0..<60 { try await s.save(Tracker(name: "Habit \(i)", icon: "x")) }
        let file = dir.appendingPathComponent("backup.db")
        try s.export(to: file)
        // Cut short, as by a broken download: the header still reads as a HabitDots file.
        let whole = try Data(contentsOf: file)
        try whole.prefix(whole.count / 2).write(to: file)
        #expect(throws: (any Error).self) { try HabitStore.openBackup(file) }
        try Data("not a database".utf8).write(to: file)
        #expect(throws: (any Error).self) { try HabitStore.openBackup(file) }
    }

    /// The one calculation behind the card, the page and the widgets.
    @Test func statsStepOverRestAndCapProgress() {
        var t = Tracker(name: "Water", icon: "x")
        t.dailyTarget = 2
        func e(_ ago: Int, _ v: Int) -> Entry { Entry(trackerId: 1, date: today - ago, value: v) }
        // Today half done; yesterday over the target; a rest day; then 300 done days in a row.
        let s = HabitStats(t, entries: [e(0, 1), e(1, 3), e(2, Entry.rest)] + (3..<303).map { e($0, 2) }, today: today)
        #expect(s.progress[today] == 0.5 && s.progress[today - 1] == 1 && s.progress[today - 2]! < 0)
        #expect(s.todayCount == 1)
        #expect(!s.done.contains(today) && s.rest == [today - 2])
        #expect(s.currentStreak == 301 && s.bestStreak == 301)
        #expect(!s.offToday && !s.mustNotMiss(since: today - 400))
        #expect(HabitStats(t, entries: [e(0, Entry.rest)], today: today).offToday)
    }
}

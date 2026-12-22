import HabitData
import HabitDomain

/// Sample habits with a few months of history, for screenshots and the simulator (`-demo` launch argument).
/// Only fills an empty database.
enum Demo {
    static func seed(_ store: HabitStore, today: Day) async throws {
        guard try await store.trackers(includeArchived: true).isEmpty else { return }
        // Open tasks, then two done today: enough for a full Inbox in the store screenshots.
        let tasks: [(String, Int?, ClockTime?, Repeat?, Bool)] = [
            ("Renew passport", -1, nil, nil, false), ("Call mom", 0, ClockTime(18, 0), nil, false),
            ("Water the plants", 0, nil, .weekly([1, 4]), false), ("Buy running shoes", 0, nil, nil, false),
            ("Send the invoice", 1, ClockTime(10, 0), nil, false), ("Book a dentist visit", 3, nil, nil, false),
            ("Plan the weekend trip", 5, nil, nil, false), ("Read Atomic Habits notes", nil, nil, nil, false),
            ("Pay the internet bill", 0, nil, nil, true), ("Reply to Sara", 0, nil, nil, true),
        ]
        for (title, offset, time, rule, done) in tasks {
            var t = Task(title: title)
            t.dueDate = offset.map { today + $0 }
            t.dueTime = time
            t.repeat = rule?.encode()
            let saved = try await store.save(t)
            if done { _ = try await store.complete(saved, today: today) }
        }
        let habits: [(String, String, String?, Int, Double)] = [
            ("Drink water", "drop", "8 glasses through the day", 8, 0.85),
            ("Read 20 pages", "book-open", "Before bed", 1, 0.7),
            ("Morning run", "person-simple-run", nil, 1, 0.55),
            ("Meditate", "flower-lotus", "10 quiet minutes", 1, 0.8),
        ]
        var seed: UInt64 = 42
        func roll() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 11) / Double(1 << 53) }
        for (name, icon, cue, target, rate) in habits {
            var t = Tracker(name: name, icon: icon)
            t.cue = cue
            t.dailyTarget = target
            t.createdAt = Int64((today - 180).epochDay) * 86_400_000
            t = try await store.save(t)
            for ago in 1...180 where roll() < rate {
                try await store.setValue(target, of: t.id!, on: today - ago)
            }
            // Today half done, so the screenshots show checked boxes and a counted habit in progress.
            if icon == "book-open" || icon == "flower-lotus" { try await store.setValue(target, of: t.id!, on: today) }
            if icon == "drop" { try await store.setValue(5, of: t.id!, on: today) }
            if icon == "book-open" {
                try await store.saveNote(Note(trackerId: t.id!, date: today - 1, text: "Finished the chapter on habit stacking. Reading after tea works."))
                try await store.saveNote(Note(trackerId: t.id!, date: today - 9, text: "Skipped: long day. Never miss twice."))
            }
        }
    }
}

#if DEBUG
import Foundation

/// `-typedemo "Call mom tomorrow 14:30|..."`: opens the add sheet, types each line a key at a time and
/// sends it, one after another. For screen recordings of the natural input and the flight.
@MainActor enum TypeDemo {
    static var lines: [String] = []
    static var active: Bool { ProcessInfo.processInfo.arguments.contains("-typedemo") }
    /// Opens the add sheet for the next line.
    static var open: (() -> Void)?
    static func pop() -> String? { lines.isEmpty ? nil : lines.removeFirst() }
}
#endif

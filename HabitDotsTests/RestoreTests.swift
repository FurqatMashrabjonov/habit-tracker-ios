import Foundation
import Testing
import HabitData
@testable import HabitDots

/// Restore through the app's model, with the automatic backups it writes on the way.
@MainActor
@Suite(.serialized) struct RestoreTests {
    private func clear() { for c in Backups.list() { try? FileManager.default.removeItem(at: c.url) } }

    /// With five backups kept, the "before restore" copy prunes the oldest: the very one picked here.
    @Test func theOldestBackupRestoresAndCanBeUndone() async throws {
        clear()
        defer { clear() }
        let old = try HabitStore(path: nil)
        try await old.save(Tracker(name: "Old", icon: "x"))
        for i in 0..<Backups.keep {
            let url = try Backups.save(old, kind: "auto-\(i)")
            try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: Double(i - 100) * 86_400)], ofItemAtPath: url.path)
        }
        let model = AppModel(store: try HabitStore(path: nil))
        try await model.store.save(Tracker(name: "Now", icon: "x"))

        try model.restore(from: try #require(Backups.list().last).url)
        #expect(try await model.store.trackers().map(\.name) == ["Old"])

        // Undo: the "before restore" copy brings the replaced data back.
        try model.restore(from: try #require(Backups.list().first).url)
        #expect(try await model.store.trackers().map(\.name) == ["Now"])
    }

    @Test func aBadFileChangesNothing() async throws {
        clear()
        defer { clear() }
        let model = AppModel(store: try HabitStore(path: nil))
        try await model.store.save(Tracker(name: "Now", icon: "x"))
        let bad = FileManager.default.temporaryDirectory.appendingPathComponent("bad.db")
        try Data("not a database".utf8).write(to: bad)
        #expect(throws: (any Error).self) { try model.restore(from: bad) }
        #expect(try await model.store.trackers().map(\.name) == ["Now"])
        #expect(Backups.list().isEmpty)
    }
}

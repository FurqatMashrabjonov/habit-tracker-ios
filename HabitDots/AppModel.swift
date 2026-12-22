import UserNotifications
import Foundation
import GRDB
import HabitData
import HabitDesign
import HabitDomain
import Observation
import WidgetKit

/// A habit as the home screen shows it: progress per day (value / target), today's count, streak.
struct HabitRow: Identifiable, Equatable, Sendable {
    let tracker: Tracker
    let progress: [Day: Double]
    let todayCount: Int
    let streak: Int
    let mustNotMiss: Bool
    /// Today is a rest day.
    var resting = false
    var id: Int64 { tracker.id ?? 0 }
    /// A rest day reads as 0 here; the dot wall reads the raw -1 from `progress` to draw its dash.
    func progress(on day: Day) -> Double { max(progress[day] ?? 0, 0) }
}

/// The app's state, like Android's TodayViewModel: one live query over habits and their days,
/// re-run on any write (also from the widget).
@MainActor
@Observable
final class AppModel {
    let store: HabitStore
    private(set) var rows: [HabitRow]? = nil { didSet { remindersChanged(.habits); milestone(after: oldValue) } }
    private(set) var today = Day.today
    private(set) var tasks: [Task] = [] { didSet { remindersChanged(.tasks) } }
    /// The Inbox history: one-off tasks done, newest first, a page at a time, and how many there are.
    private(set) var doneTasks: [Task] = []
    private(set) var doneCount = 0
    private var doneLimit = AppModel.donePage { didSet { observeDone() } }
    private static let donePage = 30
    private var doneObserver: _Concurrency.Task<Void, Never>?
    /// A habit to show on top of the home screen (a tapped reminder; later widgets and deep links).
    var openHabit: Int64?
    private var reminderJob: _Concurrency.Task<Void, Never>?
    private var observers: [_Concurrency.Task<Void, Never>] = []

    init(store: HabitStore) { self.store = store }

    nonisolated static var databasePath: String { Shared.databasePath }

    /// The one model, also reached by notification actions. nil while the database can't be opened (the
    /// phone woke the app before its first unlock, or the storage is full): then nothing may run on an
    /// empty stand-in, or sync and reminders would act on it.
    static private(set) var shared: AppModel? = open()

    /// Tries again after a failed open; the data itself is never touched.
    static func retry() { if shared == nil { shared = open() } }

    private static func open() -> AppModel? {
        do {
            #if DEBUG
            let args = CommandLine.arguments
            if args.contains("-dbfail"), fails < 2 { fails += 1; throw CocoaError(.fileReadNoPermission) }
            if args.contains("-fresh") { ReminderSetup.clearTasks(); return AppModel(store: try HabitStore(path: nil)) }
            #endif
            return AppModel(store: try HabitStore(path: databasePath))
        } catch {
            Fault.report(error, "open the database")
            return nil
        }
    }
    #if DEBUG
    /// Test hooks. -dbfail: the opens at launch fail, to see that screen. -fresh: a throwaway database.
    private static var fails = 0
    #endif

    /// Every write from a tap: a failure is reported and said, never dropped.
    private func write(_ doing: StaticString, failed: String = "Couldn't save. Please try again.", _ work: @escaping @MainActor () async throws -> Void) {
        _Concurrency.Task {
            do { try await work() } catch {
                Fault.report(error, doing)
                snack = Snack(text: failed)
            }
        }
    }

    /// Keeps one live query going into the model.
    private func follow<T: Sendable>(_ doing: StaticString, _ query: @escaping @Sendable (Database) throws -> T, _ take: @escaping @MainActor (AppModel, T) -> Void) -> _Concurrency.Task<Void, Never> {
        let store = store
        return _Concurrency.Task { [weak self] in
            do { for try await value in store.observe(query) { if let self { take(self, value) } } }
            catch is CancellationError {}
            catch { Fault.report(error, doing) }
        }
    }

    enum Change { case habits, tasks }
    /// What changed since the last refresh: only the widgets that show it are redrawn (as Android 1.2.1).
    private var pending: Set<Change> = []

    /// Any change to habits, days or tasks reschedules the reminders, once the burst of writes settles.
    /// nil: only the reminders changed (the evening check-in), no widget shows them.
    func remindersChanged(_ change: Change? = nil) {
        if let change { pending.insert(change) }
        reminderJob?.cancel()
        let store = store, day = today
        reminderJob = _Concurrency.Task {
            try? await _Concurrency.Task.sleep(for: .milliseconds(500))
            guard !_Concurrency.Task.isCancelled else { return }
            await Reminders.rebuild(store, today: day)
            let changed = pending
            pending = []
            for kind in Widgets.kinds(for: changed) { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
            Sync.shared.request()
        }
    }

    /// History the cards draw; a year of weeks is more than any phone shows.
    nonisolated static let historyDays = 400

    func start() async {
        if ProcessInfo.processInfo.arguments.contains("-demo") {
            UserDefaults.standard.set(true, forKey: "onboarded")
            try? await Demo.seed(store, today: today)
        }
        #if DEBUG
        await remindSoon()
        #endif
        observe()
        _Concurrency.Task {
            do { try await Backups.runIfDue(store) } catch { Fault.report(error, "weekly backup") }
            // Settings promises 30 days.
            do { try await store.purgeTrash() } catch { Fault.report(error, "empty the trash") }
        }
        // A new day re-runs the queries with the new date (midnight, time zone change).
        for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged) {
            today = .today
            observe()
        }
    }

    /// (Re)starts the live queries for the current database and day. Also on returning to the app:
    /// a widget's check is written by another process, which these queries don't see on their own.
    func observe() {
        observers.forEach { $0.cancel() }
        let day = today
        observers = [
            follow("read habits", { try Self.load($0, today: day) }) { $0.rows = $1 },
            follow("read tasks", { try HabitStore.openTasks(in: $0) }) { $0.tasks = $1 },
        ]
        observeDone()
    }

    private func observeDone() {
        doneObserver?.cancel()
        let limit = doneLimit
        doneObserver = follow("read done tasks", { (try HabitStore.doneTasks(in: $0, limit: limit), try HabitStore.doneTaskCount(in: $0)) }) {
            ($0.doneTasks, $0.doneCount) = $1
        }
    }

    /// The end of the loaded history came into view: load the next page.
    func moreDone() { if doneTasks.count >= doneLimit { doneLimit += Self.donePage } }

    func reopen(_ task: Task) { write("reopen a task") { [store] in try await store.reopen(task) } }

    /// Replaces every habit, day and note with a backup file (from this app or the Android one).
    /// The current data is saved to the automatic backups first, so a wrong pick can be undone; if that
    /// or anything else fails, nothing here has changed.
    func restore(from url: URL) throws {
        let backup = try HabitStore.openBackup(url) // before the save below: it may prune this very file
        try Backups.save(store, kind: "before-restore-\(Int(Date().timeIntervalSince1970))")
        try store.replaceAll(with: backup)
        // Task ids are the old database's; its styles would land on other tasks.
        ReminderSetup.clearTasks()
        taskStyles = [:]
        Sync.shared.reset() // the restored habits go up to the account on the next sync
        observe()
    }

    nonisolated static func load(_ db: Database, today: Day) throws -> [HabitRow] {
        let trackers = try HabitStore.trackers(in: db)
        let from = today - historyDays
        let entries = try Entry.filter(Column("date") >= from).fetchAll(db)
        let byHabit = Dictionary(grouping: entries, by: \.trackerId)
        return trackers.map { t in
            let mine = byHabit[t.id ?? -1] ?? []
            var progress: [Day: Double] = [:]
            for e in mine { progress[e.date] = min(Double(e.value) / Double(t.target), 1) } // a rest day stays negative: the dot wall's dash
            let done = Set(mine.filter { t.isDone($0.value) }.map(\.date))
            let rule = t.rule
            let rest = mine.restDays
            let skip: Skip = { rule.skip($0, done: done, today: today, rest: rest) }
            let created = Day.from(millis: t.createdAt)
            return HabitRow(
                tracker: t, progress: progress,
                todayCount: max(mine.first { $0.date == today }?.value ?? 0, 0),
                streak: currentStreak(done, today: today, skip: skip),
                mustNotMiss: mustNotMissToday(done, today: today, since: max(created, from), skip: skip),
                resting: rest.contains(today)
            )
        }
    }

    /// Quiet and Loud tasks by id (Normal isn't kept): the Inbox marks them.
    private(set) var taskStyles = ReminderSetup.taskStyles()
    func save(_ task: Task, style: ReminderStyle) {
        write("save a task", failed: "Couldn't save “\(task.title)”. Please try again.") { [self] in
            guard let id = try await store.save(task).id else { return }
            ReminderSetup.setTask(id, style)
            taskStyles = ReminderSetup.taskStyles()
            remindersChanged(.tasks) // a new style alone changes no row
        }
    }
    func delete(_ task: Task) {
        // Its "done · Undo" would save the old copy back: the deleted task would return.
        if snack?.task != nil && snack?.task == task.id { snack = nil }
        write("delete a task") { [store] in try await store.delete(task) }
    }
    func complete(_ task: Task) {
        write("complete a task") { [store, today] in try await store.complete(task, today: today) }
        snack = Snack(text: "“\(task.title)” done", task: task.id) { [self] in
            write("undo a task") { [store] in try await store.save(task) }
        }
    }

    /// A short message over the bottom of the home screen with Undo, as on Android.
    struct Snack: Identifiable {
        let id = UUID()
        let text: String
        /// The task its Undo brings back, so deleting that task drops the snack.
        var task: Int64? = nil
        /// nil: a plain message without the Undo button.
        var undo: (@MainActor () -> Void)?
    }
    /// Goes away by itself after 5 s. The timer lives here, not on the snack's view: a view's task
    /// could be dropped while a sheet or another screen was over it, leaving the snack up for good.
    var snack: Snack? {
        didSet {
            snackTimer?.cancel()
            guard let id = snack?.id else { return }
            snackTimer = _Concurrency.Task { [weak self] in
                try? await _Concurrency.Task.sleep(for: .seconds(5))
                guard !_Concurrency.Task.isCancelled, let self, self.snack?.id == id else { return }
                self.snack = nil
            }
        }
    }
    @ObservationIgnored private var snackTimer: _Concurrency.Task<Void, Never>?

    /// Streak lengths worth a word on the home screen.
    private static let milestones: Set<Int> = [7, 30, 50, 100, 200, 365]

    /// A streak reaching a milestone while the app is open: a line at the bottom and a stronger buzz.
    /// Only an increase between two reads counts, so opening the app on day 30 doesn't celebrate again.
    private func milestone(after old: [HabitRow]?) {
        guard let old, let rows else { return }
        let before = Dictionary(old.map { ($0.id, $0.streak) }, uniquingKeysWith: { a, _ in a })
        guard let hit = rows.first(where: { r in (before[r.id]).map { r.streak > $0 } == true && Self.milestones.contains(r.streak) }) else { return }
        Haptics.done()
        snack = Snack(text: "\(hit.streak) days in a row: \(hit.tracker.name). Keep going.")
    }

    /// Deletes with Undo; Settings › Recently deleted keeps it for 30 days after that.
    func delete(_ t: Tracker) {
        write("delete a habit") { [self] in
            guard let item = try await store.delete(t) else { return }
            snack = Snack(text: "“\(t.name)” deleted") { [self] in write("undo a delete") { [store] in try await store.restore(item) } }
        }
    }

    func archive(_ t: Tracker, _ archived: Bool = true) {
        var t = t
        t.archived = archived
        write("archive a habit") { [t, store] in try await store.save(t) }
    }

    /// Blank text removes the note.
    func saveNote(_ text: String, of t: Tracker, on day: Day) {
        guard let id = t.id else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        write("save a note") { [store] in
            if trimmed.isEmpty { try await store.deleteNote(of: id, on: day) }
            else { try await store.saveNote(Note(trackerId: id, date: day, text: trimmed)) }
        }
    }

    /// A new habit order, top to bottom, after a drag on the home screen.
    func reorder(_ ids: [Int64]) { write("reorder habits") { [store] in try await store.reorder(ids) } }

    func toggleRest(_ t: Tracker, on day: Day? = nil) {
        guard let id = t.id else { return }
        write("toggle a rest day") { [store, today] in try await store.toggleRest(id, on: day ?? today) }
    }

    func toggle(_ t: Tracker, on day: Day? = nil) {
        write("check a habit") { [store, today] in try await store.quick(t, on: day ?? today) }
    }

    func complete(_ t: Tracker, on day: Day) {
        write("complete a day") { [store] in try await store.complete(t, on: day) }
    }
}

/// Widget kinds by what they draw.
enum Widgets {
    static let habitKinds = ["habit", "checklist", "year"]
    static let taskKinds = ["inbox"]
    static func kinds(for changes: Set<AppModel.Change>) -> [String] {
        (changes.contains(.habits) ? habitKinds : []) + (changes.contains(.tasks) ? taskKinds : [])
    }
}

#if DEBUG
extension AppModel {
    /// Test hook, -remindSoon: Drink water (demo: 5 of 8 done) gets 5 past times and 3 coming ones,
    /// the first in about a minute (Normal); Morning run rings Loud then too, the task "Call mom" a minute
    /// later. Asks both permissions.
    func remindSoon() async {
        guard CommandLine.arguments.contains("-remindSoon") else { return }
        let next = Calendar.current.dateComponents([.hour, .minute], from: Date().addingTimeInterval(60))
        let m = (next.hour ?? 0) * 60 + (next.minute ?? 0)
        func at(_ plus: Int) -> ClockTime { ClockTime(secondOfDay: ((m + plus) % 1440) * 60) }
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        _ = await Alarms.askPermission()
        guard let rows = try? await store.db.read({ try Tracker.fetchAll($0, sql: "SELECT * FROM tracker ORDER BY id") }) else { return }
        let loud = !CommandLine.arguments.contains("-noLoud")
        for var t in rows {
            switch t.name {
            case "Drink water":
                let times = (1...5).map { ClockTime(0, $0) } + [at(0), at(3), at(4)]
                ReminderSetup.set(ReminderSetup(times: times, style: .normal), for: t.uuid)
                t.reminder = times.first
            case "Morning run" where loud:
                ReminderSetup.set(ReminderSetup(times: [at(0), at(2)], style: .loud), for: t.uuid)
                t.reminder = at(0)
            default: continue
            }
            _ = try? await store.save(t)
        }
        let mom = try? await store.db.read { try Task.fetchOne($0, sql: "SELECT * FROM task WHERE title = 'Call mom'") }
        if loud, var call = mom, let id = call.id {
            call.dueDate = today
            call.dueTime = at(1)
            _ = try? await store.save(call)
            ReminderSetup.setTask(id, .loud)
        }
        await Reminders.rebuild(store, today: today)
    }
}
#endif

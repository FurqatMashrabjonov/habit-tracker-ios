import Foundation
import GRDB
import HabitData
import HabitDesign
import HabitDomain
import Observation

/// A habit as the home screen shows it: progress per day (value / target), today's count, streak.
struct HabitRow: Identifiable, Equatable, Sendable {
    let tracker: Tracker
    let progress: [Day: Double]
    let todayCount: Int
    let streak: Int
    let mustNotMiss: Bool
    /// Today is a rest day.
    var resting = false
    /// Nothing to do today: an off or rest day, or the week's quota is met.
    var off = false
    var id: Int64 { tracker.id ?? 0 }
    /// A rest day reads as 0 here; the dot wall reads the raw -1 from `progress` to draw its dash.
    func progress(on day: Day) -> Double { max(progress[day] ?? 0, 0) }

    /// Streak lengths worth a celebration.
    static let milestones: Set<Int> = [7, 30, 50, 100, 200, 365]

    /// What just happened between two reads: the check that finished the day, and a streak that reached a
    /// milestone. Only a habit turning done counts, so deleting the last open one or opening the app doesn't.
    static func news(_ old: [HabitRow], _ new: [HabitRow], today: Day) -> (dayDone: Bool, milestone: HabitRow?) {
        let before = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let fresh = new.contains { r in r.progress(on: today) >= 1 && (before[r.id]).map { $0.progress(on: today) < 1 } == true }
        return (fresh && new.allSatisfy { $0.progress(on: today) >= 1 || $0.off },
                new.first { r in (before[r.id]).map { r.streak > $0.streak } == true && milestones.contains(r.streak) })
    }
}

/// The app's state, like Android's TodayViewModel: one live query over habits and their days,
/// re-run on any write (also from the widget).
@MainActor
@Observable
final class AppModel {
    let store: HabitStore
    private(set) var rows: [HabitRow]? = nil { didSet { remindersChanged(.habits); celebrate(after: oldValue) } }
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
            if args.contains("-fresh") { ReminderSetup.clearTasks(); InboxPlan().save(); return AppModel(store: try HabitStore(path: nil)) }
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

    /// Keeps one live query going into the model; `take`'s Bool is true for the value it starts with.
    private func follow<T: Sendable>(_ doing: StaticString, _ query: @escaping @Sendable (Database) throws -> T, _ take: @escaping @MainActor (AppModel, T, Bool) -> Void) -> _Concurrency.Task<Void, Never> {
        let store = store
        return _Concurrency.Task { [weak self] in
            var first = true
            do {
                for try await value in store.observe(query) {
                    if let self { take(self, value, first) }
                    first = false
                }
            }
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
            if changed.contains(.habits) { WidgetKind.reload(WidgetKind.habits) }
            if changed.contains(.tasks) { WidgetKind.reload(WidgetKind.tasks) }
            if !changed.isEmpty { Sync.shared.request() }
        }
    }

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
            // Back in the app with nothing changed: no redraw and no widget reload, only the reminders
            // (allowed in iOS Settings meanwhile, or a new day). Later values always count: a deleted
            // done task changes the Inbox widget but not the open tasks.
            follow("read habits", { try Self.load($0, today: day) }) { if $2, $0.rows == $1 { $0.remindersChanged() } else { $0.rows = $1 } },
            follow("read tasks", { try HabitStore.openTasks(in: $0) }) { if !$2 || $0.tasks != $1 { $0.tasks = $1 } },
        ]
        observeDone()
    }

    private func observeDone() {
        doneObserver?.cancel()
        let limit = doneLimit
        doneObserver = follow("read done tasks", { (try HabitStore.doneTasks(in: $0, limit: limit), try HabitStore.doneTaskCount(in: $0)) }) {
            if !$2 || $0.doneTasks != $1.0 || $0.doneCount != $1.1 { ($0.doneTasks, $0.doneCount) = $1 }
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
        plan = InboxPlan()
        Sync.shared.reset() // the restored habits go up to the account on the next sync
        observe()
    }

    nonisolated static func load(_ db: Database, today: Day) throws -> [HabitRow] {
        let trackers = try HabitStore.trackers(in: db)
        let from = today - HabitStats.days
        let byHabit = Dictionary(grouping: try Entry.filter(Column("date") >= from).fetchAll(db), by: \.trackerId)
        return trackers.map { t in
            let s = HabitStats(t, entries: byHabit[t.id ?? -1] ?? [], today: today)
            return HabitRow(tracker: t, progress: s.progress, todayCount: s.todayCount, streak: s.currentStreak,
                            mustNotMiss: s.mustNotMiss(since: max(Day.from(millis: t.createdAt), from)), resting: s.rest.contains(today), off: s.offToday)
        }
    }

    /// Loud tasks by id (Normal isn't kept): the Inbox marks them.
    private(set) var taskStyles = ReminderSetup.taskStyles()
    func save(_ task: Task, style: ReminderStyle) {
        write("save a task", failed: "Couldn't save “\(task.title)”. Please try again.") { [self] in
            guard let id = try await store.save(task).id else { return }
            ReminderSetup.setTask(id, style)
            taskStyles = ReminderSetup.taskStyles()
            remindersChanged(.tasks) // a new style alone changes no row
        }
    }
    /// This evening's tasks and the dragged order, on this phone only.
    var plan = InboxPlan.load() { didSet { if plan != oldValue { plan.save() } } }
    /// Puts a task off to another day or part of today, or drags it: `row` is its new section in order.
    func move(_ task: Task, to place: InboxPlace, row: [Int64]? = nil) {
        guard let id = task.id else { return }
        let before = plan, from = plan.place(task, today: today)
        // Dragged about inside Today, an overdue task keeps its date.
        let moved = from == place && row != nil ? task : InboxPlan.moved(task, to: place, today: today)
        plan.keep(only: Set(tasks.compactMap(\.id)))
        plan.move(id, to: place, today: today, row: row)
        if moved != task { write("move a task") { [store] in try await store.save(moved) } }
        guard from != place || moved != task else { return }
        let where_ = switch place {
        case .today: "Today"
        case .evening: "This evening"
        case .day(let d): Words.due(d, today: today)
        case .noDate: "No date"
        }
        snack = Snack(text: "Moved to \(where_)", task: id) { [self] in
            plan = before
            if moved != task { write("undo a move") { [store] in try await store.save(task) } }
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

    /// The day's habits all done: goes up once a day, the cards and a pill answer.
    private(set) var cheer = 0
    /// A streak at 7, 30, 50…: shown over everything until it's tapped away.
    var milestone: HabitRow?

    private func celebrate(after old: [HabitRow]?) {
        guard let old, let rows else { return }
        let d = UserDefaults.standard
        let (dayDone, hit) = HabitRow.news(old, rows, today: today)
        // Once a day, and once per streak length: unchecking and checking again doesn't replay it.
        let cheers = dayDone && d.integer(forKey: "cheeredDay") != today.epochDay
        let mark = hit.map { "\($0.tracker.uuid) \($0.streak) \(today.epochDay)" }
        let shows = hit != nil && d.string(forKey: "milestoneShown") != mark
        guard cheers || shows else { return }
        if cheers { d.set(today.epochDay, forKey: "cheeredDay") }
        if shows { d.set(mark, forKey: "milestoneShown") }
        _Concurrency.Task {
            try? await _Concurrency.Task.sleep(for: .seconds(0.6)) // the check and its burst first
            if cheers { cheer += 1; Haptics.cheer() }
            guard shows else { return }
            if cheers { try? await _Concurrency.Task.sleep(for: .seconds(1.2)) }
            milestone = hit
            Haptics.cheer()
        }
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

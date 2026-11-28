import AppIntents
import WidgetKit
import GRDB
import HabitData
import HabitDomain

// ---- Buttons on the widgets -----------------------------------------------------------------------

/// The check on a habit widget: +1 until done, then back to 0, the same one-tap rule as the app.
struct ToggleHabit: AppIntent {
    static let title: LocalizedStringResource = "Check habit"
    static let isDiscoverable = false
    @Parameter(title: "Habit") var id: Int

    init() {}
    init(id: Int64) { self.id = Int(id) }

    func perform() async throws -> some IntentResult {
        let store = try HabitStore(path: Shared.databasePath)
        let key = Int64(id)
        try await store.db.write { db in
            guard let t = try Tracker.fetchOne(db, key: key) else { return }
            try HabitStore.quick(in: db, t, id: key, on: .today)
        }
        // Every widget that shows habits, not just the tapped one: the checklist, a single habit and the year show the same day.
        for kind in ["habit", "checklist", "year"] { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
        await Nudge.refreshToday(store)
        return .result()
    }
}

/// The check on an Inbox row: done, or on to the next date when it repeats.
struct CompleteTask: AppIntent {
    static let title: LocalizedStringResource = "Complete task"
    static let isDiscoverable = false
    @Parameter(title: "Task") var id: Int

    init() {}
    init(id: Int64) { self.id = Int(id) }

    func perform() async throws -> some IntentResult {
        let store = try HabitStore(path: Shared.databasePath)
        let key = Int64(id)
        if let task = try await store.db.read({ try Task.fetchOne($0, key: key) }), !task.done {
            try await store.complete(task, today: .today)
        }
        // Only the Inbox widgets show tasks.
        WidgetCenter.shared.reloadTimelines(ofKind: "inbox")
        return .result()
    }
}

// ---- Widget settings (the "Edit Widget" sheet) -------------------------------------------------------

/// A widget's look: what it is made of, never what colour it is (Android's Look).
enum WidgetLook: String, AppEnum {
    case auto, clear, glass, terminal, dotMatrix, eink, outline, receipt
    /// Every look but Paper/Night is part of "Home screen looks" (Pro).
    var pro: Bool { self != .auto }
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Look"
    static let caseDisplayRepresentations: [WidgetLook: DisplayRepresentation] = [
        .auto: "Paper / Night", .clear: "Clear (Pro)", .glass: "Glass (Pro)", .terminal: "Terminal (Pro)",
        .dotMatrix: "Dot matrix (Pro)", .eink: "E-ink (Pro)", .outline: "Outline (Pro)", .receipt: "Receipt (Pro)",
    ]
}

/// What a single-habit widget leads with. All free.
enum HabitLayoutOption: String, AppEnum {
    case wall, week, ring, hero, bars
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Layout"
    static let caseDisplayRepresentations: [HabitLayoutOption: DisplayRepresentation] = [
        .wall: "Dot wall", .week: "Last 7 days", .ring: "This month", .hero: "Streak", .bars: "Weekly bars",
    ]
}

/// Checklist rows: icon, name and streak; name only; or name with the last 7 days.
enum RowStyleOption: String, AppEnum {
    case regular, compact, dots
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Rows"
    static let caseDisplayRepresentations: [RowStyleOption: DisplayRepresentation] = [
        .regular: "Icon, name and streak", .compact: "Name only", .dots: "Name and last 7 days",
    ]
}

struct HabitEntity: AppEntity {
    let id: String
    let name: String
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Habit"
    static let defaultQuery = HabitQuery()
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct HabitQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [HabitEntity] { try await all().filter { identifiers.contains($0.id) } }
    func suggestedEntities() async throws -> [HabitEntity] { try await all() }
    func defaultResult() async -> HabitEntity? { try? await all().first }
    private func all() async throws -> [HabitEntity] {
        let store = try HabitStore(path: Shared.databasePath)
        return try await store.trackers().map { HabitEntity(id: String($0.id ?? 0), name: $0.name) }
    }
}

struct HabitWidgetConfig: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Habit"
    @Parameter(title: "Habit") var habit: HabitEntity?
    @Parameter(title: "Layout", default: .wall) var layout: HabitLayoutOption
    @Parameter(title: "Look", default: .auto) var look: WidgetLook
    @Parameter(title: "Dark text", default: false) var darkText: Bool
}

struct ChecklistConfig: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Checklist"
    @Parameter(title: "Rows", default: .regular) var rows: RowStyleOption
    @Parameter(title: "Look", default: .auto) var look: WidgetLook
    @Parameter(title: "Dark text", default: false) var darkText: Bool
}

/// Every open task, or only one-off tasks due today and overdue (as on Android).
enum InboxShowOption: String, AppEnum {
    case inbox, today
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Show"
    static let caseDisplayRepresentations: [InboxShowOption: DisplayRepresentation] = [
        .inbox: "Inbox", .today: "Today",
    ]
}

/// List: the card with checks. Plain: no card, open tasks in large type on the wallpaper (as on Android).
enum InboxStyleOption: String, AppEnum {
    case list, plain
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Style"
    static let caseDisplayRepresentations: [InboxStyleOption: DisplayRepresentation] = [
        .list: "List", .plain: "Plain",
    ]
}

/// Today's done tasks: struck through until midnight, or gone. Auto shows them on Plain only.
enum DoneTodayOption: String, AppEnum {
    case auto, show, hide
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Done today"
    static let caseDisplayRepresentations: [DoneTodayOption: DisplayRepresentation] = [
        .auto: "Auto (Plain shows them)", .show: "Show, struck through", .hide: "Hide",
    ]
    func shown(plain: Bool) -> Bool { self == .auto ? plain : self == .show }
}

/// Plain's add button: a + above the words, a "+ New task" line under them, or none.
enum AddButtonOption: String, AppEnum {
    case top, bottom, off
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Add button"
    static let caseDisplayRepresentations: [AddButtonOption: DisplayRepresentation] = [
        .top: "Top", .bottom: "Bottom", .off: "Off",
    ]
}

struct InboxConfig: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Inbox"
    @Parameter(title: "Show", default: .inbox) var show: InboxShowOption
    @Parameter(title: "Style", default: .list) var style: InboxStyleOption
    @Parameter(title: "Done today", default: .auto) var doneToday: DoneTodayOption
    @Parameter(title: "Add button (Plain)", default: .top) var addButton: AddButtonOption
    @Parameter(title: "Look", default: .auto) var look: WidgetLook
    @Parameter(title: "Dark text", default: false) var darkText: Bool
}

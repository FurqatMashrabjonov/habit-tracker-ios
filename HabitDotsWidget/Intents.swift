import SwiftUI
import AppIntents
import WidgetKit
import GRDB
import HabitData
import HabitDomain
import HabitDesign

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
    /// The task checked in the last two seconds, for Plain's strike-then-drop.
    static func settling() -> Int64? {
        guard let v = Shared.defaults.array(forKey: "inboxSettling") as? [Double], v.count == 2,
              Date().timeIntervalSince1970 - v[1] < 2 else { return nil }
        return Int64(v[0])
    }
    static let title: LocalizedStringResource = "Complete task"
    static let isDiscoverable = false
    @Parameter(title: "Task") var id: Int

    init() {}
    init(id: Int64) { self.id = Int(id) }

    func perform() async throws -> some IntentResult {
        let store = try HabitStore(path: Shared.databasePath)
        let key = Int64(id)
        if let task = try await store.db.read({ try Task.fetchOne($0, key: key) }), !task.done {
            _ = try await store.complete(task, today: .today)
            Shared.defaults.set([Double(key), Date().timeIntervalSince1970], forKey: "inboxSettling")
        }
        // Only the Inbox widgets show tasks.
        WidgetCenter.shared.reloadTimelines(ofKind: "inbox")
        return .result()
    }
}

/// A struck-through line on the Plain Inbox: back to open. Every line is a button, so a tap on a done
/// line can't fall through to the open line above it (widgets widen small tap targets).
struct ReopenTask: AppIntent {
    static let title: LocalizedStringResource = "Reopen task"
    static let isDiscoverable = false
    @Parameter(title: "Task") var id: Int

    init() {}
    init(id: Int64) { self.id = Int(id) }

    func perform() async throws -> some IntentResult {
        let store = try HabitStore(path: Shared.databasePath)
        if let task = try await store.db.read({ try Task.fetchOne($0, key: Int64(id)) }), task.done {
            _ = try await store.reopen(task)
        }
        Shared.defaults.removeObject(forKey: "inboxSettling")
        WidgetCenter.shared.reloadTimelines(ofKind: "inbox")
        return .result()
    }
}

// ---- Quick capture ---------------------------------------------------------------------------------

/// One line into the Inbox without opening the app: the Action Button, Back Tap, Siri, Spotlight or the
/// Control Center button runs it, iOS asks for the text at the top of the screen, even on the lock screen.
struct AddInboxTask: AppIntent {
    static let title: LocalizedStringResource = "Add to Inbox"
    static let description = IntentDescription("Type a task; it goes straight to the HabitDots Inbox.")
    static let openAppWhenRun = false
    static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed
    @Parameter(title: "Task", requestValueDialog: "What to add?") var text: String

    /// The confirmation shows as a snippet card (on the lock screen too), so it's clear the task landed.
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let title = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(textMax))
        guard !title.isEmpty else { return .result(dialog: "Nothing added", view: AddedSnippet(title: nil)) }
        let store = try HabitStore(path: Shared.databasePath)
        _ = try await store.save(Task(title: title))
        WidgetCenter.shared.reloadTimelines(ofKind: "inbox")
        return .result(dialog: "Added to Inbox", view: AddedSnippet(title: title))
    }
}

/// "✓ Added to Inbox" with the task's title, in the app's black and white.
struct AddedSnippet: View {
    let title: String?
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: title == nil ? "xmark.circle.fill" : "checkmark.circle.fill")
                .font(.system(size: 28)).foregroundStyle(.primary)
            VStack(alignment: .leading, spacing: 2) {
                Text(title == nil ? "Nothing added" : "Added to Inbox").font(.headline)
                if let title { Text(title).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
    }
}

// ---- Widget settings (the "Edit Widget" sheet) -------------------------------------------------------

/// A widget's look: what it is made of, never what colour it is (Android's Look).
enum WidgetLook: String, AppEnum {
    // Paper keeps Receipt's stored value, so Receipt widgets become Paper; the looks dropped in
    // 2026-12 (Clear, Glass, Terminal, Dot matrix, Outline) no longer decode and fall back to the default.
    case auto, eink
    case paper = "receipt"
    // ponytail: every look is free since 2026-12-03; Pro is habits, check-in and sync.
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Look"
    static let caseDisplayRepresentations: [WidgetLook: DisplayRepresentation] = [
        .auto: "Default (light / dark)", .eink: "E-ink", .paper: "Paper",
    ]
}

/// The dots' shape; Auto keeps the look's own (Android's Dots option).
enum DotsOption: String, AppEnum {
    case auto, square, round, pixel
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Dots"
    static let caseDisplayRepresentations: [DotsOption: DisplayRepresentation] = [
        .auto: "Auto (the look's own)", .square: "Square", .round: "Round", .pixel: "Pixel",
    ]
    var shape: DotShape? { self == .auto ? nil : DotShape(rawValue: rawValue) }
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
    @Parameter(title: "Dots", default: .auto) var dots: DotsOption
    // Dots only where the layout draws dots: This month and Weekly bars have none.
    static var parameterSummary: some ParameterSummary {
        When(\.$layout, .oneOf, [.ring, .bars]) {
            Summary { \.$habit; \.$layout; \.$look }
        } otherwise: {
            Summary { \.$habit; \.$layout; \.$look; \.$dots }
        }
    }
}

struct ChecklistConfig: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Checklist"
    @Parameter(title: "Rows", default: .regular) var rows: RowStyleOption
    @Parameter(title: "Look", default: .auto) var look: WidgetLook
    @Parameter(title: "Dots", default: .auto) var dots: DotsOption
    // Only "Name and last 7 days" rows draw dots, so only they offer the shape.
    static var parameterSummary: some ParameterSummary {
        When(\ChecklistConfig.$rows, .equalTo, .dots) {
            Summary { \.$rows; \.$look; \.$dots }
        } otherwise: {
            Summary { \.$rows; \.$look }
        }
    }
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
    @Parameter(title: "Style", default: .list) var style: InboxStyleOption
    @Parameter(title: "Done today", default: .auto) var doneToday: DoneTodayOption
    @Parameter(title: "Add button (Plain)", default: .top) var addButton: AddButtonOption
    @Parameter(title: "Look", default: .auto) var look: WidgetLook
}

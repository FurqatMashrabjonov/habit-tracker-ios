import SwiftUI
import os
import WidgetKit
import AppIntents
import GRDB
import HabitData
import HabitDesign
import HabitDomain


// ---- Looks ----------------------------------------------------------------------------------------

/// Everything a widget draws with, resolved for one widget (Android's Palette).
struct WidgetPalette {
    let background: Color
    let text: Color
    let dim: Color
    let tile: Color
    /// The tick inside a done check: whatever reads on a solid `text` fill.
    let tick: Color
    let mono: Bool
    var dots: DotShape
    var ink: DotInk = .plain
    /// Paper: a fine grain over the card.
    var grain = false

    /// `accented`: the Home Screen is Tinted or Clear (iOS 18/26). The system then drops the card and
    /// draws content in two groups, white and the tint, keeping only opacity. So the look keeps its
    /// shapes and type, and its colours become white at fixed opacities; done marks are accentable.
    static func resolve(_ look: WidgetLook, scheme: ColorScheme, accented: Bool = false) -> WidgetPalette {
        let p = colors(look, scheme: scheme)
        guard accented else { return p }
        return WidgetPalette(background: .clear, text: .white, dim: .white.opacity(0.6), tile: .white.opacity(0.16),
                             tick: .clear, mono: p.mono, dots: p.dots, ink: p.ink)
    }

    private static func colors(_ look: WidgetLook, scheme: ColorScheme) -> WidgetPalette {
        let dark = scheme == .dark
        switch look {
        case .auto:
            let p = dark ? Ink.dark : Ink.light
            return WidgetPalette(background: p.background, text: p.ink, dim: p.dim, tile: p.tile, tick: p.background, mono: false, dots: .square)
        case .eink:
            return WidgetPalette(background: Color(hex: 0xECECEA), text: Color(hex: 0x2B2B2B), dim: Color(hex: 0x6E6E6E), tile: Color(hex: 0xDEDEDA),
                                 tick: Color(hex: 0xECECEA), mono: true, dots: .square)
        case .paper:
            return WidgetPalette(background: Color(hex: 0xF1ECE2), text: Color(hex: 0x2B2620), dim: Color(hex: 0x857D71), tile: Color(hex: 0xE4DDD0),
                                 tick: Color(hex: 0xF1ECE2), mono: false, dots: .square, grain: true)
        }
    }

    func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        return mono ? .system(size: size, weight: weight, design: .monospaced) : Type.text(size, weight)
    }

    /// The widget's own dot shape over the look's; nil keeps the look's.
    func dots(_ shape: DotShape?) -> WidgetPalette { var p = self; if let shape { p.dots = shape }; return p }

    /// The card: the look's colour, plus Paper's grain.
    @ViewBuilder var card: some View {
        ZStack {
            background
            if grain { Image("Grain").resizable(resizingMode: .tile) }
        }
    }
}

private extension View {
    func widgetLook(_ p: WidgetPalette) -> some View {
        foregroundStyle(p.text).containerBackground(for: .widget) { p.card }
    }
}


/// The list widgets' rows (Checklist, Inbox List): one height and one control size everywhere, and
/// as many rows as the widget's height holds, so no size leaves a gap at the bottom.
enum WidgetRow {
    static let height: CGFloat = 26, spacing: CGFloat = 4, header: CGFloat = 26, control: CGFloat = 26
    static func fit(_ h: CGFloat) -> Int { max(Int((h - header) / (height + spacing)), 1) }
}

private struct IconTile: View {
    let icon: String
    let size: CGFloat
    let p: WidgetPalette
    var body: some View {
        Image("Icons/\(icon)").resizable().frame(width: size * 0.58, height: size * 0.58)
            .frame(width: size, height: size)
            .background(p.tile, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

private struct Streak: View {
    let days: Int
    let p: WidgetPalette
    var size: CGFloat = 11
    var body: some View {
        HStack(spacing: 3) {
            Image("Icons/ui-fire-fill").resizable().frame(width: size + 1, height: size + 1)
            Text("\(days)").font(p.font(size))
        }
        .foregroundStyle(p.dim)
    }
}

private func untilMidnight<E: TimelineEntry>(_ entry: E, retry: Bool = false) -> Timeline<E> {
    // Again at midnight, for the new day's empty box. A failed read (the database busy or briefly out
    // of reach, as right after an app update) tries again in a minute instead of showing "empty" all day.
    let next = retry ? Date().addingTimeInterval(60) : Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400 + 1)
    return Timeline(entries: [entry], policy: .after(next))
}

/// One read of the shared database; nil when it couldn't be opened or read (not "nothing there").
private func readShared<T: Sendable>(_ fetch: @escaping @Sendable (Database) throws -> T) async -> T? {
    do {
        return try await SharedStore.open().db.read(fetch)
    } catch {
        widgetLog.error("shared database read failed: \(String(describing: error), privacy: .public)")
        return nil
    }
}

private let widgetLog = Logger(subsystem: "app.habitdots.widget", category: "data")

// ---- One habit ------------------------------------------------------------------------------------

struct HabitEntry: TimelineEntry {
    let date: Date
    let today: Day
    let habit: HabitSnap?
    let config: HabitWidgetConfig
}

struct HabitProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> HabitEntry {
        HabitEntry(date: Date(), today: .today, habit: Snapshot.sample(today: .today)[0], config: HabitWidgetConfig())
    }
    func snapshot(for config: HabitWidgetConfig, in context: Context) async -> HabitEntry {
        context.isPreview ? placeholder(in: context) : await entry(config)
    }
    func timeline(for config: HabitWidgetConfig, in context: Context) async -> Timeline<HabitEntry> {
        let (e, ok) = await read(config)
        return untilMidnight(e, retry: !ok)
    }

    private func entry(_ config: HabitWidgetConfig) async -> HabitEntry { await read(config).0 }

    private func read(_ config: HabitWidgetConfig) async -> (HabitEntry, Bool) {
        let today = Day.today
        let id = config.habit.flatMap { Int64($0.id) }
        let snap: HabitSnap?? = await readShared { db in
            if let id { return try Snapshot.habit(db, id: id, today: today) }
            return try Snapshot.habits(db, today: today).first
        }
        return (HabitEntry(date: Date(), today: today, habit: snap ?? nil, config: config), snap != nil)
    }
}

struct HabitWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetKind.habit.rawValue, intent: HabitWidgetConfig.self, provider: HabitProvider()) { HabitWidgetView(entry: $0) }
            .configurationDisplayName("Habit")
            .description("One habit: quick check and history.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct HabitWidgetView: View {
    let entry: HabitEntry
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetFamily) private var widgetFamily
    @Environment(\.widgetRenderingMode) private var renderingMode
    /// Set by the debug gallery, which isn't a real widget.
    var size: WidgetFamily? = nil
    /// Debug gallery only: draw as on a Tinted / Clear Home Screen.
    var forceAccented = false
    private var family: WidgetFamily { size ?? widgetFamily }

    var body: some View {
        let p = WidgetPalette.resolve(entry.config.look, scheme: scheme, accented: renderingMode == .accented || forceAccented).dots(entry.config.dots.shape)
        Group {
            if let h = entry.habit { content(h, p) } else {
                Text("Add a habit in the app").font(p.font(12)).foregroundStyle(p.dim).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .widgetLook(p)
        .widgetURL(entry.habit.map { URL(string: "habitdots://habit/\($0.id)")! })
    }

    @ViewBuilder
    private func content(_ h: HabitSnap, _ p: WidgetPalette) -> some View {
        let layout = entry.config.layout
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                if family != .systemSmall { IconTile(icon: h.icon, size: 30, p: p) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(h.name).font(p.font(family == .systemSmall ? 12 : 14, .bold)).lineLimit(family == .systemSmall ? 2 : 1)
                    if family != .systemSmall || layout != .hero {
                        HStack(spacing: 0) {
                            if h.off { Text("Day off").font(p.font(11)).foregroundStyle(p.dim) } else { Streak(days: h.streak, p: p) }
                            if h.target > 1 { Text("  ·  \(min(h.value, h.target))/\(h.target)").font(p.font(11)).foregroundStyle(p.dim) }
                        }
                    }
                }
                Spacer(minLength: 0)
                Button(intent: ToggleHabit(id: h.id)) {
                    WidgetCheck(done: h.done, partial: h.partial, tick: p.tick).frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
            }
            switch layout {
            case .wall:
                WidgetDots(data: h.progress, today: entry.today, shape: p.dots, ink: p.ink, off: { h.offDays.contains($0) })
            case .week:
                Spacer(minLength: 0)
                WidgetWeek(data: h.progress, today: entry.today, shape: p.dots, ink: p.ink).frame(maxHeight: 40)
            case .ring:
                // This month: share of due days done, as a ring and a number.
                let rate = h.monthDue == 0 ? 0 : Double(h.monthDone) / Double(h.monthDue)
                HStack(spacing: 14) {
                    ZStack {
                        Circle().stroke(.primary.opacity(0.18), lineWidth: 5)
                        Circle().trim(from: 0, to: rate).stroke(.primary, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                    }
                    .frame(width: 52, height: 52)
                    VStack(alignment: .leading) {
                        Text("\(Int(rate * 100))%").font(p.font(26, .bold))
                        Text("\(h.monthDone) of \(h.monthDue) days").font(p.font(11)).foregroundStyle(p.dim)
                    }
                }
                .frame(maxHeight: .infinity)
            case .hero:
                // The streak as the headline, big; the last 14 days as one row under it.
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text("\(h.streak)").font(p.font(family == .systemSmall ? 36 : 44, .bold))
                    Text("day streak").font(p.font(12)).foregroundStyle(p.dim)
                }
                Spacer(minLength: 0)
                WidgetWeek(data: h.progress, today: entry.today, shape: p.dots, ink: p.ink, days: 14).frame(maxHeight: 14)
            case .bars:
                // One bar per week: how many of its days were done. No dots at all.
                WidgetBars(data: h.progress, today: entry.today, weeks: family == .systemSmall ? 8 : 16)
            }
        }
    }
}

// ---- Checklist ------------------------------------------------------------------------------------

struct ChecklistEntry: TimelineEntry {
    let date: Date
    let today: Day
    let habits: [HabitSnap]
    let config: ChecklistConfig
}

struct ChecklistProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ChecklistEntry {
        ChecklistEntry(date: Date(), today: .today, habits: Snapshot.sample(today: .today), config: ChecklistConfig())
    }
    func snapshot(for config: ChecklistConfig, in context: Context) async -> ChecklistEntry {
        context.isPreview ? placeholder(in: context) : await entry(config)
    }
    func timeline(for config: ChecklistConfig, in context: Context) async -> Timeline<ChecklistEntry> {
        let (e, ok) = await read(config)
        return untilMidnight(e, retry: !ok)
    }
    private func entry(_ config: ChecklistConfig) async -> ChecklistEntry { await read(config).0 }
    private func read(_ config: ChecklistConfig) async -> (ChecklistEntry, Bool) {
        let today = Day.today
        let habits = await readShared { try Snapshot.habits($0, today: today) }
        return (ChecklistEntry(date: Date(), today: today, habits: habits ?? [], config: config), habits != nil)
    }
}

struct ChecklistWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetKind.checklist.rawValue, intent: ChecklistConfig.self, provider: ChecklistProvider()) { ChecklistView(entry: $0) }
            .configurationDisplayName("Habit checklist")
            .description("Today's habits, checked from the home screen.")
            .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct ChecklistView: View {
    let entry: ChecklistEntry
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetFamily) private var widgetFamily
    @Environment(\.widgetRenderingMode) private var renderingMode
    /// Set by the debug gallery, which isn't a real widget.
    var size: WidgetFamily? = nil
    /// Debug gallery only: draw as on a Tinted / Clear Home Screen.
    var forceAccented = false
    private var family: WidgetFamily { size ?? widgetFamily }

    var body: some View {
        let p = WidgetPalette.resolve(entry.config.look, scheme: scheme, accented: renderingMode == .accented || forceAccented).dots(entry.config.dots.shape)
        let rows = entry.config.rows
        let counted = entry.habits.filter { !$0.off || $0.done }
        GeometryReader { geo in
        let fit = WidgetRow.fit(geo.size.height)
        let limit = fit
        VStack(alignment: .leading, spacing: WidgetRow.spacing) {
            HStack {
                Text("Today").font(p.font(15, .bold))
                Spacer()
                // The ones that don't fit are counted up here, so every row below is a habit.
                if entry.habits.count > limit {
                    Text("+\(entry.habits.count - limit) more  ·").font(p.font(13)).foregroundStyle(p.dim)
                }
                Text("\(counted.filter(\.done).count)/\(counted.count)").font(p.font(13, .bold)).foregroundStyle(p.dim)
            }
            .frame(height: WidgetRow.header)
            if entry.habits.isEmpty {
                Text("Add a habit in the app").font(p.font(13)).foregroundStyle(p.dim).frame(maxHeight: .infinity)
            }
            ForEach(entry.habits.prefix(limit), id: \.id) { h in
                HStack(spacing: 10) {
                    if rows == .regular { IconTile(icon: h.icon, size: WidgetRow.control, p: p) }
                    Text(h.name).font(p.font(14)).lineLimit(1)
                    if rows == .regular {
                        if h.off { Text("Day off").font(p.font(11)).foregroundStyle(p.dim) } else { Streak(days: h.streak, p: p) }
                    }
                    Spacer(minLength: 4)
                    if rows == .dots { WidgetWeek(data: h.progress, today: entry.today, shape: p.dots, ink: p.ink).frame(width: 90, height: 11) }
                    Button(intent: ToggleHabit(id: h.id)) {
                        WidgetCheck(done: h.done, partial: h.partial, tick: p.tick).frame(width: WidgetRow.control, height: WidgetRow.control)
                    }
                    .buttonStyle(.plain)
                }
                .frame(height: WidgetRow.height)
                .opacity(h.off && !h.done ? 0.5 : 1)
            }
            Spacer(minLength: 0)
        }
        }
        .widgetLook(p)
    }
}

// ---- Inbox ----------------------------------------------------------------------------------------

struct InboxEntry: TimelineEntry {
    let date: Date
    let today: Day
    let tasks: [Task]
    var done: [Task] = []
    let config: InboxConfig
    /// Plain: the task just checked, still in its place and struck through, before it drops to the done lines.
    var settling: Int64? = nil
}

struct InboxProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> InboxEntry {
        InboxEntry(date: Date(), today: .today, tasks: Snapshot.sampleTasks(today: .today), config: InboxConfig())
    }
    func snapshot(for config: InboxConfig, in context: Context) async -> InboxEntry {
        context.isPreview ? placeholder(in: context) : await entry(config)
    }
    func timeline(for config: InboxConfig, in context: Context) async -> Timeline<InboxEntry> {
        let (e, ok) = await read(config)
        // Plain, right after a tap: first the line struck through where it was, then it drops to the done ones.
        if config.style == .plain, let id = CompleteTask.settling(), let t = e.done.first(where: { $0.id == id }) {
            var open = t; open.done = false
            let (before, _) = await read(config, extra: open)
            var first = before; first.done.removeAll { $0.id == id }; first.settling = id
            let then = InboxEntry(date: Date().addingTimeInterval(0.5), today: e.today, tasks: e.tasks, done: e.done, config: config)
            let next = Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400 + 1)
            return Timeline(entries: [first, then], policy: .after(next))
        }
        return untilMidnight(e, retry: !ok)
    }
    private func entry(_ config: InboxConfig) async -> InboxEntry { await read(config).0 }
    /// `extra`: a task shown as if still open, placed where the database's order would put it.
    private func read(_ config: InboxConfig, extra: Task? = nil) async -> (InboxEntry, Bool) {
        let open = await readShared { try HabitStore.openTasks(in: $0) }
        var all = open ?? []
        if let extra {
            // Same order as HabitStore.openTasks: dated first by day and time, then by id.
            let key = { (t: Task) in (t.dueDate == nil ? 1 : 0, t.dueDate?.epochDay ?? 0, t.dueTime == nil ? 1 : 0, t.dueTime?.secondOfDay ?? 0, t.id ?? 0) }
            let k = key(extra)
            let at = all.firstIndex { key($0) > k } ?? all.count
            all.insert(extra, at: at)
        }
        let today = Day.today
        // One-off tasks only: the Inbox is for things done once; repeating ones live in the app (as on Android).
        let oneOff = all.filter { $0.repeat == nil }
        let shown = oneOff // ponytail: "Show: Today" dropped 2026-12-04, quick adds are dated today so it matched Inbox
        // The app's Inbox order menu: today (and later) before overdue, when chosen.
        let late = { (t: Task) in t.dueDate.map { $0 < today } == true }
        let tasks = Shared.defaults.bool(forKey: "inboxTodayFirst") ? shown.filter { !late($0) } + shown.filter(late) : shown
        let done = config.doneToday.shown(plain: config.style == .plain)
            ? (await readShared { try Snapshot.doneToday($0, today: today) } ?? []) : []
        return (InboxEntry(date: Date(), today: today, tasks: tasks, done: done, config: config), open != nil)
    }
}

struct InboxWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetKind.inbox.rawValue, intent: InboxConfig.self, provider: InboxProvider()) { InboxWidgetView(entry: $0) }
            .configurationDisplayName("Inbox")
            .description("Your tasks: check them off, add a new one.")
            .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct InboxWidgetView: View {
    let entry: InboxEntry
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetFamily) private var widgetFamily
    @Environment(\.widgetRenderingMode) private var renderingMode
    /// Set by the debug gallery, which isn't a real widget.
    var size: WidgetFamily? = nil
    /// Debug gallery only: draw as on a Tinted / Clear Home Screen.
    var forceAccented = false
    private var family: WidgetFamily { size ?? widgetFamily }

    var body: some View {
        if entry.config.style == .plain { PlainInbox(entry: entry, family: family) } else { list }
    }

    @ViewBuilder private var list: some View {
        let p = WidgetPalette.resolve(entry.config.look, scheme: scheme, accented: renderingMode == .accented || forceAccented)
        let now = Calendar.current.dateComponents([.hour, .minute], from: Date())
        GeometryReader { geo in
        let limit = WidgetRow.fit(geo.size.height)
        VStack(alignment: .leading, spacing: WidgetRow.spacing) {
            HStack {
                Text("Inbox").font(p.font(15, .bold))
                Text("\(entry.tasks.count)").font(p.font(13, .bold)).foregroundStyle(p.dim)
                Spacer()
                Link(destination: URL(string: "habitdots://add-task")!) {
                    Image("Icons/ui-plus").resizable().frame(width: 15, height: 15)
                        .frame(width: WidgetRow.control, height: WidgetRow.control).background(p.tile, in: Circle())
                }
            }
            .frame(height: WidgetRow.header)
            if entry.tasks.isEmpty {
                Text("No tasks").font(p.font(13)).foregroundStyle(p.dim).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            ForEach(entry.tasks.prefix(limit), id: \.id) { t in
                let overdue = t.overdue(today: entry.today, now: ClockTime(now.hour ?? 0, now.minute ?? 0))
                let meta = [t.dueDate.flatMap { $0 == entry.today ? nil : Words.due($0, today: entry.today) }, t.dueTime?.description]
                    .compactMap { $0 }.joined(separator: "  ·  ")
                HStack(spacing: 10) {
                    Button(intent: CompleteTask(id: t.id ?? 0)) {
                        WidgetCheck(done: false, tick: p.tick).frame(width: WidgetRow.control, height: WidgetRow.control)
                    }
                    .buttonStyle(.plain)
                    Text(t.title).font(p.font(14)).lineLimit(1)
                    Spacer(minLength: 4)
                    // Overdue is bold ink, never red.
                    if !meta.isEmpty { Text(meta).font(p.font(11, overdue ? .bold : .medium)).foregroundStyle(overdue ? p.text : p.dim).lineLimit(1) }
                }
                .frame(height: WidgetRow.height)
            }
            // Done today, struck through, in the room the open ones leave.
            ForEach(entry.done.prefix(max(limit - entry.tasks.count, 0)), id: \.id) { t in
                // Lined up with the open titles (past the check), as on the open rows.
                Text(t.title).font(p.font(14)).strikethrough().foregroundStyle(p.dim).lineLimit(1)
                    .padding(.leading, WidgetRow.control + 10).frame(height: WidgetRow.height)
            }
            Spacer(minLength: 0)
        }
        }
        .widgetLook(p)
        .widgetURL(URL(string: "habitdots://inbox")!)
    }
}

/// The plain Inbox: no card, open tasks then today's done ones struck through, in large type on the
/// wallpaper. A tap on an open line completes it. As many lines as fit. iOS doesn't tell a widget its
/// wallpaper's tone, so the words follow the phone's light / dark appearance.
private struct PlainInbox: View {
    let entry: InboxEntry
    let family: WidgetFamily
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .light // dark words in light mode
        let ink = dark ? Color(hex: 0x1F1E1B) : Color(hex: 0xF2F2F0)
        let dim = ink.opacity(0.55)
        let add = entry.config.addButton
        // As many lines as the widget's height holds (a line is 32 pt), not a fixed count per size.
        GeometryReader { geo in
        let fit = Int(geo.size.height / Self.lineHeight) - (add == .bottom ? 1 : 0)
        let lines = (entry.tasks.map { ($0, false) } + entry.done.map { ($0, true) }).prefix(max(fit, 1))
        VStack(alignment: .leading, spacing: 0) {
            if lines.isEmpty {
                Text("No tasks").font(.system(size: 18, weight: .medium)).foregroundStyle(dim)
            }
            ForEach(Array(lines), id: \.0.id) { t, isDone in
                if isDone || t.id == entry.settling {
                    Button(intent: ReopenTask(id: t.id ?? 0)) { line(t.title, color: dim, struck: true) }.buttonStyle(.plain)
                } else {
                    Button(intent: CompleteTask(id: t.id ?? 0)) { line(t.title, color: ink, struck: false) }.buttonStyle(.plain)
                }
            }
            if add == .bottom {
                Link(destination: URL(string: "habitdots://add-task")!) { line("+  New task", color: dim, struck: false) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        // The words start at the top; the "+" sits beside the first line instead of taking a row.
        .padding(.trailing, add == .top ? 38 : 0)
        .foregroundStyle(ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .topTrailing) {
            if add == .top {
                Link(destination: URL(string: "habitdots://add-task")!) {
                    Image("Icons/ui-plus").resizable().frame(width: 18, height: 18)
                        .frame(width: 30, height: 30).background(ink.opacity(dark ? 0.12 : 0.14), in: Circle())
                }
                .accessibilityLabel("Add task")
            }
        }
        // No card: the words sit right on the wallpaper.
        .containerBackground(for: .widget) { Color.clear }
        .widgetURL(URL(string: "habitdots://inbox")!)
    }

    private static let lineHeight: CGFloat = 32

    private func line(_ text: String, color: Color, struck: Bool) -> some View {
        Text(text).font(.system(size: 20, weight: .medium)).strikethrough(struck).foregroundStyle(color)
            .lineLimit(1).frame(maxWidth: .infinity, minHeight: Self.lineHeight, maxHeight: Self.lineHeight, alignment: .leading)
    }
}

// ---- Year in dots (lock screen) -----------------------------------------------------------------

struct YearEntry: TimelineEntry {
    let date: Date
    let year: YearDots
}

struct YearProvider: TimelineProvider {
    func placeholder(in context: Context) -> YearEntry { YearEntry(date: Date(), year: .sample()) }
    func getSnapshot(in context: Context, completion: @escaping (YearEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry())
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<YearEntry>) -> Void) {
        let year = read()
        completion(untilMidnight(YearEntry(date: Date(), year: year ?? .sample()), retry: year == nil))
    }
    private func entry() -> YearEntry { YearEntry(date: Date(), year: read() ?? .sample()) }
    private func read() -> YearDots? { try? SharedStore.open().db.read { try YearDots.load($0) } }
}

/// iOS apps can't set the lock wallpaper, so the year comes to the lock screen as widgets: the dots
/// with "293 / 365", a ring of the year, and one line over the clock.
struct YearWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.year.rawValue, provider: YearProvider()) { YearWidgetView(entry: $0) }
            .configurationDisplayName("Year in dots")
            .description("Every day of the year a dot, as full as the habits you did.")
            .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct YearWidgetView: View {
    let entry: YearEntry
    @Environment(\.widgetFamily) private var widgetFamily
    @Environment(\.widgetRenderingMode) private var renderingMode
    /// Set by the debug gallery, which isn't a real widget.
    var size: WidgetFamily? = nil
    /// Debug gallery only: draw as on a Tinted / Clear Home Screen.
    var forceAccented = false
    private var family: WidgetFamily { size ?? widgetFamily }

    var body: some View {
        let y = entry.year
        let today = y.habits > 0 ? "\(y.doneToday)/\(y.habits) today" : nil
        Group {
            switch family {
            case .accessoryCircular:
                ZStack {
                    YearRing(year: y)
                    VStack(spacing: -2) {
                        Text("\(y.dayOfYear)").font(.system(size: 15, weight: .bold, design: .rounded))
                        Text("/\(y.days)").font(.system(size: 8, weight: .semibold, design: .rounded)).opacity(0.7)
                    }
                }
            case .accessoryInline:
                Text([today, "\(y.dayOfYear)/\(y.days)"].compactMap { $0 }.joined(separator: " · "))
            default:
                VStack(alignment: .leading, spacing: 3) {
                    YearGrid(year: y)
                    Text([today, "\(y.dayOfYear) / \(y.days)"].compactMap { $0 }.joined(separator: "  ·  "))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
        }
        .containerBackground(for: .widget) { Color.clear }
        .widgetURL(URL(string: "habitdots://habits")!)
    }
}

/// How full a day's dot is drawn on the monochrome lock screen.
private enum DotTone: CaseIterable {
    case done, part, missed, future
    init(_ level: Double?) { self = level == nil ? .future : level! >= 1 ? .done : level! > 0 ? .part : .missed }
    var opacity: Double { switch self { case .done: 1; case .part: 0.6; case .missed: 0.28; case .future: 0.12 } }
}

/// The year as a grid as wide as the widget allows; one path per tone, so 365 dots cost four views.
private struct YearGrid: View {
    let year: YearDots
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let cols = max(Int((Double(year.days) * w / max(h, 1)).squareRoot().rounded(.up)), 1)
            let rows = (year.days + cols - 1) / cols
            let step = min(w / CGFloat(cols), h / CGFloat(rows))
            let place: (Int) -> CGRect = { i in
                let s = step * 0.74
                return CGRect(x: CGFloat(i % cols) * step + (step - s) / 2, y: CGFloat(i / cols) * step + (step - s) / 2, width: s, height: s)
            }
            ZStack(alignment: .topLeading) {
                ForEach(DotTone.allCases, id: \.self) { tone in
                    let cells = year.levels.indices.filter { DotTone(year.levels[$0]) == tone }.map(place)
                    let shape = CellsShape(cells: cells, corner: 0.22)
                    if tone == .done { shape.fill(.primary).widgetAccentable() } else { shape.fill(.primary.opacity(tone.opacity)) }
                }
                // Today: a ring around its dot, so the eye finds "now".
                let t = place(year.dayOfYear - 1).insetBy(dx: -step * 0.2, dy: -step * 0.2)
                RoundedRectangle(cornerRadius: step * 0.3).stroke(.primary, lineWidth: max(0.8, step * 0.16))
                    .frame(width: t.width, height: t.height).offset(x: t.minX, y: t.minY)
            }
        }
    }
}

/// The year around a circle: 48 dots, each about a week, as full as those days were.
private struct YearRing: View {
    let year: YearDots
    private let count = 48
    var body: some View {
        GeometryReader { g in
            let r = min(g.size.width, g.size.height) / 2
            let d = r * 0.16
            let ring = r - d / 2 - 1
            let tones: [DotTone] = (0..<count).map { k in
                let from = k * year.days / count, to = (k + 1) * year.days / count
                let past = year.levels[from..<to].compactMap { $0 }
                if from >= year.dayOfYear { return .future }
                if past.isEmpty { return .missed }
                let mean = past.reduce(0, +) / Double(past.count)
                return mean >= 0.75 ? .done : mean > 0.25 ? .part : .missed
            }
            let place: (Int) -> CGRect = { k in
                let a = -Double.pi / 2 + 2 * Double.pi * Double(k) / Double(count)
                return CGRect(x: r + ring * cos(a) - d / 2, y: r + ring * sin(a) - d / 2, width: d, height: d)
            }
            ZStack(alignment: .topLeading) {
                ForEach(DotTone.allCases, id: \.self) { tone in
                    let shape = CellsShape(cells: (0..<count).filter { tones[$0] == tone }.map(place), corner: 0.5)
                    if tone == .done { shape.fill(.primary).widgetAccentable() } else { shape.fill(.primary.opacity(tone.opacity)) }
                }
            }
            .frame(width: 2 * r, height: 2 * r)
        }
    }
}

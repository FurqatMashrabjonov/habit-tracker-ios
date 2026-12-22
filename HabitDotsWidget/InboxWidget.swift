import SwiftUI
import WidgetKit
import AppIntents
import HabitData
import HabitDesign
import HabitDomain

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

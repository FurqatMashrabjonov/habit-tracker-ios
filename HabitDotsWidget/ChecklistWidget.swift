import SwiftUI
import WidgetKit
import AppIntents
import HabitData
import HabitDesign
import HabitDomain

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

import SwiftUI
import WidgetKit
import AppIntents
import HabitData
import HabitDesign
import HabitDomain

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

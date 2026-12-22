import SwiftUI
import WidgetKit
import AppIntents
import HabitData
import HabitDesign
import HabitDomain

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

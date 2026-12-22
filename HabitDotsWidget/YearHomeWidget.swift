import SwiftUI
import WidgetKit
import AppIntents
import HabitData
import HabitDesign
import HabitDomain

// "Year in dots" on the home screen, after Android's LockWallpaper: the same two kinds of dots (all
// habits, or just the year going by), its colours and its Classic grid. The lock screen has its own widget.

enum YearShowOption: String, AppEnum {
    case habits, year
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Show"
    static let caseDisplayRepresentations: [YearShowOption: DisplayRepresentation] = [.habits: "All habits", .year: "Year only"]
}

/// How the year is laid out.
enum YearTypeOption: String, AppEnum {
    case classic, calendar, number, ring
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Type"
    static let caseDisplayRepresentations: [YearTypeOption: DisplayRepresentation] = [
        .classic: "Classic", .calendar: "Calendar", .number: "Big number", .ring: "Ring",
    ]
}

/// What it's made of: the other widgets' looks (WidgetLook), and light or dark whatever the phone is.
enum YearLookOption: String, AppEnum {
    case auto, light, dark, eink, paper
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Look"
    static let caseDisplayRepresentations: [YearLookOption: DisplayRepresentation] = [
        .auto: "Default (light / dark)", .light: "Light", .dark: "Dark", .eink: "E-ink", .paper: "Paper",
    ]
}

struct YearHomeConfig: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Year in dots"
    @Parameter(title: "Show", default: .habits) var show: YearShowOption
    @Parameter(title: "Type", default: .classic) var type: YearTypeOption
    @Parameter(title: "Look", default: .auto) var look: YearLookOption
    @Parameter(title: "Dots", default: .auto) var dots: DotsOption
    @Parameter(title: "Text below", default: true) var text: Bool
    // Big number is its words, so only the other types can drop theirs.
    static var parameterSummary: some ParameterSummary {
        When(\.$type, .equalTo, .number) {
            Summary { \.$show; \.$type; \.$look; \.$dots }
        } otherwise: {
            Summary { \.$show; \.$type; \.$look; \.$dots; \.$text }
        }
    }
}

struct YearHomeEntry: TimelineEntry {
    let date: Date
    let year: YearDots
    let config: YearHomeConfig
}

struct YearHomeProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> YearHomeEntry { YearHomeEntry(date: Date(), year: .showcase, config: YearHomeConfig()) }
    func snapshot(for config: YearHomeConfig, in context: Context) async -> YearHomeEntry {
        context.isPreview ? YearHomeEntry(date: Date(), year: .showcase, config: config) : await read(config).0
    }
    func timeline(for config: YearHomeConfig, in context: Context) async -> Timeline<YearHomeEntry> {
        let (entry, ok) = await read(config)
        return untilMidnight(entry, retry: !ok)
    }
    /// A failed read shows an empty year for the minute until the next try, never made-up days.
    private func read(_ config: YearHomeConfig) async -> (YearHomeEntry, Bool) {
        let bare = config.show == .year, today = Day.today
        let year = await readShared { try YearDots.load($0, today: today, yearOnly: bare) }
        return (YearHomeEntry(date: Date(), year: year ?? .blank(today: today, yearOnly: bare), config: config), year != nil)
    }
}

struct YearHomeWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetKind.yearHome.rawValue, intent: YearHomeConfig.self, provider: YearHomeProvider()) { YearHomeView(entry: $0) }
            .configurationDisplayName("Year in dots")
            .description("Every day of the year a dot: filled by your habits, or just the year going by.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

/// Android's colours, or E-ink's and Paper's from the other widgets. Tinted / Clear keeps only opacity,
/// so there it's white at fixed strengths.
struct YearPalette {
    let ink: Color, empty: Color, future: Color, dim: Color
    /// The look as the other widgets draw it: card, type and grain.
    let base: WidgetPalette
    /// The chosen shape; nil keeps the type's own.
    let dots: DotShape?

    static func resolve(_ option: YearLookOption, dots shape: DotShape?, scheme: ColorScheme, accented: Bool) -> YearPalette {
        let look: WidgetLook = switch option { case .eink: .eink; case .paper: .paper; default: .auto }
        let base = WidgetPalette.resolve(look, scheme: scheme, accented: accented)
        if accented { return YearPalette(ink: .white, empty: .white.opacity(0.36), future: .white.opacity(0.2), dim: .white.opacity(0.7), base: base, dots: shape) }
        if look != .auto {
            let mix = { base.background.mix(with: base.text, by: $0) }
            return YearPalette(ink: base.text, empty: mix(0.27), future: mix(0.11), dim: mix(0.7), base: base, dots: shape)
        }
        let dark = option == .dark || (option == .auto && scheme == .dark)
        // Android's days to come (242423 on 141414) vanish at widget size, so dark's two greys are a step up.
        let c: (card: UInt32, ink: UInt32, empty: UInt32, future: UInt32, dim: UInt32) = dark
            ? (0x141414, 0xE8E7E3, 0x5E5E5C, 0x373736, 0x9B9A97) : (0xF7F7F5, 0x262624, 0xC6C5C0, 0xE2E1DC, 0x6F6E69)
        let card = WidgetPalette(background: Color(hex: c.card), text: Color(hex: c.ink), dim: Color(hex: c.dim), tile: .clear, tick: .clear, mono: false, dots: .square)
        return YearPalette(ink: card.text, empty: Color(hex: c.empty), future: Color(hex: c.future), dim: card.dim, base: card, dots: shape)
    }

    func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { base.font(size, weight) }

    /// The more of the day's habits done, the closer to ink.
    func fill(_ tone: YearTone) -> Color {
        switch tone {
        case .future: future
        case .missed: empty
        case .part(let quarter): empty.mix(with: ink, by: 0.35 + 0.65 * Double(quarter) / 4)
        case .done: ink
        }
    }
}

/// A day's strength; shares in between fall into three steps, so a year is six paths, not 365 views.
enum YearTone: Hashable {
    case future, missed, part(Int), done
    static let all: [YearTone] = [.future, .missed, .part(1), .part(2), .part(3), .done]
    init(_ level: Double?) {
        guard let level else { self = .future; return }
        self = level >= 1 ? .done : level <= 0 ? .missed : .part(min(max(Int((level * 4).rounded()), 1), 3))
    }
}

/// Where each day's dot goes in a box; nil leaves the day out.
enum YearPlace {
    /// One grid as big as the box allows, the short last row centred.
    static func classic(days: Int, in box: CGSize) -> [CGRect?] {
        func step(_ cols: Int) -> CGFloat { min(box.width / CGFloat(cols), box.height / CGFloat((days + cols - 1) / cols)) }
        let cols = (1...days).max { step($0) < step($1) } ?? 1
        let s = step(cols), rows = (days + cols - 1) / cols
        let left = (box.width - s * CGFloat(cols)) / 2, top = (box.height - s * CGFloat(rows)) / 2
        return (0..<days).map { i in
            let r = i / cols, inRow = r == rows - 1 ? days - r * cols : cols
            return dot(x: left + CGFloat(cols - inRow) * s / 2 + CGFloat(i % cols) * s, y: top + CGFloat(r) * s, step: s)
        }
    }

    struct Months { let cells: [CGRect?], labels: [CGRect] }
    /// A block a month, `cols` across, Monday first, room for its name over each.
    static func calendar(first: Day, days: Int, cols: Int, label: CGFloat, in box: CGSize) -> Months {
        let rows = 12 / cols
        let high = box.height / CGFloat(rows)
        let s = min(box.width / CGFloat(8 * cols - 1), (high - label) / 6.5) // six weeks and some air before the next name
        let across = cols > 1 ? (box.width - 7 * s) / CGFloat(cols - 1) : 0
        let corner = { (m: Int) in CGPoint(x: CGFloat(m % cols) * across, y: CGFloat(m / cols) * high) }
        let cells: [CGRect?] = (0..<days).map { i in
            let day = first + i, at = corner(day.month - 1)
            let c = Day(day.year, day.month, 1).weekday - 1 + day.day - 1
            return dot(x: at.x + CGFloat(c % 7) * s, y: at.y + label + CGFloat(c / 7) * s, step: s)
        }
        return Months(cells: cells, labels: (0..<12).map { CGRect(origin: corner($0), size: CGSize(width: 7 * s, height: label)) })
    }

    /// A row a month, its name in the first `label` points.
    static func rows(first: Day, days: Int, label: CGFloat, in box: CGSize) -> Months {
        // Rows no further apart than reads as one block, centred in a tall box.
        let s = (box.width - label) / 31, high = min(box.height / 12, s * 2.4), top = (box.height - 12 * high) / 2
        let cells: [CGRect?] = (0..<days).map { i in
            let day = first + i
            return dot(x: label + CGFloat(day.day - 1) * s, y: top + (CGFloat(day.month) - 0.5) * high - s / 2, step: s)
        }
        return Months(cells: cells, labels: (0..<12).map { CGRect(x: 0, y: top + (CGFloat($0) + 0.5) * high - 7, width: label, height: 14) })
    }

    /// Only today's month, as big as the box allows.
    static func month(of today: Day, days: Int, in box: CGSize) -> [CGRect?] {
        let first = Day(today.year, 1, 1), start = Day(today.year, today.month, 1), lead = start.weekday - 1
        let rows = (lead + today.lengthOfMonth + 6) / 7
        let s = min(box.width / 7, box.height / CGFloat(rows))
        return (0..<days).map { i in
            let n = first + i - start
            guard n >= 0, n < today.lengthOfMonth else { return nil }
            return dot(x: CGFloat((lead + n) % 7) * s, y: CGFloat((lead + n) / 7) * s, step: s)
        }
    }

    /// A spoke a week from twelve o'clock, Monday nearest the middle.
    static func spokes(first: Day, days: Int, in side: CGFloat) -> [CGRect?] {
        let lead = first.weekday - 1, weeks = (lead + days + 6) / 7
        let outer = side / 2 * 0.95, inner = outer * 0.5, gap = (outer - inner) / 6
        return (0..<days).map { i in
            let k = CGFloat((lead + i) % 7), r = inner + k * gap
            let a = 2 * CGFloat.pi * (CGFloat((lead + i) / 7) + 0.5) / CGFloat(weeks) - .pi / 2
            let d = min(gap, 2 * .pi * r / CGFloat(weeks)) * 0.84
            return CGRect(x: side / 2 + r * cos(a) - d / 2, y: side / 2 + r * sin(a) - d / 2, width: d, height: d)
        }
    }

    /// `count` dots round a circle from twelve o'clock.
    static func ring(count: Int, in side: CGFloat) -> [CGRect?] {
        let d = min(2 * .pi * side / 2 / CGFloat(count) * 0.8, side * 0.08), r = side / 2 - d
        return (0..<count).map { i in
            let a = 2 * CGFloat.pi * (CGFloat(i) + 0.5) / CGFloat(count) - .pi / 2
            return CGRect(x: side / 2 + r * cos(a) - d / 2, y: side / 2 + r * sin(a) - d / 2, width: d, height: d)
        }
    }

    private static func dot(x: CGFloat, y: CGFloat, step: CGFloat) -> CGRect {
        CGRect(x: x + step * 0.11, y: y + step * 0.11, width: step * 0.78, height: step * 0.78)
    }
}

/// Dots at given places, one path a strength, a ring round `now`.
struct YearCells: View {
    let levels: [Double?]
    /// The day with a ring round it, if any.
    var now: Int? = nil
    let place: (CGSize) -> [CGRect?]
    let p: YearPalette
    var round = false
    var body: some View {
        GeometryReader { g in
            let shape = p.dots ?? (round ? .round : .square)
            // Android's squares are a little sharper than the app's; a pixel fills the gap to the next.
            let corner = shape == .square ? 0.22 : shape.radius
            let cells = place(g.size).map { c in c.map { $0.insetBy(dx: $0.width * (1 - shape.grow) / 2, dy: $0.width * (1 - shape.grow) / 2) } }
            let tones = Dictionary(grouping: zip(levels, cells).filter { $0.1 != nil }, by: { YearTone($0.0) })
            ZStack(alignment: .topLeading) {
                ForEach(YearTone.all, id: \.self) { tone in
                    let fill = CellsShape(cells: (tones[tone] ?? []).compactMap(\.1), corner: corner).fill(p.fill(tone))
                    if tone == .done { fill.widgetAccentable() } else { fill }
                }
                if let now, cells.indices.contains(now), let c = cells[now] {
                    CellsShape(cells: [c.insetBy(dx: -c.width * 0.26, dy: -c.width * 0.26)], corner: corner)
                        .stroke(p.ink, lineWidth: max(1, c.width * 0.13))
                }
            }
        }
    }
}

/// The year with its months named; `now` also makes this month's name bold.
struct YearMonths: View {
    let levels: [Double?]
    let first: Day
    var now: Int? = nil
    let p: YearPalette
    let font: CGFloat
    var wide = false
    let place: (CGSize) -> YearPlace.Months
    var body: some View {
        GeometryReader { g in
            let months = place(g.size), current = now.map { (first + $0).month - 1 }
            ZStack(alignment: .topLeading) {
                YearCells(levels: levels, now: now, place: { _ in months.cells }, p: p, round: true)
                ForEach(0..<12, id: \.self) { m in
                    let at = months.labels[m]
                    Text(Day(first.year, m + 1, 1).start.formatted(.dateTime.month(wide ? .wide : .abbreviated)))
                        .font(p.font(font, m == current ? .bold : .regular)).foregroundStyle(m == current ? p.ink : p.dim)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(width: at.width, height: at.height, alignment: .topLeading)
                        .offset(x: at.minX + 1, y: at.minY)
                }
            }
        }
    }
}

struct YearHomeView: View {
    let entry: YearHomeEntry
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetFamily) private var widgetFamily
    @Environment(\.widgetRenderingMode) private var renderingMode
    /// Set by the debug gallery, which isn't a real widget.
    var size: WidgetFamily? = nil
    var forceAccented = false

    private var family: WidgetFamily { size ?? widgetFamily }
    private var y: YearDots { entry.year }
    private var now: Int { y.dayOfYear - 1 }
    private var first: Day { Day(y.today.year, 1, 1) }
    private var bare: Bool { entry.config.show == .year }
    private var today: String? { bare || y.habits == 0 ? nil : "\(y.doneToday)/\(y.habits) today" }
    private var count: String { "\(y.dayOfYear) / \(y.days)" }
    /// Also for the debug gallery, which paints the card a real widget gets from the system.
    static func palette(_ config: YearHomeConfig, scheme: ColorScheme, accented: Bool) -> YearPalette { .resolve(config.look, dots: config.dots.shape, scheme: scheme, accented: accented) }

    var body: some View {
        let p = Self.palette(entry.config, scheme: scheme, accented: renderingMode == .accented || forceAccented)
        Group {
            switch entry.config.type {
            case .classic: classic(p)
            case .calendar: calendar(p)
            case .number: number(p)
            case .ring: ring(p)
            }
        }
        .foregroundStyle(p.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Day \(y.dayOfYear) of \(y.days)" + (today.map { ", \($0)" } ?? ""))
        .containerBackground(for: .widget) { p.base.card }
        .widgetURL(URL(string: "habitdots://habits")!)
    }

    private func words(_ parts: [String?], _ p: YearPalette) -> some View {
        Text(parts.compactMap { $0 }.joined(separator: "  ·  "))
            .font(.system(size: family == .systemLarge ? 12 : 11, design: .monospaced)).foregroundStyle(p.dim).lineLimit(1).minimumScaleFactor(0.8)
    }

    private func dots(_ p: YearPalette) -> some View {
        let days = y.days
        return YearCells(levels: y.levels, now: now, place: { YearPlace.classic(days: days, in: $0) }, p: p)
    }

    /// Small: dots only, there's no room for words beside a whole year.
    private func classic(_ p: YearPalette) -> some View {
        VStack(spacing: family == .systemLarge ? 12 : 9) {
            dots(p)
            if family != .systemSmall && entry.config.text { words([today, count], p) }
        }
    }

    @ViewBuilder
    private func calendar(_ p: YearPalette) -> some View {
        let days = y.days, day = y.today, first = first
        if family == .systemSmall {
            VStack(alignment: .leading, spacing: 10) {
                Text(day.start.formatted(.dateTime.month(.wide))).font(p.font(14, .semibold)).lineLimit(1)
                YearCells(levels: y.levels, now: now, place: { YearPlace.month(of: day, days: days, in: $0) }, p: p, round: true)
            }
        } else {
            let large = family == .systemLarge, cols = large ? 4 : 6, label: CGFloat = large ? 17 : 15
            VStack(spacing: 8) {
                // The whole name where a month is wide enough for "September", else "Sep".
                YearMonths(levels: y.levels, first: first, now: now, p: p, font: large ? 12 : 11, wide: large) {
                    YearPlace.calendar(first: first, days: days, cols: cols, label: label, in: $0)
                }
                if large && entry.config.text { words([String(day.year), today ?? count], p) }
            }
        }
    }

    /// Full days so far (or days gone), big; the dots under or beside it.
    @ViewBuilder
    private func number(_ p: YearPalette) -> some View {
        let n = bare ? y.dayOfYear : y.levels.filter { ($0 ?? 0) >= 1 }.count
        let unit = bare ? (n == 1 ? "day in" : "days in") : (n == 1 ? "full day" : "full days")
        let big = { (size: CGFloat) in
            Text("\(n)").font(p.font(size, .bold)).kerning(-size * 0.04).lineLimit(1).minimumScaleFactor(0.5)
        }
        let under = VStack(alignment: .leading, spacing: 1) {
            Text(unit).font(p.font(13, .semibold))
            Text("of \(y.days)").font(p.font(12, .medium)).foregroundStyle(p.dim)
        }
        switch family {
        case .systemSmall:
            VStack(alignment: .leading, spacing: 0) {
                big(60)
                Text(unit).font(p.font(13, .medium)).foregroundStyle(p.dim)
                Spacer(minLength: 6)
                // The last four weeks, or as many days as the year has had.
                let from = max(now - 27, 0)
                let recent = Array(y.levels[from..<min(from + 28, y.days)])
                YearCells(levels: recent, now: now - from, place: { box in
                    let s = box.width / 14
                    return recent.indices.map { CGRect(x: CGFloat($0 % 14) * s + s * 0.11, y: CGFloat($0 / 14) * s + s * 0.11, width: s * 0.78, height: s * 0.78) }
                }, p: p)
                .aspectRatio(7, contentMode: .fit)
            }
        case .systemMedium:
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 0) { big(60); under; Spacer(minLength: 0) }.frame(width: 108, alignment: .leading)
                dots(p)
            }
        default:
            VStack(spacing: 14) {
                HStack(alignment: .lastTextBaseline, spacing: 12) { big(104); under; Spacer(minLength: 0) }
                dots(p)
            }
        }
    }

    /// Small and medium: a dot a week. Large: every day, a spoke a week.
    @ViewBuilder
    private func ring(_ p: YearPalette) -> some View {
        let first = first, days = y.days
        let middle = { (size: CGFloat) in
            VStack(spacing: 0) {
                Text("\(y.dayOfYear)").font(p.font(size, .bold)).monospacedDigit()
                Text("of \(days)").font(p.font(12, .medium)).foregroundStyle(p.dim)
            }
        }
        if family == .systemLarge {
            YearCells(levels: y.levels, now: now, place: { YearPlace.spokes(first: first, days: days, in: min($0.width, $0.height)) }, p: p, round: true)
                .overlay { middle(44) }.aspectRatio(1, contentMode: .fit)
        } else {
            let weeks = y.weeks
            let circle = YearCells(levels: weeks.levels, now: weeks.now, place: { YearPlace.ring(count: weeks.levels.count, in: min($0.width, $0.height)) }, p: p, round: true)
                .overlay { middle(36) }.aspectRatio(1, contentMode: .fit)
            if family == .systemSmall { circle } else {
                HStack(spacing: 20) {
                    circle
                    VStack(alignment: .leading, spacing: 10) {
                        Text("This week").font(p.font(15, .semibold))
                        YearCells(levels: thisWeek, now: y.today.weekday - 1, place: { box in
                            let s = box.width / 7
                            return (0..<7).map { CGRect(x: CGFloat($0) * s + s * 0.11, y: s * 0.11, width: s * 0.78, height: s * 0.78) }
                        }, p: p, round: true)
                        .aspectRatio(7, contentMode: .fit)
                        if entry.config.text { words([today ?? count], p) }
                    }
                }
            }
        }
    }

    /// Monday to Sunday; days outside this year are faint.
    private var thisWeek: [Double?] {
        (0..<7).map { n in
            let i = y.today.weekStart + n - first
            return y.levels.indices.contains(i) ? y.levels[i] : nil
        }
    }
}

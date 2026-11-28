import Photos
import SwiftUI
import HabitData
import HabitDesign
import HabitDomain

/*
 * "Year in dots" as a lock-screen picture, ported from Android's LockWallpaper.draw. iOS apps can't
 * set the lock wallpaper themselves, so the picture is saved to Photos, and the user sets it from
 * there (Photos › Share › Use as Wallpaper). The lock-screen widgets show the same year live.
 */

enum LockLayout: String, CaseIterable, Codable { case grid, months, calendar, ring }
enum LockShape: String, CaseIterable, Codable { case square, circle, pixel, diamond, dash }
enum LockFill: String, CaseIterable, Codable { case solid, outline, glow }
enum LockTheme: String, CaseIterable, Codable { case dark, light, black, eink }
enum LockFont: String, CaseIterable, Codable { case mono, sans, serif, pixel, dot }
enum LockLabel: String, CaseIterable, Codable { case today, count, percent, months, year, text }
enum LockData: String, CaseIterable, Codable { case all, habit, year }

struct LockStyle: Hashable, Codable {
    var layout = LockLayout.grid
    var shape = LockShape.square
    var fill = LockFill.solid
    var theme = LockTheme.dark
    var font = LockFont.mono
    var wide = true
    var labels: Set<LockLabel> = [.today, .count]
    var text = "Every day is a dot."
    var data = LockData.all
    /// The habit shown when `data` is `.habit`.
    var habit: Int64 = 0

    /// Free: the grid of square dots, all habits or just the year, dark or light, mono, any label but your own text.
    var pro: Bool {
        layout != .grid || shape != .square || fill != .solid || data == .habit || theme == .black || theme == .eink || font != .mono || labels.contains(.text)
    }

    /// The year this style draws.
    func year(_ store: HabitStore) async -> YearDots? {
        try? await store.db.read { [data, habit] in try YearDots.load($0, habit: data == .habit ? habit : nil, yearOnly: data == .year) }
    }

    /// The look kept for the lock screen page (Android keeps the same fields in its prefs).
    static var saved: LockStyle {
        get { UserDefaults.standard.data(forKey: "lockStyle").flatMap { try? JSONDecoder().decode(LockStyle.self, from: $0) } ?? LockStyle() }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "lockStyle") }
    }

    /// What is drawn: this, or without Pro the free look nearest to it.
    func effective(pro owned: Bool) -> LockStyle {
        guard pro && !owned else { return self }
        var s = LockStyle()
        s.data = data == .year ? .year : .all
        s.theme = theme == .light || theme == .eink ? .light : .dark
        s.wide = wide
        s.labels = labels.subtracting([.text])
        return s
    }

    /// The eight looks, as on Android.
    static let presets: [(String, LockStyle)] = [
        ("Classic", LockStyle()),
        ("Calendar", LockStyle(layout: .calendar, shape: .circle, theme: .light, font: .sans, labels: [.months, .year])),
        ("Months", LockStyle(layout: .months, shape: .pixel, theme: .black, labels: [.months, .percent])),
        ("Ring", LockStyle(layout: .ring, shape: .circle, font: .sans, labels: [.percent], data: .year)),
        ("Dot matrix", LockStyle(shape: .circle, fill: .glow, theme: .black, font: .pixel, labels: [.count])),
        ("Outline", LockStyle(shape: .circle, fill: .outline, theme: .light, font: .sans, wide: false, labels: [.today])),
        ("E-ink", LockStyle(layout: .months, theme: .eink, wide: false, labels: [.months, .text], text: "One day at a time.")),
        ("Serif", LockStyle(layout: .calendar, shape: .dash, font: .serif, wide: false, labels: [.year, .text])),
    ]
}

/// The picture: the dots centred a little below the middle (clear of the clock above), today ringed,
/// one line of words under them.
struct YearPicture: View {
    let year: YearDots
    let style: LockStyle

    private struct Colors { let bg: UInt32, ink: UInt32, empty: UInt32, future: UInt32, dim: UInt32 }
    private var colors: Colors {
        switch style.theme {
        case .dark: Colors(bg: 0x141414, ink: 0xE8E7E3, empty: 0x3A3A39, future: 0x242423, dim: 0x8D8C88)
        case .light: Colors(bg: 0xF7F7F5, ink: 0x262624, empty: 0xCFCECA, future: 0xE8E7E3, dim: 0x7A7975)
        case .black: Colors(bg: 0x000000, ink: 0xFFFFFF, empty: 0x2C2C2C, future: 0x141414, dim: 0x8A8A8A)
        case .eink: Colors(bg: 0xDCDCD8, ink: 0x2B2B2B, empty: 0xB9B9B4, future: 0xCDCDC8, dim: 0x5F5F5B)
        }
    }

    private func font(_ size: CGFloat) -> Font {
        switch style.font {
        case .mono: .system(size: size, design: .monospaced)
        case .sans: .system(size: size)
        case .serif: .system(size: size, design: .serif)
        case .pixel: .custom("VT323-Regular", size: size)
        case .dot: .custom("DotGothic16-Regular", size: size)
        }
    }

    private static let letters = ["J", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D"]

    private struct Cell { let day: Int; let x: CGFloat; let y: CGFloat; let d: CGFloat; var letter: String? = nil }
    private struct Grid { let cells: [Cell]; let top: CGFloat; let bottom: CGFloat; let left: CGFloat; let step: CGFloat; let ring: Bool; let monthRows: Bool }

    var body: some View {
        Canvas { ctx, size in draw(&ctx, size) }
            .background(Color(hex: colors.bg))
    }

    private func place(_ bx: CGFloat, _ by: CGFloat, _ bw: CGFloat, _ bh: CGFloat) -> Grid {
        let days = year.days
        let y = year.today.year
        var out: [Cell] = []
        switch style.layout {
        case .grid:
            let cols = 20, rows = (days + cols - 1) / cols
            let step = min(bw / CGFloat(cols), bh / CGFloat(rows))
            let gx = bx + (bw - step * CGFloat(cols)) / 2, gy = by + (bh - step * CGFloat(rows)) / 2
            for i in 0..<days {
                let r = i / cols
                // The last row centred: 365 never fills one.
                let inRow = r == rows - 1 ? days - r * cols : cols
                out.append(Cell(day: i, x: gx + CGFloat(cols - inRow) * step / 2 + CGFloat(i % cols) * step, y: gy + CGFloat(r) * step, d: step))
            }
            return Grid(cells: out, top: gy, bottom: gy + CGFloat(rows) * step, left: gx, step: step, ring: false, monthRows: false)
        case .months:
            let lab = style.labels.contains(.months) ? 2 : 0
            let cols = 31 + lab
            let step = min(bw / CGFloat(cols), bh / 12)
            let gx = bx + (bw - step * CGFloat(cols)) / 2 + CGFloat(lab) * step, gy = by + (bh - step * 12) / 2
            var i = 0
            for m in 0..<12 {
                for d in 0..<Day(y, m + 1, 1).lengthOfMonth { out.append(Cell(day: i, x: gx + CGFloat(d) * step, y: gy + CGFloat(m) * step, d: step)); i += 1 }
            }
            return Grid(cells: out, top: gy, bottom: gy + 12 * step, left: gx - CGFloat(lab) * step, step: step, ring: false, monthRows: true)
        case .calendar:
            let cols = 3 * 7 + 2, rows = 4 * 7 + 3
            let step = min(bw / CGFloat(cols), bh / CGFloat(rows))
            let gx = bx + (bw - step * CGFloat(cols)) / 2, gy = by + (bh - step * CGFloat(rows)) / 2
            var i = 0
            for m in 0..<12 {
                let ox = gx + CGFloat(m % 3) * 8 * step
                let oy = gy + CGFloat(m / 3) * 8 * step + step // a row on top for the month letter
                let first = Day(y, m + 1, 1)
                let start = first.weekday - 1 // Monday first
                for d in 0..<first.lengthOfMonth {
                    let p = start + d
                    out.append(Cell(day: i, x: ox + CGFloat(p % 7) * step, y: oy + CGFloat(p / 7) * step * 0.86, d: step * 0.86)); i += 1
                }
                out.append(Cell(day: -1, x: ox, y: oy - step * 0.95, d: step, letter: Self.letters[m]))
            }
            return Grid(cells: out, top: gy, bottom: gy + CGFloat(rows) * step, left: gx, step: step, ring: false, monthRows: false)
        case .ring:
            let r = min(bw, bh) / 2 * 0.92
            let cx = bx + bw / 2, cy = by + bh / 2
            let d = 2 * .pi * r / CGFloat(days) * 1.15
            for i in 0..<days {
                let a = -Double.pi / 2 + 2 * Double.pi * Double(i) / Double(days)
                out.append(Cell(day: i, x: cx + r * cos(a) - d / 2, y: cy + r * sin(a) - d / 2, d: d))
            }
            return Grid(cells: out, top: cy - r, bottom: cy + r, left: cx - r, step: d, ring: true, monthRows: false)
        }
    }

    private func shapePath(_ shape: LockShape, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat) -> Path {
        switch shape {
        case .circle: Path(ellipseIn: CGRect(x: x, y: y, width: s, height: s))
        case .diamond: Path { p in p.move(to: CGPoint(x: x + s / 2, y: y)); p.addLine(to: CGPoint(x: x + s, y: y + s / 2)); p.addLine(to: CGPoint(x: x + s / 2, y: y + s)); p.addLine(to: CGPoint(x: x, y: y + s / 2)); p.closeSubpath() }
        case .dash: Path(roundedRect: CGRect(x: x, y: y + s * 0.35, width: s, height: s * 0.3), cornerRadius: s * 0.15)
        case .pixel: Path(CGRect(x: x, y: y, width: s, height: s))
        case .square: Path(roundedRect: CGRect(x: x, y: y, width: s, height: s), cornerRadius: s * 0.22)
        }
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let c = colors, w = size.width, h = size.height
        let days = year.days, today = year.dayOfYear - 1
        let u = w / 540
        // Months is 31 dots wide and the calendar 31 rows tall: they get the room the others don't need.
        let bw = w * (style.layout == .months && style.wide ? 0.9 : style.wide ? 0.8 : 0.66)
        let bh = h * (style.layout == .ring ? 0.34 : style.layout == .calendar ? 0.36 : 0.30)
        let grid = place((w - bw) / 2, h * 0.52 - bh / 2, bw, bh)

        for cell in grid.cells {
            if let letter = cell.letter {
                if style.labels.contains(.months) {
                    ctx.draw(Text(letter).font(font(cell.d * 0.8)).foregroundStyle(Color(hex: c.dim)), at: CGPoint(x: cell.x, y: cell.y + cell.d * 0.4), anchor: .leading)
                }
                continue
            }
            let i = cell.day
            let level: Double? = i > today || i >= days ? nil : year.levels[i]
            let k: CGFloat = style.shape == .pixel ? 0.9 : grid.ring ? 1 : 0.74
            let sz = cell.d * k
            let x = cell.x + (cell.d - sz) / 2, y = cell.y + (cell.d - sz) / 2
            let path = shapePath(style.shape, x, y, sz)
            let done = (level ?? 0) > 0
            if style.fill == .outline && !done {
                ctx.stroke(path, with: .color(Color(hex: level == nil ? c.future : c.dim)), lineWidth: max(1, sz * 0.12))
            } else {
                let color: Color = level == nil ? Color(hex: c.future) : level! <= 0 ? Color(hex: c.empty) : mix(c.empty, c.ink, 0.35 + 0.65 * level!)
                ctx.fill(path, with: .color(color))
            }
            if style.fill == .glow, let level, level >= 1 {
                ctx.stroke(path, with: .color(Color(hex: c.ink).opacity(0.28)), lineWidth: sz * 0.22)
            }
            if i == today {
                // Today: a ring around its dot, so the eye finds "now".
                let g = sz * 0.26
                ctx.stroke(shapePath(style.shape == .dash ? .square : style.shape, x - g, y - g, sz + 2 * g), with: .color(Color(hex: c.ink)), lineWidth: max(1.5, sz * 0.13))
            }
        }
        if grid.monthRows && style.labels.contains(.months) {
            for (m, l) in Self.letters.enumerated() {
                ctx.draw(Text(l).font(font(grid.step * 0.85)).foregroundStyle(Color(hex: c.dim)),
                         at: CGPoint(x: grid.left, y: grid.top + CGFloat(m) * grid.step + grid.step * 0.5), anchor: .leading)
            }
        }

        // Words under the dots, in one line; on the ring the percentage sits in its middle.
        let percent = "\(year.percent)%"
        var parts: [String] = []
        if style.labels.contains(.today) && year.habits > 0 { parts.append("\(year.doneToday)/\(year.habits) today") }
        if style.labels.contains(.count) { parts.append("\(year.dayOfYear) / \(days)") }
        if style.labels.contains(.percent) && !grid.ring { parts.append(percent) }
        if style.labels.contains(.year) { parts.append("\(year.today.year)") }
        let fs = u * (style.font == .pixel ? 24 : style.font == .serif ? 22 : 17)
        var line = grid.bottom + fs * 1.9
        if grid.ring {
            let cy = (grid.top + grid.bottom) / 2
            if style.labels.contains(.percent) {
                ctx.draw(Text(percent).font(font(u * (style.font == .serif ? 78 : 64))).foregroundStyle(Color(hex: c.ink)), at: CGPoint(x: w / 2, y: cy))
            }
            if !parts.isEmpty {
                ctx.draw(Text(parts.joined(separator: "  ·  ")).font(font(fs)).foregroundStyle(Color(hex: c.dim)), at: CGPoint(x: w / 2, y: cy + 52 * u))
            }
        } else if !parts.isEmpty {
            ctx.draw(Text(parts.joined(separator: "  ·  ")).font(font(fs)).foregroundStyle(Color(hex: c.dim)), at: CGPoint(x: w / 2, y: line - fs * 0.35))
            line += fs * 1.6
        }
        if style.labels.contains(.text), !style.text.trimmingCharacters(in: .whitespaces).isEmpty {
            let ts = u * (style.font == .serif ? 28 : 18)
            ctx.draw(Text(String(style.text.prefix(40))).font(font(ts)).foregroundStyle(Color(hex: c.ink)),
                     at: CGPoint(x: w / 2, y: grid.ring ? grid.bottom + fs * 2 : line + 4 * u - ts * 0.35))
        }
    }

    private func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> Color {
        func ch(_ v: UInt32, _ s: UInt32) -> Double { Double((v >> s) & 0xFF) / 255 }
        let t = min(max(t, 0), 1)
        return Color(.sRGB, red: ch(a, 16) + (ch(b, 16) - ch(a, 16)) * t, green: ch(a, 8) + (ch(b, 8) - ch(a, 8)) * t, blue: ch(a, 0) + (ch(b, 0) - ch(a, 0)) * t)
    }
}

/// Settings › Lock screen: the look in use, the eight looks to start from, Edit for the rest, and
/// the picture saved to Photos.
struct LockScreenPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var store = Store.shared
    @State private var style = LockStyle.saved
    @State private var year = YearDots.sample()
    @State private var looks = YearDots.sample()
    @State private var editing = false
    @State private var paywall = false
    @State private var message: String?
    @State private var saving = false

    var body: some View {
        let shown = style.effective(pro: store.active)
        ScrollView {
            VStack(spacing: 18) {
                LockPhone(year: year, style: shown, width: 190).padding(.top, 8)
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(LockStyle.presets.indices, id: \.self) { i in
                            let (n, s) = LockStyle.presets[i]
                            let next = with(s) { $0.habit = style.habit }
                            Button { withAnimation(.snappy) { style = next } } label: {
                                VStack(spacing: 6) {
                                    LockPhone(year: looks, style: s, width: 64)
                                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(next == style ? palette.ink : .clear, lineWidth: 2).padding(-4))
                                    HStack(spacing: 4) {
                                        Text(n).font(Type.labelMedium).foregroundStyle(next == style ? palette.ink : palette.dim)
                                        if s.pro && !store.active { Image("Icons/ui-sparkle-fill").resizable().frame(width: 9, height: 9).foregroundStyle(palette.dim) }
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(n)
                            .accessibilityAddTraits(next == style ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 20).padding(.vertical, 6)
                }
                .scrollIndicators(.hidden)
                HStack(spacing: 10) {
                    Button { editing = true } label: {
                        Text("Edit").font(Type.titleSmall).foregroundStyle(palette.ink)
                            .frame(maxWidth: .infinity).frame(height: 50).background(palette.tile, in: Capsule())
                    }
                    .buttonStyle(Bouncy(scale: 0.97))
                    Button(action: save) {
                        ZStack {
                            if saving { ProgressView().tint(palette.onInk) } else { Text(style.pro && !store.active ? "Get Pro" : "Save to Photos").font(Type.titleSmall) }
                        }
                        .foregroundStyle(palette.onInk).frame(maxWidth: .infinity).frame(height: 50)
                        .background(palette.ink, in: Capsule())
                    }
                    .buttonStyle(Bouncy(scale: 0.97))
                    .disabled(saving)
                }
                .padding(.horizontal, 20)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Set it as your lock screen").font(Type.titleSmall)
                    Text("Open Photos, pick the picture, tap Share › Use as Wallpaper. iOS doesn't let apps change the wallpaper themselves, so save a new one now and then; the Year in dots lock-screen widgets update on their own.")
                        .font(Type.bodySmall).foregroundStyle(palette.dim)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
            }
            .padding(.bottom, 24)
        }
        .navigationTitle("Lock screen")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $paywall) { Paywall() }
        .fullScreenCover(isPresented: $editing) {
            LockEditor(initial: style) { style = $0; editing = false } onCancel: { editing = false }
        }
        .overlay(alignment: .bottom) {
            if let message { Toast(text: message).padding(.bottom, 24).task { try? await _Concurrency.Task.sleep(for: .seconds(2)); self.message = nil } }
        }
        .animation(.snappy, value: message)
        .task { if let y = await LockStyle().year(model.store) { looks = y } }
        .task(id: [shown.data.rawValue, "\(shown.habit)"]) { if let y = await shown.year(model.store) { year = y } }
        .onChange(of: style) { _, s in LockStyle.saved = s }
    }

    private func save() {
        guard !style.pro || store.active else { paywall = true; return }
        saving = true
        let size = UIScreen.main.bounds.size
        let renderer = ImageRenderer(content: YearPicture(year: year, style: style).frame(width: size.width, height: size.height))
        renderer.scale = UIScreen.main.scale
        guard let image = renderer.uiImage else { saving = false; message = "Couldn't draw the picture"; return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                _Concurrency.Task { @MainActor in saving = false; message = "Allow HabitDots to add photos in Settings" }
                return
            }
            PHPhotoLibrary.shared().performChanges({ PHAssetChangeRequest.creationRequestForAsset(from: image) }) { ok, _ in
                _Concurrency.Task { @MainActor in saving = false; message = ok ? "Saved to Photos" : "Couldn't save the picture" }
            }
        }
    }
}

private func with<T>(_ v: T, _ change: (inout T) -> Void) -> T { var v = v; change(&v); return v }

/// The picture in a phone: black bezel, the wallpaper, a clock on it so it reads as a lock screen.
struct LockPhone: View {
    let year: YearDots
    let style: LockStyle
    let width: CGFloat
    var clock = true
    var body: some View {
        let screen = UIScreen.main.bounds.size
        let height = width * screen.height / screen.width
        let light = style.theme == .light || style.theme == .eink
        YearPicture(year: year, style: style)
            .frame(width: screen.width, height: screen.height)
            .scaleEffect(width / screen.width)
            .frame(width: width, height: height)
            .overlay(alignment: .top) {
                if clock {
                    Text("9:41").font(.system(size: width * 0.2, weight: .semibold, design: .rounded))
                        .foregroundStyle(light ? Color(hex: 0x262624) : Color(hex: 0xE8E7E3)).padding(.top, height * 0.11)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: width * 0.14, style: .continuous))
            .padding(width * 0.03)
            .background(Color.black, in: RoundedRectangle(cornerRadius: width * 0.17, style: .continuous))
    }
}

/// The look, edited like the phone's own lock screen editor: the picture big on top, the choices in
/// tabs below, each drawn as what it gives. Pro choices can be tried; Done asks for Pro only if the
/// look needs it.
struct LockEditor: View {
    let initial: LockStyle
    let onDone: (LockStyle) -> Void
    let onCancel: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var store = Store.shared
    @State private var style = LockStyle()
    @State private var year = YearDots.sample()
    @State private var looks = YearDots.sample()
    @State private var tab = 0
    @State private var paywall = false
    private let tabs = ["Looks", "Layout", "Dots", "Words", "Colors"]

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { g in
                let screen = UIScreen.main.bounds.size
                let width = min(g.size.width - 40, (g.size.height - 16) * screen.width / screen.height)
                ZStack(alignment: .top) {
                    LockPhone(year: year, style: style, width: width)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    HStack {
                        pill("Cancel", action: onCancel)
                        Spacer()
                        // Try anything; keeping a Pro look needs Pro.
                        pill("Done") { if !style.pro || store.active { onDone(style) } else { paywall = true } }
                    }
                    .padding(.horizontal, 16)
                }
            }
            .padding(.top, 8).padding(.bottom, 16)
            VStack(spacing: 0) {
                ScrollView(.horizontal) {
                    HStack(spacing: 4) {
                        ForEach(tabs.indices, id: \.self) { i in
                            Button { tab = i } label: {
                                Text(tabs[i]).font(Type.titleSmall).foregroundStyle(i == tab ? palette.ink : palette.dim)
                                    .padding(.horizontal, 16).padding(.vertical, 10)
                                    .background { if i == tab { Capsule().fill(palette.tile) } }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                }
                .scrollIndicators(.hidden)
                Divider().overlay(palette.hairline)
                VStack(alignment: .leading, spacing: 10) {
                    switch tab {
                    case 0: looksTab
                    case 1: layoutTab
                    case 2: dotsTab
                    case 3: wordsTab
                    default: colorsTab
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .frame(height: 232, alignment: .top)
                .padding(.top, 14)
            }
            .padding(.top, 14)
            // The panel runs on under the home indicator.
            .background(UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous).fill(palette.surfaceLow).ignoresSafeArea(edges: .bottom))
        }
        .background(palette.tile)
        .fullScreenCover(isPresented: $paywall) { Paywall() }
        .onAppear { style = initial }
        .task { if let y = await LockStyle().year(model.store) { looks = y } }
        .task(id: [style.data.rawValue, "\(style.habit)"]) { if let y = await style.year(model.store) { year = y } }
    }

    private func pill(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text).font(Type.titleSmall).foregroundStyle(.white)
                .padding(.horizontal, 20).padding(.vertical, 11)
                .background(.black.opacity(0.35), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var locked: Bool { !store.active }

    // ---- Tabs ----

    private var looksTab: some View {
        choices {
            ForEach(LockStyle.presets.indices, id: \.self) { i in
                let (n, s) = LockStyle.presets[i]
                let next = with(s) { $0.habit = style.habit }
                choice(next == style, s.pro && locked, n, round: false) { style = next } content: {
                    LockPhone(year: looks, style: s, width: 72, clock: false)
                }
            }
        }
    }

    private var layoutTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            choices {
                ForEach([("Grid", LockLayout.grid), ("Months", .months), ("Calendar", .calendar), ("Ring", .ring)], id: \.0) { n, l in
                    let next = with(style) { $0.layout = l; $0.labels.remove(.text) }
                    choice(style.layout == l, with(style) { $0.layout = l }.pro && locked, n, round: false) { style.layout = l } content: {
                        LockPhone(year: year, style: next, width: 52, clock: false)
                    }
                }
                VStack(spacing: 8) {
                    textChoice("Wide", style.wide, false) { style.wide = true }
                    textChoice("Compact", !style.wide, false) { style.wide = false }
                }
            }
            choices {
                textChoice("All habits", style.data == .all, false) { style.data = .all }
                textChoice("Year only", style.data == .year, false) { style.data = .year }
                ForEach(model.rows ?? [], id: \.id) { row in
                    let first = model.rows?.first?.id
                    let on = style.data == .habit && (style.habit == row.id || (style.habit == 0 && first == row.id))
                    textChoice(row.tracker.name, on, locked) { style.data = .habit; style.habit = row.id }
                }
            }
        }
    }

    private var dotsTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            choices {
                ForEach(LockShape.allCases, id: \.self) { s in
                    choice(style.shape == s, with(style) { $0.shape = s }.pro && locked, s.rawValue.capitalized) { style.shape = s } content: {
                        DotsSample(shape: s, fill: .solid)
                    }
                }
            }
            choices {
                ForEach(LockFill.allCases, id: \.self) { f in
                    choice(style.fill == f, with(style) { $0.fill = f }.pro && locked, f.rawValue.capitalized) { style.fill = f } content: {
                        DotsSample(shape: style.shape, fill: f)
                    }
                }
            }
        }
    }

    private var wordsTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            choices {
                ForEach([("2/3 today", LockLabel.today), ("293 / 365", .count), ("80%", .percent), ("Months", .months), ("\(Day.today.year)", .year), ("Your text", .text)], id: \.1) { n, l in
                    let on = style.labels.contains(l)
                    textChoice(n, on, l == .text && locked) { if on { style.labels.remove(l) } else { style.labels.insert(l) } }
                }
            }
            choices {
                ForEach(LockFont.allCases, id: \.self) { f in
                    choice(style.font == f, with(style) { $0.font = f }.pro && locked, nil) { style.font = f } content: {
                        Text("12").font(fontSample(f)).foregroundStyle(palette.ink)
                    }
                }
            }
            if style.labels.contains(.text) {
                TextField("Your words", text: Binding(get: { style.text }, set: { style.text = String($0.prefix(40)) }))
                    .font(Type.bodyLarge)
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .background(palette.tile, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(.horizontal, 16)
            }
        }
    }

    private var colorsTab: some View {
        choices {
            ForEach([(LockTheme.dark, "Dark", 0x141414, 0xE8E7E3), (.light, "Light", 0xF7F7F5, 0x262624), (.black, "Black", 0x000000, 0xFFFFFF), (.eink, "E-ink", 0xDCDCD8, 0x2B2B2B)], id: \.0) { t, n, bg, ink in
                choice(style.theme == t, with(style) { $0.theme = t }.pro && locked, n) { style.theme = t } content: {
                    ZStack {
                        Color(hex: UInt32(bg))
                        DotsSample(shape: style.shape, fill: style.fill, ink: Color(hex: UInt32(ink)))
                    }
                }
            }
        }
    }

    private func fontSample(_ f: LockFont) -> Font {
        switch f {
        case .mono: .system(size: 22, design: .monospaced)
        case .sans: .system(size: 22)
        case .serif: .system(size: 22, design: .serif)
        case .pixel: .custom("VT323-Regular", size: 26)
        case .dot: .custom("DotGothic16-Regular", size: 22)
        }
    }

    // ---- Pieces ----

    /// A row of choices that scrolls sideways, like the phone's own editor.
    private func choices<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 12) { content() }.padding(.horizontal, 16).padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
    }

    /// One choice drawn as what it gives; the one in use has an ink ring, a Pro one a quiet PRO under it.
    private func choice<C: View>(_ selected: Bool, _ locked: Bool, _ label: String?, round: Bool = true,
                                 action: @escaping () -> Void, @ViewBuilder content: () -> C) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Group {
                    if round {
                        content().frame(width: 60, height: 60).background(palette.tile).clipShape(Circle())
                    } else {
                        // A faint edge, so a black look still shows on a dark panel.
                        content().overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(palette.outline.opacity(0.6), lineWidth: 1))
                    }
                }
                .padding(4)
                .overlay {
                    if round { Circle().stroke(selected ? palette.ink : .clear, lineWidth: 2) }
                    else { RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(selected ? palette.ink : .clear, lineWidth: 2) }
                }
                if label != nil || locked {
                    Text([label, locked ? "PRO" : nil].compactMap { $0 }.joined(separator: " · "))
                        .font(Type.labelSmall).foregroundStyle(palette.dim).lineLimit(1)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label ?? "Option")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func textChoice(_ text: String, _ on: Bool, _ locked: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(text).font(Type.labelLarge).lineLimit(1)
                if locked { Image("Icons/ui-sparkle-fill").resizable().frame(width: 9, height: 9) }
            }
            .foregroundStyle(on ? palette.onInk : palette.ink)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(on ? palette.ink : palette.tile, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A 3 × 3 patch of dots in a shape and fill: two rows done, the last still to come.
private struct DotsSample: View {
    let shape: LockShape
    let fill: LockFill
    var ink: Color? = nil
    @Environment(\.palette) private var palette
    var body: some View {
        Canvas { ctx, size in
            let step = size.width / 3
            let on = ink ?? palette.ink
            for i in 0..<9 {
                let s = step * 0.74
                let x = CGFloat(i % 3) * step + (step - s) / 2, y = CGFloat(i / 3) * step + (step - s) / 2
                let done = fill == .solid ? i < 6 : i % 4 != 3
                let r = CGRect(x: x, y: y, width: s, height: s)
                let path: Path = switch shape {
                case .circle: Path(ellipseIn: r)
                case .diamond: Path { p in p.move(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY)); p.addLine(to: CGPoint(x: r.midX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.midY)); p.closeSubpath() }
                case .dash: Path(roundedRect: CGRect(x: x, y: y + s * 0.35, width: s, height: s * 0.3), cornerRadius: s * 0.15)
                case .pixel: Path(r)
                case .square: Path(roundedRect: r, cornerRadius: s * 0.22)
                }
                let color = done ? on : on.opacity(0.25)
                if fill == .outline && !done { ctx.stroke(path, with: .color(color), lineWidth: s * 0.14) } else { ctx.fill(path, with: .color(color)) }
                if fill == .glow && done { ctx.stroke(path, with: .color(on.opacity(0.3)), lineWidth: s * 0.3) }
            }
        }
        .frame(width: 30, height: 30)
    }
}

import SwiftUI
import GRDB
import HabitData
import HabitDesign
import HabitDomain

/// How the days are laid out on the shared picture.
enum ShareLayout: String, CaseIterable {
    case calendar, months, classic
    var label: String { rawValue.capitalized }
}

/// The picture's shape; at 3x both are the size the apps ask for (1080 × 1920, 1080 × 1350).
enum ShareSize: String, CaseIterable {
    case story, post
    var label: String { rawValue.capitalized }
    var size: CGSize { CGSize(width: 360, height: self == .story ? 640 : 450) }
}

/// A year as a picture, one habit's or all of them: a live preview, a few choices (the last ones are
/// kept) and the system share sheet. What you see is what gets shared: the same view is the image.
struct ShareYearSheet: View {
    /// The habit it was opened from; nil shares all of them.
    let tracker: Tracker?
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @AppStorage("shareLayout") private var layout = ShareLayout.calendar
    @AppStorage("shareLook") private var look = YearLookOption.auto
    @AppStorage("shareDots") private var dots = DotShape.round
    @AppStorage("shareSize") private var size = ShareSize.story
    @State private var everything = false
    /// This year, after last year when that has anything to show.
    @State private var years: [YearDots] = []
    @State private var picked: Int?
    @State private var file: URL?

    private var habit: Tracker? { everything ? nil : tracker }
    private var year: YearDots? { years.first { $0.today.year == picked } ?? years.last }
    /// Until one is picked, the phone's own light or dark.
    private var shownLook: YearLookOption { look == .auto ? (scheme == .dark ? .dark : .light) : look }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                if tracker != nil {
                    Picker("Share", selection: $everything) {
                        Text(tracker?.name ?? "").tag(false)
                        Text("All habits").tag(true)
                    }
                    .pickerStyle(.segmented).frame(maxWidth: 280)
                }
                pages
                pageDots
                swatches
                chips
                Button { file = render() } label: {
                    Label { Text("Share").font(Type.titleSmall) } icon: { Image("Icons/ui-share-network").resizable().frame(width: 20, height: 20) }
                        .foregroundStyle(palette.onInk)
                        .frame(maxWidth: .infinity).frame(height: 54)
                        .background(palette.ink, in: Capsule())
                }
                .buttonStyle(Bouncy(scale: 0.97))
                .disabled(year == nil)
                .accessibilityIdentifier("share-picture")
            }
            .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 16)
            .background(palette.surfaceLow)
            .navigationTitle(habit == nil ? "Share your year" : "Share habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image("Icons/ui-x").resizable().frame(width: 18, height: 18) }.accessibilityLabel("Close")
                }
            }
        }
        .presentationDetents([.large])
        .textCap()
        .presentationCornerRadius(Radius.sheet)
        .sheet(item: $file) { url in ShareSheet(items: [url]).presentationDetents([.medium, .large]) }
        .task(id: everything) { await load() }
    }

    /// One page a layout: swipe sideways to pick one.
    private var pages: some View {
        TabView(selection: $layout) {
            ForEach(ShareLayout.allCases, id: \.self) { l in
                GeometryReader { g in
                    let s = size.size, k = min((g.size.width - 48) / s.width, g.size.height / s.height)
                    if let year {
                        card(year, layout: l).scaleEffect(k).frame(width: s.width * k, height: s.height * k)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .shadow(color: .black.opacity(0.14), radius: 14, y: 6)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .tag(l)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(year.map { "\(l.label) picture: \($0.shown) days in \(String($0.today.year))" } ?? l.label)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .animation(.snappy, value: size)
    }

    private var pageDots: some View {
        HStack(spacing: 7) {
            ForEach(ShareLayout.allCases, id: \.self) { l in
                Circle().fill(palette.ink.opacity(l == layout ? 1 : 0.22)).frame(width: 7, height: 7)
            }
        }
        .animation(.snappy, value: layout)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("layout-dots")
        .accessibilityLabel("Layout")
        .accessibilityValue(layout.label)
        .accessibilityAdjustableAction { dir in
            let all = ShareLayout.allCases, i = all.firstIndex(of: layout) ?? 0
            layout = all[(i + (dir == .increment ? 1 : all.count - 1)) % all.count]
        }
    }

    /// The looks as round swatches of their own card colour.
    private var swatches: some View {
        HStack(spacing: 18) {
            ForEach([(YearLookOption.light, "Light"), (.dark, "Dark"), (.eink, "E-ink"), (.paper, "Paper")], id: \.0) { option, name in
                let on = shownLook == option
                Button { look = option } label: {
                    Circle().fill(YearPalette.resolve(option, dots: nil, scheme: scheme, accented: false).base.background)
                        .overlay(Circle().stroke(palette.outline, lineWidth: 1))
                        .frame(width: 34, height: 34)
                        .padding(4)
                        .overlay(Circle().stroke(palette.ink, lineWidth: on ? 2 : 0))
                }
                .buttonStyle(Bouncy(scale: 0.9))
                .accessibilityLabel(name)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: look)
    }

    /// The smaller choices, one line of chips: the picture's shape, the dots', and the year in January.
    private var chips: some View {
        HStack(spacing: 6) {
            chip("9:16", size == .story, "Story") { size = .story }
            chip("4:5", size == .post, "Post") { size = .post }
            Spacer().frame(width: 6)
            chip("●", dots == .round, "Round dots") { dots = .round }
            chip("■", dots == .square, "Square dots") { dots = .square }
            if years.count > 1 {
                Spacer().frame(width: 6)
                ForEach(years, id: \.today.year) { y in
                    chip(String(y.today.year), year?.today.year == y.today.year, String(y.today.year)) { picked = y.today.year }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: size)
        .sensoryFeedback(.selection, trigger: dots)
    }

    private func chip(_ text: String, _ on: Bool, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text).font(Type.labelLarge).frame(minWidth: 22)
                .padding(.horizontal, 12).frame(height: 32)
                .foregroundStyle(on ? palette.onInk : palette.ink)
                .background(on ? palette.ink : palette.tile, in: Capsule())
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func card(_ year: YearDots, layout: ShareLayout? = nil) -> some View {
        let now = year.today.year == model.today.year
        return ShareYearCard(year: year, habit: habit, streak: now ? model.rows?.first { $0.id == habit?.id }?.streak ?? 0 : 0,
                             layout: layout ?? self.layout, size: size, p: .resolve(shownLook, dots: dots, scheme: scheme, accented: false))
    }

    private func load() async {
        let today = model.today, id = habit?.id
        let read = try? await model.store.db.read { db in
            try [Day(today.year - 1, 12, 31), today].map { try YearDots.load(db, today: $0, habit: id) }
        }
        guard let read else { return }
        years = read[0].shown > 0 ? read : [read[1]]
        if picked == nil { picked = YearDots.toShare(years, today: today) }
    }

    /// The picture as a PNG in the temporary folder, named after what it shows.
    @MainActor private func render() -> URL? {
        guard let year else { return nil }
        let r = ImageRenderer(content: card(year))
        r.scale = 3
        guard let data = r.uiImage?.pngData() else { return nil }
        let name = (habit?.name ?? "habits").components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: "_")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name.isEmpty ? "habit" : name)_\(year.today.year).png")
        do { try data.write(to: url) } catch { return nil }
        #if DEBUG
        // `-render`: a copy in Documents, to check the image itself.
        if CommandLine.arguments.contains("-render") { try? data.write(to: URL.documentsDirectory.appendingPathComponent("share-check.png")) }
        #endif
        return url
    }
}

/// Centred like a cover: one big number, what it counts, and the year in dots. Only days done are counted in words: no
/// percentages, no missed days, and no habit names when it's all of them.
struct ShareYearCard: View {
    let year: YearDots
    let habit: Tracker?
    let streak: Int
    let layout: ShareLayout
    let size: ShareSize
    let p: YearPalette

    var body: some View {
        let n = year.shown, story = size == .story
        VStack(spacing: 0) {
            if let habit {
                HStack(spacing: 7) {
                    Image("Icons/\(habit.icon)").resizable().frame(width: 18, height: 18)
                    Text(habit.name).font(p.font(15, .semibold)).lineLimit(1)
                    if streak > 1 {
                        Image("Icons/ui-fire-fill").resizable().frame(width: 13, height: 13).foregroundStyle(p.dim).padding(.leading, 4)
                        Text("\(streak)").font(p.font(13, .medium)).foregroundStyle(p.dim).padding(.leading, -3)
                    }
                }
                .padding(.bottom, story ? 6 : 0)
            }
            // Before the first day is done, the year itself is the headline.
            Text(String(n == 0 ? year.today.year : n)).font(p.font(story ? 92 : habit == nil ? 78 : 66, .heavy)).kerning(-3)
            Text(n == 0 ? "My year in dots" : "\(n == 1 ? "day" : "days") I showed up in \(String(year.today.year))")
                .font(p.font(16, .semibold)).foregroundStyle(p.dim)
            dots.padding(.top, story ? 30 : 14).padding(.bottom, 14).padding(.horizontal, 8)
            Text("HabitDots").font(p.font(13, .semibold)).foregroundStyle(p.dim)
        }
        .foregroundStyle(p.ink)
        .padding(.horizontal, 28)
        // Stories lay their own buttons over the top and the bottom.
        .padding(.top, story ? 72 : 20).padding(.bottom, story ? 44 : 18)
        .frame(width: size.size.width, height: size.size.height)
        .background { p.base.card }
        .dynamicTypeSize(.large) // the same picture whatever the phone's text size
    }

    @ViewBuilder private var dots: some View {
        let days = year.days, first = Day(year.today.year, 1, 1)
        switch layout {
        case .calendar:
            YearMonths(levels: year.levels, first: first, p: p, font: 11) { YearPlace.calendar(first: first, days: days, cols: size == .story ? 3 : 4, label: 16, in: $0) }
        case .months:
            YearMonths(levels: year.levels, first: first, p: p, font: 11) { YearPlace.rows(first: first, days: days, label: 32, in: $0) }
        case .classic:
            YearCells(levels: year.levels, place: { YearPlace.classic(days: days, in: $0) }, p: p)
        }
    }
}

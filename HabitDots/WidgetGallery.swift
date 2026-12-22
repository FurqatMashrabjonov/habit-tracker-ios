#if DEBUG
import SwiftUI
import WidgetKit
import HabitData
import HabitDesign
import HabitDomain

/// Debug only (`-widgets`): every widget at its real size, over a wallpaper, fed from this phone's data.
struct WidgetGallery: View {
    let look: WidgetLook
    /// `-accented`: draw as on a Tinted / Clear Home Screen (white content, no card, tinted glass behind).
    private let accented = CommandLine.arguments.contains("-accented")
    @State private var habits: [HabitSnap] = []
    @State private var tasks: [Task] = []
    @State private var done: [Task] = []
    @State private var year = YearDots.sample()
    private let today = Day.today

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                // Every check state on the look's card: done, half done, open.
                tile(364, 80) {
                    let p = WidgetPalette.resolve(look, scheme: .light, accented: accented)
                    HStack(spacing: 28) {
                        WidgetCheck(done: true, tick: p.tick).frame(width: 40, height: 40)
                        WidgetCheck(done: false, partial: 0.5, tick: p.tick).frame(width: 40, height: 40)
                        WidgetCheck(done: false, tick: p.tick).frame(width: 40, height: 40)
                    }
                    .foregroundStyle(p.text)
                }
                HStack(spacing: 18) {
                    tile(170, 170) { HabitWidgetView(entry: HabitEntry(date: Date(), today: today, habit: habits.first, config: config(.wall)), size: .systemSmall, forceAccented: accented) }
                    tile(170, 170) { HabitWidgetView(entry: HabitEntry(date: Date(), today: today, habit: habits.dropFirst().first, config: config(.hero)), size: .systemSmall, forceAccented: accented) }
                }
                tile(364, 170) { HabitWidgetView(entry: HabitEntry(date: Date(), today: today, habit: habits.dropFirst(2).first, config: config(.wall)), size: .systemMedium, forceAccented: accented) }
                tile(364, 170) { ChecklistView(entry: ChecklistEntry(date: Date(), today: today, habits: habits, config: checklist()), size: .systemMedium, forceAccented: accented) }
                tile(364, 170) { InboxWidgetView(entry: InboxEntry(date: Date(), today: today, tasks: tasks, config: inbox()), size: .systemMedium, forceAccented: accented) }
                tile(364, 170, card: false) { InboxWidgetView(entry: InboxEntry(date: Date(), today: today, tasks: tasks, done: done, config: inbox(plain: true)), size: .systemMedium, forceAccented: accented) }
                // Lock screen: the year in dots, as the three accessory sizes.
                HStack(spacing: 18) {
                    lock(170, 76) { YearWidgetView(entry: YearEntry(date: Date(), year: year), size: .accessoryRectangular) }
                    lock(76, 76) { YearWidgetView(entry: YearEntry(date: Date(), year: year), size: .accessoryCircular) }
                }
                lock(300, 24) { YearWidgetView(entry: YearEntry(date: Date(), year: year), size: .accessoryInline) }
            }
            .padding(.vertical, 30)
            .frame(maxWidth: .infinity)
        }
        .background(Rectangle().fill(background).ignoresSafeArea())
        .task {
            guard let store = AppModel.shared?.store else { return }
            habits = (try? await store.db.read { try Snapshot.habits($0, today: Day.today) }) ?? []
            tasks = ((try? await store.db.read { try HabitStore.openTasks(in: $0) }) ?? []).filter { $0.repeat == nil }
            done = (try? await store.db.read { try Snapshot.doneToday($0, today: Day.today) }) ?? []
            if let y = try? await store.db.read({ try YearDots.load($0) }) { year = y }
        }
    }

    /// `-galleryBG RRGGBB`: one flat colour behind the widgets, so store screenshots can cut them out cleanly.
    private var background: AnyShapeStyle {
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "-galleryBG"), i + 1 < a.count, let v = UInt32(a[i + 1], radix: 16) { return AnyShapeStyle(Color(hex: v)) }
        return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x8A7F70), Color(hex: 0x3B3631)], startPoint: .top, endPoint: .bottom))
    }

    private func config(_ layout: HabitLayoutOption) -> HabitWidgetConfig { let c = HabitWidgetConfig(); c.layout = layout; c.look = look; return c }
    private func checklist() -> ChecklistConfig { let c = ChecklistConfig(); c.look = look; return c }
    private func inbox(plain: Bool = false) -> InboxConfig {
        let c = InboxConfig(); c.look = look
        if plain { c.style = .plain; c.doneToday = .auto; c.addButton = .top }
        return c
    }

    /// A widget-sized, widget-shaped box; the look's background comes from `containerBackground`,
    /// which only a real widget draws, so the gallery paints it the same way.
    /// A lock-screen accessory: white on the wallpaper, no card.
    private func lock<V: View>(_ w: CGFloat, _ h: CGFloat, @ViewBuilder _ v: () -> V) -> some View {
        v().frame(width: w, height: h).foregroundStyle(.white).environment(\.colorScheme, .dark)
    }

    private func tile<V: View>(_ w: CGFloat, _ h: CGFloat, card: Bool = true, @ViewBuilder _ v: () -> V) -> some View {
        v().padding(16).frame(width: w, height: h)
            .background {
                if accented { RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(hex: 0x2E5BBA).opacity(0.55)) }
                else if card { GalleryBackground(look: look) }
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct GalleryBackground: View {
    let look: WidgetLook
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let p = WidgetPalette.resolve(look, scheme: scheme)
        p.card
    }
}

/// Debug only (`-yearWidgets <type> <habits|year> <look> <yyyy-m-d> [square|round|pixel|accented|empty|notext]`): the home
/// screen Year in dots in its three sizes, on a made-up year.
struct YearGallery: View {
    private let config = YearHomeConfig()
    private let year: YearDots
    private let accented: Bool
    @Environment(\.colorScheme) private var scheme

    init(_ args: ArraySlice<String>) {
        let a = Array(args)
        config.type = a.first.flatMap(YearTypeOption.init) ?? .classic
        config.show = a.dropFirst().first.flatMap(YearShowOption.init) ?? .habits
        config.look = a.dropFirst(2).first.flatMap(YearLookOption.init) ?? .auto
        config.dots = a.dropFirst(4).compactMap(DotsOption.init).first ?? .auto
        let d = a.dropFirst(3).first.map { $0.split(separator: "-").compactMap { Int($0) } } ?? []
        let day = d.count == 3 ? Day(d[0], d[1], d[2]) : .today
        config.text = !a.contains("notext")
        accented = a.contains("accented")
        year = a.contains("empty") || config.show == .year ? .blank(today: day, yearOnly: config.show == .year) : .sample(today: day)
    }

    var body: some View {
        VStack(spacing: 16) {
            tile(158, 158, .systemSmall)
            tile(338, 158, .systemMedium)
            tile(338, 354, .systemLarge)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: accented ? 0x2B3A55 : 0xD9D9D6).ignoresSafeArea())
    }

    private func tile(_ w: CGFloat, _ h: CGFloat, _ size: WidgetFamily) -> some View {
        YearHomeView(entry: YearHomeEntry(date: Date(), year: year, config: config), size: size, forceAccented: accented)
            .padding(16).frame(width: w, height: h)
            .background { if accented { Color.white.opacity(0.14) } else { YearHomeView.palette(config, scheme: scheme, accented: false).base.card } }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
#endif

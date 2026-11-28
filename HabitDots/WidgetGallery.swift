#if DEBUG
import SwiftUI
import WidgetKit
import HabitData
import HabitDesign
import HabitDomain

/// Debug only (`-widgets`): every widget at its real size, over a wallpaper, fed from this phone's data.
struct WidgetGallery: View {
    let look: WidgetLook
    @State private var habits: [HabitSnap] = []
    @State private var tasks: [Task] = []
    @State private var done: [Task] = []
    @State private var year = YearDots.sample()
    private let today = Day.today

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack(spacing: 18) {
                    tile(170, 170) { HabitWidgetView(entry: HabitEntry(date: Date(), today: today, habit: habits.first, config: config(.wall)), size: .systemSmall) }
                    tile(170, 170) { HabitWidgetView(entry: HabitEntry(date: Date(), today: today, habit: habits.dropFirst().first, config: config(.hero)), size: .systemSmall) }
                }
                tile(364, 170) { HabitWidgetView(entry: HabitEntry(date: Date(), today: today, habit: habits.dropFirst(2).first, config: config(.wall)), size: .systemMedium) }
                tile(364, 170) { ChecklistView(entry: ChecklistEntry(date: Date(), today: today, habits: habits, config: checklist()), size: .systemMedium) }
                tile(364, 170) { InboxWidgetView(entry: InboxEntry(date: Date(), today: today, tasks: tasks, config: inbox()), size: .systemMedium) }
                tile(364, 170, card: false) { InboxWidgetView(entry: InboxEntry(date: Date(), today: today, tasks: tasks, done: done, config: inbox(plain: true)), size: .systemMedium) }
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
        .background(LinearGradient(colors: [Color(hex: 0x8A7F70), Color(hex: 0x3B3631)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .task {
            let store = AppModel.shared.store
            habits = (try? await store.db.read { try Snapshot.habits($0, today: Day.today) }) ?? []
            tasks = ((try? await store.db.read { try HabitStore.openTasks(in: $0) }) ?? []).filter { $0.repeat == nil }
            done = (try? await store.db.read { try Snapshot.doneToday($0, today: Day.today) }) ?? []
            if let y = try? await store.db.read({ try YearDots.load($0) }) { year = y }
        }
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
            .background { if card { GalleryBackground(look: look) } }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct GalleryBackground: View {
    let look: WidgetLook
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let p = WidgetPalette.resolve(look, darkText: false, scheme: scheme)
        ZStack { p.background; if p.outlineCard { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(p.text, lineWidth: 1) } }
    }
}
#endif

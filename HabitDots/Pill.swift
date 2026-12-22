import SwiftUI
import HabitDesign

/// The floating Habits | Inbox switch on glass.
struct Pill: View {
    @Binding var inbox: Bool
    var mini: Binding<Bool> = .constant(false)
    @Environment(\.palette) private var palette
    @Namespace private var glass
    /// While a finger is on the pill: where the lens is (its leading x), nil when resting on a tab.
    @State private var dragX: CGFloat?
    private let slot: CGFloat = 56

    var body: some View {
        if #available(iOS 26.0, *) { liquid } else { flat }
    }

    /// iOS 26: the selected tab is a glass lens. Press and slide it to the other tab like the system
    /// tab bar: it swells under the finger, follows it, and settles on the nearest tab on release.
    @available(iOS 26.0, *)
    private var liquid: some View {
        GlassEffectContainer(spacing: 0) {
            if mini.wrappedValue { minimized } else { full }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.8), value: mini.wrappedValue)
        .onChange(of: inbox) { mini.wrappedValue = false }
    }

    /// Scrolled down: only the current tab, in a glass circle; a tap brings both tabs back.
    @available(iOS 26.0, *)
    private var minimized: some View {
        icon(inbox ? "ui-tray" : "ui-dots-nine", selected: true)
            .padding(5)
            .glassEffect(.regular.interactive(), in: Capsule())
            .glassEffectID("pill", in: glass)
            .contentShape(Capsule())
            .onTapGesture { mini.wrappedValue = false }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(inbox ? "Inbox" : "Habits")
            .accessibilityHint("Double-tap to show both tabs")
            .accessibilityAction { mini.wrappedValue = false }
    }

    @available(iOS 26.0, *)
    private var full: some View {
        let restX = inbox ? slot : 0
        let x = dragX ?? restX
        let dragging = dragX != nil
        return Group {
            ZStack(alignment: .leading) {
                Capsule().fill(.clear).frame(width: slot, height: 44)
                    .glassEffect(.regular.tint(palette.ink.opacity(0.08)).interactive(), in: Capsule())
                    .scaleEffect(dragging ? 1.18 : 1)
                    .offset(x: x)
                HStack(spacing: 0) {
                    icon("ui-dots-nine", selected: x < slot / 2)
                    icon("ui-tray", selected: x >= slot / 2)
                }
                .allowsHitTesting(false)
            }
            .padding(5)
            .glassEffect(.regular, in: Capsule())
            .glassEffectID("pill", in: glass)
        }
        .contentShape(Capsule())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in
                    withAnimation(.interactiveSpring(response: 0.25, dampingFraction: 0.8)) {
                        dragX = min(max(v.location.x - 5 - slot / 2, 0), slot)
                    }
                }
                .onEnded { v in
                    let pick = min(max(v.location.x - 5 - slot / 2, 0), slot) >= slot / 2
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.72)) {
                        inbox = pick
                        dragX = nil
                    }
                }
        )
        .sensoryFeedback(.selection, trigger: inbox)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(inbox ? "Inbox" : "Habits")
        .accessibilityHint("Double-tap to switch")
        .accessibilityAction { inbox.toggle() }
    }

    private func icon(_ name: String, selected: Bool) -> some View {
        Image("Icons/\(name)").resizable().frame(width: 24, height: 24)
            .foregroundStyle(selected ? palette.ink : palette.dim)
            .scaleEffect(selected ? 1 : 0.88)
            .animation(.spring(response: 0.3, dampingFraction: 0.45), value: selected)
            .frame(width: slot, height: 44)
    }

    /// Before iOS 26: two buttons over a sliding grey capsule.
    private var flat: some View {
        HStack(spacing: 0) {
            item("ui-dots-nine", "Habits", selected: !inbox) { inbox = false }
            item("ui-tray", "Inbox", selected: inbox) { inbox = true }
        }
        .background(alignment: .leading) {
            Capsule().fill(palette.ink.opacity(0.1)).frame(width: slot, height: 44)
                .offset(x: inbox ? slot : 0)
                .animation(.spring(response: 0.35, dampingFraction: 0.7), value: inbox)
        }
        .padding(5)
        .glassCapsule(hairline: palette.hairline)
    }

    private func item(_ name: String, _ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { icon(name, selected: selected).contentShape(Capsule()) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .sensoryFeedback(.selection, trigger: selected)
    }
}

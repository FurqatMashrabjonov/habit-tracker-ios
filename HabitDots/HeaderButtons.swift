import SwiftUI
import HabitDesign

/// Solid round "+" with a soft press bounce.
struct AddButton: View {
    let label: String
    let action: () -> Void
    @Environment(\.palette) private var palette
    var body: some View {
        Button(action: action) {
            Image("Icons/ui-plus").resizable().frame(width: 22, height: 22)
                .foregroundStyle(palette.onInk)
                .frame(width: 44, height: 44)
                .glassCircle(fallback: palette.ink, tint: palette.ink)
        }
        .buttonStyle(Bouncy(scale: 0.88))
        .accessibilityLabel(label)
    }
}

/// The header's view switch: a plain iOS menu (like Files' "View as"), one tap to pick, a check on
/// the one in use; the button's own icon shows the current style.
struct CardStyleButton: View {
    let sample: HabitRow?
    @AppStorage("cards") private var cards = CardStyle.wall
    @Environment(\.palette) private var palette

    var body: some View {
        Menu {
            Picker("View", selection: $cards.animation(.snappy)) {
                ForEach(CardStyle.allCases, id: \.self) { s in
                    Label { Text(s.label); Text(s.note) } icon: { Image("Icons/\(s.icon)") }.tag(s)
                }
            }
        } label: {
            Image("Icons/\(cards.icon)").resizable().frame(width: 22, height: 22)
                .foregroundStyle(palette.ink)
                .frame(width: 44, height: 44)
                .glassCircle(fallback: palette.tile)
        }
        .menuOrder(.fixed)
        .sensoryFeedback(.selection, trigger: cards)
        .accessibilityLabel("View, \(cards.label)")
    }
}

/// Round header button with a soft press bounce.
struct RoundIconButton: View {
    let icon: String
    let label: String
    let action: () -> Void
    @Environment(\.palette) private var palette
    var body: some View {
        Button(action: action) {
            Image("Icons/\(icon)").resizable().frame(width: 22, height: 22)
                .foregroundStyle(palette.ink)
                .frame(width: 44, height: 44)
                .glassCircle(fallback: palette.tile)
        }
        .buttonStyle(Bouncy(scale: 0.9))
        .accessibilityLabel(label)
    }
}

/// Press shrinks, release springs back (Android: spring 0.4 / 600).
struct Bouncy: ButtonStyle {
    var scale: CGFloat
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.4), value: configuration.isPressed)
    }
}

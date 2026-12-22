import SwiftUI
import HabitDesign

/// Liquid Glass on iOS 26, the old flat look before it. The glass carries no colour of its own,
/// so the app stays black and white; it only adds depth over the dots behind it.
extension View {
    /// A round glass button; `tint` fills it (the solid ink "+"), nil keeps it clear.
    @ViewBuilder
    func glassCircle(fallback: Color, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            if let tint { glassEffect(.regular.tint(tint).interactive(), in: Circle()) }
            else { glassEffect(.regular.interactive(), in: Circle()) }
        } else {
            background(tint ?? fallback, in: Circle())
        }
    }

    /// The floating Habits | Inbox pill.
    @ViewBuilder
    func glassCapsule(hairline: Color) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.interactive(), in: Capsule())
        } else {
            background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(hairline, lineWidth: 1))
        }
    }

    /// A floating message (undo snack, toast): glass over the page on iOS 26, solid ink before it.
    /// Read the ink to write on it from `glassInk(_:)`.
    @ViewBuilder
    func glassPanel<S: Shape>(_ shape: S, fallback: Color) -> some View {
        if #available(iOS 26.0, *) { glassEffect(.regular, in: shape) }
        else { background(fallback, in: shape) }
    }

    /// Content scrolling under the header and the pill fades softly instead of being cut.
    @ViewBuilder
    func softScrollEdges() -> some View {
        if #available(iOS 26.0, *) { scrollEdgeEffectStyle(.soft, for: .all) } else { self }
    }

    /// Cards settle back a little as they reach the top or bottom edge while scrolling, so the list
    /// feels like it has depth instead of being cut off by the screen.
    func edgeSettle() -> some View {
        let still = UIAccessibility.isReduceMotionEnabled
        return scrollTransition(.interactive, axis: .vertical) { view, phase in
            // phase.value follows the finger (0 on screen, ±1 off it); isIdentity would jump in one step.
            view.scaleEffect(still ? 1 : 1 - 0.05 * abs(phase.value)).opacity(1 - 0.45 * abs(phase.value))
        }
    }

    /// A small sheet floats as iOS 26 glass over the page; elsewhere it keeps the flat surface.
    @ViewBuilder
    func glassSheet(fallback: Color) -> some View {
        if #available(iOS 26.0, *) { self }
        else { presentationCornerRadius(Radius.sheet).presentationBackground(fallback) }
    }

    /// Rises into place a beat after the one before it (launch only: `landed` stays true after).
    func rise(_ landed: Bool, order: Int) -> some View {
        opacity(landed ? 1 : 0)
            .offset(y: landed || UIAccessibility.isReduceMotionEnabled ? 0 : 28)
            .animation(.spring(response: 0.55, dampingFraction: 0.82).delay(Double(order) * 0.07), value: landed)
    }
}

/// What to write on a `glassPanel`: the page's ink on glass (it shows the page through it),
/// the inverse on the old solid ink panel.
func glassInk(_ palette: Palette) -> Color {
    if #available(iOS 26.0, *) { return palette.ink }
    return palette.onInk
}

/// A sheet's confirm button: on iOS 26 a check in the toolbar's prominent glass, tinted ink so it
/// stays black and white (the system tint would be blue); a word before it.
struct ConfirmButton: View {
    let title: String
    let action: () -> Void
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }
    @Environment(\.palette) private var palette
    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) { Image("Icons/ui-check").resizable().frame(width: 18, height: 18) }
                .tint(palette.ink).accessibilityLabel(title)
        } else {
            Button(title, action: action)
        }
    }
}

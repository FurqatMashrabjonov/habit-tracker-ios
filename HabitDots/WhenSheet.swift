import SwiftUI
import HabitData
import HabitDesign
import HabitDomain

/// "When?" for a task: one tap moves it.
struct WhenSheet: View {
    let task: Task
    let place: InboxPlace
    let today: Day
    let onPick: (InboxPlace) -> Void
    @State private var picking = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(task.title).font(Type.titleMedium).lineLimit(1).padding(.bottom, 6)
            HStack(spacing: 8) {
                choice("Today", .today)
                choice("This evening", .evening)
            }
            HStack(spacing: 8) {
                choice("Tomorrow", .day(today + 1))
                // A repeating task needs its day.
                if task.repeat == nil { choice("No date", .noDate) } else { more }
            }
            HStack(spacing: 4) {
                ForEach(2..<8, id: \.self) { i in
                    let d = today + i, on = place == .day(d)
                    Button { pick(.day(d)) } label: {
                        VStack(spacing: 2) {
                            Text(d.start.formatted(.dateTime.weekday(.abbreviated))).font(Type.labelMedium).foregroundStyle(on ? palette.onInk : palette.dim)
                            Text("\(d.day)").font(Type.titleSmall).foregroundStyle(on ? palette.onInk : palette.ink)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 8)
                        .background(on ? palette.ink : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(Bouncy(scale: 0.95))
                    .accessibilityLabel(d.start.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.top, 4)
            if task.repeat == nil { more }
        }
        .padding(16).padding(.top, 8)
        .presentationDetents([.height(task.repeat == nil ? 286 : 230)])
        .textCap()
        .glassSheet(fallback: palette.surfaceLow)
        .sheet(isPresented: $picking) {
            DateSheet(day: task.dueDate.map { max($0, today) } ?? today, from: today) { pick($0 == today ? .today : .day($0)) }
        }
    }

    private var more: some View { button("Pick a date…", on: false) { picking = true } }
    private func choice(_ label: String, _ to: InboxPlace) -> some View { button(label, on: place == to) { pick(to) } }
    private func button(_ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).font(Type.labelLarge).foregroundStyle(on ? palette.onInk : palette.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(on ? palette.ink : palette.tile, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(Bouncy(scale: 0.97))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
    private func pick(_ to: InboxPlace) {
        Haptics.tick()
        onPick(to)
        dismiss()
    }
}

/// A pull to the left on a row. UIKit's, because the page itself scrolls both ways: this one starts only
/// for a pull to the left, and the scrolling waits the moment it takes to know.
struct SwipeLeft: UIGestureRecognizerRepresentable {
    /// How far (negative), and whether the finger is up.
    let onMove: (CGFloat, Bool) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }
    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }
    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        switch pan.state {
        case .changed: onMove(pan.translation(in: pan.view).x, false)
        case .ended, .cancelled, .failed: onMove(0, true)
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let v = (g as? UIPanGestureRecognizer)?.velocity(in: g.view) else { return false }
            return v.x < 0 && abs(v.x) > abs(v.y)
        }
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other is UIPanGestureRecognizer && other.view is UIScrollView
        }
    }
}

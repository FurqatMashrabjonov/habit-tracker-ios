import SwiftUI
import HabitData
import HabitDesign
import HabitDomain

/// A new task flies from the add sheet to its place in the Inbox as the very row it will be, box and time
/// included: lifted off the sheet, along an arc, and dropped into the gap the list opened, where it
/// gives under the blow and a few drops fly off its edges. The list scrolls to a row that's off screen.
/// With Reduce Motion the row just appears.
@MainActor @Observable
final class Flight {
    static let shared = Flight()

    /// The task in the air, by `createdAt`: known before it's saved, so its row never flashes first.
    private(set) var flying: Int64?

    fileprivate private(set) var task = Task(title: "")
    fileprivate private(set) var today = Day.today
    /// The middle of the title field.
    fileprivate private(set) var startY: CGFloat = 0
    /// The row in the list; nil until it's laid out.
    private(set) var row: CGRect?
    fileprivate private(set) var phase = Phase.lifting
    fileprivate enum Phase { case lifting, flying, hit, landed }

    /// The Inbox's top edge, and how far down a row is in plain sight (above the tab pill).
    @ObservationIgnored var listTop: CGFloat = 0
    @ObservationIgnored private var listBottom: CGFloat = 0
    fileprivate private(set) var hits = 0

    @ObservationIgnored private var host: UIHostingController<AnyView>?
    @ObservationIgnored private var job: _Concurrency.Task<Void, Never>?

    /// The row is laid out where it can be seen, so the list needn't scroll to it.
    var rowInSight: Bool { row.map { $0.minY >= listTop && $0.maxY <= listBottom } ?? false }

    func rowMoved(_ frame: CGRect) {
        guard frame != .zero else { return }
        row = frame
    }

    /// Call right before saving `task`. `field` is the sheet's title field, in the window.
    func launch(_ task: Task, today: Day, from field: CGRect, palette: Palette) {
        guard !UIAccessibility.isReduceMotionEnabled, field != .zero,
              let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return }
        finish() // one still in the air lands now
        self.task = task
        self.today = today
        startY = field.midY
        row = nil
        hits = 0
        phase = .lifting
        flying = task.createdAt

        // Over the window, not in the page: the sheet it starts from is above the page.
        let host = UIHostingController(rootView: AnyView(FlyingTask(flight: self, width: window.bounds.width).environment(\.palette, palette)
            .environment(AppModel.shared).textCap())) // its own window: nothing is inherited, and TaskRow needs the model
        host.view.backgroundColor = .clear
        host.view.isUserInteractionEnabled = false
        host.view.accessibilityElementsHidden = true
        host.safeAreaRegions = []
        host.view.frame = window.bounds
        window.addSubview(host.view)
        self.host = host

        // From the window, not the pill: the keyboard, still up now, pushes the pill up the screen.
        listBottom = window.bounds.height - 110
        job = _Concurrency.Task {
            // The row lifts off while the sheet starts to leave and the list makes room.
            try? await _Concurrency.Task.sleep(for: .milliseconds(140))
            for _ in 0..<60 where row == nil { try? await _Concurrency.Task.sleep(for: .milliseconds(20)) }
            guard !_Concurrency.Task.isCancelled else { return }
            phase = .flying
            try? await _Concurrency.Task.sleep(for: .seconds(Self.duration))
            guard !_Concurrency.Task.isCancelled else { return }
            Haptics.land()
            hits = 1
            phase = .hit
            try? await _Concurrency.Task.sleep(for: .milliseconds(240)) // the card springs back first
            guard !_Concurrency.Task.isCancelled else { return }
            phase = .landed
            flying = nil
            try? await _Concurrency.Task.sleep(for: .seconds(Splash.duration - 0.2))
            guard !_Concurrency.Task.isCancelled else { return }
            finish()
        }
    }

    fileprivate static let duration = 0.5

    private func finish() {
        job?.cancel()
        job = nil
        host?.view.removeFromSuperview()
        host = nil
        flying = nil
    }
}

/// The row on a card of its own, drawn over the whole window.
private struct FlyingTask: View {
    let flight: Flight
    let width: CGFloat
    @Environment(\.palette) private var palette
    @State private var size = CGSize.zero
    @State private var lifted = false

    var body: some View {
        let (t, landed): (CGFloat, Bool) = switch flight.phase {
        case .lifting: (0, false)
        case .flying, .hit: (1, false)
        case .landed: (1, true)
        }
        // The card reaches past the row on both sides, so its words land exactly on the row's.
        let full = (flight.row?.width ?? width - 32) + 2 * Self.inset
        let start = CGPoint(x: (flight.row?.minX ?? 16) - Self.inset, y: flight.startY)
        let end = flight.row.map { CGPoint(x: $0.minX - Self.inset, y: $0.midY) } ?? start
        // As far right as the row leaves room for.
        let bulge = min(96, max(0, width - 4 - size.width - max(start.x, end.x)))
        let shape = RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
        ZStack(alignment: .topLeading) {
        if flight.hits > 0, let row = flight.row {
            Splash(card: CGRect(x: end.x, y: row.minY, width: size.width, height: row.height))
        }
        // As wide as its words, or the list's width (and wrapped as there) when they don't fit.
        ViewThatFits(in: .horizontal) {
            row.fixedSize()
            row
        }
        .background(palette.surfaceLow, in: shape)
        .overlay(shape.stroke(palette.outline, lineWidth: 1))
        .compositingGroup()
        .shadow(color: .black.opacity(0.16), radius: 16, y: 8)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        // The blow: flat and wide for a moment, then a short spring back.
        .keyframeAnimator(initialValue: CGSize(width: 1, height: 1), trigger: flight.hits) { card, s in
            card.scaleEffect(s)
        } keyframes: { _ in
            KeyframeTrack(\.height) {
                CubicKeyframe(0.84, duration: 0.06)
                SpringKeyframe(1, duration: 0.2, spring: Spring(response: 0.2, dampingRatio: 0.5))
            }
            KeyframeTrack(\.width) {
                CubicKeyframe(1.04, duration: 0.06)
                SpringKeyframe(1, duration: 0.2, spring: Spring(response: 0.2, dampingRatio: 0.5))
            }
        }
        .frame(width: full, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(height: 0) // placed by its middle, from the first frame on
        .modifier(Arc(t: t, start: start, end: end, bulge: bulge, anchor: full > 0 ? size.width / full / 2 : 0.5))
        .opacity(lifted && !landed ? 1 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(.timingCurve(0.4, 0, 0.7, 0.8, duration: Flight.duration), value: t)
        .animation(.easeOut(duration: 0.18), value: landed)
        .animation(.easeOut(duration: 0.12), value: lifted)
        .onAppear { lifted = true }
        }
    }

    private var row: some View {
        TaskRow(task: flight.task, today: flight.today, onComplete: {}, onOpen: {})
            .foregroundStyle(palette.ink)
            .padding(.horizontal, Self.inset)
    }
    private static let inset: CGFloat = 14
}

/// Drops thrown off the card's edges as it lands: small, close and gone in a moment, so the burst of a
/// habit done stays the bigger one.
private struct Splash: View {
    static let duration: TimeInterval = 0.45
    @State private var drops: [Drop]
    @State private var t = 0.0

    init(card: CGRect) { _drops = State(initialValue: Self.drops(around: card)) }

    fileprivate struct Drop { let from: CGPoint, angle: Double, reach: Double, size: Double, gray: Bool }

    var body: some View {
        Drops(t: t, drops: drops)
            .onAppear { withAnimation(.linear(duration: Self.duration)) { t = 1 } }
    }

    private struct Drops: View, @preconcurrency Animatable {
        var t: Double
        let drops: [Drop]
        @Environment(\.palette) private var palette
        var animatableData: Double { get { t } set { t = newValue } }

        var body: some View {
            Canvas { ctx, _ in
                let out = 1 - pow(1 - t, 3)
                for d in drops {
                    let r = d.size * (1 - t * t)
                    guard r > 0.3 else { continue }
                    // Stretched along its way while fast, round as it slows.
                    let long = r * (1 + 1.6 * pow(1 - t, 2))
                    var c = ctx
                    c.translateBy(x: d.from.x + cos(d.angle) * d.reach * out, y: d.from.y + sin(d.angle) * d.reach * out + 14 * t * t)
                    c.rotate(by: .radians(d.angle))
                    c.fill(Path(ellipseIn: CGRect(x: -long, y: -r, width: long * 2, height: r * 2)), with: .color(d.gray ? palette.dim : palette.ink))
                }
            }
        }
    }

    /// Spread along the card's outline, each thrown straight out of its edge, give or take.
    private static func drops(around r: CGRect) -> [Drop] {
        let n = 16, length = 2 * (r.width + r.height)
        return (0..<n).map { i in
            var at = (Double(i) + .random(in: 0.15...0.85)) / Double(n) * length
            let from: CGPoint, out: Double
            if at < r.width { (from, out) = (CGPoint(x: r.minX + at, y: r.minY), -.pi / 2) } else {
                at -= r.width
                if at < r.height { (from, out) = (CGPoint(x: r.maxX, y: r.minY + at), 0) } else {
                    at -= r.height
                    if at < r.width { (from, out) = (CGPoint(x: r.maxX - at, y: r.maxY), .pi / 2) }
                    else { (from, out) = (CGPoint(x: r.minX, y: r.maxY - (at - r.width)), .pi) }
                }
            }
            // Leaning away from the middle, as a splash does.
            let lean = out == 0 || out == .pi ? 0 : (from.x - r.midX) / max(r.width / 2, 1) * (out < 0 ? 0.6 : -0.6)
            return Drop(from: from, angle: out + lean + .random(in: -0.25...0.25), reach: .random(in: 14...34), size: .random(in: 1.6...3.4), gray: i % 3 == 0)
        }
    }
}

/// Along a curve from `start` to `end` (the row's leading edge and middle): out to the right, a little
/// past the end, then down into it.
private struct Arc: ViewModifier, @preconcurrency Animatable {
    var t: CGFloat
    let start: CGPoint, end: CGPoint
    let bulge: CGFloat
    /// The middle of the card, as a share of the list's width.
    let anchor: CGFloat
    var animatableData: CGFloat { get { t } set { t = newValue } }

    func body(content: Content) -> some View {
        let rise = abs(start.y - end.y)
        let c = CGPoint(x: (start.x + end.x) / 2 + bulge * 1.6, y: min(start.y, end.y) - rise * 0.22)
        let u = 1 - t
        let x = u * u * start.x + 2 * u * t * c.x + t * t * end.x
        let y = u * u * start.y + 2 * u * t * c.y + t * t * end.y
        content
            // Held a little closer on the way, and the list's size as it's set down.
            .scaleEffect(1 + 0.05 * sin(t * .pi), anchor: UnitPoint(x: anchor, y: 0.5))
            .rotationEffect(.degrees(-4 * sin(t * .pi) * (bulge / 96)), anchor: UnitPoint(x: anchor, y: 0.5))
            .offset(x: x, y: y)
    }
}

extension View {
    /// An Inbox row: an open gap while its task is in the air, there at once when it lands on it.
    func lands(_ task: Task) -> some View {
        let flying = Flight.shared.flying == task.createdAt
        return opacity(flying ? 0 : 1)
            .animation(nil, value: flying)
            .onGeometryChange(for: CGRect.self) { flying ? $0.frame(in: .global) : .zero } action: { Flight.shared.rowMoved($0) }
    }
}

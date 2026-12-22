import SwiftUI

/*
 * One small black-and-white burst when a habit gets done: a dozen little day dots scatter in a
 * circle, spin, and fade. A port of Android's Confetti.kt; drawn over the whole screen so a card
 * doesn't clip it.
 */

public struct Burst: Identifiable, Sendable {
    public let id = UUID()
    public let origin: CGPoint
    public let seed: UInt64
    public let start: Date
    public static let duration: TimeInterval = 0.78
}

/// A done habit's dot on its way from the check to today's place on the wall, or back (an undo).
public struct Hop: Identifiable, Sendable {
    public let id = UUID()
    public let from: CGPoint
    public let to: CGRect
    public let back: Bool
    public let start: Date
    /// From the tap to the touchdown: when the cell fills and the haptic hits.
    public static let landing: TimeInterval = 0.4
    static let leave = 0.07, backTime = 0.2
    var duration: TimeInterval { back ? Self.backTime : Self.landing + 0.34 }
}

/// Fire bursts and dots from anywhere below a `ConfettiHost`.
@Observable
public final class Confetti: @unchecked Sendable {
    public var bursts: [Burst] = []
    public var hops: [Hop] = []
    public var reduceMotion = false
    public init() {}

    /// `origin` in the host's coordinate space (use `.global` and a host filling the window).
    public func fire(at origin: CGPoint) {
        guard !reduceMotion else { return }
        bursts.append(Burst(origin: origin, seed: UInt64.random(in: 0...UInt64.max), start: Date()))
    }

    /// Sends the dot; false with Reduce Motion, when nothing flies and the cell should fill at once.
    @discardableResult
    public func hop(check: CGPoint, cell: CGRect, back: Bool = false) -> Bool {
        guard !reduceMotion, cell.width > 0 else { return false }
        hops.append(Hop(from: check, to: cell, back: back, start: Date()))
        return true
    }
}

public struct ConfettiHost<Content: View>: View {
    @State private var confetti = Confetti()
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        ZStack {
            content.environment(confetti)
            if !confetti.bursts.isEmpty || !confetti.hops.isEmpty {
                TimelineView(.animation) { timeline in
                    Canvas { ctx, _ in
                        for b in confetti.bursts {
                            let t = min(timeline.date.timeIntervalSince(b.start) / Burst.duration, 1)
                            ctx.drawBurst(b, t: t, ink: palette.ink, gray: palette.dim)
                        }
                        for h in confetti.hops { ctx.drawHop(h, at: timeline.date.timeIntervalSince(h.start), ink: palette.ink) }
                    }
                    .onChange(of: timeline.date) { _, now in
                        confetti.bursts.removeAll { now.timeIntervalSince($0.start) >= Burst.duration }
                        confetti.hops.removeAll { now.timeIntervalSince($0.start) >= $0.duration }
                    }
                }
                .allowsHitTesting(false)
                .ignoresSafeArea()
            }
        }
        .onAppear { confetti.reduceMotion = reduceMotion }
        .onChange(of: reduceMotion) { _, v in confetti.reduceMotion = v }
    }
}

private func easeOutCubic(_ t: Double) -> Double { 1 - pow(1 - t, 3) }

/// Deterministic per burst, like Kotlin's `Random(seed)`: the dots don't jitter between frames.
private struct Rng {
    var state: UInt64
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }
}

extension GraphicsContext {
    /// The dot drops out of the check on a small curve, faster and faster, turning into the day's cell;
    /// there it swells, a thin ring runs out from it, and it settles.
    func drawHop(_ h: Hop, at time: TimeInterval, ink: Color) {
        let cell = h.to.width, end = CGPoint(x: h.to.midX, y: h.to.midY)
        func dot(_ c: CGPoint, _ size: CGFloat, turn: Double, _ alpha: Double) {
            var g = self
            g.translateBy(x: c.x, y: c.y)
            g.rotate(by: .degrees(turn))
            g.fill(Path(roundedRect: CGRect(x: -size / 2, y: -size / 2, width: size, height: size), cornerRadius: size * DotShape.square.radius, style: .continuous), with: .color(ink.opacity(alpha)))
        }
        // `u` 0 at the check, 1 at the cell.
        func fly(_ u: Double, _ alpha: Double) {
            let bend = CGPoint(x: min(h.from.x, end.x) - 34, y: h.from.y + (end.y - h.from.y) * 0.25), v = 1 - u
            let c = CGPoint(x: v * v * h.from.x + 2 * v * u * bend.x + u * u * end.x, y: v * v * h.from.y + 2 * v * u * bend.y + u * u * end.y)
            dot(c, cell * (0.75 + 0.35 * sin(u * .pi) + 0.25 * u), turn: 180 * u, alpha)
        }
        if h.back {
            let u = 1 - easeOutCubic(min(max(time / Hop.backTime, 0), 1))
            fly(u, 0.3 + 0.7 * u)
            return
        }
        guard time >= Hop.leave else { return }
        if time < Hop.landing {
            let u = pow((time - Hop.leave) / (Hop.landing - Hop.leave), 1.6)
            for (lag, alpha) in [(0.16, 0.14), (0.08, 0.3)] where u > lag { fly(u - lag, alpha) } // a short trail
            fly(u, 1)
            return
        }
        let s = min((time - Hop.landing) / (h.duration - Hop.landing), 1)
        dot(end, cell * (1 + 0.55 * exp(-5 * s) * cos(s * 9) * (1 - s)), turn: 0, 1)
        let r = cell * (1 + 1.5 * easeOutCubic(s))
        stroke(Path(roundedRect: CGRect(x: end.x - r / 2, y: end.y - r / 2, width: r, height: r), cornerRadius: r * DotShape.square.radius, style: .continuous),
               with: .color(ink.opacity(0.45 * (1 - s))), lineWidth: 1.5)
    }

    func drawBurst(_ burst: Burst, t: Double, ink: Color, gray: Color) {
        var rnd = Rng(state: burst.seed)
        let o = burst.origin
        let n = 12
        let move = easeOutCubic(min(t / 0.7, 1))
        let life = 1 - min(max((t - 0.35) / 0.65, 0), 1)
        for i in 0..<n {
            let angle = (Double(i) * 360 / Double(n) + (rnd.next() - 0.5) * 18) * .pi / 180
            let reach = 52 + rnd.next() * 40
            let size = (6 + rnd.next() * 4) * life
            let spin = (rnd.next() - 0.5) * 540 * t
            let x = o.x + cos(angle) * reach * move
            let y = o.y + sin(angle) * reach * move + 18 * t * t // a touch of gravity
            guard size > 0.3 else { continue }
            var c = self
            c.translateBy(x: x, y: y)
            c.rotate(by: .degrees(spin))
            c.fill(Path(roundedRect: CGRect(x: -size / 2, y: -size / 2, width: size, height: size), cornerRadius: size * 0.3),
                   with: .color((i % 3 == 0 ? gray : ink).opacity(life)))
        }
    }
}

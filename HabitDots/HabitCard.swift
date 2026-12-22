import SwiftUI
import HabitData
import HabitDesign
import HabitDomain

/// Name, streak, check; underneath, the habit's history as a dot grid filling the card width.
struct HabitCard: View {
    let row: HabitRow
    let today: Day
    /// A fixed look (the style picker's previews); nil draws the chosen one.
    var style: CardStyle? = nil
    /// Goes up when the whole day is done: the cards answer one after another, top to bottom.
    var cheer = 0
    var order = 0
    let onToggle: () -> Void
    @Environment(\.palette) private var palette
    @Environment(Confetti.self) private var confetti
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var todayCell: Double = 0
    @State private var cheered = 0
    /// Where the check is, for the burst. A plain box: writing it on every scrolled frame redraws nothing.
    @State private var place = Place()
    private final class Place { var check = CGRect.zero }
    @AppStorage("cards") private var cards = CardStyle.wall

    /// Done days among the strip's seven, for "4/7 this week".
    private var weekDone: Int { (0..<7).filter { row.progress(on: today - $0) >= 1 }.count }

    var body: some View {
        let t = row.tracker
        let done = row.progress(on: today) >= 1
        let shown = style ?? cards
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                HabitIconTile(icon: t.icon)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.name).font(Type.titleSmall).lineLimit(1)
                    HStack(spacing: 0) {
                        if row.mustNotMiss {
                            Text("Don't miss today!").fixedSize()
                        } else {
                            StreakLabel(days: row.streak).fixedSize()
                        }
                        if t.target > 1 { Text("  ·  \(min(row.todayCount, t.target))/\(t.target)").fixedSize() }
                        // The week count only where it reads as one number (a counted habit already shows x/N).
                        else if shown == .compact { Text("  ·  \(weekDone)/7 this week").fixedSize() }
                        // The cue stays on the habit's page: the card keeps one quiet line of numbers.
                    }
                    .lineLimit(1)
                    .font(Type.bodySmall)
                    .foregroundStyle(palette.dim)
                }
                Spacer(minLength: 8)
                // Name only still shows a week: seven tiny dots before the check.
                if shown == .minimal { WeekStrip(data: row.progress, today: today, todayValue: todayCell).frame(width: 54) }
                CheckButton(done: done, count: row.todayCount, target: t.target, size: 40) {
                    if !done && row.todayCount + 1 >= t.target { confetti.fire(at: CGPoint(x: place.check.midX, y: place.check.midY)) }
                    onToggle()
                }
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { place.check = $0 }
            }
            switch shown {
            case .wall: FitHeatmap(data: row.progress, today: today, targetCell: 15, todayValue: todayCell, labels: true)
            case .compact: WeekStrip(data: row.progress, today: today, todayValue: todayCell, labels: true)
            case .minimal: EmptyView()
            }
        }
        .padding(14)
        .background(palette.surfaceLow, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.medium, style: .continuous).stroke(palette.softBorder, lineWidth: 1))
        // Raw value: a rest day's -1 draws the dash.
        .onAppear { todayCell = row.progress[today] ?? 0 }
        .onChange(of: row.progress[today] ?? 0) { _, v in withAnimation(.easeInOut(duration: 0.45)) { todayCell = v } }
        .keyframeAnimator(initialValue: 1.0, trigger: cheered) { $0.scaleEffect($1) } keyframes: { _ in
            CubicKeyframe(1.03, duration: 0.14)
            SpringKeyframe(1, duration: 0.45, spring: .bouncy)
        }
        .onChange(of: cheer) {
            guard !reduceMotion else { return }
            _Concurrency.Task {
                try? await _Concurrency.Task.sleep(for: .milliseconds(90 * order))
                cheered += 1
                confetti.fire(at: CGPoint(x: place.check.midX, y: place.check.midY))
            }
        }
    }
}

/// Habit icon on a soft rounded tile, HabitKit-style.
struct HabitIconTile: View {
    let icon: String
    var size: CGFloat = 36
    @Environment(\.palette) private var palette
    var body: some View {
        Image("Icons/\(icon)")
            .resizable()
            .frame(width: size * 0.58, height: size * 0.58)
            .foregroundStyle(palette.ink)
            .frame(width: size, height: size)
            .background(palette.tile, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

/// Streak as a flame and a number.
struct StreakLabel: View {
    let days: Int
    @Environment(\.palette) private var palette
    /// Bumped each time the streak grows: the flame jumps and lights up for a moment.
    @State private var grew = 0
    @State private var lit = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        HStack(spacing: 3) {
            Image("Icons/ui-fire-fill").resizable().frame(width: 12.5, height: 12.5)
                .foregroundStyle(lit ? palette.ink : palette.dim)
                .keyframeAnimator(initialValue: 1.0, trigger: grew) { flame, k in
                    flame.scaleEffect(k, anchor: .bottom)
                } keyframes: { _ in
                    CubicKeyframe(1.7, duration: 0.16)
                    SpringKeyframe(1.0, duration: 0.5, spring: .bouncy(duration: 0.5, extraBounce: 0.25))
                }
            Text("\(days)").contentTransition(.numericText(value: Double(days)))
                .foregroundStyle(lit ? palette.ink : palette.dim)
        }
        .animation(.default, value: days)
        .onChange(of: days) { old, new in
            guard new > old else { return }
            if !reduceMotion { grew += 1 }
            withAnimation(.easeOut(duration: 0.15)) { lit = true }
            withAnimation(.easeIn(duration: 0.5).delay(0.7)) { lit = false }
        }
    }
}

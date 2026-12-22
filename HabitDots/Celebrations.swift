import SwiftUI
import HabitData
import HabitDesign
import HabitDomain

/// "All done today", over the tab pill for a moment when the day's last habit is checked.
struct AllDonePill: View {
    let habits: Int
    @Environment(\.palette) private var palette
    @State private var filled = 0
    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(0..<min(habits, 7), id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3.4, style: .continuous).fill(glassInk(palette).opacity(i < filled ? 1 : 0.2)).frame(width: 10, height: 10)
                        .scaleEffect(i < filled ? 1 : 0.7)
                        .animation(.spring(response: 0.3, dampingFraction: 0.5).delay(Double(i) * 0.09), value: filled)
                }
            }
            .accessibilityHidden(true)
            Text("All done today").font(Type.labelLarge)
        }
        .foregroundStyle(glassInk(palette))
        .padding(.horizontal, 18).padding(.vertical, 12)
        .glassPanel(Capsule(), fallback: palette.ink)
        .onAppear { filled = habits }
    }
}

/// A streak at a milestone: the number built from day dots, over the whole screen. A tap closes it.
struct MilestoneView: View {
    let row: HabitRow
    let onShare: () -> Void
    let onClose: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            DotNumber(row.streak, shown: shown || reduceMotion)
            VStack(spacing: 6) {
                Text("days in a row").font(Type.titleLarge)
                Text(row.tracker.name).font(Type.bodyLarge).foregroundStyle(palette.dim)
            }
            .opacity(shown ? 1 : 0)
            .animation(.easeOut(duration: 0.35).delay(reduceMotion ? 0 : 0.7), value: shown)
            Spacer()
            Button(action: onShare) {
                Label { Text("Share").font(Type.titleSmall) } icon: { Image("Icons/ui-share-network").resizable().frame(width: 20, height: 20) }
                    .foregroundStyle(palette.onInk).frame(maxWidth: .infinity).frame(height: 54).background(palette.ink, in: Capsule())
            }
            .buttonStyle(Bouncy(scale: 0.97))
            Text("Tap anywhere to close").font(Type.bodySmall).foregroundStyle(palette.dim)
        }
        .padding(.horizontal, 24).padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(palette.ink)
        .background(palette.background)
        .contentShape(Rectangle())
        .onTapGesture(perform: onClose)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onClose)
        .onAppear { shown = true }
    }
}

/// A number in a grid of day dots, five by seven a digit: the faint grid is there, the digits' dots pop in
/// as a wave from the top left.
private struct DotNumber: View {
    let digits: [[String]]
    let label: String
    let shown: Bool
    @Environment(\.palette) private var palette
    init(_ n: Int, shown: Bool) {
        label = "\(n)"
        digits = String(n).compactMap(\.wholeNumberValue).map { Self.font[$0] }
        self.shown = shown
    }

    var body: some View {
        let columns = digits.count * 6 - 1
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(0..<7, id: \.self) { r in
                GridRow {
                    ForEach(0..<columns, id: \.self) { c in
                        let on = c % 6 < 5 && Array(digits[c / 6][r])[c % 6] == "#"
                        ZStack {
                            dot.fill(palette.tint)
                            if on {
                                dot.fill(palette.ink).scaleEffect(shown ? 1 : 0)
                                    .animation(.spring(response: 0.38, dampingFraction: 0.55).delay(Double(c + r) * 0.028), value: shown)
                            }
                        }
                        .aspectRatio(1, contentMode: .fit)
                    }
                }
            }
        }
        .frame(maxWidth: CGFloat(columns) * 22)
        .accessibilityElement().accessibilityLabel(label)
    }

    private var dot: some Shape { RoundedRectangle(cornerRadius: 5, style: .continuous) }

    private static let font: [[String]] = [
        [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
        ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
        [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
        [".###.", "#...#", "....#", "..##.", "....#", "#...#", ".###."],
        ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
        ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
        ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
        ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
        [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
        [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."],
    ]
}

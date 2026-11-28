import SwiftUI
import HabitData
import HabitDesign
import HabitDomain

/// What Pro adds, in three beats, as on Android: a carousel up top that shows it off (it turns by
/// itself and can be swiped), then every feature again as a row that comes in as you scroll, then
/// what stays free. The plan switch and the button stay pinned at the bottom, and the button names
/// the plan picked. Lifetime comes first: it is what people buy.
struct Paywall: View {
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var store = Store.shared
    @State private var choice = Store.lifetime
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Carousel { dismiss() }
                VStack(alignment: .leading, spacing: 14) {
                    Text("HabitDots Pro").font(Type.headlineSmall)
                    Text("Everything you see is free: tracking, every widget, reminders and your data, with up to \(Store.freeHabits) habits. Pro adds:")
                        .font(Type.bodyMedium).foregroundStyle(palette.dim)
                    ForEach(ProFeature.all) { f in FeatureRow(f: f).reveal() }
                    FreeVsPro().reveal()
                    HStack(spacing: 18) {
                        Button("Restore purchase") {
                            _Concurrency.Task { message = await store.restore() ? "Pro restored" : "No purchase found for this Apple Account" }
                        }
                        Link("Terms", destination: URL(string: "https://habitdots-app.web.app/terms")!)
                        Link("Privacy", destination: URL(string: "https://habitdots-app.web.app/privacy")!)
                    }
                    .font(Type.labelLarge).foregroundStyle(palette.ink).frame(maxWidth: .infinity).padding(.top, 4)
                }
                .padding(.horizontal, 20).padding(.vertical, 18)
            }
        }
        .scrollIndicators(.hidden)
        // No bounce past the end: the live pictures kept redrawing while the page bounced.
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        // The carousel's black runs up under the camera; the status bar is hidden, so nothing dark sits on it.
        .ignoresSafeArea(edges: .top)
        .statusBarHidden()
        .foregroundStyle(palette.ink)
        .background(palette.background)
        .safeAreaInset(edge: .bottom, spacing: 0) { buyBar }
        .textCap()
        .overlay(alignment: .bottom) {
            if let message { Toast(text: message).padding(.bottom, 170).task { try? await _Concurrency.Task.sleep(for: .seconds(2)); self.message = nil } }
        }
        .animation(.snappy, value: message)
    }

    /// Pinned: the two plans and the button, whatever is on screen above them.
    private var buyBar: some View {
        let trial = store.trialDays
        let ready = store.products[choice] != nil
        let lifetime = store.price(Store.lifetime) ?? "$14.99"
        let yearly = store.price(Store.yearly) ?? "$7.99"
        return VStack(spacing: 8) {
            HStack(spacing: 0) {
                pill(Store.lifetime, "Lifetime · \(lifetime)", "Pay once")
                pill(Store.yearly, "Yearly · \(yearly)", trial.map { "\($0) days free" } ?? "\(store.monthlyOfYearly ?? "$0.67") / month")
            }
            .padding(3)
            .background(palette.tile, in: Capsule())
            Button {
                busy = true
                _Concurrency.Task {
                    switch await store.buy(choice) {
                    case .bought: dismiss()
                    case .pending: message = "Waiting for approval"
                    case .failed: message = "Not available yet"
                    case .cancelled: break
                    }
                    busy = false
                }
            } label: {
                ZStack {
                    if busy { ProgressView().tint(palette.onInk) } else {
                        // The button names the plan picked, so a switch between the two always shows.
                        Text(!ready ? "Not available yet"
                             : choice == Store.yearly && trial != nil ? "Start free trial"
                             : choice == Store.yearly ? "Get Pro · \(yearly) a year"
                             : "Get Pro for life · \(lifetime)")
                            .font(Type.titleSmall)
                    }
                }
                .foregroundStyle(ready ? palette.onInk : palette.dim)
                .frame(maxWidth: .infinity).frame(height: 52)
                .background(ready ? palette.ink : palette.tileHigh, in: Capsule())
            }
            .disabled(!ready || busy)
            .buttonStyle(Bouncy(scale: 0.97))
            Text(choice == Store.lifetime ? "One payment, yours for good."
                 : trial != nil ? "Billed yearly after the trial. Cancel anytime in Settings › Apple Account › Subscriptions."
                 : "Billed yearly. Cancel anytime in Settings › Apple Account › Subscriptions.")
                .font(Type.bodySmall).foregroundStyle(palette.dim).multilineTextAlignment(.center).frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 4)
        .background(palette.background.shadow(.drop(color: .black.opacity(0.12), radius: 8, y: -2)))
    }

    /// One plan in the pinned switch: name and price on top, its note under.
    private func pill(_ id: String, _ title: String, _ note: String) -> some View {
        let selected = choice == id
        return Button { withAnimation(.snappy) { choice = id } } label: {
            VStack(spacing: 1) {
                // Long local prices (UZS 46,900.00) shrink to fit one line.
                Text(title).font(Type.text(14, selected ? .bold : .medium)).lineLimit(1).minimumScaleFactor(0.6)
                Text(note).font(Type.labelSmall).foregroundStyle(palette.dim).lineLimit(1)
            }
            .foregroundStyle(palette.ink)
            .frame(maxWidth: .infinity).padding(.vertical, 8).padding(.horizontal, 6)
            .background { if selected { Capsule().fill(palette.background) } }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// One Pro feature: its name, what it gives, its live picture and how big that is drawn in a row and on a slide.
/// iOS has no lock-screen wallpaper (yet), so the lock screen looks slide stays on Android for now.
private struct ProFeature: Identifiable {
    let title: String
    let note: String
    let rowScale: CGFloat
    let slideScale: CGFloat
    let picture: () -> AnyView
    var id: String { title }

    @MainActor static let all = [
        ProFeature(title: "Home screen looks", note: "Widget looks and dot shapes", rowScale: 0.62, slideScale: 1.7) { AnyView(MiniLooks()) },
        ProFeature(title: "Unlimited habits", note: "As many walls as you like", rowScale: 0.62, slideScale: 1.6) { AnyView(MiniWall()) },
        ProFeature(title: "Evening check-in", note: "A nudge only when today is still open", rowScale: 0.62, slideScale: 1.5) { AnyView(MiniNudge()) },
        ProFeature(title: "Sync", note: "The same dots on every phone", rowScale: 0.7, slideScale: 1.9) { AnyView(MiniSync()) },
    ]
}

/// Slides on black that turn every three seconds, pause while a finger is on them, and swipe.
private struct Carousel: View {
    let onClose: () -> Void
    @State private var page: Int? = 0
    @State private var dragging = false
    private let features = ProFeature.all

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                ProBadge(owned: false, onDark: true)
                Spacer()
                Button(action: onClose) {
                    Image("Icons/ui-x").resizable().frame(width: 18, height: 18)
                        .foregroundStyle(Color(hex: 0xF2F2F0))
                        .frame(width: 36, height: 36).background(Color(hex: 0x2A2A2A), in: Circle())
                }
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, 20)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(features.indices, id: \.self) { i in
                        slide(features[i]).containerRelativeFrame(.horizontal).id(i)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollIndicators(.hidden)
            .scrollPosition(id: $page)
            .onScrollPhaseChange { _, phase in dragging = phase == .interacting }
            .frame(height: 320)
            HStack(spacing: 6) {
                ForEach(features.indices, id: \.self) { i in
                    Capsule().fill(i == (page ?? 0) ? Color(hex: 0xF2F2F0) : Color(hex: 0x444444))
                        .frame(width: i == (page ?? 0) ? 18 : 6, height: 6)
                }
            }
            .animation(.snappy, value: page)
            .padding(.top, 12)
        }
        .padding(.top, 62).padding(.bottom, 16) // clear of the Dynamic Island
        .background(Color(hex: 0x0E0E0E))
        // The pictures in light ink on the dark stage.
        .environment(\.palette, Ink.dark)
        .task(id: dragging) {
            guard !dragging else { return }
            while !_Concurrency.Task.isCancelled {
                try? await _Concurrency.Task.sleep(for: .seconds(3))
                guard !_Concurrency.Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.45)) { page = ((page ?? 0) + 1) % features.count }
            }
        }
    }

    private func slide(_ f: ProFeature) -> some View {
        VStack(spacing: 0) {
            f.picture().fixedSize().scaleEffect(f.slideScale)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(f.title).font(Type.titleLarge).foregroundStyle(Color(hex: 0xF2F2F0))
            Text(f.note).font(Type.bodyMedium).foregroundStyle(Color(hex: 0x9B9B97)).multilineTextAlignment(.center).padding(.top, 4)
        }
        .padding(.horizontal, 24)
    }
}

/// A feature as a row: a small live picture, then its name and what it gives.
private struct FeatureRow: View {
    let f: ProFeature
    @Environment(\.palette) private var palette
    var body: some View {
        HStack(spacing: 14) {
            // Laid out at full size, then shrunk: the small box must not squeeze the picture's text.
            f.picture().fixedSize().scaleEffect(f.rowScale)
                .frame(width: 96, height: 76)
                .background(palette.tile, in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(f.title).font(Type.titleSmall)
                Text(f.note).font(Type.bodySmall).foregroundStyle(palette.dim)
            }
            Spacer(minLength: 0)
        }
    }
}

/// What stays free and what Pro adds, side by side: nothing the user owns is held back.
private struct FreeVsPro: View {
    @Environment(\.palette) private var palette
    private let rows: [(String, String, String)] = [
        ("Habits", "\(Store.freeHabits)", "∞"),
        ("Widgets, every size", "✓", "✓"),
        ("Widget looks", "Paper", "8"),
        ("Reminders, Inbox, backup", "✓", "✓"),
        ("Evening check-in", "—", "✓"),
        ("Sync", "—", "✓"),
    ]
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Spacer()
                Text("Free").font(Type.labelMedium).foregroundStyle(palette.dim).frame(width: 72)
                Text("Pro").font(Type.text(12, .bold)).frame(width: 72)
            }
            .padding(.vertical, 6)
            ForEach(rows, id: \.0) { label, free, pro in
                Divider().overlay(palette.hairline)
                HStack(spacing: 0) {
                    Text(label).font(Type.bodyMedium).frame(maxWidth: .infinity, alignment: .leading)
                    Text(free).font(Type.bodyMedium).foregroundStyle(palette.dim).frame(width: 72)
                    Text(pro).font(Type.text(14, .semibold)).frame(width: 72)
                }
                .padding(.vertical, 10)
            }
        }
        .padding(.top, 8)
    }
}

private extension View {
    /// Fades and lifts in the first time it comes on screen while scrolling.
    func reveal() -> some View { modifier(Reveal()) }
}

private struct Reveal: ViewModifier {
    @State private var seen = false
    func body(content: Content) -> some View {
        content
            .opacity(seen ? 1 : 0)
            .offset(y: seen ? 0 : 32)
            .onScrollVisibilityChange(threshold: 0.1) { visible in
                if visible && !seen { withAnimation(.easeOut(duration: 0.45)) { seen = true } }
            }
    }
}

/// A clock from 0 to 1 over `period` seconds with a rest at the end, driven by the frame clock.
private func phase(_ date: Date, period: Double, rest: Double = 1.2) -> Double {
    min(date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period + rest) / period, 1)
}

/// A small wall that keeps filling in, one dot at a time.
private struct MiniWall: View {
    @Environment(\.palette) private var palette
    private let rows = ["1101111011", "1110111101", "0111011111", "1011110111", "1111011011"]
    var body: some View {
        TimelineView(.animation) { tl in
            let t = phase(tl.date, period: 2.6)
            let total = rows.reduce(0) { $0 + $1.filter { $0 == "1" }.count }
            var k = 0
            VStack(spacing: 3) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 3) {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, c in
                            let on = c == "1" && { defer { k += 1 }; return Double(k) < t * Double(total) }()
                            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(on ? palette.ink : palette.tint).frame(width: 11, height: 11)
                        }
                    }
                }
            }
        }
    }
}

/// The evening check-in as the notification it is, dropping in and leaving again.
private struct MiniNudge: View {
    @Environment(\.palette) private var palette
    var body: some View {
        TimelineView(.animation) { tl in
            let t = phase(tl.date, period: 2.4, rest: 0.6)
            let k = t < 0.2 ? t / 0.2 : t > 0.8 ? (1 - t) / 0.2 : 1
            let e = 1 - pow(1 - k, 3)
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(palette.ink).frame(width: 12, height: 12)
                Text("2 still open").font(Type.labelMedium.weight(.semibold))
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(palette.background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(palette.softBorder, lineWidth: 1))
            .offset(y: -40 * (1 - e)).opacity(e)
        }
    }
}

/// One tiny widget that changes its look every two seconds: Paper, Dot matrix, Outline, Receipt, E-ink.
private struct MiniLooks: View {
    private struct L { let bg: Color; let ink: Color; let off: Color; var round = false; var outline = false; var glow = false; var sharp = false }
    private let looks = [
        L(bg: .white, ink: Color(hex: 0x1F1E1B), off: Color(hex: 0xE6E5E1)),
        L(bg: .black, ink: .white, off: Color(hex: 0x2A2A2D), round: true, glow: true),
        L(bg: .white, ink: Color(hex: 0x1F1E1B), off: .clear, round: true, outline: true),
        L(bg: Color(hex: 0xF4F4F2), ink: Color(hex: 0x262626), off: Color(hex: 0xDCDCD8), sharp: true),
        L(bg: Color(hex: 0xECECEA), ink: Color(hex: 0x2B2B2B), off: Color(hex: 0xCFCFCC)),
    ]
    var body: some View {
        TimelineView(.periodic(from: .now, by: 2)) { tl in
            let i = Int(tl.date.timeIntervalSinceReferenceDate / 2) % looks.count
            ZStack {
                ForEach(Array(looks.enumerated()), id: \.offset) { k, l in
                    widget(l).opacity(k == i ? 1 : 0).scaleEffect(k == i ? 1 : 0.94)
                }
            }
            .animation(.easeInOut(duration: 0.5), value: i)
        }
    }
    private func widget(_ l: L) -> some View {
        let shape = RoundedRectangle(cornerRadius: l.sharp ? 3 : 8, style: .continuous)
        // A medium widget: name and check on top, a month of dots (four weeks) under it.
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                RoundedRectangle(cornerRadius: 2).fill(l.ink).frame(width: 40, height: 5)
                Spacer()
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(l.ink).frame(width: 10, height: 10)
            }
            VStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { r in
                    HStack(spacing: 2) {
                        ForEach(0..<7, id: \.self) { c in
                            let on = (r * 7 + c + 2) % 3 != 0
                            let dot = RoundedRectangle(cornerRadius: l.round ? 2.5 : l.sharp ? 0 : 1.2, style: .continuous)
                            ZStack {
                                if l.outline && !on { dot.stroke(l.ink.opacity(0.45), lineWidth: 1) } else { dot.fill(on ? l.ink : l.off) }
                                if l.glow && on { dot.stroke(l.ink.opacity(0.35), lineWidth: 2) }
                            }
                            .frame(width: 5, height: 5)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 7).frame(width: 128, height: 72, alignment: .topLeading)
        .background(l.bg, in: shape)
        .overlay { if l.outline { shape.stroke(l.ink, lineWidth: 1) } }
    }
}

/// Two phones whose dots appear in step: the same wall on both.
private struct MiniSync: View {
    @Environment(\.palette) private var palette
    var body: some View {
        TimelineView(.animation) { tl in
            let t = phase(tl.date, period: 2.4, rest: 0.9)
            HStack(spacing: 8) {
                phone(t)
                Image("Icons/ui-cloud").resizable().frame(width: 26, height: 26).opacity(0.45 + 0.55 * sin(t * .pi))
                phone(t)
            }
        }
    }
    private func phone(_ t: Double) -> some View {
        VStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { r in
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { c in
                        let i = r * 3 + c
                        let on = (i * 7) % 5 != 2 && Double(i) < t * 9
                        RoundedRectangle(cornerRadius: 1.5).fill(on ? palette.ink : palette.ink.opacity(0.15)).frame(width: 5, height: 5)
                    }
                }
            }
        }
        .padding(.horizontal, 5).padding(.vertical, 7)
        .frame(width: 30, height: 46, alignment: .top)
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(palette.ink, lineWidth: 1.5))
    }
}


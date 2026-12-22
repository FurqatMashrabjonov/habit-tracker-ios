import SwiftUI
import HabitData
import HabitDesign
import HabitDomain

/// What Pro adds, in three beats: your own wall up top ("Keep every dot"), the perks as rows that
/// come in as you scroll, then what stays free. The plan switch and the button stay pinned at the bottom, and the button names
/// the plan picked. Yearly comes first, as it is the one with a free trial.
struct Paywall: View {
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var store = Store.shared
    @State private var choice = Store.yearly
    @Namespace private var plan
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                YourWall { dismiss() }
                VStack(alignment: .leading, spacing: 14) {
                    Text("Everything you see is free: tracking, every widget, reminders and your data, with up to \(Store.freeHabits) habits. Pro adds:")
                        .font(Type.bodyMedium).foregroundStyle(palette.dim)
                    VStack(alignment: .leading, spacing: 16) {
                        PerkRow(symbol: "infinity", title: "Unlimited habits", note: "As many walls as you like")
                        PerkRow(symbol: "arrow.triangle.2.circlepath", title: "Sync", note: "The same dots on iPhone and Android")
                        PerkRow(symbol: "moon.stars", title: "Evening check-in", note: "A nudge only when today is still open")
                        PerkRow(symbol: "heart", title: "Support indie development", note: "One person builds HabitDots; Pro keeps it going")
                    }
                    .padding(.vertical, 4)
                    .reveal()
                    FreeVsPro().reveal()
                    HStack(spacing: 18) {
                        Button("Restore purchase") {
                            _Concurrency.Task { message = await store.restore() ? "Pro restored" : "No purchase found for this Apple Account" }
                        }
                        Link("Terms", destination: URL(string: "https://habitdots.app/terms")!)
                        Link("Privacy", destination: URL(string: "https://habitdots.app/privacy")!)
                    }
                    .font(Type.labelLarge).foregroundStyle(palette.ink).frame(maxWidth: .infinity).padding(.top, 4)
                }
                .padding(.horizontal, 20).padding(.vertical, 18)
            }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .foregroundStyle(palette.ink)
        .background(palette.background)
        .safeAreaInset(edge: .bottom, spacing: 0) { buyBar }
        .textCap()
        .overlay(alignment: .bottom) {
            if let message { Toast(text: message).padding(.bottom, 170).task { try? await _Concurrency.Task.sleep(for: .seconds(2)); self.message = nil } }
        }
        .animation(.snappy, value: message)
    }

    /// Pinned: the plans and the button, whatever is on screen above them.
    private var buyBar: some View {
        let trial = store.trialDays
        let ready = store.products[choice] != nil
        let lifetime = store.price(Store.lifetime) ?? "$19.99"
        let yearly = store.price(Store.yearly) ?? "$9.99"
        let monthly = store.price(Store.monthly) ?? "$1.99"
        return VStack(spacing: 8) {
            planSwitch {
                pill(Store.yearly, yearly, trial.map { "\($0) days free" } ?? "\(store.monthlyOfYearly ?? "$0.83") / month")
                // Hidden until the store sells it; debug builds always show it, to see the layout.
                if store.products[Store.monthly] != nil || Pro.debuggable { pill(Store.monthly, monthly, "per month") }
                pill(Store.lifetime, lifetime, "pay once")
            }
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
                        // The button names the plan picked, so a switch between them always shows.
                        Text(!ready ? "Not available yet"
                             : choice == Store.yearly && trial != nil ? "Start free trial"
                             : choice == Store.yearly ? "Get Pro · \(yearly) a year"
                             : choice == Store.monthly ? "Get Pro · \(monthly) a month"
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
                 : choice == Store.yearly && trial != nil ? "Free for \(trial!) days, then \(yearly) a year. Cancel anytime in Settings › Apple Account › Subscriptions."
                 : "Billed \(choice == Store.monthly ? "monthly" : "yearly"). Cancel anytime in Settings › Apple Account › Subscriptions.")
                .font(Type.bodySmall).foregroundStyle(palette.dim).multilineTextAlignment(.center).frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 4)
        .background(palette.background.shadow(.drop(color: .black.opacity(0.12), radius: 8, y: -2)))
    }

    /// The plans in one capsule: on iOS 26 a glass track with a glass lens that slides to the
    /// picked plan (like the tab pill); before it, a grey track with a white thumb.
    @ViewBuilder private func planSwitch<C: View>(@ViewBuilder _ plans: () -> C) -> some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 0) {
                HStack(spacing: 0) { plans() }.padding(3).glassEffect(.regular, in: Capsule())
            }
        } else {
            HStack(spacing: 0) { plans() }.padding(3).background(palette.tile, in: Capsule())
        }
    }

    @ViewBuilder private var selection: some View {
        if #available(iOS 26.0, *) {
            Capsule().fill(.clear)
                .glassEffect(.regular.tint(palette.ink.opacity(0.06)).interactive(), in: Capsule())
                .matchedGeometryEffect(id: "plan", in: plan)
        } else {
            Capsule().fill(palette.background).matchedGeometryEffect(id: "plan", in: plan)
        }
    }

    /// One plan in the pinned switch: its name, price and note.
    private func pill(_ id: String, _ price: String, _ note: String) -> some View {
        let selected = choice == id
        return Button { withAnimation(.snappy) { choice = id } } label: {
            VStack(spacing: 1) {
                Text(Store.name(id)).font(Type.labelMedium).foregroundStyle(selected ? palette.ink : palette.dim).lineLimit(1)
                // Long local prices (UZS 46,900.00) shrink to fit one line.
                Text(price).font(Type.text(16, selected ? .bold : .medium)).lineLimit(1).minimumScaleFactor(0.6)
                Text(note).font(Type.labelSmall).foregroundStyle(palette.dim).lineLimit(1)
            }
            .foregroundStyle(palette.ink)
            .frame(maxWidth: .infinity).padding(.vertical, 8).padding(.horizontal, 6)
            .background { if selected { selection } }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The top of the paywall: the person's own longest-running habit as a wall that fills in, or a
/// sample one for someone just past onboarding, under "Keep every dot." Light or dark, no black slab.
private struct YourWall: View {
    let onClose: () -> Void
    @Environment(\.palette) private var palette
    @State private var shown = 0.0
    private let today = Day.today

    private var wall: (name: String, streak: Int, data: [Day: Double]) {
        if let row = AppModel.shared?.rows?.max(by: { $0.streak < $1.streak }), row.streak >= 3 {
            return (row.tracker.name, row.streak, row.progress)
        }
        let done = DemoHabit.doneDays(seed: 7, today: today, streak: 38)
        return ("Read 20 pages", 38, Dictionary(uniqueKeysWithValues: done.map { ($0, 1.0) }))
    }

    var body: some View {
        let w = wall
        // The wall fills in from its first week to today as the paywall opens.
        let from = today - 7 * 26
        let cut = from + Int(Double(today.epochDay - from.epochDay) * shown)
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                ProBadge(owned: false)
                Spacer()
                Button(action: onClose) {
                    Image("Icons/ui-x").resizable().frame(width: 18, height: 18)
                        .frame(width: 36, height: 36).glassCircle(fallback: palette.tile)
                }
                .accessibilityLabel("Close")
            }
            VStack(alignment: .leading, spacing: 10) {
                FitHeatmap(data: w.data.filter { $0.key <= cut }, today: today, targetCell: 12, labels: true)
                HStack(spacing: 6) {
                    Image("Icons/ui-fire-fill").resizable().frame(width: 14, height: 14)
                    Text("\(w.name) · \(w.streak) days").font(Type.labelLarge)
                }
                .foregroundStyle(palette.dim)
            }
            .padding(16)
            .background(palette.surfaceLow, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.medium, style: .continuous).stroke(palette.softBorder, lineWidth: 1))
            VStack(alignment: .leading, spacing: 6) {
                Text("Keep every dot.").font(Type.headlineMedium)
                Text("HabitDots Pro: unlimited habits, sync and the evening check-in.")
                    .font(Type.bodyMedium).foregroundStyle(palette.dim)
            }
        }
        .padding(.horizontal, 20).padding(.top, 12)
        .task {
            for i in 1...30 { try? await _Concurrency.Task.sleep(for: .milliseconds(30)); shown = Double(i) / 30 }
        }
    }
}

/// One perk: a symbol in a soft tile, its name and what it gives.
private struct PerkRow: View {
    let symbol: String
    let title: String
    let note: String
    @Environment(\.palette) private var palette
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 18, weight: .medium))
                .frame(width: 44, height: 44)
                .background(palette.tile, in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Type.titleSmall)
                Text(note).font(Type.bodySmall).foregroundStyle(palette.dim)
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
            // Trust lines under the table (SyncTasks does the same): what we never do, and who made it.
            Text("No ads, no tracking.")
                .font(Type.bodySmall).foregroundStyle(palette.dim)
                .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                .padding(.top, 14)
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

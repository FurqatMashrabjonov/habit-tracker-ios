import SwiftUI
import AlarmKit
import HabitData
import HabitDesign
import HabitDomain

extension ReminderStyle {
    /// Loud needs AlarmKit (iOS 26).
    static var offered: [ReminderStyle] { allCases.filter { $0 != .loud || Alarms.available } }
    var label: String { switch self { case .quiet: "Quiet"; case .normal: "Normal"; case .loud: "Loud" } }
    var hint: String {
        switch self {
        case .quiet: "No sound. Waits in Notification Center."
        case .normal: "A banner with a sound."
        case .loud: "Rings like an alarm until you stop it, even in Silent mode."
        }
    }
}

/// How a reminder rings, drawn as a dot: hollow for Quiet, solid for Normal, solid with waves for Loud.
struct StyleGlyph: View {
    let style: ReminderStyle
    var size: CGFloat = 24
    var body: some View {
        ZStack {
            switch style {
            case .quiet: Circle().strokeBorder(lineWidth: size * 0.075).frame(width: size * 0.42)
            case .normal: Circle().frame(width: size * 0.42)
            case .loud:
                Circle().frame(width: size * 0.34)
                Circle().strokeBorder(lineWidth: size * 0.07).frame(width: size * 0.66).opacity(0.55)
                Circle().strokeBorder(lineWidth: size * 0.06).frame(width: size).opacity(0.25)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Quiet | Normal | Loud on one track, with what the choice does under it. Picking Loud asks for alarms.
struct StylePicker: View {
    @Binding var style: ReminderStyle
    @State private var denied = false
    @Namespace private var slot
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 0) {
                ForEach(ReminderStyle.offered, id: \.self) { s in
                    let on = s == style
                    Button {
                        withAnimation(.snappy(duration: 0.28)) { style = s }
                        if s == .loud { _Concurrency.Task { denied = !(await Alarms.askPermission()) } }
                    } label: {
                        VStack(spacing: 5) {
                            StyleGlyph(style: s)
                            Text(s.label).font(Type.labelMedium)
                        }
                        .foregroundStyle(on ? palette.ink : palette.dim)
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background {
                            if on {
                                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.background)
                                    .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
                                    .matchedGeometryEffect(id: "slot", in: slot)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(4)
            .background(palette.tileHigh, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
            .sensoryFeedback(.selection, trigger: style)
            Text(style == .loud && denied ? "Alarms are off for HabitDots in iOS Settings, so this comes as a banner." : style.hint)
                .font(Type.bodySmall).foregroundStyle(palette.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onAppear { denied = Alarms.denied }
    }
}

/// The day as 24 faint dots, one an hour, with the reminders as ink dots where they fall.
private struct DayDots: View {
    let times: [ClockTime]
    @Environment(\.palette) private var palette
    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let w = geo.size.width - 10
                ZStack(alignment: .leading) {
                    ForEach(0..<25, id: \.self) { h in
                        Circle().fill(palette.outline).frame(width: 4, height: 4).offset(x: 3 + w * CGFloat(h) / 24)
                    }
                    ForEach(times, id: \.self) { t in
                        Circle().fill(palette.ink).frame(width: 10, height: 10)
                            .offset(x: w * CGFloat(t.secondOfDay) / 86_400)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .frame(height: 10)
            }
            .frame(height: 10)
            HStack(spacing: 0) {
                ForEach(["00", "06", "12", "18", "24"], id: \.self) { h in
                    if h != "00" { Spacer(minLength: 0) }
                    Text(h)
                }
            }
            .font(Type.labelSmall).monospacedDigit().foregroundStyle(palette.dim)
        }
        .accessibilityHidden(true)
    }
}

/// A habit's reminders in one card: the day with its dots, the times (tap one to change or remove it),
/// a one-tap spread for a habit done several times a day, and how they ring.
struct RemindersEditor: View {
    @Binding var setup: ReminderSetup
    let target: Int
    @State private var editing: Pick?
    @Environment(\.palette) private var palette

    private struct Pick: Identifiable { let old: ClockTime?; var id: Int { old?.secondOfDay ?? -1 } }
    private static let most = 12

    private var suggested: ClockTime {
        if let last = setup.times.last { return ClockTime(min(last.hour + 2, 23), last.minute) }
        return ClockTime((Calendar.current.component(.hour, from: Date()) + 1) % 24, 0)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button { editing = Pick(old: nil) } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(setup.times.isEmpty ? "No reminder" : setup.times.count == 1 ? "Once a day" : "\(setup.times.count) times a day")
                            .font(Type.titleMedium)
                            .contentTransition(.numericText())
                        if let first = setup.times.first, let last = setup.times.last {
                            Text(verbatim: first == last ? "at \(first)" : "\(first) to \(last)").font(Type.bodySmall).monospacedDigit().foregroundStyle(palette.dim)
                        }
                    }
                    Spacer(minLength: 0)
                    if setup.times.count < Self.most {
                        Image("Icons/ui-plus").resizable().frame(width: 18, height: 18)
                            .frame(width: 36, height: 36).background(palette.background, in: Circle())
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(setup.times.count >= Self.most)
            .accessibilityLabel("Add a reminder")

            if !setup.times.isEmpty {
                DayDots(times: setup.times)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(setup.times, id: \.self) { time in
                        Button { editing = Pick(old: time) } label: {
                            Text(time.description).font(Type.labelLarge).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity).frame(height: 40)
                                .background(palette.background, in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                        }
                        .buttonStyle(Bouncy(scale: 0.95))
                        .accessibilityHint("Changes or removes this time")
                    }
                }
            }
            if target > 1 && setup.times.count != target {
                let spread = ReminderSetup.spread(target)
                Button {
                    withAnimation(.snappy) { setup.times = spread }
                    Reminders.askPermission()
                } label: {
                    HStack(spacing: 8) {
                        Text("Spread \(target) through the day").font(Type.labelLarge)
                        Spacer(minLength: 0)
                        Text(verbatim: "\(spread[0]) to \(spread[target - 1])").font(Type.bodySmall).monospacedDigit().foregroundStyle(palette.dim)
                    }
                    .padding(.horizontal, 14).frame(height: 44)
                    .background(palette.background, in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                }
                .buttonStyle(Bouncy(scale: 0.98))
            }
            if !setup.times.isEmpty { StylePicker(style: $setup.style) }
        }
        .padding(16)
        .background(palette.tile, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .animation(.snappy, value: setup.times)
        .sheet(item: $editing) { pick in
            TimeSheet(time: pick.old ?? suggested, onRemove: pick.old.map { old in { setup.times.removeAll { $0 == old } } }) { time in
                setup.times = Array(Set(setup.times.filter { $0 != pick.old } + [time])).sorted()
                Reminders.askPermission()
            }
        }
    }
}

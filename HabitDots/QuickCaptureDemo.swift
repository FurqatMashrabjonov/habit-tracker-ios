import SwiftUI
import HabitDesign

/// Which way this iPhone reaches quick capture fastest: the Action Button (iPhone 15 Pro and every
/// iPhone 16 and later) or Back Tap (every iPhone iOS 18 runs on).
enum QuickCapture {
    static let hasActionButton: Bool = {
        var id = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? ""
        if id.isEmpty {
            var info = utsname(); uname(&info)
            id = withUnsafeBytes(of: info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        }
        // "iPhone16,1" / "iPhone16,2" are the 15 Pro / Pro Max; everything from "iPhone17," on has the button.
        guard id.hasPrefix("iPhone"), let comma = id.firstIndex(of: ","),
              let major = Int(id[id.index(id.startIndex, offsetBy: 6)..<comma]),
              let minor = Int(id[id.index(after: comma)...]) else { return false }
        return major >= 17 || (major == 16 && minor <= 2)
    }()
}

/// A looping picture of quick capture on a locked iPhone, close to the real thing: the Action Button
/// goes in (or the back is double-tapped), iOS's prompt drops from the Dynamic Island with the keyboard,
/// a task is typed, and the prompt says it's added. Reduce Motion shows one still frame.
struct QuickCaptureDemo: View {
    var actionButton = QuickCapture.hasActionButton
    var height: CGFloat = 380
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    private var dark: Bool { scheme == .dark }
    private let loop = 7.0
    private let task = "Call mom"

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { tl in
            let t = reduceMotion ? 2.7 : tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: loop)
            phone(t)
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel(actionButton ? "Press the Action Button, type a task, and it lands in your Inbox."
                                         : "Double-tap the back of your iPhone, type a task, and it lands in your Inbox.")
    }

    /// 0 at `a`, 1 at `b`, eased in between.
    private func p(_ t: Double, _ a: Double, _ b: Double) -> Double {
        let x = min(max((t - a) / (b - a), 0), 1)
        return x * x * (3 - 2 * x)
    }

    private func phone(_ t: Double) -> some View {
        let scale = height / 380
        let w: CGFloat = 186, h: CGFloat = 380
        let press = p(t, 0.5, 0.65) - p(t, 0.75, 0.9)
        return ZStack {
            // Titanium band with its side buttons: Action Button and volume on the left, side button right.
            RoundedRectangle(cornerRadius: 38, style: .continuous)
                .fill(LinearGradient(colors: dark ? [Color(hex: 0x5A5A5E), Color(hex: 0x2A2A2C), Color(hex: 0x4A4A4E)]
                                         : [Color(hex: 0xE4E4E6), Color(hex: 0xB8B8BC), Color(hex: 0xD6D6D9)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: w, height: h)
            sideButtons(press: press, w: w)
            RoundedRectangle(cornerRadius: 33, style: .continuous)
                .fill(Color.black)
                .frame(width: w - 9, height: h - 9)
            lockScreen(t, w: w - 17, h: h - 17)
                .clipShape(RoundedRectangle(cornerRadius: 29, style: .continuous))
        }
        .scaleEffect(scale)
        .frame(width: w * scale, height: h * scale)
    }

    private func sideButtons(press: Double, w: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            // Action Button: glows and goes in when pressed (only on phones that have one).
            Capsule().fill(Color(hex: 0x48484C)).frame(width: 4, height: 20)
                .offset(x: -3 + 2 * press, y: 78)
                .overlay {
                    if actionButton {
                        Circle().stroke(Color.primary.opacity(0.45 * press), lineWidth: 1.5)
                            .frame(width: 16 + 26 * press, height: 16 + 26 * press)
                            .offset(x: -3 - 14 * press, y: 78)
                    }
                }
                .opacity(actionButton ? 1 : 0)
            Capsule().fill(Color(hex: 0x48484C)).frame(width: 4, height: 34).offset(x: -3, y: 112)
            Capsule().fill(Color(hex: 0x48484C)).frame(width: 4, height: 34).offset(x: -3, y: 154)
            Capsule().fill(Color(hex: 0x48484C)).frame(width: 4, height: 54).offset(x: w - 1, y: 120)
        }
        .frame(width: w, height: 380, alignment: .topLeading)
    }

    private func lockScreen(_ t: Double, w: CGFloat, h: CGFloat) -> some View {
        let open = p(t, 1.0, 1.35) - p(t, 4.6, 5.0)       // the prompt out of the island and back
        let keys = p(t, 1.1, 1.45) - p(t, 3.4, 3.75)       // the keyboard up while typing
        let typed = Int((p(t, 1.6, 2.9) * Double(task.count)).rounded(.down))
        let sent = p(t, 3.3, 3.5)                            // Done: "Added to Inbox"
        let taps = actionButton ? 0 : (p(t, 0.35, 0.5) - p(t, 0.5, 0.65)) + (p(t, 0.7, 0.85) - p(t, 0.85, 1.0))
        return ZStack(alignment: .top) {
            LinearGradient(colors: dark ? [Color(hex: 0x3A3A3E), Color(hex: 0x111113)] : [Color(hex: 0xFAFAF8), Color(hex: 0xDCDCD8)],
                           startPoint: .top, endPoint: .bottom)
            VStack(spacing: 0) {
                Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.system(size: 10, weight: .semibold)).foregroundStyle(ink.opacity(0.75))
                    .padding(.top, 44)
                Text("9:41").font(.system(size: 54, weight: .semibold, design: .rounded)).foregroundStyle(ink.opacity(0.9))
                Spacer()
                HStack {
                    Image(systemName: "flashlight.off.fill")
                    Spacer()
                    Image(systemName: "camera.fill")
                }
                .font(.system(size: 11)).foregroundStyle(ink)
                .padding(.horizontal, 22).padding(.bottom, 18)
            }
            .blur(radius: 6 * open).opacity(1 - 0.35 * open)

            // Back Tap: two taps through the phone, as ripples.
            if !actionButton {
                Circle().stroke(ink.opacity(0.7 * taps), lineWidth: 2)
                    .frame(width: 30 + 40 * taps, height: 30 + 40 * taps)
                    .frame(maxHeight: .infinity)
            }

            keyboard(w: w).offset(y: (1 - keys) * 150).frame(maxHeight: .infinity, alignment: .bottom)

            prompt(open: open, typed: typed, sent: sent, w: w).padding(.top, 9)
        }
        .frame(width: w, height: h)
    }

    /// The Dynamic Island growing into iOS's input prompt (the app, the question, a text field).
    private func prompt(open: Double, typed: Int, sent: Double, w: CGFloat) -> some View {
        let cardW = 64 + (w - 16 - 64) * open, cardH = 20 + 78 * open
        return RoundedRectangle(cornerRadius: 10 + 12 * open, style: .continuous)
            .fill(Color.black)
            .overlay {
                RoundedRectangle(cornerRadius: 10 + 12 * open, style: .continuous)
                    .fill(card.opacity(0.96 * open))
            }
            .frame(width: cardW, height: cardH)
            .shadow(color: .black.opacity(dark ? 0 : 0.12 * open), radius: 10, y: 3)
            .overlay(alignment: .topLeading) {
                if open > 0.75 {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 5) {
                            Image("LaunchIcon").resizable().frame(width: 13, height: 13)
                                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                            Text("HABITDOTS").font(.system(size: 7.5, weight: .semibold)).foregroundStyle(ink.opacity(0.5))
                        }
                        if sent > 0.5 {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.circle.fill").font(.system(size: 15))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Added to Inbox").font(.system(size: 11, weight: .semibold))
                                    Text(task).font(.system(size: 10)).foregroundStyle(ink.opacity(0.55))
                                }
                            }
                            .foregroundStyle(ink)
                        } else {
                            Text("What to add?").font(.system(size: 11, weight: .semibold)).foregroundStyle(ink)
                            HStack(spacing: 1) {
                                Text(String(task.prefix(typed))).font(.system(size: 10.5)).foregroundStyle(ink)
                                Rectangle().fill(Color.blue).frame(width: 1.2, height: 12)
                                Spacer(minLength: 0)
                                Text("Done").font(.system(size: 10, weight: .semibold)).foregroundStyle(ink.opacity(typed == task.count ? 1 : 0.3))
                            }
                            .padding(.horizontal, 8).frame(height: 22)
                            .background(ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                    }
                    .padding(11)
                    .opacity((open - 0.75) / 0.25)
                }
            }
    }

    /// A light keyboard, just its keys.
    private func keyboard(w: CGFloat) -> some View {
        let rows = [10, 9, 7]
        return VStack(spacing: 5) {
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: 3) {
                    ForEach(0..<rows[r], id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 3, style: .continuous).fill(key).frame(height: 22)
                    }
                }
                .padding(.horizontal, CGFloat(r) * 7)
            }
            HStack(spacing: 3) {
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(modKey).frame(width: 30, height: 22)
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(key).frame(height: 22)
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(modKey).frame(width: 30, height: 22)
            }
        }
        .padding(.horizontal, 5).padding(.top, 8).padding(.bottom, 22)
        .frame(width: w)
        .background(dark ? Color(hex: 0x2C2C2E) : Color(hex: 0xD3D5DB))
    }

    // Lock screen words and the keyboard follow the phone's light / dark appearance.
    private var ink: Color { dark ? .white : Color(hex: 0x1C1C1E) }
    private var card: Color { dark ? Color(hex: 0x2C2C2E) : .white }
    private var key: Color { dark ? Color(hex: 0x6B6B6E) : .white }
    private var modKey: Color { dark ? Color(hex: 0x464648) : Color(hex: 0xB0B3BA) }
}

/// The setup, as numbered steps: the Action Button where the phone has one, and Back Tap.
struct QuickCaptureSteps: View {
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if QuickCapture.hasActionButton {
                card("Action Button", steps: ["Open Settings › Action Button", "Swipe to Controls, tap Choose", "Pick HabitDots › Add to Inbox"])
            }
            card("Back Tap", steps: ["Open Settings › Accessibility › Touch", "Tap Back Tap › Double Tap", "Pick Add to Inbox"])
        }
    }

    private func card(_ title: String, steps: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(Type.titleSmall).foregroundStyle(palette.ink)
            ForEach(steps.indices, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(i + 1)").font(Type.text(12, .bold)).foregroundStyle(palette.onInk)
                        .frame(width: 20, height: 20).background(palette.ink, in: Circle())
                    Text(steps[i]).font(Type.bodyMedium).foregroundStyle(palette.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.background, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.medium, style: .continuous).stroke(palette.softBorder, lineWidth: 1))
    }
}

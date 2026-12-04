import SwiftUI
import HabitDesign

/// An iPhone drawn to the real proportions of an iPhone 16 Pro Max, from one width: a thin titanium
/// band, a black bezel of even thickness, a screen of 440 × 956 with its own corner radius, the
/// Dynamic Island and the side buttons. `screen` fills the display (at `PhoneMockup.screenSize(width)`).
/// `visible` below 1 shows only the top of the phone, fading out at the bottom. Follows light / dark.
///
/// Proportions (of the phone's width unless noted): band 0.7 %, bezel 2 %; screen corner 14.1 % and
/// island 28.6 % × 8.4 %, 2.5 % from the top (of the screen's width); outer corners are the screen's
/// plus the bezel and band, so the frame keeps one thickness all the way round.
struct PhoneMockup<Screen: View>: View {
    var width: CGFloat
    var visible: CGFloat = 1
    var island = true
    /// 0…1: the Action Button pressed in (quick capture demo); nil hides it (older iPhones have a switch).
    var actionPress: Double? = 0
    @ViewBuilder var screen: Screen
    @Environment(\.colorScheme) private var scheme

    struct Metrics {
        let band, bezel, screenW, screenH, screenR, height: CGFloat
        init(_ w: CGFloat) {
            band = max(w * 0.007, 1)
            bezel = w * 0.02
            screenW = w - 2 * (band + bezel)
            screenH = screenW * 956 / 440
            screenR = screenW * 0.141
            height = screenH + 2 * (band + bezel)
        }
        var islandSize: CGSize { CGSize(width: screenW * 0.286, height: screenW * 0.084) }
        var islandTop: CGFloat { screenW * 0.025 }
    }

    static func screenSize(_ width: CGFloat) -> CGSize { let m = Metrics(width); return CGSize(width: m.screenW, height: m.screenH) }

    var body: some View {
        let m = Metrics(width)
        let dark = scheme == .dark
        let titanium = dark ? [Color(hex: 0x6E6E72), Color(hex: 0x3A3A3D), Color(hex: 0x5C5C60)]
                            : [Color(hex: 0xE2E2E4), Color(hex: 0xA9A9AE), Color(hex: 0xCFCFD2)]
        let outerR = m.screenR + m.bezel + m.band
        ZStack {
            buttons(m, dark: dark)
            // Titanium band, with a fine highlight on its edge.
            RoundedRectangle(cornerRadius: outerR, style: .continuous)
                .fill(LinearGradient(colors: titanium, startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: outerR, style: .continuous).strokeBorder(.white.opacity(dark ? 0.18 : 0.6), lineWidth: 0.5))
            // Black bezel, then the display.
            RoundedRectangle(cornerRadius: m.screenR + m.bezel, style: .continuous).fill(Color.black)
                .padding(m.band)
            screen
                .frame(width: m.screenW, height: m.screenH)
                .clipShape(RoundedRectangle(cornerRadius: m.screenR, style: .continuous))
                .overlay(alignment: .top) {
                    if island {
                        Capsule().fill(Color.black).frame(width: m.islandSize.width, height: m.islandSize.height).padding(.top, m.islandTop)
                    }
                }
        }
        .frame(width: width, height: m.height)
        .frame(height: m.height * visible, alignment: .top)
        .mask {
            if visible < 1 {
                LinearGradient(stops: [.init(color: .black, location: 0.86), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
            } else { Color.black }
        }
    }

    /// Side buttons, a hair proud of the band: Action Button and volume on the left, side button on the right.
    private func buttons(_ m: Metrics, dark: Bool) -> some View {
        let h = m.height, out = max(width * 0.008, 1.2), thick = out + m.band * 2
        let fill = dark ? Color(hex: 0x4A4A4E) : Color(hex: 0xB4B4B8)
        func key(_ top: CGFloat, _ length: CGFloat, left: Bool, inset: CGFloat = 0) -> some View {
            RoundedRectangle(cornerRadius: thick / 2).fill(fill)
                .frame(width: thick, height: h * length)
                .offset(x: left ? -out + inset : width - m.band * 2 + out - inset, y: h * top)
        }
        let press = actionPress ?? 0
        return ZStack(alignment: .topLeading) {
            if actionPress != nil {
                key(0.19, 0.055, left: true, inset: out * 0.8 * press)
                Circle().stroke(Color.primary.opacity(0.45 * press), lineWidth: 1.5)
                    .frame(width: width * (0.09 + 0.14 * press), height: width * (0.09 + 0.14 * press))
                    .position(x: -width * 0.02 - width * 0.06 * press, y: h * (0.19 + 0.0275))
            }
            key(0.265, 0.09, left: true)
            key(0.375, 0.09, left: true)
            key(0.30, 0.15, left: false)
        }
        .frame(width: width, height: h, alignment: .topLeading)
    }
}

import SwiftUI
import os
import WidgetKit
import AppIntents
import GRDB
import HabitData
import HabitDesign
import HabitDomain

/// Everything a widget draws with, resolved for one widget (Android's Palette).
struct WidgetPalette {
    let background: Color
    let text: Color
    let dim: Color
    let tile: Color
    /// The tick inside a done check: whatever reads on a solid `text` fill.
    let tick: Color
    let mono: Bool
    var dots: DotShape
    var ink: DotInk = .plain
    /// Paper: a fine grain over the card.
    var grain = false

    /// `accented`: the Home Screen is Tinted or Clear (iOS 18/26). The system then drops the card and
    /// draws content in two groups, white and the tint, keeping only opacity. So the look keeps its
    /// shapes and type, and its colours become white at fixed opacities; done marks are accentable.
    static func resolve(_ look: WidgetLook, scheme: ColorScheme, accented: Bool = false) -> WidgetPalette {
        let p = colors(look, scheme: scheme)
        guard accented else { return p }
        return WidgetPalette(background: .clear, text: .white, dim: .white.opacity(0.6), tile: .white.opacity(0.16),
                             tick: .clear, mono: p.mono, dots: p.dots, ink: p.ink)
    }

    private static func colors(_ look: WidgetLook, scheme: ColorScheme) -> WidgetPalette {
        let dark = scheme == .dark
        switch look {
        case .auto:
            let p = dark ? Ink.dark : Ink.light
            return WidgetPalette(background: p.background, text: p.ink, dim: p.dim, tile: p.tile, tick: p.background, mono: false, dots: .square)
        case .eink:
            return WidgetPalette(background: Color(hex: 0xECECEA), text: Color(hex: 0x2B2B2B), dim: Color(hex: 0x6E6E6E), tile: Color(hex: 0xDEDEDA),
                                 tick: Color(hex: 0xECECEA), mono: true, dots: .square)
        case .paper:
            return WidgetPalette(background: Color(hex: 0xF1ECE2), text: Color(hex: 0x2B2620), dim: Color(hex: 0x857D71), tile: Color(hex: 0xE4DDD0),
                                 tick: Color(hex: 0xF1ECE2), mono: false, dots: .square, grain: true)
        }
    }

    func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        return mono ? .system(size: size, weight: weight, design: .monospaced) : Type.text(size, weight)
    }

    /// The widget's own dot shape over the look's; nil keeps the look's.
    func dots(_ shape: DotShape?) -> WidgetPalette { var p = self; if let shape { p.dots = shape }; return p }

    /// The card: the look's colour, plus Paper's grain.
    @ViewBuilder var card: some View {
        ZStack {
            background
            if grain { Image("Grain").resizable(resizingMode: .tile) }
        }
    }
}

extension View {
    func widgetLook(_ p: WidgetPalette) -> some View {
        foregroundStyle(p.text).containerBackground(for: .widget) { p.card }
    }
}

/// The list widgets' rows (Checklist, Inbox List): one height and one control size everywhere, and
/// as many rows as the widget's height holds, so no size leaves a gap at the bottom.
enum WidgetRow {
    static let height: CGFloat = 26, spacing: CGFloat = 4, header: CGFloat = 26, control: CGFloat = 26
    static func fit(_ h: CGFloat) -> Int { max(Int((h - header) / (height + spacing)), 1) }
}

struct IconTile: View {
    let icon: String
    let size: CGFloat
    let p: WidgetPalette
    var body: some View {
        Image("Icons/\(icon)").resizable().frame(width: size * 0.58, height: size * 0.58)
            .frame(width: size, height: size)
            .background(p.tile, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

struct Streak: View {
    let days: Int
    let p: WidgetPalette
    var size: CGFloat = 11
    var body: some View {
        HStack(spacing: 3) {
            Image("Icons/ui-fire-fill").resizable().frame(width: size + 1, height: size + 1)
            Text("\(days)").font(p.font(size))
        }
        .foregroundStyle(p.dim)
    }
}

func untilMidnight<E: TimelineEntry>(_ entry: E, retry: Bool = false) -> Timeline<E> {
    // Again at midnight, for the new day's empty box. A failed read (the database busy or briefly out
    // of reach, as right after an app update) tries again in a minute instead of showing "empty" all day.
    let next = retry ? Date().addingTimeInterval(60) : Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400 + 1)
    return Timeline(entries: [entry], policy: .after(next))
}

/// One read of the shared database; nil when it couldn't be opened or read (not "nothing there").
func readShared<T: Sendable>(_ fetch: @escaping @Sendable (Database) throws -> T) async -> T? {
    do {
        return try await SharedStore.open().db.read(fetch)
    } catch {
        widgetLog.error("shared database read failed: \(String(describing: error), privacy: .public)")
        return nil
    }
}

private let widgetLog = Logger(subsystem: "app.habitdots.widget", category: "data")

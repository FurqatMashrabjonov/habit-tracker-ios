# HabitDots iOS — UI and platform plan (2026-12-03)

Research on Apple's HIG, WWDC25 sessions, Apple Design Awards, top habit apps and UI trends, checked against the code. Goal: an iOS app that feels native and "ideal" on iOS 26, and keeps the black-and-white identity.

## Status (2026-12-03)
- **#1 Widgets in Tinted / Clear: done.** Looks cut to Default, E-ink, Paper, all free; Dots option added.
- **#2 + #3 quick capture: built** (`AddInboxTask`, Control, App Shortcuts) — the button opens a text prompt that adds to the Inbox, not a habit check. Needs a device test, then a Settings hint.
- Next: #4 interactive snippet, #5 Live Activity, #6 signature checkbox, #7 tab minimize, #8 accessibility.

## The takeaway
A great iOS app does three things: fits the system (Liquid Glass, widgets, Siri, Action Button), has one signature interaction people remember, and works without opening the app. HabitDots has a strong base (black and white, widgets, Year in dots) but uses almost none of iOS 26's new surfaces: there are no App Shortcuts, Controls, Live Activities, and widgets don't handle the accented (tinted/clear) rendering mode beyond the check.

## Already done
- Liquid Glass on the control layer: round buttons, "+", tab pill (with a drag lens, 2026-12-03, local only), partial sheets, paywall close, undo snack, toast; soft scroll edges. Content (cards, lists, text fields) stays solid, as Apple advises.
- Layered Liquid Glass app icon (`AppIcon.icon`).
- Lock Screen widgets (Year in dots), haptics + done click, confetti, `contentTransition` in 9 places.

## Roadmap, by value

| # | What | Why | In code now | Effort |
|---|---|---|---|---|
| 1 | **Widgets in iOS 26 Clear / Tinted Home Screens** (accented rendering) | Many users switch the Home Screen to clear or tinted; the system then tints widgets white and drops backgrounds, so images, gradients and transparency can turn unreadable. Widgets are the main marketing tool. | `widgetAccentable` only on the check and done cells | 1 day — **before review** |
| 2 | **Control Center / Lock Screen / Action Button control: "Add to Inbox"** | Press the iPhone's button, type a task, it lands in the Inbox: a strong iOS-only "wow" for video content | built 2026-12-03 | 1 day |
| 3 | **App Shortcuts: Siri, Spotlight, Shortcuts, Back Tap** | "Hey Siri, mark Workout done"; Spotlight "Add task". Same App Intents layer as #2 | intents exist only for widgets | ½ day |
| 4 | **Interactive snippets (iOS 26)** | A "Today 2/4" card with check buttons in Siri/Spotlight, without opening the app | none | ½ day |
| 5 | **Live Activity: today on the Lock Screen** | Evening "2 of 4 left" with check buttons; a stronger Evening check-in | none | 1–2 days |
| 6 | **Signature checkbox** | (Not Boring) Habits won an Apple Design Award for its checkbox. Add rolling streak numbers (`numericText`), milestone moments | partly | ½ day |
| 7 | **Tab pill minimizes on scroll** | iOS 26 tab bars shrink while scrolling and give the space to content | none | 2–3 h |
| 8 | **Accessibility: Reduce Motion, Dynamic Type** | Matters for review and Design Awards | `reduceMotion` in 1 place | ½ day |
| 9 | Apple Watch app + complications | The natural device for a one-tap check | none | ~1 week, later |
| 10 | On-device AI (Foundation Models): weekly reflection from notes | Private, no server; new Pro value | none | later |

**Order:** #1 before App Store review. #2 + #3 + #4 together as 1.1 ("check a habit with the Action Button"), which doubles as launch video content. Then #5, #6, #7, #8.

## Widget plan (item 1, detailed)

### How iOS 26 renders widgets
- **Full color** (default Home Screen): our looks as designed.
- **Accented** (Home Screen set to Tinted or Clear): the container background is removed (glass or tint instead), and content is drawn in two groups — the *primary* group (white) and the *accented* group (the user's tint). Opacity survives, colours don't. Read `@Environment(\.widgetRenderingMode)`.
- **Vibrant** (Lock Screen accessory widgets): already used by Year in dots.

### Risks in our widgets (from the code)
- `WidgetPalette` uses fixed hex colours (Terminal black, Receipt, E-ink, Paper). In accented mode the background disappears and colours collapse to white/tint, so looks differ only by shape — fine — but anything that relies on a **colour difference** breaks:
  - The check tick is drawn in `tick` (= background colour) over a filled square: in accented mode both can become white → **tick invisible**.
  - Empty vs done dots rely on opacity (`.primary.opacity(...)`) → survives; done dots are accentable → good.
  - Partial (count) fill uses `.primary.opacity(0.35)` → survives.
  - Glass/Clear looks set their own translucent backgrounds and text colours; with the system glass on top they may double up.
  - Icon tiles (`IconTile`) and the "+" in the Inbox header use `tile`/`ink` fills → check legibility.
- Habit (small/medium, layouts wall/week/ring/streak/bars), Checklist (medium/large, rows regular/compact/dots), Inbox (medium/large, card/plain) → many combinations.

### Steps
1. **Matrix test on the iPhone** (local build): Home Screen → Edit → Customize → Default / Dark / Clear (light + dark) / Tinted. For each widget kind × family × key look (Paper, E-ink, Terminal, Receipt, Glass, Clear) take a screenshot. Note what breaks.
2. **Read the mode once** in each widget view (`widgetRenderingMode`) and pass an `accented` flag into `WidgetPalette.resolve`: in accented mode ignore the look's background and fixed colours, use `.primary` + opacity steps, and mark done states `.widgetAccentable()`.
3. **Fix the check:** in accented mode draw the done check as a filled accented square with a *knocked-out* tick (`.blendMode(.destinationOut)` or a mask) instead of a tick in the background colour.
4. **Accent the meaning, not the chrome:** done dots, the ring arc, the streak number and today's dot in the accented group; titles, counts and empty dots in the primary group.
5. **Glass/Clear looks:** when the system is already accented, drop our own translucent fill (no double glass).
6. **Images:** if any widget shows an image (icons), set `widgetAccentedRenderingMode(.accented)` so it tints cleanly.
7. **Re-test the matrix**, then a quick check of the widget gallery in the simulator (`-widgets <look>`).
8. Commit; no store upload until the user asks.

## Sources
- Apple: [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass.md) · [Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/liquid-glass.md) · [HIG Materials](https://developer.apple.com/design/human-interface-guidelines/materials.md) · [HIG Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars.md)
- WWDC25: [Get to know the new design system](https://developer.apple.com/videos/play/wwdc2025/323/) · [Build a SwiftUI app with the new design](https://developer.apple.com/videos/play/wwdc2025/284/) · [What's new in widgets](https://developer.apple.com/videos/play/wwdc2025/278) · [Get to know App Intents](https://developer.apple.com/videos/play/wwdc2025/244/) · [Design interactive snippets](https://developer.apple.com/videos/play/wwdc2025/281) · [Shortcuts and Spotlight with App Intents](https://developer.apple.com/videos/play/wwdc2025/275)
- [Optimizing your widget for accented rendering mode and Liquid Glass](https://developer.apple.com/documentation/widgetkit/optimizing-your-widget-for-accented-rendering-mode-and-liquid-glass.md) · [Forum: Liquid Glass widget backgrounds](https://developer.apple.com/forums/thread/797298) · [What's new in iOS 26](https://developer.apple.com/ios/whats-new)
- [Apple Design Awards 2025](https://www.apple.com/newsroom/2025/06/apple-unveils-winners-and-finalists-of-the-2025-apple-design-awards/) · [Behind the Design: (Not Boring) Habits](https://developer.apple.com/news/?id=9ab1g4r3) · [Behind the Design: Gentler Streak](https://developer.apple.com/news/?id=3m0ht22s)
- [Timing: habit tracker apps](https://timingapp.com/blog/habit-tracker-apps-iphone-mac.md) · [ToolFinder: habit trackers for iOS](https://toolfinder.co/best/habit-trackers-ios) · [Lyssna: app design trends](https://www.lyssna.com/en/blog/app-design-trends)

# Android → iOS parity plan (2026-11-28)

iOS last caught up with Android on **2026-10-20** (`90986d6` share card, `25de529` priority removed). Since then Android shipped 37 code commits (Play 1.0 → 1.2.2). This plan lists what iOS is missing, in the order to build it, with the Android source to read and how to check each piece.

Baseline checked on 2026-11-28: `main` at `e780406`, `xcodegen generate` + Debug build **succeeds**, runs on the iPhone 17 Pro simulator (iOS 26.2).

## 0. Already on iOS (no work)
| Android change | iOS state |
|---|---|
| Task priority removed (`8b1cc83`) | Done in `25de529`; the column stays in the schema for sync compatibility |
| Overdue in bold ink, not red (`0c0e5ba`) | `InboxView.swift:78` already bold ink |
| Share card "1 completion" (`14c8a5a`) | `90986d6` |
| Inbox widget one-off only, Show Inbox/Today, returning user without paywall, card style button, Appearance = theme only (10-19) | `055630f`, `a709284`, `f4bee41`, `4b27c7b` |
| RevenueCat Pro, original app icon | `da9c3e5`, `db049d2` |

## 1. Missing on iOS, by priority

### P1 — Inbox: Done history (Android `06e6952`)
- **What**: a collapsible "Done · N" section at the bottom of the Inbox, grouped Today / Yesterday / dates, newest first, 30 at a time with paging; the filled check reopens a task (`Tasks.reopen`). One-off tasks only.
- **Android to read**: `ui/today/TodayScreen.kt` (Done section), `data/TaskDao.kt` `observeDone(limit)`, `Tasks.reopen`.
- **iOS**: `HabitDots/InboxView.swift` (new section), HabitKit store: a `doneTasks(limit:)` observation (GRDB `ValueObservation`) and `reopen(task)`; reopen must also clear `completedAt` and sync the change.
- **Check**: complete 3 tasks today and 1 yesterday → two day groups; reopen one → back in its section; 40+ done tasks page in.
- **Size**: M (½–1 day).

### P1 — Settings: Rate, Feedback, in-app review (Android 1.2.0, in `903fb2d`)
- **What**: "Rate on Google Play" / feedback rows in Settings; ask for a review after 3+ days installed and 5+ active days (`util/AskReview.kt`).
- **iOS**: `SettingsSheet.swift` — "Rate on the App Store" (`https://apps.apple.com/app/id<ID>?action=write-review`, needs the App Store ID once the app exists), "Send feedback" (`mailto:` with app version + iOS version); `@Environment(\.requestReview)` with the same 3-day / 5-active-day rule stored in `Prefs`.
- **Check**: debug launch arg to fake the counters → the system review sheet shows once.
- **Size**: S (2–3 h). The App Store link waits for the App Store ID.

### P1 — Paywall rebuild (Android `2e1cdb9`, `0d05388`, `5996547`, `3924a01`, Lifetime first in 1.2.0)
- **What**: black carousel at the top (5 slides, 3 s, pauses while dragged, swipeable), every feature as a row with a small live picture that fades in on scroll, Free vs Pro table, Yearly/Lifetime switch and button pinned at the bottom, the button names plan + price ("Get Pro for life · $14.99"), **Lifetime first**, full screen without end bounce.
- **Differences for iOS**: the lock-screen slide can't promise a lock wallpaper (see P2) — use the lock screen widget or the "set as wallpaper" image instead. Fallback prices: `Paywall.swift:39` says `$19.99`; the launch price is $14.99 until ~2027-01-31.
- **Android to read**: `billing/Paywall.kt`.
- **iOS**: rewrite `HabitDots/Paywall.swift` (TabView `.page` carousel with a timer, `ScrollView` + `onScrollVisibilityChange` fades, pinned `safeAreaInset(edge: .bottom)`), keep `Store` and the gates untouched.
- **Check**: `-paywall` launch arg; Test Store (`Products.storekit`) purchase of both plans; dark/light; Dynamic Type XL.
- **Size**: L (1.5–2 days).

### P1 — Settings: Pro row and Pro badges (Android `2e1cdb9`, `7804ba5`)
- **What**: a dark "Get HabitDots Pro" card at the top while not Pro, a plain "HabitDots Pro · Lifetime" row once owned; a `ProBadge` (solid + sparkle while locked, outlined when owned) on Evening check-in, Sync and the lock-screen look editor.
- **iOS**: `SettingsSheet.swift:25` (Pro row exists, restyle), a shared `ProBadge` view; replace the `value: "Pro"` text on Evening check-in (`:45`).
- **Size**: S.

### P2 — Inbox widget: Plain style and options (Android `5c53a47`, `06e6952`, 1.2.1)
- **What**: Show → Plain: no card, open tasks in large type on the wallpaper, today's done ones struck through, a tap completes; options "Done today: Show struck through / Hide" and, for Plain, "Add button: Top / Bottom / Off".
- **iOS limits**: widgets can't scroll (Android 1.2.1's scrolling list has no iOS equivalent — keep fitting rows and a "+N more" line); a widget can't open a floating quick-add sheet, so the add button opens the app with `-add` / a deep link to the add sheet; text tone: widgets know light/dark via `colorScheme`, not the wallpaper, so offer Text → Auto/Dark/Light. Background removal needs `.containerBackground(.clear…)` + `containerBackgroundRemovable`; on iOS 26 also check how "Clear"/tinted home screen modes render it.
- **iOS**: `HabitDotsWidget/Intents.swift` `InboxConfig` (+ `style`, `doneToday`, `addButton`, `text` parameters), `Widgets.swift` Inbox view, snapshot needs today's done tasks (`Snapshot.swift`).
- **Check**: small/medium/large, light/dark wallpaper, tap a line completes and stays struck through, quick add deep link.
- **Size**: M–L (1–1.5 days).

### P2 — "Year in dots" on iOS (Android `9f37cfa` … `3dd81d3`, the biggest Android feature)
iOS apps **cannot set the lock wallpaper**. Three iOS-native ways to deliver the same idea, in order:
1. **Lock screen widgets** (`accessoryRectangular`: a year bar / mini dot grid + "293 / 365", `accessoryCircular`: ring of the year, `accessoryInline`: "2/3 today · 293/365"). Real lock-screen presence, updates with the app's timelines. Monochrome by design — matches the brand.
2. **"Save as wallpaper"**: the same renderer as Android (port `LockWallpaper.draw`: 8 looks, Light/Dark, layouts) drawn with SwiftUI `ImageRenderer` at screen size, saved to Photos (`PHPhotoLibrary` add-only permission) with a one-screen guide: Photos → Share → Use as Wallpaper.
3. **Shortcuts automation** (later): an App Intent "Make Year in dots wallpaper" that returns the image, used in a personal automation with "Set Wallpaper" daily. Document it; don't build UI for it first.
- **Android to read**: `util/LockWallpaper.kt` (Style, `year()`, `draw()`), `ui/settings/LockEditor.kt` (tabs Looks · Layout · Dots · Words · Colors).
- **iOS**: new `Shared/YearDots.swift` (model + SwiftUI drawing shared by app, widgets and the image), lock-screen widget kinds in `Widgets.swift`, a Settings → Lock screen page with preview + editor (tabs as on Android) and "Save image".
- **Pro**: Classic free, other looks Pro (`Style.effective(pro)` port + `LockStyleTest` equivalent).
- **Check**: lock-screen widget gallery on the simulator, saved image matches the in-app preview for all 8 looks, Pro fallback.
- **Size**: XL (3–4 days for 1+2; 3 is +½ day).

### P3 — Small Android fixes worth mirroring
| Android | iOS action |
|---|---|
| `daefafe` widgets catch up on app start (stale after restore) | Confirm `WidgetCenter.reloadAllTimelines()` after restore in `Backups.swift`; add it if missing |
| `ec2b5fa` card-style names for TalkBack | `accessibilityLabel` on the card-style picker items |
| `aee2deb` Dot matrix glow inside the gap | Compare `WidgetShapes.swift` glow radius with Android at the same size |
| 1.2.1 "refresh only the widgets that show the change" | Use `WidgetCenter.reloadTimelines(ofKind:)` per write instead of reloading all |
| 1.2.2 Inbox never drawn over a habits widget | Not applicable (separate widget kinds on iOS) |
| Widget settings in tabs (`5c53a47`) | Not applicable: iOS uses the system Edit Widget sheet; keep parameters grouped and ordered the same way |
| Widget opens growing out of the card, native checkbox animation (1.2.1) | Not applicable (iOS does both itself) |

## 2. Order of work
1. **Day 1**: P1 Inbox Done history · P1 Settings rate/feedback/review · P1 Pro row + badges.
2. **Days 2–3**: P1 Paywall rebuild (Lifetime first, $14.99 launch price).
3. **Days 4–5**: P2 Plain Inbox widget + options.
4. **Days 6–9**: P2 Year in dots: lock-screen widgets → Save as wallpaper → editor and looks.
5. **Day 10**: P3 fixes, full QA pass (`HabitDotsTests`, simulator on iPhone 17 Pro + iPhone SE size, dark mode, Dynamic Type), update `HANDOFF.md`.

Each step: its own commit (only when asked), `xcodegen generate`, build, run on the simulator, screenshots before/after.

## 3. Blockers outside the code
- **Apple Developer account** ($99/yr) — needed for TestFlight, App Store Connect products (Yearly $7.99 with 7-day trial, Lifetime $14.99 launch / $19.99), the App Store ID for "Rate", RevenueCat App Store key (.p8) and Server Notifications.
- **A real iPhone** (or 2–3 TestFlight testers): lock-screen widgets, haptics, widget timelines over a day, wallpaper flow — the simulator can't prove these.
- **Sync across platforms**: verify one Google account on Android + iOS gets one Pro (open item in HANDOFF).

## 4. Brand rules that apply to every step
Black, white and grey only (Delete red is the one exception); no Pro in onboarding; no Pro in promo videos; overdue in bold ink.

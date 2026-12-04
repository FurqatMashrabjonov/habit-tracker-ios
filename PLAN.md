# HabitDots iOS — UI and platform plan (2026-12-03)

Research on Apple's HIG, WWDC25 sessions, Apple Design Awards, top habit apps and UI trends, checked against the code. Goal: an iOS app that feels native and "ideal" on iOS 26, and keeps the black-and-white identity.

## Status (updated 2026-12-04)
- **#1 Widgets in Tinted / Clear: done.** Looks cut to Default, E-ink, Paper, all free; Dots option added.
- **#2 + #3 quick capture: built** (`AddInboxTask`, Control, App Shortcuts) — the button opens a text prompt that adds to the Inbox, not a habit check. Needs a device test, then a Settings hint.
- **#7 tab pill minimizes on scroll: done 2026-12-04** (Habits and Inbox; morphs to the current tab in a glass circle, back on scroll up, at the top or on tap). Not committed yet.
- 2026-12-04 also: Liquid Glass polish (Detail edit + menu in one capsule, flat calendar arrows, ✓ confirm buttons), iOS lock-screen wallpaper removed, quick capture moved into onboarding step 5 (theme-aware demo, Action Button or Back Tap by device).
- **QA backlog 1–11 fixed 2026-12-04** (onboarding "Tap the box" removed instead of fixed), plus from SyncTasks: pull-to-sync for sync users with a top "Syncing N changes… / Synced / Up to date" pill, Upcoming grouped by day, "New task" button on the empty Inbox, paywall trust line.
- 2026-12-04 later (not committed yet): paywall variant A (own wall hero, glass plan switch, "Support indie development" perk), one real-proportion `PhoneMockup` for onboarding + quick-capture demo, "Added to Inbox" snippet after quick capture, Google G icon on sign-in rows, Card style sheet replaced by a native View menu, Inbox widget "Show" option dropped, widgets share one row/control size and fill their height, Dots option hidden where nothing draws dots, tappable links in habit descriptions, Detail: Edit and More as separate 44 pt buttons, Notes moved up with a "Today" note card.
- Next: App Store submission (listing text, build 3, TestFlight, review), then prompt moments (rate / share / Pro), then #4 interactive snippet, #5 Live Activity, #6 signature checkbox, #8 accessibility.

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
| 12 | **Lock Screen widgets redesign (Year in dots)** | The user finds the current accessory widgets ugly (2026-12-04): kept out of the 1.0 store screenshots. Redesign the rectangular, circular and inline Year widgets for the next version, then add a Lock Screen screenshot | rectangular grid + "2/4 today · 338/365" in mono, ring, inline | ½–1 day, 1.1 |
| 11 | **Voice to Inbox, on device** | Todoist's Ramble does it in the cloud (Gemini 2.5 Flash Live via Vertex AI, needs internet). Ours fully local: `SpeechAnalyzer` (iOS 26) for speech to text, then Foundation Models with `@Generable` to split one ramble into tasks with title, date and time. No server, no cost, private. Apple Intelligence phones only (iPhone 15 Pro and later); others get plain dictation as one task. Entry: a mic in the add-task sheet and an "Add by voice" App Shortcut / Action Button | none | 1–2 days, after 1.0 |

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

## QA backlog (simulator run, 2026-12-04)
Found in a full pass (onboarding to settings, fake data, light and dark). To plan and fix; more items may be added.

**Bugs (before release)**
1. Inbox: after Undo the task returns to its group but stays checked and struck through. `TaskRow.completing` (`InboxView.swift`) is never reset.
2. Onboarding "Your own": opens even when 4 habits are picked; the typed habit is dropped silently.
3. Onboarding step 1 "Tap the box": with the deck fanned, the box's tap area is offset from where it's drawn; taps on the visible box toggle the deck instead.
4. Raising "Times a day" (1 → 3) turns past done days into 1/3: streak and total drop to 0.
5. "Drink water" template: description says "8 glasses through the day", but it's created as once a day; the onboarding widget mock shows "3/3".

**UI polish**
6. No ink accent colour: the date picker shows system blue; sheet ✓ buttons are plain glass, not ink.
7. Onboarding step 3: "Not yet, it's day one" stays after the box is checked.
8. Onboarding picks: at 4, the other chips still look enabled and nothing says why taps do nothing.
9. Repeat menu: "Monthly on the 4" should read "4th".
10. Habit wall: the current month's label (Dec) is missing at the right edge.
11. Evening check-in is a ✓ row, not a toggle; it doesn't read as tappable.
12. Slow in the debug simulator (sheets and keyboard 2–4 s, backup share ~5 s): check on the device.

**Not testable in the simulator:** home-screen widget taps, quick capture (tested on the iPhone), sync and sign-in, real purchases (test store shows $7.99 without a trial), notification delivery, midnight rollover.

## Prompt moments: rate, share, Pro (research 2026-12-04)
What exists: one system review request on an app open after 3+ days installed and 5+ active days (`AskReview`); the paywall after onboarding, at the 5th habit, and on Pro rows (check-in, sync); Share only from a habit's menu.

**Rules for all three:** at most one prompt per session; never on the first day, never right after an error, an undo or a delete; never two in a row (a share card and the review in the same session, or the paywall then the review); never while a check animation is playing; never cover the check itself.

**Rate the app** (Apple: ask after people have shown engagement, e.g. on completing a significant task; use the system prompt; iOS may not show it and limits how often it appears).
- Move the request from "app open" to the moment right after a positive check: the first 7-day streak on any habit (with the existing 5 active days as a floor).
- A second chance at the first 30-day streak if the first request showed nothing (the system cap decides).
- Keep "Rate on the App Store" in Settings for people who want to.

**Share your result** (competitors share milestone cards at 7 / 30 / 100 days; sharing with a small circle is the common pattern).
- Milestones: 7, 30, 100, 365-day streak, at the check, as a small dismissible card above the pill ("30 days. Share your wall?"), not a modal; it opens the existing share image.
- Perfect week (all habits done 7 days), the 1st of the month ("November in dots"), and year end ("2026 in dots", ties to the New Year campaign).
- The share image carries habitdots.app, so each share is an ad.

**Get Pro** (contextual paywalls fire when people reach a gated feature or a limit; RevenueCat).
- Keep: after onboarding, the 5th habit, check-in and sync rows.
- Add one soft, dismissible card (never a full paywall) at moments of value: after the first 14-day streak ("Keep this wall safe on every phone: Sync"), and when someone exports a backup (sync as the easier way).
- Never interrupt a check with the paywall; the full paywall stays for limits and Pro rows.

**Order to build:** review moment at the 7-day streak (small change in `AskReview` + the check path) → milestone share card → monthly / year-end share → soft Pro cards.

Sources: [Apple HIG: Ratings and reviews](https://developer.apple.com/design/human-interface-guidelines/ratings-and-reviews.md) · [StoreKit: Requesting App Store reviews](https://developer.apple.com/documentation/storekit/requesting-app-store-reviews.md) · [RevenueCat: contextual paywall targeting](https://www.revenuecat.com/blog/growth/contextual-paywall-targeting) · [RevenueCat: guide to paywalls](https://www.revenuecat.com/blog/growth/guide-to-mobile-paywalls-subscription-apps) · [RevenueCat: State of Subscription Apps 2025](https://revenuecat.com/state-of-subscription-apps-2025) · [Aura habit tracker (milestone cards)](https://apps.apple.com/us/app/id6758523144) · [HabitBase (circle sharing)](https://apps.apple.com/app/id6761305108)

## Inspiration: SyncTasks (2026-12-04)
[SyncTasks](https://apps.apple.com/us/app/synctasks/id6575384261): minimalist to-do, two-way Notion + Apple Reminders sync, 4.6★ (361), Pro $9.99 one-time (also $12.99/yr, $3.99/mo, $34.99 lifetime). Screens in `photos from synctasks/`.

**Take**
- Apple Reminders two-way sync for the Inbox (EventKit): people already keep tasks there; strong 1.1 / Pro feature.
- Top status pill: "Added to Inbox", "Syncing 3 items…" (we show no sync state). Ours (undo snack, toast) sits at the bottom above the tab pill: keep undo there (thumb reach), put passive status (syncing, synced, added) at the top under the Dynamic Island.
- **Pull to refresh = sync now.** They sync with a pull-down spinner. We have `Sync.manual()` (10 s cooldown) but nothing calls it: add `.refreshable` to the Habits and Inbox lists when signed in to sync. Today our sync runs only 5 s after a change, when the app comes to the foreground, and from reminders; not on a timer, so another phone's changes arrive only on the next foreground. Decision: only signed-in sync users get the pull-down (spinner + sync); free users get no refresh control and no paywall from the gesture (a soft once-a-week "Sync · Pro" hint can come later if wanted).
- Upcoming grouped by day with the weekday ("Dec 4 · Today · Friday").
- Today's date in the header / a tab icon that shows the day number.
- Empty states with a button ("Create new task"), not only "Tap +".
- Settings: Pro card shows the trial countdown ("6 days left in trial"); "What's New" page; "Follow us" (Threads).
- Paywall bullets "Complete privacy: no ads, no tracking" and "Support indie development".
- A Pro membership card after purchase (theirs: random gradient; ours could be the owner's own dot wall in black and white), shareable.
- Later: "Claim free membership" style referral (offer codes), bulk select in the Inbox.

**Skip**
- Notion / multiple workspaces, folders and many lists, tab bar customization, monthly plan, the floating "+" button, text wallpapers (we just removed ours; widgets cover it).

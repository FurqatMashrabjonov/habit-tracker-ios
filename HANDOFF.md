# HabitDots handoff — updated 2026-12-07

Where both apps stand, what was decided, and what comes next. Same file in both repos.

## Read first: state on 2026-12-07 (marketing day, no app code changed)

**iOS 1.0 is still "Waiting for Review"** (checked in App Store Connect on 12-07: submitted Dec 5 22:46 after the 2.1 reply, all 4 items waiting, no new message). Release type is manual: after approval the user presses Release. The launch plan agreed today is below.

### Important for working from another Mac
- **`~/apps/habit/social/` is NOT a git repo** and lives only on the office Mac: all carousel scripts, desk specs, renders, `TODO.md`, the Blender scenes. The rendered TikTok carousels are also on R2 (`https://pub-7ff1bc42e57c4e6395feafbf09ee6447.r2.dev/carousel/desk-dayNN/01.jpg … 06.jpg`, 4:5, 2160×2700).
- **Postiz runs in Docker on the office Mac.** The daily Telegram sends (19:00 Tashkent) only go out while that Mac is on and online. If it's off, posts fail (state ERROR) and must be re-sent.
- Arcads MCP is authorised on the office Mac's Claude Code (plugin "Arcads AI"); on another Mac run `/plugin`, install Arcads AI, then authorise.

### Done 2026-12-07
- **Threads stats** (Insights, 30 days to Dec 6): 10.3K views (+181%), 7.2K viewers, 99.9% non-followers, +7 followers, only 2 Play-link clicks from the profile. Best: "finally, someone paid for my app 🥹 … $30" 1.1K views/33 likes/19 replies; "6 widgets" carousel 703; real home-screen photo + "what about yours?" 603; "5 apps that got me through my studies" 348. Weak: "Day N/365" posts and most "5 apps" lists. Viewers: India 17%, US 8%, Indonesia, Malaysia, Philippines; 25–34; best time Tue–Thu 17:00–20:00 Tashkent. Lesson: personal milestone text posts and real photos win; carousels into the Android community drive installs.
- **Threads posts:** the Dec 2 "6 widgets" carousel re-posted with #BuildInPublic (lands in the "Build in Public" topic, same as other indie devs); Dec 4 lock-screen carousel re-sent after an ERROR. Queued Threads text posts deleted: **the user writes Threads text posts by hand; Postiz only sends carousels.**
- **TikTok app-list carousels (new):** style chosen after several rounds: cover = warm night desk photo (`~/apps/habit/back.png`, kept out of git) with an Inter Tight title and the 5 app icons in a glass bar; app slides = blurred photo, glass name pill (roomy padding), three screenshots fanned like cards, glass caption in lowercase casual tone. **4:5 only**: a 9:16 version broke on TikTok (search bar, "1/6" counter, buttons and dots covered the text). Code: `social/render_desk.py` (renderer), `social/make_desk.py` (turns the 30 Threads lists `posts/dayNN.json` into `desk/dayNN.json`; day03 has hand-written captions), `social/desk_variants.py` (style samples). HabitDots slides use the clean iPhone captures in `AppStore/shots/raw2/`.
- **Postiz → Telegram "HabitDots poster":** the 30 carousels go out daily at 14:00 UTC (19:00 Tashkent), Dec 7 – Jan 5, each with a ready TikTok caption. **The user posts them to TikTok by hand.** Day 3 (study) was also sent immediately and posted to TikTok as the first test.
- **AI UGC test (Arcads):** actor Cassidy (student look) + the user's screen recording composited with ffmpeg (`compose.sh` in the scratchpad, not kept). Verdict: looked obviously AI (stiff gestures, flat TTS voice); 800 of the 1000 trial credits gone for one 13 s clip. Ideas noted: Seedance/OmniHuman + better voice, or open models (Chatterbox TTS + InfiniteTalk / Wan 2.2 S2V on RunPod/fal.ai, ~$0.25–1 per clip). Copying other people's videos with face swap was declined; copy formats/hooks only.
- **Research write-ups** (in chat): TikTok posting frequency (Buffer: per-post views barely change from 1/day to 3/day, total reach scales with volume; plan 1 carousel/day, add a second format later); Spark Ads explained; competitor eusebiu.ba (Loggd, GitHub-style life tracker: real iPhone photos, short personal posts, TikTok took off when he posted in his own language); the iGaming organic-growth Notion course (a UGC agency lead magnet; useful bits: measure real users not views, clipping networks paid per qualified view).
- **Widget research artifact:** https://claude.ai/artifact/5qG7tRhSnJw9hFd9ss3nxG ("Widget tadqiqoti", private to the user). 4 research agents: 19 apps, 18 Dribbble/Behance concepts, 15 data-viz/physical inspirations, user opinions, 12 widget concepts. Top ideas: (1) check-off from the dot wall widget, never regress it; (2) multi-habit heatmap widget with a check per row; (3) instant widget refresh; (4) done vs not done by shape (solid dot vs hollow ring) for Tinted/Clear; (5) pinned dates + "days left" on Year in dots; (6) dot-matrix digits; (7) one accent dot for today; (8) month recap widget/share card; (9) rest/skip day; (10) hide habit names. Closest competitor: "Dots: Habit Tracker Widget" (same slogan idea, but colourful). The 365-dot year niche is crowded since early 2026.
- **`social/TODO.md`:** Blender widget videos. No more phone-on-white: a desk scene in Blender (same mood as back.png) with the phone showing real widgets, dolly into the screen, widgets lifting out as glass cards; compare against a real iPhone-on-desk video.

### Signal and decision (12-07 evening)
- The Threads carousel "4 habits, 4 widget styles, one Android home screen" (#Android, Play link in the reply) went out at 11:00 UTC. At 12:05 UTC a new user from India opened the app and started a Pro Yearly trial at 12:06 (RevenueCat; no media source recorded, so it's timing, not proof). The earlier India lifetime purchase followed a widget carousel the same way.
- **Decision: Threads = carousels that show off the widgets and the app's beautiful UI** (real captures, widget-first). TikTok keeps the app-list desk carousels. Next: build a new series of widget/UI carousels for Threads (reuse `social/threads/widget_series.py` style B, phone + floating cards, studio grey).
- To see sources next time: check Play Console → Store listing acquisition (Threads links carry `utm_source=threads`, data lags 1–2 days); add `referrer=utm_source%3Dtiktok` to the TikTok bio link; consider the Play Install Referrer API → RevenueCat media source/campaign in Android 1.2.5.

### Next
1. App Review result → Release; launch plan: Featuring nomination (ASC → Featuring → Nominations), New Year In-App Event (submit by Dec 18), 1.0.1 ASO metadata, App Store badge on habitdots.app, bios with both stores, a personal "iOS approved" Threads post, Action Button video, Product Hunt launch in 1–2 weeks, optional Apple Search Ads test ($3–5/day).
2. Pick widget ideas from the research artifact and prototype them (start with check-off on the dot wall and the multi-habit heatmap).
3. Check Play Console day-3 retention (a commenter asked; good build-in-public post).
4. TikTok: track the first carousels (views, saves, comments) after 24 h; consider one video in Uzbek/Russian (eusebiu.ba's lesson).
5. Blender/real desk video test (`social/TODO.md`).

## Earlier: state on 2026-12-05 — iOS 1.0 SUBMITTED FOR REVIEW

**iOS 1.0 (build 4) + `pro_yearly` + subscription group "HabitDots Pro" + `pro_lifetime` were submitted for App Review on 2026-12-05 ~13:00 (Tashkent).** Status: Waiting for Review (up to ~48 h, email when done). Release type is **manual**: after approval nothing goes live until the user presses "Release This Version" in App Store Connect.

### Done 2026-12-05
- **Screenshots** (`AppStore/shots/compose2.py`, `raw2/`, `out2/01–06.png`): real simulator captures (iPhone 17 Pro Max sim F181C5EF, `-demo`), home screens with large icons (no widget names), grey-white Color wallpaper #E6E7E7, no other apps, framed in Apple's iPhone 17 Pro Max bezel (Silver). Headlines: Every day is a dot / Check it off from your Home Screen / Your tasks, in plain words / Every habit, its whole story / Habits and tasks, one app / Easy on the eyes, day and night. The bezel (`AppStore/bezel/`, Apple Design Resources) is gitignored: iOS mock-ups only, never Android/Play, never redistribute.
- App Store Connect only has the 6.3" slot, so `out2-6.3/` (1206×2622, sips resize) is what's uploaded; Apple scales to other iPhones.
- **listing.md + App Store Connect**: description (widget looks free, Plain inbox, quick capture; Pro = unlimited habits, sync, evening check-in), review notes (sandbox Yearly → Sign in with Apple; quick capture; account deletion), review contact (Furkatbek Mashrabjonov, +998 99 484 35 07, hello@habitdots.app) — the notes and contact were empty before.
- **Pricing**: app Free ($0). **Availability**: 174 regions, China mainland excluded (ICP / security assessment). **Regulated medical device**: declared No (App Compliance).
- `pro_lifetime` had no localization: added "HabitDots Pro Lifetime" / "Unlimited habits, sync and check-in. Pay once."
- **Builds**: this Mac's Xcode now has the Apple ID (team 2M589S86TD, cert "Apple Development: Furkatbek Mashrabjonov"); `build/release/ExportOptions.plist` (app-store-connect, upload, teamID 2M589S86TD). Build 3 uploaded, then **build 4 = iPhone only**: XcodeGen defaulted the targets to `TARGETED_DEVICE_FAMILY 1,2` (the project-level "1" was overridden), so App Store Connect asked for 13" iPad screenshots; `project.yml` now sets `"1"` on the app and widget targets. Build 4 is attached to 1.0.
- `Intents.swift`: `When(\ChecklistConfig.$rows, ...)` (newer Xcode couldn't infer the key path root).
- TestFlight: the user tested a purchase on the iPhone after signing out of sync (the Google account carries the real Play lifetime purchase through RevenueCat, so signed in it's already Pro). TestFlight purchases are sandbox: no money moves.
- Upload warnings to remember: Xcode 27 / iOS 27 SDK required from April 2027; Firebase binary frameworks (Firestore, grpc, absl, openssl_grpc) upload without dSYMs (only affects symbolication of crashes inside them).

### Next
1. Wait for App Review. If rejected: read the reason in App Store Connect › App Review, fix, bump build, re-submit.
2. When approved: the user presses **Release This Version** (manual release).
3. DSA (EU trader) still open: Apple Developer Support case **103031180931**; EU storefronts need it.
4. China mainland: excluded on purpose (Security Assessment + AIGC declarations would be needed).
5. Unfinished from the stash `stash@{0}`: Linkify's bare-domain fallback (`habitdots.app/water` without https isn't tappable; upstream `DetailView.linked()` uses NSDataDetector only). Port it, then drop the stash with the user's OK.

## Read first: state on 2026-12-04 (evening)

**Goal unchanged: submit iOS 1.0 by Dec 15–17.** Coding for 1.0 is done; what is left is store work (screenshots, listing, build 3, TestFlight, review). All of the below is committed and pushed in this commit; installed on the iPhone except the last widget row tweak.

### Done 2026-12-04 (iOS)
- **Paywall variant A**: the user's own longest streak wall as the hero ("Keep every dot."), perks as rows (unlimited habits, sync, evening check-in, support indie development), Free vs Pro table, glass Lifetime/Yearly switch with a sliding lens, "No ads, no tracking." Light/dark, no black slab.
- **PhoneMockup.swift**: one iPhone drawn to real 16 Pro Max proportions (band 0.7 %, bezel 2 %, screen radius 14.1 %, island 28.6 × 8.4 %). Used by onboarding (widgets inside a phone) and the quick-capture demo.
- **Quick capture**: "Added to Inbox" snippet card after `AddInboxTask` (lock screen too).
- **Google G icon** on the Google sign-in rows (Settings, onboarding "Returning").
- **Card style**: the sheet is gone; the header button is a native iOS menu (Dot wall / Last 7 days / Name only, ✓ on the one in use, icon shows the current style).
- **Widgets**: Inbox "Show" (Inbox/Today) option removed (quick adds are dated today, so both looked the same); Plain Inbox fills its height (lines from GeometryReader, 32 pt each); Checklist + Inbox List share `WidgetRow` (row 26, spacing 4, header 26, control 26) and show as many rows as fit; Checklist's "+N more" moved into the header (no empty gap); done tasks in Inbox List line up with titles; Dots option hidden where nothing draws dots (`parameterSummary`).
- **Habit detail**: Edit and More are two separate 44 pt glass buttons (were cramped in one capsule); Notes moved up under the stats with a big "Today" note card; links in the description are tappable (`NSDataDetector`).
- **Demo data** (`-demo`) richer for screenshots: 8 open + 2 done tasks, today half done. **WidgetGallery** takes `-galleryBG RRGGBB` (flat background to cut widgets out).
- **PLAN.md**: #11 Voice to Inbox on device (SpeechAnalyzer + Foundation Models; Todoist Ramble is cloud Gemini), #12 Lock Screen widgets redesign (user finds them ugly; keep them out of 1.0 screenshots).

### In progress: App Store screenshots (`AppStore/shots/`)
- `compose.py` builds 1320×2868 PNGs (6.9"): white ground, one bold headline (system font), the app inside a phone drawn to PhoneMockup proportions, clean 9:41 status bar. `raw/` = simulator captures, `cut/` = widgets cut from the gallery, `out/01–06.png` = current draft.
- Rules from the user: **no Pro / Free / prices / money** in screenshots; **no Lock Screen widgets**; style like SyncTasks (minimal, black and white); must look **real**.
- Feedback on the draft: shots 1, 4, 5, 6 (Today, Detail, Inbox, Dark) OK. Shots 2–3 (home screen) **rejected**: the grey fake wallpaper was ugly. New approach, half done: use the **real simulator Home Screen** with real HabitDots widgets and a **lighter wallpaper**.
  - Done in the simulator (iPhone 18 Pro Max, 2819EC50…): Maps + Calendar widgets removed; added HabitDots Checklist (medium), Habit (medium, Drink water), Habit (small, Drink water). Apps Calendar/Photos/Maps/News and the dock (Safari, Messages) are still on page 1: remove them or push them off with more widgets.
  - Wallpaper: `AppStore/shots/wallpaper-light.png` (soft near-white waves) was added to the simulator's Photos (`simctl addmedia`). Was in Edit Wallpaper → Photo when the session ended (screen went black: the photo picker was loading). Finish: pick the image, set as wallpaper pair, Done.
  - Then: set one small widget to the Streak layout (long press → Edit Widget), add a **large Plain Inbox** for the "Plain words" shot (user wants Plain bigger), take `simctl io screenshot`, and frame the real captures in `compose.py` instead of the composed `home()` screens.
  - Simulator taps lag: tap, wait 2–3 s, then screenshot. Long press works with duration 1.5.
- Quick capture shot: no real capture yet (system prompt can't be driven in the simulator); ask the user for an iPhone screenshot if wanted.

### Next, in order
1. Finish screenshots 2–3 as above, re-render, show the user.
2. `AppStore/listing.md`: drop "Home Screen widget looks" from Pro, add quick capture (free), review notes: sync sign-in with Apple or Google.
3. Build number 2 → 3 (`project.yml`), Release build check, archive + upload **only when the user says so**, TestFlight check by the user, Add for Review (1.0 + `pro_yearly` + `pro_lifetime`), upload the new screenshots.

## Read first: state on 2026-12-03

**Top priority: the iOS app, following `PLAN.md` in the iOS repo** (roadmap ordered by value; read it before starting anything). Shipping iOS 1.0 to the App Store stays the goal (submit by **Dec 15–17**).

### Done on 2026-12-03 (iOS, pushed, tested by the user on the iPhone unless noted)
- **Business**: Paid Apps Agreement, bank and tax are **Active**. RevenueCat In-app purchase key **valid** (Issuer ID was the missing field).
- **Liquid Glass audit** + fixes (glass on controls only: toast, snack bar, sheets, paywall close); **tab pill liquid lens** (drag the selection like system tab bars, iOS 26).
- **Widgets in Tinted / Clear Home Screens** (iOS 18/26 accented rendering): every widget reads `widgetRenderingMode`; in accented mode the look drops its colours to white + opacity steps; the done check's tick is cut out of the squircle (was invisible). Debug gallery: `-widgets <look> -accented`.
- **Widget looks cut to three, all free**: Default (light/dark), E-ink, Paper (new: warm paper + grain, `Shared/Icons.xcassets/Grain`). Removed Terminal, Dot matrix, Outline, Receipt, Clear, Glass (Editorial was tried and removed). Paper keeps Receipt's stored raw value `receipt`; removed looks fall back to Default. Text colour simply follows light/dark (the "Dark text" setting is gone). Paywall: "Home screen looks" feature and its Free/Pro row removed. **Pro is now: unlimited habits, evening check-in, sync.** Android still has the old looks (not changed; iOS only by the user's decision).
- **Dots option** on Habit and Checklist widgets (Auto / Square / Round / Pixel), like Android.
- **Plain Inbox widget**: words start at the top (the "+" sits beside the first line); a tapped task is struck through in place, then drops to the done lines 0.5 s later (two-entry timeline, `inboxSettling` in `Shared.defaults`); a struck line is a button that reopens the task (fixes taps on done lines hitting the line above).
- **Quick capture "Add to Inbox"** (free) — *built, not yet tested on the device*: `AddInboxTask` App Intent (asks "What to add?" in the system prompt, no app launch, `authenticationPolicy = .alwaysAllowed` for the lock screen), `HabitDotsShortcuts` (Siri / Spotlight / Shortcuts / Back Tap / Action Button "Shortcut"), `AddInboxControl` (Control Center, lock screen, Action Button "Controls").
- `PLAN.md` written (iOS 26 / HIG / trends research, prioritized roadmap, widget plan).

### Next, in order
1. **Test quick capture** on the iPhone: Action Button (Controls → HabitDots "Add to Inbox", else Shortcut), Back Tap, locked phone, Siri. Then add a short "Put it on your Action Button" hint in Settings. Later: dates from text ("tomorrow …").
2. **TestFlight check** (sandbox purchase of both plans, Sign in with Apple, widgets) — upload a new build **only when the user asks** (never upload unasked).
3. **Add for Review**: version 1.0 + `pro_yearly` + `pro_lifetime`. Update the listing/screenshots text: Pro no longer includes widget looks.
4. PLAN.md next items: interactive snippet (Today 2/4), Live Activity, signature checkbox (`numericText`), tab bar minimize on scroll, accessibility (Reduce Motion, Dynamic Type).
5. App Store screenshots from templates (Figma), black/white.
6. Android: decide whether to mirror the iOS look cut and free looks; release 1.2.5 after testing on the S22.
7. DSA support case 103031180931; customer reply after Android 1.2.4 is live.

## Earlier: state on 2026-12-02 (iOS launch in progress)

**Priority now: ship iOS to the App Store.** Target: submit for review by **Dec 15–17** (Apple review is slow Dec 18–25).

### Apple account and App Store Connect
- Apple Developer Program paid 2026-12-02. **Individual**, team **Furkatbek Mashrabjonov**, Team ID **`2M589S86TD`**, renews 2027-12-03. The user's Apple ID is also in an unrelated company team ("FINQ…"); always switch to the personal team on developer.apple.com / App Store Connect.
- `project.yml` has `DEVELOPMENT_TEAM: 2M589S86TD`. Xcode is signed in; device builds: `xcodebuild … -destination 'id=00008140-000045581A33001C' -allowProvisioningUpdates -allowProvisioningDeviceRegistration -derivedDataPath build/device build`, then `xcrun devicectl device install app --device 00008140-000045581A33001C build/device/Build/Products/Debug-iphoneos/HabitDots.app`. Test phone: **iPhone 16 Pro Max** (iOS 27.2.1), registered, Developer Mode on.
- App Store Connect app: **"HabitDots: Habit Tracker"**, Apple ID **6841895205**, bundle `app.habitdots`, SKU `habitdots-ios`, primary English (U.S.). Subtitle "Every day is a dot". Category Productivity / Health & Fitness. Age 4+. Content rights: none. Release type: **manual**.
- Version 1.0 page filled from `AppStore/listing.md` (description updated: Apple+Google sync, Year in dots, Inbox order, Pro = unlimited habits / sync / widget looks / evening check-in), keywords, promo text, support+marketing URL `https://habitdots.app`, copyright, review contact (hello@habitdots.app), review notes, **7 screenshots** (the October raw captures resized to 6.3", 1206×2622) and **Build 1** attached.
- App Privacy **published**: Email, Other User Content, User ID, Purchase History (linked, App Functionality); Crash Data (not linked). No tracking. Privacy URL `https://habitdots.app/privacy`.
- TestFlight: build 1 (1.0) uploaded 2026-12-02 (`xcodebuild archive` + `-exportArchive` with `build/release/ExportOptions.plist`, destination upload). Internal group **"Team"** with the account holder invited.
- **In-app purchases** (both have paywall review screenshot):
  - Subscription group "HabitDots Pro" → **`pro_yearly`** 1 year, **$9.99**, 7-day free trial (intro offer, no end date), 174 regions (China mainland excluded).
  - Non-consumable **`pro_lifetime`** **$19.99** (launch price; plan $24.99 later), 174 regions.
  - iOS prices are intentionally higher than Play ($7.99 / $14.99→$19.99); user chose $9.99 / $19.99 on 2026-12-02. Regional prices are Apple's auto-equalization; Play-style PPP prices not done yet.
- **Business**: Paid Apps Agreement accepted (status *Pending User Info* until bank + tax clear). Bank Uzum USD ••9001 (SWIFT UZUMUZ22) *processing*. W-8BEN submitted (no treaty claimed). Small Business Program application submitted.
- **DSA (EU trader)**: NOT done. Phone verification of +998 99 484 35 07 failed. Apple Developer Support case **103031180931** asks for manual verification. Without it the app ships everywhere except the EU.

### Blocking before "Add for Review"
1. Paid Apps Agreement **Active** (wait for bank/tax).
2. RevenueCat → HabitDots iOS → **In-app purchase key**: upload `SubscriptionKey_399BDL34HU.p8` (user has the file), Key ID `399BDL34HU`, Issuer ID `c23067b7-1897-479b-900d-7a100bffa6fa`. Save was rejected ("Credentials need attention") while the agreement is pending; retry after it's Active. RevenueCat iOS products show "Could not check" until then.
3. TestFlight check on the iPhone: sandbox purchase (both plans), Sign in with Apple, widgets.
4. Then Add for Review: version 1.0 + `pro_yearly` + `pro_lifetime` together.

### Sign in with Apple (done 2026-12-02)
- App Review 4.8: Google sign-in for sync requires Apple sign-in too. `HabitDots/Sync.swift` `AppleSignIn` (nonce + ASAuthorizationController → `OAuthProvider.appleCredential`), Apple's own button (`AppleSignInButton` in `SettingsSheet.swift`) on Settings › Sync and onboarding "Welcome back". Delete account re-auths with Apple and calls `revokeToken`.
- Firebase `habitdots-app` (owner account `furqatmashrabjonov200@gmail.com`, not the Chrome default account): Apple provider **enabled**; OAuth code flow set (Services ID `app.habitdots`, team `2M589S86TD`, Sign in with Apple key). Entitlement `com.apple.developer.applesignin` in `project.yml`.

### Shipped/changed this session
- **Android 1.2.4** (versionCode 10) **sent for Google review** 2026-12-02: Inbox order menu (funnel button: Overdue first / Today first), app + both task widgets. 1.2.3 is live. Play payout: $23.48 for November, paid ~Dec 15 to Uzum ••9001.
- **Feedback email** is `hello@habitdots.app` (Cloudflare Email Routing → Gmail) on both apps; privacy/terms links moved to `https://habitdots.app/…` (the old web.app URLs redirect there).
- **Done click**: 10 ms click (Kenney Interface Sounds, CC0; `res/raw/done_tick.ogg`, iOS `HabitDots/done_tick.wav`) with the done haptic. iOS: `Haptics.done()` plays it (ambient session, silent switch respected). iOS widgets can't play sound or haptics (Apple limit). A "drop/burst" animation in iOS widgets was prototyped and rejected by the user.
- **iOS habit check** on cards is 40pt (picked live on device).
- **iOS parity with Android**: Inbox order menu (shared with the Inbox widget through `Shared.defaults` key `inboxTodayFirst`), feedback email, domain.
- **Paywall after onboarding** (both platforms): a new user (picked habits) sees the paywall once ~0.6 s after onboarding ends; never inside onboarding, never for sign-in/backup restores or Pro owners. Debug rows: iOS Settings "Show paywall (debug)", "Replay onboarding (debug)"; Android "Replay onboarding (debug)".
- Note: a synced Google account carries the real Play purchase into iOS through RevenueCat, so the owner sees "HabitDots Pro · Lifetime" (the row is intentionally inert). Use "Show paywall (debug)" or sign out of sync to test as free.

### Android: uncommitted work pushed in the 2026-12-02 handoff commit, NOT yet tested on a device
- Widget/notification checks now use the same click + snap as in-app (`Celebrate.play` → `tick` + `snap`; MediaPlayer fallback when the SoundPool isn't decoded yet); old `done.wav` chime removed.
- Paywall after onboarding, Replay onboarding debug row, habitdots.app links.
- Next Android release **1.2.5** after testing on the S22 (`app.habitdots.preview`). The user also wanted to consider a 40dp habit check on Android to match iOS (not done).

### Next (user's plan)
- More app work before/after launch, then **ideal App Store screenshots from templates** (Figma, black/white, big captions). Proposed slides: Every day is a dot / Check it off from your Home Screen / Your whole year on your Lock Screen / Watch the wall fill in / Small tasks next to your habits / Make your Home Screen yours / iPhone and Android, in sync. Capture fresh 1320×2868 raws from the simulator with `-demo`.
- iOS-native extras for 1.1: App Intents → Action Button, Back Tap (via Shortcuts), Siri, Control Center/Lock Screen controls.
- Customer who bought lifetime asked for Today-first order (shipped in Android 1.2.4) and a star-shaped check (declined, breaks minimalism). Reply email drafted in chat; send after 1.2.4 is live.

## Repos and environment

| | Android | iOS |
|---|---|---|
| Repo | `github.com/FurqatMashrabjonov/habit-tracker` | `github.com/FurqatMashrabjonov/habit-tracker-ios` |
| Local path | `~/apps/habit-tracker` (this Mac) | `~/apps/habit-tracker-ios` (this Mac) |
| Stack | Kotlin, Compose, Room v8 | SwiftUI, GRDB (same schema), XcodeGen (`project.yml`) |
| Build | `./gradlew :app:installDebug` | `xcodegen generate` then `xcodebuild -project HabitDots.xcodeproj -scheme HabitDots -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build` |
| Tests | `./gradlew :app:testDebugUnitTest` | `cd Packages/HabitKit && swift test` |

- **Firebase project** `habitdots-app`: Auth (Google; Apple on iOS since 2026-12-02), Firestore `users/{uid}/habits`, `months`; Crashlytics (crash logs only, release builds). No Analytics.
- **Gitignored secrets**: `app/google-services.json` (Android) and `HabitDots/GoogleService-Info.plist` (iOS). Both are present on this machine. The Android upload keystore is in `~/.config/habitdots/`.
- **iOS signing**: `DEVELOPMENT_TEAM: 2M589S86TD` (Apple Developer Program, individual, since 2026-12-02).
- **Debug hooks**: iOS launch args `-demo`, `-paywall`, `-pretendPro YES|NO`, `-open <id>`, `-restore <path>`, `-settings`, `-inbox`, `-add`, `-onb <step>`. Android debug: Settings → "Pretend Pro".
- **Installing a debug build beside the Play build** (Android): an init script that sets `applicationIdSuffix = '.preview'` on the debug build type gives `app.habitdots.preview` (its Firebase client exists in `google-services.json`). With `Pretend Pro` on and an account signed in, that build syncs to the real account: keep Pro off, or sign out, when loading test data.
- Shared Room/GRDB schema: `tracker`, `entry` (value −1 = rest day), `task` (priority 1–4, 4 = none), `note`, `tombstone`, `trash`; `PRAGMA user_version = 8`. Backups restore across platforms (verified both ways, again on 2026-10-19).

## Pro and pricing (decided 2026-10-19, in the code)

- **Free**: tracking, every widget (all three kinds, every layout and row style, the Paper/Night look), every card style in the app, reminders, notes, Inbox, backup/restore/CSV, share cards — with up to **4 habits**. Never gate the user's own data.
- **Pro** (four paywall tiles): **unlimited habits**, **evening check-in**, **home screen looks**, **sync**. Decided 2026-10-19 after the widget research: widgets stay free and fully working, their *looks* are Pro. Strictly black, white and grey: looks differ by type, dot shape, frame, texture and composition, never colour.
  - *Home screen looks*: widget looks Clear, Glass, Terminal, Dot matrix, E-ink, Outline, Receipt; dot shapes Round and Pixel. Android: `Look.pro`, `palette()` falls back to Paper/Night without Pro, Save in widget settings opens the paywall (`WidgetSettingsActivity`); dots get an ink (`DotInk`: outline rings, LED glow) and the card a border/receipt header (`WidgetStyle.kt`). iOS: `WidgetLook.pro`, `WidgetPalette.resolve` falls back when `Shared.pro` is false (the app writes that file in `Store.publish`); `InkedCells`, `WidgetBars` in HabitDesign; bundled fonts DotGothic16 (2 MB, full CJK set, could be subset) and VT323 in `Shared/Fonts`. ponytail: Glance text can't use a bundled font, so on Android Dot matrix and Receipt keep system fonts and the dots carry the look.
  - New free layouts: Streak now a big number over the last 14 days; Bars (one bar per week) on the single-habit widget.
  - Wave 2 (not built): Pixel, Typewriter, Negative, Serif looks; backlog Graph, Frame, Hatched, Ledger. Research and gallery: https://claude.ai/artifact/MCjMPA4E4oM6nPTAb5s1VG · https://claude.ai/artifact/LYrtVRCpmt1nTtsQbkdRf1 · shortlist and plan https://claude.ai/artifact/B8YGuDSx1cdmXYhRxyc9XA
  - *Evening check-in*: one notification at a chosen time (21:00 by default), only when some of today's habits are still open; nothing on days everything is done. Android decides at fire time (`task/EveningNudge.kt`). iOS schedules the next three evenings with the reminders and rebuilds them on every change; a check from a widget or a notification's Done redoes tonight's (`Shared/Nudge.swift`, `ReminderPlan.nudges`).
  - *App icon*: no longer a Pro choice (removed 2026-10-19); the artwork is the original one (tiles at x 45.75/51.25/56.75/62.25, tilted −12°). A centred version and a bigger iOS crop were tried the same day and reverted at the user's request. iOS: `AppIcon` has the original Paper icon, the original Night icon as its dark rendition and a tinted rendition (`tools/gen_app_icon.swift` writes only the tinted one), so it follows the home screen's icon style (Edit → Customize; Automatic follows dark mode). Android: launchers don't reload icons on a theme change (tried `drawable-night`; Pixel Launcher ignores it), so the monochrome layer is the theme-following path (Android 13+ themed icons). The launcher entry is `MainActivity` again, as in Play 1.0.
  - Signed in but Pro lapsed: the Sync page says sync is paused and offers Pro.
- **Prices** (set by hand in the stores): Yearly **$7.99** with a 7-day trial (default choice), Lifetime **$19.99** as the hero, launch price **$14.99** until ~2027-01-31. No monthly. Regional prices by purchasing power; the per-country table (what is actually in Play Console) is under "Prices" below — reuse it for the App Store.
- **Next Pro candidates** (not built): sections (Morning/Evening), a year wall with a "2026 in dots" share card before the new year, later a web version.

## Billing through RevenueCat (2026-10-19, both platforms)

Pro is one RevenueCat entitlement shared by both apps, so a purchase on either phone unlocks both once the user signs in with the same Google account.

- **Dashboard**: project **HabitDots** `proj0ae14c1e` (https://app.revenuecat.com/projects/0ae14c1e). Apps: Play `app.habitdots` (`app153e95cfcf`), App Store `app.habitdots` (`appbdc9ca5aec`), Test Store (`appc4b98ade81`). Entitlement `pro`. Products: Play `pro_yearly:yearly` and `pro_lifetime`; App Store and Test Store `pro_yearly` and `pro_lifetime` (Test Store prices $7.99 / $19.99). Offering `default` (current) with packages `$rc_annual` and `$rc_lifetime`.
- **Identity**: the RevenueCat app user ID is the Firebase uid. A Firebase auth-state listener calls `logIn(uid)` on sign-in and `logOut()` on sign-out or account deletion. Purchases made before signing in are anonymous and merge into the uid on the first sign-in.
- **Code**: same facades as before, only the internals changed. Android `billing/Pro.kt` (SDK `com.revenuecat.purchases:purchases` 10.28.1, Play Billing dependency removed). iOS `HabitDots/Store.swift` (SPM `purchases-ios-spm` 5.96.0 in `project.yml`). The paywall and every gate are untouched; `Shared.pro` still feeds the iOS widgets; "Pretend Pro" still works in debug.
- **Keys**: debug builds use the Test Store key (`test_…`), release builds the store keys (`goog_…`, `appl_…`). Test Store purchases show a "Test valid purchase" dialog and need no store account. Never ship a release built with the test key: the SDK crashes in production with it.
- **Verified 2026-10-19**: Test Store purchase of Lifetime on the Android emulator (anonymous user) and of Yearly on the iOS simulator (signed in, uid `038JVlA89ZaTo2jBaE9BIRza8Ga2`): both unlock Pro, and the dashboard shows the entitlement. **Not yet verified**: the same Google account on both phones getting Pro from one purchase (the emulator has no Google account). Check it on the S22 preview build signed into the account the simulator uses.
- **Play connected 2026-10-19**: service account `revenuecat@habitdots-app.iam.gserviceaccount.com` (Google Cloud project `habitdots-app`, owned by the Firebase account; roles: Pub/Sub Admin) has account-level Play Console access "View app information", "View financial data…" and "Manage orders and subscriptions"; its JSON key is uploaded in RevenueCat (no local copy kept) and all three RevenueCat credential checks are valid. APIs on: Android Publisher, Play Developer Reporting, Pub/Sub, IAM. RTDN: topic `projects/habitdots-app/topics/Play-Store-Notifications`, push subscription `RevenueCat-Subscriber-app153e95cfcf` → RevenueCat. Still open: App Store In-App Purchase key (.p8) and App Store Server Notifications once the Apple account exists.
- Free under $2,500 monthly tracked revenue, then 1%. Money still goes straight from Google and Apple to the bank.

## Onboarding (upgraded 2026-10-19, both platforms)

Four steps on the existing animated flow: 1 the deck of cards, 2 pick habits (a "Your own" chip comes first and turns into a text field; typed habits join the picks), 3 **first dot**: "Did you read 20 pages today?" ("No sugar today?", "Gym today?" for "No ..." and typed habits); the box or "Done it today" saves a real entry so home opens at 1/N, 4 the widgets, then "Remind me at 08:00 / 21:00 / Never" (21:00 default) for every picked habit; notification permission asked on the last tap.

User's rules for onboarding: **never mention or show Pro** (no looks step, no free-limit text; the 4-habit limit holds silently under "Fewer is easier to keep."), **no colour or emoji** (the streak line uses the app's flame icon), **users can type their own habit**. "I already use HabitDots" goes straight to Google sign-in with no paywall: a returning Pro user's purchase comes back from the store and sync (Pro only, `Sync.kt`) brings the habits; a non-Pro user just lands in the app, and Settings → Sync says sync is paused.

## Other changes on 2026-10-19 (afternoon)

- **Settings → Appearance** shows only the app theme (System/Light/Dark). Card styles are on the home screen; widget light/dark is in each widget's settings (Android).
- **Card style button** moved next to the add button, a round header button like Settings whose icon is the style in use (wall / four squares / rows). The picker has no frames or checkboxes: each style's real card sits on its own grey slab (darker with an "In use" tag for the current one); one tap picks and closes.
- **Year in dots on the lock screen (Android, 2026-10-20)**: Settings → Lock screen. A plain image set with `FLAG_LOCK` (the home screen keeps its wallpaper; the user rejected dots behind widgets), 20 dots a row, the days gone filled, today ringed, "293 / 365 · 80%" under it, centred on the screen (37–66% of the height) so it clears the clock above and the in-display fingerprint sensor below; Dark or Light. Redrawn at the midnight refresh and on app start if a day was missed (`util/LockWallpaper.kt`, bump `LAYOUT` when the drawing changes). Turning it off clears the lock wallpaper, so the home wallpaper shows there; a separate earlier lock wallpaper can't be restored. Each past day's dot is as dark as the share of habits done that day (rest days excluded; days before any habit existed look like future days), the label says "2/3 today · 293 / 365", and it redraws on every check (from `WidgetRefresh.now`) but only when the picture changed (a stamp of the levels). Lock screen widgets were tried and dropped (2026-10-20): One UI 8 lists only Samsung's own widgets and LockStar didn't offer HabitDots either, so the widgets stay `home_screen` only and the wallpaper is the lock screen presence. Looks (2026-10-20): eight presets (Classic, Calendar, Months, Ring, Dot matrix, Outline, E-ink, Serif) and every option on its own row — layout (grid with the last row centred, since 365 = 5 × 73; a row per month; twelve mini months; a ring), dot shape, fill, what it shows (all habits, one habit, the year), background, font (bundled VT323, DotGothic16, Instrument Serif), size, words (incl. your own text). Edited full screen like the phone's own lock screen editor (`ui/settings/LockEditor.kt`): the picture big on top with Cancel / Done, tabs Looks · Layout · Dots · Words · Colors below, each choice drawn as what it gives (layout thumbnails, dot patches, "12" in each font, colour swatches); Pro choices can be tried and Done asks for Pro. Settings → Lock screen keeps only the preview, the on switch and "Edit look". `LockWallpaper.Style`; Classic is free, everything else Pro and falls back to the nearest free look without Pro (`LockStyleTest`). The paywall (rebuilt 2026-10-20, `billing/Paywall.kt`): a black carousel up top (five slides, turns every 3 s, pauses while dragged, swipeable; lock screen first), then every feature as a row with its small live picture that fades in as it scrolls into view, then a Free vs Pro table; the Yearly/Lifetime switch and the button stay pinned at the bottom and the button names the plan and price ("Get Pro for life · $14.99"). Settings shows Pro too: a dark "Get HabitDots Pro" card at the top while not Pro, a plain "HabitDots Pro · Lifetime" row once owned and a `ProBadge` on Pro rows (solid with a sparkle while locked, outlined once owned): Evening check-in, Sync, Lock screen → Edit look. Earlier the paywall opened with a wide "Lock screen looks" tile: three framed phones with a clock, drawn by the wallpaper code from a made-up year (`LockWallpaper.sample`), stepping through the eight looks. Buying or losing Pro redraws the lock screen (HabitApp collects `Pro.active`). Free/Pro verified on the S22 (2026-10-20): without Pro the page and wallpaper fall back to Classic, Pro looks show PRO and Done opens the paywall, a free look saves without it; with Pro, Calendar saves and draws; Pro lapsing redraws Classic, coming back redraws Calendar. Classic, Calendar and Ring also checked on the real lock screen, all eight in the in-app preview. Variants: https://claude.ai/artifact/MGQuMVjW1orD48gwWBQjNe Idea from the Easlo research: https://claude.ai/artifact/JF6D5P2ErYrgWWh5kVWj7C · mockups https://claude.ai/artifact/Rc9UL2v6YQLQX2gcG2vJwX
- **Widget settings in tabs (Android, 2026-10-20)**: the widget stays big on its wallpaper up top (tap to switch light/dark) with Cancel / Save; tabs below — Habit · Layout · Look · Dots, Rows · Look · Dots, or Show · Look — each choice drawn as what it gives. The selected chip has a ring with a gap so it shows on dark wallpapers.
- **Plain Inbox widget (Android, 2026-10-20)**: Show → Plain. No card, no checks: open tasks in large type right on the wallpaper, today's done ones stay struck through (`TaskDao.observeDoneSince`); a tap on a line completes it. Text tone follows the wallpaper hint or Text → Dark/Light (Samsung's hint describes the whole wallpaper, so a widget on its light half may need Dark). iOS since 2026-11-28: Style List/Plain, Done today Auto/Show/Hide, Add button Top/Bottom/Off; text tone follows "Dark text" (a widget can't read its wallpaper).
- **Inbox history (Android, 2026-10-20)**: a "Done · N" section at the bottom of the Inbox (collapsible), grouped by day (Today, Yesterday, dates), newest first, 30 at a time — the next page loads when its end scrolls into view (`TaskDao.observeDone(limit)`). The filled check takes a task back to the Inbox (`Tasks.reopen`). One-off tasks only. iOS since 2026-11-28 (`HabitStore.doneTasks/reopen`, `InboxView.history`).
- **Inbox widget options (Android, 2026-10-20)**: Show tab → "Done today: Show, struck through / Hide" (default Show for Plain, Hide for List; List shows them in the room left) and, for Plain, "Add button: Top / Bottom / Off" (a quiet + above the words, or a "+ New task" line; both open quick add).
- **Task priority removed (2026-10-20)**: no P1–P4 chip, flag, "p1" quick-add tag or priority sort, on either platform (the Inbox is: a task comes in, gets done, gone). The `priority` column stays in the shared schema and sync, unused.
- **Inbox widget** shows one-off tasks only: repeating tasks never appear (the Inbox is for things done once). "Show: Inbox" lists every open one-off task; "Show: Today" only those due today or overdue. iOS gained the same Show option (`InboxShowOption` in `Intents.swift`).

## Final QA pass, day 1 (2026-10-20, S22, debug build `app.habitdots.preview`)

Plan: https://claude.ai/artifact/SbgVmc2H2TjFjFe9qMz24w. Driven by `qa/ui.py` (new `tapx` = exact-text tap); the lock screen was checked through the `drawn` stamp in `shared_prefs/lock_wallpaper.xml`, since the phone's pattern lock stayed on and lock-screen screenshots were only possible at the start.

**Passed**: A1-A5 onboarding (own habit "Gym", 5th chip refused silently, no Pro anywhere, first dot saved, 21:00 reminders armed, permission asked); C1-C9 app -> widgets -> lock screen (check, uncheck, counter 1/3 -> 2/3 -> 3/3 -> clear, Complete yesterday from the card menu, rest day drawn as a dash, new habit, archive -> widget "Habit not found" -> unarchive, delete -> Recently deleted "30 days left" -> restore with its history, also with the app force-stopped); D1-D7 widgets -> app (checklist and single-habit checks, counter steps, name opens detail, "+N more" opens Habits, notification Done); E6 habit reminder at 21:00 only for the open habit; E7 evening check-in at 21:00 naming the open habit; F1 5th habit -> paywall; G1/G3/G4 Inbox add (date, repeat, no date), done -> Undo, Done - N history by day, reopen; H1-H5 Inbox widget List and Plain (repeating tasks never shown, quick add from the widget without opening the app, tap a plain line -> struck through, reopen in app -> widget updates); K1 midnight with the app open (cards reset, widgets 0/N, streaks kept, lock stamp next day); K2 midnight with the process killed (alarm fires, widgets and lock screen update); K3 +1 month (streaks lost), K4 back 3 days (no crash), clock restored (lock screen redrawn for the real day); M1 app Dark theme leaves widgets on their own setting; B1 the three card styles with 50 habits and long/RTL/emoji names; P4 font scale 1.3.

**Fixed on the way**: the lock screen now counts a day a habit was filled in for later (Complete yesterday) even if the habit was created after that day; the card-style picker's name row picks too (only the slab did).

**Notes, not bugs**: Force stop in Settings drops the midnight alarm until the next launch (Android's rule; swiping the app away does not). Samsung's "Fingerprint doesn't match" text sits on the lock-screen label line for a second. Plain Inbox widget with Text -> Auto drew white on the light half of a dark wallpaper (Dark fixes it; documented). At font scale 1.3 the Settings "Evening check-in" value truncates. Overdue tasks in the Inbox are red (`Overdue` in TodayScreen), the only colour left in the app: decide. Debug-build numbers with D2 (50 habits, 11 639 entries, 200 tasks): cold start 1.2 s, 21% janky frames, 284 MB PSS; release numbers from 2026-10-19 were 100-260 ms, 2%, 143 MB (the release install was skipped this time at the user's request).

**Afternoon, same day**: Inbox overdue is now ink and bold, not red (the user's call; Delete stays red as a safety colour). L3 Test Store Lifetime purchase: Pro on at once, Settings row "HabitDots Pro - Lifetime", looks saved on widgets (Dot matrix + Week, Receipt checklist with 7-day rows, Glass Inbox) drawn on the home screen; I5 with the entitlement cache wiped and the phone offline every widget fell back to Paper and the lock screen to Classic, L7 the paywall offline reads "Not available yet" with prices from cache. Restore purchase after that wipe did not bring Pro back: wiping `files/RevenueCat` gives the SDK a new anonymous user, and the Test Store has no store receipt to restore from (so this is the harness, not the app; L4 on Play is the real restore test). M3 notification permission revoked -> turning the check-in on shows the system prompt. M4 exact alarms denied at the uid (`appops set --uid ... SCHEDULE_EXACT_ALARM deny`) -> midnight gets a 10-minute window, reminders a 1-hour window, no crash; allowed again -> exact. K5 time zone to New York and back: the midnight alarm and lock stamp follow. Emulator `habit36` has no system image installed, so J8/P6 (Pixel launcher, tablet) were not run.

**Evening, same day**: O2 an invalid file -> "Not a valid backup file", data untouched. O1 restoring D2 replaced everything and the lock screen followed, but the home-screen widgets kept the old habits: restore restarts the process and nothing was written to trigger a refresh. Fixed: the app refreshes widgets (and the lock screen if changed) once on start. Dot matrix glow was 0.35 cell wide with a 0.2-cell gap, so week-strip dots overlapped and the end ones were clipped; now 0.09. G5 135 done tasks: the Inbox history paged to the oldest one, no repeats. P5 every clickable on home, Inbox, Settings, detail, both editors has a label except the card-style slabs; fixed. F4 delete -> Undo brings the habit back. G6 a 16:00 task reminder fired at 16:00 with Done and +1 hour. A9 killing the app mid-onboarding saves nothing and starts over.

**Later the same evening**: E4 a long note saves and shows a dot on its day (emptying it deletes it, per `DetailViewModel.saveNote`). E5 share card Light/Dark fine, but read "1 completions": now pluralised on both platforms. P7 with "Don't keep activities": habit editor, lock-screen editor and widget editor all close cleanly, no crash, nothing half-applied (unsaved edits are lost, a known limit). K6 Berlin, midnight at the end of the 25-hour DST day: next midnight alarm 00:00:01 the following day, lock stamp moved on. H8 a task done "yesterday" leaves the Plain Inbox widget at midnight, the open one stays. M5 Licenses lacked RevenueCat (both) and the fonts (iOS): added.

**Still not run** (need the user or hardware): J2 the five remaining lock-screen looks on the real lock screen (phone must be unlocked each time), I4 every look x layout on the home screen, K5-K7 (time zone, DST, reboot), L3-L5 (Test Store and Play purchases), N sync on two devices, O backup (verified 2026-10-19, code unchanged since), P1 release-build numbers, Q upgrade over Play 1.0, S iOS parity.

## QA on 2026-10-19 (Samsung S22 + iPhone 17 Pro simulator)

Every flow was driven by script with screenshots: onboarding, home, detail, Inbox, Settings, widgets, backup/CSV, trash, time travel (midnight, +10 days, +1 month, +1 year, clock back), 40 habits with long/RTL/emoji names, 200 tasks, dark mode, large text. Plan: https://claude.ai/artifact/Thdxs8jsXEhLq3pD85CmkU

Fixed on both platforms: "Complete yesterday" only added one to a counter; a tap on a done counter raised it invisibly past the target (now clears like a check); restoring from Recently deleted skipped the free limit; "Don't miss today!" stayed after the streak was gone; an auto-backup date left in the future stopped automatic copies; old dates now show their year; share cards carry "HabitDots". Android only: weekday chips wrapped "Mo"/"We"; widgets showed yesterday for up to an hour after midnight without exact-alarm access (now a 10-minute window); the checklist widget shows "+N more"; heatmap month labels no longer run into the dots at large text. iOS only: a card stayed faded after its long-press menu (onDrag ran with no drop).

Release-build performance (Android, 40 habits, a year of history): cold start 100–260 ms, 2% janky frames while scrolling, 143 MB.

## Store and payout facts

- **Google Play**: payouts approved to the Uzum Bank USD account (2026-10-19). Products `pro_yearly` (base plan `yearly`, 7-day trial) and `pro_lifetime` exist. The 15% service fee needs enrolling.
- **App Store**: IAP via StoreKit, through RevenueCat; 15% after enrolling in the Small Business Program. Uzbekistan is a storefront; pay the $99 with an international card. For payouts try Uzum Bank USD first under Agreements → Banking, else Payoneer/Wise. Fill W-8BEN.
- **Play closed testing** started 2026-10-16 (opt-in https://play.google.com/apps/testing/app.habitdots). 1.0.1 (versionCode 3, Google sign-in fix) was never uploaded: ship everything since in the production build with a new versionCode. The data-safety form must declare crash logs (Crashlytics). **2026-10-22**: promoted versionCode 5 (1.1.0, same build as Internal testing) into the existing closed track "Alpha" — added it from the library (not a new track, so the 10-16 start date was unaffected), release notes copied from the Internal testing release, 100% rollout, sent for review (approved same day). `pro_yearly` (Active, 175 countries, trial offer Active) and `pro_lifetime` (Active, 174 countries) both confirmed production-ready — no separate "switch to prod" step needed for RevenueCat (it auto-detects sandbox vs. production from the purchase token); only non-license-tester purchases from Production count as real revenue. **2026-10-29**: all 3 production-access checklist items (closed release published, 12+ testers, 14-day minimum) showed complete in Play Console; **submitted the production access application** (3-step questionnaire: closed-testing process, app details, readiness) at 16:14. Google review typically ≤7 days. Found a naming collision while researching marketing: a different, small app also called "HabitDots" (`com.bright.habitdots`, dev "NC NRL CHANNEL CENTER JV LLC", 10+ installs, published 2026-08-20) exists on Play — not a threat yet (tiny, unrelated design), just noted for ASO awareness. Also: Apple App Store already has "Habit Dots - Daily Tracker" (id6770418583, different dev, colorful dot-chain design, 4 ratings) — relevant when the iOS app is submitted later; exact name "HabitDots" (no space) is a different string so should still be submittable. **2026-11-02: production access approved, app LIVE on Play Store** — versionCode 5 (1.1.0), 100% rollout, 178 countries. Confirmed live via Play Console dashboard ("Обновление приложения опубликовано") and a real Play Store search for "habit dots" (shows up as "HabitDots: Habit Tracker" by Furkatbek Mashrabjonov). IARC content rating also came through the same day (automatic, no action needed). App is now publicly installable by anyone, not just testers. **Same day: ASO rewrite submitted for review** — title changed to "HabitDots: Minimal Habit Grid" (29/30 chars, was "HabitDots: Habit Tracker"), short description to "Minimalist habit tracker. Year in dots on your lock screen. Black & white." (74/80), and the full description rewritten to drop the old "no ads, no account" framing (user flagged it as reading defensive/ugly, repeated 3x) in favor of leading with the actual differentiators: Year in dots lock screen, widget looks, calm monochrome design. All 3 changes sent to Google for review from the default (en-US) store listing.

## Moving to another Mac

These are not in git and must be copied by hand: `habit/app/google-services.json`, `habit-tracker-ios/HabitDots/GoogleService-Info.plist`, and the Android upload keystore in `~/.config/habitdots/` (with its passwords). Without the keystore no Play update can be signed. Claude's memory files live on this Mac only (`~/.claude/projects/-Users-furqat-apps-habit/memory/`); everything important from them is in this file.

## Next steps, in order

**Store setup (by hand, before release)**
0. **Play internal release, 2026-10-20**: keystore found on this Mac. 1.1.0 went to Internal testing as versionCode 4, but it would not install for the license-tester account (Play error `status_code 1010`, every version, even closed-track 1.0): **Automatic protection (installer check) does not work with license testing**. Turned off under Protected by Google Play → Automatic protection; versionCode 5 (1.1.0, unprotected) published to Internal testing the same day. Lesson: never `adb install` a Play-signed APK over the Play install while protection is on, the app then says "Get this app from Play". Phone updated to 5 from Play; **L1 passed**: Yearly bought with the test card (no trial, the account used it on 10-15; UZS price 24 900), app shows "HabitDots Pro · Yearly", Play order "Test: HabitDots Pro (Yearly)", RevenueCat shows the customer under Sandbox with `pro` active (sandbox purchases appear only with sandbox data on; the All customers list shows every SDK start, mostly QA anonymous IDs, no closed testers since their 1.0 has no RevenueCat). Cancel verified by the user the same evening (Pro ended when the test period ran out). Next: Lifetime, Restore after reinstall, sync on two devices.
0. **Next session: license-tester purchase on a Play build** (RevenueCat Play credentials and RTDN are done, see above). Blockers found 2026-10-19 on this Mac: the upload keystore folder `~/.config/habitdots/` (keystore.properties + .jks, plus play.json if it exists) is missing here — copy it from the other Mac by AirDrop/USB, not a cloud drive; and a real phone (S22, USB debugging) is needed, since the emulator has no Google account. Then: bump `versionCode` to 4, build the release `.aab`, upload to the internal track as a draft (`./gradlew publishBundle` once play.json is there, else by hand); add the tester Google account under Play Console → Settings → License testing and to the internal testers list; install from the internal test link; buy Yearly and Lifetime with Play's test card; check in RevenueCat that the purchase, the `pro` entitlement and an RTDN event arrive. After that: one Google account on both phones getting Pro from one purchase. If the keystore is lost, Play App Signing allows an upload-key reset (takes 1–2 days).
1. Play Console: enrolled in the 15% service fee (2026-10-19); prices per country are entered and saved (2026-10-19, table under "Prices" below); check `pro_yearly` (base plan `yearly`, 7-day free trial offer for new customers) and `pro_lifetime`; store listing text for the new Pro (unlimited habits, evening check-in, home screen looks, sync); data-safety form declares crash logs (Crashlytics).
2. On or after **2026-10-30**: Android production release with a new `versionCode` (1.0.1 / versionCode 3 was never uploaded).
3. Apple: developer account ($99, international card), Small Business Program (15%), Agreements → Banking (Uzum Bank USD, else Payoneer/Wise), W-8BEN, the same per-country prices as Play (table under "Prices"; nearest Apple tier); then `DEVELOPMENT_TEAM` in `project.yml` → TestFlight. On a signed build check what the simulator can't: real widgets in every look, the Inbox widget's Show option, a check from a widget refreshing the app, Liquid Glass.
4. Calendar: **2027-01-31** raise Lifetime from the launch $14.99 to $19.99 (the app reads prices from the store; no code change).

**Prices — what is in Play Console (entered and saved 2026-10-19).** Basis: World Bank 2024 price levels, Spotify's per-country ladder, HabitKit's and Habitify's real Play prices; FX of 2026-10-19. How it was done: "Set prices" from the US base ($7.99 / $14.99) lets Play convert, and Play's conversion already adds VAT where the shown price is tax-inclusive (EU, UK, Nordics, AU, JP, …) — those 100%-tier rows were kept as Play made them (so €8.49, not €7.99). Every other row below was then typed by hand (Monetize → Products → Subscriptions → `pro_yearly` → base plan `yearly`; One-time products → `pro_lifetime` → purchase option `buy`). Countries not listed keep Play's conversion. Russia/Belarus: Play billing is off. Kyrgyzstan/Tajikistan: Play has no subscriptions there, only the one-time product (priced in USD).

The same numbers go into App Store Connect when the Apple account exists: Apple's prices are tax-inclusive on every storefront and come in fixed tiers, so pick the nearest tier to each row (start from the US price, then override the discounted countries by hand; Apple's automatic equalisation does no purchasing-power cut either).

| Country | Cur. | % of US | Yearly (7-day trial) | Lifetime launch (now) | Lifetime from 2027-02 (planned) |
|---|---|---|---|---|---|
| United States | USD | 100 | 7.99 | 14.99 | 19.99 |
| Canada | CAD | 100 | 10.99 | 20.99 | 27.99 |
| United Kingdom | GBP | 100 | 6.99 | 13.49 | 17.99 |
| Eurozone | EUR | 100 | 8.49 (FI, GR, IE, PT 8.99) | 15.99 (FI, GR 16.99) | 20.99 (21.99) |
| Switzerland | CHF | 100 | 6.60 | 12.00 | 16.00 |
| Sweden | SEK | 100 | 99 | 185 | 245 |
| Norway | NOK | 100 | 95 | 175 | 235 |
| Denmark | DKK | 100 | 65 | 125 | 165 |
| Australia | AUD | 100 | 11.99 | 21.99 | 28.99 |
| New Zealand | NZD | 100 | 15.99 | 29.99 | 39.99 |
| Japan | JPY | 100 | 1,390 | 2,620 | 3,500 |
| South Korea | KRW | 90 | 9,900 | 19,900 | 24,900 |
| Singapore | SGD | 100 | 10.99 | 20.98 | 27.98 |
| Hong Kong | HKD | 100 | 60.90 | 118 | 158 |
| Taiwan | TWD | 70 | 190 | 360 | 450 |
| Israel | ILS | 100 | 24.90 | 46.90 | 62.90 |
| UAE | AED | 100 | 30.99 | 57.99 | 77.99 |
| Saudi Arabia | SAR | 100 | 33.99 | 64.99 | 84.99 |
| Qatar | QAR | 100 | 29 | 55 | 73 |
| Kuwait | USD | 100 | 7.99 | 14.99 | 19.99 |
| Poland | PLN | 60 | 22.99 | 42.99 | 56.99 |
| Czechia | CZK | 60 | 129 | 239 | 319 |
| Hungary | HUF | 60 | 1,990 | 3,690 | 4,890 |
| Romania | RON | 50 | 22.99 | 42.99 | 56.99 |
| Brazil | BRL | 45 | 17.90 | 34.90 | 45.90 |
| Mexico | MXN | 55 | 95 | 179 | 239 |
| Argentina | ARS | 35 | 3,999 | 7,999 | 10,999 |
| Chile | CLP | 45 | 4,200 | 7,900 | 10,500 |
| Colombia | COP | 40 | 9,900 | 18,900 | 24,900 |
| South Africa | ZAR | 45 | 69.99 | 129.99 | 169.99 |
| Türkiye | TRY | 35 | 169.99 | 309.99 | 409.99 |
| Kazakhstan | KZT | 40 | 1,690 | 3,190 | 4,290 |
| Ukraine | UAH | 35 | 149.99 | 279.99 | 369.99 |
| Malaysia | MYR | 45 | 15.90 | 29.90 | 39.90 |
| Thailand | THB | 40 | 109 | 219 | 289 |
| India | INR | 30 | 269 | 499 | 649 |
| Indonesia | IDR | 30 | 45,000 | 79,000 | 105,000 |
| Philippines | PHP | 35 | 199 | 369 | 489 |
| Vietnam | VND | 30 | 62,000 | 115,000 | 155,000 |
| Egypt | EGP | 25 | 119.99 | 229.99 | 299.99 |
| Pakistan | PKR | 25 | 550 | 1,050 | 1,400 |
| Bangladesh | BDT | 25 | 275 | 520 | 690 |
| Uzbekistan | UZS | 25 | 24,900 | 46,900 | 59,900 |
| Kyrgyzstan | USD | 25 | — (no Play subscriptions) | 3.99 | 4.99 |
| Tajikistan | USD | 25 | — (no Play subscriptions) | 3.99 | 4.99 |
| Nigeria | NGN | 20 | 2,300 | 4,300 | 5,700 |

Yearly : lifetime is ≈1 : 1.9 at launch and ≈1 : 2.5 after, so the paywall's "pays off in N years" line stays true. Review once a year: TRY, ARS, EGP, NGN and PKR lose value fast.

**Code, next phase**
4b. **Content plan to December (2026-10-21):** https://claude.ai/artifact/F9tZU18gCkaHMXeaR4iafp — 24 shorts over 8 weeks (Mon/Wed/Fri, TikTok → Shorts → Reels, clean exports, no Pro in videos), X build-in-public (1 post/day, Sunday thread), S22 Ultra burgundy as the prop, bridges into the 2027 "fill the year with dots" campaign. Earlier Easlo research artifact: JF6D5P2ErYrgWWh5kVWj7C.
5. **Play Store screenshots, super upgrade** — DONE 2026-10-20 (user approved): `store/screenshots/shot-01..11.png` (1080×1920; 1–8 for Play, 9–11 spares), built by `store/compose.py` from real captures in `store/raw/` (fake data from `store/gen_store.py`, loaded into the preview app; widgets via `store/wcap.py`, lock looks via `store/lockcap.sh`). White ground, Galaxy frame, Inter, no Pro, no data safety. Render: `IMGSCALE=1 python3 compose.py render`, then headless Chrome at 1080×1920 per `out/shot-NN.html`. Still to do: re-take home, detail, Inbox and Card style at full size (`ui.py shot` saved them at 466 px; use `adb exec-out screencap -p`), then replace them in Play. Uploaded shots 1–8 to the en-US main listing and sent for review 2026-10-20 (AI declaration: not marked, they are real app captures). Full description rewritten the same day and sent with it (`store/play-description-en.txt`): free = 4 habits, lock screen section, Pro = unlimited habits, lock and widget looks, evening check-in, sync; dropped "Statistics" and "no analytics". Original note: (asked 2026-10-20): the listing still shows the old app. New set in the Easlo style (white ground, one big line per shot, one message each), led by what only HabitDots does: Year in dots on the lock screen, widgets in their looks (Dot matrix, Receipt, Plain Inbox), the habit wall, the tabbed look editors, the paywall carousel. Same set for the App Store later.
6. One "Looks" gallery: card styles and widget looks chosen in one visual place, not a settings list (iOS has no widget-look picker in the app at all).
7. Widget looks wave 2: Pixel, Typewriter, Negative, Serif (backlog: Graph, Frame, Hatched, Ledger). Black, white and grey only.
8. Lock screen widgets; sections (Morning/Evening); a "2026 in dots" year share card before the new year; iOS 27 extra-large "Year in dots" widget.
9. Check by hand: drag-to-reorder on both phones.

**Known issues**
- iOS `HabitDotsTests/StoreTests` now checks only the Pro gates (purchases go through RevenueCat and are checked by hand); `androidTrashSnapshotReads` in HabitKit is flaky.
- DotGothic16 font is 2 MB (full CJK set); subset it.
- The note field is a single line; CSV export leaves out counter values and rest days; unsaved edits are lost if Android kills the app; a database with an invalid time crashes on launch (only via a hand-made file).
- On the test phone the preview app (`app.habitdots.preview`) was reset; Pretend Pro is off.

## Artifacts (private, claude.ai)

- **Final A–Z QA plan (2026-10-20, before release; checkboxes persist in the browser): https://claude.ai/artifact/SbgVmc2H2TjFjFe9qMz24w**
- QA plan 2026-10-19: https://claude.ai/artifact/Thdxs8jsXEhLq3pD85CmkU
- QA report with screenshots (2026-10-17): https://claude.ai/artifact/2vvVdYZj6sTdJKdHi1z7Ur
- Habit card view variants: https://claude.ai/artifact/1V59pt4oT3oKQ5vgp5cTkr
- Habits header variants (card-style button placement, still open): https://claude.ai/artifact/Y8zpnzyVrRnkCcCuDdE9b2

## iOS caught up with Android (2026-11-28)

Done in one session, each step its own commit (`d4c20c6` … `262861a`), on the simulator only. The plan it followed is `PARITY_PLAN.md`.

- **Design** (A/B tested on two simulators, the user picked each): Liquid Glass buttons, pill and quick-add sheet on iOS 26 (flat fallback on 18); dark mode is true black with cards one step up; the big title folds into the button row on scroll; cards rise in on launch and settle at the scroll edges; the flame jumps when a streak grows; the empty Inbox shows dots and "All clear". Text is **SF Pro** (Inter dropped), scaled with Dynamic Type through `.custom(".AppleSystemUIFont", relativeTo: .body)` (`.system(size:)` doesn't scale). The month calendar keeps square days (dots were tried and rejected).
- **Parity**: Inbox Done history; Settings Send feedback and the rating ask (3 days since first open, 5 active days; `AskReview.swift`, the Rate row waits for the App Store id); Pro card / Pro row / Pro badges; the paywall rebuilt (carousel, feature rows, Free vs Pro, Lifetime first, full screen; no lock screen slide yet); Plain Inbox widget; widgets reload only the kinds a change shows.
- **Year in dots on iOS**: apps can't set the lock wallpaper, so (1) lock-screen widgets `year` (rectangular dots + "2/3 today · 293 / 365", circular ring, inline; free), (2) Settings › Lock screen: Android's `LockWallpaper.draw` ported to a Canvas (`LockScreen.swift`), 8 looks, an editor with Looks · Layout · Dots · Words · Colors, saved to Photos (add-only) to set from there. Shared counting in `Shared/YearDots.swift` (tested against Android's rules).
- **Fixed**: DotGothic16 and VT323 were bundled but never registered (`UIAppFonts`), so the Dot matrix and Receipt widget looks drew the system font.
- **Not verified** (needs the user or a device): saving to Photos (the simulator's permission was declined during testing), widgets on a real home/lock screen and in Clear/Tinted modes, the rating sheet's real trigger, sync of a reopened task, prices and the yearly trial (the Test Store has $19.99 and no trial; set $14.99 and the trial in App Store Connect).

# App Store listing

Paste into App Store Connect. Character limits in brackets.

## Name [30]
HabitDots: Habit Tracker

## Subtitle [30]
Every day is a dot

## Promotional text [170]
A black and white habit tracker. Check off a habit, watch the wall of dots fill in. Widgets, reminders and an inbox for small tasks. No ads, no account needed.

## Keywords [100]
habit,tracker,streak,routine,goals,daily,minimal,widget,heatmap,checklist,todo,reminder,dumbphone

## What's New in 1.0.1 (en-US)
```
Year in dots is here. A new Home Screen widget shows your whole year, one dot a day: a grid, a calendar, a big number or a ring, in three sizes.

• Share your year as a picture. Swipe to pick a style.
• A new Inbox: today first, then this evening and the days ahead. Swipe a task left to pick a day, or hold and drag it.
• Type "Call mom tomorrow 14:30" and the date sets itself.
• Several reminders a day for one habit.
• Loud reminders ring like an alarm, even on silent (iOS 26 and later).
• Finishing a habit feels better: it turns into a dot.
• Fixed crashes with reminders and a list that shook while scrolling.
```

## ASO update for the next version (1.0.1) — 2026-12-06
1.0 went to review with the fields above; the keyword field only changes with a new version. Source: habit-tracker/reports/HabitDots ASO strategiyasi.md.
| Field | Text | Size |
|---|---|---|
| Name (unchanged) | HabitDots: Habit Tracker | 24/30 |
| Subtitle | Minimal Widget, Streaks & Grid | 30/30 |
| Subtitle, alternative | Daily Routine Widget & Streaks | 30/30 |
| Keywords (en-US) | routine,daily,goal,checklist,todo,reminder,planner,heatmap,calendar,dot,lockscreen,monochrome,chain | 99/100 bytes |
| Promotional text (not indexed, can change any time) | Check off habits right from your Home Screen. A calm black-and-white habit tracker: one tap, one dot, your whole year in view. | 126/170 |

Why: "habit" and "tracker" are already in the name, so the old keyword field wasted ~14 bytes; the subtitle carried no keywords. "widget", "streaks", "grid" in the subtitle combine with the name into "habit tracker widget", "habit widget", "streak tracker", "habit grid". "No ads, no account needed" dropped to match Play.

Extra locales (each adds its own name/subtitle/keywords; native check before submitting):
- en-GB (the only indexed language in the Uzbekistan storefront and many small ones): same name and subtitle; keywords `streak,routine,checklist,todo,planner,goal,daily,reminder,minimalist,heatmap,calendar,counter,dot` (97 bytes)
- ru (indexed in the US and Russia): name `HabitDots: трекер привычек`; keywords `привычки,виджет,цели,рутина,чеклист,дела,календарь` (94 bytes)
- es-MX (US + Latin America): name `HabitDots: Hábitos diarios`; keywords `habitos,rutina,metas,racha,lista,tareas,recordatorio,calendario,diario,control,seguimiento` (90 bytes)

New Year In-App Event (Jan 1–31, promote from Dec 18): name `New Year Habit Reset` (20/30); short `One habit, one dot a day, all January.` (38/50); long `Start the year with one habit. Tap a dot each day and watch January fill in, right from your Home Screen widget.` (112/120).

## Description [4000]
Every day is a dot. Check off a habit and its dot fills in. Over weeks the dots become a wall, and the wall shows you what you actually did.

HabitDots is a calm, black and white habit tracker. No colors fighting for attention, no badges, no feed. Just your habits and your days.

HABITS
• Daily habits, specific weekdays, or N times a week
• Counted habits: 8 glasses of water, 3 sets, 20 pages
• Streaks that survive one missed day ("Don't miss today!" warns before a second)
• A full year of history on every card
• Notes on any day: what went well, what got in the way

WIDGETS
• Habit, checklist and inbox widgets for the Home Screen
• Check a habit or a task right from the widget, without opening the app
• Plain inbox: your open tasks in large type, right on the wallpaper
• Default, Paper and E-ink looks, all free
• Year in dots on the Home Screen and the Lock Screen

INBOX
• Small tasks next to your habits: today, upcoming, overdue
• Due dates, reminders, and repeats (daily, workdays, picked days, monthly)
• Choose whether today or overdue comes first
• Quick capture: add a task from the Action Button, Control Center, Siri or Spotlight, even on the Lock Screen

REMINDERS
• Several reminders a day per habit, skipped once it's done or on days off
• Mark it done or snooze an hour straight from the notification

YOUR DATA STAYS YOURS
• Works fully offline, no account needed
• Backups and CSV export in the Files app
• Restore a backup from the HabitDots Android app

HABITDOTS PRO
• Unlimited habits (free covers 4)
• Sync between iPhone and Android with Apple or Google sign-in
• Evening check-in: one quiet nudge when today is still open
Pro is a yearly subscription with a free trial, a monthly subscription, or a one-time lifetime purchase. Subscriptions renew automatically unless cancelled at least 24 hours before the end of the period; manage them in Settings › Apple Account › Subscriptions.

Terms: https://habitdots.app/terms
Privacy: https://habitdots.app/privacy

## Category
Primary: Productivity. Secondary: Health & Fitness. (Set in App Store Connect 2026-12-02.)

## Age rating
4+ (no objectionable content in the questionnaire).

## URLs
- Support URL: https://habitdots.app
- Privacy policy URL: https://habitdots.app/privacy

## App Privacy (nutrition labels)
Nothing is collected unless the user signs in for sync (Pro). Then:

| Data type | Linked to user | Tracking | Purpose |
|---|---|---|---|
| Contact Info › Email Address | Yes | No | App Functionality |
| Identifiers › User ID | Yes | No | App Functionality |
| User Content › Other User Content (habit names, check-ins, notes) | Yes | No | App Functionality |

No analytics, no advertising. Crash reports only (Crashlytics), no identifiers tied to the user. Purchases go through Apple and aren't collected by the app. Tasks (Inbox) never leave the phone.

## Review notes
- Sync needs Pro. In the review build use the sandbox: buy "Yearly" (free trial) on the paywall, then Settings › Sync › Sign in with Apple (or Google).
- Quick capture: Control Center › add control › HabitDots "Add to Inbox", or the Shortcuts app / Action Button. It asks for one line and saves it to the Inbox without opening the app.
- Widget looks are free; Pro is unlimited habits (free covers 4), the evening check-in and sync.
- Account deletion: Settings › Sync › Delete account (asks to confirm the sign-in once more).
- No login is needed to use the app otherwise.

## Screenshots
Upload `shots/out2/01–06.png` (1320×2868, iPhone 6.9"), in this order:
1. Every day is a dot. (Today)
2. Check it off from your Home Screen. (widgets)
3. Your tasks, in plain words. (Plain inbox widget)
4. Every habit, its whole story. (habit page)
5. Habits and tasks, one app. (Inbox)
6. Easy on the eyes, day and night. (dark mode)

Rebuild with `python3 shots/compose2.py` (needs `bezel/`, Apple Design Resources, gitignored, iOS only).
App Store Connect scales them down for smaller iPhones. `screenshots-6.9/` is the old raw set.

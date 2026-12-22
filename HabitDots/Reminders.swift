import Foundation
import UserNotifications
import WidgetKit
import HabitData
import HabitDomain

/*
 * Reminders, as on Android: one a day per habit at its time (skipped on days it's done or off), one per
 * task at its due time, each with Done and +1 hour buttons that work without opening the app.
 *
 * iOS can't decide at fire time whether to show a local notification, so the next few days are
 * scheduled ahead and the whole set is rebuilt whenever habits, days or tasks change. iOS keeps at
 * most 64 pending; the habit days shrink to fit.
 */
enum Reminders {
    static let habitCategory = "habit"
    static let taskCategory = "task"
    static let doneAction = "done"
    static let snoozeAction = "snooze"

    static func registerCategories() {
        let done = UNNotificationAction(identifier: doneAction, title: "Done", options: [])
        let snooze = UNNotificationAction(identifier: snoozeAction, title: "+1 hour", options: [])
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: habitCategory, actions: [done, snooze], intentIdentifiers: []),
            UNNotificationCategory(identifier: taskCategory, actions: [done, snooze], intentIdentifiers: []),
        ])
    }

    /// Asks once, when the user first sets a reminder (Android asks at the same moment).
    static func askPermission() {
        _Concurrency.Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) }
    }

    /// Replaces every scheduled habit and task reminder with ones built from the database now.
    static func rebuild(_ store: HabitStore, today: Day) async {
        let center = UNUserNotificationCenter.current()
        let plans: [ReminderPlan], nudges: [ReminderPlan]
        let checkIn = await MainActor.run { Store.shared.active } && Nudge.enabled
        do {
            (plans, nudges) = try await store.db.read { db in
                (try ReminderPlan.all(db, today: today, now: Date(), calendar: .current, setups: ReminderSetup.all()),
                 checkIn ? try Nudge.plans(db, today: today, now: Date()) : [])
            }
        } catch { return }
        // Loud ones ring through AlarmKit when it's there and allowed (its own permission); otherwise they go
        // out as banners.
        let rang = await Alarms.replace(plans.filter { $0.style == .loud })
        guard await center.notificationSettings().authorizationStatus != .denied else { return }
        let pending = await center.pendingNotificationRequests().map(\.identifier)
            .filter { $0.hasPrefix("h:") || $0.hasPrefix("t:") || $0.hasPrefix("n:") }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        for p in plans where !rang.contains(p.id) { try? await center.add(request(p)) }
        for p in nudges { try? await center.add(Nudge.request(p)) }
    }

    private static func request(_ p: ReminderPlan) -> UNNotificationRequest {
        let c = UNMutableNotificationContent()
        c.title = p.title
        c.body = p.body
        c.sound = p.style == .quiet ? nil : .default
        c.categoryIdentifier = p.isTask ? taskCategory : habitCategory
        c.userInfo = p.info
        c.interruptionLevel = p.style == .quiet ? .passive : .timeSensitive
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: p.at)
        return UNNotificationRequest(identifier: p.id, content: c, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
    }

    /// A one-off reminder an hour from now for the notification the user snoozed.
    static func snooze(_ content: UNNotificationContent, id: String) {
        let c = content.mutableCopy() as! UNMutableNotificationContent
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3600, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "s:\(id):\(UUID().uuidString)", content: c, trigger: trigger))
    }

}

import GRDB
import AlarmKit
import AppIntents
import CryptoKit
import SwiftUI

/// Loud reminders: an alarm with Done and Stop, through Silent mode and Focus (iOS 26).
enum Alarms {
    struct Meta: AlarmMetadata {}

    static var available: Bool { if #available(iOS 26, *) { true } else { false } }

    static var denied: Bool { if #available(iOS 26, *) { AlarmManager.shared.authorizationState == .denied } else { false } }

    /// The same reminder always gets the same alarm id, so two rebuilds at once can't set it twice.
    static func id(_ p: ReminderPlan) -> UUID {
        let h = Array(SHA256.hash(data: Data("\(p.id)|\(p.title)|\(p.at.timeIntervalSince1970)".utf8)))
        return UUID(uuid: (h[0], h[1], h[2], h[3], h[4], h[5], h[6], h[7], h[8], h[9], h[10], h[11], h[12], h[13], h[14], h[15]))
    }

    /// Asked when the user first picks Loud. False when iOS says no (then Loud falls back to a banner).
    static func askPermission() async -> Bool {
        guard #available(iOS 26, *) else { return false }
        return (try? await AlarmManager.shared.requestAuthorization()) == .authorized
    }

    /// Sets the alarms missing for `plans` and cancels the rest, but never one ringing right now. Returns the plan ids that got an alarm.
    static func replace(_ plans: [ReminderPlan]) async -> Set<String> {
        guard #available(iOS 26, *) else { return [] }
        let m = AlarmManager.shared
        let wanted = Set(plans.map(id)), current = (try? m.alarms) ?? []
        for a in current where !wanted.contains(a.id) && a.state != .alerting { try? m.cancel(id: a.id) }
        let have = Set(current.map(\.id))
        guard !plans.isEmpty, m.authorizationState == .authorized else { return [] }
        var done: Set<String> = []
        for p in plans {
            let id = id(p)
            if have.contains(id) { done.insert(p.id); continue }
            let alert = AlarmPresentation.Alert(
                title: LocalizedStringResource(stringLiteral: p.title),
                stopButton: AlarmButton(text: "Stop", textColor: .white, systemImageName: "xmark"),
                secondaryButton: AlarmButton(text: "Done", textColor: .black, systemImageName: "checkmark"),
                secondaryButtonBehavior: .custom)
            let attrs = AlarmAttributes<Meta>(presentation: AlarmPresentation(alert: alert), tintColor: .white)
            let intent = AlarmDone(p.info, alarm: id)
            let config = AlarmManager.AlarmConfiguration<Meta>.alarm(schedule: .fixed(p.at), attributes: attrs, secondaryIntent: intent)
            if (try? await m.schedule(id: id, configuration: config)) != nil || (try? m.alarms)?.contains(where: { $0.id == id }) == true { done.insert(p.id) }
        }
        return done
    }
}

/// The Done button on a loud reminder: logs the habit or completes the task, like a notification's Done.
struct AlarmDone: LiveActivityIntent {
    static let title: LocalizedStringResource = "Done"
    static let isDiscoverable = false
    @Parameter(title: "Habit") var habit: Int
    @Parameter(title: "Day") var day: Int
    @Parameter(title: "Task") var task: Int
    @Parameter(title: "Alarm") var alarm: String
    init() {}
    init(_ info: [String: Int64], alarm: UUID) {
        self.alarm = alarm.uuidString
        habit = Int(info["habit"] ?? 0); day = Int(info["day"] ?? 0); task = Int(info["task"] ?? 0)
    }

    func perform() async throws -> some IntentResult {
        // A custom button doesn't silence the alarm by itself.
        if #available(iOS 26, *), let id = UUID(uuidString: alarm) { try? AlarmManager.shared.stop(id: id) }
        guard let store = await MainActor.run(body: { AppModel.shared?.store }) else { return .result() }
        await store.done(task > 0 ? ["task": Int64(task)] : ["habit": Int64(habit), "day": Int64(day)])
        await MainActor.run { WidgetCenter.shared.reloadAllTimelines(); Sync.shared.request(after: 0) }
        await Reminders.rebuild(store, today: .today)
        return .result()
    }
}

/// Notification taps and buttons. Done logs the habit (+1, never an undo: it may have been done
/// elsewhere since) or completes the task; +1 hour shows it again later.
final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable { // no state
    static let shared = NotificationHandler()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    /// Not the `async` form: that one finishes off the main thread, where UIKit's snapshot asserts and crashes.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        nonisolated(unsafe) let response = response, finish = completionHandler // handed over once, not shared
        _Concurrency.Task { @MainActor in
            await handle(response)
            finish()
        }
    }

    @MainActor private func handle(_ response: UNNotificationResponse) async {
        let content = response.notification.request.content
        let info = content.userInfo as? [String: Int64] ?? [:]
        switch response.actionIdentifier {
        case Reminders.doneAction:
            guard let store = AppModel.shared?.store else { return }
            await store.done(info)
            // The app may have been launched just for this button, with no screen observing the database:
            // redraw the widgets and send the change up here.
            WidgetCenter.shared.reloadAllTimelines()
            Sync.shared.request(after: 0)
            await Reminders.rebuild(store, today: .today)
        case Reminders.snoozeAction:
            Reminders.snooze(content, id: response.notification.request.identifier)
        case UNNotificationDefaultActionIdentifier:
            if let id = info["habit"] { AppModel.shared?.openHabit = id }
        default:
            break
        }
    }
}

private extension HabitStore {
    func done(_ info: [String: Int64]) async {
        if let id = info["habit"], let day = info["day"].map({ Int($0) }) {
            do { try await db.write { db in
                guard let t = try Tracker.fetchOne(db, key: id) else { return }
                let date = Day(epochDay: day)
                let v = try Int.fetchOne(db, sql: "SELECT value FROM entry WHERE trackerId = ? AND date = ?", arguments: [id, date]) ?? 0
                if !t.isDone(v) { try HabitStore.quick(in: db, t, id: id, on: date) }
            } } catch { Fault.report(error, "Done on a habit reminder") }
        } else if let id = info["task"], let task = try? await db.read({ try Task.fetchOne($0, key: id) }), !task.done {
            do { try await complete(task, today: .today) } catch { Fault.report(error, "Done on a task reminder") }
        }
    }
}

#if DEBUG
import Foundation
import GRDB
import HabitData
import HabitDomain
import UserNotifications

extension AppModel {
    /// Test hook, -remindSoon: Drink water (demo: 5 of 8 done) gets 5 past times and 3 coming ones,
    /// the first in about a minute (Normal); Morning run rings Loud then too, the task "Call mom" a minute
    /// later. Asks both permissions.
    func remindSoon() async {
        guard CommandLine.arguments.contains("-remindSoon") else { return }
        let next = Calendar.current.dateComponents([.hour, .minute], from: Date().addingTimeInterval(90)) // rounds down to the minute: 30 to 90 s from now
        let m = (next.hour ?? 0) * 60 + (next.minute ?? 0)
        func at(_ plus: Int) -> ClockTime { ClockTime(secondOfDay: ((m + plus) % 1440) * 60) }
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        _ = await Alarms.askPermission()
        guard let rows = try? await store.db.read({ try Tracker.fetchAll($0, sql: "SELECT * FROM tracker ORDER BY id") }) else { return }
        let loud = !CommandLine.arguments.contains("-noLoud")
        for var t in rows {
            switch t.name {
            case "Drink water":
                let times = (1...5).map { ClockTime(0, $0) } + [at(0), at(3), at(4)]
                ReminderSetup.set(ReminderSetup(times: times, style: .normal), for: t.uuid)
                t.reminder = times.first
            case "Morning run" where loud:
                ReminderSetup.set(ReminderSetup(times: [at(0), at(2)], style: .loud), for: t.uuid)
                t.reminder = at(0)
            default: continue
            }
            _ = try? await store.save(t)
        }
        let mom = try? await store.db.read { try Task.fetchOne($0, sql: "SELECT * FROM task WHERE title = 'Call mom'") }
        if loud, var call = mom, let id = call.id {
            call.dueDate = today
            call.dueTime = at(1)
            _ = try? await store.save(call)
            ReminderSetup.setTask(id, .loud)
        }
        await Reminders.rebuild(store, today: today)
    }
}
#endif

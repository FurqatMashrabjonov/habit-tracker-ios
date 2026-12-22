import SwiftUI
import WidgetKit

@main
struct HabitDotsWidgets: WidgetBundle {
    var body: some Widget {
        HabitWidget()
        ChecklistWidget()
        InboxWidget()
        YearHomeWidget()
        YearWidget()
        AddInboxControl()
    }
}

/// Control Center, the lock screen and the Action Button: a button that asks for a task.
struct AddInboxControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "app.habitdots.add-inbox") {
            ControlWidgetButton(action: AddInboxTask()) { Label("Add to Inbox", systemImage: "tray.and.arrow.down") }
        }
        .displayName("Add to Inbox")
        .description("Type a task straight into the HabitDots Inbox.")
    }
}

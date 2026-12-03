import AppIntents

/// Siri, Spotlight, the Shortcuts app, Back Tap and the Action Button's Shortcut list: ready without setup.
struct HabitDotsShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddInboxTask(),
            phrases: ["Add to \(.applicationName) inbox", "Add a task in \(.applicationName)", "New \(.applicationName) task"],
            shortTitle: "Add to Inbox",
            systemImageName: "tray.and.arrow.down"
        )
    }
}

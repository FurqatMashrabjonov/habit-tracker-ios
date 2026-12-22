import SwiftUI
import UserNotifications
import WidgetKit
import HabitData
import GoogleSignIn
import HabitDesign
import HabitDomain
import BackgroundTasks

@main
struct HabitDotsApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var model = AppModel.shared
    @AppStorage("theme") private var theme = ThemeMode.system
    @AppStorage("onboarded") private var onboarded = false
    @State private var store = Store.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if let model { content(model) } else { NoDatabase { reopen() } }
            }
            .habitTheme(dark: theme.dark)
            .textCap()
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    if let model { model.observe() } else { reopen() } // unlocked since
                    Sync.shared.request(after: 0)
                }
                if phase == .background { Refresh.schedule() }
            }
            .onOpenURL { GIDSignIn.sharedInstance.handle($0) }
            .task {
                #if DEBUG
                if CommandLine.arguments.contains("-paywall") { store.paywall = true }
                #endif
                await store.start()
            }
            .fullScreenCover(isPresented: $store.paywall) { Paywall().habitTheme(dark: theme.dark) }
        }
        .backgroundTask(.appRefresh(Refresh.id)) { await Refresh.run() }
    }

    private func reopen() { AppModel.retry(); model = AppModel.shared }

    private func content(_ model: AppModel) -> some View {
        ConfettiHost {
            ZStack {
                TodayView()
                #if DEBUG
                if let i = CommandLine.arguments.firstIndex(of: "-yearWidgets") { YearGallery(CommandLine.arguments.dropFirst(i + 1)).zIndex(2) }
                if let i = CommandLine.arguments.firstIndex(of: "-widgets") {
                    WidgetGallery(look: CommandLine.arguments.dropFirst(i + 1).first.flatMap(WidgetLook.init(rawValue:)) ?? .auto).zIndex(2)
                }
                #endif
                // First run: over everything, then it fades to the home screen with the picked habits.
                if !onboarded {
                    OnboardingView { withAnimation(.easeOut(duration: 0.32)) { onboarded = true } }
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
        }
        .environment(model)
        .task { await model.start() }
    }
}

/// Shown instead of the app when its database can't be opened. Nothing is deleted or reset here.
private struct NoDatabase: View {
    let onRetry: () -> Void
    @Environment(\.palette) private var palette
    var body: some View {
        VStack(spacing: 12) {
            Text("Can't open your habits").font(Type.titleLarge)
            Text("Your data is still on this phone. Check that the phone has free space, then try again.")
                .font(Type.bodyMedium).foregroundStyle(palette.dim)
            Button(action: onRetry) {
                Text("Try again").font(Type.titleSmall).foregroundStyle(palette.onInk)
                    .padding(.horizontal, 28).frame(height: 48).background(palette.ink, in: Capsule())
            }
            .buttonStyle(Bouncy(scale: 0.97)).padding(.top, 8)
        }
        .multilineTextAlignment(.center).padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.background)
    }
}

/// While the app isn't opened for days, iOS wakes it now and then: reminders roll forward (only the
/// next few days are scheduled), the other phone's changes come down, widgets redraw.
/// ponytail: iOS picks when, often a few times a day; nothing here depends on it running.
enum Refresh {
    static let id = "app.habitdots.refresh"

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: id)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 4 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }

    @MainActor static func run() async {
        schedule()
        AppModel.retry()
        guard let store = AppModel.shared?.store else { return }
        await Reminders.rebuild(store, today: .today)
        try? await Sync.shared.run()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // Before launch finishes, so a Done tapped while the app wasn't running is delivered.
        UNUserNotificationCenter.current().delegate = NotificationHandler.shared
        Reminders.registerCategories()
        return true
    }
}

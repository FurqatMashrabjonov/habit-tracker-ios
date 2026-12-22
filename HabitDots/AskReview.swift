import HabitData
import StoreKit
import SwiftUI

/// Asks for an App Store rating once, on an app open after the habit has stuck: first opened 3+ days
/// ago and something checked on 5+ different days, as on Android. Apple's own sheet, no "do you like
/// it?" gate first; iOS may still decide not to show it, and we never ask twice either way.
enum AskReview {
    private static let minDaysInstalled = 3
    private static let minActiveDays = 5

    /// The App Store's id for HabitDots, once the app exists there: the "Rate" row waits for it.
    static let appStoreID: String? = "6841895205"
    static var rateURL: URL? { appStoreID.flatMap { URL(string: "https://apps.apple.com/app/id\($0)?action=write-review") } }

    @MainActor
    static func maybe(store: HabitStore, request: RequestReviewAction) async {
        let d = UserDefaults.standard
        // iOS has no install date: the first open of a build that has this counts from now.
        if d.object(forKey: "firstOpen") == nil { d.set(Date(), forKey: "firstOpen") }
        #if DEBUG
        let forced = CommandLine.arguments.contains("-askReview")
        #else
        let forced = false
        #endif
        guard forced || !d.bool(forKey: "reviewAsked") else { return }
        let since = d.object(forKey: "firstOpen") as? Date ?? Date()
        let days = Int(Date().timeIntervalSince(since) / 86_400)
        let active = (try? await store.activeDays()) ?? 0
        guard forced || (days >= minDaysInstalled && active >= minActiveDays) else { return }
        try? await _Concurrency.Task.sleep(for: .seconds(2.5)) // let home settle
        // Never over the paywall or the first-run screens.
        guard !Store.shared.paywall, d.bool(forKey: "onboarded") else { return }
        request()
        d.set(true, forKey: "reviewAsked")
    }

    /// A mail to the developer with the app and iOS version in the subject, so replies have context.
    @MainActor static var feedbackURL: URL? {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let subject = "HabitDots feedback (\(version), iOS \(UIDevice.current.systemVersion))"
        var c = URLComponents(string: "mailto:hello@habitdots.app")
        c?.queryItems = [URLQueryItem(name: "subject", value: subject)]
        return c?.url
    }
}

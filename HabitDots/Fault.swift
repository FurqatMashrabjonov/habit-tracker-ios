import FirebaseCore
import FirebaseCrashlytics
import Foundation
import os

/// An error the app carried on from: in the system log, and in store builds in Crashlytics as a
/// non-fatal, so a failing write is seen instead of lost.
enum Fault {
    private static let log = Logger(subsystem: "app.habitdots", category: "fault")

    static func report(_ error: any Error, _ doing: StaticString) {
        log.error("\(doing, privacy: .public): \(String(describing: error), privacy: .public)")
        #if !DEBUG
        if FirebaseApp.app() != nil { Crashlytics.crashlytics().record(error: error, userInfo: ["doing": "\(doing)"]) }
        #endif
    }
}

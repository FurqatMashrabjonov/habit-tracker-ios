import Foundation
import Testing
import HabitData
@testable import HabitDots

/// The gates around Pro. Purchases themselves go through RevenueCat (its Test Store in debug
/// builds), which needs the network and a tap on its dialog, so they are checked by hand.
@MainActor
@Suite(.serialized) struct StoreTests {
    init() {
        UserDefaults.standard.removeObject(forKey: "plan")
        UserDefaults.standard.set(false, forKey: "pretendPro")
    }

    @Test func freeUsersKeepFourHabits() {
        let store = Store()
        #expect(!store.active)
        #expect(store.canAddHabit(activeHabits: 3))
        #expect(!store.canAddHabit(activeHabits: Store.freeHabits))
    }

    @Test func requireOpensThePaywallOnlyWithoutPro() {
        let store = Store()
        #expect(!store.require())
        #expect(store.paywall)
    }

    @Test func lastKnownPlanUnlocksOffline() {
        UserDefaults.standard.set(Store.lifetime, forKey: "plan")
        let store = Store()
        #expect(store.active)
        #expect(store.plan == Store.lifetime)
        #expect(store.canAddHabit(activeHabits: 50))
        #expect(store.require())
    }

    @Test func productIdsNameTheirPlan() {
        #expect(Store.plan(of: "pro_monthly") == Store.monthly)
        #expect(Store.plan(of: "pro_monthly:monthly") == Store.monthly) // Google Play's
        #expect(Store.plan(of: "pro_yearly:yearly") == Store.yearly)
        #expect(Store.plan(of: "pro_lifetime") == Store.lifetime)
        #expect(Store.plan(of: "rc_promo_pro_lifetime") == Store.lifetime) // granted in RevenueCat
        #expect(Store.plan(of: "rc_promo_pro_yearly") == Store.yearly)
        #expect(Store.name(Store.monthly) == "Monthly")
    }

    @Test func pricesWaitForTheStore() {
        let store = Store()
        #expect(store.price(Store.yearly) == nil)
        #expect(store.trialDays == nil)
    }
}

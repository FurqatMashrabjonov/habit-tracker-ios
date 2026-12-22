import XCTest

/// Reminders on the simulator, with real taps. Screenshots are kept in the test results.
@MainActor final class RemindersUITests: XCTestCase {
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() { continueAfterFailure = false }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
    private func allow(timeout: TimeInterval = 4) {
        let b = springboard.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Allow'")).firstMatch
        if b.waitForExistence(timeout: timeout) { b.tap() }
    }

    /// The habit editor and a task's sheet: every style, set by hand.
    func testStylesInHabitAndInbox() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-fresh", "-open", "1", "-pretendPro", "YES"]
        app.launch()
        XCTAssert(app.buttons["Edit"].firstMatch.waitForExistence(timeout: 15))
        app.buttons["Edit"].firstMatch.tap()
        let spread = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Spread 8'")).firstMatch
        XCTAssert(spread.waitForExistence(timeout: 5))
        app.swipeUp()
        shot("habit-1-empty")
        spread.tap()
        allow()
        sleep(1)
        app.swipeUp()
        shot("habit-2-normal")
        app.buttons["Loud"].tap()
        allow()
        sleep(1)
        shot("habit-3-loud")
        app.buttons["09:45"].tap()
        sleep(1)
        shot("habit-4-time")
        app.buttons["Remove reminder"].tap()
        XCTAssert(app.buttons["09:45"].waitForNonExistence(timeout: 3))

        app.launchArguments = ["-demo", "-fresh", "-inbox", "-pretendPro", "YES"]
        app.launch()
        let call = app.staticTexts["Call mom"].firstMatch
        XCTAssert(call.waitForExistence(timeout: 10))
        call.tap()
        let time = app.buttons["18:00"].firstMatch
        XCTAssert(time.waitForExistence(timeout: 5))
        sleep(1)
        shot("inbox-1-sheet")
        time.tap()
        XCTAssert(app.buttons["Loud"].waitForExistence(timeout: 5))
        app.buttons["Loud"].tap()
        sleep(1)
        shot("inbox-2-time")
        app.buttons["Set"].tap()
        sleep(1)
        XCTAssert(app.buttons["Reminder style, Loud"].exists)
        shot("inbox-3-loud-chip")
        app.buttons["Save"].firstMatch.tap()
        sleep(2)
        shot("inbox-4-list")
        call.tap()
        XCTAssert(app.buttons["Reminder style, Loud"].waitForExistence(timeout: 5), "the style wasn't kept")
    }

    /// -remindSoon: a loud habit, then a loud task, each finished with the alarm's Done.
    func testLoudFires() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-fresh", "-remindSoon"]
        app.launch()
        allow(timeout: 15)
        allow(timeout: 10)
        sleep(2)
        XCUIDevice.shared.press(.home)
        for name in ["Morning run", "Call mom"] {
            let done = springboard.buttons["Done"].firstMatch
            XCTAssert(done.waitForExistence(timeout: 130), "no alarm for \(name)")
            sleep(1)
            shot("alarm-\(name)")
            done.tap()
            XCTAssert(done.waitForNonExistence(timeout: 10))
        }
        // Morning run had a second time a minute later; it's done, so nothing may ring.
        XCTAssertFalse(springboard.buttons["Done"].firstMatch.waitForExistence(timeout: 75), "rang again after Done")
        app.activate()
        sleep(2)
        shot("after-done")
    }

    /// A new task flies to its row in a window of its own, which once lacked the model and crashed.
    func testAddingTasks() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-fresh", "-inbox", "-pretendPro", "YES"]
        app.launch()
        for (typed, title) in [("Buy milk", "Buy milk"), ("Pay rent tomorrow 14:30", "Pay rent")] {
            let add = app.buttons["New task"].firstMatch
            XCTAssert(add.waitForExistence(timeout: 15))
            add.tap()
            let field = app.textFields.firstMatch
            XCTAssert(field.waitForExistence(timeout: 5))
            let tip = app.buttons["Continue"].firstMatch // the keyboard's first-run tip
            if tip.waitForExistence(timeout: 2) { tip.tap() }
            field.typeText(typed)
            app.buttons["Save"].firstMatch.tap()
            allow(timeout: 3)
            sleep(2)
            XCTAssertEqual(app.state, .runningForeground)
            XCTAssert(app.staticTexts[title].firstMatch.waitForExistence(timeout: 5), "\(title) isn't in the list")
        }
        shot("inbox-added")
    }

    /// Done on a banner, with the app in the background: it must log and stay alive.
    func testDoneOnABanner() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-fresh", "-remindSoon", "-noLoud"]
        app.launch()
        allow(timeout: 15)
        allow(timeout: 10)
        sleep(2)
        XCUIDevice.shared.press(.home)
        let banner = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Drink water'")).firstMatch
        let came = banner.waitForExistence(timeout: 80)
        shot("banner")
        XCTAssert(came, "no banner")
        banner.press(forDuration: 1.2)
        let done = springboard.buttons["Done"].firstMatch
        XCTAssert(done.waitForExistence(timeout: 5))
        shot("banner-open")
        done.tap()
        sleep(5)
        XCTAssertNotEqual(app.state, .notRunning, "crashed after Done")
        app.activate()
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '6/8'")).firstMatch.waitForExistence(timeout: 8), "Done wasn't logged")
    }
}

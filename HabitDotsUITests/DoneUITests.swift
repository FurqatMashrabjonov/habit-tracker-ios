import XCTest

/// The check's moment: one habit, five quick taps, the whole day, a milestone.
@MainActor final class DoneUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func card(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }
    /// The card is one element for VoiceOver, so its check is tapped by place.
    private func check(_ card: XCUIElement) {
        card.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0)).withOffset(CGVector(dx: -34, dy: 34)).tap()
    }
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
    private func value(_ e: XCUIElement, _ v: String) -> Bool {
        XCTWaiter().wait(for: [expectation(for: NSPredicate(format: "value == %@", v), evaluatedWith: e)], timeout: 4) == .completed
    }

    func testFinishingTheDay() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-fresh", "-cheeredDay", "0"]
        app.launch()
        let run = card(app, "Morning run"), water = card(app, "Drink water")
        XCTAssert(run.waitForExistence(timeout: 15))
        sleep(2)
        // Done, undone, done: the last state is the one that stays.
        check(run); sleep(2)
        XCTAssert(value(run, "Done today"))
        shot("done")
        check(run); sleep(1)
        XCTAssert(value(run, "Not done today"))
        for _ in 0..<5 { check(run) }
        XCTAssert(value(run, "Done today"))
        sleep(1)
        XCTAssertFalse(app.staticTexts["All done today"].exists, "a habit is still open")
        check(water); sleep(1)
        check(water); sleep(1)
        XCTAssert(value(water, "7 of 8 today"))
        check(water)
        XCTAssert(app.staticTexts["All done today"].waitForExistence(timeout: 4))
        shot("all-done")
        XCTAssert(app.staticTexts["All done today"].waitForNonExistence(timeout: 6))
    }

    func testTaskDone() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-fresh", "-inbox"]
        app.launch()
        let checks = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Complete '"))
        XCTAssert(checks.firstMatch.waitForExistence(timeout: 15))
        sleep(2)
        let first = app.buttons[checks.firstMatch.label]
        first.tap()
        XCTAssert(first.waitForNonExistence(timeout: 4))
        sleep(1)
    }

    func testMilestone() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-fresh", "-milestone", "100"]
        app.launch()
        XCTAssert(app.staticTexts["days in a row"].waitForExistence(timeout: 15))
        sleep(2)
        shot("milestone")
        app.staticTexts["days in a row"].tap()
        XCTAssert(app.staticTexts["days in a row"].waitForNonExistence(timeout: 3))
        XCTAssert(app.buttons["New habit"].isHittable)
    }
}

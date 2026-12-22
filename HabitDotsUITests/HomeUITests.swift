import XCTest

@MainActor final class HomeUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// The database fails to open once: a screen says so, Try again opens the app with everything in it.
    func testDatabaseThatWontOpen() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-fresh", "-dbfail", "-onboarded", "YES"]
        app.launch()
        XCTAssert(app.staticTexts["Can't open your habits"].waitForExistence(timeout: 15))
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = "no-database"
        a.lifetime = .keepAlways
        add(a)
        app.buttons["Try again"].tap()
        XCTAssert(app.buttons["New habit"].waitForExistence(timeout: 10))
    }

    /// Check, edit and archive a habit from its page.
    func testAHabitsPage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-fresh", "-open", "3", "-pretendPro", "YES"]
        app.launch()
        let edit = app.buttons["Edit"].firstMatch
        XCTAssert(edit.waitForExistence(timeout: 15))
        app.buttons["Today"].firstMatch.tap()
        edit.tap()
        let name = app.textFields.firstMatch
        XCTAssert(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText(" early")
        app.buttons["Save"].firstMatch.tap()
        XCTAssert(app.buttons["Save"].firstMatch.waitForNonExistence(timeout: 5), "the editor stayed open")
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'early'")).firstMatch.waitForExistence(timeout: 5))
        app.buttons["More"].firstMatch.tap()
        app.buttons["Archive"].firstMatch.tap()
        XCTAssert(app.buttons["New habit"].waitForExistence(timeout: 5))
        sleep(1)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS 'early'")).firstMatch.exists, "still on the home screen")
    }

    /// Share from the home screen and from a habit: the choices change the picture, the system sheet opens.
    func testShare() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-fresh", "-onboarded", "YES", "-render"]
        app.launch()
        let share = app.buttons["Share your year"].firstMatch
        XCTAssert(share.waitForExistence(timeout: 15))
        shot("share-home")
        share.tap()
        let dots = app.otherElements["layout-dots"]
        XCTAssert(dots.waitForExistence(timeout: 5))
        // Swipe to the layout after whichever was kept from before.
        let order = ["Calendar", "Months", "Classic"], was = dots.value as? String ?? ""
        let next = order[min((order.firstIndex(of: was) ?? 0) + 1, 2)]
        if was == "Classic" { app.swipeRight(); app.swipeRight() }
        XCTAssertFalse(app.segmentedControls.firstMatch.exists, "no habit to pick from the home screen")
        sleep(1)
        shot("share-all")
        app.swipeLeft()
        sleep(1)
        XCTAssertEqual(dots.value as? String, was == "Classic" ? "Months" : next, "swiping didn't change the layout")
        let kept = dots.value as? String
        for b in ["Paper", "Post", "Square dots"] { app.buttons[b].firstMatch.tap() }
        sleep(1)
        shot("share-choices")
        app.buttons["Close"].firstMatch.tap()
        app.terminate()

        app.launchArguments = ["-demo", "-fresh", "-onboarded", "YES", "-open", "3", "-share", "-render"]
        app.launch()
        XCTAssert(app.buttons["All habits"].waitForExistence(timeout: 15))
        sleep(1)
        XCTAssertEqual(app.otherElements["layout-dots"].value as? String, kept, "the last choice wasn't kept")
        shot("share-habit")
        for b in ["Dark", "Story", "Round dots"] { app.buttons[b].firstMatch.tap() }
        app.buttons["share-picture"].tap()
        XCTAssert(app.otherElements["ActivityListView"].waitForExistence(timeout: 10) || app.navigationBars["UIActivityContentView"].exists)
        XCTAssert(app.staticTexts["Save Image"].exists || app.cells["Save Image"].exists || app.buttons["Save Image"].exists, "no way to save the picture")
        shot("share-system")
    }

    /// With Pro, its Settings row opens a page with the plan and where to manage it.
    func testProPage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-fresh", "-onboarded", "YES", "-settings", "-pretendPro", "YES"]
        app.launch()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'HabitDots Pro'")).firstMatch
        XCTAssert(row.waitForExistence(timeout: 15))
        row.tap()
        XCTAssert(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manage subscription'")).firstMatch.waitForExistence(timeout: 5))
        XCTAssert(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Free trial ends'")).firstMatch.exists)
        shot("pro-page")
    }

    /// The Inbox: a swipe left asks when, a hold drags, Undo takes both back, and a swipe right still leaves for the habits.
    func testInbox() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-fresh", "-onboarded", "YES", "-inbox"]
        app.launch()
        let shoes = app.staticTexts["Buy running shoes"], evening = app.staticTexts["This evening"]
        XCTAssert(shoes.waitForExistence(timeout: 15))
        XCTAssert(app.staticTexts["Next"].exists)
        XCTAssertFalse(app.staticTexts["Overdue"].exists)
        shot("inbox")

        func pull(_ e: XCUIElement, _ dx: CGFloat) {
            let c = e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            c.press(forDuration: 0.05, thenDragTo: c.withOffset(CGVector(dx: dx, dy: 0)))
        }
        let next = app.staticTexts["Next"].frame.minY
        pull(shoes, -130)
        XCTAssert(app.buttons["Tomorrow"].waitForExistence(timeout: 5), "a swipe left didn't ask when")
        sleep(1)
        shot("inbox-when")
        app.buttons["Tomorrow"].tap()
        XCTAssert(app.buttons["Undo"].waitForExistence(timeout: 5))
        sleep(1)
        XCTAssertGreaterThan(shoes.frame.minY, app.staticTexts["Next"].frame.minY, "not under Next")
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label == 'Tomorrow'")).firstMatch.exists, "the moved row doesn't say its new day")
        shot("inbox-moved")
        app.buttons["Undo"].tap()
        sleep(1)
        XCTAssertLessThan(shoes.frame.minY, next, "Undo didn't bring it back")

        XCTAssertLessThan(shoes.frame.minY, evening.frame.minY, "it should start in Today")
        shoes.press(forDuration: 1, thenDragTo: app.staticTexts["Call mom"], withVelocity: .slow, thenHoldForDuration: 0.6)
        sleep(1)
        XCTAssertGreaterThan(shoes.frame.minY, evening.frame.minY, "the drag didn't move it to the evening")
        shot("inbox-dragged")

        pull(app.staticTexts["Water the plants"], 250)
        XCTAssert(app.buttons["New habit"].waitForExistence(timeout: 5), "a swipe right didn't go to the habits")
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}

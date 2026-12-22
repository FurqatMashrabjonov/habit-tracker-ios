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
}

import XCTest

@MainActor
final class Interactions: XCTestCase {
    private let app = XCUIApplication(bundleIdentifier: "PurplefishStudios.MADeskAssistant")

    override func setUpWithError() throws {
        continueAfterFailure = false
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("MA Desk UITests ") == true,
                          "Use bash scripts/ui-tests.sh to create an isolated simulator.")
    }

    private func launch() {
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.textFields["home.command"].waitForExistence(timeout: 40))
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.wait(for: \.isHittable, toEqual: true, timeout: 12), file: file, line: line)
        element.tap()
    }

    private func switchTo(_ name: String) {
        let profile = app.buttons["home.profile"]
        tap(profile)
        tap(app.buttons[name].firstMatch)
        let active = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label CONTAINS %@", "home.profile", name))
        XCTAssertTrue(active.firstMatch.waitForExistence(timeout: 8))
    }

    func testEmptyCommandAndRecovery() {
        launch()
        tap(app.buttons["Ask"])
        XCTAssertTrue(app.staticTexts["Enter a question or command first."].waitForExistence(timeout: 8))
        let field = app.textFields["home.command"]
        tap(field)
        field.typeText("stop listening")
        tap(app.buttons["Ask"])
        XCTAssertTrue(app.staticTexts["Microphone off. Click the microphone to listen again."].waitForExistence(timeout: 8))
    }

    func testDraftIsolationAndRelaunch() {
        launch()
        switchTo("Front Desk")
        let field = app.textFields["home.command"]
        tap(field)
        field.typeText("742193")
        XCTAssertEqual(field.value as? String, "742193")
        switchTo("Guest")
        XCTAssertFalse((field.value as? String ?? "").contains("742193"))
        app.terminate()
        launch()
        XCTAssertTrue(app.buttons["home.profile"].label.contains("Guest"))
        XCTAssertFalse((field.value as? String ?? "").contains("742193"))
    }

    func testFinderSearchAndFavorite() {
        launch()
        tap(app.tabBars.buttons["CPT"])
        tap(app.buttons["Code Finder"])
        let field = app.textFields["Code, symptom or procedure"]
        tap(app.segmentedControls.buttons["CPT"])
        let other = app.buttons.matching(NSPredicate(format: "label CONTAINS '99202'")).firstMatch
        XCTAssertTrue(other.waitForExistence(timeout: 8))
        tap(field)
        field.typeText("93000")
        XCTAssertTrue(other.waitForNonExistence(timeout: 8))
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS '93000'")).firstMatch)
        tap(app.buttons["Star"])
        XCTAssertTrue(app.buttons["Unstar"].waitForExistence(timeout: 5))
        tap(app.buttons["Done"])
        tap(app.buttons["Code Finder"])
        tap(app.segmentedControls.buttons["Saved"])
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS '93000'")).firstMatch)
        tap(app.buttons["Unstar"])
        XCTAssertTrue(app.buttons["Star"].waitForExistence(timeout: 5))
        tap(app.buttons["Results"])
        tap(app.buttons["Done"])
        tap(app.tabBars.buttons["Ask, Home"])
        XCTAssertTrue(app.textFields["home.command"].waitForExistence(timeout: 8))
    }
}

import XCTest

@MainActor
final class SignInUITests: XCTestCase {
    func testOnlyAppleAndGoogleAreOffered() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["Sign in to BrickValue"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Then pick your own minifigure."].exists)
        for button in ["signIn.apple", "signIn.google", "signIn.close"] {
            XCTAssertTrue(app.buttons[button].isHittable, button)
        }
        XCTAssertFalse(app.buttons["signIn.email"].exists)
        capture("Start")
        app.buttons["signIn.close"].tap()
        XCTAssertTrue(app.buttons["Signed out"].waitForExistence(timeout: 5))
    }

    func testTheScreenClosesByItselfOnceSignedIn() {
        let app = launch(["-signInDemoFinishes"])
        XCTAssertTrue(app.descendants(matching: .any)["signIn.done"].waitForExistence(timeout: 10))
        capture("Done")
        XCTAssertTrue(app.buttons["Signed in"].waitForExistence(timeout: 10))
    }

    /// At the largest text size everything must still be reachable.
    func testTheLargestTextStillFits() {
        let app = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(app.staticTexts["Sign in to BrickValue"].waitForExistence(timeout: 10))
        capture("Largest text")
        for button in ["signIn.apple", "signIn.google"] {
            for _ in 0..<4 where !app.buttons[button].isHittable { app.swipeUp() }
            XCTAssertTrue(app.buttons[button].isHittable, button)
        }
        capture("Largest text, end")
    }

    private func launch(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-showSignInDemo", "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-brickval_language_override", "en"] + arguments
        app.launch()
        return app
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

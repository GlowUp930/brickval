import XCTest

@MainActor
final class PaywallUITests: XCTestCase {
    func testChoosingAPlanUpdatesTheButton() {
        let app = launch(["-showPaywallDemo"])
        let yearly = app.buttons["paywall.plan.yearly"]
        let monthly = app.buttons["paywall.plan.monthly"]
        let action = app.buttons["paywall.continue"]

        XCTAssertTrue(yearly.waitForExistence(timeout: 10))
        XCTAssertTrue(yearly.isSelected)
        XCTAssertEqual(action.label, "Start 7-day free trial")

        monthly.tap()
        XCTAssertTrue(monthly.isSelected)
        XCTAssertFalse(yearly.isSelected)
        XCTAssertEqual(action.label, "Subscribe for $5.99 a month")

        action.tap()
        XCTAssertTrue(app.alerts["Your purchase is pending approval."].waitForExistence(timeout: 5))
    }

    func testTrialIsNeverMentionedToSomeoneWhoCannotHaveOne() {
        let app = launch(["-showPaywallDemo", "-paywallNoTrial"])
        let action = app.buttons["paywall.continue"]
        XCTAssertTrue(app.buttons["paywall.plan.yearly"].waitForExistence(timeout: 10))
        XCTAssertEqual(action.label, "Subscribe for $49.99 a year")
        let trialText = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'free'"))
        XCTAssertEqual(trialText.count, 0)
    }

    func testPriceFailureOffersARetry() {
        let app = launch(["-showPaywallDemo", "-paywallError"])
        XCTAssertTrue(app.staticTexts["paywall.loadError"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["paywall.continue"].label, "Try again")
        XCTAssertTrue(app.buttons["paywall.close"].isHittable)
        XCTAssertTrue(app.buttons["paywall.restore"].isHittable)
    }

    func testRealPaywallOpensOverTheGateAndCloses() {
        let app = launch(["-showHardAccessDemo"])
        let close = app.buttons["paywall.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["paywall.redeem"].isHittable)
        XCTAssertTrue(close.isHittable)

        close.tap()

        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["hardAccess.viewProOptions"].isHittable)
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }

    /// Updating keeps onboarding finished, so this launch is all an existing user sees.
    func testUpdatedUserMeetsTheNewPaywallWithoutSigningIn() {
        let app = launch(["-has_completed_onboarding", "YES"])
        let close = app.buttons["paywall.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 15), "The paywall should open by itself")
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))

        XCTAssertTrue(app.otherElements["paywall.slab"].exists || app.staticTexts["paywall.slab"].exists)
        XCTAssertFalse(app.staticTexts["Scan with BrickValue Pro"].exists)
        XCTAssertTrue(app.buttons["hardAccess.signIn"].exists)
        app.buttons["hardAccess.viewProOptions"].tap()
        XCTAssertTrue(close.waitForExistence(timeout: 5), "The offer should reopen without signing in")
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-brickval_language_override", "en"]
        app.launch()
        return app
    }
}

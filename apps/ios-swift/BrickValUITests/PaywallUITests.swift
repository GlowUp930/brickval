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
        XCTAssertTrue(yearly.label.contains("7-day free trial"))
        XCTAssertTrue(monthly.label.contains("No free trial"))
        XCTAssertTrue(app.staticTexts["7 days free, then $49.99 a year. Cancel anytime."].exists)
        capture("Yearly")

        monthly.tap()
        XCTAssertTrue(monthly.isSelected)
        XCTAssertFalse(yearly.isSelected)
        XCTAssertEqual(action.label, "Subscribe for $5.99 a month")
        XCTAssertTrue(app.staticTexts["Billed today. Cancel anytime."].exists)
        capture("Monthly")

        action.tap()
        XCTAssertTrue(app.alerts["Your purchase is pending approval."].waitForExistence(timeout: 5))
    }

    /// Apple gives each person one trial, so promising another would charge them by surprise.
    func testSomeoneWhoHadTheTrialIsToldInsteadOfOfferedAnother() {
        let app = launch(["-showPaywallDemo", "-paywallTrialUsed"])
        let yearly = app.buttons["paywall.plan.yearly"]
        XCTAssertTrue(yearly.waitForExistence(timeout: 10))
        XCTAssertTrue(yearly.label.contains("7-day trial used"))
        XCTAssertTrue(app.buttons["paywall.plan.monthly"].label.contains("No free trial"))
        XCTAssertEqual(app.buttons["paywall.continue"].label, "Subscribe for $49.99 a year")
        XCTAssertTrue(app.staticTexts["Billed today. Cancel anytime."].exists)
        XCTAssertFalse(app.staticTexts["7 days free, then $49.99 a year. Cancel anytime."].exists)
        capture("Trial used")
    }

    func testPriceFailureOffersARetry() {
        let app = launch(["-showPaywallDemo", "-paywallError"])
        XCTAssertTrue(app.staticTexts["paywall.loadError"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["paywall.continue"].label, "Try again")
        XCTAssertTrue(app.buttons["paywall.close"].isHittable)
        XCTAssertTrue(app.buttons["paywall.restore"].isHittable)
    }

    func testClosingApplesPaymentSheetOpensTheGift() {
        let app = launch(["-showPaywallDemo", "-paywallCancelled"])
        let buy = app.buttons["paywall.continue"]
        XCTAssertTrue(buy.waitForExistence(timeout: 10))
        buy.tap()

        let open = app.buttons["gift.open"]
        XCTAssertTrue(open.waitForExistence(timeout: 5), "The gift should appear after a cancelled payment")
        XCTAssertTrue(app.buttons["gift.close"].isHittable)
        capture("Gift")

        open.tap()
        let claim = app.buttons["gift.continue"]
        XCTAssertTrue(claim.waitForExistence(timeout: 5))
        XCTAssertEqual(claim.label, "Start 7-day free trial")
        XCTAssertTrue(app.staticTexts["44% OFF"].exists)
        XCTAssertTrue(app.staticTexts["44% less than paying monthly"].exists)
        XCTAssertTrue(app.staticTexts["7 days free, then $39.99 a year. Cancel anytime."].exists)
        XCTAssertTrue(app.buttons["gift.restore"].isHittable)
        capture("Gift offer")

        claim.tap()
        XCTAssertTrue(claim.isHittable, "Backing out again should leave the offer open")

        app.buttons["gift.close"].tap()
        XCTAssertTrue(claim.waitForNonExistence(timeout: 5))
        XCTAssertTrue(buy.isHittable, "Closing the gift should return to the paywall")
        buy.tap()
        XCTAssertFalse(open.waitForExistence(timeout: 2), "The gift is shown once")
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

    /// Apple's form can take many seconds to appear. Without a sign of it, people tap something else.
    /// This demo has no Apple form, so it stays in that wait.
    func testRedeemingSaysThatTheCodeFormIsOpening() {
        let app = launch(["-showHardAccessDemo"])
        let redeem = app.buttons["paywall.redeem"]
        XCTAssertTrue(redeem.waitForExistence(timeout: 15))
        XCTAssertFalse(app.staticTexts["Opening Apple’s code form…"].exists)

        redeem.tap()

        XCTAssertTrue(redeem.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Opening Apple’s code form…"].waitForExistence(timeout: 3))
        capture("Waiting for the code form")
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

    /// A sign-in runs out by itself. That must not lock a paying member out or offer them Pro again.
    func testAProMemberWhoseSignInRanOutKeepsTheAppAndIsAskedToSignIn() {
        let app = launch([
            "-showProMemberDemo", "-has_completed_onboarding", "YES",
            "-brickvalue_last_sign_in_user", "user_demo", "-brickvalue_last_sign_in_expires", "1",
        ])
        let signIn = app.buttons["scanner.signInAgain"]
        XCTAssertTrue(signIn.waitForExistence(timeout: 15), "Scanning should ask for a sign-in")
        XCTAssertFalse(app.buttons["paywall.close"].exists)
        XCTAssertFalse(app.buttons["hardAccess.viewProOptions"].exists)
        capture("Sign in again")

        app.tabBars.buttons["Collection"].tap()
        XCTAssertTrue(app.buttons["Unlimited items, BrickValue Pro active"].waitForExistence(timeout: 5))

        app.tabBars.buttons["Scan"].tap()
        signIn.tap()
        XCTAssertTrue(app.buttons["signIn.apple"].waitForExistence(timeout: 5))
    }

    /// Buying Pro is enough to use the app. An account is optional.
    func testAProMemberWithoutAnAccountGoesStraightToTheApp() {
        let app = launch(["-showProMemberDemo", "-has_completed_onboarding", "YES"])
        XCTAssertTrue(app.tabBars.buttons["Collection"].waitForExistence(timeout: 15), "The app should open")
        XCTAssertFalse(app.buttons["hardAccess.viewProOptions"].exists)
        XCTAssertFalse(app.buttons["scanner.signInAgain"].exists)
        capture("Pro without an account")

        app.tabBars.buttons["Collection"].tap()
        XCTAssertTrue(app.buttons["Unlimited items, BrickValue Pro active"].waitForExistence(timeout: 5))

        app.tabBars.buttons["Profile"].tap()
        let account = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Optional. Use Pro on your other devices.'")).firstMatch
        XCTAssertTrue(account.waitForExistence(timeout: 5), "Signing in should be offered, not required")
        capture("Profile without an account")
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-brickval_language_override", "en"]
        app.launch()
        return app
    }
}

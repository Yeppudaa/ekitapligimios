import XCTest

/// Wallet, daily Jeton, votes and promoted requests against offline answers.
@MainActor
final class ReaderShopUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func testProfileShowsWalletAndOpensShop() {
        let app = launch(screen: "profile")
        closeDaily(app)
        let scroll = app.scrollViews["profile.scroll"]
        let wallet = app.buttons["shop.wallet"]
        XCTAssertTrue(wallet.waitForExistence(timeout: 12))
        capture(app, "shop-profile-hero")
        reveal(wallet, in: scroll)
        XCTAssertTrue(wallet.label.contains("120"), wallet.label)
        let entries = ["shop", "collection", "earn"].map { app.buttons["shop.entry." + $0] }
        let window = app.windows.firstMatch.frame
        for (index, entry) in entries.enumerated() {
            reveal(entry, in: scroll)
            XCTAssertGreaterThanOrEqual(entry.frame.height, 44)
            XCTAssertGreaterThanOrEqual(entry.frame.minX, window.minX)
            XCTAssertLessThanOrEqual(entry.frame.maxX, window.maxX)
            for other in entries.prefix(index) { XCTAssertTrue(entry.frame.intersection(other.frame).isEmpty) }
        }
        capture(app, "shop-profile-wallet")
        entries[0].tap()
        let close = app.buttons["reader.shop.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["reader.shop.back"].isHittable)
        capture(app, "shop-screen")
        close.tap()
        XCTAssertTrue(entries[0].waitForExistence(timeout: 8))
        XCTAssertTrue(close.waitForNonExistence(withTimeout: 8))
    }

    func testDailyCoinIsTakenOnce() {
        let app = launch(screen: "home")
        let take = app.buttons["daily.coin.take"]
        XCTAssertTrue(take.waitForExistence(timeout: 12))
        XCTAssertTrue(take.isHittable)
        capture(app, "shop-daily")
        take.tap()
        XCTAssertTrue(app.staticTexts["+3 Jeton senin"].waitForExistence(timeout: 8))
        XCTAssertFalse(take.exists)
        capture(app, "shop-daily-taken")
        // The card leaves by itself and does not cover the page afterwards.
        XCTAssertTrue(app.buttons["daily.coin.close"].waitForNonExistence(withTimeout: 12))
    }

    func testLargeTextKeepsDailyCardUsable() {
        let app = launch(screen: "home", large: true)
        let take = app.buttons["daily.coin.take"]
        XCTAssertTrue(take.waitForExistence(timeout: 12))
        XCTAssertTrue(take.isHittable)
        XCTAssertTrue(app.buttons["daily.coin.tasks"].isHittable)
        capture(app, "shop-daily-large")
        closeDaily(app)
        XCTAssertFalse(take.exists)
    }

    func testVoteIsSavedWithOneTouch() {
        let app = launch(screen: "keyboard-shell", destination: "book-detail")
        let scroll = app.scrollViews["book-detail-scroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 12))
        let star = app.buttons["book-vote-4"]
        reveal(star, in: scroll)
        XCTAssertFalse(star.isSelected)
        capture(app, "shop-vote-before")
        star.tap()
        XCTAssertTrue(app.staticTexts["book-vote-message"].waitForExistence(timeout: 8))
        XCTAssertTrue(star.isSelected)
        XCTAssertTrue(app.staticTexts["book-vote-average"].label.contains("4,3"))
        capture(app, "shop-vote-after")
    }

    func testPromotedRequestComesFirst() {
        let app = launch(screen: "requests")
        closeDaily(app)
        let scroll = app.scrollViews["requests.scroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 12))
        let promote = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'request.promote.'"))
        reveal(promote.firstMatch, in: scroll)
        XCTAssertFalse(app.buttons["request.promote.910005"].exists)
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "request.promoted.910005").firstMatch.exists)
        capture(app, "shop-promoted-request")
        promote.firstMatch.tap()
        let close = app.buttons["reader.shop.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 8))
    }

    func testMenuOpensEarningPage() {
        let app = launch(screen: "home")
        closeDaily(app)
        app.buttons["shell.menu"].tap()
        let list = app.scrollViews["modern-menu-scroll"]
        XCTAssertTrue(list.waitForExistence(timeout: 8))
        let earn = app.buttons["modern-menu-shop/magaza/kazan/"]
        reveal(earn, in: list)
        capture(app, "shop-menu")
        earn.tap()
        XCTAssertTrue(app.buttons["reader.shop.close"].waitForExistence(timeout: 8))
    }

    private func launch(screen: String, large: Bool = false, destination: String = "") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-modern-parity-ui-fixture", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launchEnvironment = [
            "MODERN_PARITY_SCREEN": screen, "MODERN_PARITY_STANDARD_MEMBER": "0", "MODERN_PARITY_WINTER": "1",
            "MODERN_PARITY_SHELL_NAVIGATION": "1", "MODERN_PARITY_GUEST": "0", "MODERN_PARITY_HOME_COVERS": "1",
            "MODERN_PARITY_LARGE_TEXT": large ? "1" : "0", "MODERN_PARITY_SHOP": "1",
            "MODERN_PARITY_KEYBOARD_DESTINATION": destination
        ]
        app.launch()
        XCTAssertTrue(app.otherElements["modern-parity-ready"].waitForExistence(timeout: 15))
        return app
    }

    private func closeDaily(_ app: XCUIApplication) {
        let close = app.buttons["daily.coin.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 12))
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(withTimeout: 5))
    }

    private func reveal(_ button: XCUIElement, in scroll: XCUIElement) {
        for _ in 0..<16 {
            if button.exists && button.isHittable && scroll.frame.contains(button.frame) { return }
            let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            start.press(forDuration: 0.05, thenDragTo: scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42)))
        }
        XCTFail("Offscreen control \(button)")
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

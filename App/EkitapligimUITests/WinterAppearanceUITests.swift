import XCTest

/// Uses the intercepted ModernParity transport. No accounts or external mutations are needed.
@MainActor
final class WinterAppearanceUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func testShelfAndBookCover() {
        let app = launch()
        let home = app.scrollViews["home.scroll"]
        let toggle = app.buttons["winter.expand"]
        let snow = app.buttons["winter.snow"]
        reveal(snow, in: home)
        toggleTwice(snow)
        capture(app, "winter-home")

        reveal(toggle, in: home)
        toggle.tap()
        XCTAssertEqual(toggle.label, "Daralt")
        toggle.tap()
        XCTAssertEqual(toggle.label, "Tümünü gör")
        let pick = app.buttons["winter.pick.14916"]
        reveal(pick, in: home)
        pick.tap()

        let detail = app.scrollViews["book-detail-scroll"]
        XCTAssertTrue(detail.waitForExistence(timeout: 10))
        let cover = app.buttons["winter.cover"]
        XCTAssertTrue(cover.waitForExistence(timeout: 10))
        let header = ["book.detail.back", "book.library.shelf", "book.library.favorite", "book.detail.share", "book.detail.menu"]
        assertSeparateButtons(header.map { app.buttons[$0] })
        if app.windows.firstMatch.frame.width < 740 {
            XCTAssertEqual(cover.frame.midX, detail.frame.midX, accuracy: 3)
        }
        let detailSnow = app.buttons["winter.snow"]
        XCTAssertFalse(cover.frame.intersects(detailSnow.frame))
        toggleTwice(detailSnow)
        capture(app, "winter-book")
        cover.tap()
        let close = app.buttons["winter.closePreview"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertTrue(close.isHittable)
        capture(app, "winter-cover")
        close.tap()
        XCTAssertTrue(cover.waitForExistence(timeout: 8))
        app.buttons["book.detail.back"].tap()
        XCTAssertTrue(home.waitForExistence(timeout: 5))
    }

    func testGuestLargeTextAndMenu() {
        let app = launch(guest: true, large: true)
        assertSeparateButtons([app.buttons["shell.menu"], app.buttons["shell.home.premium"]])
        assertSeparateButtons([app.buttons["Giriş yap"], app.buttons["Kayıt ol"]])
        capture(app, "winter-large-guest")
        app.buttons["shell.menu"].tap()
        let close = app.buttons["modern-menu-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        capture(app, "winter-drawer")
        close.tap()
        let explore = app.buttons["winter.explore"]
        reveal(explore, in: app.scrollViews["home.scroll"])
        explore.tap()
        XCTAssertTrue(app.buttons["catalog.filters"].waitForExistence(timeout: 5))
        capture(app, "winter-catalog")
    }

    func testClassicAppearanceRemainsAvailable() {
        let app = launch(winter: false)
        XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["winter.snow"].exists)
        XCTAssertFalse(app.buttons["winter.expand"].exists)
        capture(app, "classic-home")
    }

    private func launch(winter: Bool = true, guest: Bool = false, large: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-modern-parity-ui-fixture", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launchEnvironment = [
            "MODERN_PARITY_SCREEN": "home", "MODERN_PARITY_WINTER": winter ? "1" : "0",
            "MODERN_PARITY_SHELL_NAVIGATION": "1", "MODERN_PARITY_GUEST": guest ? "1" : "0",
            "MODERN_PARITY_HOME_COVERS": "1", "MODERN_PARITY_LARGE_TEXT": large ? "1" : "0"
        ]
        app.launch()
        XCTAssertTrue(app.otherElements["modern-parity-ready"].waitForExistence(timeout: 15))
        return app
    }

    private func assertSeparateButtons(_ buttons: [XCUIElement]) {
        for (i, button) in buttons.enumerated() {
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            XCTAssertTrue(button.isHittable)
            XCTAssertGreaterThanOrEqual(button.frame.width, 44)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44)
            for other in buttons.prefix(i) {
                XCTAssertTrue(button.frame.intersection(other.frame).isEmpty)
            }
        }
    }

    private func toggleTwice(_ button: XCUIElement) {
        let original = button.label
        button.tap()
        XCTAssertNotEqual(button.label, original)
        button.tap()
        XCTAssertEqual(button.label, original)
    }

    private func reveal(_ button: XCUIElement, in scroll: XCUIElement) {
        for _ in 0..<10 {
            if button.isHittable && scroll.frame.contains(button.frame) { return }
            let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTFail("Offscreen control \(button.identifier)")
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

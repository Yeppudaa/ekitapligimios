import XCTest

final class EkitapligimUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launchApp(winter: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += [
            "-modern-parity-ui-fixture",
            "-AppleLanguages", "(tr)",
            "-AppleLocale", "tr_TR"
        ]
        app.launchEnvironment["MODERN_PARITY_WINTER"] = winter ? "1" : "0"
        app.launchEnvironment["MODERN_PARITY_SCREEN"] = "home"
        app.launchEnvironment["MODERN_PARITY_GUEST"] = "1"
        app.launchEnvironment["MODERN_PARITY_PLAY_AUDIO"] = "0"
        app.launch()
        XCTAssertTrue(app.otherElements["modern-parity-ready"].waitForExistence(timeout: 15))
        return app
    }

    func testPrimaryNavigationIsAvailableOffline() throws {
        let app = launchApp()
        let primaryNavigation = app.buttons
        XCTAssertTrue(primaryNavigation["Ana sayfa"].waitForExistence(timeout: 10))
        XCTAssertTrue(primaryNavigation["Kitaplar"].exists)
        XCTAssertTrue(primaryNavigation["Gündem"].exists)
        XCTAssertTrue(primaryNavigation["Akış"].exists)
        XCTAssertTrue(primaryNavigation["İstekler"].exists)
        XCTAssertTrue(primaryNavigation["Profil"].exists)

        selectPrimaryDestination(app, titled: "Kitaplar")
        XCTAssertTrue(app.navigationBars["Kitaplar"].waitForExistence(timeout: 5))

        selectPrimaryDestination(app, titled: "Gündem")
        XCTAssertTrue(app.navigationBars["Kitap Gündemi"].waitForExistence(timeout: 5))

        selectPrimaryDestination(app, titled: "Akış")
        XCTAssertTrue(app.navigationBars["Canlı Aktivite"].waitForExistence(timeout: 5))

        selectPrimaryDestination(app, titled: "İstekler")
        XCTAssertTrue(app.navigationBars["Kitap İstekleri"].waitForExistence(timeout: 5))

        selectPrimaryDestination(app, titled: "Profil")
        XCTAssertTrue(app.navigationBars["Profilim"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["profile.guest.login"].exists)
    }

    func testGoogleSignInAndRegistrationControlsAreAvailable() throws {
        let app = launchApp()
        selectPrimaryDestination(app, titled: "Profil")
        let signIn = app.buttons["profile.guest.login"]
        XCTAssertTrue(signIn.waitForExistence(timeout: 5))
        signIn.tap()

        XCTAssertTrue(app.buttons["Google ile giriş"].waitForExistence(timeout: 5))
        app.buttons["Henüz hesabınız yok mu? Kayıt olun"].tap()
        XCTAssertTrue(app.buttons["Google ile kayıt ol"].waitForExistence(timeout: 5))
    }

    func testDrawerRoutesPresentContentShells() throws {
        let app = launchApp()
        let menuButton = app.buttons["Menü"]
        XCTAssertTrue(menuButton.waitForExistence(timeout: 5))
        menuButton.tap()

        tapDrawerItem(app, route: "members")
        XCTAssertTrue(app.navigationBars["Üyeler"].waitForExistence(timeout: 5))
        dismissSheet(app)

        menuButton.tap()
        tapDrawerItem(app, route: "publishers")
        XCTAssertTrue(app.navigationBars["Yayınevleri"].waitForExistence(timeout: 5))
        dismissSheet(app)
    }

    func testCatalogAndAuthorsScreensAreNotBlank() throws {
        let app = launchApp()
        selectPrimaryDestination(app, titled: "Kitaplar")
        XCTAssertTrue(
            app.navigationBars["Kitaplar"].waitForExistence(timeout: 5)
                || app.staticTexts["Kataloğu Keşfet"].waitForExistence(timeout: 5)
        )

        let menuButton = app.buttons["Menü"]
        XCTAssertTrue(menuButton.waitForExistence(timeout: 5))
        menuButton.tap()
        tapDrawerItem(app, route: "authors")
        XCTAssertTrue(app.navigationBars["Yazarlar"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.otherElements["EmptyView"].exists)
    }

    func testCatalogToolbarControlsDoNotOverlap() throws {
        let app = launchApp()
        selectPrimaryDestination(app, titled: "Kitaplar")

        let filtersButton = app.buttons["Filtreler"]
        let menuButton = app.buttons["Menü"]
        XCTAssertTrue(filtersButton.waitForExistence(timeout: 5))
        XCTAssertTrue(menuButton.waitForExistence(timeout: 5))
        XCTAssertTrue(filtersButton.isHittable)
        XCTAssertTrue(menuButton.isHittable)
        XCTAssertFalse(filtersButton.frame.intersects(menuButton.frame))
    }

    func testCaptureVipPremiumReviewScreenshot() {
        let app = XCUIApplication()
        app.launchArguments = ["-modern-parity-ui-fixture", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launchEnvironment["MODERN_PARITY_SCREEN"] = "vip-review"
        app.launchEnvironment["MODERN_PARITY_STANDARD_MEMBER"] = "1"
        app.launch()

        let shortcut = app.buttons["premium.vip.shortcut"]
        XCTAssertTrue(shortcut.waitForExistence(timeout: 20))
        shortcut.tap()

        let buy = app.buttons["premium.vip.buy"]
        XCTAssertTrue(buy.waitForExistence(timeout: 10))
        for _ in 0..<6 where !buy.isHittable {
            let scroll = app.scrollViews.firstMatch
            let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let offset = max(-160, min(160, scroll.frame.midY - buy.frame.midY))
            start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: offset)))
        }
        XCTAssertTrue(buy.isHittable)
        XCTAssertTrue(buy.isEnabled)
        XCTAssertTrue(app.staticTexts["₺6.499,99"].exists)
        keepScreenshot(named: "VIP-Premium-App-Review")
    }

    func testVipShowsBothPaymentMethodsAndCardOpensBillingForm() {
        let app = XCUIApplication()
        app.launchArguments = ["-modern-parity-ui-fixture", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launchEnvironment["MODERN_PARITY_SCREEN"] = "vip-card-review"
        app.launchEnvironment["MODERN_PARITY_STANDARD_MEMBER"] = "1"
        app.launch()

        let shortcut = app.buttons["premium.vip.shortcut"]
        XCTAssertTrue(shortcut.waitForExistence(timeout: 20))
        shortcut.tap()
        let card = app.buttons["premium.vip.card.buy"]
        let appStore = app.buttons["premium.vip.buy"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertTrue(appStore.exists)
        XCTAssertTrue(card.isEnabled)
        XCTAssertTrue(appStore.isEnabled)
        for _ in 0..<4 where !card.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(card.isHittable)
        card.tap()

        let name = app.textFields["iyzico.field.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        keepScreenshot(named: "VIP-iyzico-billing-form")
        let submit = app.descendants(matching: .any).matching(identifier: "iyzico.form.submit").firstMatch
        XCTAssertTrue(submit.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(submit.isEnabled)
    }

    func testCaptureAppStoreScreenshots() throws {
        let app = launchApp(winter: true)
        XCTAssertTrue(app.buttons["Menü"].waitForExistence(timeout: 15))
        sleep(8)
        keepScreenshot(named: "01-home")

        let catalogTab = app.buttons["primary-tab-library"]
        XCTAssertTrue(catalogTab.waitForExistence(timeout: 10))
        // The left half of the tab should respond even outside the icon and text.
        catalogTab.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).tap()
        let catalogLink = app.buttons["winter.route.catalog"]
        XCTAssertTrue(catalogLink.waitForExistence(timeout: 8))
        catalogLink.tap()
        XCTAssertTrue(app.scrollViews["catalog.scroll"].waitForExistence(timeout: 15))
        XCTAssertTrue(catalogTab.isSelected)
        sleep(4)
        keepScreenshot(named: "02-catalog")

        selectPrimaryDestination(app, titled: "Gündem")
        XCTAssertTrue(app.navigationBars["Kitap Gündemi"].waitForExistence(timeout: 10))
        sleep(4)
        keepScreenshot(named: "03-agenda")

        selectPrimaryDestination(app, titled: "Akış")
        XCTAssertTrue(app.navigationBars["Canlı Akış"].waitForExistence(timeout: 10))
        sleep(4)
        keepScreenshot(named: "04-flow")

        selectPrimaryDestination(app, titled: "İstekler")
        XCTAssertTrue(app.navigationBars["Kitap İstekleri"].waitForExistence(timeout: 10))
        sleep(4)
        keepScreenshot(named: "05-requests")

        selectPrimaryDestination(app, titled: "Profil")
        XCTAssertTrue(app.navigationBars["Profilim"].waitForExistence(timeout: 10))
        sleep(4)
        keepScreenshot(named: "06-profile")
    }

    func testCapturePremiumReviewScreenshot() throws {
        let app = launchApp()
        let menuButton = app.buttons["Menü"]
        XCTAssertTrue(menuButton.waitForExistence(timeout: 15))
        menuButton.tap()

        let premiumButton = app.buttons["modern-menu-premium"]
        XCTAssertTrue(premiumButton.waitForExistence(timeout: 5))
        for _ in 0..<8 {
            if premiumButton.isHittable { break }
            app.scrollViews["modern-menu-scroll"].swipeUp()
        }
        XCTAssertTrue(premiumButton.isHittable)
        premiumButton.tap()
        XCTAssertTrue(app.navigationBars["Ekitaplığım Premium"].waitForExistence(timeout: 10))
        keepScreenshot(named: "premium-review-top")

        let explorePlans = app.buttons["premium.explorePlans"]
        XCTAssertTrue(explorePlans.waitForExistence(timeout: 5))
        explorePlans.tap()
        XCTAssertTrue(app.staticTexts["Abonelik Planları"].waitForExistence(timeout: 10))
        keepScreenshot(named: "premium-review-plans")

        app.scrollViews.firstMatch.swipeUp()
        keepScreenshot(named: "premium-review-semiannual")
    }

    private func selectPrimaryDestination(_ app: XCUIApplication, titled title: String) {
        if let destination = ["Gündem": "book-agenda", "Akış": "live-activity"][title],
           app.buttons["primary-tab-community"].exists {
            app.buttons["primary-tab-community"].tap()
            let item = app.buttons["winter.route." + destination]
            XCTAssertTrue(item.waitForExistence(timeout: 5))
            item.tap()
            return
        }
        let identifiers = [
            "Ana sayfa": "primary-tab-home",
            "Kitaplar": "primary-tab-catalog",
            "Gündem": "primary-tab-agenda",
            "Akış": "primary-tab-flow",
            "İstekler": "primary-tab-requests",
            "Profil": "primary-tab-profile"
        ]
        if let identifier = identifiers[title] {
            let identifiedButtons = app.buttons.matching(identifier: identifier)
            if identifiedButtons.firstMatch.waitForExistence(timeout: 2) {
                let identifiedButtonCount = identifiedButtons.count
                for index in stride(from: identifiedButtonCount - 1, through: 0, by: -1) {
                    let candidate = identifiedButtons.element(boundBy: index)
                    if candidate.isHittable {
                        candidate.tap()
                        return
                    }
                }
            }
        }

        let tabBarButton = app.tabBars.firstMatch.buttons[title]
        if tabBarButton.waitForExistence(timeout: 2) {
            tabBarButton.tap()
            return
        }

        let adaptiveTabButtons = app.buttons.matching(identifier: title)
        let adaptiveButtonCount = adaptiveTabButtons.count
        guard adaptiveButtonCount > 0 else {
            XCTFail("No primary destination named \(title)")
            return
        }
        for index in stride(from: adaptiveButtonCount - 1, through: 0, by: -1) {
            let candidate = adaptiveTabButtons.element(boundBy: index)
            if candidate.isHittable {
                candidate.tap()
                return
            }
        }
        XCTFail("No hittable primary destination named \(title)")
    }

    private func tapDrawerItem(_ app: XCUIApplication, route: String) {
        let list = app.scrollViews["modern-menu-scroll"]
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        let item = app.buttons["modern-menu-" + route]
        for _ in 0..<12 {
            if item.exists && item.isHittable && list.frame.contains(item.frame) {
                item.tap()
                return
            }
            let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.73))
            start.press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)))
        }
        XCTFail("Missing menu item " + route)
    }

    private func dismissSheet(_ app: XCUIApplication) {
        let close = app.buttons["Kapat"]
        if close.waitForExistence(timeout: 3) {
            close.tap()
        }
    }

    private func keepScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

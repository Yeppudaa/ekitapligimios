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
        XCTAssertEqual(snow.label, "Kar yağışını durdur")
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
        XCTAssertEqual(detailSnow.label, "Kar yağışını durdur")
        assertSeparateButtons((header + ["winter.snow"]).map { app.buttons[$0] })
        toggleTwice(detailSnow)
        capture(app, "winter-book")
        let before = detailSnow.frame
        let from = detail.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.65))
        let to = detail.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.54))
        let top = cover.frame.minY
        from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.4)
        if detail.frame.height < 820 { XCTAssertLessThan(cover.frame.minY, top) }
        XCTAssertEqual(detailSnow.frame.minY, before.minY, accuracy: 1)
        XCTAssertTrue(detailSnow.isHittable)
        capture(app, "winter-scroll")
        to.press(forDuration: 0.1, thenDragTo: from, withVelocity: .slow, thenHoldForDuration: 0.4)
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

    func testDrawerCommunityKeepsRequestsAndMembersWithoutForum() {
        for winter in [true, false] {
            let app = launch(winter: winter)
            let open = app.buttons["shell.menu"]
            XCTAssertTrue(open.waitForExistence(timeout: 5))
            open.tap()
            let drawer = app.scrollViews["modern-menu-scroll"]
            XCTAssertTrue(drawer.waitForExistence(timeout: 5))
            reveal(app.buttons["modern-menu-members"], in: drawer)
            XCTAssertTrue(app.buttons["modern-menu-requests"].exists)
            XCTAssertFalse(drawer.buttons["modern-menu-forum"].exists)
            capture(app, winter ? "winter-menu-community" : "classic-menu-community")
            app.terminate()
        }
    }

    func testClassicAppearanceRemainsAvailable() {
        let app = launch(winter: false)
        XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["winter.snow"].exists)
        XCTAssertFalse(app.buttons["winter.expand"].exists)
        capture(app, "classic-home")
    }

    func testWinterDestinationPanels() {
        let app = launch()
        let tabs = ["home", "community", "library", "requests", "profile"]
        assertSeparateButtons(tabs.map { app.buttons["primary-tab-" + $0] })
        app.buttons["primary-tab-library"].tap()
        let catalog = app.buttons["winter.route.catalog"]
        XCTAssertTrue(catalog.waitForExistence(timeout: 5))
        capture(app, "winter-library")
        catalog.tap()
        XCTAssertTrue(app.scrollViews["catalog.scroll"].waitForExistence(timeout: 8))
        capture(app, "winter-books")
        let categories = app.buttons["catalog.categories"]
        for _ in 0..<4 where !categories.isHittable { app.scrollViews["catalog.scroll"].swipeUp() }
        XCTAssertTrue(categories.isHittable)
        categories.tap()
        XCTAssertTrue(app.textFields["catalog.category.search"].waitForExistence(timeout: 5))
        capture(app, "winter-categories")
        app.buttons["Kapat"].firstMatch.tap()
        app.buttons["primary-tab-community"].tap()
        XCTAssertTrue(app.buttons["winter.route.book-agenda"].waitForExistence(timeout: 5))
        capture(app, "winter-community")
    }

    func testRecurringInvoiceAndConsent() {
        let app = launch(screen: "membership-review")
        let explore = app.buttons["premium.explorePlans"]
        XCTAssertTrue(explore.waitForExistence(timeout: 10))
        capture(app, "winter-premium")
        explore.tap()
        XCTAssertTrue(app.buttons["premium.plan.yillik"].waitForExistence(timeout: 10))
        capture(app, "winter-plans")
        let card = app.buttons["premium.checkout.card"]
        for _ in 0..<7 where !card.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(card.isHittable)
        card.tap()
        XCTAssertTrue(app.textFields["membership.name"].waitForExistence(timeout: 10))
        capture(app, "winter-invoice")
        let invoice = app.scrollViews["membership.scroll"]
        XCTAssertTrue(invoice.waitForExistence(timeout: 5))
        let terms = app.descendants(matching: .any).matching(identifier: "membership.terms").firstMatch
        XCTAssertTrue(terms.waitForExistence(timeout: 5))
        for _ in 0..<5 where !terms.isHittable { invoice.swipeUp() }
        XCTAssertTrue(terms.isHittable)
        terms.tap()
        XCTAssertTrue(app.staticTexts["membership.renewal"].waitForExistence(timeout: 5))
        let pay = app.buttons["membership.pay"]
        XCTAssertTrue(pay.waitForExistence(timeout: 5))
        XCTAssertFalse(pay.isEnabled)
        invoice.swipeUp()
        capture(app, "winter-consent")
        let back = app.buttons["membership.back"]
        for _ in 0..<6 where !back.isHittable { invoice.swipeDown() }
        XCTAssertTrue(back.isHittable)
        back.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        for _ in 0..<6 where !card.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(card.isHittable)
        card.tap()
        XCTAssertTrue(app.textFields["membership.name"].waitForExistence(timeout: 8))
        XCTAssertEqual(app.scrollViews.matching(identifier: "membership.scroll").count, 1)
        XCTAssertFalse(app.buttons["membership.pay"].isEnabled)
        capture(app, "winter-invoice-reopened")
    }

    func testWinterRequestBoard() {
        let app = launch(screen: "requests")
        let scroll = app.scrollViews["requests.scroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 12))
        let totals = scroll.staticTexts.matching(NSPredicate(format: "label CONTAINS '624' AND label CONTAINS '1174'"))
        XCTAssertTrue(totals.firstMatch.waitForExistence(timeout: 5))
        capture(app, "winter-requests")
        let arrived = app.buttons["requests.filter.ACQUIRED"]
        for _ in 0..<5 where !arrived.isHittable { scroll.swipeUp() }
        XCTAssertTrue(arrived.isHittable)
        for (key, number) in [("ALL", "624"), ("PENDING", "271"), ("ACQUIRED", "346"), ("REJECTED", "7")] {
            XCTAssertEqual(app.buttons["requests.filter." + key].value as? String, number)
        }
        arrived.tap()
        XCTAssertTrue(arrived.isSelected)
        XCTAssertEqual(arrived.value as? String, "346")
        capture(app, "winter-request-cards")
    }

    func testWinterFeedFilters() {
        let app = launch(screen: "live")
        let scroll = app.scrollViews["live.scroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 10))
        capture(app, "winter-feed")
        let audio = app.buttons["live.filter.audio"]
        for _ in 0..<4 where !audio.isHittable { scroll.swipeUp() }
        XCTAssertTrue(audio.isHittable)
        audio.tap()
        XCTAssertTrue(audio.isSelected)
        capture(app, "winter-feed-audio")
    }

    func testWinterAudioAndProfile() {
        let app = launch(screen: "audio")
        XCTAssertTrue(app.textFields["audio.filter.query"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["audio.filter.toggle"].exists)
        capture(app, "winter-audio")
        app.scrollViews["audio.catalog"].swipeUp()
        capture(app, "winter-records")
        app.terminate()
        let profile = launch(screen: "profile")
        XCTAssertTrue(profile.buttons["profile.manage"].waitForExistence(timeout: 10))
        capture(profile, "winter-profile")
        profile.buttons["profile.manage"].tap()
        XCTAssertTrue(profile.buttons["account.details"].waitForExistence(timeout: 8))
        capture(profile, "winter-profile-menu")
        let search = profile.textFields["account.search"]
        search.tap()
        search.typeText("gizlilik")
        XCTAssertTrue(profile.buttons["account.privacy"].waitForExistence(timeout: 5))
        XCTAssertFalse(profile.buttons["account.details"].exists)
        capture(profile, "winter-account-search")
        profile.buttons["account.privacy"].tap()
        let visibility = profile.switches["account.field.visible"]
        XCTAssertTrue(visibility.waitForExistence(timeout: 5))
        let save = profile.buttons["account.save"]
        XCTAssertFalse(save.isEnabled)
        for expected in [true, false] {
            visibility.tap()
            let changed = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "enabled == %@", NSNumber(value: expected)), object: save)
            XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 10), .completed)
            XCTAssertEqual(save.isEnabled, expected)
        }
        capture(profile, "winter-account-privacy")
    }

    func testWinterAudioDetail() {
        let app = launch(screen: "audio-detail")
        let page = app.scrollViews["audio.detail"].firstMatch
        XCTAssertTrue(page.waitForExistence(timeout: 10))
        XCTAssertTrue(page.staticTexts["audio.detail.title"].waitForExistence(timeout: 10))
        capture(app, "winter-audio-detail")
        reveal(page.buttons["audio.detail.listen"].firstMatch, in: page)
        reveal(page.buttons["audio.detail.chapter.1010"].firstMatch, in: page)
        XCTAssertTrue(app.descendants(matching: .any)["audio.detail.anchors"].firstMatch.exists)
        capture(app, "winter-audio-chapters")
    }

    func testWinterChatHeaderAndComposer() {
        let app = launch(screen: "chat")
        let refresh = app.buttons["chat.refresh"]
        XCTAssertTrue(refresh.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["chat-transcript"].waitForExistence(timeout: 10))
        capture(app, "winter-chat")
        let reply = app.buttons["chat.daily.reply"]
        if reply.isHittable && reply.isEnabled {
            reply.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
            capture(app, "winter-chat-draft")
        }
    }

    func testWinterAgendaComposerAndFilters() {
        let app = launch(screen: "agenda")
        let scroll = app.scrollViews["agenda.feed.scroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 10))
        let quotation = app.buttons["agenda.compose.quotation"]
        reveal(quotation, in: scroll)
        for type in ["book", "quotation", "review", "progress"] {
            XCTAssertTrue(app.buttons["agenda.compose." + type].exists)
        }
        capture(app, "winter-agenda")
        quotation.tap()
        let close = app.buttons["agenda.composer.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["agenda.composer.type.quotation"].isSelected)
        close.tap()
        let review = app.buttons["agenda.filter.review"]
        reveal(review, in: scroll)
        review.tap()
        XCTAssertTrue(review.isSelected)
        capture(app, "winter-agenda-reviews")
    }

    func testWinterDirectorySelections() {
        for screen in ["authors", "publishers"] {
            let app = launch(screen: screen)
            let shuffle = app.buttons["directory.shuffle"]
            XCTAssertTrue(shuffle.waitForExistence(timeout: 10))
            XCTAssertTrue(app.buttons["directory.next"].exists)
            if shuffle.isHittable { shuffle.tap() }
            capture(app, "winter-" + screen)
            app.terminate()
        }
    }

    func testSubscriptionCenter() {
        let app = launch(screen: "membership-review")
        let center = app.buttons["membership.center"]
        for _ in 0..<6 where !center.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(center.isHittable)
        center.tap()
        XCTAssertTrue(app.buttons["membership.stop"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["membership.card"].exists)
        capture(app, "winter-management")
        app.buttons["membership.stop"].tap()
        XCTAssertTrue(app.buttons["Vazgeç"].waitForExistence(timeout: 5))
        app.buttons["Vazgeç"].tap()
    }

    private func launch(winter: Bool = true, guest: Bool = false, large: Bool = false, screen: String = "home") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-modern-parity-ui-fixture", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launchEnvironment = [
            "MODERN_PARITY_SCREEN": screen, "MODERN_PARITY_STANDARD_MEMBER": screen == "membership-review" ? "1" : "0", "MODERN_PARITY_WINTER": winter ? "1" : "0",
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

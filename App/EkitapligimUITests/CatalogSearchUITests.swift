import XCTest

/// Uses the shipping root navigation with offline, read-only catalog responses.
@MainActor
final class CatalogSearchUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func testCatalogSearchIsVisibleWithoutScrollingAndCanSearchAndClear() {
        let app = launch(screen: "catalog")
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertTrue(search.isHittable, "Search must be visible when Books first opens")
        search.tap()
        waitForSoftwareKeyboard(app)
        search.typeText("no-matching-book-20261022\n")
        XCTAssertTrue(app.staticTexts["Kitap bulunamadı"].waitForExistence(timeout: 8),
                      "Submitting search must send the query to the catalog API")

        let clear = search.buttons.firstMatch
        XCTAssertTrue(clear.isHittable)
        clear.tap()
        let restoredBook = app.buttons["catalog.book.900042"]
        for _ in 0..<8 {
            if restoredBook.waitForExistence(timeout: 1) { break }
            app.scrollViews["catalog.scroll"].swipeUp()
        }
        XCTAssertTrue(restoredBook.exists,
                      "Clearing search must reload the unfiltered catalog")
    }

    func testHomeSearchOpensCatalogReadyForTyping() {
        let app = launch(screen: "home")
        let shortcut = app.buttons["home.search"]
        let scroll = app.scrollViews["home.scroll"]
        for _ in 0..<8 {
            if shortcut.isHittable { break }
            scroll.swipeUp()
        }
        XCTAssertTrue(shortcut.isHittable)
        shortcut.tap()

        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertTrue(app.scrollViews["catalog.scroll"].exists)
        XCTAssertFalse(app.scrollViews["library.scroll"].exists)
        // Do not tap the field: the home shortcut must activate it itself.
        waitForSoftwareKeyboard(app)
        search.typeText("no-matching-book-20261022\n")
        XCTAssertTrue(app.staticTexts["Kitap bulunamadı"].waitForExistence(timeout: 8))
    }

    func testSearchRemainsVisibleWithAccessibilityTextAndAfterSwitchingTabs() {
        let app = launch(screen: "catalog", largeText: true)
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertTrue(search.isHittable)
        app.buttons["primary-tab-home"].tap()
        app.buttons["primary-tab-catalog"].tap()
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertTrue(search.isHittable)
    }

    func testWinterSearchSuggestsBothEditionsBeforeSubmitAndCorrectsSpelling() {
        let app = launch(screen: "catalog", winter: true)
        let search = app.textFields["catalog.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        search.tap()
        waitForSoftwareKeyboard(app)
        search.typeText("gizli anlarin yolcusuu")
        let correction = app.buttons["catalog.correction"]
        XCTAssertTrue(correction.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["catalog.suggestion.2208"].exists)
        XCTAssertTrue(app.buttons["catalog.suggestion.59719"].exists)
        XCTAssertTrue(app.buttons["catalog.showResults"].exists)
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(keyboard.frame.height, 100)
        XCTAssertLessThanOrEqual(app.buttons["catalog.suggestion.59719"].frame.maxY, keyboard.frame.minY + 1)
        let panel = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        panel.name = "winter-catalog-suggestions"
        panel.lifetime = .keepAlways
        add(panel)
        correction.tap()
        XCTAssertEqual(search.value as? String, "gizli anlarin yolcusu")
        XCTAssertTrue(app.buttons["catalog.book.59719"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["catalog.book.2208"].exists)
        XCTAssertFalse(app.staticTexts["Kitap bulunamadı"].exists)
    }

    func testWinterHomeSearchOpensReadyForTypingAndSubmitsCorrectedTerm() {
        let app = launch(screen: "home", winter: true)
        let shortcut = app.buttons["home.search"]
        XCTAssertTrue(shortcut.waitForExistence(timeout: 8))
        shortcut.tap()
        let search = app.textFields["catalog.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 6))
        waitForSoftwareKeyboard(app)
        search.typeText("gizli anlarin yolcusuu")
        let results = app.buttons["catalog.showResults"]
        XCTAssertTrue(results.waitForExistence(timeout: 6))
        if !results.isHittable { app.scrollViews["catalog.scroll"].swipeUp() }
        results.tap()
        XCTAssertEqual(search.value as? String, "gizli anlarin yolcusu")
        XCTAssertTrue(app.buttons["catalog.book.2208"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["catalog.correction"].exists)
    }

    func testWinterChangingQueryReplacesDirectoryAndClearsSuggestions() {
        let app = launch(screen: "catalog", winter: true)
        let search = app.textFields["catalog.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 6))
        search.tap()
        waitForSoftwareKeyboard(app)
        search.typeText("yarros rebecca")
        let author = app.buttons["catalog.author.rebecca-yarros"]
        XCTAssertTrue(author.waitForExistence(timeout: 6))
        clearSearch(app, field: search, suggestion: author)
        search.typeText("is bankasi")
        XCTAssertEqual(search.value as? String, "is bankasi")
        let publisher = app.buttons["catalog.publisher.turkiye-is-bankasi-kultur-yayinlari"]
        XCTAssertTrue(publisher.waitForExistence(timeout: 6))
        XCTAssertFalse(author.exists)
        clearSearch(app, field: search, suggestion: publisher)
    }

    private func clearSearch(_ app: XCUIApplication, field: XCUIElement, suggestion: XCUIElement) {
        let clear = app.buttons["catalog.clear"]
        XCTAssertTrue(clear.isHittable)
        clear.tap()
        let cleared = [suggestion, app.buttons["catalog.showResults"], clear].map {
            XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: $0)
        }
        XCTAssertEqual(XCTWaiter.wait(for: cleared, timeout: 4), .completed)
        let value = field.value as? String ?? ""
        XCTAssertTrue(value.isEmpty || value == field.placeholderValue)
        XCTAssertTrue(app.keyboards.firstMatch.exists)
    }

    private func waitForSoftwareKeyboard(_ app: XCUIApplication) {
        let welcome = app.buttons.matching(NSPredicate(format: "label IN %@", ["Continue", "Devam", "Sürdür"])).firstMatch
        if welcome.waitForExistence(timeout: 1.5), welcome.isHittable { welcome.tap() }
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 6))
    }

    private func launch(screen: String, largeText: Bool = false, winter: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-modern-parity-ui-fixture", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launchEnvironment["MODERN_PARITY_SCREEN"] = screen
        app.launchEnvironment["MODERN_PARITY_LARGE_TEXT"] = largeText ? "1" : "0"
        app.launchEnvironment["MODERN_PARITY_GUEST"] = "1"
        app.launchEnvironment["MODERN_PARITY_PLAY_AUDIO"] = "0"
        app.launchEnvironment["MODERN_PARITY_WINTER"] = winter ? "1" : "0"
        app.launch()
        XCTAssertTrue(app.otherElements["modern-parity-ready"].waitForExistence(timeout: 12))
        return app
    }
}

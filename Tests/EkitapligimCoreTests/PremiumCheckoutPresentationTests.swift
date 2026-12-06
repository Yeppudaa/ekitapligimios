import XCTest
@testable import EkitapligimCore

final class PremiumCheckoutPresentationTests: XCTestCase {
    private let monthly = "com.ekitapligim.app.premium.monthly"
    private let yearly = "com.ekitapligim.app.premium.yearly"

    func testYearlyPlanIsPreselectedLikeAndroid() {
        XCTAssertEqual(PremiumCheckoutPresentation.defaultSelection(in: PremiumProductCatalog.productIDs), yearly)
        XCTAssertEqual(PremiumCheckoutPresentation.defaultSelection(in: [PremiumProductCatalog.lifetimeID]),
                       PremiumProductCatalog.lifetimeID)
        XCTAssertNil(PremiumCheckoutPresentation.defaultSelection(in: []))
    }

    func testSelectionSurvivesReloadsAndFallsBackWhenThePlanDisappears() {
        XCTAssertEqual(PremiumCheckoutPresentation.resolvedSelection(monthly, in: PremiumProductCatalog.productIDs), monthly)
        XCTAssertEqual(PremiumCheckoutPresentation.resolvedSelection(monthly, in: [yearly]), yearly)
        XCTAssertEqual(PremiumCheckoutPresentation.resolvedSelection(nil, in: [monthly]), monthly)
    }

    func testPayButtonAndSummaryNameThePriceAndPlan() {
        let pay = PremiumCheckoutPresentation.payTitle(price: "₺240,00")
        XCTAssertTrue(pay.contains("₺240,00"))
        XCTAssertTrue(pay.contains("App Store"))
        XCTAssertTrue(PremiumCheckoutPresentation.selectedPackage("3 Aylık Premium").contains("3 Aylık Premium"))
    }

    func testRecurringPlansDiscloseRenewalAndLifetimePlansDoNot() {
        XCTAssertTrue(PremiumCheckoutPresentation.isRecurring(monthly))
        XCTAssertFalse(PremiumCheckoutPresentation.isRecurring(PremiumProductCatalog.lifetimeID))
        XCTAssertFalse(PremiumCheckoutPresentation.isRecurring(PremiumProductCatalog.vipID))
        XCTAssertNotEqual(PremiumCheckoutPresentation.billingNote(for: monthly),
                          PremiumCheckoutPresentation.billingNote(for: PremiumProductCatalog.lifetimeID))
    }

    func testPurchaseStatesMapToTheOrderStatusCard() {
        XCTAssertEqual(PremiumCheckoutPresentation.status(for: .purchasing(productID: monthly))?.tone, .progress)
        XCTAssertEqual(PremiumCheckoutPresentation.status(for: .pending)?.tone, .progress)
        let paid = PremiumCheckoutPresentation.status(for: .purchased(productID: monthly, expiration: nil))
        let vip = PremiumCheckoutPresentation.status(for: .purchased(productID: PremiumProductCatalog.vipID, expiration: nil))
        XCTAssertEqual(paid?.tone, .success)
        XCTAssertNotEqual(paid?.detail, vip?.detail)
        XCTAssertEqual(PremiumCheckoutPresentation.status(for: .restored)?.tone, .success)
        let failed = PremiumCheckoutPresentation.status(for: .failed(message: "Kart reddedildi"))
        XCTAssertEqual(failed?.tone, .failure)
        XCTAssertEqual(failed?.detail, "Kart reddedildi")
        XCTAssertNil(PremiumCheckoutPresentation.status(for: .loading))
        XCTAssertNil(PremiumCheckoutPresentation.status(for: .available(products: [])))
    }

    func testEveryCheckoutTextIsLocalized() {
        let keys = ["checkout.badge", "checkout.summary", "checkout.total", "checkout.selectedPackage", "checkout.pay",
                    "checkout.renews", "checkout.oneTime", "checkout.secure", "checkout.signIn", "checkout.selected",
                    "status.verifying.title", "status.verifying.detail", "status.pending.title", "status.pending.detail",
                    "status.paid.title", "status.paid.detail", "status.paid.vip", "status.restored.title",
                    "status.restored.detail", "status.failed.title", "status.retry"]
        for key in keys {
            XCTAssertNotEqual(PremiumDesignL10n.text(key), key, key)
        }
        XCTAssertNotEqual(VipL10n.text("vipLoadingPrice"), "vipLoadingPrice")
    }
}

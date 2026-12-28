import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import EkitapligimCore

final class IyzicoCheckoutTests: XCTestCase {
    private let catalogJSON = """
    {"plans":[
      {"id":1,"code":"aylik","title":"✨ 1 Aylık Premium","amount_minor":10000,"length_unit":"month","length_amount":1,"can_purchase":true,"active":false,"ends_at":0},
      {"id":2,"code":"ucaylik","title":"✨ 3 Aylık Premium","amount_minor":24000,"length_unit":"month","length_amount":3,"can_purchase":true,"active":false,"ends_at":0},
      {"id":6,"code":"vip_destekci","title":"VIP Destekçi Üyeliği","amount_minor":500000,"length_unit":"","length_amount":0,"can_purchase":true,"active":false,"ends_at":0}
    ],"order":{"reference":"ref-1","plan_id":2,"status":"open","expires_in":1800,"title":"✨ 3 Aylık Premium","amount_minor":24000,
      "checkout_url":"https://cpp.iyzipay.com/?token=abc","sandbox":false},
     "checkout_ready":true,"ready":true}
    """

    func testCatalogMatchesTheServerContract() throws {
        let catalog = try IyzicoCheckoutRepository.parseCatalog(Data(catalogJSON.utf8))
        XCTAssertEqual(catalog.plans.map(\.code), ["aylik", "ucaylik", "vip_destekci"])
        XCTAssertEqual(catalog.plans[1].displayTitle, "3 Aylık Premium")
        XCTAssertEqual(catalog.membershipPlans.map(\.id), [1, 2])
        XCTAssertEqual(catalog.vipSupporterPlan?.id, 6)
        XCTAssertEqual(catalog.order?.status, .open)
        XCTAssertEqual(catalog.order?.checkoutURL?.absoluteString, "https://cpp.iyzipay.com/?token=abc")
        XCTAssertTrue(catalog.checkoutReady)
    }

    /// The guest response captured from https://ekitapligim.com/iyzico/mobil on 2026-12-06.
    func testTheLiveGuestCatalogParses() throws {
        let live = #"{"plans":[{"id":1,"code":"aylik","title":"\u2728 1 Ayl\u0131k Premium","amount_minor":10000,"length_unit":"month","length_amount":1,"can_purchase":false,"active":false,"ends_at":0},{"id":2,"code":"ucaylik","title":"\u2728 3 Ayl\u0131k Premium","amount_minor":24000,"length_unit":"month","length_amount":3,"can_purchase":false,"active":false,"ends_at":0},{"id":3,"code":"altiaylik","title":"\u2728 6 Ayl\u0131k Premium","amount_minor":40000,"length_unit":"month","length_amount":6,"can_purchase":false,"active":false,"ends_at":0},{"id":4,"code":"yillik","title":"\u2728 1 Y\u0131ll\u0131k Premium","amount_minor":75000,"length_unit":"year","length_amount":1,"can_purchase":false,"active":false,"ends_at":0},{"id":5,"code":"vip","title":"\u2728 S\u0131n\u0131rs\u0131z Premium","amount_minor":250000,"length_unit":"","length_amount":0,"can_purchase":false,"active":false,"ends_at":0},{"id":6,"code":"vip_destekci","title":"VIP Destek\u00e7i \u00dcyeli\u011fi","amount_minor":500000,"length_unit":"","length_amount":0,"can_purchase":false,"active":false,"ends_at":0}],"order":null,"checkout_ready":true,"ready":false}"#
        let catalog = try IyzicoCheckoutRepository.parseCatalog(Data(live.utf8))
        XCTAssertEqual(catalog.plans.map(\.code), ["aylik", "ucaylik", "altiaylik", "yillik", "vip", "vip_destekci"])
        XCTAssertEqual(catalog.plans.map(\.amountMinor), [10000, 24000, 40000, 75000, 250000, 500000])
        XCTAssertTrue(catalog.checkoutReady)
        XCTAssertNil(catalog.order)
        XCTAssertFalse(catalog.plans.contains { $0.canPurchase }, "Guests cannot buy until they sign in.")
        let offers = PremiumOffer.plans(appStore: [], card: catalog)
        XCTAssertEqual(offers.map(\.code), ["aylik", "ucaylik", "altiaylik", "yillik", "vip"])
        XCTAssertEqual(offers.map(\.price), ["₺100,00", "₺240,00", "₺400,00", "₺750,00", "₺2.500,00"])
        XCTAssertEqual(PremiumOffer.vipSupporter(appStore: nil, card: catalog)?.price, "₺5.000,00")
    }

    func testAnOpenOrderWithAForeignPaymentURLIsRejected() {
        for url in ["https://evil.example/?token=abc", "http://cpp.iyzipay.com/?token=abc",
                    "https://sandbox-cpp.iyzipay.com/?token=abc", "https://cpp.iyzipay.com/pay?token=abc",
                    "https://cpp.iyzipay.com/?token=", "https://cpp.iyzipay.com?token=abc&token=xyz"] {
            let json = catalogJSON.replacingOccurrences(of: "https://cpp.iyzipay.com/?token=abc", with: url)
            XCTAssertThrowsError(try IyzicoCheckoutRepository.parseCatalog(Data(json.utf8)), url)
        }
        XCTAssertTrue(IyzicoCheckoutPolicy.isCheckoutURL(URL(string: "https://sandbox-cpp.iyzipay.com/?token=t")!, sandbox: true))
        XCTAssertTrue(IyzicoCheckoutPolicy.isCheckoutURL(URL(string: "https://api.iyzipay.com/checkoutform/x")!, sandbox: false))
    }

    func testHostedCheckoutOrderAcceptsIyzicoURLWithoutASlashBeforeTheQuery() throws {
        // Iyzico's documented paymentPageUrl has this form. PHP accepts it as the root path.
        for (host, sandbox) in [("cpp.iyzipay.com", false), ("sandbox-cpp.iyzipay.com", true)] {
            let rawURL = "https://\(host)?token=synthetic-iyzico-token&lang=tr"
            let order = try IyzicoCheckoutRepository.parseOrder([
                "reference": "test-order", "plan_id": 2, "status": "open", "title": "Premium",
                "amount_minor": 24000, "checkout_url": rawURL, "sandbox": sandbox
            ])
            XCTAssertEqual(order.checkoutURL?.absoluteString, rawURL)
            XCTAssertEqual(order.status, .open)
        }
    }

    func testExpiredPaidOrderIsHiddenOnceItsPlanEnds() {
        let paid = IyzicoOrder(reference: "old", status: .paid, title: "3 Aylık", amountMinor: 24000, planID: 2)
        let inactive = IyzicoCatalog(plans: [plan(2, active: false)], order: paid, checkoutReady: true)
        let active = IyzicoCatalog(plans: [plan(2, active: true)], order: paid, checkoutReady: true)
        XCTAssertNil(inactive.visibleOrder)
        XCTAssertEqual(active.visibleOrder, paid)
    }

    func testOffersPairWebsitePlansWithTheirAppStoreProducts() throws {
        let card = try IyzicoCheckoutRepository.parseCatalog(Data(catalogJSON.utf8))
        let store = [StoreProduct(id: "com.ekitapligim.app.premium.yearly", displayName: "Yıllık", displayPrice: "₺899,99"),
                     StoreProduct(id: "com.ekitapligim.app.premium.monthly", displayName: "Aylık", displayPrice: "₺129,99"),
                     StoreProduct(id: PremiumProductCatalog.vipID, displayName: "VIP", displayPrice: "₺6.499,99")]
        let offers = PremiumOffer.plans(appStore: store, card: card)
        XCTAssertEqual(offers.map(\.code), ["aylik", "ucaylik", "yillik"])
        XCTAssertEqual(offers[0].price, "₺100,00", "The website price leads.")
        XCTAssertEqual(offers[0].appStore?.displayPrice, "₺129,99")
        XCTAssertNil(offers[1].appStore, "No App Store product: card only.")
        XCTAssertNil(offers[2].card, "No website plan: App Store only.")
        XCTAssertEqual(offers[2].price, "₺899,99")
        XCTAssertEqual(offers.map(\.dailyDownloads), [10, 15, 25], "Same daily download limits as Android.")
        XCTAssertNil(PremiumOffer.vipSupporter(appStore: nil, card: card)?.dailyDownloads,
                     "VIP Destekçi is not a plan card.")
        XCTAssertEqual(PremiumOffer.resolvedSelection(nil, in: offers), "yillik")
        XCTAssertEqual(PremiumOffer.resolvedSelection("aylik", in: offers), "aylik")
        XCTAssertEqual(PremiumOffer.resolvedSelection("gone", in: offers), "yillik")
        let vip = PremiumOffer.vipSupporter(appStore: store[2], card: card)
        XCTAssertEqual(vip?.card?.id, 6)
        XCTAssertEqual(vip?.appStore?.id, PremiumProductCatalog.vipID)
        XCTAssertTrue(PremiumOffer.plans(appStore: [], card: nil).isEmpty)
        XCTAssertNil(PremiumOffer.vipSupporter(appStore: nil, card: nil))
        XCTAssertEqual(PremiumOffer.productID(for: "vip"), PremiumProductCatalog.lifetimeID)
        XCTAssertTrue(PremiumOffer.cardTitle(price: "₺100,00").contains("₺100,00"))
        XCTAssertTrue(PremiumOffer.appStoreTitle(price: "₺129,99").contains("App Store"))
    }

    func testAmountsUseTurkishFormatting() {
        XCTAssertEqual(IyzicoCheckoutPolicy.lira(24000), "₺240,00")
        XCTAssertEqual(IyzicoCheckoutPolicy.lira(500000), "₺5.000,00")
        XCTAssertEqual(IyzicoCheckoutPolicy.lira(123456789), "₺1.234.567,89")
        XCTAssertEqual(IyzicoCheckoutPolicy.payAmount(10005), "100,05 ₺")
        XCTAssertTrue(IyzicoCheckoutPolicy.payTitle(24000).contains("240,00 ₺"))
    }

    func testPaymentPageNavigationMatchesAndroid() {
        let endpoint = URL(string: "https://ekitapligim.com/iyzico/mobil")!
        func decide(_ url: String, main: Bool = true) -> IyzicoCheckoutPolicy.NavigationDecision {
            IyzicoCheckoutPolicy.navigation(to: URL(string: url)!, endpoint: endpoint, isMainFrame: main)
        }
        XCTAssertEqual(decide("https://ekitapligim.com/iyzico/mobil-sonuc"), .returned)
        XCTAssertEqual(decide("https://ekitapligim.com/iyzico/mobil-sonuc/"), .returned)
        XCTAssertEqual(decide("https://ekitapligim.com/iyzico/donus?ref=x"), .allow)
        XCTAssertEqual(decide("https://ekitapligim.com/account/"), .block)
        XCTAssertEqual(decide("https://bank.example/3ds"), .allow)
        XCTAssertEqual(decide("http://bank.example/3ds"), .block)
        XCTAssertEqual(decide("about:blank", main: false), .allow)
        XCTAssertEqual(decide("https://ekitapligim.com/anything", main: false), .block)
        XCTAssertEqual(decide("https://www.ekitapligim.com/iyzico/mobil-sonuc"), .returned)
        XCTAssertEqual(decide("https://ekitapligim.com/iyzico/mobil-sonuc", main: false), .returned)
        XCTAssertEqual(decide("https://ekitapligim.com:8443/iyzico/donus"), .block)
    }

    func testErrorsUseTheAndroidWording() {
        XCTAssertTrue(IyzicoCheckoutError.server(code: "login_required", message: nil).requiresLogin)
        XCTAssertEqual(IyzicoCheckoutError.server(code: "invalid_buyer", message: "Cep telefonu").userMessage, "Cep telefonu")
        XCTAssertTrue(IyzicoCheckoutError.server(code: "payment_unresolved", message: nil).invalidatesSelection)
        XCTAssertFalse(IyzicoCheckoutError.network.invalidatesSelection)
        for key in ["error.login", "error.account", "error.buyer", "error.planChanged", "error.unresolved",
                    "error.unavailable", "error.generic", "checkout.pay", "notice.notConfirmed",
                    "term.month", "term.lifetime"] {
            XCTAssertNotEqual(IyzicoL10n.text(key), key, key)
        }
    }

    func testMembershipUsesAuthenticatedFormOnSeparateEndpoint() async throws {
        let site = try XCTUnwrap(URL(string: "https://ekitapligim.com"))
        let service = IyzicoCheckoutRepository(webBaseURL: site, tokens: FakeTokens(), refresh: { _ in })
        let request = try service.makeRequest(token: "ms_at_x",
            body: ["operation": "subscription_status", "subscription_id": "37"], membership: true)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.absoluteString, "https://ekitapligim.com/iyzico/mobil-abonelik")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer ms_at_x")
        XCTAssertNil(request.value(forHTTPHeaderField: "Cookie"))
        XCTAssertEqual(String(decoding: request.httpBody ?? Data(), as: UTF8.self), "operation=subscription_status&subscription_id=37")
        let plan = IyzicoPlan(id: 1, code: "aylik", title: "Test", amountMinor: 10000, lengthUnit: "month",
                              lengthAmount: 1, canPurchase: true, active: false, endsAt: 0)
        do {
            _ = try await service.start(account: "fixture-only", plan: plan, clientKey: "test", buyer: [:])
            XCTFail("Renewing plans must never use the one-time route")
        } catch let error as IyzicoCheckoutError {
            XCTAssertEqual(error.code, "plan_unavailable")
        }
    }

    func testRequestsAreBoundToTheEndpointAndBearer() throws {
        let repository = IyzicoCheckoutRepository(webBaseURL: URL(string: "https://ekitapligim.com/")!,
                                                  tokens: FakeTokens(), refresh: { _ in })
        XCTAssertEqual(repository.endpoint.absoluteString, "https://ekitapligim.com/iyzico/mobil")
        let request = try repository.makeRequest(token: "ms_at_x", body: ["name": "Ayşe Nur", "plan_id": "2"])
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer ms_at_x")
        XCTAssertEqual(String(decoding: request.httpBody ?? Data(), as: UTF8.self), "name=Ay%C5%9Fe+Nur&plan_id=2")
        XCTAssertThrowsError(try repository.makeRequest(token: "other", body: nil))
        let foreign = IyzicoCheckoutRepository(webBaseURL: URL(string: "https://evil.example/")!, tokens: FakeTokens(), refresh: { _ in })
        XCTAssertThrowsError(try foreign.makeRequest(token: nil, body: nil))
    }

    @MainActor
    func testHostedURLFromStartOpensAndServerStatusAloneControlsMembership() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [IyzicoStartFixtureProtocol.self]
        let endpoint = try XCTUnwrap(URL(string: "https://ekitapligim.com/"))
        let service = IyzicoCheckoutRepository(webBaseURL: endpoint, tokens: FakeTokens(), refresh: { _ in
            XCTFail("The checkout fixture accepts the current bearer")
        }, session: URLSession(configuration: configuration))
        var membershipSyncs: [Bool] = []
        let controller = IyzicoCheckoutController(service: service) { vip in
            membershipSyncs.append(vip)
            return true
        }
        controller.activate(account: "deniz")
        await controller.refresh(reportFailure: true)
        controller.choose(try XCTUnwrap(controller.state.catalog?.plans.first))
        await controller.submit(billing)
        XCTAssertEqual(controller.state.openedOrder?.checkoutURL?.absoluteString, IyzicoStartFixtureProtocol.hostedURL)
        XCTAssertTrue(membershipSyncs.isEmpty)

        await controller.closePayment(returned: true)
        XCTAssertNil(controller.state.openedOrder)
        XCTAssertEqual(controller.state.resultOrder?.status, .pending)
        XCTAssertTrue(membershipSyncs.isEmpty, "The callback cannot activate a membership")

        await controller.checkOrder()
        XCTAssertEqual(controller.state.resultOrder?.status, .paid)
        XCTAssertEqual(controller.state.membershipSynced, true)
        XCTAssertEqual(membershipSyncs, [true])
    }

    @MainActor
    func testPurchaseOpensThePaymentPageAndPaidOrderSyncsMembership() async {
        let service = FakeService()
        var syncs: [Bool] = []
        let controller = IyzicoCheckoutController(service: service) { vip in syncs.append(vip); return true }
        controller.activate(account: "deniz")
        await controller.refresh(reportFailure: true)
        let offer = controller.state.catalog!.plans[1]
        XCTAssertTrue(controller.choose(offer))
        XCTAssertEqual(controller.state.draftPlan, offer)
        await controller.submit(billing)
        XCTAssertNil(controller.state.draftPlanID)
        XCTAssertEqual(controller.state.openedOrder?.reference, "ref-new")
        XCTAssertEqual(service.starts.first?.buyer["name"], "Deniz")

        await service.set(status: "paid", activePlan: 2)
        await controller.closePayment(returned: true)
        XCTAssertNil(controller.state.openedOrder)
        XCTAssertEqual(controller.state.resultOrder?.status, .paid)
        XCTAssertEqual(controller.state.membershipSynced, true)
        XCTAssertEqual(syncs, [false])
        await controller.refresh(reportFailure: false)
        XCTAssertEqual(syncs, [false], "A paid order is synchronised once.")
    }

    @MainActor
    func testFailedStartKeepsTheFormAndTheSameClientKey() async {
        let service = FakeService()
        let controller = IyzicoCheckoutController(service: service) { _ in true }
        controller.activate(account: "deniz")
        await controller.refresh(reportFailure: true)
        controller.choose(controller.state.catalog!.plans[1])
        await service.failNextStart(.network)
        await controller.submit(billing)
        XCTAssertNotNil(controller.state.draftPlan)
        XCTAssertNotNil(controller.state.error)
        await controller.submit(billing)
        XCTAssertEqual(Set(service.starts.map(\.clientKey)).count, 1)
        XCTAssertNotNil(controller.state.openedOrder)
    }

    @MainActor
    func testPaidResultSurvivesMembershipPropagationDelay() async throws {
        let service = FakeService()
        var membershipActive = false
        let controller = IyzicoCheckoutController(service: service) { _ in membershipActive }
        controller.activate(account: "deniz")
        await controller.refresh(reportFailure: true)
        controller.choose(try XCTUnwrap(controller.state.catalog?.plans.first))
        await controller.submit(billing)
        service.set(status: "paid", activePlan: 0)

        await controller.closePayment(returned: true)
        XCTAssertEqual(controller.state.resultOrder?.status, .paid)
        XCTAssertEqual(controller.state.membershipSynced, false)
        membershipActive = true
        await controller.retryMembershipSync()
        XCTAssertEqual(controller.state.membershipSynced, true)
    }

    @MainActor
    func testProviderRetryReloadsTheSameURLWithoutStartingANewOrder() async throws {
        let service = FakeService()
        let controller = IyzicoCheckoutController(service: service) { _ in false }
        controller.activate(account: "deniz")
        await controller.refresh(reportFailure: true)
        controller.choose(try XCTUnwrap(controller.state.catalog?.plans.first))
        await controller.submit(billing)
        let initialURL = try XCTUnwrap(controller.state.openedOrder?.checkoutURL)
        let initialAttempt = controller.state.paymentPageAttempt
        controller.paymentPageFailed()

        await controller.checkOrder(resume: true)
        XCTAssertEqual(controller.state.openedOrder?.checkoutURL, initialURL)
        XCTAssertGreaterThan(controller.state.paymentPageAttempt, initialAttempt)
        XCTAssertFalse(controller.state.providerPageFailed)
        XCTAssertEqual(service.starts.count, 1)
    }

    @MainActor
    func testCheckingDuringBankChallengeKeepsThePageUntilTheFinalResult() async throws {
        let service = FakeService()
        var membershipSyncs = 0
        let controller = IyzicoCheckoutController(service: service) { _ in membershipSyncs += 1; return true }
        controller.activate(account: "deniz")
        await controller.refresh(reportFailure: true)
        controller.choose(try XCTUnwrap(controller.state.catalog?.plans.first))
        await controller.submit(billing)

        service.set(status: "checking", activePlan: 0)
        await controller.poll()
        XCTAssertNotNil(controller.state.openedOrder)
        XCTAssertEqual(membershipSyncs, 0)

        service.set(status: "failed", activePlan: 0)
        await controller.poll()
        XCTAssertNil(controller.state.openedOrder)
        XCTAssertEqual(controller.state.resultOrder?.status, .failed)
        XCTAssertEqual(membershipSyncs, 0)
    }

    @MainActor
    func testStalePriceClosesTheFormAndGuestsAreSentToLogin() async {
        let service = FakeService()
        let controller = IyzicoCheckoutController(service: service) { _ in true }
        controller.activate(account: nil)
        await controller.refresh(reportFailure: true)
        XCTAssertFalse(controller.choose(controller.state.catalog!.plans[0]))

        controller.activate(account: "deniz")
        await controller.refresh(reportFailure: true)
        controller.choose(controller.state.catalog!.plans[1])
        await service.failNextStart(.server(code: "price_changed", message: nil))
        await controller.submit(billing)
        XCTAssertNil(controller.state.draftPlanID)
        XCTAssertEqual(controller.state.error, IyzicoCheckoutError.server(code: "price_changed", message: nil).userMessage)
    }

    @MainActor
    func testRestoreRechecksCardOrdersAndReloadsTheMembership() async {
        let service = FakeService()
        var syncs = 0
        let controller = IyzicoCheckoutController(service: service) { _ in syncs += 1; return true }
        await controller.restore()
        XCTAssertEqual(syncs, 0, "Guests have nothing to restore.")
        controller.activate(account: "deniz")
        await controller.restore()
        XCTAssertEqual(syncs, 1)
        XCTAssertNotNil(controller.state.catalog)
    }

    @MainActor
    func testSwitchingAccountsDropsThePreviousOrder() async {
        let service = FakeService()
        let controller = IyzicoCheckoutController(service: service) { _ in true }
        controller.activate(account: "deniz")
        await controller.refresh(reportFailure: true)
        controller.choose(controller.state.catalog!.plans[1])
        await controller.submit(billing)
        controller.activate(account: "other")
        XCTAssertNil(controller.state.catalog)
        XCTAssertNil(controller.state.openedOrder)
        XCTAssertNil(controller.state.draftPlanID)
    }

    private let billing: [IyzicoBillingField: String] = [
        .name: "Deniz", .surname: "Yılmaz", .phone: "05350000000", .city: "İstanbul", .country: "Türkiye",
        .address: "Örnek Mahallesi 12"
    ]

    private func plan(_ id: Int, active: Bool) -> IyzicoPlan {
        IyzicoPlan(id: id, code: "ucaylik", title: "3 Aylık", amountMinor: 24000, lengthUnit: "month", lengthAmount: 3,
                   canPurchase: !active, active: active, endsAt: 0)
    }
}

private struct FakeTokens: SessionTokenManaging {
    func accessToken() async throws -> String? { "ms_at_x" }
    func loadSession() async throws -> Session? { Session(accessToken: "ms_at_x", refreshToken: nil, username: "deniz") }
    func save(session: Session) async throws {}
    func clear() async throws {}
    func replaceSession(_ session: Session?, ifMatching expected: Session) async throws -> Bool { true }
}

private final class IyzicoStartFixtureProtocol: URLProtocol, @unchecked Sendable {
    static let hostedURL = "https://cpp.iyzipay.com?token=synthetic-checkout&lang=tr"
    private static let lock = NSLock()
    private static var checks = 0

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                                             headerFields: ["Content-Type": "application/json"]) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        XCTAssertEqual(url.path, "/iyzico/mobil")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer ms_at_x")
        XCTAssertNil(request.value(forHTTPHeaderField: "Cookie"))
        var order: [String: Any]?
        if request.httpMethod == "POST" {
            let body = formBody()
            let status: String
            if body == "operation=status" {
                status = Self.lock.withLock {
                    Self.checks += 1
                    return Self.checks == 1 ? "pending" : "paid"
                }
            } else {
                XCTAssertTrue(body.contains("plan_id=6"))
                XCTAssertTrue(body.contains("amount_minor=500000"))
                XCTAssertTrue(body.contains("client_key="))
                status = "open"
            }
            order = ["reference": "test-vip", "plan_id": 6, "status": status,
                     "title": "VIP", "amount_minor": 500000, "sandbox": false]
            if status == "open" { order?["checkout_url"] = Self.hostedURL }
        } else {
            Self.lock.withLock { Self.checks = 0 }
        }
        let paid = order?["status"] as? String == "paid"
        let plan: [String: Any] = ["id": 6, "code": "vip_destekci", "title": "VIP", "amount_minor": 500000,
                                    "length_unit": "", "length_amount": 0, "can_purchase": !paid, "active": paid, "ends_at": 0]
        let payload: [String: Any] = ["plans": [plan], "checkout_ready": true, "order": order as Any? ?? NSNull()]
        do {
            let data = try JSONSerialization.data(withJSONObject: payload)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    private func formBody() -> String {
        if let data = request.httpBody { return String(decoding: data, as: UTF8.self) }
        guard let stream = request.httpBodyStream else { return "" }
        stream.open()
        defer { stream.close() }
        var data = Data(), buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(contentsOf: buffer.prefix(count))
        }
        return String(decoding: data, as: UTF8.self)
    }
}

@MainActor
private final class FakeService: IyzicoCheckoutServing, @unchecked Sendable {
    nonisolated let endpoint = URL(string: "https://ekitapligim.com/iyzico/mobil")!
    private(set) var starts: [(clientKey: String, buyer: [String: String])] = []
    private var order: IyzicoOrder?
    private var activePlan = 0
    private var nextFailure: IyzicoCheckoutError?

    func set(status: String, activePlan: Int) {
        if let order {
            self.order = IyzicoOrder(reference: order.reference, status: IyzicoOrderStatus(rawValue: status)!,
                                     title: order.title, amountMinor: order.amountMinor, planID: order.planID)
        }
        self.activePlan = activePlan
    }

    func failNextStart(_ error: IyzicoCheckoutError) { nextFailure = error }

    nonisolated func catalog(account: String?, checkPayment: Bool) async throws -> IyzicoCatalog {
        await snapshot(account: account)
    }

    private func snapshot(account: String?) -> IyzicoCatalog {
        let plans = [(1, "aylik", Int64(10000)), (2, "ucaylik", Int64(24000)), (6, "vip_destekci", Int64(500000))].map {
            IyzicoPlan(id: $0.0, code: $0.1, title: "✨ Plan \($0.0)", amountMinor: $0.2, lengthUnit: "month",
                       lengthAmount: 1, canPurchase: account != nil && activePlan != $0.0, active: activePlan == $0.0, endsAt: 0)
        }
        return IyzicoCatalog(plans: plans, order: account == nil ? nil : order, checkoutReady: true)
    }

    nonisolated func start(account: String, plan: IyzicoPlan, clientKey: String, buyer: [String: String]) async throws -> IyzicoOrder {
        try await record(plan: plan, clientKey: clientKey, buyer: buyer)
    }

    private func record(plan: IyzicoPlan, clientKey: String, buyer: [String: String]) throws -> IyzicoOrder {
        starts.append((clientKey, buyer))
        if let failure = nextFailure {
            nextFailure = nil
            throw failure
        }
        let created = IyzicoOrder(reference: "ref-new", status: .open, title: plan.title, amountMinor: plan.amountMinor,
                                  checkoutURL: URL(string: "https://cpp.iyzipay.com/?token=t"), expiresIn: 1800, planID: plan.id)
        order = created
        return created
    }
}

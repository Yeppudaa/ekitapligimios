import XCTest
@testable import EkitapligimCore

final class IyzicoMembershipTests: XCTestCase {
    private let buyer: [IyzicoBillingField: String] = [.name: "  Test ", .surname: "Reader", .city: "Ankara", .phone: "05xx"]
    private func options(_ mode: String? = nil, blocked: Bool = false, price: Int = 75000, source: Int = 17) throws -> MembershipOptions {
        try JSONDecoder().decode(MembershipOptions.self, from: optionsData(mode, blocked: blocked, price: price, source: source))
    }

    func testTermMatchingAndSinglePaymentIsolation() throws {
        for plan in [plan88(1, "aylik", 1), plan88(2, "ucaylik", 3), plan88(3, "altiaylik", 6), annual88, plan88(4, "yillik", 12)] {
            XCTAssertTrue(plan.isSubscription)
            XCTAssertFalse(plan.isSinglePayment)
        }
        for plan in [plan88(5, "vip", 0, ""), plan88(6, "vip_destekci", 0, "")] {
            XCTAssertTrue(plan.isSinglePayment)
            XCTAssertFalse(plan.isSubscription)
            XCTAssertThrowsError(try options().quote(for: plan))
        }
        XCTAssertFalse(plan88(1, "aylik", 3).isSubscription)
        XCTAssertFalse(plan88(1, "vip", 0, "").isSinglePayment)
    }

    func testNewSubscriptionFieldsAndConsent() throws {
        let quote = try options().quote(for: annual88)
        XCTAssertThrowsError(try quote.checkoutFields(buyer, recurring: false, payNow: true))
        XCTAssertThrowsError(try quote.checkoutFields([:], recurring: true, payNow: false))
        XCTAssertThrowsError(try options(blocked: true).quote(for: annual88))
        let fields = try quote.checkoutFields(buyer, recurring: true, payNow: false)
        XCTAssertEqual(fields, ["operation":"subscription_start", "subscription_plan":"4", "expected_minor":"75000",
                                "accept_recurring":"1", "name":"Test", "surname":"Reader", "city":"Ankara", "phone":"05xx"])
    }

    func testUpgradeRequiresFreshMatchingTermAndSeparateConsents() throws {
        let stop = try options("stop").quote(for: annual88)
        XCTAssertThrowsError(try stop.stopFields(confirmed: false))
        XCTAssertEqual(try stop.stopFields(confirmed: true)["confirm_stop"], "1")
        XCTAssertThrowsError(try stop.checkoutFields(buyer, recurring: true, payNow: true))
        let next = try options("iyzico").quote(for: annual88)
        XCTAssertTrue(next.matches(stop, afterStop: true))
        XCTAssertFalse(try options("iyzico", source: 29).quote(for: annual88).matches(stop, afterStop: true))
        XCTAssertThrowsError(try options("iyzico", price: 1).quote(for: annual88))
        XCTAssertThrowsError(try options("other").quote(for: annual88))
        XCTAssertThrowsError(try next.checkoutFields(buyer, recurring: true, payNow: false))
        let fields = try next.checkoutFields(buyer, recurring: true, payNow: true)
        XCTAssertEqual(fields["operation"], "upgrade_start")
        XCTAssertEqual(fields["change_source"], "17")
        XCTAssertEqual(fields["change_timing"], "pay_now")
        XCTAssertEqual(fields["source_plan"], "1")
        XCTAssertEqual(fields["confirm_now"], "1")
        XCTAssertNil(fields["confirm_stop"])
    }

    func testMembershipManagementCannotMutateArchivedOrUnconfirmedRows() throws {
        let data = centerData88()
        let center = try JSONDecoder().decode(MembershipCenter.self, from: data)
        let item = try XCTUnwrap(center.items.first)
        XCTAssertThrowsError(try item.fields(for: .stop))
        XCTAssertEqual(try item.fields(for: .stop, confirmed: true)["expected_status"], "ACTIVE")
        XCTAssertEqual(try item.fields(for: .card)["paid_until"], "100")
        XCTAssertEqual(try item.fields(for: .refresh)["subscription_id"], "73")
        let old = try XCTUnwrap(JSONDecoder().decode(MembershipCenter.self, from: centerData88(archive: true)).items.first)
        XCTAssertThrowsError(try old.fields(for: .card))
        XCTAssertThrowsError(try old.fields(for: .stop, confirmed: true))
        XCTAssertEqual(MembershipHistoryQuery(type: "abonelik", channel: "iyzico", page: -5).fields,
                       ["operation":"membership_center", "tur":"abonelik", "kaynak":"iyzico", "sayfa":"1"])
    }

    func testProviderFormBindsPriceAndSubscriptionAndRestrictsReturn() throws {
        XCTAssertThrowsError(try MembershipForm(data: formData88, cardID: 77))
        XCTAssertThrowsError(try MembershipForm(data: formData88, plan: plan88(1, "aylik", 1)))
        XCTAssertThrowsError(try MembershipForm(data: Data(#"{"subscription_id":73,"checkout_html":"<html>"}"#.utf8), cardID: 73))
        XCTAssertTrue(try MembershipForm(data: formData88, cardID: 73).cardUpdate)
        let endpoint = try XCTUnwrap(URL(string: "https://ekitapligim.com/iyzico/mobil-abonelik"))
        func decide(_ path: String, main: Bool = true) throws -> IyzicoCheckoutPolicy.NavigationDecision {
            MembershipForm.navigation(to: try XCTUnwrap(URL(string: path)), endpoint: endpoint, main: main)
        }
        XCTAssertEqual(try decide(endpoint.absoluteString), .allow)
        XCTAssertEqual(try decide("https://ekitapligim.com/abonelik-ve-odemeler/donus/"), .allow)
        XCTAssertEqual(try decide("https://ekitapligim.com/iyzico/mobil-sonuc"), .returned)
        XCTAssertEqual(try decide("https://ekitapligim.com/iyzico/mobil-sonuc", main: false), .block)
        XCTAssertEqual(try decide("https://ekitapligim.com/login"), .block)
        XCTAssertEqual(try decide("http://bank.example/"), .block)
        XCTAssertEqual(try decide("file:///etc"), .block)
    }

    @MainActor func testVerificationAndAccountChange() async throws {
        let service = try MemberFixture88()
        var sync = 0
        let controller = IyzicoMembershipController(service: service) { sync += 1; return true }
        controller.activate(account: "A")
        await controller.choose(annual88)
        await controller.submit(buyer, recurring: true, payNow: false)
        guard case .provider = controller.state.screen else { return XCTFail("Expected verified form") }
        await controller.check()
        XCTAssertEqual(sync, 0)
        controller.resume()
        await controller.check()
        XCTAssertEqual(sync, 1)
        guard case .result(_, "member.verified", _) = controller.state.screen else { return XCTFail("Not verified") }
        controller.activate(account: "B")
        XCTAssertNil(controller.state.screen)
        XCTAssertNil(controller.state.center)
    }

    @MainActor func testStopAndCardFlowRefreshesServerWithoutGrantingAccess() async throws {
        let service = try MemberFixture88()
        let controller = IyzicoMembershipController(service: service) { true }
        controller.activate(account: "A")
        await controller.showCenter()
        let item = try XCTUnwrap(controller.state.center?.items.first)
        await controller.manage(item, action: .card)
        guard case .provider(let form) = controller.state.screen else { return XCTFail("Expected card form") }
        XCTAssertTrue(form.cardUpdate)
        await controller.check(returned: true)
        guard case .center = controller.state.screen else { return XCTFail("Did not return to center") }
        await controller.manage(item, action: .stop, confirmed: true)
        XCTAssertNotNil(controller.state.notice)
        let requests = await service.requests
        XCTAssertEqual(requests, ["membership_center","membership_card","membership_center","membership_stop","membership_center"])
    }
}

private func plan88(_ id: Int, _ code: String, _ length: Int, _ unit: String = "month") -> IyzicoPlan {
    .init(id: id, code: code, title: "Premium", amountMinor: 75000, lengthUnit: unit, lengthAmount: length,
          canPurchase: true, active: false, endsAt: 0)
}
private let annual88 = plan88(4, "yillik", 1, "year")
private func optionsData(_ mode: String?, blocked: Bool = false, price: Int = 75000, source: Int = 17) -> Data {
    let term = mode.map { #"{"plan":1,"source":\#(source),"end":12345,"mode":"\#($0)","title":"1 Ay"}"# } ?? "null"
    return Data(#"{"current":\#(term),"targets":[{"id":4,"amount_minor":\#(price)}],"blocked":\#(blocked)}"#.utf8)
}
private func centerData88(archive: Bool = false) -> Data {
    Data(#"{"membership":{"active":true,"title":"Premium"},"items":[{"id":73,"status":"ACTIVE","title":"Premium","label":"Active","created":1,"until":100,"next":100,"scheduled":0,"archive":\#(archive),"refresh":true,"card":true,"stop":true}],"history":{"filter":"tumu","channel":"tumu","types":{},"channels":{},"page":1,"count":0,"pages":1,"rows":[],"active":[],"upcoming":[]}}"#.utf8)
}
private let formData88 = Data(#"{"subscription_plan":4,"amount_minor":75000,"subscription_id":73,"checkout_html":"Content-Security-Policy https://static.iyzipay.com/checkoutform/ id=\"iyzipay-checkout-form\""}"#.utf8)
private actor MemberFixture88: IyzicoCheckoutServing {
    let endpoint: URL
    var requests: [String] = []
    init() throws { endpoint = try XCTUnwrap(URL(string: "https://ekitapligim.com/iyzico/mobil")) }
    func catalog(account: String?, checkPayment: Bool) async throws -> IyzicoCatalog {
        IyzicoCatalog(plans: [annual88], order: nil, checkoutReady: true)
    }
    func start(account: String, plan: IyzicoPlan, clientKey: String, buyer: [String:String]) async throws -> IyzicoOrder {
        throw IyzicoCheckoutError.invalidConfiguration
    }
    func membershipRequest(account: String, fields: [String:String]) async throws -> Data {
        let op = try XCTUnwrap(fields["operation"])
        requests.append(op)
        switch op {
        case "membership_center": return centerData88()
        case "membership_stop": return Data(#"{"stopped":true}"#.utf8)
        case "subscription_start", "membership_card": return formData88
        case "upgrade_options": return optionsData(nil)
        case "subscription_status":
            let status = requests.filter { $0 == op }.count == 1 ? "PENDING" : "ACTIVE"
            return Data(#"{"status":"\#(status)"}"#.utf8)
        default: throw IyzicoCheckoutError.invalidResponse
        }
    }
}

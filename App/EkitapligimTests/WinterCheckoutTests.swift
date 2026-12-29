import XCTest
import EkitapligimCore
@testable import Ekitapligim

@MainActor
final class WinterCheckoutTests: XCTestCase {
    func testOnePresenterDuringQuoteAndReopen() async throws {
        let service = try WinterCheckoutService()
        let model = IyzicoCheckoutModel(service: service) { _ in true }
        model.activate(account: "A")
        let quote = Task { await model.presentMembership(from: .premium, plan: service.plan) }
        await service.waitForQuote()
        XCTAssertTrue(model.hasActiveFlow)
        XCTAssertNil(model.displayedScreen)
        await model.presentMembership(from: .profile)
        await model.presentMembership(from: .premium, plan: service.plan)
        XCTAssertEqual(model.presenter, .premium)
        await service.resumeQuote()
        await quote.value
        guard case .invoice(let invoice) = model.displayedScreen else { return XCTFail("Missing invoice") }
        XCTAssertEqual(invoice.plan, service.plan)
        let requests = await service.operations
        XCTAssertEqual(requests, ["upgrade_options"])
        model.subscriptions.dismiss()
        XCTAssertNil(model.presenter)
        XCTAssertFalse(model.hasActiveFlow)
        await model.presentMembership(from: .premium, plan: service.plan)
        guard case .invoice = model.displayedScreen else { return XCTFail("Invoice did not reopen") }
        model.activate(account: "B")
        XCTAssertNil(model.presenter)
        XCTAssertNil(model.displayedScreen)
    }

    func testSwitchingAccountDiscardsPendingInvoice() async throws {
        let service = try WinterCheckoutService()
        let model = IyzicoCheckoutModel(service: service) { _ in true }
        model.activate(account: "A")
        let quote = Task { await model.presentMembership(from: .premium, plan: service.plan) }
        await service.waitForQuote()
        model.activate(account: "B")
        await service.resumeQuote()
        await quote.value
        XCTAssertNil(model.presenter)
        XCTAssertNil(model.displayedScreen)
        XCTAssertFalse(model.hasActiveFlow)
    }
}

private actor WinterCheckoutService: IyzicoCheckoutServing {
    let endpoint: URL
    let plan = IyzicoPlan(id: 4, code: "yillik", title: "Premium", amountMinor: 75000, lengthUnit: "year",
                         lengthAmount: 1, canPurchase: true, active: false, endsAt: 0)
    private(set) var operations: [String] = []
    private var pending: CheckedContinuation<Void, Never>?
    private var started: CheckedContinuation<Void, Never>?
    private var paused = true

    init() throws {
        endpoint = try XCTUnwrap(URL(string: "https://example.invalid/iyzico/mobil"))
    }

    func waitForQuote() async {
        if pending != nil { return }
        await withCheckedContinuation { started = $0 }
    }

    func resumeQuote() {
        paused = false
        pending?.resume()
        pending = nil
    }

    func membershipRequest(account: String, fields: [String: String]) async throws -> Data {
        let operation = fields["operation"] ?? ""
        operations.append(operation)
        guard operation == "upgrade_options" else { throw IyzicoCheckoutError.invalidConfiguration }
        if paused {
            await withCheckedContinuation {
                pending = $0
                started?.resume()
                started = nil
            }
        }
        return Data(#"{"current":null,"targets":[{"id":4,"amount_minor":75000}],"blocked":false}"#.utf8)
    }

    func catalog(account: String?, checkPayment: Bool) async throws -> IyzicoCatalog {
        IyzicoCatalog(plans: [plan], order: nil, checkoutReady: true)
    }

    func start(account: String, plan: IyzicoPlan, clientKey: String, buyer: [String: String]) async throws -> IyzicoOrder {
        throw IyzicoCheckoutError.invalidConfiguration
    }
}

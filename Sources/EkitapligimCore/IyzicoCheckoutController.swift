import Foundation

public struct IyzicoCheckoutState: Equatable, Sendable {
    public var catalog: IyzicoCatalog?
    public var error: String?
    public var needsLogin = false
    /// The plan whose invoice form is open, with the price quoted when it was chosen.
    public var draftPlanID: Int?
    public var quotedAmount: Int64 = 0
    public var clientKey = ""
    public var busy = false
    /// The order whose iyzico page is on screen.
    public var openedOrder: IyzicoOrder?
    public var paymentPageAttempt = 0
    public var providerPageFailed = false
    public var checking = false
    public var notice: String?
    public var justReturned = false
    /// The order whose result sheet is on screen.
    public var resultReference: String?
    public var membershipSynced: Bool?

    public init() {}

    public var order: IyzicoOrder? {
        guard let order = catalog?.order else { return nil }
        if order.reference == resultReference { return order }
        return catalog?.visibleOrder
    }
    public var awaitingPayment: Bool { order?.status.awaitsResult == true }

    public var draftPlan: IyzicoPlan? {
        guard let draftPlanID, catalog?.checkoutReady == true else { return nil }
        return catalog?.plans.first { $0.id == draftPlanID && $0.amountMinor == quotedAmount && $0.canPurchase }
    }

    public var resultOrder: IyzicoOrder? {
        guard let resultReference, let order, order.reference == resultReference else { return nil }
        return order
    }
}

/// The Android iyzico checkout flow: invoice form, iyzico page, then a verified order status.
/// Payment state always comes from the server; the app never marks an order paid itself.
@MainActor public final class IyzicoCheckoutController {
    public private(set) var state = IyzicoCheckoutState() { didSet { if state != oldValue { didChange?(state) } } }
    public var didChange: ((IyzicoCheckoutState) -> Void)?
    public private(set) var account: String?

    private let service: any IyzicoCheckoutServing
    /// Reloads the account's membership after a paid order. Returns whether the bought tier is active.
    private let membershipChanged: @MainActor (_ vip: Bool) async -> Bool
    private var tail: Task<Void, Never>?
    private var syncedReference: String?
    private var generation = 0

    public init(service: any IyzicoCheckoutServing, membershipChanged: @escaping @MainActor (_ vip: Bool) async -> Bool) {
        self.service = service
        self.membershipChanged = membershipChanged
    }

    public var endpoint: URL { service.endpoint }

    /// Switching accounts discards every order, draft and result belonging to the previous one.
    public func activate(account: String?) {
        guard account != self.account else { return }
        self.account = account
        generation += 1
        syncedReference = nil
        state = IyzicoCheckoutState()
    }

    public var isGuest: Bool { account == nil || state.needsLogin }

    @discardableResult
    public func refresh(reportFailure: Bool, checkPayment: Bool = false) async -> IyzicoCatalog? {
        let started = generation
        let account = self.account
        let result: Result<IyzicoCatalog, Error> = await serialized { [service] in
            do {
                try Task.checkCancellation()
                return .success(try await service.catalog(account: account, checkPayment: checkPayment))
            }
            catch { return .failure(error) }
        }
        guard started == generation else { return nil }
        switch result {
        case .success(let updated):
            state.catalog = updated
            state.needsLogin = false
            if reportFailure { state.error = nil }
            if !state.busy, state.draftPlanID != nil {
                if updated.order?.status.awaitsResult == true {
                    state.draftPlanID = nil
                    state.resultReference = updated.order?.reference
                } else if state.draftPlan == nil {
                    state.draftPlanID = nil
                    record(IyzicoCheckoutError.server(code: "plan_unavailable", message: nil))
                }
            }
            if state.order?.status != .open { state.notice = nil }
            reconcileOpenedOrder()
            await syncMembershipIfNeeded()
            return updated
        case .failure(let error):
            if error is CancellationError { return nil }
            let failure = error as? IyzicoCheckoutError ?? .network
            if reportFailure || failure.requiresLogin { record(failure) }
            return nil
        }
    }

    /// Opens the invoice form for a plan, or asks a guest to sign in.
    /// Returns false when the caller should present the login screen instead.
    @discardableResult
    public func choose(_ plan: IyzicoPlan) -> Bool {
        guard !isGuest else { return false }
        guard !state.busy, !state.checking, !state.awaitingPayment, state.catalog?.checkoutReady == true,
              state.catalog?.plans.contains(plan) == true, plan.canPurchase, !plan.active else {
            record(.server(code: "plan_unavailable", message: nil))
            return true
        }
        state.clientKey = IyzicoCheckoutPolicy.newClientKey()
        state.error = nil
        state.draftPlanID = plan.id
        state.quotedAmount = plan.amountMinor
        return true
    }

    public func cancelDraft() {
        guard !state.busy else { return }
        state.draftPlanID = nil
    }

    public func submit(_ values: [IyzicoBillingField: String]) async {
        guard !isGuest, !state.busy, !state.awaitingPayment, let plan = state.draftPlan, let account,
              IyzicoCheckoutPolicy.isComplete(values) else { return }
        let started = generation
        let clientKey = state.clientKey
        state.busy = true
        state.error = nil
        defer { if started == generation { state.busy = false } }
        let result: Result<IyzicoOrder, Error> = await serialized { [service] in
            do {
                return .success(try await service.start(account: account, plan: plan, clientKey: clientKey,
                                                         buyer: IyzicoCheckoutPolicy.buyer(values)))
            } catch { return .failure(error) }
        }
        guard started == generation else { return }
        switch result {
        case .success(let order):
            state.resultReference = order.reference
            state.catalog = state.catalog?.with(order: order)
            state.draftPlanID = nil
            if order.status == .open, order.amountMinor == plan.amountMinor, order.planID == plan.id {
                openPayment(order)
            } else if order.status == .paid {
                await syncMembershipIfNeeded()
            }
        case .failure(let error):
            if error is CancellationError { return }
            let failure = error as? IyzicoCheckoutError ?? .network
            record(failure)
            if failure.invalidatesSelection {
                state.draftPlanID = nil
                state.busy = false
                await refresh(reportFailure: false)
            } else if failure.requiresLogin {
                state.draftPlanID = nil
            }
            // Other failures keep the form and its client key so a retry resumes the same order.
        }
    }

    private func openPayment(_ order: IyzicoOrder) {
        guard order.status == .open, order.checkoutURL != nil else { return }
        state.paymentPageAttempt += 1
        state.openedOrder = order
        state.resultReference = order.reference
        state.providerPageFailed = false
        state.notice = nil
        state.justReturned = false
    }

    public func paymentPageFailed() {
        guard state.openedOrder != nil else { return }
        state.providerPageFailed = true
    }

    /// The payment page was closed by the user (`returned == false`) or by iyzico's callback.
    public func closePayment(returned: Bool) async {
        guard let opened = state.openedOrder else { return }
        state.paymentPageAttempt += 1
        state.openedOrder = nil
        state.resultReference = opened.reference
        state.providerPageFailed = false
        state.justReturned = returned
        await checkOrder()
    }

    /// Asks the server to check iyzico now. With `resume`, a still-open order reopens its payment page.
    public func checkOrder(resume: Bool = false) async {
        guard !isGuest, !state.busy, !state.checking else { return }
        let started = generation
        let expected = state.order?.reference
        let pageAttempt = state.paymentPageAttempt
        let resultReference = state.resultReference
        state.checking = true
        state.error = nil
        defer { if started == generation { state.checking = false } }
        guard await refresh(reportFailure: true, checkPayment: true) != nil, started == generation else { return }
        let current = state.order
        if current?.status == .open {
            if resume, pageAttempt == state.paymentPageAttempt, resultReference == state.resultReference,
               let current, current.reference == expected, current.checkoutURL != nil {
                openPayment(current)
            } else {
                state.notice = IyzicoL10n.text("notice.notConfirmed")
            }
        }
    }

    public func dismissResult() {
        state.resultReference = nil
    }

    /// One automatic poll while a result is outstanding. The app calls this on a timer while visible.
    public func poll() async {
        guard account != nil, state.awaitingPayment else { return }
        await refresh(reportFailure: false)
    }

    /// "Satın alımları geri yükle": asks the server to re-check card orders, then reloads the membership.
    @discardableResult
    public func restore() async -> Bool {
        guard !isGuest else { return false }
        let started = generation
        guard let updated = await refresh(reportFailure: true, checkPayment: true), started == generation else { return false }
        if let order = state.order, order.status == .paid {
            if state.membershipSynced == false { await retryMembershipSync() }
            return started == generation && state.membershipSynced == true
        }
        let wasActive = updated.plans.contains { $0.active && !$0.isVipSupporter }
        let vipOnly = !wasActive && updated.vipSupporterPlan?.active == true
        let synced = await membershipChanged(vipOnly)
        return started == generation && synced && (wasActive || vipOnly)
    }

    public func retryMembershipSync() async {
        syncedReference = nil
        await syncMembershipIfNeeded()
    }

    private func syncMembershipIfNeeded() async {
        guard let order = state.order, order.status == .paid, syncedReference != order.reference else { return }
        let started = generation
        syncedReference = order.reference
        state.membershipSynced = nil
        let vip = state.catalog?.plans.first { $0.id == order.planID }?.isVipSupporter == true
        let synced = await membershipChanged(vip)
        guard started == generation, syncedReference == order.reference, state.order?.reference == order.reference else { return }
        state.membershipSynced = synced
    }

    private func reconcileOpenedOrder() {
        // An expired hosted link can be reported as checking while the browser is
        // still completing 3-D Secure. Keep that browser open for its return.
        let keepsPageOpen = state.order?.status == .open
            || (state.order?.status == .checking && !state.providerPageFailed)
        if let opened = state.openedOrder, opened.reference != state.order?.reference || !keepsPageOpen {
            state.openedOrder = nil
            state.providerPageFailed = false
            if opened.reference == state.order?.reference { state.resultReference = opened.reference }
        }
        if let order = state.order, !order.status.awaitsResult { state.justReturned = false }
    }

    private func record(_ error: IyzicoCheckoutError) {
        if error.requiresLogin {
            state = IyzicoCheckoutState()
            state.needsLogin = true
        }
        state.error = error.userMessage
    }

    /// Requests run one at a time, so a poll can never overwrite a newer start or status check.
    private func serialized<T: Sendable>(_ operation: @escaping @Sendable () async -> T) async -> T {
        let previous = tail
        let task = Task { () async -> T in
            await previous?.value
            return await operation()
        }
        tail = Task { _ = await task.value }
        return await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
    }
}

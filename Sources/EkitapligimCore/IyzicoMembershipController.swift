import Foundation

public struct MembershipState: Sendable {
    public enum Screen: Sendable {
        case loading, center, invoice(MembershipQuote), provider(MembershipForm), result(Int, String, Bool)
    }
    public fileprivate(set) var screen: Screen?
    public fileprivate(set) var center: MembershipCenter?
    public fileprivate(set) var busy = false
    public fileprivate(set) var canResume = false
    public fileprivate(set) var error: String?
    public fileprivate(set) var notice: String?
    public init() {}
}

@MainActor public final class IyzicoMembershipController {
    private let service: any IyzicoCheckoutServing
    private let synchronize: @MainActor () async -> Bool
    private var account: String?
    private var revision = 0
    private var pendingForm: MembershipForm?
    private var pendingQuote: MembershipQuote?
    public private(set) var state = MembershipState() { didSet { didChange?(state) } }
    public var didChange: ((MembershipState) -> Void)?
    public var endpoint: URL { service.membershipEndpoint }

    public init(service: any IyzicoCheckoutServing, synchronize: @escaping @MainActor () async -> Bool) {
        self.service = service
        self.synchronize = synchronize
    }

    public func activate(account: String?) {
        guard account != self.account else { return }
        revision += 1
        self.account = account
        pendingQuote = nil
        pendingForm = nil
        state = MembershipState()
    }

    public func dismiss() {
        guard !state.busy else { return }
        revision += 1
        pendingQuote = nil
        pendingForm = nil
        state = MembershipState()
    }

    private func run(_ work: (String, Int) async throws -> Void) async {
        guard !state.busy, let account, !account.isEmpty else { return }
        let token = revision
        state.busy = true
        state.error = nil
        state.notice = nil
        defer { if revision == token { state.busy = false } }
        do { try await work(account, token) }
        catch {
            guard revision == token else { return }
            state.error = (error as? IyzicoCheckoutError ?? .network).userMessage
            if case .loading = state.screen { state.screen = .center }
        }
    }

    private func request(_ account: String, _ token: Int, _ fields: [String: String]) async throws -> Data {
        guard revision == token else { throw CancellationError() }
        try Task.checkCancellation()
        let data = try await service.membershipRequest(account: account, fields: fields)
        guard revision == token else { throw CancellationError() }
        return data
    }

    private func options(_ account: String, _ token: Int) async throws -> MembershipOptions {
        let data = try await request(account, token, ["operation": "upgrade_options"])
        return try JSONDecoder().decode(MembershipOptions.self, from: data)
    }

    public func previewOptions() async -> MembershipOptions? {
        guard let account, !state.busy else { return nil }
        return try? await options(account, revision)
    }

    private func load(_ account: String, _ token: Int, query: MembershipHistoryQuery) async throws -> MembershipCenter {
        let data = try await request(account, token, query.fields)
        return try JSONDecoder().decode(MembershipCenter.self, from: data)
    }

    public func showCenter(_ query: MembershipHistoryQuery = .init()) async {
        await run { user, token in
            if self.state.center == nil { self.state.screen = .loading }
            let updated = try await self.load(user, token, query: query)
            self.state.center = updated
            self.state.screen = .center
        }
    }

    private struct Receipt: Decodable { let verified, stopped: Bool? }

    public func manage(_ item: MembershipCenter.Item, action: MembershipOperation, confirmed: Bool = false) async {
        await run { user, token in
            guard case .center = self.state.screen, let center = self.state.center,
                  center.items.contains(where: { $0.id == item.id && $0.until == item.until && $0.status == item.status }) else {
                throw membershipError("membership_changed")
            }
            let data = try await self.request(user, token, item.fields(for: action, confirmed: confirmed))
            if action == .card {
                self.state.screen = .provider(try MembershipForm(data: data, cardID: item.id))
                return
            }
            let receipt = try JSONDecoder().decode(Receipt.self, from: data)
            if action == .stop {
                guard receipt.stopped == true else { throw membershipError("renewal_unconfirmed") }
                self.state.center = nil
                self.state.notice = IyzicoL10n.text("member.stopped")
            } else {
                self.state.notice = IyzicoL10n.text(receipt.verified == true ? "member.refreshed" : "member.unverified")
            }
            let history = center.history
            let updated = try await self.load(user, token, query: .init(type: history.filter, channel: history.channel, page: history.page))
            self.state.center = updated
            _ = await self.synchronize()
        }
    }

    public func choose(_ plan: IyzicoPlan) async {
        guard state.screen == nil, plan.isSubscription else { return }
        await run { user, token in
            self.state.screen = .loading
            var choices = try await self.options(user, token)
            // Only the server can close an abandoned attempt. Never time it out on the phone.
            if choices.blocked && (choices.current?.mode ?? "").isEmpty {
                let center = try await self.load(user, token, query: .init())
                self.state.center = center
                if let waiting = center.waiting, waiting.refresh, waiting.scheduled == 0, waiting.until == 0 {
                    _ = try await self.request(user, token, waiting.fields(for: .refresh))
                    let revised = try await self.load(user, token, query: .init())
                    self.state.center = revised
                }
                choices = try await self.options(user, token)
            }
            let quote = try choices.quote(for: plan)
            self.state.screen = .invoice(quote)
        }
    }

    public func stopForUpgrade(confirmed: Bool) async {
        guard case .invoice(let quote) = state.screen, quote.needsStop else { return }
        await run { user, token in
            let data = try await self.request(user, token, quote.stopFields(confirmed: confirmed))
            guard try JSONDecoder().decode(Receipt.self, from: data).stopped == true else {
                throw membershipError("renewal_unconfirmed")
            }
            self.state.screen = .loading
            self.state.notice = IyzicoL10n.text("member.stopped")
            let next = try await self.options(user, token).quote(for: quote.plan)
            guard next.matches(quote, afterStop: true) else { throw membershipError("upgrade_changed") }
            self.state.screen = .invoice(next)
        }
    }

    public func submit(_ buyer: [IyzicoBillingField: String], recurring: Bool, payNow: Bool) async {
        guard case .invoice(let quote) = state.screen else { return }
        await run { user, token in
            let fields = try quote.checkoutFields(buyer, recurring: recurring, payNow: payNow)
            let catalog = try await self.service.catalog(account: user, checkPayment: false)
            guard token == self.revision else { throw CancellationError() }
            guard catalog.checkoutReady, catalog.plans.contains(quote.plan),
                  catalog.order?.status.awaitsResult != true else { throw membershipError("order_changed") }
            let checked = try await self.options(user, token).quote(for: quote.plan)
            guard checked.matches(quote) else { throw membershipError("upgrade_changed") }
            // A lost response might still have created a PENDING subscription. Reconcile on the
            // next visit instead of replaying a non-idempotent initialization.
            self.state.screen = .loading
            let data = try await self.request(user, token, fields)
            let form = try MembershipForm(data: data, plan: quote.plan)
            self.pendingQuote = quote
            self.pendingForm = form
            self.state.screen = .provider(form)
        }
    }

    public func resume() {
        guard !state.busy, state.canResume, let form = pendingForm, case .result(let id, "member.waiting", false) = state.screen,
              id == form.id else { return }
        state.error = nil
        state.canResume = false
        state.screen = .provider(form)
    }

    public func check(returned: Bool = false) async {
        let id: Int
        let card: Bool
        switch state.screen {
        case .provider(let form): id = form.id; card = form.cardUpdate
        case .result(let previous, _, let update): id = previous; card = update
        default: return
        }
        await run { user, token in
            self.state.canResume = false
            if returned { self.pendingForm = nil }
            self.state.screen = .result(id, "member.waiting", card)
            if card {
                // An ACTIVE subscription alone does not prove that the bank accepted a new card.
                let center = try await self.load(user, token, query: .init())
                self.state.center = center
                self.state.screen = .center
                self.state.notice = nil
                return
            }
            struct Status: Decodable { let status: String }
            for attempt in 0..<(returned ? 5 : 1) {
                if attempt > 0 { try await Task.sleep(nanoseconds: 2_000_000_000) }
                let data = try await self.request(user, token, ["operation": "subscription_status", "subscription_id": String(id)])
                let status = try JSONDecoder().decode(Status.self, from: data).status
                switch status {
                case "ACTIVE":
                    let synced = await self.synchronize()
                    guard token == self.revision else { return }
                    self.pendingForm = nil
                    self.state.screen = .result(id, "member.sync", false)
                    if self.pendingQuote?.from != nil {
                        let current = try await self.options(user, token).current
                        guard current?.plan == self.pendingQuote?.plan.id else { return }
                    }
                    self.state.screen = .result(id, synced ? "member.verified" : "member.sync", false)
                    return
                case "ABANDONED", "EXPIRED", "CANCELED", "FAILED", "UNPAID":
                    self.pendingForm = nil
                    self.state.screen = .result(id, status == "UNPAID" ? "member.unpaid" : "member.closed", false)
                    return
                case "PENDING", "REVIEW":
                    self.state.canResume = status == "PENDING" && !returned && self.pendingForm?.id == id
                default:
                    self.state.screen = .result(id, "member.unknown", false)
                    return
                }
            }
        }
    }
}

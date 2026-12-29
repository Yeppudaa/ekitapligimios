import Foundation
import Combine
import EkitapligimCore

/// Publishes the card (iyzico) checkout state to SwiftUI. All rules live in `IyzicoCheckoutController`.
@MainActor final class IyzicoCheckoutModel: ObservableObject {
    @Published private(set) var state = IyzicoCheckoutState()
    @Published private(set) var options: MembershipOptions?
    @Published var consentPlan: IyzicoPlan?
    @Published private(set) var membership = MembershipState()
    enum Presenter { case premium, profile }
    @Published private(set) var presenter: Presenter?
    @Published private(set) var displayedScreen: MembershipState.Screen?
    let subscriptions: IyzicoMembershipController
    let controller: IyzicoCheckoutController
    private var pollTask: Task<Void, Never>?

    init(service: any IyzicoCheckoutServing, membershipChanged: @escaping @MainActor (_ vip: Bool) async -> Bool) {
        controller = IyzicoCheckoutController(service: service, membershipChanged: membershipChanged)
        subscriptions = IyzicoMembershipController(service: service) { await membershipChanged(false) }
        subscriptions.didChange = { [weak self] state in
            guard let self else { return }
            self.membership = state
            // Keep the invoice mounted during validation. An initial quote has no page to show yet.
            if case .loading = state.screen { return }
            self.displayedScreen = state.screen
            if state.screen == nil && !state.busy { self.presenter = nil }
        }
        controller.didChange = { [weak self] state in self?.state = state }
    }

    var endpoint: URL { controller.endpoint }

    /// The invoice form, iyzico page or a result sheet is on screen.
    var hasActiveFlow: Bool {
        presenter != nil || membership.screen != nil || state.openedOrder != nil || state.resultReference != nil || state.draftPlanID != nil
    }
    func presentMembership(from source: Presenter, plan: IyzicoPlan? = nil) async {
        guard !hasActiveFlow, !membership.busy, !isGuest else { return }
        presenter = source
        if let plan {
            await subscriptions.choose(plan)
        } else {
            await subscriptions.showCenter()
        }
        if membership.screen == nil { presenter = nil }
    }

    func membershipClosed() {
        consentPlan = nil
        Task {
            await controller.refresh(reportFailure: false)
            await refreshOptions()
        }
    }

    var isGuest: Bool { controller.isGuest }

    func activate(account: String?) {
        guard controller.account != account else { return }
        consentPlan = nil
        options = nil
        subscriptions.activate(account: account)
        controller.activate(account: account)
        if pollTask != nil { startPolling() }
    }

    func refreshOptions() async {
        let account = controller.account
        let result = await subscriptions.previewOptions()
        guard !Task.isCancelled, controller.account == account else { return }
        options = result
    }

    /// Loads the catalog, then polls while an order waits for iyzico, as the Android screen does.
    func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            await self?.controller.refresh(reportFailure: true)
            if !Task.isCancelled { await self?.refreshOptions() }
            while !Task.isCancelled {
                let interval = IyzicoCheckoutPolicy.pollInterval(justReturned: self?.state.justReturned == true)
                try? await Task.sleep(nanoseconds: interval)
                guard !Task.isCancelled, let self else { return }
                await self.controller.poll()
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }
}

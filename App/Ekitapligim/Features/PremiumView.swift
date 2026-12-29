import SwiftUI
import StoreKit
import EkitapligimCore

@MainActor
struct PremiumView: View {
    @EnvironmentObject private var container: AppContainer

    var body: some View {
        EKitapligimScreen {
            PremiumContentView(
                storeKit: container.storeKit,
                iyzico: container.iyzicoCheckout,
                subscription: container.subscription,
                isSignedIn: container.isSignedIn,
                termsURL: container.config.termsURL,
                privacyURL: container.config.privacyPolicyURL
            )
        }
        .iyzicoCheckoutFlow(container.iyzicoCheckout)
        .onAppear { container.iyzicoCheckout.startPolling() }
        // Presenting the card flow full screen can hide this view; keep polling while a payment is in progress.
        .onDisappear { if !container.iyzicoCheckout.hasActiveFlow { container.iyzicoCheckout.stopPolling() } }
    }
}

@MainActor
private struct PremiumContentView: View {
    @Environment(\.winter) private var winter
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var storeKit: StoreKitPurchaseService
    @ObservedObject var iyzico: IyzicoCheckoutModel
    let subscription: SubscriptionDTO?
    let isSignedIn: Bool
    let termsURL: URL
    let privacyURL: URL
    @State private var isManagingSubscriptions = false
    @State private var operationErrorMessage: String?
    @State private var operationErrorTitle = L10n.premiumPurchaseFailed
    @State private var selectedOfferCode: String?
    @State private var cardConfirmPlan: IyzicoPlan?
    @State private var isRestoring = false
    @State private var restoredWebsiteMembership = false

    private var hasPremium: Bool {
        subscription?.isPremium == true || storeKit.entitlement.isActive
    }

    private var hasVip: Bool {
        subscription?.isVipSupporter == true || storeKit.serverReportsVip
            || (storeKit.entitlement.isActive && storeKit.entitlement.productID == PremiumProductCatalog.vipID)
            || iyzico.state.catalog?.vipSupporterPlan?.active == true
    }

    private var offers: [PremiumOffer] {
        PremiumOffer.plans(appStore: storeKit.products, card: iyzico.state.catalog)
    }

    /// Card checkout needs the signed-in account and no unresolved iyzico order.
    private var cardBlocked: Bool {
        !isSignedIn || iyzico.isGuest || iyzico.state.catalog?.checkoutReady != true
            || iyzico.state.awaitingPayment || iyzico.state.checking || paymentInProgress
    }

    private var paymentInProgress: Bool {
        isRestoring || isPurchasingAppStore || iyzico.state.busy || iyzico.hasActiveFlow
    }

    var body: some View {
        ScrollViewReader { proxy in
            GeometryReader { geometry in
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        if winter {
                            WinterScene(art: "ny_crown", kicker: WinterL10n.text("premiumBrand"), title: WinterL10n.text("coverTitle"),
                                        accent: WinterL10n.text("coverEnd"), subtitle: WinterL10n.text("premiumIntro"),
                                        aspect: 2.0) {
                                if geometry.size.width < 380 || textSize > .large {
                                    VStack { winterActions(proxy) }
                                } else {
                                    HStack { winterActions(proxy) }
                                }
                            }
                        } else {
                        PremiumHeroCard(membershipStatus: hasPremium ? statusTitle : nil) {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
                                proxy.scrollTo("premium.plans", anchor: .top)
                            }
                        }
                        vipShortcut {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
                                proxy.scrollTo("premium.vip", anchor: .top)
                            }
                        }
                        benefitsSection(availableWidth: min(600, max(0, geometry.size.width - 32)))
                        }
                        statusSection
                        productsSection.id("premium.plans")
                        operationSection
                        vipSection.id("premium.vip")
                        if winter { WinterPremiumGuide() }
                        actionsSection
                        legalSection
                    }
                    .frame(width: min(600, max(0, geometry.size.width - 32)))
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 32)
                    .frame(maxWidth: .infinity)
                }
                .background(PremiumStyle.page)
            }
        }
        .foregroundStyle(PremiumStyle.ink)
        .multilineTextAlignment(.leading)
        .tint(PremiumStyle.accent)
        .navigationTitle(L10n.premiumTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(PremiumStyle.page, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .manageSubscriptionsSheet(isPresented: $isManagingSubscriptions)
        .alert(operationErrorTitle, isPresented: Binding(
            get: { operationErrorMessage != nil },
            set: { if !$0 { operationErrorMessage = nil } }
        )) {
            Button(L10n.commonClose, role: .cancel) { operationErrorMessage = nil }
        } message: {
            Text(operationErrorMessage ?? L10n.premiumPurchaseFailed)
        }
        .confirmationDialog(L10n.premiumPurchaseNoticeTitle, isPresented: Binding(
            get: { storeKit.purchaseNotice != nil },
            set: { if !$0 { storeKit.dismissPurchaseNotice() } }
        ), titleVisibility: .visible, presenting: storeKit.purchaseNotice) { notice in
            Button(L10n.premiumManageSubscriptions) {
                storeKit.dismissPurchaseNotice()
                isManagingSubscriptions = true
            }
            Button(L10n.premiumContinuePurchase) {
                Task {
                    await storeKit.confirmPurchase(notice)
                    if case .failed(let message) = storeKit.state {
                        operationErrorTitle = L10n.premiumPurchaseFailed
                        operationErrorMessage = message
                    }
                }
            }
            Button(L10n.commonClose, role: .cancel) { storeKit.dismissPurchaseNotice() }
        } message: { notice in
            Text(notice.message)
        }
        .alert(IyzicoL10n.text("confirm.title"), isPresented: Binding(
            get: { cardConfirmPlan != nil },
            set: { if !$0 { cardConfirmPlan = nil } }
        ), presenting: cardConfirmPlan) { plan in
            Button(IyzicoL10n.text("confirm.continue")) {
                cardConfirmPlan = nil
                payByCard(plan, confirmed: true)
            }
            Button(L10n.premiumManageSubscriptions) {
                cardConfirmPlan = nil
                isManagingSubscriptions = true
            }
            Button(L10n.commonClose, role: .cancel) { cardConfirmPlan = nil }
        } message: { _ in
            Text(IyzicoL10n.text("confirm.body"))
        }
        .onChange(of: iyzico.controller.account) {
            cardConfirmPlan = nil
            iyzico.consentPlan = nil
            operationErrorMessage = nil
            restoredWebsiteMembership = false
        }
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-modern-parity-ui-fixture"),
               ["vip-review", "vip-card-review", "membership-review"].contains(ProcessInfo.processInfo.environment["MODERN_PARITY_SCREEN"] ?? "") { return }
            #endif
            await storeKit.prepare()
            await storeKit.refreshVipAvailability()
        }
        .preference(key: AILauncherHiddenKey.self, value: true)
    }

    @ViewBuilder private func winterActions(_ proxy: ScrollViewProxy) -> some View {
        Button { proxy.scrollTo("premium.plans", anchor: .top) } label: {
            WinterPill(text: WinterL10n.text("plansExplore"), icon: "arrow.down", compact: true)
        }.buttonStyle(.plain).accessibilityIdentifier("premium.explorePlans")
        Button { proxy.scrollTo("premium.vip", anchor: .top) } label: {
            WinterPill(text: WinterL10n.text("vip"), icon: "diamond", style: .outline, compact: true)
        }.buttonStyle(.plain).accessibilityIdentifier("premium.vip.shortcut")
    }

    private func benefitsSection(availableWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            PremiumSectionHeading(title: L10n.premiumBenefitsTitle, subtitle: PremiumDesignL10n.text("benefits.subtitle"))
            PremiumAudioBenefitCard()
            PremiumQuotaCards(availableWidth: availableWidth)
            PremiumExtraBenefitsCard()
        }
    }

    @ViewBuilder
    private var statusSection: some View {
        if hasPremium || storeKit.entitlement.renewalState != .none {
            VStack(alignment: .leading, spacing: 14) {
                sectionHeading(L10n.premiumMembershipStatus)
                Label(statusTitle, systemImage: statusIcon)
                    .font(.headline)
                    .foregroundStyle(hasPremium ? PremiumStyle.success : PremiumStyle.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if let expiration = effectiveExpiration {
                    Text(L10n.premiumValidUntil(Self.dateFormatter.string(from: expiration)))
                        .font(.subheadline)
                        .foregroundStyle(PremiumStyle.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let planName = subscription?.planName, !planName.isEmpty {
                    premiumDivider
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.premiumPlan)
                            .font(.caption)
                            .foregroundStyle(PremiumStyle.muted)
                        Text(planName).font(.subheadline.weight(.semibold))
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(22)
            .premiumSurface()
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("premium.membership")
        }
    }

    private var productsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !winter {
                PremiumSectionHeading(title: L10n.premiumPlans, subtitle: PremiumDesignL10n.text("plans.subtitle"))
            } else if hasPremium {
                Text(memberText("otherPlans")).font(Winter.title(22))
            }
            if isSignedIn {
                Button { Task { await iyzico.presentMembership(from: .premium) } } label: {
                    Label(IyzicoL10n.text("member.title"), systemImage: "creditcard").frame(minHeight: 44)
                }
                .disabled(paymentInProgress)
                .accessibilityIdentifier("membership.center")
            }
            if let order = iyzico.state.order, !iyzico.isGuest,
               order.status.awaitsResult || (order.status == .paid && iyzico.state.membershipSynced == false) {
                cardOrderCard(order)
            }
            if offers.isEmpty {
                if storeKit.state == .loading || storeKit.state == .notLoaded
                    || (iyzico.state.catalog == nil && iyzico.state.error == nil) {
                    ProgressView(L10n.premiumLoading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(22)
                        .premiumSurface()
                } else {
                    PremiumNotice(message: L10n.premiumProductsFailed, systemImage: "info.circle", tone: PremiumStyle.muted)
                    Button(L10n.commonRetry) { retryOffers() }
                        .frame(minHeight: 44)
                }
            } else {
                let selectedCode = PremiumOffer.resolvedSelection(selectedOfferCode, in: offers)
                if winter {
                    WinterPremiumPlans(offers: offers, selected: selectedCode) { selectedOfferCode = $0 }
                        .disabled(paymentInProgress)
                }
                ForEach(offers) { offer in
                    let isSelected = offer.code == selectedCode
                    if !winter {
                    let productID = offer.appStore?.id ?? PremiumOffer.productID(for: offer.code) ?? ""
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { selectedOfferCode = offer.code }
                    } label: {
                        PremiumPlanCard(
                            name: offer.name,
                            price: offer.price,
                            period: PremiumProductCatalog.period(for: productID),
                            tagline: PremiumProductCatalog.tagline(for: productID),
                            isYearly: offer.isYearly,
                            isSelected: isSelected,
                            dailyDownloads: offer.dailyDownloads
                        )
                    }
                    .buttonStyle(PremiumPressStyle())
                    .disabled(isPurchasingAppStore)
                    .accessibilityIdentifier("premium.plan.\(offer.code)")
                    }
                    if isSelected {
                        if let term = offer.card, term.isSubscription, !term.active, isSignedIn, term.canPurchase,
                           iyzico.options?.offer(for: term) == .subscribe {
                            RecurringTerms(plan: term, accepted: Binding(
                                get: { iyzico.consentPlan == term },
                                set: { iyzico.consentPlan = $0 ? term : nil }
                            ), confirmNow: .constant(false))
                            .onDisappear { if !iyzico.hasActiveFlow { iyzico.consentPlan = nil } }
                        }
                        PremiumCheckoutPanel(
                            offer: offer,
                            isSignedIn: isSignedIn,
                            cardBusy: (iyzico.state.busy && iyzico.state.draftPlanID == offer.card?.id)
                                || (iyzico.presenter == .premium && iyzico.membership.busy && iyzico.displayedScreen == nil),
                            appStoreBusy: offer.appStore.map { storeKit.state == .purchasing(productID: $0.id) } ?? false,
                            cardEnabled: offer.card?.canPurchase == true && (offer.card?.isSubscription == true || offer.card?.isSinglePayment == true) && !cardBlocked,
                            appStoreEnabled: !isBusy && !paymentInProgress && !iyzico.state.awaitingPayment,
                            isRestoring: isRestoring,
                            restoreEnabled: !isBusy && !paymentInProgress,
                            subscriptionOffer: offer.card.flatMap { $0.isSubscription ? iyzico.options?.offer(for: $0) : nil },
                            onCard: { payByCard(offer.card) },
                            onAppStore: { payWithAppStore(offer.appStore?.id) },
                            onRestore: { restorePurchases() }
                        )
                        .transition(.opacity)
                    }
                }
                if iyzico.state.catalog?.checkoutReady == false || (iyzico.state.catalog == nil && iyzico.state.error != nil) {
                    PremiumNotice(message: iyzico.state.error ?? IyzicoL10n.text("checkout.unavailable"), systemImage: "creditcard.trianglebadge.exclamationmark",
                                  tone: PremiumStyle.muted)
                    Button(L10n.commonRetry) { retryOffers() }
                        .frame(minHeight: 44)
                } else if !iyzico.hasActiveFlow, iyzico.state.order == nil, let error = iyzico.state.error {
                    PremiumNotice(message: error, systemImage: "info.circle", tone: PremiumStyle.muted)
                }
            }
            if !isSignedIn {
                PremiumNotice(
                    message: L10n.premiumLoginRequired,
                    systemImage: "person.crop.circle.badge.exclamationmark",
                    tone: PremiumStyle.muted
                )
            }
        }
    }

    private func retryOffers() {
        iyzico.startPolling()
        Task { await storeKit.prepare() }
    }

    /// Card payments open the invoice form; the iyzico page and the result follow in `IyzicoCheckoutFlow`.
    private func payByCard(_ plan: IyzicoPlan?, confirmed: Bool = false) {
        guard let plan, !cardBlocked else { return }
        restoredWebsiteMembership = false
        // A renewing App Store subscription is not cancelled by a card payment; warn before charging twice.
        let entitlement = storeKit.entitlement
        if !confirmed, entitlement.isActive, entitlement.willAutoRenew,
           !PremiumProductCatalog.isLifetime(entitlement.productID) {
            cardConfirmPlan = plan
            return
        }
        if plan.isSubscription {
            Task { await iyzico.presentMembership(from: .premium, plan: plan) }
        } else if plan.isSinglePayment {
            iyzico.controller.choose(plan)
        }
    }

    /// The App Store path is unchanged from the StoreKit-only screen.
    private func payWithAppStore(_ productID: String?) {
        guard let productID, isSignedIn, !paymentInProgress, !iyzico.state.awaitingPayment else { return }
        restoredWebsiteMembership = false
        Task {
            await storeKit.purchase(productID: productID)
            if case .failed(let message) = storeKit.state {
                operationErrorTitle = L10n.premiumPurchaseFailed
                operationErrorMessage = message
            } else if productID == PremiumProductCatalog.vipID {
                await storeKit.refreshVipAvailability()
            }
        }
    }

    private func cardOrderCard(_ order: IyzicoOrder) -> some View {
        IyzicoOrderCard(
            order: order,
            justReturned: iyzico.state.justReturned,
            membershipSynced: iyzico.state.membershipSynced,
            checking: iyzico.state.checking,
            notice: iyzico.state.error ?? iyzico.state.notice,
            onContinue: { Task { await iyzico.controller.checkOrder(resume: true) } },
            onRefresh: { Task { await iyzico.controller.checkOrder() } },
            onSelectPlan: { selectedOfferCode = nil },
            onSync: { Task { await iyzico.controller.retryMembershipSync() } }
        )
    }

    private func vipShortcut(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(MembershipTier.vip.emoji).accessibilityHidden(true)
                Text(hasVip ? VipL10n.text("vipActive") : VipL10n.text("vipShortcut"))
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "arrow.down").font(.subheadline.weight(.semibold)).accessibilityHidden(true)
            }
            .foregroundStyle(VipStyle.lilac)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .frame(minHeight: 52)
            .background(LinearGradient(colors: [Color(hex: 0x242043), VipStyle.night],
                                       startPoint: .leading, endPoint: .trailing),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color(hex: 0x534E78), lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PremiumPressStyle())
        .accessibilityIdentifier("premium.vip.shortcut")
    }

    private var vipSection: some View {
        let cardPlan = iyzico.state.catalog?.vipSupporterPlan
        return VipPremiumCard(
            isActive: hasVip,
            price: storeKit.vipProduct?.displayPrice,
            isSignedIn: isSignedIn,
            isPurchasable: storeKit.isVipSupportedByServer && storeKit.vipProduct != nil,
            isBusy: isBusy || paymentInProgress || iyzico.state.awaitingPayment,
            isLoadingPrice: (storeKit.vipProduct == nil && (storeKit.state == .notLoaded || storeKit.state == .loading))
                || (cardPlan == nil && iyzico.state.catalog == nil && iyzico.state.error == nil),
            cardPrice: cardPlan.map { IyzicoCheckoutPolicy.lira($0.amountMinor) },
            isCardPurchasable: cardPlan?.canPurchase == true && !cardBlocked,
            onCardPurchase: { payByCard(cardPlan) }
        ) {
            payWithAppStore(PremiumProductCatalog.vipID)
        }
    }

    @ViewBuilder
    private var operationSection: some View {
        if restoredWebsiteMembership && storeKit.state == .failed(message: L10n.premiumNothingToRestore) {
            PremiumNotice(message: IyzicoL10n.text("restore.cardSynced"), systemImage: "checkmark.seal.fill", tone: PremiumStyle.success)
        } else if let status = PremiumCheckoutPresentation.status(for: storeKit.state) {
            PremiumPurchaseStatusCard(status: status) {
                Task { await storeKit.prepare() }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: status)
        }
    }

    private var actionsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 0) {
                // The restore pill sits under the selected plan; keep it here when no plan can be shown.
                if offers.isEmpty {
                    Button { restorePurchases() } label: {
                        actionLabel(isRestoring ? IyzicoL10n.text("restore.checking") : L10n.premiumRestore,
                                    systemImage: "clock.arrow.circlepath")
                    }
                    .disabled(!isSignedIn || isBusy || isRestoring)
                    .accessibilityIdentifier("premium.restore")
                    premiumDivider
                }
                Button { isManagingSubscriptions = true } label: {
                    actionLabel(L10n.premiumManageSubscriptions, systemImage: "slider.horizontal.3")
                }
                .accessibilityIdentifier("premium.manage")
            }
            .buttonStyle(PremiumPressStyle())
            .padding(.horizontal, 18)
            .premiumSurface()
            Text(L10n.premiumCancellationNote)
                .font(.footnote)
                .foregroundStyle(PremiumStyle.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Restores App Store purchases and re-reads memberships bought by card.
    private func restorePurchases() {
        guard isSignedIn, !paymentInProgress, !isBusy else { return }
        let account = iyzico.controller.account
        restoredWebsiteMembership = false
        isRestoring = true
        Task {
            defer { isRestoring = false }
            await storeKit.restore()
            guard account == iyzico.controller.account else { return }
            let cardRestored = await iyzico.controller.restore()
            guard account == iyzico.controller.account else { return }
            restoredWebsiteMembership = cardRestored
            if case .failed(let message) = storeKit.state {
                if cardRestored && message == L10n.premiumNothingToRestore { return }
                operationErrorTitle = L10n.premiumRestoreFailed
                operationErrorMessage = message
            }
        }
    }

    private var legalSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading(L10n.settingsLegalSection)
            VStack(spacing: 0) {
                Link(destination: termsURL) {
                    actionLabel(L10n.settingsTerms, systemImage: "doc.text")
                }
                premiumDivider
                Link(destination: privacyURL) {
                    actionLabel(L10n.settingsPrivacyPolicy, systemImage: "hand.raised")
                }
            }
            .buttonStyle(PremiumPressStyle())
            .padding(.horizontal, 18)
            .premiumSurface()
            Text(IyzicoL10n.text("legal.payments"))
                .font(.footnote)
                .foregroundStyle(PremiumStyle.muted)
                .fixedSize(horizontal: false, vertical: true)
            Text(L10n.premiumRenewalDisclosure)
                .font(.footnote)
                .foregroundStyle(PremiumStyle.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.bold))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private var premiumDivider: some View {
        Rectangle()
            .fill(PremiumStyle.border)
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private func actionLabel(_ title: String, systemImage: String) -> some View {
        PremiumActionLabel(title: title, systemImage: systemImage, trailingSystemImage: "chevron.right")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(PremiumStyle.accent)
        .multilineTextAlignment(.leading)
        .padding(.vertical, 14)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private var isPurchasingAppStore: Bool {
        if case .purchasing = storeKit.state { return true }
        return false
    }

    private var isBusy: Bool {
        switch storeKit.state {
        case .loading, .purchasing: true
        default: false
        }
    }

    private var effectiveExpiration: Date? {
        PurchaseOfferPolicy.displayedExpiration(entitlement: storeKit.entitlement, serverExpiration: subscription?.expirationTime)
    }

    private var statusTitle: String {
        switch storeKit.entitlement.renewalState {
        case .cancelled: L10n.premiumStatusCancelled
        case .gracePeriod: L10n.premiumStatusGracePeriod
        case .billingRetry: L10n.premiumStatusBillingRetry
        case .expired: L10n.premiumStatusExpired
        case .revoked: L10n.premiumStatusRevoked
        case .none, .active: hasPremium ? L10n.premiumStatusActive : L10n.premiumStatusExpired
        }
    }

    private var statusIcon: String {
        hasPremium ? "checkmark.seal.fill" : "xmark.seal"
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.timeStyle = .none
        return formatter
    }()
}

private struct PremiumNotice: View {
    let message: String
    let systemImage: String
    let tone: Color

    var body: some View {
        Label(message, systemImage: systemImage)
            .font(.subheadline)
            .foregroundStyle(tone)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .premiumSurface()
            .accessibilityElement(children: .combine)
    }
}

struct PremiumPressStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(isEnabled && configuration.isPressed ? 0.85 : 1)
    }
}

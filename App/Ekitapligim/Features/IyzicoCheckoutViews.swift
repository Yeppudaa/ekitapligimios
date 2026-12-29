import SwiftUI
import WebKit
import EkitapligimCore

// The card payment screens, matching the Android iyzico checkout design.

struct IyzicoPalette {
    let background, panel, field, ink, muted, line, accent, provider, warning, danger: Color

    static func current(_ scheme: ColorScheme) -> IyzicoPalette {
        scheme == .dark
            ? IyzicoPalette(background: Color(hex: 0x0C1420), panel: Color(hex: 0x142235), field: Color(hex: 0x1A2C42),
                            ink: Color(hex: 0xF4F6FA), muted: Color(hex: 0xB8C7D9), line: Color(hex: 0x40546D),
                            accent: Color(hex: 0xB0D1FF), provider: Color(hex: 0x9BBFFF), warning: Color(hex: 0xF1C47F),
                            danger: Color(hex: 0xFFB7B5))
            : IyzicoPalette(background: Color(hex: 0xF2F0E9), panel: Color(hex: 0xFFFEFC), field: Color(hex: 0xF6F8FB),
                            ink: Color(hex: 0x132842), muted: Color(hex: 0x4D6076), line: Color(hex: 0xCDD7E2),
                            accent: Color(hex: 0x234F7A), provider: Color(hex: 0x194FCB), warning: Color(hex: 0x80551D),
                            danger: Color(hex: 0x9B393D))
    }

    static let navy = Color(hex: 0x0F1F33)
    static let gold = Color(hex: 0xF3D5A1)
    static let lightInk = Color(hex: 0xDCE7F5)
    static var hero: LinearGradient {
        LinearGradient(colors: [Color(hex: 0x101F34), Color(hex: 0x203A55), Color(hex: 0x101D30)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

// MARK: - Flow

/// Presents the invoice form, the iyzico page and the order result over the Premium screen.
struct IyzicoCheckoutFlow: ViewModifier {
    @ObservedObject var model: IyzicoCheckoutModel

    private enum Route: Equatable {
        case membership
        case form(IyzicoPlan)
        case payment(URL)
        case result(IyzicoOrder)
    }

    private var route: Route? {
        if model.presenter == .premium, model.displayedScreen != nil { return .membership }
        let state = model.state
        if let url = state.openedOrder?.checkoutURL { return .payment(url) }
        if let result = state.resultOrder { return .result(result) }
        if let plan = state.draftPlan { return .form(plan) }
        return nil
    }

    @State private var openedMembership = false

    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: Binding(get: { route != nil }, set: { if !$0 { dismiss() } }),
            onDismiss: {
                if openedMembership { openedMembership = false; model.membershipClosed() }
            }) {
            Group {
                switch route {
                case .membership:
                    MembershipPage(model: model) { model.subscriptions.dismiss() }
                        .onAppear { openedMembership = true }
                case .form(let plan):
                    IyzicoBillingFormView(plan: plan, busy: model.state.busy,
                                          error: model.state.error,
                                          onBack: { model.controller.cancelDraft() },
                        onSubmit: { values, _, _ in Task { await model.controller.submit(values) } })
                case .payment(let url):
                    IyzicoPaymentPageView(url: url, endpoint: model.endpoint, failed: model.state.providerPageFailed,
                                          checking: model.state.checking, error: model.state.error,
                                          onBack: { Task { await model.controller.closePayment(returned: false) } },
                                          onReturn: { Task { await model.controller.closePayment(returned: true) } },
                                          onError: { model.controller.paymentPageFailed() },
                                          onRetry: { Task { await model.controller.checkOrder(resume: true) } })
                        .id(model.state.paymentPageAttempt)
                case .result(let order):
                    IyzicoResultView(order: order, state: model.state,
                                     onBack: { model.controller.dismissResult() },
                                     onContinue: { Task { await model.controller.checkOrder(resume: true) } },
                                     onRefresh: { Task { await model.controller.checkOrder() } },
                                     onSync: { Task { await model.controller.retryMembershipSync() } })
                case nil:
                    Color.clear
                }
            }
            .interactiveDismissDisabled(model.state.busy || route == .membership)
        }
    }

    private func dismiss() {
        switch route {
        case .membership: model.subscriptions.dismiss()
        case .form: model.controller.cancelDraft()
        case .payment: Task { await model.controller.closePayment(returned: false) }
        case .result: model.controller.dismissResult()
        case nil: break
        }
    }
}

extension View {
    func iyzicoCheckoutFlow(_ model: IyzicoCheckoutModel) -> some View {
        modifier(IyzicoCheckoutFlow(model: model))
    }
}

// MARK: - Page chrome

struct IyzicoPage<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder let content: (IyzicoPalette) -> Content

    var body: some View {
        let palette = IyzicoPalette.current(colorScheme)
        VStack(spacing: 0) {
            IyzicoBrandHeader(palette: palette)
            content(palette)
        }
        .background(palette.background.ignoresSafeArea())
        .foregroundStyle(palette.ink)
    }
}

private struct IyzicoBrandHeader: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let palette: IyzicoPalette

    var body: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                row(showSecurityText: true)
                row(showSecurityText: false)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .frame(maxWidth: 588)
            Rectangle().fill(palette.line.opacity(0.6)).frame(height: 1)
        }
        .frame(maxWidth: .infinity)
    }

    private func row(showSecurityText: Bool) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(IyzicoPalette.navy)
                .frame(width: 36, height: 36)
                .overlay { Image(systemName: "book.pages").foregroundStyle(IyzicoPalette.gold) }
                .accessibilityHidden(true)
            Text("Ekitaplığım")
                .font(.title3.weight(.bold))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                Image(systemName: "checkmark.shield").font(.footnote).accessibilityHidden(true)
                if showSecurityText && !dynamicTypeSize.isAccessibilitySize {
                    Text(IyzicoL10n.text("form.step2")).font(.caption.weight(.medium)).lineLimit(1)
                }
            }
            .foregroundStyle(palette.muted)
            Text("iyzico")
                .font(.title3.weight(.bold))
                .foregroundStyle(palette.provider)
                .lineLimit(1)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct IyzicoBackLink: View {
    let title: String
    let palette: IyzicoPalette
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "arrow.left")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.accent)
                .frame(minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The gold gradient button the Android checkout uses for its primary actions.
struct IyzicoPrimaryButton: View {
    let title: String
    var systemImage = "arrow.right"
    var busy = false
    var enabled = true
    let palette: IyzicoPalette
    var accessibilityID: String = ""
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
            let active = enabled && !busy
            HStack(spacing: 10) {
                if busy {
                    ProgressView().tint(IyzicoPalette.navy).fixedSize()
                } else {
                    Image(systemName: systemImage).fixedSize().accessibilityHidden(true)
                }
                Text(title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                if !busy { Image(systemName: "arrow.right").fixedSize().accessibilityHidden(true) }
            }
            .font(.subheadline.weight(.bold))
            .foregroundStyle(active || busy ? IyzicoPalette.navy : palette.muted)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background {
                if active || busy {
                    shape.fill(LinearGradient(colors: [Color(hex: 0xF4DCAE), Color(hex: 0xE7BE78), Color(hex: 0xF2D5A0)],
                                              startPoint: .leading, endPoint: .trailing))
                } else {
                    shape.fill(palette.field)
                }
            }
            .overlay { shape.strokeBorder(active || busy ? Color(hex: 0xD6AC67) : palette.line, lineWidth: 1) }
            .contentShape(shape)
        }
        .buttonStyle(PremiumPressStyle())
        .disabled(!enabled || busy)
        .accessibilityLabel(title)
        .accessibilityIdentifier(accessibilityID)
    }
}

private struct IyzicoHeroStatus: View {
    let title: String
    let detail: String
    let systemImage: String
    let accent: Color
    let loading: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ZStack {
                Circle().fill(accent.opacity(0.15))
                if loading { ProgressView().tint(accent) }
                else { Image(systemName: systemImage).font(.title2).foregroundStyle(accent) }
            }
            .frame(width: 49, height: 49)
            .accessibilityHidden(true)
            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(IyzicoPalette.lightInk)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IyzicoPalette.hero)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Invoice form

struct IyzicoBillingFormView: View {
    let plan: IyzicoPlan
    let busy: Bool
    let error: String?
    var quote: MembershipQuote? = nil
    var notice: String? = nil
    let onBack: () -> Void
    let onSubmit: ([IyzicoBillingField: String], Bool, Bool) -> Void

    @State var accepted = false
    @State private var confirmNow = false
    @State private var values: [IyzicoBillingField: String] = [:]
    private var billingValues: [IyzicoBillingField: String] { IyzicoCheckoutPolicy.billingValues(values) }
    @FocusState private var focus: IyzicoBillingField?

    private var ready: Bool {
        guard let quote else { return IyzicoCheckoutPolicy.isComplete(billingValues) }
        return (try? quote.checkoutFields(values, recurring: accepted, payNow: confirmNow)) != nil
    }

    private var subtitle: String {
        guard let quote else { return IyzicoL10n.text("form.subtitle") }
        guard let current = quote.from else { return memberText("beginBody") }
        return memberText("upgradeBody", plan.displayTitle, IyzicoCheckoutPolicy.payAmount(plan.amountMinor), current.title)
    }
    var body: some View {
        IyzicoPage { palette in
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        IyzicoBackLink(title: IyzicoL10n.text("form.back"), palette: palette, enabled: !busy, action: onBack)
                            .accessibilityIdentifier(quote == nil ? "iyzico.back" : "membership.back")
                        VStack(alignment: .leading, spacing: 0) {
                            IyzicoPlanSummary(plan: plan)
                            VStack(alignment: .leading, spacing: 15) {
                                IyzicoBillingSteps(recurring: quote != nil, palette: palette)
                                if let notice { Text(notice).foregroundStyle(palette.accent) }
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(quote == nil ? IyzicoL10n.text("form.title") : memberText(quote?.from == nil ? "begin" : "upgrade"))
                                        .font(.title3.weight(.bold))
                                        .accessibilityAddTraits(.isHeader)
                                    Text(subtitle)
                                        .font(.subheadline)
                                        .foregroundStyle(palette.muted)
                                }
                                .fixedSize(horizontal: false, vertical: true)
                                if let error {
                                    Label(error, systemImage: "info.circle")
                                        .font(.footnote)
                                        .foregroundStyle(palette.danger)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .padding(12)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(palette.danger.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                                        .id("error")
                                        .accessibilityIdentifier("iyzico.form.error")
                                }
                                fields(palette)
                                securityNote(palette)
                                if let quote {
                                    RecurringTerms(plan: plan, accepted: $accepted, invoice: true,
                                                   upgrade: quote.from != nil, confirmNow: $confirmNow)
                                        .disabled(busy)
                                }
                                Rectangle().fill(palette.line).frame(height: 1)
                                billingInfo(palette)
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 19)
                        }
                        .background(palette.panel)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(palette.line, lineWidth: 1) }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 14)
                    .frame(maxWidth: 588)
                    .frame(maxWidth: .infinity)
                }
                .accessibilityIdentifier(quote == nil ? "iyzico.scroll" : "membership.scroll")
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: error) { _, newValue in
                    if newValue != nil { withAnimation { proxy.scrollTo("error", anchor: .center) } }
                }
            }
            payBar(palette)
                .layoutPriority(1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(quote == nil ? "iyzico.form" : "membership.form")
    }

    @ViewBuilder private func fields(_ palette: IyzicoPalette) -> some View {
        VStack(spacing: 9) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    field(.name, palette).frame(minWidth: 140)
                    field(.surname, palette).frame(minWidth: 140)
                }
                VStack(spacing: 9) {
                    field(.name, palette)
                    field(.surname, palette)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    field(.phone, palette).frame(minWidth: 150)
                    field(.city, palette).frame(minWidth: 150)
                }
                VStack(spacing: 9) {
                    field(.phone, palette)
                    field(.city, palette)
                }
            }
        }
    }

    private func field(_ spec: IyzicoBillingField, _ palette: IyzicoPalette) -> some View {
        let focused = focus == spec
        let binding = Binding(get: { values[spec] ?? "" }, set: { values[spec] = $0 })
        return VStack(alignment: .leading, spacing: 3) {
            Text(IyzicoL10n.text("field.\(spec.rawValue)"))
                .font(.caption.weight(.semibold))
                .accessibilityHidden(true)
            HStack(spacing: 8) {
                Image(systemName: Self.icon(spec))
                    .font(.footnote)
                    .foregroundStyle(focused ? palette.accent : palette.muted)
                    .accessibilityHidden(true)
                Group {
                    if spec == .address {
                        TextField(IyzicoL10n.text("field.address.hint"), text: binding, axis: .vertical)
                            .lineLimit(1...4)
                    } else {
                        TextField(IyzicoL10n.text("field.\(spec.rawValue).hint"), text: binding)
                    }
                }
                .font(.subheadline)
                .textContentType(Self.contentType(spec))
                .keyboardType(spec == .phone ? .phonePad : .default)
                .textInputAutocapitalization(spec == .phone ? .never : .words)
                .autocorrectionDisabled()
                .submitLabel(spec == .city ? .done : .next)
                .focused($focus, equals: spec)
                .onSubmit { advance(from: spec) }
                .disabled(busy)
                .accessibilityLabel(IyzicoL10n.text("field.\(spec.rawValue)"))
                .accessibilityIdentifier((quote == nil ? "iyzico.field." : "membership.") + spec.rawValue)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            .background(palette.field, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(focused ? palette.accent : palette.line, lineWidth: 1)
            }
            .contentShape(Rectangle())
            .onTapGesture { focus = spec }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func advance(from spec: IyzicoBillingField) {
        let all: [IyzicoBillingField] = [.name, .surname, .phone, .city]
        guard let index = all.firstIndex(of: spec), index + 1 < all.count else { focus = nil; return }
        focus = all[index + 1]
    }

    private func securityNote(_ palette: IyzicoPalette) -> some View {
        Label {
            Text(quote == nil ? IyzicoL10n.text("form.security") : memberText("security"))
                .font(.footnote).foregroundStyle(palette.muted)
        } icon: {
            Image(systemName: "checkmark.shield").foregroundStyle(palette.accent)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.field, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(palette.line, lineWidth: 1) }
    }

    private func billingInfo(_ palette: IyzicoPalette) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "info.circle").foregroundStyle(palette.accent).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(IyzicoL10n.text("form.whyTitle")).font(.subheadline.weight(.bold))
                Text(IyzicoL10n.text("form.whyBody")).font(.footnote).foregroundStyle(palette.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func payBar(_ palette: IyzicoPalette) -> some View {
        VStack(spacing: 10) {
            Text(IyzicoCheckoutPresentationText.selectedPackage(plan.displayTitle))
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            IyzicoPrimaryButton(
                title: busy ? IyzicoL10n.text("checkout.preparing") : (quote == nil
                    ? IyzicoCheckoutPolicy.payTitle(plan.amountMinor)
                    : PremiumOffer.cardTitle(price: IyzicoCheckoutPolicy.lira(plan.amountMinor))),
                systemImage: quote == nil ? "lock.fill" : "creditcard", busy: busy,
                enabled: ready, palette: palette,
                accessibilityID: quote == nil ? "iyzico.form.submit" : "membership.pay"
            ) {
                focus = nil
                onSubmit(quote == nil ? billingValues : values, accepted, confirmNow)
            }
            if focus == nil {
                IyzicoPaymentMarks(palette: palette)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: 588)
        .frame(maxWidth: .infinity)
        .background(palette.panel.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1) }
    }

    private static func icon(_ field: IyzicoBillingField) -> String {
        switch field {
        case .name: "person"
        case .surname: "person.text.rectangle"
        case .phone: "iphone"
        case .city: "mappin.and.ellipse"
        case .country: "globe"
        case .address: "house"
        }
    }

    private static func contentType(_ field: IyzicoBillingField) -> UITextContentType {
        switch field {
        case .name: .givenName
        case .surname: .familyName
        case .phone: .telephoneNumber
        case .city: .addressCity
        case .country: .countryName
        case .address: .fullStreetAddress
        }
    }
}

enum IyzicoCheckoutPresentationText {
    static func selectedPackage(_ name: String) -> String {
        String(format: IyzicoL10n.text("checkout.selectedPackage"), name)
    }
}

struct IyzicoPaymentMarks: View {
    let palette: IyzicoPalette

    var body: some View {
        VStack(spacing: 5) {
            Label(IyzicoL10n.text("form.step2"), systemImage: "checkmark.shield")
                .font(.caption.weight(.medium))
                .foregroundStyle(palette.muted)
            Image("IyzicoPaymentMarks")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 222)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color(hex: 0xFFFEFC), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityLabel("iyzico · " + IyzicoL10n.text("form.cards"))
        }
    }
}

struct IyzicoBillingSteps: View {
    let recurring: Bool
    let palette: IyzicoPalette

    var body: some View {
        HStack(spacing: 9) {
            step("1", IyzicoL10n.text(recurring ? "member.billing" : "form.step1"), active: true, palette: palette)
            Rectangle().fill(palette.line).frame(width: 16, height: 1).accessibilityHidden(true)
            step("2", IyzicoL10n.text("form.step2"), active: false, palette: palette)
        }
    }

    private func step(_ number: String, _ title: String, active: Bool, palette: IyzicoPalette) -> some View {
        HStack(spacing: 6) {
            Text(number)
                .font(.caption2.weight(.bold))
                .foregroundStyle(active ? .white : palette.muted)
                .frame(width: 24, height: 24)
                .background(active ? IyzicoPalette.navy : palette.field, in: Circle())
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(active ? palette.ink : palette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct IyzicoPlanSummary: View {
    let plan: IyzicoPlan

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(IyzicoL10n.text(plan.isVipSupporter ? "form.badge.vip" : "form.badge.premium"),
                      systemImage: "crown")
                    .font(.caption2.weight(.bold))
                    .tracking(0.8)
                    .foregroundStyle(IyzicoPalette.gold)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .overlay { Capsule().strokeBorder(IyzicoPalette.gold.opacity(0.55), lineWidth: 1) }
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Image(plan.isVipSupporter ? VipStyle.artwork : "catalog_scenic_reading")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 37, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                    .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(IyzicoPalette.gold.opacity(0.85), lineWidth: 1) }
                    .rotationEffect(.degrees(-9))
                    .padding(.trailing, 6)
                    .accessibilityHidden(true)
            }
            Rectangle().fill(Color.white.opacity(0.18)).frame(height: 1)
            Text(IyzicoL10n.text("form.summary"))
                .font(.caption.weight(.bold))
                .foregroundStyle(IyzicoPalette.gold)
                .accessibilityAddTraits(.isHeader)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    name.frame(maxWidth: .infinity, alignment: .leading)
                    total(.trailing)
                }
                VStack(alignment: .leading, spacing: 7) {
                    name
                    total(.leading)
                }
            }
            Rectangle().fill(Color.white.opacity(0.18)).frame(height: 1)
            Label(IyzicoL10n.text(plan.isSubscription ? "member.secure" : "form.oneTime"), systemImage: "checkmark.shield")
                .font(.caption.weight(.medium))
                .foregroundStyle(IyzicoPalette.lightInk)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IyzicoPalette.hero)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("iyzico.plan.summary")
    }

    private var name: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(plan.displayTitle).font(.headline).foregroundStyle(.white)
            Text(plan.termLabel).font(.caption).foregroundStyle(IyzicoPalette.lightInk)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func total(_ alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(IyzicoCheckoutPolicy.lira(plan.amountMinor)).font(.title2.weight(.bold)).foregroundStyle(IyzicoPalette.gold)
            Text(IyzicoL10n.text(plan.isSubscription ? "member.amount" : "form.total")).font(.caption).foregroundStyle(IyzicoPalette.lightInk)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - iyzico page

struct IyzicoPaymentPageView: View {
    var form: MembershipForm? = nil
    let url: URL
    let endpoint: URL
    let failed: Bool
    let checking: Bool
    let error: String?
    let onBack: () -> Void
    let onReturn: () -> Void
    let onError: () -> Void
    let onRetry: () -> Void

    @State private var visible = false

    var body: some View {
        IyzicoPage { palette in
            IyzicoBackLink(title: IyzicoL10n.text("page.back"), palette: palette, action: onBack)
                .padding(.horizontal, 16)
                .frame(maxWidth: 588)
            ZStack {
                if failed {
                    providerStatus(palette, failed: true)
                } else {
                    IyzicoWebView(form: form, url: url, endpoint: endpoint, onVisible: { visible = true },
                                  onReturn: onReturn, onError: onError)
                        .accessibilityHidden(!visible)
                    if !visible { providerStatus(palette, failed: false) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .task(id: url) {
            // A page that never renders is treated as a failed load, as on Android.
            try? await Task.sleep(nanoseconds: 45_000_000_000)
            if !visible && !Task.isCancelled { onError() }
        }
        .accessibilityIdentifier("iyzico.payment")
    }

    private func providerStatus(_ palette: IyzicoPalette, failed: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                IyzicoHeroStatus(
                    title: IyzicoL10n.text(failed ? "page.failed" : "page.opening"),
                    detail: IyzicoL10n.text(failed ? "page.failedDetail" : "page.openingDetail"),
                    systemImage: failed ? "exclamationmark.circle" : "lock",
                    accent: failed ? Color(hex: 0xFFB7B5) : IyzicoPalette.gold,
                    loading: !failed
                )
                if failed {
                    VStack(alignment: .leading, spacing: 10) {
                        if let error {
                            Text(error).font(.footnote).foregroundStyle(palette.danger).fixedSize(horizontal: false, vertical: true)
                        }
                        IyzicoPrimaryButton(title: IyzicoL10n.text(checking ? "status.checkingButton" : "page.reopen"),
                                            systemImage: "arrow.clockwise", busy: checking, palette: palette, action: onRetry)
                    }
                    .padding(16)
                }
            }
            .background(palette.panel)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(palette.line, lineWidth: 1) }
            .padding(16)
            .frame(maxWidth: 588)
            .frame(maxWidth: .infinity)
        }
        .background(palette.background)
    }
}

/// iyzico's hosted page. Only HTTPS loads; our own host may only show the iyzico callback, and the
/// result path closes the page. Card data stays inside iyzico's page and a non-persistent store.
struct IyzicoWebView: UIViewRepresentable {
    var form: MembershipForm? = nil
    let url: URL
    let endpoint: URL
    let onVisible: () -> Void
    let onReturn: () -> Void
    let onError: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        view.allowsLinkPreview = false
        view.isOpaque = false
        view.backgroundColor = .clear
        if let form {
            view.loadHTMLString(form.html, baseURL: endpoint)
        } else {
            view.load(URLRequest(url: url))
        }
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.stopLoading()
        uiView.navigationDelegate = nil
        uiView.uiDelegate = nil
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: IyzicoWebView
        private var returned = false

        init(_ parent: IyzicoWebView) { self.parent = parent }

        private func policy(_ url: URL, main: Bool) -> IyzicoCheckoutPolicy.NavigationDecision {
            if parent.form != nil {
                return MembershipForm.navigation(to: url, endpoint: parent.endpoint, main: main)
            }
            return IyzicoCheckoutPolicy.navigation(to: url, endpoint: parent.endpoint, isMainFrame: main)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard parent.form != nil, let url = webView.url, url.host == parent.endpoint.host,
                  ["/abonelik-ve-odemeler/donus", "/abonelik-ve-odemeler/donus/"].contains(url.path)
            else { return }
            completeReturn()
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let target = navigationAction.request.url else { return decisionHandler(.cancel) }
            let mainFrame = navigationAction.targetFrame?.isMainFrame ?? true
            switch policy(target, main: mainFrame) {
            case .allow:
                if navigationAction.targetFrame == nil {
                    // A bank page asking for a new window opens in this one.
                    webView.load(navigationAction.request)
                    return decisionHandler(.cancel)
                }
                decisionHandler(.allow)
            case .block:
                decisionHandler(.cancel)
            case .returned:
                decisionHandler(.cancel)
                completeReturn()
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if let target = navigationResponse.response.url,
               policy(target, main: navigationResponse.isForMainFrame) == .returned {
                decisionHandler(.cancel)
                completeReturn()
                return
            }
            if navigationResponse.isForMainFrame, let http = navigationResponse.response as? HTTPURLResponse,
               http.statusCode >= 400 {
                decisionHandler(.cancel)
                parent.onError()
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            parent.onVisible()
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            report(error)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            report(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            parent.onError()
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let target = navigationAction.request.url,
               policy(target, main: true) == .allow {
                webView.load(navigationAction.request)
            }
            return nil
        }

        private func completeReturn() {
            guard !returned else { return }
            returned = true
            parent.onReturn()
        }

        private func report(_ error: Error) {
            let error = error as NSError
            // Cancelled loads are our own interceptions, not failures.
            if returned || error.code == NSURLErrorCancelled
                || (error.domain == "WebKitErrorDomain" && error.code == 102) { return }
            parent.onError()
        }
    }
}

// MARK: - Result

struct IyzicoResultView: View {
    let order: IyzicoOrder
    let state: IyzicoCheckoutState
    let onBack: () -> Void
    let onContinue: () -> Void
    let onRefresh: () -> Void
    let onSync: () -> Void

    var body: some View {
        IyzicoPage { palette in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    IyzicoBackLink(title: IyzicoL10n.text("form.back"), palette: palette, action: onBack)
                    IyzicoOrderCard(order: order, justReturned: state.justReturned, membershipSynced: state.membershipSynced,
                                    checking: state.checking, notice: state.error ?? state.notice,
                                    onContinue: onContinue, onRefresh: onRefresh, onSelectPlan: onBack, onSync: onSync,
                                    onDone: onBack)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .frame(maxWidth: 588)
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityIdentifier("iyzico.result")
    }
}

/// The Android order card: a status header, the order summary and the next action.
struct IyzicoOrderCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let order: IyzicoOrder
    let justReturned: Bool
    let membershipSynced: Bool?
    let checking: Bool
    let notice: String?
    let onContinue: () -> Void
    let onRefresh: () -> Void
    let onSelectPlan: () -> Void
    let onSync: () -> Void
    var onDone: (() -> Void)? = nil

    var body: some View {
        let palette = IyzicoPalette.current(colorScheme)
        let awaiting = order.status.awaitsResult
        let canContinue = order.status == .open && order.checkoutURL != nil
        VStack(alignment: .leading, spacing: 0) {
            IyzicoHeroStatus(title: texts.title, detail: texts.detail, systemImage: icon, accent: accent,
                             loading: verifying || checking)
            VStack(alignment: .leading, spacing: 13) {
                VStack(alignment: .leading, spacing: 8) {
                    Label(IyzicoL10n.text("status.summary"), systemImage: "doc.text")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.accent)
                    Text(order.displayTitle).font(.headline)
                    Rectangle().fill(palette.line).frame(height: 1)
                    HStack {
                        Text(IyzicoL10n.text(order.status == .paid ? "status.paidAmount" : "status.orderAmount"))
                            .font(.footnote)
                            .foregroundStyle(palette.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(IyzicoCheckoutPolicy.lira(order.amountMinor)).font(.headline)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(13)
                .background(palette.field, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(palette.line, lineWidth: 1) }
                .accessibilityElement(children: .combine)
                if let notice {
                    Text(notice)
                        .font(.footnote)
                        .foregroundStyle(awaiting ? palette.warning : palette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if awaiting {
                    let resumeFirst = canContinue && !justReturned
                    IyzicoPrimaryButton(
                        title: IyzicoL10n.text(checking ? "status.checkingButton" : resumeFirst ? "status.continue" : "status.check"),
                        systemImage: resumeFirst ? "lock.fill" : "arrow.clockwise", busy: checking, palette: palette,
                        action: resumeFirst ? onContinue : onRefresh)
                    if canContinue {
                        Button(IyzicoL10n.text(justReturned ? "status.continue" : "status.check"),
                               action: justReturned ? onContinue : onRefresh)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.accent)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .disabled(checking)
                    }
                } else if order.status != .paid {
                    IyzicoPrimaryButton(title: IyzicoL10n.text("status.plans"), palette: palette, action: onSelectPlan)
                } else if membershipSynced == false {
                    IyzicoPrimaryButton(title: IyzicoL10n.text("status.sync"), systemImage: "arrow.clockwise",
                                        palette: palette, action: onSync)
                } else if membershipSynced == true, let onDone {
                    IyzicoPrimaryButton(title: IyzicoL10n.text("status.done"), systemImage: "checkmark.circle",
                                        palette: palette, action: onDone)
                }
            }
            .padding(17)
        }
        .background(palette.panel)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(palette.line, lineWidth: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("iyzico.order.status")
    }

    private var verifying: Bool {
        order.status == .checking || order.status == .pending || (order.status == .open && (justReturned || checking))
    }

    private var texts: (title: String, detail: String) {
        func pair(_ key: String) -> (String, String) { (IyzicoL10n.text("status.\(key).title"), IyzicoL10n.text("status.\(key).detail")) }
        switch order.status {
        case .open: return checking ? pair("checking") : justReturned ? pair("waiting") : pair("open")
        case .checking, .pending: return pair("waiting")
        case .paid:
            let detail = membershipSynced == true ? "status.paid.synced"
                : membershipSynced == false ? "status.paid.retry" : "status.paid.syncing"
            return (IyzicoL10n.text("status.paid.title"), IyzicoL10n.text(detail))
        case .failed: return pair("failed")
        case .expired: return pair("expired")
        }
    }

    private var icon: String {
        switch order.status {
        case .paid: "checkmark.circle"
        case .failed: "exclamationmark.circle"
        default: "clock"
        }
    }

    private var accent: Color {
        switch order.status {
        case .paid: Color(hex: 0xA4E5C8)
        case .failed: Color(hex: 0xFFB7B5)
        default: IyzicoPalette.gold
        }
    }
}

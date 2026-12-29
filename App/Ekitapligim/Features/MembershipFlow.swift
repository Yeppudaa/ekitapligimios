import SwiftUI
import EkitapligimCore

func memberText(_ key: String, _ values: String...) -> String {
    let template = IyzicoL10n.text("member." + key)
    return values.isEmpty ? template : String(format: template, arguments: values)
}

func memberDate(_ seconds: Int) -> String {
    var style = Date.FormatStyle.dateTime.day().month(.abbreviated).year().hour().minute()
    style.locale = Locale(identifier: Locale.preferredLanguages.first?.hasPrefix("tr") == true ? "tr_TR" : "en_US")
    style.timeZone = TimeZone(identifier: "Europe/Istanbul") ?? .current
    return Date(timeIntervalSince1970: TimeInterval(seconds)).formatted(style)
}

extension View {
    func membershipFlow(_ model: IyzicoCheckoutModel, enabled: Bool = true, plans: (() -> Void)? = nil) -> some View {
        modifier(MembershipPresenter(model: model, enabled: enabled, plans: plans))
    }
}

private struct MembershipPresenter: ViewModifier {
    @ObservedObject var model: IyzicoCheckoutModel
    let enabled: Bool
    let plans: (() -> Void)?
    @State private var openPlans = false

    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: Binding(get: {
            enabled && model.membership.screen != nil
        }, set: { if !$0 { model.subscriptions.dismiss() } }), onDismiss: {
            model.consentPlan = nil
            if openPlans { openPlans = false; plans?() }
            Task {
                await model.controller.refresh(reportFailure: false)
                await model.refreshOptions()
            }
        }) {
            MembershipPage(model: model) {
                openPlans = true
                model.subscriptions.dismiss()
            }
            .interactiveDismissDisabled()
        }
    }
}

private struct MembershipPage: View {
    @ObservedObject var model: IyzicoCheckoutModel
    let plans: () -> Void
    @State private var failed = false
    @State private var attempt = 0
    private var flow: IyzicoMembershipController { model.subscriptions }
    private var state: MembershipState { model.membership }

    var body: some View {
        Group {
            if case .provider(let form) = state.screen {
                IyzicoPaymentPageView(form: form, url: flow.endpoint, endpoint: flow.endpoint,
                    failed: failed, checking: state.busy, error: state.error,
                    onBack: { failed = false; Task { await flow.check() } },
                    onReturn: { failed = false; Task { await flow.check(returned: true) } },
                    onError: { failed = true }, onRetry: { failed = false; attempt += 1 })
                    .id(attempt)
            } else {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            if state.busy { ProgressView().frame(maxWidth: .infinity) }
                            if let notice = state.notice { Text(notice).foregroundStyle(Winter.pine) }
                            if let error = state.error { Text(error).foregroundStyle(Winter.red) }
                            switch state.screen {
                            case .invoice(let quote):
                                MembershipInvoice(quote: quote, flow: flow, accepted: quote.from == nil && model.consentPlan == quote.plan)
                                    .id(quote.from?.mode ?? "new")
                            case .center:
                                if let center = state.center {
                                    MembershipDashboard(center: center, flow: flow, plans: plans)
                                } else {
                                    Button(memberText("retry")) { Task { await flow.showCenter() } }
                                }
                            case .result(_, let message, _):
                                Text(IyzicoL10n.text(message)).font(.headline)
                                if state.canResume {
                                    Button(memberText("continue")) { flow.resume() }
                                }
                                if ["member.waiting", "member.sync", "member.unknown"].contains(message) {
                                    Button(memberText("check")) { Task { await flow.check() } }
                                }
                                Button(memberText("done")) { flow.dismiss() }
                            default: EmptyView()
                            }
                        }
                        .disabled(state.busy)
                        .frame(maxWidth: 640, alignment: .leading).padding(16)
                        .frame(maxWidth: .infinity)
                    }
                    .accessibilityIdentifier("membership.scroll")
                    .scrollDismissesKeyboard(.interactively)
                    .foregroundStyle(Winter.ink).background(Winter.paper)
                    .navigationTitle(memberText("title"))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbarBackground(Winter.navy, for: .navigationBar)
                    .toolbarBackground(.visible, for: .navigationBar)
                    .toolbarColorScheme(.dark, for: .navigationBar)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button { flow.dismiss() } label: { Image(systemName: "xmark") }
                                .accessibilityLabel(L10n.commonClose).disabled(state.busy)
                        }
                        if case .center = state.screen {
                            ToolbarItem(placement: .primaryAction) {
                                Button { Task { await flow.showCenter() } } label: { Image(systemName: "arrow.clockwise") }
                                    .accessibilityLabel(memberText("check")).disabled(state.busy)
                            }
                        }
                    }
                }
                .preferredColorScheme(.light)
            }
        }
    }
}

struct RecurringTerms: View {
    let plan: IyzicoPlan
    @Binding var accepted: Bool
    var invoice = false
    var upgrade = false
    @Binding var confirmNow: Bool
    @State private var expanded = false

    private var frequency: String {
        switch plan.id {
        case 1: memberText("month")
        case 2: memberText("quarter")
        case 3: memberText("half")
        default: memberText(plan.lengthUnit == "month" ? "months12" : "year")
        }
    }

    var body: some View {
        let amount = IyzicoCheckoutPolicy.payAmount(plan.amountMinor)
        VStack(alignment: .leading, spacing: 10) {
            Text(memberText("tagline"))
            Button { expanded.toggle() } label: {
                HStack {
                    Text(memberText("terms")).bold().multilineTextAlignment(.leading)
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                }.frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(memberText("terms"))
            .accessibilityIdentifier(invoice ? "membership.terms" : "premium.terms")
            if expanded {
                VStack(alignment: .leading, spacing: 10) {
                    Text(memberText("price", plan.displayTitle, amount, frequency, amount))
                    Text(memberText("renewal")).accessibilityIdentifier(invoice ? "membership.renewal" : "premium.renewal")
                    if let url = URL(string: "https://ekitapligim.com/help/terms/#refund") {
                        Link(memberText("refund"), destination: url).frame(minHeight: 44)
                    }
                }.padding(.vertical, 8)
            }
            Divider()
            if upgrade {
                Toggle(memberText("confirmNow", plan.displayTitle), isOn: $confirmNow)
                    .accessibilityIdentifier("membership.now")
            }
            Toggle(memberText("accept"), isOn: $accepted).accessibilityIdentifier("membership.recurring")
        }
        .font(.subheadline).fixedSize(horizontal: false, vertical: true)
        .tint(Winter.pine)
    }
}

private struct MembershipInvoice: View {
    let quote: MembershipQuote
    let flow: IyzicoMembershipController
    @State private var buyer: [IyzicoBillingField: String] = [:]
    @State var accepted: Bool
    @State private var confirmNow = false
    @State private var confirmStop = false

    var body: some View {
        let plan = quote.plan
        let price = IyzicoCheckoutPolicy.payAmount(plan.amountMinor)
        let ready = (try? quote.checkoutFields(buyer, recurring: accepted, payNow: confirmNow)) != nil
        IyzicoPlanSummary(plan: plan).clipShape(RoundedRectangle(cornerRadius: 18))
        if !quote.needsStop { IyzicoBillingSteps(recurring: true, palette: .current(.light)) }
        Text(memberText(quote.from == nil ? "begin" : "upgrade")).font(.title2.bold())
        if quote.needsStop, let current = quote.from {
            Text(memberText("immediate")).bold()
            Text(memberText("stopFirst", price))
            Text(memberText("noPayment", memberDate(current.end)))
            Toggle(memberText("stopConsent"), isOn: $confirmStop)
            Button(memberText("proceed")) {
                Task { await flow.stopForUpgrade(confirmed: confirmStop) }
            }
            .buttonStyle(.borderedProminent).foregroundStyle(.white).disabled(!confirmStop)
            .accessibilityIdentifier("membership.upgrade.stop")
        } else {
            if let current = quote.from {
                Text(memberText("upgradeBody", plan.displayTitle, price, current.title))
            } else {
                Text(memberText("beginBody"))
            }
            ForEach([IyzicoBillingField.name, .surname, .phone, .city], id: \.self) { field in
                VStack(alignment: .leading, spacing: 4) {
                    Text(IyzicoL10n.text("field." + field.rawValue)).font(.subheadline.bold())
                    TextField(IyzicoL10n.text("field." + field.rawValue + ".hint"),
                              text: Binding(get: { buyer[field] ?? "" }, set: { buyer[field] = $0 }))
                        .keyboardType(field == .phone ? .phonePad : .default)
                        .textContentType(field == .phone ? .telephoneNumber : nil)
                        .textFieldStyle(.roundedBorder).frame(minHeight: 44)
                        .accessibilityIdentifier("membership." + field.rawValue)
                }
            }
            Text(memberText("security")).font(.subheadline)
            DisclosureGroup(IyzicoL10n.text("form.whyTitle")) { Text(IyzicoL10n.text("form.whyBody")) }
            RecurringTerms(plan: plan, accepted: $accepted, invoice: true, upgrade: quote.from != nil, confirmNow: $confirmNow)
            Button {
                Task { await flow.submit(buyer, recurring: accepted, payNow: confirmNow) }
            } label: {
                Text(PremiumOffer.cardTitle(price: IyzicoCheckoutPolicy.lira(plan.amountMinor))).font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 46)
            }
            .buttonStyle(.borderedProminent).tint(Winter.pine)
            .foregroundStyle(ready ? Color.white : Winter.ink).disabled(!ready)
            .accessibilityIdentifier("membership.pay")
        }
    }
}

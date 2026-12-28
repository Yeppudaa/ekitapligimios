import Foundation

/// Premium plans sold through the website's iyzico Checkout Form (`/iyzico/mobil`), as in the Android app.
public struct IyzicoPlan: Equatable, Sendable, Identifiable {
    public static let vipSupporterCode = "vip_destekci"

    public let id: Int
    public let code: String
    public let title: String
    public let amountMinor: Int64
    public let lengthUnit: String
    public let lengthAmount: Int
    public let canPurchase: Bool
    public let active: Bool
    public let endsAt: Int64

    public init(id: Int, code: String, title: String, amountMinor: Int64, lengthUnit: String, lengthAmount: Int,
                canPurchase: Bool, active: Bool, endsAt: Int64) {
        self.id = id
        self.code = code
        self.title = title
        self.amountMinor = amountMinor
        self.lengthUnit = lengthUnit
        self.lengthAmount = lengthAmount
        self.canPurchase = canPurchase
        self.active = active
        self.endsAt = endsAt
    }

    /// Server titles carry a decorative sparkle prefix.
    public var displayTitle: String {
        var title = Substring(title)
        while let first = title.first, first == "✨" || first.isWhitespace { title = title.dropFirst() }
        return String(title)
    }

    public var isVipSupporter: Bool { code == Self.vipSupporterCode }
    public var isYearly: Bool { code == "yillik" }

    public var termLabel: String {
        switch lengthUnit {
        case "day": return String(format: IyzicoL10n.text("term.day"), lengthAmount)
        case "week": return String(format: IyzicoL10n.text("term.week"), lengthAmount)
        case "month": return String(format: IyzicoL10n.text("term.month"), lengthAmount)
        case "year": return String(format: IyzicoL10n.text("term.year"), lengthAmount)
        default: return IyzicoL10n.text("term.lifetime")
        }
    }
}

public enum IyzicoOrderStatus: String, Equatable, Sendable {
    case open, checking, pending, paid, failed, expired

    public var awaitsResult: Bool { self == .open || self == .checking || self == .pending }
}

public struct IyzicoOrder: Equatable, Sendable {
    public let reference: String
    public let status: IyzicoOrderStatus
    public let title: String
    public let amountMinor: Int64
    public let checkoutURL: URL?
    public let expiresIn: Int
    public let planID: Int

    public init(reference: String, status: IyzicoOrderStatus, title: String, amountMinor: Int64,
                checkoutURL: URL? = nil, expiresIn: Int = 0, planID: Int = 0) {
        self.reference = reference
        self.status = status
        self.title = title
        self.amountMinor = amountMinor
        self.checkoutURL = checkoutURL
        self.expiresIn = expiresIn
        self.planID = planID
    }

    public var displayTitle: String {
        IyzicoPlan(id: planID, code: "", title: title, amountMinor: amountMinor, lengthUnit: "", lengthAmount: 0,
                   canPurchase: false, active: false, endsAt: 0).displayTitle
    }
}

public struct IyzicoCatalog: Equatable, Sendable {
    public let plans: [IyzicoPlan]
    public let order: IyzicoOrder?
    public let checkoutReady: Bool

    public init(plans: [IyzicoPlan], order: IyzicoOrder?, checkoutReady: Bool) {
        self.plans = plans
        self.order = order
        self.checkoutReady = checkoutReady
    }

    public func with(order: IyzicoOrder?) -> IyzicoCatalog {
        IyzicoCatalog(plans: plans, order: order, checkoutReady: checkoutReady)
    }

    /// The server keeps returning the last paid order after its term ends. Show it only while its plan is active.
    public var visibleOrder: IyzicoOrder? {
        guard let order else { return nil }
        if order.status == .paid, !plans.contains(where: { $0.id == order.planID && $0.active }) { return nil }
        return order
    }

    /// Ordered as on the website; VIP Destekçi has its own card.
    public var membershipPlans: [IyzicoPlan] { plans.filter { !$0.code.isEmpty && !$0.isVipSupporter } }
    public var vipSupporterPlan: IyzicoPlan? { plans.first { $0.isVipSupporter } }
}

public enum IyzicoCheckoutError: Error, Equatable, Sendable {
    case server(code: String, message: String?)
    case authenticationRequired
    case invalidResponse
    case invalidConfiguration
    case network

    public var code: String? {
        if case .server(let code, _) = self { return code }
        return nil
    }

    /// The same wording as the Android checkout.
    public var userMessage: String {
        switch self {
        case .authenticationRequired: return IyzicoL10n.text("error.login")
        case .server(let code, let message):
            switch code {
            case "login_required": return IyzicoL10n.text("error.login")
            case "account_unavailable": return IyzicoL10n.text("error.account")
            case "invalid_buyer":
                if let message, !message.isEmpty { return message }
                return IyzicoL10n.text("error.buyer")
            case "price_changed", "order_changed", "plan_unavailable": return IyzicoL10n.text("error.planChanged")
            case "upgrade_changed", "membership_changed": return IyzicoL10n.text("member.changed")
            case "subscription_exists": return IyzicoL10n.text("member.blocked")
            case "renewal_unconfirmed": return IyzicoL10n.text("member.unconfirmed")
            case "consent_required": return IyzicoL10n.text("member.consent")
            case "payment_unresolved": return IyzicoL10n.text("error.unresolved")
            case "checkout_unavailable", "initialize_failed": return IyzicoL10n.text("error.unavailable")
            default: return IyzicoL10n.text("error.generic")
            }
        case .invalidResponse, .invalidConfiguration, .network: return IyzicoL10n.text("error.generic")
        }
    }

    public var requiresLogin: Bool {
        self == .authenticationRequired || code == "login_required"
    }

    /// After these the selected plan or price is stale and the catalog must be reloaded.
    public var invalidatesSelection: Bool {
        ["plan_unavailable", "price_changed", "order_changed", "payment_unresolved"].contains(code ?? "")
    }
}

public enum IyzicoBillingField: String, CaseIterable, Sendable {
    case name, surname, phone, city, country, address
}

/// Formats and checks values shared by the checkout screens.
public enum IyzicoCheckoutPolicy {
    /// "₺2.500,00" — deterministic on every platform, matching the Android "tr-TR" currency format.
    public static func lira(_ minor: Int64) -> String { "₺" + amount(minor) }

    /// "2.500,00 ₺" — used inside the pay button, as on Android.
    public static func payAmount(_ minor: Int64) -> String { amount(minor) + " ₺" }

    private static func amount(_ minor: Int64) -> String {
        let negative = minor < 0
        let value = minor.magnitude
        var whole = String(value / 100)
        var grouped = ""
        while whole.count > 3 {
            grouped = "." + whole.suffix(3) + grouped
            whole = String(whole.dropLast(3))
        }
        let fraction = value % 100
        return (negative ? "-" : "") + whole + grouped + "," + (fraction < 10 ? "0" : "") + String(fraction)
    }

    public static func payTitle(_ minor: Int64) -> String {
        String(format: IyzicoL10n.text("checkout.pay"), payAmount(minor))
    }

    /// A UUID v4 in lowercase, the idempotency key the server expects for one checkout attempt.
    public static func newClientKey() -> String { UUID().uuidString.lowercased() }

    /// Mirrors WebBilling.location for the single-payment endpoint.
    public static func billingValues(_ input: [IyzicoBillingField: String]) -> [IyzicoBillingField: String] {
        let city = (input[.city] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var fields = input
        fields[.country] = "Türkiye"
        fields[.address] = city + ", Türkiye"
        return fields
    }

    public static func isComplete(_ values: [IyzicoBillingField: String]) -> Bool {
        IyzicoBillingField.allCases.allSatisfy { !(values[$0] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    public static func buyer(_ values: [IyzicoBillingField: String]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: IyzicoBillingField.allCases.map {
            ($0.rawValue, (values[$0] ?? "").trimmingCharacters(in: .whitespacesAndNewlines))
        })
    }

    /// Only iyzico's hosted payment page may be opened, never an arbitrary server-supplied URL.
    public static func isCheckoutURL(_ url: URL, sandbox: Bool) -> Bool {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false), parts.scheme == "https",
              parts.port == nil || parts.port == 443, parts.user == nil, parts.password == nil, parts.fragment == nil,
              let host = parts.host?.lowercased() else { return false }
        let path = parts.percentEncodedPath
        if host == (sandbox ? "sandbox-cpp.iyzipay.com" : "cpp.iyzipay.com") {
            // iyzico documents the hosted URL without a slash before the query.
            let tokens = parts.queryItems?.filter { $0.name == "token" } ?? []
            return (path.isEmpty || path == "/") && tokens.count == 1 && tokens.first?.value?.isEmpty == false
        }
        if host == (sandbox ? "sandbox-api.iyzipay.com" : "api.iyzipay.com") {
            return path == "/checkoutform" || path.hasPrefix("/checkoutform/")
        }
        return false
    }

    public enum NavigationDecision: Equatable, Sendable { case allow, block, returned }

    /// Mirrors the Android WebView rules: HTTPS only; on our own host only the iyzico callback may load,
    /// and the result path closes the payment page.
    public static func navigation(to url: URL, endpoint: URL, isMainFrame: Bool) -> NavigationDecision {
        if !isMainFrame, url.absoluteString == "about:blank" { return .allow }
        guard url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil else { return .block }
        let siteHosts = [endpoint.host?.lowercased(), "ekitapligim.com", "www.ekitapligim.com"]
        guard siteHosts.contains(host.lowercased()) else { return .allow }
        guard url.port == nil || url.port == 443 else { return .block }
        let base = endpoint.deletingLastPathComponent().path
        let path = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedPath
        switch path {
        case base + "/mobil-sonuc", base + "/mobil-sonuc/": return .returned
        case base + "/donus", base + "/donus/": return .allow
        default: return .block
        }
    }

    /// Faster polling just after returning from iyzico, as on Android.
    public static func pollInterval(justReturned: Bool) -> UInt64 {
        (justReturned ? 3 : 8) * 1_000_000_000
    }
}

public enum IyzicoL10n {
    public static func text(_ key: String) -> String {
        NSLocalizedString(key, tableName: "Iyzico", bundle: .module, comment: "iyzico checkout")
    }
}

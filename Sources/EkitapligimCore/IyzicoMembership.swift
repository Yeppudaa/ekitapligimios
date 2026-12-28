import Foundation

public extension IyzicoPlan {
    var isSubscription: Bool {
        guard amountMinor > 0 else { return false }
        switch (id, code, lengthUnit, lengthAmount) {
        case (1, "aylik", "month", 1), (2, "ucaylik", "month", 3), (3, "altiaylik", "month", 6),
             (4, "yillik", "year", 1), (4, "yillik", "month", 12): return true
        default: return false
        }
    }

    var isSinglePayment: Bool {
        amountMinor > 0 && id > 4 && (code == "vip" || isVipSupporter) && lengthAmount == 0 && lengthUnit.isEmpty
    }
}

/// The initial quote is kept until an explicit confirmation. A different price, term or
/// provider is a new decision, even when the name of the plan did not change.
public struct MembershipOptions: Decodable, Sendable, Equatable {
    public struct Term: Decodable, Sendable, Equatable {
        public let plan, source, end: Int
        public let title, mode: String
        public let remaining, renewal: String?
    }
    public struct Target: Decodable, Sendable, Equatable {
        public let id: Int
        public let amountMinor: Int64
        enum CodingKeys: String, CodingKey {
            case id
            case amountMinor = "amount_minor"
        }
    }
    public let current: Term?
    public let targets: [Target]
    public let blocked: Bool

    public enum Offer: Equatable, Sendable {
        case subscribe, upgrade, retry, current(String?), longer, active(String)
    }

    public func offer(for plan: IyzicoPlan) -> Offer {
        if let term = current {
            if (1...4).contains(term.plan), term.end > 0 {
                if plan.id == term.plan { return .current(term.remaining) }
                if plan.id < term.plan { return .longer }
                if (try? quote(for: plan)) != nil { return .upgrade }
            }
            if (1...6).contains(term.plan) { return .active(term.title) }
        }
        return blocked ? .retry : .subscribe
    }

    public func quote(for plan: IyzicoPlan) throws -> MembershipQuote {
        guard plan.isSubscription, plan.canPurchase, !plan.active else { throw membershipError("plan_unavailable") }
        if let current {
            guard (1...3).contains(current.plan), current.plan < plan.id, current.source > 0, current.end > 0,
                  ["native", "iyzico", "stop", "shopier", "manuel"].contains(current.mode),
                  targets.filter({ $0.id == plan.id }).count == 1,
                  targets.first(where: { $0.id == plan.id })?.amountMinor == plan.amountMinor else {
                throw membershipError("upgrade_changed")
            }
        } else if blocked {
            throw membershipError("subscription_exists")
        }
        return MembershipQuote(plan: plan, from: current)
    }
}

func membershipError(_ code: String) -> IyzicoCheckoutError { .server(code: code, message: nil) }

public struct MembershipQuote: Equatable, Sendable {
    public let plan: IyzicoPlan
    public let from: MembershipOptions.Term?
    public var needsStop: Bool { from?.mode == "stop" }

    public func matches(_ other: Self, afterStop: Bool = false) -> Bool {
        guard plan == other.plan, from?.plan == other.from?.plan, from?.source == other.from?.source,
              from?.end == other.from?.end else { return false }
        if afterStop { return other.needsStop && from?.mode == "iyzico" }
        return from?.mode == other.from?.mode
    }

    private var fields: [String: String] {
        var body = ["subscription_plan": String(plan.id), "expected_minor": String(plan.amountMinor)]
        if let from {
            body["change_timing"] = "pay_now"
            body["change_mode"] = from.mode
            body["change_source"] = String(from.source)
            body["change_end"] = String(from.end)
            body["source_plan"] = String(from.plan)
        }
        return body
    }

    public func stopFields(confirmed: Bool) throws -> [String: String] {
        guard needsStop, confirmed else { throw membershipError("consent_required") }
        var body = fields
        body["operation"] = "upgrade_stop"
        body["confirm_stop"] = "1"
        return body
    }

    public func checkoutFields(_ buyer: [IyzicoBillingField: String], recurring: Bool,
                               payNow: Bool) throws -> [String: String] {
        guard recurring, !needsStop, from == nil || payNow else { throw membershipError("consent_required") }
        var body = fields
        body["operation"] = from == nil ? "subscription_start" : "upgrade_start"
        body["accept_recurring"] = "1"
        if from != nil { body["confirm_now"] = "1" }
        for key in [IyzicoBillingField.name, .surname, .phone, .city] {
            guard let value = buyer[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty,
                  !value.contains("<"), !value.contains(">") else { throw membershipError("invalid_buyer") }
            body[key.rawValue] = value
        }
        return body
    }
}

public struct MembershipHistoryQuery: Equatable, Sendable {
    public var type: String
    public var channel: String
    public var page: Int

    public init(type: String = "tumu", channel: String = "tumu", page: Int = 1) {
        self.type = type
        self.channel = channel
        self.page = max(1, page)
    }
    public var fields: [String: String] {
        ["operation": "membership_center", "tur": type, "kaynak": channel, "sayfa": String(max(1, page))]
    }
}

public enum MembershipOperation: String, Sendable {
    case refresh = "membership_refresh", card = "membership_card", stop = "membership_stop"
}

public struct MembershipCenter: Decodable, Sendable {
    public struct Summary: Decodable, Sendable {
        public let active: Bool
        public let title: String
        public let remaining: String?
        public let endDate, remainingPercent: Int?
        public let lifetime: Bool?
    }
    public struct Item: Decodable, Sendable, Identifiable {
        public let id: Int
        public let status, title, label: String
        public let price: String?
        public let created, until, next, scheduled: Int
        public let archive, refresh, card, stop: Bool

        public func fields(for action: MembershipOperation, confirmed: Bool = false) throws -> [String: String] {
            let managed = ["ACTIVE", "UNPAID"].contains(status)
            guard id > 0, !archive, until >= 0,
                  (action == .refresh && refresh) || (action == .card && managed && card) ||
                  (action == .stop && managed && stop && confirmed) else { throw membershipError("membership_changed") }
            var fields = ["operation": action.rawValue, "subscription_id": String(id),
                          "expected_status": status, "paid_until": String(until)]
            if action == .stop { fields["confirm_stop"] = "1" }
            return fields
        }
    }
    public struct Event: Decodable, Sendable {
        public struct Detail: Decodable, Sendable {
            public let name: String
            public let value: String?
            public let date: Int?
        }
        public struct End: Decodable, Sendable { public let date: Int? }
        public let title, source, kind: String
        public let label, amount, dateLabel, renewal, channel: String?
        public let date: Int?
        public let end: End?
        public let details: [Detail]?
        public let retry: Bool?
    }
    public struct History: Decodable, Sendable {
        public let types, channels: [String: String]
        public let filter, channel: String
        public let page, pages, count: Int
        public let rows, active, upcoming: [Event]
    }
    public let membership: Summary
    public let items: [Item]
    public let history: History
    public var waiting: Item? { items.first { !$0.archive && ["PENDING", "REVIEW"].contains($0.status) } }
}

/// Short-lived provider documents are never encoded, persisted or passed through a URL.
public struct MembershipForm: Sendable, CustomDebugStringConvertible {
    public let id: Int
    public let html: String
    public let cardUpdate: Bool
    public var debugDescription: String { "MembershipForm(redacted)" }

    public init(data: Data, plan: IyzicoPlan? = nil, cardID: Int? = nil) throws {
        struct Response: Decodable {
            let subscription_id: Int
            let subscription_plan: Int?
            let amount_minor: Int64?
            let checkout_html: String
        }
        let response = try JSONDecoder().decode(Response.self, from: data)
        if let plan {
            guard cardID == nil, plan.isSubscription, response.subscription_plan == plan.id,
                  response.amount_minor == plan.amountMinor else { throw membershipError("price_changed") }
        } else if response.subscription_id != cardID { throw membershipError("membership_changed") }
        let content = response.checkout_html
        guard response.subscription_id > 0, content.utf8.count <= 300_000,
              content.contains("id=\"iyzipay-checkout-form\""), content.contains("Content-Security-Policy"),
              ["static", "cdn"].contains(where: { content.contains("https://\($0).iyzipay.com/checkoutform/") })
        else { throw membershipError("initialize_failed") }
        id = response.subscription_id
        html = content
        cardUpdate = cardID != nil
    }

    public static func navigation(to url: URL, endpoint: URL, main: Bool) -> IyzicoCheckoutPolicy.NavigationDecision {
        if !main, ["about", "data", "blob"].contains(url.scheme?.lowercased() ?? "") { return .allow }
        guard url.scheme?.lowercased() == "https", url.user == nil, url.password == nil,
              let host = url.host?.lowercased(), !host.isEmpty else { return .block }
        let site = endpoint.host?.lowercased()
        guard host == site || host == "www.ekitapligim.com" || host == "ekitapligim.com" else { return .allow }
        guard host == site, url.port == nil || url.port == 443 else { return .block }
        switch url.path {
        case endpoint.path, "/abonelik-ve-odemeler/donus", "/abonelik-ve-odemeler/donus/": return .allow
        case "/iyzico/mobil-sonuc", "/iyzico/mobil-sonuc/": return main ? .returned : .block
        default: return .block
        }
    }
}

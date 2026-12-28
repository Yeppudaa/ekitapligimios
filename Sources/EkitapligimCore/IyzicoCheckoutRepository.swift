import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public protocol IyzicoCheckoutServing: Sendable {
    /// The account-bound endpoint the payment page returns to.
    var endpoint: URL { get }
    func membershipRequest(account: String, fields: [String: String]) async throws -> Data
    func catalog(account: String?, checkPayment: Bool) async throws -> IyzicoCatalog
    func start(account: String, plan: IyzicoPlan, clientKey: String, buyer: [String: String]) async throws -> IyzicoOrder
}

public extension IyzicoCheckoutServing {
    var membershipEndpoint: URL { endpoint.deletingLastPathComponent().appendingPathComponent("mobil-abonelik") }

    func membershipRequest(account: String, fields: [String: String]) async throws -> Data {
        throw IyzicoCheckoutError.invalidConfiguration
    }
}

/// Transport for the website's `/iyzico/mobil` endpoint. It uses the same `ms_at_` bearer as the
/// Android app; no cookies, no redirects, and every response is bound to the account that asked.
public final class IyzicoCheckoutRepository: IyzicoCheckoutServing, Sendable {
    public let endpoint: URL
    private let tokens: any SessionTokenManaging
    private let session: URLSession
    private let refresh: @Sendable (_ rejectedToken: String) async throws -> Void

    public init(webBaseURL: URL, tokens: any SessionTokenManaging,
                refresh: @escaping @Sendable (_ rejectedToken: String) async throws -> Void, session: URLSession? = nil) {
        self.endpoint = webBaseURL.appendingPathComponent("iyzico").appendingPathComponent("mobil")
        self.tokens = tokens
        self.refresh = refresh
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        // The server may wait for iyzico while opening a checkout form.
        configuration.timeoutIntervalForResource = 45
        self.session = session ?? URLSession(configuration: configuration, delegate: IyzicoNoRedirects(), delegateQueue: nil)
    }

    public func catalog(account: String?, checkPayment: Bool) async throws -> IyzicoCatalog {
        let body = checkPayment ? ["operation": "status"] : nil
        return try Self.parseCatalog(try await send(account: account, body: body))
    }

    public func start(account: String, plan: IyzicoPlan, clientKey: String, buyer: [String: String]) async throws -> IyzicoOrder {
        guard plan.isSinglePayment, plan.canPurchase, !plan.active else { throw membershipError("plan_unavailable") }
        var body = buyer
        body["plan_id"] = String(plan.id)
        body["amount_minor"] = String(plan.amountMinor)
        body["client_key"] = clientKey
        let data = try await send(account: account, body: body)
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let order = object["order"] as? [String: Any] else { throw IyzicoCheckoutError.invalidResponse }
        return try Self.parseOrder(order)
    }

    public func membershipRequest(account: String, fields: [String: String]) async throws -> Data {
        guard !account.isEmpty, let operation = fields["operation"],
              ["subscription_start", "upgrade_options", "upgrade_start", "upgrade_stop", "subscription_status",
               "membership_center", "membership_card", "membership_refresh", "membership_stop"].contains(operation)
        else { throw IyzicoCheckoutError.invalidConfiguration }
        return try await send(account: account, body: fields, membership: true)
    }

    public func makeRequest(token: String?, body: [String: String]?, membership: Bool = false) throws -> URLRequest {
        let host = endpoint.host?.lowercased() ?? ""
        guard endpoint.scheme == "https", ["ekitapligim.com", "www.ekitapligim.com"].contains(host),
              endpoint.port == nil || endpoint.port == 443,
              endpoint.user == nil, endpoint.password == nil, endpoint.query == nil, endpoint.fragment == nil else {
            throw IyzicoCheckoutError.invalidConfiguration
        }
        var request = URLRequest(url: membership ? membershipEndpoint : endpoint)
        request.httpMethod = body == nil ? "GET" : "POST"
        request.timeoutInterval = 45
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.httpShouldHandleCookies = false
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        if let token {
            guard token.hasPrefix("ms_at_"), !token.contains("\r"), !token.contains("\n") else {
                throw IyzicoCheckoutError.authenticationRequired
            }
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = Data(Self.formEncode(body).utf8)
            request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        }
        return request
    }

    private func send(account: String?, body: [String: String]?, membership: Bool = false) async throws -> Data {
        // Guests can read prices; purchases always need the signed-in account.
        if account == nil, body != nil { throw IyzicoCheckoutError.authenticationRequired }
        for attempt in 0...1 {
            try Task.checkCancellation()
            var token: String?
            if let account {
                guard let identity = try await tokens.loadSession(), identity.username == account else {
                    throw IyzicoCheckoutError.authenticationRequired
                }
                token = identity.accessToken
            }
            let request = try makeRequest(token: token, body: body, membership: membership)
            let data: Data
            let response: URLResponse
            do {
                (data, response) = try await session.data(for: request)
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as URLError where error.code == .cancelled {
                throw CancellationError()
            } catch {
                throw IyzicoCheckoutError.network
            }
            if let account, try await tokens.loadSession()?.username != account {
                throw IyzicoCheckoutError.authenticationRequired
            }
            guard let http = response as? HTTPURLResponse else { throw IyzicoCheckoutError.invalidResponse }
            if http.statusCode == 401, let token {
                guard attempt == 0 else { throw IyzicoCheckoutError.authenticationRequired }
                do { try await refresh(token) }
                catch is CancellationError { throw CancellationError() }
                catch APIClientError.authenticationRequired, APIClientError.httpStatus(401, _) {
                    throw IyzicoCheckoutError.authenticationRequired
                } catch { throw IyzicoCheckoutError.network }
                continue // A retried start keeps the same client key, so the server returns the same order.
            }
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            if !(200..<300).contains(http.statusCode) || object?["error"] != nil {
                let code = object?["error"] as? String ?? ""
                let message = object?["message"] as? String
                throw IyzicoCheckoutError.server(code: code, message: message)
            }
            guard object != nil else { throw IyzicoCheckoutError.invalidResponse }
            return data
        }
        throw IyzicoCheckoutError.authenticationRequired
    }

    static func formEncode(_ values: [String: String]) -> String {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._*")
        func escape(_ value: String) -> String {
            (value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "").replacingOccurrences(of: "%20", with: "+")
        }
        return values.keys.sorted().map { "\(escape($0))=\(escape(values[$0] ?? ""))" }.joined(separator: "&")
    }

    public static func parseCatalog(_ data: Data) throws -> IyzicoCatalog {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawPlans = object["plans"] as? [[String: Any]] else { throw IyzicoCheckoutError.invalidResponse }
        let plans = try rawPlans.map { item -> IyzicoPlan in
            guard let id = int(item["id"]), id > 0, let title = item["title"] as? String, !title.isEmpty,
                  let amount = int64(item["amount_minor"]), amount > 0 else { throw IyzicoCheckoutError.invalidResponse }
            return IyzicoPlan(
                id: id,
                code: item["code"] as? String ?? "",
                title: title,
                amountMinor: amount,
                lengthUnit: item["length_unit"] as? String ?? "",
                lengthAmount: int(item["length_amount"]) ?? 0,
                canPurchase: item["can_purchase"] as? Bool ?? false,
                active: item["active"] as? Bool ?? false,
                endsAt: int64(item["ends_at"]) ?? 0
            )
        }
        let order = try (object["order"] as? [String: Any]).map(parseOrder)
        let ready = object["checkout_ready"] as? Bool ?? object["ready"] as? Bool ?? false
        return IyzicoCatalog(plans: plans, order: order, checkoutReady: ready)
    }

    public static func parseOrder(_ json: [String: Any]) throws -> IyzicoOrder {
        guard let rawStatus = json["status"] as? String, let status = IyzicoOrderStatus(rawValue: rawStatus),
              let reference = json["reference"] as? String, !reference.isEmpty,
              let title = json["title"] as? String, let amount = int64(json["amount_minor"]), amount > 0,
              let planID = int(json["plan_id"]), planID > 0,
              let sandbox = json["sandbox"] as? Bool else { throw IyzicoCheckoutError.invalidResponse }
        var checkoutURL: URL?
        if status == .open {
            guard let raw = json["checkout_url"] as? String, let url = URL(string: raw),
                  IyzicoCheckoutPolicy.isCheckoutURL(url, sandbox: sandbox) else { throw IyzicoCheckoutError.invalidResponse }
            checkoutURL = url
        }
        return IyzicoOrder(reference: reference, status: status, title: title, amountMinor: amount,
                           checkoutURL: checkoutURL, expiresIn: max(0, int(json["expires_in"]) ?? 0),
                           planID: planID)
    }

    private static func int(_ value: Any?) -> Int? {
        if let value = value as? Int { return value }
        if let value = value as? NSNumber { return value.intValue }
        return nil
    }

    private static func int64(_ value: Any?) -> Int64? {
        if let value = value as? Int64 { return value }
        if let value = value as? Int { return Int64(value) }
        if let value = value as? NSNumber { return value.int64Value }
        return nil
    }
}

private final class IyzicoNoRedirects: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

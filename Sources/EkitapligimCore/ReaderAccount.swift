import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum ReaderSetting: String, CaseIterable, Codable, Sendable {
    case security, privacy, preferences, newsletter, signature, connected, applications, bookmarks, reactions, following, ignored
    case audioComments = "audio_comments"

    public var editable: Bool { [.privacy, .preferences, .newsletter, .signature].contains(self) }
    public var removable: Bool { [.following, .ignored, .bookmarks, .applications, .connected].contains(self) }
}

public struct ReaderAccountRowDTO: Decodable, Identifiable, Sendable {
    public let id, title, body, target: String
    public let remove: Bool

    public var destination: AppRoute? {
        let parser = DeepLinkParser()
        let route = parser.parseNativeRoute(target) ?? parser.parse(target)
        switch route {
        case .member, .bookDetail, .thread, .audiobook, .bookAgendaPost, .bookAgenda: return route
        default: return nil
        }
    }
}

public struct ReaderAccountPageDTO: Decodable, Sendable {
    public let owner: String
    public let section: ReaderSetting
    public let page: Int
    public let values: [String: String]
    public let items: [ReaderAccountRowDTO]
    public let more: Bool

    func validate(owner: String, section: ReaderSetting, page: Int) throws {
        guard self.owner == owner, self.section == section, self.page == page else { throw ReaderAccountError.login }
        guard items.count <= 20, items.allSatisfy({ !$0.id.isEmpty }),
              Set(items.map(\.id)).count == items.count else { throw ReaderAccountError.unavailable }
    }
}

public enum ReaderAccountError: String, Error, Sendable {
    case login, conflict, forbidden, signature, busy, validation, unavailable
}

public enum ReaderAccountOperation: Sendable {
    case read(ReaderSetting, Int)
    case save(ReaderAccountPageDTO, [String: String])
    case remove(ReaderAccountPageDTO, String)

    struct Payload: Encodable {
        let section: ReaderSetting
        let action: String
        let page: Int
        var before: [String: String]?
        var changes: [String: String]?
        var item: String?
        var confirmed: Bool?
    }

    func payload(for owner: String) throws -> Payload {
        guard let id = Int(owner), id > 0, String(id) == owner else { throw ReaderAccountError.login }
        switch self {
        case let .read(section, page):
            guard (1...10000).contains(page) else { throw ReaderAccountError.validation }
            return Payload(section: section, action: "read", page: page)
        case let .save(original, fields):
            guard original.owner == owner else { throw ReaderAccountError.login }
            let changes = fields.filter { original.values[$0.key] != $0.value }
            guard original.section.editable, !changes.isEmpty, original.page == 1,
                  changes.keys.allSatisfy({ original.values[$0] != nil }) else { throw ReaderAccountError.validation }
            return Payload(section: original.section, action: "save", page: 1,
                           before: original.values.filter { changes[$0.key] != nil }, changes: changes)
        case let .remove(original, item):
            guard original.owner == owner else { throw ReaderAccountError.login }
            guard original.section.removable, !item.isEmpty,
                  original.items.contains(where: { $0.id == item && $0.remove }) else { throw ReaderAccountError.forbidden }
            return Payload(section: original.section, action: "remove", page: original.page, item: item, confirmed: true)
        }
    }
}

public protocol ReaderAccountServing: Sendable {
    func options(owner: String) async throws -> Set<String>
    func request(owner: String, operation: ReaderAccountOperation) async throws -> ReaderAccountPageDTO
}

/// The reader site shares the existing mobile session. Cookies and redirects are never used.
public final class ReaderAccountRepository: ReaderAccountServing, Sendable {
    private let base: URL
    private let tokens: any SessionTokenManaging
    private let session: URLSession
    private let refresh: @Sendable (String) async throws -> Void

    public init(webBaseURL: URL, tokens: any SessionTokenManaging, session: URLSession? = nil,
                refresh: @escaping @Sendable (String) async throws -> Void) {
        self.base = webBaseURL
        self.tokens = tokens
        self.refresh = refresh
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 25
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        self.session = session ?? URLSession(configuration: config, delegate: AccountNoRedirect(), delegateQueue: nil)
    }

    public func options(owner: String) async throws -> Set<String> {
        struct Menu: Decodable { let optional: Set<String> }
        let data = try await send(owner: owner, request: nil)
        return try JSONDecoder().decode(Menu.self, from: data).optional
    }

    public func request(owner: String, operation: ReaderAccountOperation) async throws -> ReaderAccountPageDTO {
        let payload = try operation.payload(for: owner)
        let body = String(decoding: try JSONEncoder().encode(payload), as: UTF8.self)
        let data = try await send(owner: owner, request: body)
        let page = try JSONDecoder().decode(ReaderAccountPageDTO.self, from: data)
        try page.validate(owner: owner, section: payload.section, page: payload.page)
        return page
    }

    func makeRequest(owner: String, token: String, request: String?) throws -> URLRequest {
        guard base.scheme == "https", ["ekitapligim.com", "www.ekitapligim.com"].contains(base.host?.lowercased() ?? ""),
              base.port == nil || base.port == 443, base.user == nil, base.password == nil,
              base.query == nil, base.fragment == nil, base.path.isEmpty || base.path == "/" else { throw ReaderAccountError.unavailable }
        guard token.hasPrefix("ms_at_"), !token.contains("\n"), !token.contains("\r"),
              (Int(owner) ?? 0) > 0 else { throw ReaderAccountError.login }
        let url = base.appendingPathComponent(request == nil ? "iyzico/mobil-abonelik" : "mobil-hesap/index.php")
        var result = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
        result.httpMethod = "POST"
        result.httpShouldHandleCookies = false
        result.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        result.setValue("application/json", forHTTPHeaderField: "Accept")
        result.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        let fields = request.map { ["owner": owner, "request": $0] } ?? ["operation": "account_menu"]
        result.httpBody = Data(IyzicoCheckoutRepository.formEncode(fields).utf8)
        return result
    }

    private func send(owner: String, request: String?) async throws -> Data {
        struct Failure: Decodable { let error: String }
        for attempt in 0...1 {
            try Task.checkCancellation()
            guard let current = try await tokens.loadSession(), current.userID == owner else { throw ReaderAccountError.login }
            let outgoing = try makeRequest(owner: owner, token: current.accessToken, request: request)
            let (data, response) = try await session.data(for: outgoing)
            try Task.checkCancellation()
            guard try await tokens.loadSession()?.userID == owner else { throw ReaderAccountError.login }
            guard let http = response as? HTTPURLResponse, http.url == outgoing.url else { throw ReaderAccountError.unavailable }
            if http.statusCode == 401 {
                if attempt == 1 { throw ReaderAccountError.login }
                try await refresh(current.accessToken)
                continue
            }
            guard http.statusCode == 200 else {
                let code = try? JSONDecoder().decode(Failure.self, from: data).error
                if code == "account_changed" { throw ReaderAccountError.login }
                if http.statusCode == 429 { throw ReaderAccountError.busy }
                throw code.flatMap(ReaderAccountError.init(rawValue:)) ?? .unavailable
            }
            return data
        }
        throw ReaderAccountError.login
    }
}

private final class AccountNoRedirect: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

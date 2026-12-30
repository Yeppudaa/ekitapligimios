import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum CatalogSearchText {
    public static func term(_ text: String) -> String {
        let words = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard words.count >= 10, words.first?.isNumber == true || words.prefix(4).lowercased() == "isbn" else {
            return String(words.unicodeScalars.prefix(160))
        }
        let candidate = words.replacingOccurrences(of: #"(?i)^isbn(?:-1[03])?[:\s]*"#, with: "", options: .regularExpression)
        let compact = candidate.filter { $0 != "-" && $0 != " " }.uppercased()
        if (compact.count == 13 && compact.allSatisfy(\.isNumber)) ||
            (compact.count == 10 && compact.dropLast().allSatisfy(\.isNumber)
             && (compact.last == "X" || compact.last?.isNumber == true)) {
            return compact
        }
        return String(words.unicodeScalars.prefix(160))
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "ı", with: "i")
            .replacingOccurrences(of: "æ", with: "ae").replacingOccurrences(of: "œ", with: "oe")
            .replacingOccurrences(of: "ø", with: "o").replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "ł", with: "l").filter { !"'’‘\u{0060}´".contains($0) }
    }

    /// Use the original grapheme boundaries for display, even when folding changes the length.
    public static func highlights(in text: String, query: String) -> [Range<String.Index>] {
        let terms = Set(fold(query).split { !$0.isLetter && !$0.isNumber }.map(String.init))
        guard !terms.isEmpty else { return [] }
        var ranges: [Range<String.Index>] = []
        for word in text.split(whereSeparator: { !$0.isLetter && !$0.isNumber && !"'’‘".contains($0) }) {
            let normalized = fold(String(word))
            guard let prefix = terms.filter({ normalized.hasPrefix($0) }).max(by: { $0.count < $1.count }) else { continue }
            var end = word.startIndex
            var length = 0
            while end < word.endIndex && length < prefix.count {
                length += fold(String(word[end])).count
                end = word.index(after: end)
            }
            ranges.append(word.startIndex..<end)
        }
        return ranges
    }
}

public struct CatalogSearchPageDTO: Decodable, Sendable {
    private struct Entry: Decodable {
        let name: String
        let count: Int
        let url: String
    }

    public let page: BooksPageDTO
    public let authors: [DirectoryItemDTO]
    public let publishers: [DirectoryItemDTO]
    public let corrected: String?

    public var directory: [DirectoryItemDTO] {
        (authors + publishers).sorted { $0.bookCount > $1.bookCount }
    }

    public func termForNextPage(original: String) -> String {
        corrected ?? original
    }

    private enum Keys: String, CodingKey { case version, books, authors, publishers, corrected, pagination }
    private enum Cursor: String, CodingKey { case page, pages, perPage, total }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        let cursor = try values.nestedContainer(keyedBy: Cursor.self, forKey: .pagination)
        let size = try cursor.decode(Int.self, forKey: .perPage)
        let rows = try values.nestedUnkeyedContainer(forKey: .books)
        let decoded = try BooksPageDTO(from: decoder)
        // Don't turn malformed responses or dropped records into a successful empty search.
        guard try values.decode(Int.self, forKey: .version) == 1,
              try cursor.decode(Int.self, forKey: .page) == decoded.currentPage,
              try cursor.decode(Int.self, forKey: .pages) == decoded.lastPage,
              try cursor.decode(Int.self, forKey: .total) == decoded.totalBooks,
              size > 0, decoded.totalBooks >= 0, decoded.currentPage >= 1,
              decoded.lastPage == max(1, (decoded.totalBooks - 1) / size + 1),
              decoded.currentPage <= decoded.lastPage,
              rows.count == decoded.books.count,
              decoded.books.count == min(size, decoded.totalBooks - (decoded.currentPage - 1) * size),
              decoded.books.allSatisfy({ (Int($0.id) ?? 0) > 0 && !$0.title.isEmpty }) else {
            throw DecodingError.dataCorruptedError(forKey: .books, in: values, debugDescription: "Incomplete catalog search page")
        }
        page = decoded
        corrected = try values.decodeIfPresent(String.self, forKey: .corrected)?.nilIfBlank
        func entries(_ key: Keys, _ kind: DirectoryKind) throws -> [DirectoryItemDTO] {
            var seen = Set<String>()
            return try (values.decodeIfPresent([Entry].self, forKey: key) ?? []).compactMap { entry in
                guard let name = entry.name.nilIfBlank, let url = URL(string: entry.url),
                      url.deletingLastPathComponent().lastPathComponent == "book-\(kind.path)",
                      let slug = url.lastPathComponent.nilIfBlank,
                      slug.range(of: #"^[a-zA-Z0-9_-]+$"#, options: .regularExpression) != nil,
                      seen.insert(slug).inserted else { return nil }
                return DirectoryItemDTO(suggestion: name, slug: slug, count: entry.count, kind: kind)
            }
        }
        authors = try entries(.authors, .author)
        publishers = try entries(.publishers, .publisher)
    }
}

extension DirectoryItemDTO {
    fileprivate init(suggestion: String, slug: String, count: Int, kind: DirectoryKind) {
        self.id = slug
        self.slug = slug
        self.name = suggestion
        self.bookCount = count
        self.kind = kind.rawValue
    }
}

public struct CatalogFilters: Equatable, Sendable {
    public var categoryID: String
    public var author = ""
    public var publisher = ""
    public var isbn = ""
    public var order: String

    public init(categoryID: String = "", order: String = "latest") {
        self.categoryID = categoryID
        self.order = order
    }

    public var isActive: Bool {
        !categoryID.isEmpty || !author.isEmpty || !publisher.isEmpty || !isbn.isEmpty || order != "latest"
    }
}

/// Unfiltered browsing and explicit field constraints retain the v1 contract.
/// The public index handles free text, including ISBNs entered in the search bar.
public struct CatalogQuery: Equatable, Sendable {
    public let query: String?
    public let filters: CatalogFilters
    public let selection: CatalogSelection

    public init(text: String, filters: CatalogFilters = .init(), selection: CatalogSelection = .init()) {
        query = CatalogSearchText.term(text).nilIfBlank
        self.filters = filters
        var options = selection
        if options.order == .latest {
            if filters.order == "rated" { options.order = .rating }
            if filters.order == "popular" { options.order = .downloads }
        }
        self.selection = query == nil ? CatalogSelection() : options
    }

    public var usesIndex: Bool {
        query != nil && filters.author.nilIfBlank == nil && filters.publisher.nilIfBlank == nil && filters.isbn.nilIfBlank == nil
    }

    public var tooShort: Bool { usesIndex && (query?.count ?? 0) < 2 }
}

/// Public catalog index. Details and downloads continue to use the existing API.
public struct CatalogSearchRepository: Sendable {
    private let base: URL
    private let session: URLSession

    public init(webBaseURL: URL, session: URLSession = .shared) {
        base = webBaseURL
        self.session = session
    }

    public func results(for request: CatalogQuery, page: Int, firstPage: CatalogSearchPageDTO?,
                        catalog: any BookRepositoryProtocol) async throws -> (page: BooksPageDTO, indexed: CatalogSearchPageDTO?) {
        let filters = request.filters
        if let term = request.query, request.usesIndex {
            let effective = page > 1 ? (firstPage?.termForNextPage(original: term) ?? term) : term
            let result = try await search(effective, page: page, category: filters.categoryID, selection: request.selection)
            return (result.page, result)
        }
        let books = try await catalog.books(page: page, query: request.query, category: filters.categoryID.nilIfBlank,
            author: filters.author.nilIfBlank, publisher: filters.publisher.nilIfBlank,
            isbn: filters.isbn.nilIfBlank.map(CatalogSearchText.term), order: filters.order, premiumOnly: false)
        return (books, nil)
    }

    public func request(for text: String, page: Int = 1, category: String? = nil,
                        selection: CatalogSelection = .init()) -> URLRequest? {
        let term = CatalogSearchText.term(text)
        guard term.count >= 2, page > 0,
              var url = URLComponents(url: base.appendingPathComponent("mobil-arama", isDirectory: true),
                                      resolvingAgainstBaseURL: false) else { return nil }
        let order: Int = switch selection.order {
        case .latest: 0
        case .title: 1
        case .rating: 2
        case .downloads: 3
        }
        var items = [URLQueryItem(name: "q", value: term),
                     URLQueryItem(name: "page", value: String(page)),
                     URLQueryItem(name: "per_page", value: "30"),
                     URLQueryItem(name: "order", value: String(order)),
                     URLQueryItem(name: "length", value: String(selection.length.rawValue))]
        if let category = category?.nilIfBlank {
            guard let node = Int(category), node > 0 else { return nil }
            items.append(URLQueryItem(name: "category", value: String(node)))
        }
        url.queryItems = items
        url.percentEncodedQuery = url.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let target = url.url else { return nil }
        var request = URLRequest(url: target, timeoutInterval: 15)
        request.httpShouldHandleCookies = false
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    public func search(_ text: String, page: Int = 1, category: String? = nil,
                       selection: CatalogSelection = .init()) async throws -> CatalogSearchPageDTO {
        guard let request = request(for: text, page: page, category: category, selection: selection) else {
            throw URLError(.badURL)
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              data.count <= 4_000_000 else { throw URLError(.badServerResponse) }
        let result = try JSONDecoder.ekitapligim.decode(CatalogSearchPageDTO.self, from: data)
        guard result.page.currentPage == page else { throw URLError(.badServerResponse) }
        return result
    }
}

private extension String {
    var nilIfBlank: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}

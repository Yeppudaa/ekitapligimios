import Foundation

/// Local browsing preferences. Indexed search applies these criteria before pagination.
public struct CatalogSelection: Equatable, Sendable {
    public enum Order: String, CaseIterable, Sendable {
        case latest, title, rating, downloads
    }
    public enum Length: Int, CaseIterable, Sendable {
        case any, short, long

        public func accepts(_ pages: Int) -> Bool {
            switch self {
            case .any: true
            case .short: (1...200).contains(pages)
            case .long: pages > 200
            }
        }
    }

    public var order: Order = .latest
    public var length: Length = .any

    public init() {}

    public func books(_ input: [BookDTO], query: String) -> [BookDTO] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return serverResults(input.filter { book in
            term.isEmpty || [book.title, book.author, book.publisher, book.isbn]
                .contains { $0.localizedStandardContains(term) }
        })
    }

    /// The server can match across fields, normalized spellings and thread titles.
    public func serverResults(_ input: [BookDTO]) -> [BookDTO] {
        let results = input.filter { length.accepts($0.pageCount) }
        switch order {
        case .latest: return results
        case .title: return results.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        case .rating: return results.sorted { ($0.rating ?? 0) > ($1.rating ?? 0) }
        case .downloads: return results.sorted { ($0.downloadCount ?? 0) > ($1.downloadCount ?? 0) }
        }
    }
}

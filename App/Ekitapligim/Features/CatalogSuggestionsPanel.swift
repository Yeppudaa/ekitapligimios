import SwiftUI
import EkitapligimCore

@MainActor
struct CatalogSuggestionsPanel: View {
    let matches: CatalogSearchPageDTO
    let term: String
    let includesBooks: Bool
    let submit: (String) -> Void
    let openBook: (String) -> Void
    let openDirectory: (DirectoryItemDTO) -> Void

    @Environment(\.dynamicTypeSize) private var type
    @State private var narrow = false
    private var compactRows: Bool { narrow && includesBooks && !type.isAccessibilitySize }
    private let teal = Color(hex: 0x006658)
    private let secondary = Color(hex: 0x586877)
    private var effective: String { matches.corrected ?? term }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let correction = matches.corrected {
                Button { submit(correction) } label: {
                    (Text(WinterL10n.text("cat.correction") + " ").font(Winter.sans(13))
                     + Text(correction).font(Winter.sans(13, bold: true)).underline().foregroundColor(teal))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 10).padding(.vertical, compactRows ? 4 : 7)
                        .frame(maxWidth: .infinity, minHeight: compactRows ? 44 : 48, alignment: .leading)
                        .background(Color(hex: 0xFBF5E7), in: RoundedRectangle(cornerRadius: 10))
                }
                .accessibilityIdentifier("catalog.correction")
            }
            if includesBooks, !matches.page.books.isEmpty {
                heading(WinterL10n.text("cat.suggestionBooks"))
                ForEach(matches.page.books.prefix(4)) { book in
                    bookRow(book)
                }
            }
            let directory = matches.directory
            ForEach(directory.prefix(includesBooks ? 3 : directory.count), id: \.kindAndSlug) { item in
                if let kind = DirectoryKind(rawValue: item.kind) {
                    directoryRow(item, kind: kind)
                }
            }
            if includesBooks {
                Divider().overlay(teal.opacity(0.15))
                Button { submit(effective) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                        Text(String(format: WinterL10n.text("cat.showResults"), effective))
                            .font(Winter.sans(13, bold: true)).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.right")
                    }
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(teal)
                    .padding(.horizontal, 8).padding(.vertical, compactRows ? 4 : 6)
                    .frame(minHeight: compactRows ? 44 : 48).contentShape(Rectangle())
                }.accessibilityIdentifier("catalog.showResults")
            }
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(Winter.ink)
        .buttonStyle(.plain)
        .padding(.horizontal, 9).padding(.vertical, compactRows ? 5 : 9)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: Bool.self) { $0.size.width < 330 } action: { narrow = $0 }
        .background(.white, in: RoundedRectangle(cornerRadius: 15))
        .environment(\.colorScheme, .light)
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(Winter.sans(10, bold: true)).tracking(1).foregroundStyle(secondary)
            .padding(.horizontal, 7).padding(.top, 5).padding(.bottom, 2)
            .accessibilityAddTraits(.isHeader)
    }

    private func bookRow(_ book: BookDTO) -> some View {
        Button { openBook(book.id) } label: {
            HStack(spacing: 12) {
                EKitapligimRemoteCover(urlString: book.coverUrl, title: book.title, author: book.author)
                    .frame(width: compactRows ? 28 : 37, height: compactRows ? 42 : 56)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    highlighted(book.title).font(Winter.sans(14, bold: true))
                        .lineLimit(type.isAccessibilitySize ? nil : 2)
                    if !book.author.isEmpty {
                        highlighted(book.author).font(Winter.sans(12)).foregroundStyle(secondary)
                            .lineLimit(type.isAccessibilitySize ? nil : 2)
                    }
                }
            }
            .padding(.horizontal, 7).padding(.vertical, compactRows ? 3 : 6)
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .accessibilityHint(Text([book.publisher, book.publishYear, book.isbn].filter { !$0.isEmpty }.joined(separator: ", ")))
        .accessibilityIdentifier("catalog.suggestion." + book.id)
    }

    private func directoryRow(_ item: DirectoryItemDTO, kind: DirectoryKind) -> some View {
        let label = kind == .author ? L10n.catalogFilterAuthor : L10n.catalogFilterPublisher
        return Button { openDirectory(item) } label: {
            HStack(spacing: 10) {
                Image(systemName: kind == .author ? "person" : "building.2")
                    .font(.title3).foregroundStyle(teal).frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    highlighted(item.name).font(Winter.sans(14, bold: true))
                    Text(label + " · " + L10n.directoryBookCount(item.bookCount))
                        .font(Winter.sans(12)).foregroundStyle(secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 7).padding(.vertical, 6)
            .frame(minHeight: 50).contentShape(Rectangle())
        }
        .accessibilityIdentifier("catalog." + item.kindAndSlug)
    }

    private func highlighted(_ text: String) -> Text {
        var result = AttributedString()
        var start = text.startIndex
        for range in CatalogSearchText.highlights(in: text, query: effective) {
            result.append(AttributedString(String(text[start..<range.lowerBound])))
            var match = AttributedString(String(text[range]))
            match.backgroundColor = Color(hex: 0xFFEDBD)
            match.foregroundColor = Winter.ink
            result.append(match)
            start = range.upperBound
        }
        result.append(AttributedString(String(text[start...])))
        return Text(result)
    }
}

private extension DirectoryItemDTO {
    var kindAndSlug: String { kind + "." + slug }
}

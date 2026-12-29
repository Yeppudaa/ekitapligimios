import SwiftUI
import EkitapligimCore

struct WinterCategories: View {
    let categories: [ForumDTO]
    @Binding var selected: String
    var categorySearch = true
    @State private var query = ""
    @ScaledMetric private var scale: CGFloat = 1
    @State private var width: CGFloat = 320
    private var columns: Int { width / scale >= 510 ? 3 : width / scale >= 265 ? 2 : 1 }

    var body: some View {
        let matches = categories.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }
        VStack(spacing: 9) {
            if categorySearch {
                HStack {
                    Image(systemName: "magnifyingglass")
                    TextField(WinterL10n.text("genreSearch"), text: $query)
                        .accessibilityIdentifier("catalog.category.search")
                }.padding(.horizontal, 12).frame(minHeight: 48).background(.white, in: RoundedRectangle(cornerRadius: 13))
                    .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(Winter.edge) }
            }
            HStack {
                Text(WinterL10n.text(query.isEmpty ? "listen.genres" : "cat.results")).font(Winter.title(16).bold())
                Spacer()
                Text(String(matches.count)).font(Winter.sans(12, bold: true)).padding(.horizontal, 9)
                    .padding(.vertical, 3).background(Color(hex: 0xEDE5D5), in: Capsule())
            }
            if matches.isEmpty && !query.isEmpty { Text(WinterL10n.text("cat.none")).font(Winter.sans(14)) }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: columns), spacing: 9) {
                if query.isEmpty { tile("", WinterL10n.text("allBooks")) }
                ForEach(matches) { item in tile(item.id, item.title) }
            }
        }.foregroundStyle(Winter.ink)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func tile(_ id: String, _ name: String) -> some View {
        let active = selected == id
        let imageName = "ny_genre_id_" + id
        return Button {
            selected = id
        } label: {
            HStack(spacing: 3) {
                Text(name).font(Winter.sans(13, bold: true)).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if active { Image(systemName: "checkmark.circle.fill").foregroundStyle(Winter.gold) }
            }
            .foregroundStyle(active ? Winter.cream : Winter.ink)
            .padding(.horizontal, 10).padding(.vertical, 7)
            .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
            .background {
                if !active, UIImage(named: imageName) != nil {
                    WinterArtwork(name: imageName, focus: 1)
                        .overlay(LinearGradient(colors: [Winter.paper, Winter.paper.opacity(0.92), Winter.paper.opacity(0.3)], startPoint: .leading, endPoint: .trailing))
                } else { active ? Winter.navy : Winter.cream }
            }
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(Winter.edge) }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("catalog.category." + id)
    }
}

struct WinterBookPreview: View {
    let book: BookDTO
    let close: () -> Void
    let open: () -> Void
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(0.58).ignoresSafeArea().onTapGesture(perform: close)
                VStack(spacing: 10) {
                    HStack {
                        Text(WinterL10n.text("quick")).font(Winter.title(20))
                        Spacer()
                        Button(action: close) { Image(systemName: "xmark").frame(width: 44, height: 44) }
                            .accessibilityLabel(L10n.commonClose)
                    }
                    ScrollView {
                        VStack(spacing: 12) {
                            BookCover(book: book).frame(width: 136, height: 204)
                            Text(book.title).font(Winter.title(23)).multilineTextAlignment(.center)
                            Text(book.author).foregroundStyle(Winter.pine)
                            Text([book.category, book.publisher, book.language].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(Winter.sans(12))
                            if book.pageCount > 0 { Text(L10n.catalogBookPageCount(book.pageCount)).font(.caption) }
                            Text(book.description).font(Winter.sans(14)).lineSpacing(4)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    Button(action: open) { WinterPill(text: WinterL10n.text("openBook"), arrow: true) }
                        .accessibilityIdentifier("winter.preview.open")
                }
                .buttonStyle(.plain).foregroundStyle(Winter.ink)
                .padding(16).frame(maxWidth: 480, maxHeight: 650)
                .background(Winter.paper, in: RoundedRectangle(cornerRadius: 22))
                .padding(14)
            }.frame(width: geo.size.width, height: geo.size.height)
        }.presentationBackground(.clear).accessibilityAction(.escape, close)
    }
}

struct WinterCatalogItem: View {
    let book: BookDTO
    let list: Bool
    var favorite = false
    var downloaded = false
    let preview: () -> Void
    private var badgeText: String {
        [book.isPremiumOnly ? WinterL10n.text("coverTitle") : nil,
         favorite ? WinterL10n.text("cat.favorite") : nil,
         downloaded ? WinterL10n.text("downloaded") : nil].compactMap { $0 }.joined(separator: ", ")
    }
    @Environment(\.dynamicTypeSize) private var type
    private let tones = [Color(hex: 0xF6EBDD), Color(hex: 0xE5F0EB), Color(hex: 0xF7E5E1), Color(hex: 0xE9EBEF)]

    var body: some View {
        Group {
            if list && !type.isAccessibilitySize {
                HStack(spacing: 12) {
                    cover.frame(maxWidth: 115)
                    details
                }.padding(12).background(Color(hex: 0xFFFEFA), in: RoundedRectangle(cornerRadius: 18))
                    .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Color(hex: 0xEADAC2)) }
            } else {
                VStack(alignment: .leading, spacing: 4) { cover; details }
            }
        }.buttonStyle(.plain).foregroundStyle(Winter.ink).multilineTextAlignment(.leading)
    }

    private var cover: some View {
        NavigationLink { BookDetailDestination(bookIDString: book.id) } label: {
            Rectangle().fill(list ? Color.clear : tones[Winter.artIndex(book.id, count: tones.count)])
                .aspectRatio(list ? 0.68 : 0.82, contentMode: .fit)
                .overlay {
                    EKitapligimRemoteCover(urlString: book.coverUrl, title: book.title, author: book.author, contentMode: .fit)
                        .padding(list ? 0 : 15)
                }
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(alignment: .topTrailing) {
                    if !list && (book.isPremiumOnly || favorite || downloaded) {
                        HStack(spacing: 4) {
                            if book.isPremiumOnly { Image(systemName: "crown.fill").foregroundStyle(Winter.gold) }
                            if favorite { Image(systemName: "heart.fill").foregroundStyle(Color(hex: 0xFF8592)) }
                            if downloaded { Image(systemName: "arrow.down.to.line").foregroundStyle(Winter.cream) }
                        }.font(.system(size: 16)).padding(5).background(Winter.navy, in: Capsule())
                            .accessibilityHidden(true)
                    }
                }
        }
        .accessibilityLabel(book.title).accessibilityValue(badgeText)
        .accessibilityIdentifier("catalog.book." + book.id)
        .overlay(alignment: .bottomTrailing) {
            Button(action: preview) {
                Image(systemName: "eye").frame(width: 32, height: 32).background(.white, in: Circle())
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }.accessibilityLabel(WinterL10n.text("quick") + " · " + book.title)
                .accessibilityIdentifier("winter.preview." + book.id)
        }
    }

    private var details: some View {
        NavigationLink { BookDetailDestination(bookIDString: book.id) } label: {
            VStack(alignment: .leading, spacing: 4) {
                if !book.category.isEmpty {
                    Text(book.category).font(Winter.sans(11, bold: true)).foregroundStyle(Winter.pine).lineLimit(1)
                }
                Text(book.title).font(Winter.title(list ? 17 : 16).bold()).lineLimit(type.isAccessibilitySize ? nil : 3)
                Text(book.author).font(Winter.sans(list ? 13 : 12)).foregroundStyle(Color(hex: 0x50647D))
                    .lineLimit(list ? nil : 2)
                if list {
                    Text([book.publisher, book.language].filter { !$0.isEmpty }.joined(separator: " · ")).font(Winter.sans(12))
                    if !book.description.isEmpty { Text(book.description).font(Winter.sans(13)).lineLimit(2) }
                    Text(WinterL10n.text("cat.view")).font(Winter.sans(13, bold: true)).foregroundStyle(Winter.red)
                }
            }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
    }
}

struct WinterCatalogFilters: View {
    let categories: [ForumDTO]
    @State var query: String
    @State var category: String
    @State var length: CatalogSelection.Length
    let apply: (String, String, CatalogSelection.Length) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                TextField(WinterL10n.text("cat.hint"), text: $query).font(Winter.sans(14)).padding(.horizontal, 12)
                    .frame(minHeight: 46).background(.white, in: RoundedRectangle(cornerRadius: 13))
                    .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(Winter.edge) }
                    .submitLabel(.search).onSubmit { apply(query, category, length) }
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(WinterL10n.text("cat.pages")).font(Winter.sans(14, bold: true))
                        HStack(spacing: 4) {
                            ForEach(CatalogSelection.Length.allCases, id: \.rawValue) { value in
                                Button { length = value } label: {
                                    Text(WinterL10n.text("cat.\(value.rawValue)")).font(Winter.sans(13, bold: true))
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .foregroundStyle(length == value ? Winter.gold : Winter.ink)
                                        .background(length == value ? Winter.navy : .clear, in: RoundedRectangle(cornerRadius: 9))
                                }.accessibilityAddTraits(length == value ? .isSelected : [])
                            }
                        }.padding(4).background(Color(hex: 0xF1EADE), in: RoundedRectangle(cornerRadius: 11))
                        WinterCategories(categories: categories, selected: $category, categorySearch: false)
                    }
                }
                HStack {
                    Button(WinterL10n.text("cat.reset")) { query = ""; category = ""; length = .any }
                        .foregroundStyle(Winter.pine).frame(minHeight: 44)
                    Spacer()
                    Button { apply(query, category, length) } label: {
                        WinterPill(text: WinterL10n.text("cat.apply"), arrow: true, compact: true)
                    }.accessibilityIdentifier("catalog.apply")
                }
            }.buttonStyle(.plain).padding(14).foregroundStyle(Winter.ink).background(Winter.paper)
                .navigationTitle(WinterL10n.text("cat.filter")).navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(Winter.navy, for: .navigationBar).toolbarBackground(.visible, for: .navigationBar)
                .toolbarColorScheme(.dark, for: .navigationBar)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L10n.commonClose) { dismiss() } } }
        }
    }
}

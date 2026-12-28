import SwiftUI
import EkitapligimCore

struct WinterCategories: View {
    let categories: [ForumDTO]
    @Binding var selected: String
    @State private var query = ""
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(spacing: 12) {
            TextField(WinterL10n.text("genreSearch"), text: $query)
                .textFieldStyle(.roundedBorder).accessibilityIdentifier("catalog.category.search")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: type.isAccessibilitySize ? 260 : 127), spacing: 8)], spacing: 8) {
                if query.isEmpty { tile("", L10n.catalogFilterAllCategories) }
                ForEach(categories.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }) { item in
                    tile(item.id, item.title)
                }
            }
        }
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
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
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

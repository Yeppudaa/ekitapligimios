import SwiftUI
import EkitapligimCore

enum DirectoryStyle {
    static let ink = Color(hex: 0x1B414A)
    static let muted = Color(hex: 0x5E736C)
    static let border = Color(hex: 0xDDE6E1)
    static let cream = Color(hex: 0xFCF8EF)
    static func accent(_ kind: DirectoryKind) -> Color {
        kind == .author ? Color(hex: 0x087A80) : Color(hex: 0x87652F)
    }
    static func symbol(_ kind: DirectoryKind) -> String {
        kind == .author ? "person.text.rectangle" : "building.2"
    }
}

struct DirectoryScenicHeader: View {
    @Environment(\.winter) private var winter
    let kind: DirectoryKind
    let totalEntries: Int
    let totalBooks: Int
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var prefix: String { kind == .author ? "authors" : "publishers" }

    var body: some View {
        if winter {
            WinterScene(art: kind == .author ? "ny_yazarlar_960" : "ny_yayinevleri_960",
                        kicker: EKitapligimFormat.count(totalEntries) + " • " + L10n.directoryBookCount(totalBooks),
                        title: kind == .author ? L10n.directoryAuthorsTitle : L10n.directoryPublishersTitle,
                        subtitle: DirectoryDesignL10n.text(prefix + ".subtitle"), pictureFirst: true) { EmptyView() }
                .accessibilityIdentifier("directory.hero")
        } else { standard }
    }

    private var standard: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { geometry in
                Image(kind == .author ? "directory_authors_hero" : "directory_publishers_hero")
                    .resizable().scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height, alignment: .trailing)
                    .clipped()
                    .overlay(alignment: .bottom) {
                        LinearGradient(colors: [.clear, DirectoryStyle.cream], startPoint: .top, endPoint: .bottom)
                            .frame(height: 48)
                    }
            }
            .frame(height: 150).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 12) {
                Text(CommunityRefreshL10n.text(kind == .author ? "directory.authorsEyebrow" : "directory.publishersEyebrow"))
                    .font(.caption2.weight(.bold)).tracking(1.3).foregroundStyle(DirectoryStyle.accent(kind))
                VStack(alignment: .leading, spacing: 0) {
                    Text(DirectoryDesignL10n.text("\(prefix).title")).foregroundStyle(DirectoryStyle.ink)
                    Text(DirectoryDesignL10n.text("\(prefix).emphasis")).italic().foregroundStyle(DirectoryStyle.accent(kind))
                }
                .font(.system(.title, design: .serif))
                .fixedSize(horizontal: false, vertical: true)
                Text(DirectoryDesignL10n.text("\(prefix).subtitle"))
                    .font(.subheadline).foregroundStyle(DirectoryStyle.muted)
                    .fixedSize(horizontal: false, vertical: true)
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                    : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    statistic(totalEntries, title: kind == .author ? L10n.homeAuthors : L10n.homePublishers,
                              symbol: DirectoryStyle.symbol(kind))
                    statistic(totalBooks, title: L10n.directoryStatBooks, symbol: "books.vertical")
                }.padding(.top, 4)
            }.padding(.horizontal, 20).padding(.bottom, 22)
        }
        .background(DirectoryStyle.cream, in: RoundedRectangle(cornerRadius: 26))
        .clipShape(RoundedRectangle(cornerRadius: 26))
        .overlay { RoundedRectangle(cornerRadius: 26).strokeBorder(DirectoryStyle.border) }
        .accessibilityIdentifier("directory.hero")
    }

    private func statistic(_ value: Int, title: String, symbol: String) -> some View {
        HStack(alignment: .center, spacing: 9) {
            Image(systemName: symbol).foregroundStyle(DirectoryStyle.accent(kind)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(EKitapligimFormat.count(value)).font(.subheadline.weight(.bold)).foregroundStyle(DirectoryStyle.ink)
                Text(title).font(.caption).foregroundStyle(DirectoryStyle.muted)
            }.fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

struct DirectoryEntryCard: View {
    @Environment(\.winter) private var winter
    let kind: DirectoryKind
    let item: DirectoryItemDTO
    var compact = false
    private var initials: String {
        let words = item.name.split(separator: " ")
        let first = words.first.map { String($0.prefix(1)) } ?? ""
        let last = words.count > 1 ? words.last.map { String($0.prefix(1)) } ?? "" : ""
        return (first + last).uppercased(with: Locale(identifier: "tr_TR"))
    }
    private var badge: some View {
        let colors = [Color(hex: 0x8E536C), Color(hex: 0x755539), Color(hex: 0x28655E),
                      Color(hex: 0x765681), Color(hex: 0x98604A)]
        return Text(initials).font(Winter.title(compact ? 15 : 20).bold()).foregroundStyle(Winter.cream)
            .frame(width: compact ? 38 : 54, height: compact ? 38 : 54)
            .background(colors[Winter.artIndex(item.id, count: colors.count)], in: Circle()).accessibilityHidden(true)
    }
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        layout {
            if winter { badge } else {
            ZStack(alignment: .bottomTrailing) {
                RoundedRectangle(cornerRadius: 16)
                    .fill(LinearGradient(colors: [DirectoryStyle.accent(kind).opacity(0.13), DirectoryStyle.cream], startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: kind == .author ? "text.book.closed" : "books.vertical")
                    .font(.system(size: 28, weight: .light)).foregroundStyle(DirectoryStyle.accent(kind))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Image(systemName: kind == .author ? "pencil.tip" : "building.2")
                    .font(.system(size: 10, weight: .semibold)).foregroundStyle(DirectoryStyle.accent(kind))
                    .padding(5).background(.white, in: Circle()).padding(4)
            }.frame(width: 62, height: 68).accessibilityHidden(true)
            }
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(item.name).font(winter ? Winter.title(17).bold() : .system(.title3, design: .serif).weight(.semibold))
                        .foregroundStyle(DirectoryStyle.ink).fixedSize(horizontal: false, vertical: true)
                    Label(L10n.directoryBookCount(item.bookCount), systemImage: "book.closed")
                        .font(.caption).foregroundStyle(DirectoryStyle.accent(kind))
                        .fixedSize(horizontal: false, vertical: true)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    .foregroundStyle(DirectoryStyle.accent(kind)).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, compact ? 8 : 16).frame(maxWidth: .infinity, alignment: .leading)
        .background(winter ? Color(hex: 0xFFFEFA) : .white, in: RoundedRectangle(cornerRadius: winter ? 16 : 21))
        .overlay { RoundedRectangle(cornerRadius: winter ? 16 : 21).strokeBorder(winter ? Color(hex: 0xEADAC2) : DirectoryStyle.border) }
        .accessibilityElement(children: .combine)
    }
}

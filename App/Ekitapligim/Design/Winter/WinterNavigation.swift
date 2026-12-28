import SwiftUI
import EkitapligimCore

enum WinterDestination: String, Identifiable {
    case community, library
    var id: String { rawValue }
    var title: String { WinterL10n.text(rawValue) }

    struct Link: Identifiable {
        let route: AppRoute
        let title: String
        let art: String
        let icon: String
        var id: String { route.id }
    }

    var links: [Link] {
        switch self {
        case .library:
            [
                Link(route: .catalog, title: L10n.menuBooks, art: "ny_kutuphane_1080", icon: "book.fill"),
                Link(route: .audiobooks, title: ShellRefreshL10n.text("audioTitle"), art: "ny_gramofon_990", icon: "headphones"),
                Link(route: .authors, title: L10n.menuAuthors, art: "ny_yazarlar_960", icon: "pencil.tip"),
                Link(route: .publishers, title: L10n.menuPublishers, art: "ny_yayinevleri_960", icon: "building.columns.fill"),
                Link(route: .aiAssistant(bookID: nil), title: AIL10n.text("title"), art: "ny_pusula_960", icon: "sparkles")
            ]
        case .community:
            [
                Link(route: .bookAgenda, title: L10n.menuBookAgenda, art: "ny_tramvay_1080", icon: "book.fill"),
                Link(route: .chat, title: L10n.menuChat, art: "ny_okur_1200", icon: "bubble.left.and.bubble.right.fill"),
                Link(route: .liveActivity, title: WinterL10n.text("flow"), art: "ny_istanbul_1080", icon: "bolt.fill"),
                Link(route: .giftWheel, title: WheelL10n.text("title"), art: "ny_hediye", icon: "gift.fill")
            ]
        }
    }
}

struct WinterDestinationMenu: View {
    let menu: WinterDestination
    let assistantAvailable: Bool
    let select: (AppRoute) -> Void
    let close: () -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        GeometryReader { proxy in
            let single = proxy.size.width < 340 || type.isAccessibilitySize
            let destinations = menu.links.filter { $0.route != .aiAssistant(bookID: nil) || assistantAvailable }
            ZStack {
                Color.black.opacity(0.55).ignoresSafeArea().onTapGesture(perform: close)
                VStack(spacing: 12) {
                    HStack {
                        Label(menu.title, systemImage: menu == .library ? "book.fill" : "person.3.fill")
                            .font(Winter.title(23))
                        Spacer()
                        Button(action: close) {
                            Image(systemName: "xmark").frame(width: 44, height: 44)
                                .background(.white.opacity(0.1), in: Circle())
                        }.accessibilityLabel(L10n.commonClose)
                    }
                    ViewThatFits(in: .vertical) {
                        links(destinations, single: single).fixedSize(horizontal: false, vertical: true)
                        ScrollView { links(destinations, single: single) }
                    }
                }
                .buttonStyle(.plain).foregroundStyle(Winter.cream)
                .padding(14).frame(maxWidth: 550)
                .background(Winter.sky, in: RoundedRectangle(cornerRadius: 24))
                .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(Winter.edge.opacity(0.65)) }
                .padding(12).accessibilityAddTraits(.isModal).accessibilityAction(.escape, close)
            }.frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func links(_ items: [WinterDestination.Link], single: Bool) -> some View {
        VStack(spacing: 10) {
            ForEach(Array(stride(from: 0, to: items.count, by: single ? 1 : 2)), id: \.self) { start in
                HStack(spacing: 10) {
                    ForEach(items[start..<min(items.count, start + (single ? 1 : 2))]) { item in
                        Button { select(item.route) } label: {
                            VStack(alignment: .leading, spacing: 24) {
                                Image(systemName: item.icon).foregroundStyle(Winter.gold)
                                    .frame(width: 32, height: 32).background(Winter.navy.opacity(0.88), in: Circle())
                                Spacer(minLength: 0)
                                HStack {
                                    Text(item.title).font(Winter.sans(14, bold: true)).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(Winter.gold)
                                }
                            }
                            .padding(10).frame(maxWidth: .infinity, minHeight: single ? 98 : 119)
                            .background(LinearGradient(colors: [.clear, Winter.night.opacity(0.16), Winter.night], startPoint: .top, endPoint: .bottom))
                            .background {
                                if item.route == .giftWheel {
                                    Image(item.art).resizable().scaledToFit().padding(22).accessibilityHidden(true)
                                } else { WinterArtwork(name: item.art) }
                            }
                            .background(Winter.night)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Winter.edge.opacity(0.56)) }
                        }
                        .accessibilityIdentifier("winter.route." + item.id)
                    }
                }.fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

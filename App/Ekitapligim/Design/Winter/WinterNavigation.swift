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
                Link(route: .giftWheel, title: WheelL10n.text("title"), art: "ny_mobil_900", icon: "gift.fill")
            ]
        }
    }
}

struct WinterDestinationMenu: View {
    let menu: WinterDestination
    let assistantAvailable: Bool
    let select: (AppRoute) -> Void
    let close: () -> Void
    @ScaledMetric private var scale: CGFloat = 1

    var body: some View {
        GeometryReader { proxy in
            let width = min(680, proxy.size.width - 26)
            let short = proxy.size.height < 460
            let destinations = menu.links.filter { $0.route != .aiAssistant(bookID: nil) || assistantAvailable }
            let columns = width / scale < 268 ? 1 :
                (destinations.count == 5 && width / scale >= (short ? 375 : 555) ? 3 : 2)
            ZStack {
                Button(action: close) {
                    Color.black.opacity(0.55).ignoresSafeArea().contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityHidden(true)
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
                        links(destinations, columns: columns, short: short, width: width).fixedSize(horizontal: false, vertical: true)
                        ScrollView { links(destinations, columns: columns, short: short, width: width) }
                    }
                }
                .buttonStyle(.plain).foregroundStyle(Winter.cream)
                .padding(14).frame(maxWidth: 680)
                .background(Winter.sky, in: RoundedRectangle(cornerRadius: 24))
                .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(Winter.edge.opacity(0.65)).allowsHitTesting(false) }
                .padding(13).accessibilityAddTraits(.isModal).accessibilityAction(.escape, close)
            }.frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func links(_ items: [WinterDestination.Link], columns: Int, short: Bool, width: CGFloat) -> some View {
        let gap: CGFloat = short ? 8 : 10
        return VStack(spacing: gap) {
            ForEach(Array(stride(from: 0, to: items.count, by: columns)), id: \.self) { start in
                let row = items[start..<min(items.count, start + columns)]
                HStack(spacing: gap) {
                    ForEach(row) { item in
                        let wide = row.count == 1
                        Button { select(item.route) } label: {
                            tile(item, wide: wide, height: short ? 79 : (wide ? 94 : width >= 500 ? 146 : 124))
                        }
                        .accessibilityLabel(item.title)
                        .accessibilityIdentifier("winter.route." + item.id)
                    }
                }.fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func tile(_ item: WinterDestination.Link, wide: Bool, height: CGFloat) -> some View {
        let shade = Color(hex: 0x030F21)
        let gift = item.route == .giftWheel
        return VStack(alignment: .leading, spacing: 4) {
            Image(systemName: item.icon).foregroundStyle(Winter.gold)
                .frame(width: 31, height: 31).background(shade.opacity(0.78), in: Circle())
                .overlay { Circle().strokeBorder(Winter.edge.opacity(0.65)) }
            Spacer(minLength: 0)
            HStack {
                Text(item.title).font(Winter.sans(15, bold: true)).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: wide && gift ? 54 : 0)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Winter.gold)
            }
        }
        .padding(10).frame(maxWidth: .infinity, minHeight: height)
        .background(LinearGradient(stops: [.init(color: .clear, location: 0),
            .init(color: shade.opacity(0.05), location: 0.38), .init(color: shade.opacity(0.88), location: 0.83),
            .init(color: shade, location: 1)], startPoint: wide ? .trailing : .top, endPoint: wide ? .leading : .bottom))
        .background {
            WinterArtwork(name: item.art, focus: 1, vertical: gift ? 1 : 0.5)
                .allowsHitTesting(false)
                .overlay(alignment: wide ? .trailing : .center) {
                    if gift {
                        Image("ny_hediye").resizable().scaledToFit().frame(width: wide ? 45 : 60, height: wide ? 45 : 60)
                            .offset(x: wide ? -25 : 0, y: wide ? 0 : -8).accessibilityHidden(true)
                    }
                }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Winter.edge.opacity(0.56)).allowsHitTesting(false) }
        .contentShape(Rectangle())
    }
}

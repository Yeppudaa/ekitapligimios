import SwiftUI
import EkitapligimCore

struct WinterFeedHeader: View {
    let items: [LiveActivityItemDTO]
    @Binding var group: ActivityFeedGroup
    @Binding var query: String
    let discover: () -> Void
    let refresh: () -> Void
    @State private var searching = false
    @ScaledMetric private var minTabWidth: CGFloat = 56
    @State private var narrow = false

    var body: some View {
        WinterScene(art: "ny_istanbul_1080", kicker: WinterL10n.text("feed.kicker"),
                    title: WinterL10n.text("feed.lead"), accent: WinterL10n.text("feed.end"),
                    subtitle: WinterL10n.text("feed.body"), aspect: 2.58) {
            if !items.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { stats }.fixedSize()
                    VStack { stats }
                }.font(Winter.sans(12, bold: true)).foregroundStyle(Winter.gold)
            }
        }
        VStack(spacing: 5) {
            HStack(spacing: 2) {
                Image(systemName: "waveform.path.ecg").foregroundStyle(Color(hex: 0xBB770D))
                Text(WinterL10n.text("feed.latest")).font(Winter.title(18).bold()).frame(maxWidth: .infinity, alignment: .leading)
                action("books.vertical", WinterL10n.text("feed.discover"), discover)
                action(searching ? "xmark" : "magnifyingglass", WinterL10n.text("feed.find")) {
                    searching.toggle()
                    if !searching { query = "" }
                }
                action("arrow.clockwise", L10n.commonRefresh, refresh)
            }
            if searching {
                TextField(WinterL10n.text("feed.query"), text: $query).autocorrectionDisabled()
                    .padding(.horizontal, 12).frame(minHeight: 46).background(Winter.paper, in: Capsule())
                    .accessibilityIdentifier("live.query")
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: narrow ? 3 : 5), spacing: 5) {
                ForEach(ActivityFeedGroup.allCases, id: \.rawValue) { tab in
                    Button { group = tab } label: {
                        VStack(spacing: 5) {
                            Image(systemName: icon(tab)).foregroundStyle(group == tab ? Winter.gold : Winter.ink)
                            Text(WinterL10n.text("feed." + tab.rawValue)).font(Winter.sans(11, bold: true))
                                .foregroundStyle(group == tab ? Winter.cream : Winter.ink)
                        }.padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 48)
                            .background(group == tab ? Winter.navy : .white, in: RoundedRectangle(cornerRadius: 11))
                    }.accessibilityIdentifier("live.filter." + tab.rawValue)
                        .accessibilityAddTraits(group == tab ? .isSelected : [])
                }
            }.onGeometryChange(for: Bool.self) { $0.size.width < minTabWidth * 5 + 10 } action: { narrow = $0 }
        }.buttonStyle(.plain).foregroundStyle(Winter.ink).padding(8).background(.white, in: RoundedRectangle(cornerRadius: 18))
            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Color(hex: 0xEADAC2)) }
    }

    @ViewBuilder private var stats: some View {
        let people = Set(items.compactMap(\.actor).map { $0.id.isEmpty ? $0.username : $0.id })
        let books = Set(items.compactMap { $0.book?.id }.filter { !$0.isEmpty })
        Text(WinterL10n.count("feed.people", people.count))
        Text(WinterL10n.count("feed.books", books.count))
        Text(WinterL10n.count("feed.events", items.count))
    }

    private func icon(_ tab: ActivityFeedGroup) -> String {
        switch tab {
        case .all: "square.3.layers.3d"
        case .print: "book"
        case .audio: "headphones"
        case .requests: "bookmark"
        case .community: "person.3.fill"
        }
    }

    private func action(_ icon: String, _ title: String, _ perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Image(systemName: icon).frame(width: 35, height: 35)
                .overlay { Circle().strokeBorder(Color(hex: 0xEADAC2)) }.frame(width: 44, height: 44)
        }.accessibilityLabel(title)
    }
}

struct WinterFeedDiscovery: View {
    let items: [LiveActivityItemDTO]
    let members: [RecentPremiumMemberDTO]
    let open: (AppRoute) -> Void
    @Environment(\.dismiss) private var dismiss

    private var entries: [LiveActivityItemDTO] {
        var seen = Set<String>()
        return Array(items.filter { item in
            guard let book = item.book, item.bookDestination != nil else { return false }
            return seen.insert(book.id).inserted
        }.prefix(12))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !entries.isEmpty {
                        Text(WinterL10n.text("feed.shelf")).font(Winter.title(20))
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(entries) { item in
                                    if let book = item.book, let route = item.bookDestination {
                                    Button { open(route) } label: {
                                        EKitapligimRemoteCover(urlString: book.coverUrl ?? "", title: book.title,
                                                               author: book.author, contentMode: .fit)
                                            .frame(width: 88, height: 132)
                                    }.accessibilityLabel(book.title)
                                    }
                                }
                            }
                        }
                    }
                    Button(WinterL10n.text("feed.open")) { open(.catalog) }.foregroundStyle(Winter.pine)
                    if !members.isEmpty { RecentPremiumMembersStrip(members: members) }
                }.padding()
            }.background(Winter.paper).foregroundStyle(Winter.ink)
                .navigationTitle(WinterL10n.text("feed.discover")).navigationBarTitleDisplayMode(.inline)
                .toolbar { Button(L10n.commonClose) { dismiss() } }
        }.presentationDetents([.medium, .large])
    }
}

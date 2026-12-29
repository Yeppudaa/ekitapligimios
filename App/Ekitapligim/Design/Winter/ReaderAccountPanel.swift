import SwiftUI
import EkitapligimCore

struct ReaderAccountPanel: View {
    let profile: ProfileDTO
    let service: any ReaderAccountServing
    let exit: (String) -> Void
    let navigate: (AppRoute) -> Void
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric private var scale: CGFloat = 1
    @State private var width: CGFloat = 360
    @State private var query = ""
    @State private var group = 0
    @State private var allowed: Set<String>?
    @State private var loading = true
    @State private var setting: ReaderSetting?
    @FocusState private var focused: Bool
    private var columns: Int { width / max(1, scale) > 1050 ? 3 : width / max(1, scale) > 760 ? 2 : 1 }
    private var gap: CGFloat { columns == 3 ? 20 : columns == 2 ? 15 : 13 }
    private var cards: [ReaderAccountCard] {
        ReaderAccountCard.filtered(group: group, query: query, allowed: allowed, canEdit: profile.canEdit != false)
    }
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: gap) {
                        WinterScene(art: "ny_desk_900", kicker: WinterL10n.text("premiumBrand"),
                            title: AccountL10n.text("lead"), accent: AccountL10n.text("accent"),
                            subtitle: "", base: Color(hex: 0x032A2D)) {
                            Button { dismiss() } label: {
                                WinterPill(text: profile.username, arrow: true, style: .outline, compact: true)
                            }
                        }
                        filters.id("account.filters")
                        if loading { ProgressView().frame(maxWidth: .infinity) }
                        else if cards.isEmpty {
                            Text(AccountL10n.text("empty")).font(Winter.sans(14))
                            Button(AccountL10n.text("clear")) { query = ""; group = 0 }
                                .foregroundStyle(Winter.red).frame(minHeight: 44)
                        } else {
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap, alignment: .top),
                                                     count: columns), spacing: gap) {
                                ForEach(cards) { item in
                                    Button {
                                        focused = false
                                        if let section = ReaderSetting(rawValue: item.id) { setting = section }
                                        else { exit(item.id) }
                                    } label: {
                                        ReaderMenuTile(item: item, compact: width < 360 || scale >= 1.35)
                                    }.buttonStyle(.plain).accessibilityIdentifier("account." + item.id)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 12).padding(.bottom, 16).frame(maxWidth: 1250)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
                .onSubmit(of: .search) { focused = false; proxy.scrollTo("account.filters", anchor: .top) }
                .onChange(of: focused) { _, active in
                    if active { withAnimation { proxy.scrollTo("account.filters", anchor: .top) } }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .accessibilityIdentifier("account.panel")
            .foregroundStyle(Winter.ink).background(Winter.paper.ignoresSafeArea())
            .toolbarBackground(Winter.navy, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar).toolbarColorScheme(.dark, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline).navigationTitle(AccountL10n.text("heading"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "arrow.left").foregroundStyle(Winter.gold) }
                        .accessibilityLabel(L10n.commonClose)
                }
            }
            .navigationDestination(item: $setting) { key in
                ReaderAccountSettingsView(service: service, owner: profile.id, setting: key, navigate: navigate)
            }
            .task(id: profile.id) {
                loading = true
                allowed = try? await service.options(owner: profile.id)
                loading = false
            }
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 5) {
                Image(systemName: "sparkles").foregroundStyle(Winter.gold)
                Text(AccountL10n.text("manage")).font(Winter.title(23))
                Text(AccountL10n.text("manageEnd")).font(Winter.title(23, italic: true)).foregroundStyle(Winter.red)
            }.accessibilityAddTraits(.isHeader)
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").padding(.leading, 10)
                TextField(AccountL10n.text("search"), text: $query).font(Winter.sans(13))
                    .autocorrectionDisabled().focused($focused).submitLabel(.search).accessibilityIdentifier("account.search")
                Button { focused = false; query = query.trimmingCharacters(in: .whitespacesAndNewlines) } label: {
                    Label(AccountL10n.text("go"), systemImage: "arrow.right").font(Winter.sans(13, bold: true))
                        .padding(.horizontal, 9).frame(minHeight: 44).background(Winter.gold, in: RoundedRectangle(cornerRadius: 12))
                }
            }.padding(3).background(Color(hex: 0xFFF8EF), in: RoundedRectangle(cornerRadius: 13))
                .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(Winter.edge) }.frame(maxWidth: 360)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(0..<4, id: \.self) { key in
                        Button { group = key; focused = false } label: {
                            Text(AccountL10n.text("group.\(key)")).font(Winter.sans(12, bold: true))
                                .padding(.horizontal, width < 360 ? 6 : 10).frame(minHeight: 44)
                                .foregroundStyle(group == key ? Winter.gold : Winter.ink)
                                .background(group == key ? Winter.navy : .clear, in: RoundedRectangle(cornerRadius: 11))
                        }.accessibilityAddTraits(group == key ? .isSelected : [])
                            .accessibilityIdentifier("account.group.\(key)")
                    }
                }.padding(3).background(Color(hex: 0xF2EFE9), in: RoundedRectangle(cornerRadius: 14))
            }
        }.buttonStyle(.plain)
    }
}

private struct ReaderMenuTile: View {
    let item: ReaderAccountCard
    let compact: Bool
    private let muted = Color(hex: 0x465D76)
    var body: some View {
        let size: CGFloat = compact ? 62 : 83
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: compact ? 10 : 14) {
                WinterSprite(name: item.tile < 9 ? "ny_more_720" : "ny_seals_720",
                             index: item.tile % 9, columns: 3, rows: 3)
                    .frame(width: size, height: size).blendMode(.multiply)
                VStack(alignment: .leading, spacing: 5) {
                    Text(AccountL10n.text(item.id + ".title")).font(Winter.title(compact ? 19 : 21).bold()).tracking(-0.55)
                    Text(AccountL10n.text(item.id + ".desc")).font(Winter.sans(13)).lineSpacing(3).foregroundStyle(muted)
                }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            ViewThatFits(in: .horizontal) {
                HStack { category; Spacer(minLength: 6); callToAction }.fixedSize(horizontal: true, vertical: false)
                    .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 5) { category; callToAction }
            }
        }.padding(compact ? 12 : 15).multilineTextAlignment(.leading).foregroundStyle(Winter.ink)
            .background(RadialGradient(colors: [Color(hex: item.wash), .white], center: .topLeading, startRadius: 0, endRadius: 225),
                        in: RoundedRectangle(cornerRadius: 19))
            .overlay { RoundedRectangle(cornerRadius: 19).strokeBorder(Color(hex: 0xEBDECC)) }
            .compositingGroup().contentShape(Rectangle())
    }
    private var category: some View {
        Label(AccountL10n.text("group.\(item.group)"), systemImage: item.icon)
            .font(Winter.sans(12)).foregroundStyle(muted)
    }
    private var callToAction: some View {
        HStack(spacing: 7) { Text(AccountL10n.text(item.id + ".action")); Image(systemName: "arrow.right") }
            .font(Winter.sans(12, bold: true)).padding(.horizontal, compact ? 9 : 13).frame(minHeight: 40)
            .foregroundStyle(Color(hex: 0x005C54)).background(Color(hex: 0xE6F5F0), in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color(hex: 0xC8EAE2)) }
    }
}

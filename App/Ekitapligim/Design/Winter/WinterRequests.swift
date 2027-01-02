import SwiftUI
import EkitapligimCore

extension Winter {
    // The Android artwork selection uses String.hashCode over UTF-16 code units.
    static func artIndex(_ id: String, count: Int) -> Int {
        let hash = id.utf16.reduce(Int32.zero) { ($0 &* 31) &+ Int32($1) }
        return (Int(hash) % count + count) % count
    }
}

struct WinterRequests: View {
    @ObservedObject var model: BookRequestsModel
    let create: () -> Void
    let vote: (BookRequestDTO) -> Void
    let refresh: () -> Void
    @EnvironmentObject private var container: AppContainer
    @Environment(\.dynamicTypeSize) private var type
    @State private var query = ""
    @State private var status = ""
    @State private var order = RequestBoardOrder.featured

    private var rows: [BookRequestDTO] {
        model.items.filter { item in item.userId.map { !container.blockedUserIDs.contains($0) } ?? true }
    }

    var body: some View {
        let items = rows
        let counts = RequestBoardCounts(stats: model.stats, loadedItems: items)
        let arrivals = items.filter { $0.fulfilledBookID != nil }
        let matches = order.entries(items, status: status, query: query, promoted: container.readerShop.summary?.pins ?? [])
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    intro(counts)
                    if !arrivals.isEmpty {
                        WinterArrivals(items: arrivals) {
                            status = "ACQUIRED"
                            query = ""
                            withAnimation { reader.scrollTo("requests.board", anchor: .top) }
                        }
                    }
                    search.id("requests.board")
                    filters(counts)
                    heading
                    if let error = model.errorMessage { EKInlineError(message: error) }
                    if matches.isEmpty && (!model.hasMore || (model.stats != nil && counts.count(for: status) == 0)) {
                        EKStateCard(title: L10n.bookRequestsEmptyTitle, message: CommunityRefreshL10n.count("requests.count", 0))
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: type.isAccessibilitySize ? 540 : 300), spacing: 14,
                                                 alignment: .top)], spacing: 14) {
                        ForEach(matches) { item in
                            WinterRequestLetter(item: item, busy: model.votingID != nil,
                                                promoted: container.readerShop.summary?.pins.contains(item.id) == true,
                                                promote: { container.openShop("book-requests/?oneCikar=\(item.id)") },
                                                vote: { vote(item) }) {
                                if let id = item.userId { model.removeUser(id) }
                            }
                        }
                    }
                    if model.hasMore {
                        EKLoadMoreButton(isLoading: model.isLoadingMore) { Task { await model.loadMore() } }
                            .accessibilityIdentifier("requests.loadMore")
                    }
                    Button(action: create) {
                        WinterPill(text: WinterL10n.text("rq.new"), icon: "paperplane.fill")
                    }.frame(maxWidth: .infinity)
                }.padding(12).floatingLauncherClearance()
            }
            .accessibilityIdentifier("requests.scroll")
            .scrollDismissesKeyboard(.interactively)
        }.buttonStyle(.plain).foregroundStyle(Winter.ink).background(Winter.paper)
    }

    private func intro(_ counts: RequestBoardCounts) -> some View {
        let count = String(format: WinterL10n.text("rq.count"), counts.total, counts.support)
        return WinterScene(art: "ny_posta_960", kicker: count, title: WinterL10n.text("rq.title"),
                           accent: WinterL10n.text("rq.end"), subtitle: WinterL10n.text("rq.sub"),
                           pictureFirst: true, aspect: 2.02, snow: false) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { actions }.fixedSize()
                VStack(alignment: .leading, spacing: 2) { actions }
            }
        }
    }

    @ViewBuilder private var actions: some View {
        Button(action: create) {
            WinterPill(text: WinterL10n.text("rq.new"), icon: "paperplane.fill", compact: true)
        }
        Button { container.open(route: .premium) } label: {
            Group {
                if let quota = model.quota, quota.isPremium {
                    Text(String(format: WinterL10n.text("rq.quota"), quota.remaining, quota.limit))
                } else { Text(WinterL10n.text("rq.premium")) }
            }.font(Winter.sans(12, bold: true)).foregroundStyle(Winter.gold).frame(minHeight: 44)
        }
    }

    private var search: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(Winter.pine)
            TextField(WinterL10n.text("rq.search"), text: $query).autocorrectionDisabled()
                .accessibilityIdentifier("requests.search")
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44) }
                    .accessibilityLabel(L10n.commonClose)
            }
        }.padding(.horizontal, 14).frame(minHeight: 50).background(.white, in: Capsule())
            .overlay { Capsule().strokeBorder(Winter.edge) }
    }

    private func filters(_ counts: RequestBoardCounts) -> some View {
        let colors: [Color] = [.clear, Color(hex: 0xE49325), Color(hex: 0x09956F), Color(hex: 0xB37882)]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6),
                                        count: type.isAccessibilitySize ? 1 : 2), spacing: 6) {
            ForEach(Array(["", "PENDING", "ACQUIRED", "REJECTED"].enumerated()), id: \.offset) { index, value in
                let active = status == value
                let number = counts.count(for: value)
                let label = value.isEmpty ? L10n.commonAll : WinterL10n.text("rq." + value)
                Button { status = value } label: {
                    HStack(spacing: 5) {
                        if index > 0 { Circle().fill(colors[index]).frame(width: 7, height: 7) }
                        Text(label).foregroundStyle(active ? Color.white : Winter.ink)
                        Text(String(number)).fixedSize().foregroundStyle(active ? Winter.gold : Winter.pine)
                    }.font(Winter.sans(12, bold: true)).padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(active ? Winter.navy : Color.white, in: RoundedRectangle(cornerRadius: 16))
                        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(active ? Winter.navy : Winter.edge) }
                }.accessibilityAddTraits(active ? .isSelected : [])
                    .accessibilityLabel(Text(label))
                    .accessibilityValue(Text(String(number)))
                    .accessibilityIdentifier("requests.filter." + (value.isEmpty ? "ALL" : value))
            }
        }
    }

    private var heading: some View {
        HStack(spacing: 6) {
            Text(WinterL10n.text("rq.board")).font(Winter.title(21).bold())
            Spacer(minLength: 0)
            Menu {
                ForEach(RequestBoardOrder.allCases, id: \.rawValue) { option in
                    Button(WinterL10n.text("rq.sort\(option.rawValue)")) { order = option }
                }
            } label: {
                HStack(spacing: 3) {
                    Text(WinterL10n.text("rq.sort\(order.rawValue)")).frame(maxWidth: 94)
                    Image(systemName: "chevron.down")
                }.font(Winter.sans(12)).frame(minHeight: 44)
            }
            Button(action: refresh) { Image(systemName: "arrow.clockwise").frame(width: 44, height: 44) }
                .foregroundStyle(Winter.pine).disabled(model.isLoading).accessibilityLabel(WinterL10n.text("rq.refresh"))
        }
    }
}

private struct WinterArrivals: View {
    let items: [BookRequestDTO]
    let all: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @State private var paused = false
    @State private var position: String?
    @GestureState private var dragging = false

    var body: some View {
        let running = !paused && !reduceMotion && !dragging && phase == .active && items.count > 3
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                Text(WinterL10n.text("rq.arrived")).font(Winter.title(20).bold())
                Spacer(minLength: 0)
                if items.count > 3 && !reduceMotion {
                    Button { paused.toggle() } label: {
                        Image(systemName: paused ? "play.fill" : "pause.fill").frame(width: 44, height: 44)
                    }.accessibilityLabel(WinterL10n.text(paused ? "rq.resume" : "rq.pause"))
                }
                Button(action: all) {
                    HStack { Text(L10n.homeSeeAll); Image(systemName: "arrow.right") }
                        .font(Winter.sans(12, bold: true)).frame(minHeight: 44)
                }
            }.foregroundStyle(Winter.red)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .bottom, spacing: 14) {
                    ForEach(items) { item in
                        if let id = item.fulfilledBookID {
                            NavigationLink { BookDetailDestination(bookIDString: id) } label: {
                                EKitapligimRemoteCover(urlString: item.fulfilledCoverURL ?? "", title: item.title,
                                                       author: item.author, contentMode: .fit)
                                    .frame(width: 92, height: 136).clipShape(RoundedRectangle(cornerRadius: 5))
                            }.id(item.id)
                        }
                    }
                }.scrollTargetLayout().padding(.horizontal, 8)
            }
            .scrollPosition(id: $position, anchor: .leading)
            .simultaneousGesture(DragGesture().updating($dragging) { _, value, _ in value = true })
            .overlay(alignment: .bottom) { Rectangle().fill(Winter.edge).frame(height: 4) }
            .task(id: running) {
                guard running else { return }
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .milliseconds(1800)) } catch { return }
                    guard items.count > 3 else { return }
                    let index = items.firstIndex { $0.id == position } ?? 0
                    withAnimation { position = items[index >= items.count - 3 ? 0 : index + 1].id }
                }
            }
        }
    }
}

private struct WinterRequestLetter: View {
    let item: BookRequestDTO
    let busy: Bool
    let promoted: Bool
    let promote: () -> Void
    let vote: () -> Void
    let blocked: () -> Void
    @State private var expanded = false
    private var tint: Color { item.allowsVote ? Color(hex: 0x935200) : item.isAcquired ? Winter.pine : Winter.red }
    private var line: Color { Color(hex: 0xEADAC2) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            letter(full: false)
            Divider()
            if item.allowsVote && !promoted { promotion }
            actions
        }
        .padding(12).background(LinearGradient(colors: [.white, Color(hex: 0xFFFAF0)],
            startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(promoted ? Color(hex: 0xE0A83C) : line, lineWidth: promoted ? 2 : 1) }
        .sheet(isPresented: $expanded) {
            NavigationStack {
                ScrollView { VStack { letter(full: true); actions }.padding() }
                    .background(Winter.paper).navigationTitle(WinterL10n.text("rq.detail"))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button(L10n.commonClose) { expanded = false } }
            }.foregroundStyle(Winter.ink).buttonStyle(.plain).presentationDetents([.medium, .large])
        }
    }

    private func letter(full: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    if promoted {
                        Label(ShopL10n.text("pin.on"), systemImage: "crown.fill")
                            .font(Winter.sans(12, bold: true)).foregroundStyle(Color(hex: 0x583410))
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(LinearGradient(colors: [Color(hex: 0xFFE6A9), Color(hex: 0xF4C36E)],
                                startPoint: .leading, endPoint: .trailing), in: Capsule())
                            .accessibilityIdentifier("request.promoted." + item.id)
                    }
                    Text(WinterL10n.text(item.allowsVote ? "rq.pending" : item.isAcquired ? "rq.acquired" : "rq.rejected"))
                        .font(Winter.sans(12, bold: true)).foregroundStyle(tint)
                        .padding(.horizontal, 10).padding(.vertical, 4).background(tint.opacity(0.1), in: Capsule())
                    Text(item.title).font(Winter.title(19).bold()).lineLimit(full ? nil : 3)
                    Text(item.author).font(Winter.sans(14)).foregroundStyle(Color(hex: 0x526780))
                    if full && !item.isbn.isEmpty { Text(String(format: WinterL10n.text("rq.isbn"), item.isbn)) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                if let id = item.fulfilledBookID, let url = item.fulfilledCoverURL {
                    NavigationLink { BookDetailDestination(bookIDString: id) } label: {
                        EKitapligimRemoteCover(urlString: url, title: item.title, contentMode: .fit)
                            .frame(width: 75, height: 107).clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                } else {
                    WinterArtwork(name: "ny_pul_\(Winter.artIndex(item.id, count: 6))", focus: 0.5)
                        .padding(5).frame(width: 60, height: 76).background(.white).border(line).rotationEffect(.degrees(6))
                }
            }
            HStack(spacing: 6) {
                MemberProfileLink(memberID: item.userId) {
                    Label(item.requestedBy, systemImage: "person.crop.circle.fill")
                }
                if item.createdAt > 0 {
                    Text(Date(timeIntervalSince1970: TimeInterval(item.createdAt)), format: .dateTime.day().month().year())
                }
                Spacer(minLength: 0)
                if !full {
                    Button { expanded = true } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right").frame(width: 44, height: 44)
                    }.accessibilityLabel(WinterL10n.text("rq.detail"))
                }
            }.font(Winter.sans(12)).frame(minHeight: 46)
        }
    }

    private var promotion: some View {
        Button(action: promote) {
            Label(ShopL10n.text("pin.action"), systemImage: "crown.fill")
                .font(Winter.sans(13, bold: true)).foregroundStyle(Color(hex: 0x7A4A00))
                .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 44)
                .background(Color(hex: 0xFFF3D6), in: Capsule())
                .contentShape(Capsule())
        }.disabled(busy).accessibilityIdentifier("request.promote." + item.id)
    }

    private var actions: some View {
        HStack(spacing: 6) {
            Label(WinterL10n.count("rq.votes", item.voteCount), systemImage: "heart")
                .font(Winter.sans(13)).frame(maxWidth: .infinity, alignment: .leading)
            if item.allowsVote {
                Button { expanded = false; vote() } label: { callToAction("rq.vote", "heart", Winter.red) }.disabled(busy)
            } else if let id = item.fulfilledBookID {
                NavigationLink { BookDetailDestination(bookIDString: id) } label: {
                    callToAction("rq.open", "arrow.right", Winter.pine)
                }
            }
            if let id = Int(item.id) {
                UGCSafetyMenu(type: .bookRequest, contentID: id, userID: item.userId, onBlocked: blocked)
            }
        }
    }

    private func callToAction(_ key: String, _ icon: String, _ color: Color) -> some View {
        Label(WinterL10n.text(key), systemImage: icon).font(Winter.sans(12)).foregroundStyle(color)
            .padding(.horizontal, 10).padding(.vertical, 8)
            .overlay { Capsule().strokeBorder(color.opacity(0.45)) }.frame(minHeight: 44)
    }
}

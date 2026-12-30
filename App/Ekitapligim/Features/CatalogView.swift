import SwiftUI
import EkitapligimCore

@MainActor
struct CatalogView: View {
    @EnvironmentObject private var container: AppContainer
    let onOpenMenu: (() -> Void)?
    let embeddedInNavigationStack: Bool
    let hostsAudioNavigation: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title2) private var heroTitleSize: CGFloat = 25
    @ScaledMetric(relativeTo: .caption2) private var heroEyebrowSize: CGFloat = 11
    @State private var editorialSpotlight: BookDTO?
    @Environment(\.winter) private var winter
    @State private var heroExpanded = true
    @FocusState private var winterSearchFocused: Bool
    @State private var showingReadingHelp = false
    @State private var books: [BookDTO] = []
    @State private var categories: [ForumDTO] = BookCategoryCatalog.sorted(BookCategoryCatalog.defaults)
    @State private var query = ""
    @State private var searchPage: CatalogSearchPageDTO?
    @State private var submittedQuery: String?
    @State private var failedRequest: CatalogQuery?

    private var searchTerm: String? { requestIdentity.query }
    private var requestIdentity: CatalogQuery {
        CatalogQuery(text: query, filters: filters, selection: winter ? selection : CatalogSelection())
    }
    private var homeSearchRequested: Bool {
        winter && hostsAudioNavigation && container.isCatalogSearchPresented
    }
    private var compactSearch: Bool { winter && (homeSearchRequested || winterSearchFocused || searchTerm != nil) }
    private var hasSearchBarHeader: Bool { winter && hostsAudioNavigation && (homeSearchRequested || winterSearchFocused) }
    private var typing: Bool {
        guard searchTerm != nil, requestIdentity.usesIndex else { return false }
        return winter ? winterSearchFocused : container.isCatalogSearchPresented && submittedQuery != searchTerm
    }
    private var tooShort: Bool { requestIdentity.tooShort }
    @State private var filters = CatalogFilters()
    @State private var selection = CatalogSelection()
    private var displayedBooks: [BookDTO] {
        winter && !requestIdentity.usesIndex ? selection.serverResults(books) : books
    }
    @State private var currentPage = 1
    @State private var lastPage = 1
    @State private var totalBooks = 0
    @State private var isLoading = true
    @State private var isRefreshing = false
    @State private var isLoadingMore = false
    @State private var loadGeneration = UUID()
    @State private var loadedRequest: CatalogQuery?
    @State private var showingFilters = false
    @State private var preview: BookDTO?
    @State private var pendingBook: String?
    @State private var detailID: String?
    @State private var directoryItem: DirectoryItemDTO?
    @State private var pickingCategory = false
    @State private var errorMessage: String?
    @State private var retryResetsResults = true
    @AppStorage("catalog.displayMode") private var displayModeRawValue = CatalogDisplayMode.grid.rawValue

    init(initialCategoryID: String = "", initialOrder: String = "latest", embeddedInNavigationStack: Bool = false,
         hostsAudioNavigation: Bool = false,
         onOpenMenu: (() -> Void)? = nil) {
        self.onOpenMenu = onOpenMenu
        self.embeddedInNavigationStack = embeddedInNavigationStack
        self.hostsAudioNavigation = hostsAudioNavigation
        _filters = State(initialValue: CatalogFilters(categoryID: initialCategoryID, order: initialOrder))
    }

    private var displayMode: CatalogDisplayMode {
        CatalogDisplayMode(rawValue: displayModeRawValue) ?? .grid
    }

    private var selectedCategoryTitle: String {
        guard !filters.categoryID.isEmpty else { return L10n.catalogFilterAllCategories }
        return categories.first(where: { $0.id == filters.categoryID })?.title ?? L10n.catalogFilterAllCategories
    }

    private var formattedTotalBooks: String {
        loadedRequest == requestIdentity ? EKitapligimFormat.count(totalBooks) : "—"
    }

    var body: some View {
        Group {
            if embeddedInNavigationStack { catalogContent }
            else { NavigationStack { catalogContent } }
        }
    }

    private var catalogContent: some View {
            ZStack {
                if winter { Winter.paper.ignoresSafeArea() }
                else { EKitapligimPageBackground() }
                ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 18) {
                        if winter {
                            winterIntro(proxy).id("catalog.intro")
                            if !typing {
                                winterGenres
                                winterHeader.id("catalog.tools")
                            }
                        } else {
                            if searchTerm == nil { catalogHero }
                            if typing { searchFeedback }
                            else { categoryChips }
                        }
                        if !typing { results }
                    }
                    .padding(.horizontal, winter ? 10 : 16)
                    .padding(.bottom, 28)
                    .floatingLauncherClearance()

                }
                .refreshable { await load(reset: true) }
                .scrollDismissesKeyboard(typing ? .never : .automatic)
                .accessibilityIdentifier("catalog.scroll")
                .onChange(of: homeSearchRequested) { _, active in
                    if active && !winterSearchFocused { proxy.scrollTo("catalog.intro", anchor: .top) }
                }
                .onChange(of: winterSearchFocused) { _, focused in
                    if winter && hostsAudioNavigation { container.isCatalogSearchPresented = focused }
                    if focused { proxy.scrollTo("catalog.intro", anchor: .top) }
                }
                }
            }
            .navigationTitle(L10n.catalogTitle)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .top, spacing: 0) {
                if hasSearchBarHeader { WinterHomeBar(onOpenMenu: onOpenMenu) }
            }
            .preference(key: AILauncherHiddenKey.self, value: typing || winterSearchFocused)
            .toolbar(hasSearchBarHeader ? .hidden : .visible, for: .navigationBar)
            .toolbarBackground(winter ? Winter.navy : Color(red: 251 / 255, green: 254 / 255, blue: 254 / 255), for: .navigationBar)
            .toolbarBackground(winter ? .visible : .automatic, for: .navigationBar)
            .toolbarColorScheme(winter ? .dark : nil, for: .navigationBar)
            .modifier(CatalogClassicSearch(winter: winter, query: $query, presented: $container.isCatalogSearchPresented))
            .tint(EKitapligimPalette.teal)
            .toolbar {
                if !winter || dynamicTypeSize.isAccessibilitySize {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            displayModeRawValue = displayMode.toggled.rawValue
                        } label: {
                            Image(systemName: displayMode == .list ? "square.grid.2x2" : "list.bullet")
                                .foregroundStyle(winter ? Winter.gold : EKitapligimPalette.teal)
                        }
                        .accessibilityLabel(displayMode == .list ? L10n.catalogShowGrid : L10n.catalogShowList)
                        .accessibilityIdentifier("catalog.displayMode")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showingFilters = true } label: {
                            Image(systemName: filters.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                                .foregroundStyle(winter ? Winter.gold : EKitapligimPalette.teal)
                        }
                        .accessibilityLabel(L10n.catalogFiltersTitle)
                        .accessibilityIdentifier("catalog.filters")
                    }
                }
                if let onOpenMenu {
                    EKitapligimMenuToolbarItem(action: onOpenMenu)
                }
            }
            .audioPageNavigation(enabled: hostsAudioNavigation)
            .task {
                async let editorRequest: Void = loadEditorSelection()
                async let categoryRequest: Void = loadCategories()
                await categoryRequest
                await editorRequest
            }
            .alert(HomeRefreshL10n.text("catalog.help"), isPresented: $showingReadingHelp) {
                Button(L10n.commonClose, role: .cancel) { }
            } message: { Text(HomeRefreshL10n.text("catalog.helpBody")) }
            .onSubmit(of: .search) { if !winter { submitSearch(query) } }
            .task(id: requestIdentity) { await updateResults() }
            .navigationDestination(item: $detailID) { id in BookDetailDestination(bookIDString: id) }
            .navigationDestination(isPresented: Binding(get: { directoryItem != nil }, set: { if !$0 { directoryItem = nil } })) {
                if let directoryItem, let kind = DirectoryKind(rawValue: directoryItem.kind) {
                    DirectoryBooksView(kind: kind, item: directoryItem)
                }
            }
            .fullScreenCover(item: $preview, onDismiss: {
                detailID = pendingBook
                pendingBook = nil
            }) { book in
                WinterBookPreview(book: book, close: { preview = nil }) { pendingBook = book.id; preview = nil }
            }
            .sheet(isPresented: $pickingCategory) {
                NavigationStack {
                    ScrollView {
                        WinterCategories(categories: categories, selected: Binding(get: { filters.categoryID }, set: { id in
                            filters.categoryID = id
                            pickingCategory = false
                        })).padding(14)
                    }
                    .navigationTitle(WinterL10n.text("cat.all"))
                    .toolbarBackground(Winter.navy, for: .navigationBar)
                    .toolbarBackground(.visible, for: .navigationBar)
                    .toolbarColorScheme(.dark, for: .navigationBar)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L10n.commonClose) { pickingCategory = false } } }
                }
            }
            .sheet(isPresented: $showingFilters) {
                if winter {
                    WinterCatalogFilters(categories: categories, query: query, category: filters.categoryID,
                                         length: selection.length) { text, category, length in
                        query = text
                        filters.categoryID = category
                        selection.length = length
                        showingFilters = false
                    }
                } else {
                    CatalogFiltersView(filters: filters, categories: categories) { updated in
                        filters = updated
                        showingFilters = false
                    }
                }
            }
    }

    private func winterIntro(_ proxy: ScrollViewProxy) -> some View {
        let count = [totalBooks > 0 ? WinterL10n.count("feed.books", totalBooks) : "",
                     categories.isEmpty ? "" : WinterL10n.count("cat.categories", categories.count)]
            .filter { !$0.isEmpty }.joined(separator: "   ◆   ")
        return WinterScene(art: "ny_kutuphane_1080", kicker: count, title: WinterL10n.text("cat.discover"),
                           accent: WinterL10n.text("cat.discoverEnd"), subtitle: "", aspect: 2.32,
                           compact: compactSearch) {
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass").font(.system(size: 14, weight: .semibold)).accessibilityHidden(true)
                TextField(WinterL10n.text("cat.hint"), text: $query)
                    .focused($winterSearchFocused).font(Winter.sans(14))
                    .task(id: homeSearchRequested) {
                        // The Home shortcut mounts a new navigation stack. Wait until the
                        // field is attached before requesting first responder on that stack.
                        guard homeSearchRequested, !winterSearchFocused else { return }
                        do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
                        guard !Task.isCancelled, homeSearchRequested, !winterSearchFocused,
                              container.selectedTab == .catalog, container.presentedRoute == nil else { return }
                        winterSearchFocused = true
                    }
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                    .submitLabel(.search).accessibilityIdentifier("catalog.search")
                    .multilineTextAlignment(.leading)
                    .onSubmit { submitSearch(query) }
                // Keep the editor and its clear target at fixed widths throughout editing.
                // In particular, clearing must not resize the active iPad text field.
                ZStack {
                    if !query.isEmpty {
                        Button {
                            query = ""
                            submittedQuery = nil
                            if !winterSearchFocused { winterSearchFocused = true }
                        } label: {
                            Image(systemName: "xmark").font(.system(size: 17, weight: .medium))
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .accessibilityLabel(WinterL10n.text("cat.clearSearch"))
                        .accessibilityIdentifier("catalog.clear")
                    }
                }
                .frame(width: 44, height: 44)
                Button {
                    if tooShort || searchTerm == nil { winterSearchFocused = true }
                    else { submitSearch(query) }
                    proxy.scrollTo("catalog.intro", anchor: .top)
                } label: {
                    Image(systemName: "arrow.right").font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white).frame(width: 44, height: 44)
                        .background(Winter.red, in: Circle())
                }.accessibilityLabel(L10n.catalogSearchPrompt).accessibilityIdentifier("catalog.submit")
            }.foregroundStyle(Winter.ink).padding(.leading, 14).padding(.trailing, 4)
                .frame(minHeight: 54).background(Color(hex: 0xFFF9ED), in: Capsule())
                .overlay { Capsule().strokeBorder(Winter.gold).allowsHitTesting(false) }.environment(\.colorScheme, .light)
            if typing {
                searchFeedback
            } else if !compactSearch {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { winterLinks }.fixedSize()
                    VStack(spacing: 0) { winterLinks }
                }.font(Winter.sans(12, bold: true)).foregroundStyle(Winter.gold)
            }
        }.padding(.top, 11).buttonStyle(.plain)
    }

    @ViewBuilder private var winterLinks: some View {
        Button(WinterL10n.text("cat.random")) {
            if let book = displayedBooks.randomElement() ?? editorialSpotlight { detailID = book.id }
            else { pickingCategory = true }
        }.frame(minHeight: 44)
        Button(WinterL10n.text("cat.advanced")) { showingFilters = true }.frame(minHeight: 44)
        Button(WinterL10n.text("cat.help")) { showingReadingHelp = true }.frame(minHeight: 44)
    }

    private func submitSearch(_ value: String) {
        let term = loadedRequest == requestIdentity ? searchPage?.corrected ?? value : value
        query = term
        submittedQuery = CatalogSearchText.term(term)
        winterSearchFocused = false
    }

    private func updateResults() async {
        let target = requestIdentity
        if submittedQuery != target.query { submittedQuery = nil }
        guard !tooShort, loadedRequest != target else { return }
        if target.query != nil {
            do { try await Task.sleep(for: .milliseconds(280)) } catch { return }
        }
        guard !Task.isCancelled, target == requestIdentity else { return }
        await load(reset: true)
    }

    @ViewBuilder private var searchFeedback: some View {
        if tooShort {
            searchNotice(WinterL10n.text("cat.minQuery"))
        } else if loadedRequest == requestIdentity, let searchPage {
            if books.isEmpty && searchPage.authors.isEmpty && searchPage.publishers.isEmpty && searchPage.corrected == nil {
                searchNotice(L10n.catalogEmptyTitle)
            } else {
                suggestions(searchPage, includesBooks: true)
            }
        } else if failedRequest == requestIdentity, errorMessage != nil {
            Button { retryFailedLoad() } label: {
                Label(L10n.commonRetry, systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity, minHeight: 48)
            }.foregroundStyle(Winter.ink).background(.white, in: RoundedRectangle(cornerRadius: 14))
                .accessibilityIdentifier("catalog.retry")
        } else {
            ProgressView().tint(Winter.pine).frame(maxWidth: .infinity, minHeight: 48)
                .background(.white, in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private func searchNotice(_ message: String) -> some View {
        Text(message).font(Winter.sans(14)).foregroundStyle(Winter.ink)
            .padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 48)
            .background(.white, in: RoundedRectangle(cornerRadius: 14))
    }

    private func suggestions(_ page: CatalogSearchPageDTO, includesBooks: Bool) -> some View {
        CatalogSuggestionsPanel(matches: page, term: searchTerm ?? "", includesBooks: includesBooks,
                                submit: submitSearch, openBook: { id in
            winterSearchFocused = false
            detailID = id
        }, openDirectory: { item in
            winterSearchFocused = false
            directoryItem = item
        })
    }

    @ViewBuilder private var results: some View {
        if tooShort {
            searchNotice(WinterL10n.text("cat.minQuery"))
        } else if loadedRequest == requestIdentity || failedRequest == requestIdentity {
            if let searchPage, loadedRequest == requestIdentity,
               searchPage.corrected != nil || !searchPage.authors.isEmpty || !searchPage.publishers.isEmpty {
                suggestions(searchPage, includesBooks: false)
            }
            if isRefreshing { ProgressView() }
            catalogBookArea
            loadMoreButton
        } else {
            ProgressView().tint(EKitapligimPalette.teal).frame(maxWidth: .infinity).padding(.vertical, 4)
        }
    }

    private var winterGenres: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button { pickingCategory = true } label: {
                    Label(WinterL10n.text("cat.all"), systemImage: "square.grid.2x2")
                        .font(Winter.title(14).bold()).padding(.horizontal, 12).frame(minHeight: 46)
                        .foregroundStyle(filters.categoryID.isEmpty ? Winter.cream : Winter.ink)
                        .background(filters.categoryID.isEmpty ? Winter.navy : Winter.cream, in: RoundedRectangle(cornerRadius: 12))
                }.accessibilityIdentifier("catalog.categories")
                ForEach(categories) { forum in
                    let selected = filters.categoryID == forum.id
                    Button {
                        filters.categoryID = forum.id
                    } label: {
                        Text(forum.title).font(Winter.title(14).bold()).foregroundStyle(selected ? Winter.cream : Winter.ink)
                            .padding(.leading, 12).padding(.trailing, selected ? 12 : 48).frame(minHeight: 46)
                            .background {
                                if !selected, UIImage(named: "ny_genre_id_" + forum.id) != nil {
                                    WinterArtwork(name: "ny_genre_id_" + forum.id, focus: 1)
                                        .overlay(LinearGradient(colors: [Winter.cream, Winter.cream.opacity(0.94), .clear],
                                                                startPoint: .leading, endPoint: .trailing))
                                } else { selected ? Winter.navy : Winter.cream }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Winter.edge) }
                    }.accessibilityAddTraits(selected ? .isSelected : [])
                }
            }.buttonStyle(.plain)
        }
    }

    private var winterHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: "bookmark.fill").font(.title).foregroundStyle(Winter.red)
                    .overlay(Image(systemName: "star.fill").font(.caption2).foregroundStyle(Winter.gold))
                    .offset(y: -7)
                Group {
                    if !query.isEmpty { Text(WinterL10n.text("cat.results")) }
                    else if !filters.categoryID.isEmpty { Text(selectedCategoryTitle) }
                    else {
                        Text(WinterL10n.text("cat.first") + " ")
                          + Text(WinterL10n.text("cat.tail")).font(Winter.title(19, italic: true)).foregroundColor(Winter.gold)
                    }
                }.font(Winter.title(19).bold()).fixedSize(horizontal: false, vertical: true)
                Text(formattedTotalBooks).font(Winter.sans(12, bold: true)).foregroundStyle(Winter.gold)
                    .padding(.horizontal, 8).padding(.vertical, 3).overlay { Capsule().strokeBorder(Winter.edge) }
                Spacer(minLength: 0)
            }.accessibilityElement(children: .contain).accessibilityIdentifier("catalog.scenicHero")
            if dynamicTypeSize.isAccessibilitySize {
                orderMenu
            } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { filterButton; orderMenu; displayControls }.fixedSize()
                HStack(spacing: 6) { filterButton.labelStyle(.iconOnly); orderMenu; displayControls }
                    .fixedSize()
                VStack { HStack { filterButton; displayControls }; orderMenu }
            }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain).foregroundStyle(Winter.cream).padding(10)
        .background {
            GeometryReader { proxy in
                ZStack(alignment: .topTrailing) {
                    LinearGradient(colors: [Color(hex: 0x051325), Color(hex: 0x102E4C), Color(hex: 0x031329)],
                                   startPoint: .leading, endPoint: .trailing)
                    WinterArtwork(name: "ny_stars").opacity(0.38)
                    Image("ny_kalem_990").resizable().scaledToFit().frame(width: min(proxy.size.width * 0.38, 205))
                        .blendMode(.screen).padding(.trailing, 10).padding(.top, 8).accessibilityHidden(true)
                }.compositingGroup()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18)).padding(.top, 10)
    }

    private var filterButton: some View {
        Button { showingFilters = true } label: {
            Label(WinterL10n.text("cat.filter"), systemImage: "slider.horizontal.3")
                .font(Winter.sans(12, bold: true)).padding(.horizontal, 10).frame(minWidth: 44, minHeight: 45)
                .foregroundStyle(Winter.ink).background(Winter.gold, in: RoundedRectangle(cornerRadius: 11))
        }.accessibilityIdentifier("catalog.filters")
    }

    private var orderMenu: some View {
        Picker(L10n.catalogFilterOrder, selection: $selection.order) {
            ForEach(CatalogSelection.Order.allCases, id: \.rawValue) { value in
                Text(WinterL10n.text(requestIdentity.usesIndex && value == .latest ? "cat.sort.relevance" : "cat.sort." + value.rawValue)).tag(value)
            }
        }.pickerStyle(.menu).font(Winter.sans(12, bold: true)).tint(Winter.cream)
            .frame(maxWidth: .infinity, minHeight: 45).background(Color(hex: 0x112E49), in: RoundedRectangle(cornerRadius: 11))
            .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(Color(hex: 0x546680)) }
    }

    @ViewBuilder private var displayControls: some View {
        Button { displayModeRawValue = displayMode.toggled.rawValue } label: {
            HStack(spacing: 0) {
                displayIcon("square.grid.2x2.fill", selected: displayMode == .grid)
                displayIcon("list.bullet", selected: displayMode == .list)
            }.padding(3).background(Color(hex: 0x112E49), in: RoundedRectangle(cornerRadius: 11))
                .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(Color(hex: 0x546680)) }
        }.accessibilityLabel(displayMode == .list ? L10n.catalogShowGrid : L10n.catalogShowList)
            .accessibilityIdentifier("catalog.displayMode")
        if container.assistantModel.bootstrap?.enabled != false {
            Button { container.open(route: .aiAssistant(bookID: nil)) } label: {
                Image("ny_assistant_avatar").resizable().scaledToFit().frame(width: 34, height: 34)
                    .padding(2).background(Winter.cream, in: Circle()).frame(width: 44, height: 44)
            }.accessibilityLabel(AIL10n.text("title"))
        }
    }

    private func displayIcon(_ symbol: String, selected: Bool) -> some View {
        Image(systemName: symbol).frame(width: 34, height: 39).foregroundStyle(selected ? Winter.ink : Winter.gold)
            .background(selected ? Winter.cream : .clear, in: RoundedRectangle(cornerRadius: 9))
    }

    private var catalogHero: some View {
        Group {
            if heroExpanded && !dynamicTypeSize.isAccessibilitySize && query.isEmpty {
                CatalogHeroColumns {
                    catalogHeroCopy
                    ZStack { catalogSpotlight }
                }
            } else {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(filters.categoryID.isEmpty ? HomeRefreshL10n.text("catalog.title") : selectedCategoryTitle)
                            .font(winter ? Winter.title(19) : .system(.title3, design: .serif, weight: .bold))
                            .foregroundStyle(winter ? Winter.cream : EKitapligimPalette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(L10n.catalogHeroBookCount(formattedTotalBooks))
                            .font(.caption).foregroundStyle(winter ? Winter.gold : EKitapligimPalette.tealDark)
                    }
                    Spacer(minLength: 0)
                    if !dynamicTypeSize.isAccessibilitySize {
                        Button { heroExpanded = true } label: {
                            Image(systemName: "arrow.up.and.down")
                                .foregroundStyle(winter ? Winter.gold : EKitapligimPalette.teal)
                                .frame(width: 48, height: 48)
                        }.accessibilityLabel(HomeRefreshL10n.text("catalog.expand"))
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if winter {
                WinterArtwork(name: "ny_bogaz", focus: 0.67)
                    .overlay(LinearGradient(colors: [Winter.night.opacity(0.98), Winter.night.opacity(0.82), Winter.night.opacity(0.29)],
                                            startPoint: .leading, endPoint: .trailing))
            } else {
                classicCatalogBackground
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder((winter ? Winter.edge : Color(hex: 0xDCE5DF)).opacity(0.8))
        }
        .shadow(color: Color(hex: 0x294F4C).opacity(0.06), radius: 14, y: 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("catalog.scenicHero")
    }

    private var classicCatalogBackground: some View {
        GeometryReader { geometry in
            Image(ModernCatalogArtwork.asset(categoryID: filters.categoryID))
                .resizable().scaledToFill()
                .frame(width: geometry.size.width, height: geometry.size.height, alignment: .trailing)
                .clipped()
                .overlay {
                    LinearGradient(stops: [
                        .init(color: Color(hex: 0xFFFAF2).opacity(0.98), location: 0),
                        .init(color: Color(hex: 0xFFFAF2).opacity(0.90), location: 0.36),
                        .init(color: Color(hex: 0xFFFAF2).opacity(0.40), location: 0.64),
                        .init(color: Color(hex: 0xFFFAF2).opacity(0.04), location: 1)
                    ], startPoint: .leading, endPoint: .trailing)
                }
        }
        .accessibilityHidden(true)
    }

    private var catalogHeroCopy: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(HomeRefreshL10n.text("catalog.eyebrow"))
                .font(.system(size: heroEyebrowSize, weight: .semibold)).tracking(0.9)
                .foregroundStyle(winter ? Winter.gold : Color(hex: 0x236673))
                .fixedSize(horizontal: false, vertical: true)
            catalogHeroTitle
                .font(winter ? Winter.title(25) : .system(size: heroTitleSize, weight: .medium, design: .serif))
                .foregroundStyle(winter ? Winter.cream : Color(hex: 0x173F4B))
                .lineSpacing(1)
            Text(HomeRefreshL10n.text("catalog.subtitle"))
                .font(.caption).foregroundStyle(winter ? Winter.mist : Color(hex: 0x4D6D78))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            catalogHeroActions
        }
        .frame(maxWidth: 440, alignment: .leading)
    }

    @ViewBuilder private var catalogHeroTitle: some View {
        if winter && filters.categoryID.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text(HomeRefreshL10n.text("catalog.title.lead"))
                Text(HomeRefreshL10n.text("catalog.title.emphasis"))
                    .font(Winter.title(25, italic: true)).foregroundStyle(Winter.gold)
            }
            .tracking(-0.65).fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
        } else if filters.categoryID.isEmpty {
            (Text(HomeRefreshL10n.text("catalog.title.lead"))
                + Text("\n")
                + Text(HomeRefreshL10n.text("catalog.title.emphasis"))
                    .italic().foregroundColor(Color(hex: 0x237785)))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(HomeRefreshL10n.text("catalog.title"))
        } else {
            Text(selectedCategoryTitle)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var catalogHeroActions: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { heroExpanded = false } label: {
                Label(HomeRefreshL10n.text("catalog.explore"), systemImage: "book.pages")
                    .font(.caption.weight(.bold)).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 13).padding(.vertical, 10).frame(minHeight: 44)
                    .background(winter ? Winter.red : Color(hex: 0x205865), in: Capsule())
                    .overlay { Capsule().strokeBorder(.white.opacity(0.18)) }
            }.buttonStyle(.plain)
            Button { showingReadingHelp = true } label: {
                Label(HomeRefreshL10n.text("catalog.help"), systemImage: "questionmark.circle")
                    .font(.caption.weight(.semibold)).foregroundStyle(Color(hex: 0x205865))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 13).padding(.vertical, 10).frame(minHeight: 44)
                    .background(.white.opacity(0.92), in: Capsule())
            }.buttonStyle(.plain)
        }
    }

    @ViewBuilder private var catalogSpotlight: some View {
        if let book = editorialSpotlight {
            NavigationLink { BookDetailDestination(bookIDString: book.id) } label: {
                VStack(spacing: 0) {
                    EKitapligimRemoteCover(urlString: book.coverUrl, title: book.title, author: book.author)
                        .aspectRatio(2.0 / 3.0, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .strokeBorder(.white.opacity(0.14))
                        }
                    Text(book.title)
                        .font(.system(size: 9, weight: .medium, design: .serif))
                        .foregroundStyle(Color(hex: 0xF4EAD5))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .padding(.horizontal, 2)
                        .padding(.top, 3)
                }
                .padding(.horizontal, 7)
                .padding(.top, 7)
                .padding(.bottom, 3)
                .background {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: 0x31575A), Color(hex: 0x173B40)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(.white.opacity(0.28))
                }
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(.white.opacity(0.14))
                        .frame(width: 2)
                        .padding(.leading, 3)
                        .padding(.vertical, 8)
                }
                .shadow(color: Color(hex: 0x102D32).opacity(0.28), radius: 12, x: 5, y: 12)
                .rotation3DEffect(.degrees(-6), axis: (x: 0, y: 1, z: 0), perspective: 0.3)
                .rotationEffect(.degrees(-3))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(book.title)
            .accessibilityValue(book.author)
            .accessibilityIdentifier("catalog.editorialSpotlight")
        } else {
            // Reserve the book column while the real editorial selection loads.
            Color.clear
                .aspectRatio(2.0 / 3.0, contentMode: .fit)
                .accessibilityHidden(true)
        }
    }

    private func loadEditorSelection() async {
        guard let loaded = try? await container.homeEditorial.books(), !Task.isCancelled else { return }
        editorialSpotlight = HomeEditorialSelection.select(from: loaded, retaining: editorialSpotlight?.id)
    }

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                CatalogCategoryChip(
                    title: L10n.catalogFilterAllChip,
                    countLabel: filters.categoryID.isEmpty && totalBooks > 0 ? EKitapligimFormat.count(totalBooks) : nil,
                    isSelected: filters.categoryID.isEmpty
                ) {
                    filters.categoryID = ""
                }
                ForEach(categories) { forum in
                    CatalogCategoryChip(
                        title: forum.title,
                        countLabel: forum.threadCount.flatMap { $0 > 0 ? EKitapligimFormat.count($0) : nil },
                        isSelected: filters.categoryID == forum.id
                    ) {
                        filters.categoryID = forum.id
                        traceCatalog("category-selected")
                    }
                    .accessibilityIdentifier("catalog.category.\(forum.id)")
                }
            }
        }
        .accessibilityIdentifier("catalog.categories")
    }

    @ViewBuilder
    private var catalogBookArea: some View {
        if let message = errorMessage, books.isEmpty {
            VStack(spacing: 12) {
                ContentUnavailableView(
                    L10n.catalogUnavailableTitle,
                    systemImage: "wifi.exclamationmark",
                    description: Text(message)
                )
                Button { retryFailedLoad() } label: {
                    Label(L10n.commonRetry, systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white).padding(.horizontal, 20).padding(.vertical, 12)
                        .frame(minHeight: 48)
                        .background(EKitapligimPalette.teal, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("catalog.retry")
            }
            .frame(minHeight: 220)
        } else if displayedBooks.isEmpty && !isLoading && !isRefreshing && loadedRequest == requestIdentity {
            ContentUnavailableView(
                L10n.catalogEmptyTitle,
                systemImage: "magnifyingglass",
                description: Text(L10n.catalogEmptyDescription)
            )
            .frame(minHeight: 220)
        } else {
            if let message = errorMessage {
                EKInlineError(message: message, retryTitle: L10n.commonRetry, retry: retryFailedLoad)
                    .accessibilityIdentifier("catalog.retryInline")
            }
            catalogGridOrList
        }
    }

    @ViewBuilder
    private var catalogGridOrList: some View {
        switch dynamicTypeSize.isAccessibilitySize ? CatalogDisplayMode.list : displayMode {
        case .list:
            ForEach(displayedBooks) { book in
                if winter {
                    WinterCatalogItem(book: book, list: true) { preview = book }
                } else {
                    NavigationLink { BookDetailDestination(bookIDString: book.id) } label: { BookRow(book: book) }
                        .buttonStyle(.plain).accessibilityIdentifier("catalog.book.\(book.id)")
                }
            }
        case .grid:
            let favorites = Set(winter ? container.favoriteBooks.map(\.bookId) : [])
            let downloads = Set(winter ? container.downloadedBooks.map(\.bookId) : [])
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: winter ? 142 : 118, maximum: winter ? 220 : 180), spacing: 14, alignment: .top)],
                spacing: 18
            ) {
                ForEach(displayedBooks) { book in
                    if winter {
                        WinterCatalogItem(book: book, list: false, favorite: favorites.contains(book.id),
                                          downloaded: downloads.contains(book.id)) { preview = book }
                    } else {
                        NavigationLink { BookDetailDestination(bookIDString: book.id) } label: { BookGridItem(book: book) }
                            .buttonStyle(.plain).accessibilityIdentifier("catalog.book.\(book.id)")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var loadMoreButton: some View {
        if currentPage < lastPage, !books.isEmpty {
            EKLoadMoreButton(
                isLoading: isLoadingMore,
                title: L10n.catalogLoadMore,
                loadingTitle: L10n.catalogLoadingMore
            ) {
                Task { await load(reset: false) }
            }
            .padding(.top, 4)
        }
    }

    private func load(reset: Bool) async {
        guard !tooShort, reset || (!isLoadingMore && !isLoading && !isRefreshing && loadedRequest == requestIdentity) else { return }
        traceCatalog("load-start")
        let request = requestIdentity
        let generation = UUID()
        failedRequest = nil
        loadGeneration = generation
        if reset {
            if loadedRequest != request {
                books = []
                currentPage = 1
                lastPage = 1
                totalBooks = 0
                loadedRequest = nil
                searchPage = nil
            }
            isLoadingMore = false
            if books.isEmpty {
                isLoading = true
            } else {
                isRefreshing = true
            }
        } else {
            isLoadingMore = true
        }
        errorMessage = nil
        defer {
            if loadGeneration == generation {
                isLoading = false
                isRefreshing = false
                isLoadingMore = false
            }
        }
        do {
            let page = reset ? 1 : currentPage + 1
            let (result, indexed) = try await container.catalogSearch.results(
                for: request, page: page, firstPage: searchPage, catalog: container.books
            )
            guard request == requestIdentity, loadGeneration == generation, !Task.isCancelled else { return }
            if reset { searchPage = indexed }
            books = reset ? result.books : books + result.books.filter { item in !books.contains(where: { $0.id == item.id }) }
            currentPage = result.currentPage
            lastPage = result.lastPage
            totalBooks = result.totalBooks
            loadedRequest = request
            traceCatalog("load-succeeded")
        } catch {
            guard request == requestIdentity, loadGeneration == generation, !Task.isCancelled else { return }
            failedRequest = request
            retryResetsResults = reset
            errorMessage = L10n.catalogLoadFailed
            traceCatalog("load-failed")
        }
    }

    private func traceCatalog(_ phase: StaticString) {
        #if DEBUG
        let process = ProcessInfo.processInfo
        guard process.arguments.contains("-modern-parity-ui-fixture"),
              process.environment["MODERN_PARITY_CATALOG_FAILURE"] == "1" else { return }
        NSLog("MODERN_CATALOG_PHASE %@ filtered=%d books=%d error=%d",
              String(describing: phase), filters.categoryID.isEmpty ? 0 : 1, books.count, errorMessage == nil ? 0 : 1)
        #endif
    }

    private func retryFailedLoad() {
        let reset = retryResetsResults
        Task { await load(reset: reset) }
    }

    private func loadCategories() async {
        guard let result = try? await container.community.forums() else { return }
        categories = BookCategoryCatalog.sorted(BookCategoryCatalog.merging(live: result.forums))
    }
}

/// Measure wrapped copy at its actual column width instead of falling back to a vertical hero.
private struct CatalogHeroColumns: Layout {
    private let spacing: CGFloat = 14

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let proposedWidth = proposal.width ?? 320
        let width = proposedWidth.isFinite ? max(0, proposedWidth) : 320
        let columns = columnWidths(for: width)
        let copy = subviews[0].sizeThatFits(ProposedViewSize(width: columns.copy, height: nil))
        let book = subviews[1].sizeThatFits(ProposedViewSize(width: columns.book, height: nil))
        return CGSize(width: width, height: max(copy.height, book.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let columns = columnWidths(for: bounds.width)
        subviews[0].place(
            at: CGPoint(x: bounds.minX, y: bounds.midY),
            anchor: .leading,
            proposal: ProposedViewSize(width: columns.copy, height: nil)
        )
        subviews[1].place(
            at: CGPoint(x: bounds.maxX, y: bounds.midY),
            anchor: .trailing,
            proposal: ProposedViewSize(width: columns.book, height: nil)
        )
    }

    private func columnWidths(for width: CGFloat) -> (copy: CGFloat, book: CGFloat) {
        let book = min(154, width * 0.32)
        return (max(0, width - book - spacing), book)
    }
}

private struct CatalogCategoryChip: View {
    @Environment(\.winter) private var winter
    private var activeColor: Color { winter ? Winter.navy : EKitapligimPalette.teal }
    let title: String
    var countLabel: String? = nil
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                if let countLabel {
                    Text(countLabel)
                        .font(.caption2.weight(.heavy))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(isSelected ? Color.white.opacity(0.2) : EKitapligimPalette.tealSoft, in: Capsule())
                }
            }
            .foregroundStyle(isSelected ? Color.white : EKitapligimPalette.ink)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            .background(isSelected ? activeColor : Color.white, in: Capsule())
            .contentShape(Capsule())
            .overlay {
                Capsule().stroke(isSelected ? activeColor : EKitapligimPalette.border)
            }
            .shadow(color: isSelected ? EKitapligimPalette.teal.opacity(0.22) : .clear, radius: 8, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(countLabel.map { L10n.catalogCategoryChip(title, countLabel: $0) } ?? title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

@MainActor
private struct CatalogFiltersView: View {
    @Environment(\.winter) private var winter
    @State private var filters: CatalogFilters
    let categories: [ForumDTO]
    let apply: (CatalogFilters) -> Void

    init(filters: CatalogFilters, categories: [ForumDTO], apply: @escaping (CatalogFilters) -> Void) {
        _filters = State(initialValue: filters)
        self.categories = categories
        self.apply = apply
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.catalogFilterDetails) {
                    TextField(L10n.catalogFilterAuthor, text: $filters.author)
                    TextField(L10n.catalogFilterPublisher, text: $filters.publisher)
                    TextField(L10n.catalogFilterISBN, text: $filters.isbn)
                        .keyboardType(.asciiCapable)
                        .textInputAutocapitalization(.never)
                }
                Section(L10n.catalogFilterCategory) {
                    if winter {
                        WinterCategories(categories: categories, selected: $filters.categoryID)
                    } else {
                    Picker(L10n.catalogFilterCategory, selection: $filters.categoryID) {
                        Text(L10n.catalogFilterAllCategories).tag("")
                        ForEach(categories) { forum in
                            Text(categoryPickerTitle(for: forum)).tag(forum.id)
                        }
                    }
                }
                    }
                Section(L10n.catalogFilterOrder) {
                    Picker(L10n.catalogFilterOrder, selection: $filters.order) {
                        Text(L10n.catalogOrderLatest).tag("latest")
                        Text(L10n.catalogOrderPopular).tag("popular")
                        Text(L10n.catalogOrderRated).tag("rated")
                    }
                    .pickerStyle(.inline)
                }
            }
            .navigationTitle(L10n.catalogFiltersTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.catalogFilterReset) { filters = CatalogFilters() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.catalogFilterApply) { apply(filters) }
                }
            }
        }
    }

    private func categoryPickerTitle(for forum: ForumDTO) -> String {
        if let count = forum.threadCount, count > 0 {
            return L10n.catalogCategoryChip(forum.title, countLabel: EKitapligimFormat.count(count))
        }
        return forum.title
    }
}

private struct CatalogHeroMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.64))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(.white.opacity(0.08))
        }
    }
}

@MainActor
private struct BookRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let book: BookDTO

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        layout {
            CatalogBookCover(book: book)
                .frame(width: 78, height: 116)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .shadow(color: EKitapligimPalette.ink.opacity(0.16), radius: 10, y: 5)
            VStack(alignment: .leading, spacing: 6) {
                UniformCardText(book.title, lines: 2)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(EKitapligimPalette.ink)
                UniformCardText(book.author, lines: 1)
                    .font(.subheadline)
                    .foregroundStyle(EKitapligimPalette.muted)
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 8) { metadata }
                } else {
                    HStack(spacing: 8) { metadata }
                }
                Spacer(minLength: 0)
                HStack {
                    Label((book.rating ?? 0).formatted(.number.precision(.fractionLength(1))), systemImage: "star.fill")
                        .foregroundStyle(EKitapligimPalette.amber)
                        .lineLimit(1)
                        .opacity(hasRating ? 1 : 0)
                        .accessibilityHidden(!hasRating)
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(EKitapligimPalette.teal)
                }.font(.caption.weight(.bold))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(EKitapligimPalette.paper)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(EKitapligimPalette.border)
        }
    }

    @ViewBuilder private var metadata: some View {
        if !dynamicTypeSize.isAccessibilitySize || !book.category.isEmpty {
            UniformCardText(book.category, lines: 1)
                .font(.caption.weight(.semibold))
                .foregroundStyle(EKitapligimPalette.tealDark)
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(EKitapligimPalette.tealSoft, in: Capsule())
                .opacity(book.category.isEmpty ? 0 : 1)
                .accessibilityHidden(book.category.isEmpty)
        }
        if !dynamicTypeSize.isAccessibilitySize || book.pageCount > 1 {
            Text(L10n.catalogBookPageCount(book.pageCount))
                .font(.caption.weight(.semibold)).foregroundStyle(EKitapligimPalette.muted)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                .opacity(book.pageCount > 1 ? 1 : 0)
                .accessibilityHidden(book.pageCount <= 1)
        }
    }

    private var hasRating: Bool { (book.rating ?? 0) > 0 }
}

@MainActor
private struct BookGridItem: View {
    @ScaledMetric(relativeTo: .caption2) private var metadataLineHeight: CGFloat = 14
    let book: BookDTO

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CatalogBookCover(book: book)
                .aspectRatio(2 / 3, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(color: Color.black.opacity(0.18), radius: 12, y: 6)
            UniformCardText(book.title, lines: 2)
                .font(.caption.weight(.bold))
                .foregroundStyle(EKitapligimPalette.ink)
            UniformCardText(book.author, lines: 1)
                .font(.caption2)
                .foregroundStyle(EKitapligimPalette.muted)
            HStack(spacing: 6) {
                if book.pageCount > 1 {
                    Text(L10n.catalogBookPageCount(book.pageCount))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(EKitapligimPalette.tealDark)
                }
                if let rating = book.rating, rating > 0 {
                    HStack(spacing: 2) {
                        Image(systemName: "star.fill")
                        Text(rating.formatted(.number.precision(.fractionLength(1))))
                    }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(EKitapligimPalette.amber)
                }
            }
            .frame(minHeight: metadataLineHeight, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

@MainActor
private struct CatalogBookCover: View {
    @EnvironmentObject private var container: AppContainer
    let book: BookDTO

    private var isFavorite: Bool {
        container.libraryItems.first(where: { $0.bookId == book.id })?.isFavoriteItem ?? false
    }

    private var isDownloaded: Bool {
        if container.libraryItems.first(where: { $0.bookId == book.id })?.isDownloaded == true {
            return true
        }
        if case .downloaded = container.downloadManager.states[book.id] {
            return true
        }
        return container.downloadManager.localFile(for: book.id) != nil
    }

    var body: some View {
        ZStack {
            BookCover(book: book)

            if isFavorite {
                Image(systemName: "heart.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Color.black.opacity(0.46), in: Circle())
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(7)
                    .accessibilityLabel(L10n.libraryFavoriteBadge)
            }


            if book.isPremiumOnly {
                HStack(spacing: 3) {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 9, weight: .bold))
                    Text("PREMIUM")
                        .font(.system(size: 9, weight: .heavy))
                }
                .foregroundStyle(EKitapligimPalette.teal)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.94), in: Capsule())
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .padding(8)
                .accessibilityLabel(L10n.premiumShortTitle)
            }

            if isDownloaded {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(6)
                    .background(EKitapligimPalette.teal, in: Circle())
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(6)
                    .accessibilityLabel(L10n.libraryDownloadedBadge)
            }
        }
    }
}

@MainActor
struct BookCover: View {
    let book: BookDTO

    var body: some View {
        Color.clear
            .overlay {
                EKitapligimRemoteCover(urlString: book.coverUrl, title: book.title, author: book.author)
            }
            .clipped()
            .background(EKitapligimPalette.tealSoft)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityHidden(true)
    }
}

private enum CatalogDisplayMode: String {
    case list
    case grid

    var toggled: CatalogDisplayMode { self == .list ? .grid : .list }
}

private struct CatalogClassicSearch: ViewModifier {
    let winter: Bool
    @Binding var query: String
    @Binding var presented: Bool
    func body(content: Content) -> some View {
        if winter { content }
        else {
            content.searchable(text: $query, isPresented: $presented,
                               placement: .navigationBarDrawer(displayMode: .always), prompt: L10n.catalogSearchPrompt)
        }
    }
}

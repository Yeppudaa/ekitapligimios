import SwiftUI
import EkitapligimCore

/// Validates navigation targets before opening book detail.
@MainActor
struct BookDetailDestination: View {
    let bookIDString: String

    var body: some View {
        if let id = Int(bookIDString), id > 0 {
            BookDetailView(bookID: id)
        } else {
            EKitapligimScreen {
                EKEmptyState(
                    title: L10n.bookDetailOpenFailed,
                    message: L10n.bookDetailInvalidId,
                    systemImage: "exclamationmark.triangle"
                )
            }
        }
    }
}

@MainActor
struct BookDetailView: View {
    @EnvironmentObject private var container: AppContainer
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.winter) private var winter
    @State private var snowRunning = true
    @Environment(\.winterMenu) private var winterMenu
    let bookID: Int

    @StateObject private var loading = BookDetailLoadingModel()
    private var book: BookDTO? { loading.book }
    private var access: ReaderAccessDTO? { loading.access }
    private var similarBooks: [BookDTO] { loading.similarBooks }
    private var isLoading: Bool { loading.isLoading }
    private var errorMessage: String? { loading.errorMessage }
    @State private var downloadStatusMessage: String?
    @State private var exportFileURL: URL?
    @State private var isPreparingDownload = false
    @State private var shelfStatusMessage: String?
    @State private var shelfUpdateFailed = false
    @State private var showingShelfPicker = false
    private var currentShelfState: String {
        guard let item = libraryItem, !["NONE", ""].contains(item.normalizedShelfState) else { return "" }
        return item.displayShelfStateForMenu
    }
    private var isFavorite: Bool { libraryItem?.isFavoriteItem ?? false }
    private var isUpdatingShelf: Bool { container.libraryUpdatingBookIDs.contains(bookID) }
    private var comments: [BookCommentDTO] { loading.comments }
    private var commentsPage: Int { loading.commentsPage }
    private var commentsLastPage: Int { loading.commentsLastPage }
    @State private var commentText = ""
    @FocusState private var isCommentFocused: Bool
    @State private var vote = BookVote()
    @State private var isVoting = false
    @State private var voteMessage: String?
    @State private var isSubmittingComment = false
    private var commentsError: String? { loading.commentsError }
    @State private var showingCommentLoginAlert = false
    @State private var showingDownloadPremiumAlert = false
    @State private var showingReaderLoginAlert = false
    @State private var showingLibraryLoginAlert = false
    @State private var showingReport = false
    @State private var showingReader = false
    @State private var readerOpeningSource = ReaderOpeningSource()
    @State private var readerOpeningSnapshot: ReaderOpeningSnapshot?
    @State private var readerRequestedPremium = false
    @State private var selectedIssueType = "copyright"
    @State private var issueFeedback: String?
    @State private var isSynopsisExpanded = false
    @State private var heroCardWidth: CGFloat = 360
    private let contentSafety = ContentSafety()

    private var isSignedIn: Bool {
        if case .signedIn = container.authState { return true }
        return false
    }

    var body: some View {
        EKitapligimScreen {
            Group {
                if bookID <= 0 {
                    EKEmptyState(
                        title: L10n.bookDetailOpenFailed,
                        message: L10n.bookDetailInvalidId,
                        systemImage: "exclamationmark.triangle"
                    )
                } else if isLoading {
                    EKLoadingState(message: L10n.bookDetailLoading)
                } else if let errorMessage {
                    EKErrorState(title: L10n.bookDetailOpenFailed, message: errorMessage) {
                        Task { await load() }
                    }
                } else if let book {
                    detailContent(book)
                } else {
                    EKErrorState(title: L10n.bookDetailOpenFailed, message: L10n.bookDetailLoadFailed) {
                        Task { await load() }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                LinearGradient(
                    colors: winter ? [Winter.paper, Winter.paper] : [Color(hex: 0xFFFCF4), Color(hex: 0xFBF7EF), Color(hex: 0xF8FBFA), .white],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
        }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(L10n.commonDismiss) { isCommentFocused = false }
                    .accessibilityIdentifier("keyboard-dismiss")
            }
        }
        .toolbarColorScheme(winter ? .dark : nil, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            if winter { winterTopBar }
            else { androidBookTopBar }
        }
        .task(id: bookID) { await load() }
        .task(id: VoteVisit(bookID: bookID, session: container.sessionRevision)) {
            vote = BookVote()
            voteMessage = nil
            await loadVote()
        }
        .onDisappear {
            isCommentFocused = false
            loading.cancel()
        }
        .fullScreenCover(isPresented: $showingReader, onDismiss: {
            readerOpeningSnapshot = nil
            if readerRequestedPremium {
                readerRequestedPremium = false
                container.open(route: .premium)
            }
        }) {
            if let book {
                ReaderOpeningPresentation(book: book, snapshot: $readerOpeningSnapshot, onCancel: cancelReaderOpening) {
                    ReaderView(book: book, onPremium: {
                        readerRequestedPremium = true
                        showingReader = false
                    })
                }
            }
        }
        .onChange(of: container.authState) { previous, current in
            if case .signedIn(let old) = previous, case .signedIn(let new) = current,
               old.belongsToSameAccount(as: new) { return }
            if showingReader { cancelReaderOpening() }
        }
        .sheet(isPresented: $showingReport) {
            ReportContentView(kind: .book(bookID: bookID), initialType: selectedIssueType) { success in
                if success {
                    issueFeedback = L10n.bookDetailIssueSubmitted(issueShortLabel(selectedIssueType))
                } else {
                    issueFeedback = L10n.bookDetailIssueSubmitFailed
                }
            }
        }
        .alert(L10n.bookCommentsLoginRequiredTitle, isPresented: $showingCommentLoginAlert) {
            Button(L10n.bookRequestsGoToLogin) { container.selectedTab = .profile }
            Button(L10n.commonCancel, role: .cancel) {}
        } message: {
            Text(L10n.bookCommentsLoginRequiredMessage)
        }
        .alert(L10n.bookCommentsLoginRequiredTitle, isPresented: $showingReaderLoginAlert) {
            Button(L10n.bookRequestsGoToLogin) { container.selectedTab = .profile }
            Button(L10n.commonCancel, role: .cancel) {}
        } message: {
            Text(L10n.bookDetailLoginRequiredMessage)
        }
        .alert(L10n.bookCommentsLoginRequiredTitle, isPresented: $showingLibraryLoginAlert) {
            Button(L10n.bookRequestsGoToLogin) { container.selectedTab = .profile }
            Button(L10n.commonCancel, role: .cancel) {}
        } message: {
            Text(LibraryDetailL10n.text("loginMessage"))
        }
        .alert(L10n.quotaDownloadPremiumTitle, isPresented: $showingDownloadPremiumAlert) {
            Button(L10n.readerPreviewLimitUpgrade) { container.open(route: .premium) }
            Button(L10n.commonCancel, role: .cancel) {}
        } message: {
            Text(L10n.quotaDownloadPremiumRequired)
        }
        .background {
            BookFileDeviceExportPresenter(fileURL: $exportFileURL)
        }
    }

    private func detailContent(_ book: BookDTO) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if winter {
                    WinterBookHero(book: book, width: heroCardWidth, source: readerOpeningSource, paused: showingReader, running: snowRunning) {
                        primaryActions(book)
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { heroCardWidth = $0 }
                    statusBanners
                    synopsisCard(book)
                    if isSignedIn, let item = libraryItem, item.progressPercent > 0 || item.lastReadPage > 1 {
                        WinterResumeButton(item: item, read: openReader)
                    }
                    WinterBookFacts(book: book)
                    AIBookEntry(model: container.assistantModel, book: book)
                } else {
                    heroSection(book)
                    actionsSection(book)
                    statusBanners
                    AIBookEntry(model: container.assistantModel, book: book)
                    infoCard(book)
                    synopsisCard(book)
                }
                reportSection
                similarSection
                commentsCard
            }
            .padding(.horizontal, winter ? 10 : 18)
            .padding(.vertical, winter ? 14 : 12)
            .padding(.bottom, winter ? ShellLayout.floatingLauncherClearance : 0)
        }
        .accessibilityIdentifier("book-detail-scroll")
        .scrollDismissesKeyboard(.interactively)
    }

    private var isCompactHero: Bool { heroCardWidth < 380 }
    private var isStackedHero: Bool { heroCardWidth < 330 || dynamicTypeSize.isAccessibilitySize }

    /// Android `BookDetailScreen` similar-card widths: 106 / 116 / 128.
    private var similarCardWidth: CGFloat {
        if heroCardWidth < 380 { return 106 }
        if heroCardWidth < 700 { return 116 }
        return 128
    }

    private func heroSection(_ book: BookDTO) -> some View {
        Group {
            if isStackedHero {
                VStack(spacing: 18) {
                    heroCover(book, compact: true)
                    heroInfo(book, centered: true)
                }
                .frame(maxWidth: .infinity)
            } else {
                HStack(alignment: .top, spacing: isCompactHero ? 14 : 22) {
                    heroCover(book, compact: isCompactHero)
                    heroInfo(book, centered: false)
                        .padding(.top, 30)
                }
            }
        }
        .padding(16)
        .ekitapligimCard()
        .background {
            GeometryReader { geo in
                Color.clear.preference(key: BookDetailHeroWidthKey.self, value: geo.size.width)
            }
        }
        .onPreferenceChange(BookDetailHeroWidthKey.self) { heroCardWidth = $0 }
    }

    private func heroCover(_ book: BookDTO, compact: Bool) -> some View {
        EKitapligimRemoteCover(urlString: book.coverUrl, title: book.title, author: book.author)
            .frame(width: compact ? 112 : 170, height: compact ? 166 : 250)
            .background(ReaderOpeningAnchor(source: readerOpeningSource))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func heroInfo(_ book: BookDTO, centered: Bool) -> some View {
        VStack(alignment: centered ? .center : .leading, spacing: 8) {
            Text(book.title)
                .font(.system(.title3, design: .serif).weight(.heavy))
                .foregroundStyle(Color(hex: 0x0D3037))
                .multilineTextAlignment(centered ? .center : .leading)
                .fixedSize(horizontal: false, vertical: true)
            heroMetaLine(
                "pencil.and.outline",
                book.author.isEmpty ? L10n.bookDetailUnspecified : book.author,
                Color(hex: 0xB17C2A)
            )
            heroMetaLine(
                "building.columns.fill",
                book.publisher.isEmpty ? L10n.bookDetailUnspecified : book.publisher,
                Color(hex: 0x7D8A8F)
            )
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { heroStatistics(book) }
                    .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: centered ? .center : .leading, spacing: 8) { heroStatistics(book) }
            }
        }
        .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
    }

    @ViewBuilder private func heroStatistics(_ book: BookDTO) -> some View {
        Label {
            Text(String(format: "%.1f", vote.count > 0 ? vote.average : book.rating ?? 0))
                .foregroundStyle(Color(hex: 0x12252C))
        } icon: {
            Image(systemName: "star.fill").foregroundStyle(Color(hex: 0xD08A27))
        }
        .font(.title3.weight(.semibold))
        Text(L10n.bookDetailDownloadCount(book.displayedDownloadCount))
            .font(.body).foregroundStyle(Color(hex: 0x7D8A8F))
            .fixedSize(horizontal: false, vertical: true)
        if book.isPremiumOnly {
            Text(L10n.premiumTitle)
                .font(.caption2.weight(.heavy))
                .foregroundStyle(EKitapligimPalette.profileGoldDeep)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(EKitapligimPalette.amberSoft, in: Capsule())
        }
    }

    private func heroMetaLine(_ icon: String, _ text: String, _ color: Color) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 17))
                .foregroundStyle(color.opacity(0.82))
                .frame(width: 17, height: 17)
            Text(text)
                .font(.body.weight(.semibold))
                .foregroundStyle(color)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func actionsSection(_ book: BookDTO) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                primaryActions(book)
            }

            shelfButton
            favoriteButton
        }
    }

    @ViewBuilder private func primaryActions(_ book: BookDTO) -> some View {
        if isSignedIn {
            Button(action: openReader) {
                readButtonLabel
            }
            .accessibilityIdentifier("book.openReader")
            .buttonStyle(.plain)
        } else {
            Button { showingReaderLoginAlert = true } label: {
                readButtonLabel
            }
            .accessibilityLabel(L10n.bookDetailRead)
            .buttonStyle(.plain)
        }

        Button {
            guard isSignedIn else {
                showingReaderLoginAlert = true
                return
            }
            Task { await download(book) }
        } label: {
            if winter {
                let downloaded = libraryItem?.isDownloaded == true
                let icon = downloaded ? "checkmark.circle.fill" : (access?.canDownload == true ? "arrow.down.to.line" : "lock.fill")
                WinterPill(text: WinterL10n.text(downloaded ? "downloaded" : "download"),
                           icon: icon, style: .outline, compact: compactWinterButtons)
                    .opacity(isPreparingDownload ? 0.65 : 1)
            } else {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 24, weight: .bold))
                    .accessibilityLabel(L10n.bookDetailOfflineDownload)
                    .foregroundStyle(access?.canDownload == true ? Color(hex: 0x087A80) : Color(hex: 0x20363D))
                    .frame(width: 56, height: 56)
                    .background(
                        LinearGradient(colors: [.white, Color(hex: 0xFFFBF4)], startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                    .overlay { RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0xE7D8C5)) }
            }
        }
        .accessibilityLabel(L10n.bookDetailOfflineDownload)
        .disabled(isPreparingDownload)
    }

    private func openReader() {
        guard !showingReader else { return }
        isCommentFocused = false
        readerOpeningSnapshot = readerOpeningSource.capture()
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) { showingReader = true }
    }

    private func cancelReaderOpening() {
        readerOpeningSnapshot = nil
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) { showingReader = false }
    }

    private var compactWinterButtons: Bool { heroCardWidth < 345 || (720..<950).contains(heroCardWidth) }

    @ViewBuilder private var readButtonLabel: some View {
        if winter {
            WinterPill(text: L10n.bookDetailRead, icon: "play.fill", compact: compactWinterButtons)
        } else {
            classicReadButton
        }
    }

    private var classicReadButton: some View {
        Label(access?.canReadOnline == true ? L10n.bookDetailRead : L10n.bookDetailCheckReading, systemImage: "book.fill")
            .font(.system(.subheadline, design: .serif).weight(.bold))
            .foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 56)
            .background(
                LinearGradient(
                    colors: [Color(hex: 0x0A3B43), Color(hex: 0x0E5660), Color(hex: 0x08323A)],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color(hex: 0x0F5961).opacity(0.55), lineWidth: 1)
            }
    }

    private var classicShelfLabel: some View {
        HStack(spacing: 14) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(Color(hex: 0xA66A20))
                .frame(width: 46, height: 46)
                .background(Color(hex: 0xF8ECD7), in: RoundedRectangle(cornerRadius: 14))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(L10n.libraryShelfAdd)
                    .font(.headline.weight(.semibold)).foregroundStyle(Color(hex: 0x163E43))
                Text(isUpdatingShelf ? LibraryDetailL10n.text("updating") : shelfDescription)
                    .font(.caption).foregroundStyle(Color(hex: 0x6E7167))
            }.fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if isUpdatingShelf { ProgressView().tint(Color(hex: 0xA66A20)).accessibilityHidden(true) }
            else { Image(systemName: "chevron.down").font(.subheadline.weight(.semibold)).foregroundStyle(Color(hex: 0xA66A20)).accessibilityHidden(true) }
        }
        .padding(15).frame(maxWidth: .infinity, minHeight: 78)
        .background(LinearGradient(colors: [.white, Color(hex: 0xFFFAEF)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 19).stroke(Color(hex: 0xEAD8B8), lineWidth: 1) }
        .shadow(color: Color(hex: 0x9B742A).opacity(0.07), radius: 10, x: 0, y: 4)
    }

    private var shelfButton: some View {
        Button {
            guard isSignedIn else { showingLibraryLoginAlert = true; return }
            showingShelfPicker = true
        } label: {
            if winter {
                winterToolbarIcon(currentShelfState.isEmpty ? "bookmark" : "bookmark.fill", highlighted: !currentShelfState.isEmpty)
                    .opacity(isUpdatingShelf ? 0.6 : 1)
            } else {
                classicShelfLabel
            }
        }
        .buttonStyle(.plain).disabled(isUpdatingShelf)
        .accessibilityLabel(L10n.libraryShelfAdd).accessibilityValue(shelfDescription)
        .accessibilityIdentifier("book.library.shelf")
        .confirmationDialog(L10n.libraryShelfPicker, isPresented: $showingShelfPicker, titleVisibility: .visible) {
            Button(L10n.libraryShelfLater) { Task { await updateShelf("OKUYACAGIM") } }
            Button(L10n.libraryShelfReading) { Task { await updateShelf("OKUYORUM") } }
            Button(L10n.libraryShelfFinished) { Task { await updateShelf("OKUDUM") } }
            if !currentShelfState.isEmpty {
                Button(L10n.libraryShelfRemove, role: .destructive) { Task { await updateShelf("NONE") } }
            }
            Button(L10n.commonCancel, role: .cancel) {}
        }
    }

    private var classicFavoriteLabel: some View {
        HStack(spacing: 10) {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .font(.system(size: 19, weight: .semibold)).accessibilityHidden(true)
            Text(isFavorite ? LibraryDetailL10n.text("favoriteAdded") : L10n.bookDetailAddToFavorites)
                .font(.subheadline.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if isFavorite { Image(systemName: "checkmark.circle.fill").accessibilityHidden(true) }
        }
        .foregroundStyle(isFavorite ? Color(hex: 0x865314) : Color(hex: 0x36545A))
        .padding(.horizontal, 18).padding(.vertical, 14).frame(maxWidth: .infinity, minHeight: 50)
        .background(isFavorite ? Color(hex: 0xFBF1DE) : .white.opacity(0.8), in: RoundedRectangle(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).stroke(isFavorite ? Color(hex: 0xE5C790) : Color(hex: 0xE1E8E4)) }
    }

    private var favoriteButton: some View {
        Button {
            guard isSignedIn else { showingLibraryLoginAlert = true; return }
            Task { await toggleFavorite() }
        } label: {
            if winter {
                winterToolbarIcon(isFavorite ? "heart.fill" : "heart", highlighted: isFavorite)
                    .opacity(isUpdatingShelf ? 0.6 : 1)
            } else {
                classicFavoriteLabel
            }
        }
        .buttonStyle(.plain).disabled(isUpdatingShelf)
        .accessibilityLabel(isFavorite ? LibraryDetailL10n.text("removeFavorite") : L10n.bookDetailAddToFavorites)
        .accessibilityValue(isFavorite ? LibraryDetailL10n.text("favoriteAdded") : "")
        .accessibilityAddTraits(isFavorite ? .isSelected : [])
        .accessibilityIdentifier("book.library.favorite")
    }

    private var shelfDescription: String {
        currentShelfState.isEmpty ? LibraryDetailL10n.text("shelfHint") : LibraryDetailL10n.currentShelf(shelfLabel(for: currentShelfState))
    }

    @ViewBuilder
    private var statusBanners: some View {
        if let downloadStatusMessage {
            statusBanner(downloadStatusMessage, icon: "arrow.down.circle.fill", tint: EKitapligimPalette.teal)
        }
        if let shelfStatusMessage {
            statusBanner(shelfStatusMessage, icon: shelfUpdateFailed ? "exclamationmark.circle.fill" : "checkmark.circle.fill", tint: shelfUpdateFailed ? EKitapligimPalette.danger : EKitapligimPalette.success)
        }
    }

    private func statusBanner(_ message: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(tint)
            Text(message).font(.caption).foregroundStyle(EKitapligimPalette.ink)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func infoCard(_ book: BookDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeading(L10n.bookDetailInfoTitle)
            LazyVGrid(columns: dynamicTypeSize.isAccessibilitySize
                ? [GridItem(.flexible())]
                : [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                infoCell("tag.fill", L10n.bookDetailInfoCategory, book.category, accent: Color(hex: 0xE75D8F))
                infoCell("globe", L10n.bookDetailInfoLanguage, book.language)
                infoCell("book.closed.fill", L10n.bookDetailInfoPages, String(book.pageCount))
                infoCell("calendar", L10n.bookDetailInfoYear, book.publishYear)
                infoCell("barcode", L10n.bookDetailInfoISBN, book.isbn)
                infoCell("doc.text", L10n.bookDetailInfoFormat, book.displayedFormat)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.90), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color(hex: 0xE7D3B3), lineWidth: 1)
        }
    }

    private func sectionHeading(_ title: String) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(.title3, design: .serif).weight(.heavy))
                .foregroundStyle(Color(hex: 0x0D3037))
                .fixedSize(horizontal: false, vertical: true)
            Rectangle()
                .fill(Color(hex: 0xD5A65A))
                .frame(width: 46, height: 1)
            Spacer(minLength: 0)
        }
    }

    private func infoCell(_ icon: String, _ label: String, _ value: String, accent: Color = Color(hex: 0x42646A)) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundStyle(accent)
                .frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color(hex: 0x8C8175))
                    .fixedSize(horizontal: false, vertical: true)
                Text(value.isEmpty ? L10n.bookDetailUnspecified : value)
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .foregroundStyle(label == L10n.bookDetailInfoCategory ? Color(hex: 0xE75D8F) : Color(hex: 0x18252B))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
        .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color(hex: 0xEBD8BD), lineWidth: 1)
        }
    }

    private func synopsisCard(_ book: BookDTO) -> some View {
        let cleaned = book.description.trimmingCharacters(in: .whitespacesAndNewlines)
        let paragraphs = cleaned
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let canExpand = cleaned.count > 320 || paragraphs.count > 2
        let visible: [String] = {
            if cleaned.isEmpty { return [] }
            if !canExpand || isSynopsisExpanded { return paragraphs }
            let initial = Array(paragraphs.prefix(3))
            let joined = initial.joined(separator: "\n\n")
            if joined.count <= 320 { return initial }
            let trimmed = String(joined.prefix(320)).trimmingCharacters(in: CharacterSet(charactersIn: ",.;: "))
            return [trimmed + "..."]
        }()

        return VStack(alignment: .leading, spacing: 14) {
            if winter {
                Label {
                    Text(L10n.bookDetailSynopsisTitle).font(Winter.title(21)).foregroundStyle(Winter.ink)
                } icon: {
                    Image(systemName: "sparkles").foregroundStyle(Color(hex: 0xB77719))
                }
                .accessibilityAddTraits(.isHeader)
            } else {
                sectionHeading(L10n.bookDetailSynopsisSectionTitle)
                HStack(spacing: 10) {
                    Image(systemName: "books.vertical.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(7)
                        .background(Color(hex: 0x244C73), in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.bookDetailSynopsisTitle)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color(hex: 0x1F2937))
                        Text(L10n.bookDetailSynopsisSubtitle)
                            .font(.caption2)
                            .foregroundStyle(Color(hex: 0x8A6E52))
                    }
                    Spacer(minLength: 0)
                }
            }
            if visible.isEmpty {
                Text(L10n.bookDetailMissingDescription)
                    .font(.subheadline)
                    .foregroundStyle(Color(hex: 0x7A6B5A))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            } else {
                HStack(alignment: .top, spacing: 14) {
                    if !winter {
                        RoundedRectangle(cornerRadius: 999, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0xE18A1A), Color(hex: 0x244C73)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 3)
                            .frame(minHeight: 92)
                    }
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(Array(visible.enumerated()), id: \.offset) { _, paragraph in
                            Text(paragraph)
                                .font(winter ? Winter.sans(14) : .body)
                                .lineSpacing(winter ? 6 : 0)
                                .foregroundStyle(Color(hex: 0x374151))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            if canExpand {
                Button {
                    isSynopsisExpanded.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Text(isSynopsisExpanded ? L10n.bookDetailSynopsisShowLess : L10n.bookDetailSynopsisReadMore)
                            .font(.caption.weight(.bold))
                        Image(systemName: isSynopsisExpanded ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.bold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(minHeight: winter ? 44 : nil)
                    .background(Color(hex: 0x0B3D45), in: Capsule())
                    .overlay {
                        Capsule().stroke(Color(hex: 0x174F58), lineWidth: 1)
                    }
                }
                .accessibilityLabel(isSynopsisExpanded ? L10n.bookDetailSynopsisShowLess : L10n.bookDetailSynopsisReadMore)
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if winter {
                RoundedRectangle(cornerRadius: 18).fill(.white)
                    .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Winter.edge.opacity(0.65)) }
                    .overlay(alignment: .leading) {
                        LinearGradient(colors: [Winter.red, Winter.gold], startPoint: .top, endPoint: .bottom)
                            .frame(width: 2).padding(.vertical, 19)
                    }
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0xFFFCF6), Color(hex: 0xF8F3EC)], startPoint: .top, endPoint: .bottom))
                    .overlay { RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0xEFE3D4), lineWidth: 1) }
            }
        }
    }

    private var reportSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color(hex: 0xE18A1A))
                    .padding(10)
                    .background(Color(hex: 0xFFE8C9), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.bookDetailIssueTitle)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color(hex: 0x1F2937))
                    Text(L10n.bookDetailIssueSubtitle)
                        .font(.caption2)
                        .foregroundStyle(Color(hex: 0x667085))
                }
                Spacer(minLength: 0)
            }
            LazyVGrid(columns: dynamicTypeSize.isAccessibilitySize
                ? [GridItem(.flexible())]
                : [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                issueChip(L10n.bookDetailIssueBrokenLink, icon: "link", type: "broken_link")
                issueChip(L10n.bookDetailIssueMissingCover, icon: "photo", type: "missing_cover")
                issueChip(L10n.bookDetailIssueCopyright, icon: "c.circle", type: "copyright")
            }
            if let issueFeedback {
                Text(issueFeedback)
                    .font(.caption2)
                    .foregroundStyle(Color(hex: issueFeedback.localizedCaseInsensitiveContains("alındı") ? 0x0F766E : 0xB45309))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0xF7FBFA), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(hex: 0xC9E5E3), lineWidth: 1)
        }
    }


    private func issueShortLabel(_ type: String) -> String {
        switch type {
        case "broken_link": L10n.bookDetailIssueBrokenLink
        case "missing_cover": L10n.bookDetailIssueMissingCover
        default: L10n.bookDetailIssueCopyright
        }
    }

    private func issueChip(_ title: String, icon: String, type: String) -> some View {
        Button {
            if isSignedIn {
                selectedIssueType = type
                showingReport = true
            } else {
                issueFeedback = type == "copyright"
                    ? L10n.bookDetailIssueCopyrightLoginRequired
                    : L10n.bookDetailIssueLoginRequired
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.caption2.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Color(hex: 0x244C73))
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color(hex: 0xDCE4EE), lineWidth: 1)
            }
        }
        .accessibilityLabel(title)
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var similarSection: some View {
        if !similarBooks.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                // No "see all" destination exists; a non-interactive "see all ›" label looked tappable.
                Text(L10n.bookDetailSimilarBooks)
                    .font(.system(.title3, design: .serif).weight(.heavy))
                    .foregroundStyle(Color(hex: 0x0D3037))
                    .accessibilityAddTraits(.isHeader)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(similarBooks.prefix(8)) { similar in
                            NavigationLink {
                                BookDetailView(bookID: Int(similar.id) ?? 0)
                            } label: {
                                SimilarBookCard(book: similar, width: similarCardWidth)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var commentsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            commentsSectionHeader
            if isSignedIn {
                commentsComposer
            }
            commentsFeedback
            ForEach(comments.filter { comment in
                guard let userID = comment.userId else { return true }
                return !container.blockedUserIDs.contains(userID)
            }) { comment in
                BookCommentRow(comment: comment, writer: vote.writers[comment.id]) {
                    if let userID = comment.userId {
                        loading.comments.removeAll { $0.userId == userID }
                    }
                }
            }
            if commentsPage < commentsLastPage {
                Button(L10n.commonLoadMore) { Task { await loadComments(reset: false) } }
                    .disabled(loading.isLoadingComments)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(EKitapligimPalette.tealDark)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0xF8FBFA), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color(hex: 0xDCECEA), lineWidth: 1)
        }
    }

    private var commentsSectionHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "text.bubble.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(Color(hex: 0x153F45))
                    .frame(width: 46, height: 46)
                    .background(Color(hex: 0xE8EFEA), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.bookCommentsTitleCount(comments.count))
                        .font(.system(.title3, design: .serif).weight(.heavy))
                        .foregroundStyle(Color(hex: 0x0D3037))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(isSignedIn ? L10n.bookCommentsSignedInSubtitle : L10n.bookCommentsGuestSubtitle)
                        .font(.caption)
                        .foregroundStyle(Color(hex: 0x56666C))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !isSignedIn {
                Button(L10n.bookCommentsLoginToComment) { showingCommentLoginAlert = true }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(hex: 0x0B3D45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    private var commentsComposer: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text(vote.own > 0 ? ShopL10n.text("vote.own", String(vote.own)) : ShopL10n.text("vote.none"))
                    .font(.subheadline)
                    .foregroundStyle(Color(hex: 0x56666C))
                    .fixedSize(horizontal: false, vertical: true)
                // One touch saves the vote, like the stars on the website. The comment is a separate choice.
                HStack(spacing: 6) {
                    ForEach(1...5, id: \.self) { value in
                        Button { Task { await saveVote(value) } } label: {
                            Image(systemName: value <= vote.own ? "star.fill" : "star")
                                .font(.system(size: 24))
                                .foregroundStyle(Color(hex: 0xD08A27))
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.bookCommentsRating(value))
                        .accessibilityAddTraits(value == vote.own ? .isSelected : [])
                        .accessibilityIdentifier("book-vote-\(value)")
                    }
                    if isVoting { ProgressView().tint(Color(hex: 0xD08A27)) }
                }
                .disabled(isVoting)
                Text(vote.count > 0 ? ShopL10n.text("vote.average", ShopL10n.rating(vote.average), ShopL10n.coins(vote.count))
                     : ShopL10n.text("vote.first"))
                    .font(.footnote).foregroundStyle(Color(hex: 0x56666C))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("book-vote-average")
                if let voteMessage {
                    Text(voteMessage).font(.footnote.weight(.semibold)).foregroundStyle(EKitapligimPalette.tealDark)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("book-vote-message")
                }
                if vote.voteReward > 0 { CoinHint(text: ShopL10n.text("vote.reward", ShopL10n.coins(vote.voteReward))) }
            }
            if vote.commentReward > 0 {
                CoinHint(text: ShopL10n.text("comment.reward", ShopL10n.coins(vote.commentLength), ShopL10n.coins(vote.commentReward)))
            }
            TextField(L10n.bookCommentsPlaceholder, text: $commentText, axis: .vertical)
                .focused($isCommentFocused)
                .accessibilityIdentifier("book-comments-input")
                .lineLimit(2...5)
                .frame(minHeight: 84, alignment: .top)
                .padding(10)
                .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color(hex: isCommentFocused ? 0x087A80 : 0xD7C9B4), lineWidth: 1)
                }
            HStack {
                Spacer(minLength: 0)
                Button(L10n.bookCommentsSubmit) { Task { await submitComment() } }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color(hex: 0x0B3D45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .disabled(isSubmittingComment)
            }
        }
        .accessibilityIdentifier("book-comments-composer")
    }

    @ViewBuilder
    private var commentsFeedback: some View {
        if loading.isLoadingComments {
            ProgressView(L10n.commonLoading)
        }
        if let commentsError {
            Text(commentsError).font(.footnote).foregroundStyle(EKitapligimPalette.danger)
        }
    }

    private func load() async {
        let repository = container.books
        let id = bookID
        await loading.load(
            bookID: id,
            detail: { try await repository.bookDetail(id: id) },
            access: { try await repository.readerAccess(bookID: id) },
            comments: { try await repository.comments(bookID: id, page: $0) }
        )
    }

    private var libraryItem: LibraryItemDTO? {
        container.libraryItems.first(where: { $0.bookId == String(bookID) })
    }

    private func updateShelf(_ state: String) async {
        guard isSignedIn, !isUpdatingShelf, let book else { return }
        shelfStatusMessage = nil
        do {
            try await container.updateBookShelf(book: book, state: state)
            shelfUpdateFailed = false
            shelfStatusMessage = shelfLabel(for: state)
            container.readerShop.nudge()
            await loadVote()
        } catch is CancellationError { }
        catch {
            shelfUpdateFailed = true
            shelfStatusMessage = L10n.libraryUpdateFailed
        }
    }

    private func toggleFavorite() async {
        guard isSignedIn, !isUpdatingShelf, let book else { return }
        let nextFavorite = !isFavorite
        shelfStatusMessage = nil
        do {
            try await container.setBookFavorite(book: book, isFavorite: nextFavorite)
            shelfUpdateFailed = false
            shelfStatusMessage = LibraryDetailL10n.text(nextFavorite ? "favoriteAdded" : "favoriteRemoved")
        } catch is CancellationError { }
        catch {
            shelfUpdateFailed = true
            shelfStatusMessage = L10n.libraryUpdateFailed
        }
    }

    private func shelfLabel(for state: String) -> String {
        switch state.uppercased() {
        case "OKUYORUM", "READING": L10n.libraryShelfReading
        case "OKUYACAGIM", "WANT_TO_READ": L10n.libraryShelfLater
        case "OKUDUM", "READ", "FINISHED": L10n.libraryShelfFinished
        case "FAVORI", "FAVORITE": L10n.libraryShelfFavorites
        case "NONE", "": L10n.libraryShelfRemove
        default: state
        }
    }

    private func loadComments(reset: Bool) async {
        let repository = container.books
        let id = bookID
        await loading.loadComments(reset: reset) { try await repository.comments(bookID: id, page: $0) }
    }

    private struct VoteVisit: Equatable {
        let bookID: Int
        let session: UUID
    }

    private func loadVote() async {
        let session = container.sessionRevision
        let id = bookID
        guard let fresh = try? await container.readerShop.vote(bookID: id),
              id == bookID, session == container.sessionRevision, !Task.isCancelled else { return }
        vote = fresh
    }

    private func saveVote(_ stars: Int) async {
        guard isSignedIn, !isVoting else { return }
        isVoting = true
        voteMessage = nil
        defer { isVoting = false }
        do {
            _ = try await container.books.createComment(bookID: bookID, message: "", rating: stars)
            // The server is asked again, so the stars always show what was really saved.
            vote.own = stars
            await loadVote()
            voteMessage = ShopL10n.text(vote.own == stars ? "vote.saved" : "vote.failed")
            container.readerShop.nudge()
        } catch {
            await loadVote()
            // The server explains refusals, such as community rules that were not accepted yet.
            voteMessage = (error as? APIClientError)?.serverMessage ?? ShopL10n.text("vote.failed")
        }
    }

    private func submitComment() async {
        let message = commentText.trimmed
        guard isSignedIn, !message.isEmpty, !isSubmittingComment else { return }
        if case .rejected(let reason) = contentSafety.validateUserGeneratedText(message) {
            loading.commentsError = reason.userMessage
            return
        }
        isSubmittingComment = true
        defer { isSubmittingComment = false }
        do {
            _ = try await container.books.createComment(bookID: bookID, message: message, rating: 0)
            commentText = ""
            container.readerShop.nudge()
            await loadComments(reset: true)
            await loadVote()
        } catch {
            loading.commentsError = (error as? APIClientError)?.serverMessage ?? L10n.bookCommentsSubmitFailed
        }
    }

    private func download(_ book: BookDTO) async {
        guard !isPreparingDownload else { return }
        isPreparingDownload = true
        defer { isPreparingDownload = false }
        let sessionRevision = container.sessionRevision
        guard let bookID = Int(book.id) else {
            downloadStatusMessage = L10n.bookDetailInvalidId
            return
        }
        let currentAccess = (try? await container.books.readerAccess(bookID: bookID)) ?? access
        guard container.sessionRevision == sessionRevision, !Task.isCancelled else { return }
        loading.access = currentAccess
        switch DownloadAccessPolicy.decision(
            isSignedIn: isSignedIn,
            isPremium: container.isPremium,
            access: currentAccess
        ) {
        case .allowed:
            break
        case .loginRequired:
            showingReaderLoginAlert = true
            return
        case .premiumRequired:
            showingDownloadPremiumAlert = true
            return
        case .dailyLimitReached:
            downloadStatusMessage = L10n.quotaDownloadLimitReached
            return
        case .unavailable:
            downloadStatusMessage = downloadDenialMessage(from: currentAccess)
            return
        }
        do {
            let session = try await container.books.createReaderSession(bookID: bookID, purpose: .download)
            guard container.sessionRevision == sessionRevision, !Task.isCancelled else { return }
            guard let url = ReaderSourcePolicy.nativeContentURL(
                session: session,
                bookID: bookID,
                apiBaseURL: container.config.apiBaseURL
            ) else {
                downloadStatusMessage = L10n.readerAtsLinkMissing
                return
            }
            await container.downloadManager.download(
                bookID: book.id,
                sourceURL: url,
                expectedFileType: session.fileType
            )
        } catch {
            guard container.sessionRevision == sessionRevision, !Task.isCancelled else { return }
            // A dropped connection or server outage is not a membership problem; the server had
            // already allowed this download above.
            if Self.isConnectionFailure(error) {
                downloadStatusMessage = ReaderL10n.text("error.connection")
                return
            }
            if !container.isPremium {
                showingDownloadPremiumAlert = true
                return
            }
            downloadStatusMessage = (error as? APIClientError)?.serverMessage ?? downloadDenialMessage(from: currentAccess)
            return
        }
        guard container.sessionRevision == sessionRevision, !Task.isCancelled else { return }
        switch container.downloadManager.states[book.id] {
        case .downloaded:
            downloadStatusMessage = L10n.bookDetailDownloadReady
            _ = await container.refreshLibrary()
            guard container.sessionRevision == sessionRevision, !Task.isCancelled else { return }
            presentDeviceExport(for: book)
        case .failed(let message):
            downloadStatusMessage = message
        default:
            downloadStatusMessage = L10n.bookDetailDownloadStarted
        }
    }

    static func isConnectionFailure(_ error: Error) -> Bool {
        if error is URLError { return true }
        if case APIClientError.httpStatus(let status, _) = error { return status >= 500 || status == 408 }
        return false
    }

    private func presentDeviceExport(for book: BookDTO) {
        guard exportFileURL == nil else { return }
        guard let local = container.downloadManager.localFile(for: book.id),
              FileManager.default.fileExists(atPath: local.url.path),
              let copy = try? BookFileDeviceExport.makeExportCopy(
                from: local.url,
                title: book.title,
                bookID: book.id,
                fileExtension: local.fileType
              ) else {
            return
        }
        exportFileURL = copy
    }

    private func downloadDenialMessage(from access: ReaderAccessDTO?) -> String {
        switch DownloadAccessPolicy.decision(
            isSignedIn: isSignedIn,
            isPremium: container.isPremium,
            access: access
        ) {
        case .premiumRequired:
            return L10n.quotaDownloadPremiumRequired
        case .dailyLimitReached:
            return L10n.quotaDownloadLimitReached
        case .loginRequired:
            return L10n.bookDetailLoginRequiredMessage
        case .allowed, .unavailable:
            break
        }
        if let message = access?.denialMessage?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
            return message
        }
        return L10n.bookDetailSecureDownloadMissing
    }


    private var topBarTitle: String {
        guard let book, !book.title.isEmpty else { return L10n.bookDetailTitle }
        return book.title
    }

    private var winterTopBar: some View {
        WinterBar {
            Button { dismiss() } label: { winterToolbarIcon("arrow.backward", highlighted: true) }
                .buttonStyle(.plain).accessibilityLabel(L10n.commonBack)
                .accessibilityIdentifier("book.detail.back")
            if book != nil && winterMenu != nil && heroCardWidth < 420 {
                if heroCardWidth >= 344 { WinterEmblem() }
            } else {
                WinterLogo().frame(maxWidth: 155)
            }
            Spacer(minLength: 0)
            if let book {
                Button { snowRunning.toggle() } label: {
                    winterToolbarIcon("snowflake", highlighted: snowRunning)
                        .overlay { if !snowRunning { Capsule().fill(Winter.gold).frame(width: 2, height: 25).rotationEffect(.degrees(45)) } }
                }
                .buttonStyle(.plain).accessibilityIdentifier("winter.snow")
                .accessibilityLabel(WinterL10n.text(snowRunning ? "pause" : "play"))
                shelfButton
                favoriteButton
                shareButton(book)
            }
            if let winterMenu {
                Button(action: winterMenu) {
                    EKitapligimMenuButtonFace(hasUnread: container.totalUnread > 0)
                }
                .buttonStyle(.plain).accessibilityLabel(L10n.menuTitle)
                .accessibilityIdentifier("book.detail.menu")
            }
        }
    }

    private func winterToolbarIcon(_ systemName: String, highlighted: Bool = false) -> some View {
        Image(systemName: systemName).font(.system(size: 20, weight: .semibold))
            .foregroundStyle(highlighted ? Winter.gold : Winter.cream)
            .frame(width: 44, height: 44).contentShape(Rectangle())
    }

    private var androidBookTopBar: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                androidRoundToolbarIcon("arrow.backward")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.commonBack)
            .accessibilityIdentifier("book.detail.back")

            Text(topBarTitle)
                .font(.system(.headline, design: .serif).weight(.heavy))
                .foregroundStyle(Color(hex: 0x0D3037))
                .multilineTextAlignment(.center)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)

            Group {
                if let book {
                    shareButton(book)
                } else {
                    androidRoundToolbarIcon("square.and.arrow.up")
                        .opacity(0.35)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea(edges: .top)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(EKitapligimPalette.border)
                        .frame(height: 1)
                }
        }
    }

    private func shareButton(_ book: BookDTO) -> some View {
        ShareLink(
            item: BookShareFormatting.body(title: book.title, author: book.author, pdfURL: "", bookID: book.id),
            subject: Text(book.title)
        ) {
            if winter { winterToolbarIcon("square.and.arrow.up") }
            else { androidRoundToolbarIcon("square.and.arrow.up") }
        }
        .accessibilityLabel(L10n.commonShare)
        .accessibilityIdentifier("book.detail.share")
    }

    private func androidRoundToolbarIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(Color(hex: 0x153F45))
            .frame(width: 48, height: 48)
            .background(Color.white.opacity(0.96), in: Circle())
            .overlay {
                Circle().stroke(Color(hex: 0xE3C79A), lineWidth: 1)
            }
    }
}

@MainActor
private struct SimilarBookCard: View {
    let book: BookDTO
    var width: CGFloat = 116

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Color.white
                .aspectRatio(0.66, contentMode: .fit)
                .overlay {
                    EKitapligimRemoteCover(urlString: book.coverUrl, title: book.title, author: book.author)
                        .padding(4)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color(hex: 0xE5D7BD), lineWidth: 1)
                }
            Text(book.title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color(hex: 0x10232D))
                .lineLimit(2)
            if !book.author.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(book.author)
                    .font(.caption2)
                    .foregroundStyle(Color(hex: 0x68737A))
                    .lineLimit(1)
            }
        }
        .frame(width: width, alignment: .leading)
    }
}

@MainActor
private struct BookCommentRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let comment: BookCommentDTO
    var writer: BookVote.Writer?
    let onBlocked: () -> Void

    private var userID: String? { comment.userId.map { "\($0)" } ?? writer?.userID }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            let headerLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
            headerLayout {
                MemberProfileLink(memberID: comment.userId) {
                    HStack(spacing: 9) {
                        ReaderAvatar(userID: userID, urlString: writer?.photo, username: comment.username, size: 36,
                                     background: Color(hex: 0xE8EFEA), foreground: Color(hex: 0x153F45)) {
                            EKAvatar(urlString: writer?.photo, username: comment.username, size: 36,
                                     background: Color(hex: 0xE8EFEA), foreground: Color(hex: 0x153F45))
                        }.accessibilityHidden(true)
                        ReaderName(userID: userID, name: comment.username) { Text(comment.username) }
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color(hex: 0x0D3037))
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                Spacer(minLength: 0)
                if comment.rating > 0 {
                    HStack(spacing: 1) {
                        ForEach(1...5, id: \.self) { value in
                            Image(systemName: value <= comment.rating ? "star.fill" : "star")
                                .font(.system(size: 12))
                                .foregroundStyle(Color(hex: 0xD08A27))
                        }
                    }
                    .fixedSize()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.bookCommentsRating(comment.rating))
                }
                if let postID = Int(comment.id) {
                    UGCSafetyMenu(type: .bookComment, contentID: postID, userID: comment.userId, onBlocked: onBlocked)
                }
            }
            if !comment.message.isEmpty {
                Text(comment.message)
                    .font(.subheadline)
                    .foregroundStyle(Color(hex: 0x3E4A50))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color(hex: 0xE4E9EA), lineWidth: 1)
        }
    }
}

private struct BookDetailHeroWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

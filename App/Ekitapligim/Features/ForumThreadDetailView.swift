import SwiftUI
import EkitapligimCore

@MainActor
struct ForumThreadDetailView: View {
    @EnvironmentObject private var container: AppContainer
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.replyViewportHeight) private var replyViewportHeight
    let thread: ForumThreadDTO

    @State private var canReply: Bool
    @State private var posts: [ForumPostDTO] = []
    @State private var replyText = ""
    @FocusState private var isReplyFocused: Bool
    @FocusState private var isEditFocused: Bool
    @State private var isLoading = true
    @State private var isReplySending = false
    @State private var errorMessage: String?
    @State private var statusMessage: String?
    /// Reply/edit/delete failures are shown as a banner; only a failed page load may
    /// replace the thread with the error state (and its retry must clear it again).
    @State private var actionErrorMessage: String?
    @State private var showingTerms = false
    @State private var showLoginAlert = false
    @State private var heroCollapseProgress: CGFloat = 0
    @State private var editingPost: ForumPostDTO?
    @State private var pendingDelete: ForumPostDTO?
    @State private var editText = ""
    @State private var isEditing = false
    @State private var showingLogin = false

    private let contentSafety = ContentSafety()

    init(thread: ForumThreadDTO) {
        self.thread = thread
        _canReply = State(initialValue: thread.canReply)
    }

    private var isSignedIn: Bool {
        if case .signedIn = container.authState { return true }
        return false
    }

    private var showsPinnedReply: Bool {
        !isLoading && errorMessage == nil
    }

    var body: some View {
        EKitapligimScreen {
            ScrollView {
                LazyVStack(spacing: 12) {
                    EKScrollOffsetTracker()
                    threadHero

                    if isLoading {
                        EKLoadingState(message: L10n.forumThreadLoading)
                    } else if let errorMessage {
                        EKErrorState(title: L10n.forumThreadLoadFailed, message: errorMessage) {
                            Task { await load() }
                        }
                    } else {
                        if let actionErrorMessage {
                            Text(actionErrorMessage)
                                .font(.caption)
                                .foregroundStyle(EKitapligimPalette.warningInk)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(EKitapligimPalette.warningBackground, in: RoundedRectangle(cornerRadius: 12))
                                .accessibilityIdentifier("forum.thread.actionError")
                        }

                        if let statusMessage {
                            Text(statusMessage)
                                .font(.caption)
                                .foregroundStyle(EKitapligimPalette.success)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(EKitapligimPalette.successSoft, in: RoundedRectangle(cornerRadius: 12))
                        }

                        if posts.isEmpty {
                            Text(L10n.forumThreadEmptyPosts)
                                .font(.subheadline)
                                .foregroundStyle(.primary.opacity(0.7))
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 48)
                        } else {
                            ForEach(posts.filter { post in
                                guard let userID = post.userId else { return true }
                                return !container.blockedUserIDs.contains(userID)
                            }) { post in
                                postCard(post)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
            .accessibilityIdentifier("forum-thread-scroll")
            .scrollDismissesKeyboard(.interactively)
            .ekCollapsibleScrollTracking { heroCollapseProgress = $0 }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if showsPinnedReply {
                    replySection
                        .padding(.horizontal, 12)
                        .padding(.top, 10)
                        .padding(.bottom, 12)
                        .background(.ultraThinMaterial)
                        .background(Color.white.opacity(0.94))
                        .overlay(alignment: .top) {
                            Rectangle().fill(EKitapligimPalette.forumBorder).frame(height: 1)
                        }
                        .ekPinnedReplyBar()
                }
            }
            .forumPageBackground()
        }
        .navigationTitle(thread.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onDisappear {
            isReplyFocused = false
            isEditFocused = false
        }
        .sheet(isPresented: $showingTerms) {
            TermsAcceptanceView()
        }
        .alert(L10n.bookRequestsLoginRequiredTitle, isPresented: $showLoginAlert) {
            Button(L10n.bookRequestsGoToLogin) { showingLogin = true }
            Button(L10n.commonCancel, role: .cancel) {}
        } message: {
            Text(L10n.forumThreadGuestReplyMessage)
        }
        .sheet(isPresented: $showingLogin) { LoginView() }
        .alert(L10n.forumThreadDeleteConfirm, isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )) {
            Button(L10n.commonCancel, role: .cancel) { pendingDelete = nil }
            Button(L10n.commonDelete, role: .destructive) {
                if let post = pendingDelete {
                    Task { await deletePost(post) }
                }
            }
        }
        .sheet(item: $editingPost) { post in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        TextEditor(text: $editText)
                            .focused($isEditFocused)
                            .accessibilityLabel(L10n.forumThreadEditTitle)
                            .accessibilityIdentifier("forum-edit-input")
                            .frame(minHeight: 160, maxHeight: 240)
                            .padding(8)
                            .background(Color(hex: 0xF7F2EA), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        HStack {
                            Text("\(editText.count)")
                                .font(.caption)
                                .foregroundStyle(EKitapligimPalette.muted)
                            Spacer()
                            Button {
                                Task { await saveEdit(post) }
                            } label: {
                                if isEditing {
                                    ProgressView()
                                } else {
                                    Text(L10n.commonSave)
                                        .font(.subheadline.weight(.bold))
                                }
                            }
                            .disabled(isEditing || editText.trimmingCharacters(in: .whitespacesAndNewlines).count < 2)
                        }
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
                .navigationTitle(L10n.forumThreadEditTitle)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L10n.commonCancel) { editingPost = nil }
                    }
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button(L10n.commonDismiss) { isEditFocused = false }
                            .accessibilityIdentifier("keyboard-dismiss")
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .onAppear {
                isReplyFocused = false
                editText = post.message
            }
            .onDisappear { isEditFocused = false }
        }
    }

    private var threadHero: some View {
        EKCollapsibleHero(progress: heroCollapseProgress, allowsCollapse: false) {
            (dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16)) : AnyLayout(HStackLayout(alignment: .top, spacing: 16))) {
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 68, height: 68)
                    .background(
                        LinearGradient(
                            colors: [EKitapligimPalette.forumTeal, EKitapligimPalette.forumTealDeep],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                    .shadow(color: EKitapligimPalette.forumTeal.opacity(0.22), radius: 8, y: 4)
                VStack(alignment: .leading, spacing: 8) {
                    Text(thread.title)
                        .font(.system(.title3, design: .serif).weight(.heavy))
                        .foregroundStyle(Color(hex: 0x0E1B2B))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L10n.forumThreadDetailMeta(max(thread.replyCount + 1, posts.count)))
                        .font(.subheadline)
                        .foregroundStyle(Color(hex: 0x687385))
                }
                Spacer(minLength: 0)
                if let postID = thread.firstPostId {
                    UGCSafetyMenu(type: .forumPost, contentID: postID, userID: thread.userId) {
                        if let userID = thread.userId {
                            posts.removeAll { $0.userId == userID }
                        }
                    }
                }
            }
            .padding(18)
            .forumHeroSurface(radius: 12)
        } collapsed: {
            HStack(spacing: 14) {
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 54, height: 54)
                    .background(
                        LinearGradient(
                            colors: [EKitapligimPalette.forumTeal, EKitapligimPalette.forumTealDeep],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                VStack(alignment: .leading, spacing: 6) {
                    Text(thread.title)
                        .font(.system(.headline, design: .serif).weight(.heavy))
                        .foregroundStyle(Color(hex: 0x0E1B2B))
                        .lineLimit(2)
                    Text(L10n.forumThreadDetailMeta(max(thread.replyCount + 1, posts.count)))
                        .font(.subheadline)
                        .foregroundStyle(Color(hex: 0x687385))
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .forumHeroSurface(radius: 10)
        }
    }

    @ViewBuilder
    private var replySection: some View {
        if !isSignedIn {
            guestReplyPrompt
        } else {
            replyCard
        }
    }

    private var guestReplyPrompt: some View {
        (dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))) {
            Image(systemName: "person.badge.plus")
                .font(.body.weight(.semibold))
                .foregroundStyle(EKitapligimPalette.forumTeal)
                .frame(width: 40, height: 40)
                .background(EKitapligimPalette.forumTealSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.forumThreadGuestReplyTitle)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(EKitapligimPalette.forumInk)
                Text(L10n.forumThreadGuestReplyMessage)
                    .font(.caption)
                    .foregroundStyle(EKitapligimPalette.forumMuted)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Button {
                showingLogin = true
            } label: {
                Label(L10n.forumThreadGuestLoginShort, systemImage: "rectangle.portrait.and.arrow.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        LinearGradient(
                            colors: [EKitapligimPalette.forumTeal, EKitapligimPalette.forumTealDeep],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [EKitapligimPalette.forumGoldSoft, .white],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(EKitapligimPalette.forumBorder, lineWidth: 1)
        }
        .contentShape(Rectangle())
        .onTapGesture { showingLogin = true }
    }

    private var usesCompactReply: Bool { replyViewportHeight < 300 }

    private var replyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Android keeps the composer enabled and re-checks permission on submit.
            if !canReply {
                Text(L10n.forumThreadReplyPermissionHint)
                    .font(.caption)
                    .foregroundStyle(EKitapligimPalette.muted)
                    .lineLimit(usesCompactReply ? 1 : nil)
            }
            if !usesCompactReply && dynamicTypeSize.isAccessibilitySize && replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(L10n.forumThreadReplyPlaceholder)
                    .font(.body)
                    .foregroundStyle(EKitapligimPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
            // Keep the same editor identity as the keyboard changes available height.
            (usesCompactReply
                ? AnyLayout(HStackLayout(alignment: .bottom, spacing: 8))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: 10))) {
                replyEditor
                HStack(alignment: .center) {
                    if !usesCompactReply {
                        Text("\(replyText.count)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(EKitapligimPalette.muted)
                        Spacer(minLength: 0)
                    }
                    replySendButton
                }
                .fixedSize(horizontal: usesCompactReply, vertical: true)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(L10n.commonDismiss) { isReplyFocused = false }
                    .accessibilityIdentifier("keyboard-dismiss")
            }
        }
    }

    private var replyEditor: some View {
        TextEditor(text: $replyText)
            .focused($isReplyFocused)
            .accessibilityLabel(L10n.forumThreadReplyPlaceholder)
            .accessibilityIdentifier("forum-reply-input")
            .ekPinnedReplyEditor()
            .padding(usesCompactReply ? 4 : 12)
            .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        isReplyFocused ? EKitapligimPalette.forumTeal : EKitapligimPalette.forumBorder,
                        lineWidth: isReplyFocused ? 1.5 : 1
                    )
            }
            .overlay(alignment: .topLeading) {
                if !usesCompactReply && !dynamicTypeSize.isAccessibilitySize && replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(L10n.forumThreadReplyPlaceholder)
                        .font(.body)
                        .foregroundStyle(EKitapligimPalette.muted)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 18)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityLabel(L10n.forumThreadReplyTextLabel)
            .frame(maxWidth: .infinity)
    }

    private var replySendButton: some View {
        Button {
            Task { await reply() }
        } label: {
            Group {
                if isReplySending {
                    ProgressView().tint(.white)
                } else if usesCompactReply {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 17, weight: .bold))
                        .accessibilityHidden(true)
                } else {
                    Label(L10n.forumThreadSubmitReply, systemImage: "paperplane.fill")
                }
            }
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, usesCompactReply ? 0 : 16)
            .padding(.vertical, usesCompactReply ? 0 : 10)
            .frame(minWidth: 44, minHeight: 44)
        }
        .background(
            (isReplySending || replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                ? AnyShapeStyle(EKitapligimPalette.forumTeal.opacity(0.45))
                : AnyShapeStyle(LinearGradient(
                    colors: [EKitapligimPalette.forumTeal, EKitapligimPalette.forumTealDeep],
                    startPoint: .leading,
                    endPoint: .trailing
                )),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .disabled(isReplySending || replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .accessibilityLabel(L10n.forumThreadSubmitReply)
        .accessibilityIdentifier("forum-reply-send")
    }

    private func postCard(_ post: ForumPostDTO) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 14) {
                if let userID = post.userId {
                    NavigationLink {
                        MemberProfileView(memberID: String(userID))
                    } label: {
                        postAuthorHeader(post)
                    }
                    .buttonStyle(.plain)
                } else {
                    postAuthorHeader(post)
                }
                Spacer(minLength: 0)
                postActions(post)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                LinearGradient(
                    colors: [EKitapligimPalette.forumTealSoft.opacity(0.55), Color(hex: 0xFFFCF6)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )

            VStack(alignment: .leading, spacing: 14) {
                ForumMessageBody(message: post.message)
                postImages(post)
                postOwnActions(post)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(EKitapligimPalette.forumBorder, lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.04), radius: 10, y: 4)
    }

    private func postAuthorHeader(_ post: ForumPostDTO) -> some View {
        let name = ForumMessageFormatting.displayUsername(post.username)
        let userID = post.userId.map { "\($0)" }
        return HStack(spacing: 12) {
            ReaderAvatar(userID: userID, urlString: post.avatarUrl, username: name, size: 48) {
                EKAvatar(
                    urlString: post.avatarUrl,
                    username: name,
                    size: 48,
                    cornerRadius: 14,
                    background: EKitapligimPalette.forumTealSoft,
                    foreground: EKitapligimPalette.forumTeal
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(EKitapligimPalette.forumBorder, lineWidth: 0.75)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                (dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))) {
                    ReaderName(userID: userID, name: name) { Text(name) }
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(EKitapligimPalette.forumInk)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    if post.isAdmin == true {
                        EKPill(title: L10n.chatRoleAdmin, foreground: .white, background: EKitapligimPalette.danger)
                    } else if post.isModerator == true {
                        EKPill(title: L10n.chatRoleModerator, foreground: .white, background: EKitapligimPalette.forumTeal)
                    } else if post.isPremium == true {
                        EKPill(
                            title: L10n.chatRolePremium,
                            foreground: Color(hex: 0x8A5A00),
                            background: Color(hex: 0xFFF3D6)
                        )
                    }
                }
                if post.postDate > 0 {
                    Text(EKitapligimFormat.relativeTime(post.postDate))
                        .font(.caption)
                        .foregroundStyle(EKitapligimPalette.forumMuted)
                }
            }
        }
    }

    private func isOwnPost(_ post: ForumPostDTO) -> Bool {
        post.userId != nil && post.userId == Int(container.profileState?.id ?? "")
    }

    @ViewBuilder
    private func postOwnActions(_ post: ForumPostDTO) -> some View {
        let canEdit = post.canEdit
        let canDelete = post.canDelete
        if canEdit || canDelete {
            (dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))) {
                if canEdit {
                    Button {
                        editingPost = post
                    } label: {
                        Label(L10n.commonEdit, systemImage: "pencil")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(EKitapligimPalette.tealDark)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(EKitapligimPalette.tealSoft, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.commonEdit)
                }
                if canDelete {
                    Button(role: .destructive) {
                        pendingDelete = post
                    } label: {
                        Label(L10n.commonDelete, systemImage: "trash")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(EKitapligimPalette.danger)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color(hex: 0xFCECEA), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.commonDelete)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 14)
        }
    }

    @ViewBuilder
    private func postActions(_ post: ForumPostDTO) -> some View {
        let isOwn = isOwnPost(post)
        // Trust XenForo flags from the API. Forcing delete on every own post
        // caused 403 "cannot_delete" (edit window / first-post rules).
        let canEdit = post.canEdit
        let canDelete = post.canDelete
        if let contentID = Int(post.id), canEdit || canDelete || !isOwn {
            UGCSafetyMenu(
                type: .forumPost,
                contentID: contentID,
                userID: isOwn ? nil : post.userId,
                onBlocked: {
                    if let userID = post.userId {
                        posts.removeAll { $0.userId == userID }
                    }
                },
                onEdit: canEdit ? { editingPost = post } : nil,
                onDelete: canDelete ? { pendingDelete = post } : nil,
                includeSafetyActions: !isOwn
            )
        }
    }

    @ViewBuilder
    private func postImages(_ post: ForumPostDTO) -> some View {
        if let imageUrls = post.imageUrls, !imageUrls.isEmpty {
            VStack(spacing: 8) {
                ForEach(imageUrls, id: \.self) { url in
                    forumPostImage(urlString: url)
                }
            }
        }
    }

    @ViewBuilder
    private func forumPostImage(urlString: String) -> some View {
        if let url = URL(string: urlString), url.scheme?.lowercased() == "https" {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFit()
                case .empty:
                    ProgressView()
                        .tint(EKitapligimPalette.teal)
                        .frame(maxWidth: .infinity, minHeight: 120)
                default:
                    Color(hex: 0xF2F4F7)
                        .frame(maxWidth: .infinity, minHeight: 120)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 120, maxHeight: 360)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(EKitapligimPalette.forumBorder, lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.04), radius: 6, y: 3)
            .accessibilityLabel(L10n.forumThreadPostImage)
        }
    }

    private func load() async {
        guard let threadID = Int(thread.id) else {
            errorMessage = L10n.forumThreadInvalidThread
            return
        }
        let showSpinner = posts.isEmpty
        if showSpinner {
            isLoading = true
            errorMessage = nil
        }
        defer { isLoading = false }
        do {
            // Every page of the thread, not only the first; stop when a page adds nothing.
            let first = try await container.community.posts(threadID: threadID, page: 1)
            var loaded = first.posts
            var page = 1
            let lastPage = min(first.lastPage ?? 1, 25)
            while page < lastPage {
                page += 1
                let next = try await container.community.posts(threadID: threadID, page: page).posts
                let known = Set(loaded.map(\.id))
                let fresh = next.filter { !known.contains($0.id) }
                if fresh.isEmpty { break }
                loaded.append(contentsOf: fresh)
            }
            posts = loaded
            errorMessage = nil
            canReply = posts.last?.canReply ?? thread.canReply
        } catch {
            // Don't overwrite a successful delete banner with a reload failure.
            if posts.isEmpty {
                errorMessage = L10n.forumThreadLoadFailed
            }
        }
    }

    private func reply() async {
        let message = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isSignedIn, let threadID = Int(thread.id), !isReplySending, !message.isEmpty else { return }
        isReplySending = true
        defer { isReplySending = false }
        switch contentSafety.validateUserGeneratedText(message) {
        case .accepted:
            break
        case .rejected(let reason):
            actionErrorMessage = reason.userMessage
            return
        }
        actionErrorMessage = nil
        do {
            let terms = try? await container.account.termsStatus()
            if terms?.requiresAcceptance == true {
                showingTerms = true
                return
            }
            let post = try await container.community.reply(threadID: threadID, message: message)
            posts.append(post)
            canReply = post.canReply
            replyText = ""
            statusMessage = L10n.forumThreadReplyPublished
        } catch {
            actionErrorMessage = L10n.forumThreadReplyFailed
        }
    }

    private func saveEdit(_ post: ForumPostDTO) async {
        let message = editText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let postID = Int(post.id), message.count >= 2, !isEditing else { return }
        isEditing = true
        defer { isEditing = false }
        switch contentSafety.validateUserGeneratedText(message) {
        case .accepted:
            break
        case .rejected(let reason):
            actionErrorMessage = reason.userMessage
            return
        }
        actionErrorMessage = nil
        do {
            let updated = try await container.community.editPost(postID: postID, message: message)
            if let index = posts.firstIndex(where: { $0.id == post.id }) {
                posts[index] = updated
            }
            editingPost = nil
            statusMessage = L10n.forumThreadEdited
            await load()
        } catch {
            actionErrorMessage = L10n.forumThreadEditFailed
        }
    }

    private func deletePost(_ post: ForumPostDTO) async {
        guard let postID = Int(post.id) else { return }
        pendingDelete = nil
        actionErrorMessage = nil
        do {
            try await container.community.deletePost(postID: postID)
            posts.removeAll { $0.id == post.id }
            statusMessage = L10n.forumThreadDeleted
            // Reload quietly; a reload failure must not look like a delete failure.
            guard !posts.isEmpty else { return }
            await load()
        } catch {
            actionErrorMessage = (error as? APIClientError)?.serverMessage ?? L10n.forumThreadDeleteFailed
        }
    }

}

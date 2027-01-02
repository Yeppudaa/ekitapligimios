import SwiftUI
import EkitapligimCore

/// Native room transcript; requests and interaction state are owned by ChatModel.
@MainActor
struct ChatView: View {
    @Environment(\.winter) private var winter
    @State private var question = Int.random(in: 0..<20)
    @EnvironmentObject private var container: AppContainer
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var initialRoomID: String?
    private let serviceOverride: (any ChatServing)?
    private let signedInOverride: Bool?

    @StateObject private var model = ChatModel()
    @FocusState private var isComposerFocused: Bool
    @State private var showingLogin = false
    @State private var showingRegistration = false
    @State private var isFollowingLatest = true
    @State private var reactionTarget: ChatMessageDTO?
    @State private var loadedSessionRevision: UUID?
    @State private var isVisible = false

    init(initialRoomID: String? = nil, service: (any ChatServing)? = nil, signedIn: Bool? = nil) {
        self.initialRoomID = initialRoomID
        self.serviceOverride = service
        self.signedInOverride = signedIn
    }

    private var signedIn: Bool { signedInOverride ?? container.isSignedIn }

    private var rooms: [ChatRoomDTO] { model.rooms }
    private var capabilities: ChatCapabilitiesDTO { model.capabilities }
    private var selectedRoomID: String? { model.selectedRoomID }
    private var selectedRoom: ChatRoomDTO? { model.selectedRoom }
    private var messages: [ChatMessageDTO] { model.messages }
    private var hasOlder: Bool { model.hasOlder }
    private var isLoadingRooms: Bool { model.isLoadingRooms }
    private var isLoadingMessages: Bool { model.isLoadingMessages }
    private var isLoadingOlder: Bool { model.isLoadingOlder }
    private var isSending: Bool { model.isSending }
    private var errorMessage: String? { model.errorMessage }
    private var sendError: String? { model.sendError }
    private var draft: String { model.draft }
    private var canSend: Bool { signedIn && model.canSend }
    private var sessionReady: Bool { signedIn && model.sessionReady }

    var body: some View {
        ZStack {
            if winter { Winter.paper.ignoresSafeArea() }
            else {
                LinearGradient(colors: [Color(hex: 0xF9FCFC), Color(hex: 0xF2F8F8), Color(hex: 0xFFFCF5)],
                               startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            }
            GeometryReader { geometry in
                let compactHeader = geometry.size.height < 540 || dynamicTypeSize > .large || isComposerFocused
                VStack(spacing: 0) {
                    if !winter || geometry.size.height >= 230 {
                        pinnedChatHeader(compact: compactHeader, width: min(900, geometry.size.width))
                            .frame(maxWidth: .infinity)
                    }
                    transcript.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
                .clipped()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            composer
        }
        .navigationTitle(L10n.chatTitle)
        .modifier(ChatNavigationSubtitleModifier(subtitle: L10n.chatSubtitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if rooms.count > 1 && rooms.contains(where: { $0.isPrivate }) {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(rooms.filter { $0.isPrivate || $0.id == rooms.first?.id || $0.id == selectedRoomID }) { room in
                            Button {
                                reactionTarget = nil
                                Task { await model.selectRoom(room.id) }
                            } label: {
                                Label(room.name, systemImage: room.id == selectedRoomID ? "checkmark" : room.isPrivate ? "lock" : "bubble.left.and.bubble.right")
                            }
                        }
                    } label: {
                        Image(systemName: "bubble.left.and.bubble.right").frame(minWidth: 44, minHeight: 44)
                    }.accessibilityLabel(CommunityRefreshL10n.text("chat.rooms"))
                }
            }
            if !winter {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { Task { await model.loadMessages() } } label: {
                        Image(systemName: "arrow.clockwise").frame(minWidth: 44, minHeight: 44)
                    }.accessibilityLabel(L10n.chatRefresh)
                }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(L10n.commonDismiss) { isComposerFocused = false }
                    .accessibilityIdentifier("keyboard-dismiss")
            }
        }
        .sheet(isPresented: $showingLogin) { LoginView() }
        .sheet(isPresented: $showingRegistration) { LoginView(initialMode: .register) }
        .sheet(item: $reactionTarget) { message in
            ChatReactionPicker(
                options: model.reactionOptions,
                selectedID: message.visitorReactionId
            ) { id in
                reactionTarget = nil
                Task { await model.setReaction(messageID: message.id, reactionID: id) }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .task(id: container.sessionRevision) {
            reactionTarget = nil
            model.setBlockedUsers(Set(container.blockedUserIDs.map(String.init)))
            if loadedSessionRevision == container.sessionRevision, !model.rooms.isEmpty {
                await model.resume()
            } else {
                loadedSessionRevision = container.sessionRevision
                await model.connect(service: serviceOverride ?? container.chat, signedIn: signedIn, initialRoomID: initialRoomID)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await model.resume(visible: isVisible) }
            } else {
                isComposerFocused = false
                model.disconnect()
                reactionTarget = nil
            }
        }
        .onChange(of: container.blockedUserIDs) { _, blockedIDs in
            model.setBlockedUsers(Set(blockedIDs.map(String.init)))
        }
        .onAppear { isVisible = true }
        .onDisappear {
            isComposerFocused = false
            isVisible = false
            model.disconnect()
        }
    }

    // MARK: Hero + odalar

    /// The artwork and current-room status stay still; only the transcript scrolls.
    @ViewBuilder private func pinnedChatHeader(compact: Bool, width: CGFloat) -> some View {
        if winter {
            winterSalon(compact: compact)
                .padding(.horizontal, 12).padding(.vertical, 8).frame(width: width)
                .accessibilityElement(children: .contain).accessibilityIdentifier("chat-pinned-header")
        } else { classicChatHeader(compact: compact, width: width) }
    }

    private func classicChatHeader(compact: Bool, width: CGFloat) -> some View {
        VStack(spacing: 8) {
            if !compact {
                ModernHeroView(
                    artwork: "community_reader_salon",
                    eyebrow: CommunityRefreshL10n.text("chat.eyebrow"),
                    title: CommunityRefreshL10n.text("chat.title"),
                    subtitle: CommunityRefreshL10n.text("chat.body"),
                    minHeight: 190
                )
                .accessibilityIdentifier("chat-pinned-artwork")
            }
            HStack(spacing: 10) {
                Image(systemName: sessionReady ? "bubble.left.and.bubble.right.fill" : "eye")
                    .foregroundStyle(EKitapligimPalette.chatTeal)
                    .frame(width: 38, height: 38)
                    .background(EKitapligimPalette.chatTealSoft, in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(selectedRoom?.name ?? L10n.chatTitle)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(EKitapligimPalette.chatInk)
                        .lineLimit(1)
                    Text(chatHeroStatusText).font(.caption2).foregroundStyle(EKitapligimPalette.chatMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }.frame(maxWidth: .infinity, alignment: .leading)
                if let room = selectedRoom { onlinePill(for: room, selected: false) }
            }
            .padding(.horizontal, 13).padding(.vertical, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(EKitapligimPalette.chatBorder))
        }
        .padding(.horizontal, 14).padding(.top, 8).padding(.bottom, 8)
        .frame(width: width)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(pinnedChatHeaderAccessibilityText(compact: compact))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("chat-pinned-header")
        .contentShape(.accessibility, Rectangle())
    }

    private func pinnedChatHeaderAccessibilityText(compact: Bool) -> String {
        var parts: [String] = []
        if !compact {
            parts.append(CommunityRefreshL10n.text("chat.eyebrow"))
            parts.append(CommunityRefreshL10n.text("chat.title"))
            parts.append(CommunityRefreshL10n.text("chat.body"))
        }
        parts.append(selectedRoom?.name ?? L10n.chatTitle)
        parts.append(chatHeroStatusText)
        if let room = selectedRoom {
            parts.append(room.userCount > 0 ? L10n.chatOnlineCount(room.userCount) : L10n.chatRoomOpen)
        }
        return parts.filter { !$0.isEmpty }.joined(separator: ". ")
    }

    private func winterSalon(compact: Bool) -> some View {
        let prompt = WinterL10n.text("salon.q\(question)")
        return VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                if !compact { Text(WinterL10n.text("premiumBrand")).font(Winter.sans(10, bold: true)).foregroundStyle(Winter.gold) }
                (Text(WinterL10n.text("salon.head") + " ").font(Winter.title(compact ? 21 : 26)).foregroundColor(Winter.cream)
                 + Text(WinterL10n.text("salon.end")).font(Winter.title(compact ? 21 : 26, italic: true)).foregroundColor(Winter.gold))
            }
            .padding(12).frame(maxWidth: .infinity, minHeight: compact ? 64 : 116, alignment: .leading)
            .background(LinearGradient(stops: [.init(color: Winter.night, location: 0),
                .init(color: Winter.night.opacity(0.82), location: 0.38), .init(color: .clear, location: 0.68)],
                startPoint: .leading, endPoint: .trailing))
            .background { WinterArtwork(name: "ny_okur_1200", focus: 1) }
            .accessibilityIdentifier("chat-pinned-artwork")
            .overlay(alignment: .topTrailing) {
                Button {
                    Task { await model.reloadRooms(signedIn: signedIn, initialRoomID: selectedRoomID) }
                } label: {
                    Image(systemName: "arrow.clockwise").foregroundStyle(Winter.gold).frame(width: 33, height: 33)
                        .background(Winter.night.opacity(0.86), in: Circle()).frame(width: 48, height: 48)
                }.disabled(isLoadingRooms || isSending).accessibilityLabel(L10n.chatRefresh)
                    .accessibilityIdentifier("chat.refresh")
            }
            .overlay(alignment: .bottomTrailing) {
                if let room = selectedRoom, !compact, room.userCount > 0 {
                    Text(WinterL10n.count("salon.online", room.userCount)).font(Winter.sans(11))
                        .foregroundStyle(Winter.cream).padding(8).background(Winter.night.opacity(0.86), in: Capsule()).padding(8)
                }
            }
            if !compact {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(WinterL10n.text("salon.daily")).font(Winter.sans(10, bold: true)).foregroundStyle(Winter.gold)
                        Text(prompt).font(Winter.title(14).bold()).foregroundStyle(Winter.cream)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        if !signedIn { showingLogin = true }
                        else if canSend { model.prepareAnswer(to: prompt); isComposerFocused = true }
                    } label: {
                        Text(WinterL10n.text("salon.reply")).font(Winter.sans(12, bold: true)).foregroundStyle(Winter.ink)
                            .padding(.horizontal, 12).frame(minHeight: 44).background(Winter.gold, in: Capsule())
                    }.disabled(signedIn && !canSend).accessibilityIdentifier("chat.daily.reply")
                }.padding(12).background(Winter.pine)
            }
        }.clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func onlinePill(for room: ChatRoomDTO, selected: Bool) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(selected ? Color.white : Color(hex: 0x1CB879))
                .frame(width: 6, height: 6)
            Text(room.userCount > 0 ? L10n.chatOnlineCount(room.userCount) : L10n.chatRoomOpen)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(selected ? .white : Color(hex: 0x08734E))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            selected ? Color.white.opacity(0.16) : Color(hex: 0xE5FAF1),
            in: Capsule()
        )
    }

    private var chatHeroStatusText: String {
        if sessionReady { return L10n.chatStatusMember }
        if signedIn { return L10n.chatStatusSecureRead }
        return L10n.chatStatusGuest
    }

    // MARK: Mesaj listesi

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if isLoadingRooms && rooms.isEmpty {
                        chatLoadingCard(title: L10n.chatRoomsLoading)
                    } else if rooms.isEmpty {
                        if let errorMessage {
                            chatReconnectCard(message: errorMessage) {
                                Task { await model.reloadRooms(signedIn: signedIn) }
                            }
                        } else {
                            chatEmptyCard(message: L10n.chatRoomsEmpty)
                        }
                    } else {
                        if hasOlder {
                            Button {
                                Task { await model.loadOlder() }
                            } label: {
                                HStack(spacing: 7) {
                                    if isLoadingOlder {
                                        ProgressView()
                                            .controlSize(.small)
                                            .tint(EKitapligimPalette.chatTeal)
                                    } else {
                                        Image(systemName: "clock.arrow.circlepath")
                                            .font(.system(size: 17, weight: .semibold))
                                            .accessibilityHidden(true)
                                    }
                                    Text(isLoadingOlder ? L10n.commonLoading : L10n.chatLoadOlder)
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(EKitapligimPalette.chatTeal)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(EKitapligimPalette.chatTealSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .accessibilityLabel(L10n.chatLoadOlder)
                            .buttonStyle(.plain)
                            .disabled(isLoadingOlder)
                        }

                        if isLoadingMessages && messages.isEmpty {
                            chatLoadingCard(title: L10n.chatMessagesLoading)
                        } else if let errorMessage, messages.isEmpty {
                            chatReconnectCard(message: errorMessage) {
                                Task { await model.reloadRooms(signedIn: signedIn) }
                            }
                        } else if messages.isEmpty {
                            chatEmptyCard(message: L10n.chatMessagesEmpty)
                        } else {
                            ForEach(messages.filter { message in
                                guard let userID = Int(message.userId) else { return true }
                                return !container.blockedUserIDs.contains(userID)
                            }) { message in
                                ChatMessageBubble(
                                    message: message,
                                    canInteract: model.canSend,
                                    isReacting: model.reactingMessageIDs.contains(message.id),
                                    onQuote: {
                                        model.quote(message)
                                        isComposerFocused = true
                                    },
                                    onReact: { reactionTarget = message },
                                    onSelectReaction: { id in
                                        Task { await model.setReaction(messageID: message.id, reactionID: id) }
                                    },
                                    onBlocked: { model.removeBlockedUser(message.userId) }
                                )
                                .id(message.id)
                                .onAppear { model.setMessageVisible(message.id, visible: true) }
                                .onDisappear { model.setMessageVisible(message.id, visible: false) }
                            }
                        }
                    }
                    Color.clear.frame(height: 1)
                    .id("chat-latest")
                    .onAppear { isFollowingLatest = true }
                    .onDisappear { isFollowingLatest = false }
                }
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .accessibilityIdentifier("chat-transcript")
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: messages.last?.id) { _, id in
                guard isFollowingLatest, let id else { return }
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(id, anchor: .bottom) }
            }
            .onChange(of: model.scrollRequest) { _, _ in
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("chat-latest", anchor: .bottom) }
            }
        }
    }

    // MARK: Mesaj yazma

    @ViewBuilder private var composer: some View {
        VStack(spacing: 8) {
            if let sendError {
                Text(sendError)
                    .font(.caption2)
                    .foregroundStyle(EKitapligimPalette.danger)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if !signedIn && winter {
                Text(WinterL10n.text("salon.join")).font(Winter.title(17).bold()).foregroundStyle(Winter.ink)
                HStack(spacing: 9) {
                    Button { showingLogin = true } label: {
                        WinterPill(text: L10n.commonLogin, style: .outline, compact: true, expanded: true)
                    }.accessibilityIdentifier("chat.guest.login")
                    Button { showingRegistration = true } label: {
                        WinterPill(text: WinterL10n.text("salon.register"), arrow: true, compact: true, expanded: true)
                    }.accessibilityIdentifier("chat.guest.register")
                }.buttonStyle(.plain)
            } else if !signedIn {
                chatAccessCallToAction(
                    icon: "arrow.right.circle.fill",
                    title: L10n.chatComposerGuestTitle,
                    subtitle: L10n.chatComposerGuestSubtitle,
                    buttonTitle: L10n.commonLogin
                ) {
                    showingLogin = true
                }
            } else if signedIn && isLoadingRooms {
                chatSessionPreparing
            } else if signedIn && !capabilities.authenticated {
                chatAccessCallToAction(
                    icon: "wifi.slash",
                    title: L10n.chatComposerSessionTitle,
                    subtitle: L10n.chatComposerSessionSubtitle,
                    buttonTitle: L10n.chatSessionRefresh
                ) {
                    Task {
                        await container.refreshSessionData()
                        await model.reloadRooms(signedIn: signedIn)
                    }
                }
            } else if !capabilities.canUse || selectedRoom?.isReadOnly == true {
                readOnlyNotice(
                    title: L10n.chatComposerReadOnlyTitle,
                    subtitle: selectedRoom?.isReadOnly == true
                        ? L10n.chatComposerReadOnlySubtitle
                        : L10n.chatComposerNoPermission
                )
            } else if !(selectedRoom?.canSend ?? false) {
                readOnlyNotice(
                    title: L10n.chatComposerReadOnlyTitle,
                    subtitle: L10n.chatComposerNoPermission
                )
            } else {
                if let quoted = model.quotedMessage {
                    HStack(alignment: .top, spacing: 8) {
                        ChatQuotePreview(username: quoted.username, message: quoted.message, onDark: false,
                                         lineLimit: dynamicTypeSize.isAccessibilitySize ? 1 : 3)
                        Button {
                            model.cancelQuote()
                            // Replying raised the keyboard; with nothing typed, cancelling lowers it
                            // again so the actions under the composer become tappable.
                            if model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                isComposerFocused = false
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(EKitapligimPalette.chatMuted)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.chatCancelReply)
                        .accessibilityIdentifier("chat-cancel-reply")
                    }
                    .accessibilityElement(children: .contain)
                }
                HStack(alignment: .bottom, spacing: 9) {
                    HStack(spacing: 8) {
                        Image(systemName: "person.fill")
                            .font(.subheadline)
                            .foregroundStyle(EKitapligimPalette.chatTeal)
                            .accessibilityHidden(true)
                        TextField(L10n.chatComposerPlaceholder, text: $model.draft, axis: .vertical)
                            .focused($isComposerFocused)
                            .lineLimit(1...(dynamicTypeSize.isAccessibilitySize ? 2 : 4))
                            .accessibilityIdentifier("chat-composer")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color(hex: 0xF8FCFC))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(
                                isComposerFocused ? EKitapligimPalette.chatTeal : Color(hex: 0xD8E3E4),
                                lineWidth: 1
                            )
                    }

                    Button {
                        Task { await model.send() }
                    } label: {
                        Group {
                            if isSending {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "paperplane.fill")
                                    .font(.subheadline)
                                    .accessibilityHidden(true)
                                    .foregroundStyle(.white)
                            }
                        }
                        .frame(width: 50, height: 50)
                        .background(
                            canSend ? EKitapligimPalette.chatTeal : Color(hex: 0xCCD6D9),
                            in: RoundedRectangle(cornerRadius: 17, style: .continuous)
                        )
                    }
                    .accessibilityLabel(L10n.chatComposerSend)
                    .accessibilityIdentifier("chat-send")
                    .buttonStyle(.plain)
                    .disabled(!canSend || isSending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(.ultraThinMaterial)
        .background(Color.white.opacity(0.92))
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: 22,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 22,
                style: .continuous
            )
        )
        .overlay {
            UnevenRoundedRectangle(
                topLeadingRadius: 22,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 22,
                style: .continuous
            )
            .stroke(EKitapligimPalette.chatBorder, lineWidth: 1)
        }
    }

    private var chatSessionPreparing: some View {
        HStack(spacing: 12) {
            ProgressView()
                .tint(EKitapligimPalette.chatTeal)
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.chatSessionPreparingTitle)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(EKitapligimPalette.chatInk)
                Text(L10n.chatSessionPreparingSubtitle)
                    .font(.caption2)
                    .foregroundStyle(EKitapligimPalette.chatMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func chatLoadingCard(title: String) -> some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(EKitapligimPalette.chatTeal)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(EKitapligimPalette.chatInk)
                .multilineTextAlignment(.center)
            Text(L10n.chatRoomsLoadingSubtitle)
                .font(.system(size: 11))
                .foregroundStyle(EKitapligimPalette.chatMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 34)
        .padding(.vertical, 28)
        .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(EKitapligimPalette.chatBorder, lineWidth: 1)
        }
    }

    private func chatEmptyCard(message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.title)
                .foregroundStyle(EKitapligimPalette.chatTeal)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(EKitapligimPalette.chatMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(EKitapligimPalette.chatBorder, lineWidth: 1)
        }
    }

    private func chatReconnectCard(message: String, retry: @escaping () -> Void) -> some View {
        VStack(spacing: 11) {
            Image(systemName: "wifi.slash")
                .font(.title2)
                .foregroundStyle(EKitapligimPalette.chatTeal)
                .frame(width: 58, height: 58)
                .background(EKitapligimPalette.chatTealSoft, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            Text(L10n.chatReconnectTitle)
                .font(.headline.weight(.heavy))
                .foregroundStyle(EKitapligimPalette.chatInk)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.caption)
                .foregroundStyle(EKitapligimPalette.chatMuted)
                .multilineTextAlignment(.center)
            Button(action: retry) {
                Label(L10n.chatReconnect, systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(EKitapligimPalette.chatTeal, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(26)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [.white, Color(hex: 0xFFFAF0)], startPoint: .top, endPoint: .bottom),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color(hex: 0xE2D7C5), lineWidth: 1)
        }
    }

    private func chatAccessCallToAction(
        icon: String,
        title: String,
        subtitle: String,
        buttonTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        (dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(EKitapligimPalette.chatTeal)
                .frame(width: 44, height: 44)
                .background(
                    LinearGradient(
                        colors: [EKitapligimPalette.chatTealSoft, Color(hex: 0xFFF4DD)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(EKitapligimPalette.chatInk)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(EKitapligimPalette.chatMuted)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            Button(action: action) {
                Text(buttonTitle)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(EKitapligimPalette.chatTeal, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private func readOnlyNotice(title: String, subtitle: String) -> some View {
        HStack(alignment: .center, spacing: 11) {
            Image(systemName: "eye.fill")
                .font(.body)
                .foregroundStyle(EKitapligimPalette.chatTeal)
                .frame(width: 42, height: 42)
                .background(EKitapligimPalette.chatTealSoft, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(EKitapligimPalette.chatInk)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(EKitapligimPalette.chatMuted)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
        }
    }

}

private struct ChatNavigationSubtitleModifier: ViewModifier {
    let subtitle: String

    @ViewBuilder
    func body(content: Content) -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.navigationSubtitle(subtitle)
        } else {
            content
        }
#else
        content
#endif
    }
}

// MARK: - Mesaj baloncuğu

struct ChatMessageBubble: View {
    @Environment(\.winter) private var winter
    @ScaledMetric(relativeTo: .caption) private var reactionChipWidth = 76.0
    let message: ChatMessageDTO
    let canInteract: Bool
    let isReacting: Bool
    let onQuote: () -> Void
    let onReact: () -> Void
    let onSelectReaction: (Int) -> Void
    let onBlocked: () -> Void

    private var profileMemberID: String? {
        message.profileMemberID
    }

    var body: some View {
        if winter && message.isAnnouncement {
            salonAnnouncement
        } else if message.isAnnouncement {
            announcement
        } else {
            bubble
        }
    }

    private var isVipNotice: Bool { message.isVipAnnouncement }
    private var announcementInk: Color { isVipNotice ? VipStyle.ink : EKitapligimPalette.chatAnnouncementInk }

    private var salonAnnouncement: some View {
        HStack(spacing: 9) {
            Image(systemName: isVipNotice ? "diamond.fill" : "sparkles").font(.system(size: 13))
                .frame(width: 25, height: 25).background(Winter.gold.opacity(0.24), in: Circle())
            if let person = message.linkedAnnouncementMember {
                MemberProfileLink(memberID: person.userId) {
                    (Text(person.username + " ").bold() + Text(EKitapligimFormat.plainText(person.body)))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }.accessibilityLabel(L10n.chatOpenProfile(person.username))
                    .accessibilityValue(EKitapligimFormat.plainText(person.body))
                    .accessibilityIdentifier("chat-announcement-member-\(message.id)")
            } else {
                Text(EKitapligimFormat.plainText(message.message)).frame(maxWidth: .infinity, alignment: .leading)
            }
        }.font(Winter.sans(12)).multilineTextAlignment(.leading)
            .foregroundStyle(isVipNotice ? VipStyle.ink : Color(hex: 0x785012))
            .padding(.horizontal, 10).padding(.vertical, message.linkedAnnouncementMember == nil ? 8 : 0)
            .background(isVipNotice ? Color(hex: 0xF0E5FF) : Color(hex: 0xFFFAEF), in: RoundedRectangle(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(isVipNotice ? Color(hex: 0xD1C2E9) : Winter.edge) }
    }

    private var announcement: some View {
        HStack(alignment: .top, spacing: 10) {
            Group {
                if isVipNotice {
                    Text(MembershipTier.vip.emoji)
                        .font(.title3)
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else {
                    Image(systemName: "megaphone.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(
                            LinearGradient(
                                colors: [EKitapligimPalette.chatAmber, Color(hex: 0xC47E0A)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(isVipNotice ? VipL10n.text("vipAnnouncement") : L10n.chatAnnouncementLabel)
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(isVipNotice ? Color(hex: 0x6A4BB0) : EKitapligimPalette.chatAmber)
                if let member = message.linkedAnnouncementMember {
                    MemberProfileLink(memberID: member.userId) {
                        Text(member.username)
                            .font(.subheadline.weight(.bold))
                            .underline()
                            .foregroundStyle(announcementInk)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(L10n.chatOpenProfile(member.username))
                    .accessibilityIdentifier("chat-announcement-member-\(message.id)")
                }
                Text(EKitapligimFormat.plainText(message.linkedAnnouncementMember?.body ?? message.message))
                    .font(isVipNotice ? Font.subheadline.weight(.bold) : Font.subheadline)
                    .foregroundStyle(announcementInk)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("chat-announcement-body-\(message.id)")
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: isVipNotice ? [Color(hex: 0xF0E5FF), Color(hex: 0xE1F7F5)]
                    : [EKitapligimPalette.chatAnnouncement, Color(hex: 0xFFF0CC)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isVipNotice ? Color(hex: 0xD1C2E9) : EKitapligimPalette.chatAnnouncementBorder, lineWidth: 1)
        }
        .shadow(color: (isVipNotice ? VipStyle.violet : EKitapligimPalette.chatAmber).opacity(0.12), radius: 8, y: 3)
    }

    private var bubble: some View {
        HStack(alignment: .top, spacing: 8) {
            if message.isMine { Spacer(minLength: 20) }
            if !message.isMine {
                MemberProfileLink(memberID: profileMemberID) {
                    ReaderAvatar(userID: profileMemberID, urlString: message.avatarUrl, username: message.username, size: 38) {
                        if winter {
                            WinterReaderPhoto(name: message.username, avatar: message.avatarUrl, size: 40,
                                              admin: message.isAdmin || message.roleType.lowercased() == "admin",
                                              vip: message.hasVipUsername, premium: message.hasPremiumUsername)
                        } else if message.hasVipUsername {
                            VipAvatarFrame(size: 40) { diameter in
                                EKAvatar(urlString: message.avatarUrl, username: message.username, size: diameter,
                                         cornerRadius: 0, background: Color(hex: 0x2C2954), foreground: VipStyle.mint)
                            }
                        } else {
                            EKAvatar(
                                urlString: message.avatarUrl,
                                username: message.username,
                                size: 36,
                                background: message.isBot ? EKitapligimPalette.chatBotBubble : EKitapligimPalette.chatTealSoft,
                                foreground: message.isBot ? Color(hex: 0x95610A) : EKitapligimPalette.chatTeal
                            )
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(L10n.chatOpenProfile(message.username))
                .accessibilityIdentifier("chat-avatar-\(message.id)")
            }
            VStack(alignment: message.isMine ? .trailing : .leading, spacing: 5) {
                VStack(alignment: .leading, spacing: 8) {
                    if !message.isMine {
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                senderName
                                if let roleBadge { badge(roleBadge) }
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                senderName
                                if let roleBadge { badge(roleBadge) }
                            }
                        }
                    }
                    if let quote = message.quotedMessage {
                        ChatQuotePreview(username: quote.username, message: quote.message, onDark: message.isMine)
                    }
                    Text(EKitapligimFormat.plainText(message.message))
                        .font(.body)
                        .foregroundStyle(message.isMine ? .white : EKitapligimPalette.chatInk)
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("chat-message-\(message.id)")
                    Text(timestampLabel)
                        .font(.caption2)
                        .foregroundStyle(message.isMine ? Color.white.opacity(0.82) : EKitapligimPalette.chatMuted)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { bubbleBackground }
                .clipShape(chatBubbleShape)
                .overlay {
                    if !message.isMine { chatBubbleShape.stroke(EKitapligimPalette.chatBorder, lineWidth: 1) }
                }
                .shadow(color: EKitapligimPalette.chatTeal.opacity(message.isMine ? 0.12 : 0.04), radius: 6, y: 3)

                if !message.reactions.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: min(reactionChipWidth, 160)), spacing: 6)], alignment: .leading, spacing: 6) {
                        ForEach(message.reactions) { reaction in
                            Button {
                                onSelectReaction(message.visitorReactionId == reaction.reactionId ? 0 : reaction.reactionId)
                            } label: {
                                ViewThatFits(in: .horizontal) {
                                    HStack(spacing: 4) {
                                        ChatReactionSymbol(reaction: reaction)
                                        Text(reaction.count.formatted()).font(.caption.weight(.semibold))
                                    }
                                    VStack(spacing: 2) {
                                        ChatReactionSymbol(reaction: reaction)
                                        Text(reaction.count.formatted()).font(.caption.weight(.semibold))
                                    }
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .frame(minHeight: 44)
                                .frame(maxWidth: .infinity)
                                .foregroundStyle(EKitapligimPalette.chatTeal)
                                .background(
                                    message.visitorReactionId == reaction.reactionId ? EKitapligimPalette.chatTealSoft : Color.white,
                                    in: Capsule()
                                )
                                .overlay(Capsule().stroke(EKitapligimPalette.chatBorder))
                            }
                            .buttonStyle(.plain)
                            .disabled(!canInteract || !message.canReact || isReacting)
                            .accessibilityLabel(L10n.chatReactionCount(reaction.title, reaction.count))
                            .accessibilityAddTraits(message.visitorReactionId == reaction.reactionId ? .isSelected : [])
                            .accessibilityIdentifier("chat-reaction-\(message.id)-\(reaction.reactionId)")
                        }
                    }
                }
                HStack(spacing: 6) {
                    if canInteract && message.canQuote {
                        Button(action: onQuote) {
                            Image(systemName: "arrowshape.turn.up.left")
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                            .accessibilityLabel(L10n.chatReply)
                            .accessibilityIdentifier("chat-reply-\(message.id)")
                    }
                    if canInteract && message.canReact {
                        Button(action: onReact) {
                            Group {
                                if isReacting { ProgressView().controlSize(.small) }
                                else { Image(systemName: "face.smiling") }
                            }
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                        }
                        .disabled(isReacting)
                        .accessibilityLabel(L10n.chatReact)
                        .accessibilityIdentifier("chat-react-\(message.id)")
                    }
                    if !message.isMine, let contentID = Int(message.id) {
                        UGCSafetyMenu(type: .chatMessage, contentID: contentID,
                                      userID: Int(message.userId), onBlocked: onBlocked)
                            .frame(width: 44, height: 44)
                    }
                }
                .buttonStyle(.plain)
                .font(.body)
                .foregroundStyle(EKitapligimPalette.chatTeal)
                .frame(maxWidth: .infinity, alignment: message.isMine ? .trailing : .leading)
            }
            .frame(maxWidth: .infinity)
            if !message.isMine { Spacer(minLength: 8) }
        }
        .frame(maxWidth: .infinity, alignment: message.isMine ? .trailing : .leading)
        .accessibilityElement(children: .contain)
    }

    private var senderName: some View {
        MemberProfileLink(memberID: profileMemberID) {
            ReaderName(userID: profileMemberID, name: message.username) {
                if message.hasVipUsername {
                    ChatVipUsername(username: message.username)
                } else if message.hasPremiumUsername {
                    ChatPremiumUsername(username: message.username)
                } else {
                    Text(message.username)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(message.isBot ? Color(hex: 0x95610A) : EKitapligimPalette.chatTeal)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .font(.caption.weight(.bold))
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(L10n.chatOpenProfile(message.username))
        .accessibilityValue(message.hasVipUsername ? VipL10n.text("vipMember")
            : (message.hasPremiumUsername ? L10n.profileRolePremiumMember : ""))
        .accessibilityIdentifier("chat-username-\(message.id)")
    }

    private func badge(_ title: String) -> some View {
        Text(title)
            .font(.caption2.weight(.bold))
            .foregroundStyle(EKitapligimPalette.chatAmber)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(EKitapligimPalette.chatAnnouncement, in: Capsule())
    }

    private var timestampLabel: String {
        EKitapligimFormat.relativeTime(message.messageDate) + (message.isEdited ? L10n.chatEdited : "")
    }

    @ViewBuilder
    private var bubbleBackground: some View {
        if winter {
            message.isMine ? EKitapligimPalette.chatTeal : message.isBot ? Color(hex: 0xFFFAEF) : Color.white
        } else if message.isMine {
            LinearGradient(
                colors: [EKitapligimPalette.chatTeal, Color(hex: 0x046B70)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else if message.isBot {
            LinearGradient(
                colors: [EKitapligimPalette.chatBotBubble, Color(hex: 0xFFF0D4)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            Color.white
        }
    }

    private var chatBubbleShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: winter ? (message.isMine ? 18 : 5) : 16,
            bottomLeadingRadius: winter ? 18 : message.isMine ? 16 : 5,
            bottomTrailingRadius: winter ? 18 : message.isMine ? 5 : 16,
            topTrailingRadius: winter ? (message.isMine ? 5 : 18) : 16,
            style: .continuous
        )
    }

    private var roleBadge: String? {
        if message.isAdmin { return L10n.chatRoleAdmin }
        if message.isModerator || message.isStaff { return L10n.chatRoleModerator }
        return nil
    }

}

struct ChatQuotePreview: View {
    let username: String
    let message: String
    let onDark: Bool
    var lineLimit: Int? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            RoundedRectangle(cornerRadius: 2)
                .fill(onDark ? Color.white.opacity(0.8) : EKitapligimPalette.chatTeal)
                .frame(width: 3)
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.chatReplyTo(username))
                    .font(.caption.weight(.bold))
                Text(EKitapligimFormat.plainText(message))
                    .font(.caption)
                    .lineLimit(lineLimit)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(onDark ? Color.white.opacity(0.9) : EKitapligimPalette.chatInk)
        .padding(10)
        .background(onDark ? Color.white.opacity(0.12) : EKitapligimPalette.chatTealSoft,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private struct ChatReactionSymbol: View {
    let reaction: ChatReactionDTO

    var body: some View {
        Group {
            if !reaction.emoji.isEmpty {
                Text(reaction.emoji).font(.title3)
            } else if let raw = reaction.imageUrl, let url = URL(string: raw), url.scheme == "https" {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        if reaction.spriteMode, let sprite = reaction.spriteParams {
                            Canvas { context, size in
                                let resolved = context.resolve(image)
                                if let viewport = sprite.viewport(imageWidth: resolved.size.width,
                                                                  imageHeight: resolved.size.height,
                                                                  size: min(size.width, size.height)) {
                                    context.clip(to: Path(CGRect(x: viewport.insetX, y: viewport.insetY,
                                                                width: viewport.cellWidth, height: viewport.cellHeight)))
                                    context.draw(resolved, in: CGRect(x: viewport.offsetX, y: viewport.offsetY,
                                                                     width: viewport.sheetWidth, height: viewport.sheetHeight))
                                } else {
                                    context.draw(context.resolve(Image(systemName: "face.smiling")),
                                                 in: CGRect(origin: .zero, size: size))
                                }
                            }
                        } else if !reaction.spriteMode {
                            image.resizable().scaledToFit()
                        } else {
                            Image(systemName: "face.smiling")
                        }
                    } else {
                        Image(systemName: "face.smiling")
                    }
                }
                .frame(width: 24, height: 24)
            } else {
                Image(systemName: "face.smiling").font(.title3)
            }
        }
        .accessibilityHidden(true)
    }
}

struct ChatReactionPicker: View {
    let options: [ChatReactionDTO]
    let selectedID: Int
    let onSelect: (Int) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 12)], spacing: 12) {
                    ForEach(options) { reaction in
                        Button { onSelect(selectedID == reaction.reactionId ? 0 : reaction.reactionId) } label: {
                            VStack(spacing: 8) {
                                ChatReactionSymbol(reaction: reaction)
                                Text(reaction.title)
                                    .font(.subheadline.weight(.semibold))
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, minHeight: 80)
                            .foregroundStyle(EKitapligimPalette.chatInk)
                            .background(selectedID == reaction.reactionId ? EKitapligimPalette.chatTealSoft : Color(hex: 0xF4F7F8),
                                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(reaction.title)
                        .accessibilityAddTraits(selectedID == reaction.reactionId ? .isSelected : [])
                        .accessibilityIdentifier("chat-picker-reaction-\(reaction.reactionId)")
                    }
                }
                .padding(16)
                if selectedID > 0 {
                    Button(L10n.chatRemoveReaction) { onSelect(0) }
                        .padding(12)
                        .frame(minHeight: 44)
                }
            }
            .navigationTitle(L10n.chatReact)
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

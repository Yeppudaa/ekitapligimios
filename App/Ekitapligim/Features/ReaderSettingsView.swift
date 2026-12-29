import SwiftUI
import EkitapligimCore

struct ReaderAccountSettingsView: View {
    @EnvironmentObject private var container: AppContainer
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model: ReaderAccountModel
    let navigate: (AppRoute) -> Void
    @State private var removal: ReaderAccountRowDTO?
    @State private var discard = false
    @State private var passwordBusy = false
    @State private var refreshPending = false

    init(service: any ReaderAccountServing, owner: String, setting: ReaderSetting, navigate: @escaping (AppRoute) -> Void) {
        _model = StateObject(wrappedValue: ReaderAccountModel(service: service, owner: owner, section: setting))
        self.navigate = navigate
    }
    private var key: String { model.section.rawValue }
    private var locked: Bool { model.busy || passwordBusy }
    private let teal = Color(hex: 0x00665C)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let page = model.page {
                    if model.section.editable { editor }
                    else if model.section == .security { security }
                    else { list(page) }
                }
                if model.busy { ProgressView().frame(maxWidth: .infinity) }
                if let error = model.error {
                    EKInlineError(message: AccountL10n.text("error." + error.rawValue), retryTitle: L10n.commonRefresh) {
                        if model.dirty { refreshPending = true; discard = true }
                        else { Task { await model.load(model.page?.page ?? 1) } }
                    }
                }
                if let notice = model.notice {
                    Label(AccountL10n.text(notice), systemImage: "checkmark.circle").foregroundStyle(teal)
                }
            }
            .frame(maxWidth: 680).padding(14).frame(maxWidth: .infinity)
        }
        .foregroundStyle(Winter.ink).background(Winter.paper.ignoresSafeArea()).tint(teal)
        .scrollDismissesKeyboard(.interactively).interactiveDismissDisabled(model.dirty || locked)
        .navigationTitle(AccountL10n.text(key + ".title")).navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden().toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    if model.dirty { refreshPending = false; discard = true } else { dismiss() }
                } label: {
                    Image(systemName: "arrow.left").frame(width: 44, height: 44)
                }.disabled(locked).accessibilityLabel(L10n.commonClose)
            }
        }
        .confirmationDialog(AccountL10n.text("discard"), isPresented: $discard, titleVisibility: .visible) {
            Button(AccountL10n.text("discardYes"), role: .destructive) {
                if refreshPending { Task { await model.load() } } else { dismiss() }
            }
            Button(L10n.commonCancel, role: .cancel) {}
        }
        .alert(model.section.removable ? AccountL10n.text("remove." + key) : "", isPresented: Binding(
            get: { removal != nil }, set: { if !$0 { removal = nil } }
        ), presenting: removal) { row in
            Button(AccountL10n.text("remove." + key), role: .destructive) {
                Task {
                    if await model.remove(row), model.section == .ignored,
                       model.owner == container.profileState?.id, let id = Int(row.id) { container.forgetBlockedUser(id) }
                }
            }
            Button(L10n.commonCancel, role: .cancel) {}
        } message: { row in Text(String(format: AccountL10n.text("confirm"), row.title)) }
        .task { if model.page == nil { await model.load() } }
    }

    @ViewBuilder private var security: some View {
        let methods = model.values["two_step"] ?? ""
        VStack(alignment: .leading, spacing: 7) {
            Label(AccountL10n.text("twoStep"), systemImage: "checkmark.shield.fill").font(Winter.title(18).bold())
            Text(methods.isEmpty ? AccountL10n.text("off") : methods).foregroundStyle(Winter.gold)
            Text(AccountL10n.text("passkeys") + "  " + (model.values["passkeys"] ?? "0"))
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(Winter.cream).background(Winter.sky, in: RoundedRectangle(cornerRadius: 20))
        if model.values["password"] == "1" {
            AccountSecurityView(currentEmail: "", inline: true, passwordOnly: true, busyChanged: { passwordBusy = $0 }) {}
        } else { Text(AccountL10n.text("security.passwordless")) }
    }

    @ViewBuilder private var editor: some View {
        Group {
            switch model.section {
            case .privacy:
                panel("visibility") { toggles(["visible", "activity_visible", "show_dob_date", "show_dob_year"]) }
                panel("access") {
                    choice("allow_view_profile")
                    choice("allow_post_profile", restricted: true)
                    choice("allow_send_personal_conversation", restricted: true)
                    choice("allow_receive_news_feed")
                    choice("allow_view_identities")
                }
            case .preferences:
                panel("notifications") { toggles(["email_on_conversation", "push_on_conversation", "receive_admin_email"]) }
                panel("watch") {
                    toggles(["content_show_signature"])
                    choice("creation_watch_state", watch: true)
                    choice("interaction_watch_state", watch: true)
                }
            case .newsletter:
                panel("newsletter") {
                    Text(AccountL10n.text("newsletter.hint"))
                    toggles(["weekly", "new_books", "community", "general", "premium", "all_promotional"])
                }
            case .signature:
                panel("signature") {
                    Text(AccountL10n.text("signature.hint"))
                    TextField(AccountL10n.text("signature.title"), text: value("signature"), axis: .vertical)
                        .lineLimit(5...15).padding(12).background(Winter.paper, in: RoundedRectangle(cornerRadius: 14))
                        .accessibilityLabel(AccountL10n.text("signature.title")).accessibilityIdentifier("account.signature.text")
                }
            default: EmptyView()
            }
        }.disabled(locked)
        Button {
            Task { if await model.save() { await container.refreshSessionData() } }
        } label: {
            WinterPill(text: AccountL10n.text("save"), icon: "checkmark", style: .pine, expanded: true)
        }.buttonStyle(.plain).disabled(locked || !model.dirty)
            .opacity(model.dirty && !locked ? 1 : 0.55).accessibilityIdentifier("account.save")
    }

    private func panel<Content: View>(_ title: String, @ViewBuilder content: @escaping () -> Content) -> some View {
        CommunityCard(padding: 16) {
            VStack(alignment: .leading, spacing: 9) {
                Text(AccountL10n.text(title)).font(Winter.title(19).bold()).accessibilityAddTraits(.isHeader)
                content()
            }.font(Winter.sans(14)).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func toggles(_ fields: [String]) -> some View {
        ForEach(fields.filter { model.values[$0] != nil }, id: \.self) { field in
            let title = AccountL10n.text("field." + field)
            let enabled = Binding<Bool>(
                get: { model.values[field] == "1" }, set: { model.edit(field, $0 ? "1" : "0") })
            Button {
                enabled.wrappedValue.toggle()
            } label: {
                HStack(spacing: 12) {
                    Text(title).frame(maxWidth: .infinity, alignment: .leading)
                    Toggle(title, isOn: enabled).labelsHidden().fixedSize()
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
                .frame(minHeight: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityRepresentation {
                Toggle(title, isOn: enabled)
                    .accessibilityIdentifier("account.field." + field)
            }
        }
    }

    private func value(_ field: String) -> Binding<String> {
        Binding(get: { model.values[field] ?? "" }, set: { model.edit(field, $0) })
    }

    @ViewBuilder private func choice(_ field: String, restricted: Bool = false, watch: Bool = false) -> some View {
        if model.values[field] != nil {
            let options = watch ? ["", "watch_no_email", "watch_email"] :
                (restricted ? ["members", "followed", "none"] : ["everyone", "members", "followed", "none"])
            VStack(alignment: .leading, spacing: 2) {
                Text(AccountL10n.text("field." + field))
                Picker(AccountL10n.text("field." + field), selection: value(field)) {
                    ForEach(options, id: \.self) { option in Text(AccountL10n.text("choice." + option)).tag(option) }
                }.pickerStyle(.menu).frame(minHeight: 44).accessibilityIdentifier("account.field." + field)
            }
        }
    }

    @ViewBuilder private func list(_ page: ReaderAccountPageDTO) -> some View {
        if page.items.isEmpty { Text(AccountL10n.text("empty." + key)) }
        ForEach(page.items) { row in
            CommunityCard(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(row.title.isEmpty ? AccountL10n.text(key + ".title") : row.title).font(Winter.title(18).bold())
                    if !row.body.isEmpty { Text(row.body).font(Winter.sans(14)) }
                    HStack {
                        if let route = row.destination {
                            Button(AccountL10n.text("open")) { navigate(route) }.frame(minHeight: 44)
                        }
                        Spacer()
                        if row.remove && model.section.removable {
                            Button(AccountL10n.text("remove." + key), role: .destructive) { removal = row }
                                .frame(minHeight: 44).foregroundStyle(Winter.red)
                        }
                    }.disabled(locked)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        if page.more || page.page > 1 {
            HStack {
                Button(AccountL10n.text("previous")) { Task { await model.load(page.page - 1) } }.disabled(page.page <= 1)
                Spacer()
                Text(String(page.page))
                Spacer()
                Button(AccountL10n.text("next")) { Task { await model.load(page.page + 1) } }.disabled(!page.more)
            }.buttonStyle(.bordered).disabled(locked)
        }
    }
}

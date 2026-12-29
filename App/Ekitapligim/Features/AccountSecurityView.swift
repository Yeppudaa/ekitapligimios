import SwiftUI
import EkitapligimCore

@MainActor
struct AccountSecurityView: View {
    @EnvironmentObject private var container: AppContainer
    let currentEmail: String
    var inline = false
    var passwordOnly = false
    var busyChanged: (Bool) -> Void = { _ in }
    let didChangeEmail: () -> Void

    @State private var email = ""
    @State private var emailPassword = ""
    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var newPasswordConfirmation = ""
    @State private var isChangingEmail = false
    @State private var isChangingPassword = false
    @State private var emailMessage: StatusMessage?
    @State private var passwordMessage: StatusMessage?

    var body: some View {
        Group {
            if inline {
                VStack(spacing: 18) {
                    if !passwordOnly {
                        securityCard(title: L10n.accountSecurityEmailSection, subtitle: AccountL10n.text("email.hint"), icon: "at") {
                            emailFields
                        }
                    }
                    securityCard(title: L10n.accountSecurityPasswordSection, subtitle: AccountL10n.text("password.hint"), icon: "lock.open") {
                        passwordFields
                    }
                }.onAppear { if email.isEmpty { email = currentEmail } }
            } else {
                Form {
                    Section(header: Text(L10n.accountSecurityEmailSection), footer: Text(L10n.accountSecurityEmailFooter)) {
                        securityRow(title: L10n.accountSecurityCurrentEmail, value: currentEmail)
                        emailFields
                    }
                    Section(header: Text(L10n.accountSecurityPasswordSection), footer: Text(L10n.accountSecurityPasswordFooter)) {
                        passwordFields
                    }
                }
                .navigationTitle(L10n.accountSecurityTitle).navigationBarTitleDisplayMode(.inline)
            }
        }
        .disabled(isChangingPassword || isChangingEmail)
        .onDisappear { emailPassword = ""; currentPassword = ""; newPassword = ""; newPasswordConfirmation = "" }
    }

    private func securityCard<Fields: View>(title: String, subtitle: String, icon: String, @ViewBuilder fields: @escaping () -> Fields) -> some View {
        CommunityCard(padding: 18) {
            VStack(alignment: .leading, spacing: 15) {
                HStack(spacing: 12) {
                    Image(systemName: icon).foregroundStyle(CommunityStyle.teal).frame(width: 42, height: 42)
                        .background(CommunityStyle.soft, in: RoundedRectangle(cornerRadius: 13))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title).font(.system(.title3, design: .serif).bold())
                        Text(subtitle).font(.caption).foregroundStyle(CommunityStyle.muted)
                    }
                }
                fields()
            }.textFieldStyle(EditorSecurityFieldStyle()).buttonStyle(CommunityButtonStyle()).foregroundStyle(CommunityStyle.ink)
        }
    }

    @ViewBuilder private var emailFields: some View {
            TextField(L10n.accountSecurityNewEmail, text: $email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled().accessibilityIdentifier("profileEditor.email")
            SecureField(L10n.accountSecurityCurrentPassword, text: $emailPassword)
                .textContentType(.password).accessibilityIdentifier("profileEditor.emailPassword")
            statusView(emailMessage)
            Button(isChangingEmail ? L10n.accountSecuritySaving : L10n.accountSecurityUpdateEmail) {
                Task { await changeEmail() }
            }
            .disabled(!emailLooksValid || emailPassword.isEmpty || isChangingEmail || isChangingPassword)
            .accessibilityIdentifier("profileEditor.emailSave")
    }

    @ViewBuilder private var passwordFields: some View {
            SecureField(L10n.accountSecurityCurrentPassword, text: $currentPassword)
                .textContentType(.password).accessibilityIdentifier("profileEditor.currentPassword")
            SecureField(L10n.accountSecurityNewPassword, text: $newPassword)
                .textContentType(.newPassword).accessibilityIdentifier("profileEditor.newPassword")
            SecureField(L10n.accountSecurityConfirmPassword, text: $newPasswordConfirmation)
                .textContentType(.newPassword).accessibilityIdentifier("profileEditor.confirmPassword")
            if !newPasswordConfirmation.isEmpty && newPassword != newPasswordConfirmation {
                Text(L10n.loginPasswordsMismatch)
                    .foregroundStyle(.red)
            }
            statusView(passwordMessage)
            Button(isChangingPassword ? L10n.accountSecuritySaving : L10n.accountSecurityUpdatePassword) {
                Task { await changePassword() }
            }
            .disabled(!canChangePassword || isChangingEmail || isChangingPassword)
            .accessibilityIdentifier("profileEditor.passwordSave")
    }

    @ViewBuilder
    private func statusView(_ message: StatusMessage?) -> some View {
        if let message {
            HStack {
                Image(systemName: message.isError ? "exclamationmark.triangle" : "checkmark.circle")
                Text(message.text)
            }
            .foregroundStyle(message.isError ? .red : .green)
        }
    }

    private func securityRow(title: String, value: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).fixedSize()
                Spacer(minLength: 12)
                Text(value).foregroundStyle(.secondary).fixedSize()
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                Text(value).foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var emailLooksValid: Bool {
        let value = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = value.split(separator: "@", omittingEmptySubsequences: false)
        return parts.count == 2 && !parts[0].isEmpty && parts[1].contains(".")
            && !value.contains(where: { $0.isWhitespace }) && value.caseInsensitiveCompare(currentEmail) != .orderedSame
    }

    private var canChangePassword: Bool {
        !currentPassword.isEmpty && !newPassword.isEmpty && newPassword == newPasswordConfirmation
    }

    private func changeEmail() async {
        guard !isChangingEmail, !isChangingPassword, emailLooksValid, !emailPassword.isEmpty else { return }
        let session = container.sessionRevision
        busyChanged(true)
        isChangingEmail = true
        emailMessage = nil
        defer { isChangingEmail = false; busyChanged(false) }
        do {
            let response = try await container.account.updateEmail(
                currentPassword: emailPassword,
                email: email.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            guard session == container.sessionRevision, response.success else { throw APIClientError.invalidResponse }
            emailPassword = ""
            emailMessage = StatusMessage(
                text: response.confirmationRequired ? L10n.accountSecurityEmailConfirmation : L10n.accountSecurityEmailUpdated,
                isError: false
            )
            didChangeEmail()
        } catch {
            emailMessage = StatusMessage(text: L10n.accountSecurityEmailFailed, isError: true)
        }
    }

    private func changePassword() async {
        guard !isChangingEmail, !isChangingPassword, canChangePassword else { return }
        busyChanged(true)
        isChangingPassword = true
        passwordMessage = nil
        defer { isChangingPassword = false; busyChanged(false) }
        do {
            try await container.updatePassword(currentPassword: currentPassword, newPassword: newPassword)
            currentPassword = ""
            newPassword = ""
            newPasswordConfirmation = ""
            passwordMessage = StatusMessage(text: L10n.accountSecurityPasswordUpdated, isError: false)
        } catch {
            passwordMessage = StatusMessage(text: L10n.accountSecurityPasswordFailed, isError: true)
        }
    }
}

private struct StatusMessage {
    let text: String
    let isError: Bool
}

private struct EditorSecurityFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration.padding(14).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(Color(hex: 0xFAFCFA), in: RoundedRectangle(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(CommunityStyle.border) }
    }
}

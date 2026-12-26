import SwiftUI
import UIKit
import EkitapligimCore

@MainActor
struct LoginView: View {
    @Environment(\.winter) private var winter
    @EnvironmentObject private var container: AppContainer
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var mode: AuthFormMode
    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var passwordConfirmation = ""
    @State private var isPasswordVisible = false
    @State private var acceptsLegalTerms = false
    @State private var legalTerms: LegalTermsDTO?
    @State private var isLoadingLegalTerms = false
    @State private var errorMessage: String?
    @State private var successMessage: String?
    @State private var isSubmitting = false
    @State private var isGoogleSigningIn = false
    @State private var pendingGoogleIDToken: String?
    @State private var googleUsername = ""
    @State private var googleUsernameError: String?
    @State private var showingGoogleUsernamePrompt = false
    @State private var googlePresentationAnchor: UIViewController?

    init(initialMode: AuthFormMode = .login) {
        _mode = State(initialValue: initialMode)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    brandHeader
                    authCard
                }
                .frame(maxWidth: 560)
                .padding(.horizontal, 18)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity)
            }
            .background(
                CommunityStyle.page.ignoresSafeArea()
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.commonClose) { dismiss() }
                }
            }
            .alert(L10n.loginGoogleUsernameTitle, isPresented: $showingGoogleUsernamePrompt) {
                TextField(L10n.loginGoogleUsernamePlaceholder, text: $googleUsername)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(L10n.loginRegisterSubmit) {
                    Task { await submitPendingGoogleRegistration() }
                }
                .disabled(googleUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSubmitting)
                Button(L10n.commonCancel, role: .cancel) {
                    clearPendingGoogleRegistration()
                }
            } message: {
                Text(googleUsernameError ?? L10n.loginGoogleUsernameMessage)
            }
            .task { await loadLegalTerms() }
            .preference(key: AILauncherHiddenKey.self, value: true)
            .background {
                PresentationAnchor(viewController: $googlePresentationAnchor)
            }
        }
    }

    private var brandHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            if winter {
                WinterLogo().frame(maxWidth: 169).padding(15)
                    .background(Winter.sky, in: RoundedRectangle(cornerRadius: 15))
            } else {
                EKitapligimBrandLogo().frame(width: 205, height: 58)
            }
            Text(L10n.loginCommunityTagline)
                .font(.subheadline)
                .foregroundStyle(Color(hex: 0x637671))
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var authCard: some View {
        VStack(spacing: 14) {
            modeBadge
            Text(headingTitle)
                .font(.system(.largeTitle, design: .serif).bold())
                .foregroundStyle(CommunityStyle.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(headingSubtitle)
                .font(.footnote)
                .foregroundStyle(Color(hex: 0x637671))
                .multilineTextAlignment(.center)

            if let errorMessage {
                notice(errorMessage, isError: true)
            }
            if let successMessage {
                notice(successMessage, isError: false)
            }

            if mode != .passwordReset {
                googleAuthSection
                legalBlock
                HStack(spacing: 12) {
                    googleDividerLine
                    Text(CommunityDesignL10n.text("auth.email")).font(.caption).foregroundStyle(CommunityStyle.muted)
                        .fixedSize()
                    googleDividerLine
                }.accessibilityHidden(true)
            }

            credentialsFields

            if mode == .login {
                HStack {
                    Spacer()
                    Button(L10n.loginForgotPassword) {
                        mode = .passwordReset
                        clearMessages()
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color(hex: 0x26756B))
                }
            }

            Button {
                Task { await submit() }
            } label: {
                Group {
                    if isSubmitting || isGoogleSigningIn {
                        ProgressView().tint(.white)
                    } else {
                        Text(submitTitle)
                            .font(.body.weight(.bold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 12)
                .padding(.vertical, 14)
                .frame(minHeight: 54)
                .background(
                    canSubmit && !isSubmitting ? Color(hex: 0x26756B) : Color(hex: 0x26756B).opacity(0.45),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
            }
            .buttonStyle(.plain)
            .disabled(!canSubmit || isSubmitting)

            Button(switchTitle) {
                switch mode {
                case .passwordReset:
                    mode = .login
                case .login:
                    mode = .register
                    acceptsLegalTerms = false
                case .register:
                    mode = .login
                    acceptsLegalTerms = false
                }
                clearMessages()
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color(hex: 0x244C73))
            .padding(.top, 2)
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(
            Color.white, in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(CommunityStyle.border)
        }
    }

    private var modeBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: badgeIcon)
                .font(.caption.weight(.bold))
            Text(badgeTitle)
                .font(.caption.weight(.bold))
        }
        .foregroundStyle(Color(hex: 0x26756B))
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Color(hex: 0xEFF8FA), in: Capsule())
    }

    @ViewBuilder
    private var credentialsFields: some View {
        if mode != .passwordReset {
            authField(
                title: L10n.loginUsernamePlaceholder,
                text: $username,
                systemImage: "person.fill",
                contentType: .username
            )
        }
        if mode != .login {
            authField(
                title: L10n.loginEmailPlaceholder,
                text: $email,
                systemImage: "envelope.fill",
                contentType: .emailAddress,
                keyboard: .emailAddress
            )
        }
        if mode != .passwordReset {
            authSecureField
        }
        if mode == .register {
            authField(
                title: L10n.loginPasswordConfirmation,
                text: $passwordConfirmation,
                systemImage: "lock.fill",
                contentType: .newPassword,
                isSecure: true
            )
            if !passwordConfirmation.isEmpty && password != passwordConfirmation {
                Text(L10n.loginPasswordsMismatch)
                    .font(.caption)
                    .foregroundStyle(Color(hex: 0xC53D3D))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var authSecureField: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.fill")
                .foregroundStyle(Color(hex: 0x637671))
            Group {
                if isPasswordVisible {
                    TextField(L10n.loginPasswordPlaceholder, text: $password)
                } else {
                    SecureField(L10n.loginPasswordPlaceholder, text: $password)
                }
            }
            .textContentType(mode == .register ? .newPassword : .password)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityIdentifier("auth.password")
            Button {
                isPasswordVisible.toggle()
            } label: {
                Image(systemName: isPasswordVisible ? "eye.slash.fill" : "eye.fill")
                    .foregroundStyle(Color(hex: 0x637671))
            }
            .accessibilityLabel(isPasswordVisible ? L10n.loginHidePassword : L10n.loginShowPassword)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(hex: 0xDDE8E1), lineWidth: 1)
        }
    }

    private func authField(
        title: String,
        text: Binding<String>,
        systemImage: String,
        contentType: UITextContentType?,
        keyboard: UIKeyboardType = .default,
        isSecure: Bool = false
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .foregroundStyle(Color(hex: 0x637671))
            Group {
                if isSecure {
                    SecureField(title, text: text)
                } else {
                    TextField(title, text: text)
                }
            }
            .textContentType(contentType)
            .keyboardType(keyboard)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityIdentifier(contentType == UITextContentType.username ? "auth.username" : "auth.credential")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(hex: 0xDDE8E1), lineWidth: 1)
        }
    }

    private var legalBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $acceptsLegalTerms) {
                Text(L10n.loginAcceptLegal)
                    .font(.footnote)
                    .foregroundStyle(Color(hex: 0x435365))
            }
            .tint(Color(hex: 0x26756B))

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { legalLinks }
                    .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 10) { legalLinks }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color(hex: 0x26756B))

            if isLoadingLegalTerms {
                ProgressView(L10n.loginLegalLoading)
            } else if legalTerms == nil {
                Label(L10n.loginLegalUnavailable, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(Color(hex: 0xC53D3D))
            }

            Text(L10n.loginCommunityRulesSummary)
                .font(.caption2)
                .foregroundStyle(Color(hex: 0x637671))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0xF7FAFC), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var legalLinks: some View {
        Link(L10n.loginEULA, destination: legalTerms?.eulaUrl ?? container.config.eulaURL)
        Link(L10n.settingsTerms, destination: legalTerms?.termsUrl ?? container.config.termsURL)
        Link(L10n.settingsPrivacyPolicy, destination: legalTerms?.privacyUrl ?? container.config.privacyPolicyURL)
    }

    private func notice(_ text: String, isError: Bool) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(isError ? Color(hex: 0xC53D3D) : Color(hex: 0x26756B))
            .multilineTextAlignment(.center)
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(
                (isError ? Color(hex: 0xFFF0F0) : Color(hex: 0xEFF8FA)),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
    }

    private var badgeIcon: String {
        switch mode {
        case .login: "rectangle.portrait.and.arrow.right"
        case .register: "person.badge.plus"
        case .passwordReset: "lock.rotation"
        }
    }

    private var badgeTitle: String {
        switch mode {
        case .login: L10n.loginBadgeLogin
        case .register: L10n.loginBadgeRegister
        case .passwordReset: L10n.loginBadgeReset
        }
    }

    private var headingTitle: String {
        switch mode {
        case .login: L10n.loginHeadingLogin
        case .register: L10n.loginRegisterTitle
        case .passwordReset: L10n.loginResetTitle
        }
    }

    private var headingSubtitle: String {
        switch mode {
        case .login: L10n.loginSubtitleLogin
        case .register: L10n.loginSubtitleRegister
        case .passwordReset: L10n.loginSubtitleReset
        }
    }

    private var switchTitle: String {
        switch mode {
        case .passwordReset: L10n.loginBackToLogin
        case .register: L10n.loginSwitchToLogin
        case .login: L10n.loginSwitchToRegister
        }
    }

    private var submitTitle: String {
        switch mode {
        case .login: L10n.loginSubmit
        case .register: L10n.loginRegisterSubmit
        case .passwordReset: L10n.loginResetSubmit
        }
    }

    private var googleAuthSection: some View {
        VStack(spacing: 12) {
            Button {
                Task { await submitGoogle() }
            } label: {
                HStack(spacing: 10) {
                    GoogleGMark()
                    if isSubmitting || isGoogleSigningIn {
                        ProgressView()
                    } else {
                        Text(mode == .register ? L10n.loginGoogleRegister : L10n.loginGoogleSignIn)
                            .font(.body.weight(.bold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .foregroundStyle(Color(hex: 0x193F43))
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 12)
                .padding(.vertical, 14)
                .frame(minHeight: 54)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color(hex: 0xDDE8E1), lineWidth: 1)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("auth.google")
            .disabled(!canSubmitGoogle || isSubmitting || isGoogleSigningIn)
            .opacity(canSubmitGoogle && !isSubmitting && !isGoogleSigningIn ? 1 : 0.55)
        }
        .padding(.top, 4)
    }

    private var googleDividerLine: some View {
        Rectangle()
            .fill(Color(hex: 0xDDE8E1))
            .frame(height: 1)
    }

    private var canSubmitGoogle: Bool {
        acceptsLegalTerms && legalTerms != nil
    }

    private var canSubmit: Bool {
        switch mode {
        case .login:
            !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !password.isEmpty
                && acceptsLegalTerms
                && legalTerms != nil
        case .register:
            !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && emailLooksValid
                && !password.isEmpty
                && password == passwordConfirmation
                && acceptsLegalTerms
                && legalTerms != nil
        case .passwordReset:
            emailLooksValid
        }
    }

    private var emailLooksValid: Bool {
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        return parts.count == 2 && parts[1].contains(".")
    }

    private func submit() async {
        isSubmitting = true
        clearMessages()
        defer { isSubmitting = false }
        do {
            switch mode {
            case .login:
                guard let version = legalTerms?.version else { return }
                try await container.signIn(username: username, password: password, acceptedTermsVersion: version)
                dismiss()
            case .register:
                guard password == passwordConfirmation else {
                    errorMessage = L10n.loginPasswordsMismatch
                    return
                }
                guard let version = legalTerms?.version else { return }
                try await container.register(
                    username: username,
                    email: email,
                    password: password,
                    acceptedTermsVersion: version
                )
                dismiss()
            case .passwordReset:
                try await container.requestPasswordReset(email: email)
                successMessage = L10n.loginResetSubmitted
            }
        } catch {
            errorMessage = mode == .passwordReset
                ? L10n.loginResetFailed
                : (mode == .register ? L10n.loginRegisterFailed : L10n.loginInvalidCredentials)
        }
    }

    private func submitGoogle() async {
        guard !isSubmitting, !isGoogleSigningIn else { return }
        isGoogleSigningIn = true
        clearMessages()
        defer { isGoogleSigningIn = false }
        do {
            // Present Google UI before flipping `isSubmitting` so SwiftUI does not
            // rebuild this sheet's hosting controller mid-presentation.
            let idToken = try await GoogleSignInService.signIn(presenting: googlePresentationAnchor)
            isSubmitting = true
            defer { isSubmitting = false }
            let requestedUsername = mode == .register
                ? username.trimmingCharacters(in: .whitespacesAndNewlines)
                : ""
            do {
                try await container.signInWithGoogle(
                    idToken: idToken,
                    username: requestedUsername.isEmpty ? nil : requestedUsername
                )
            } catch {
                if let suggestion = googleUsernameSuggestion(from: error) {
                    pendingGoogleIDToken = idToken
                    googleUsername = requestedUsername.isEmpty ? suggestion : requestedUsername
                    googleUsernameError = nil
                    showingGoogleUsernamePrompt = true
                    return
                }
                throw error
            }
            dismiss()
        } catch let error as GoogleSignInServiceError {
            switch error {
            case .canceled:
                return
            case .notConfigured, .missingPresenter:
                errorMessage = L10n.loginGoogleUnavailable
            case .missingToken:
                errorMessage = L10n.loginGoogleFailed
            }
        } catch {
            errorMessage = (error as? APIClientError)?.serverMessage ?? L10n.loginGoogleFailed
        }
    }

    private func submitPendingGoogleRegistration() async {
        guard let idToken = pendingGoogleIDToken else { return }
        let selectedUsername = googleUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !selectedUsername.isEmpty else {
            googleUsernameError = L10n.loginGoogleUsernameRequired
            showingGoogleUsernamePrompt = true
            return
        }

        isSubmitting = true
        googleUsernameError = nil
        defer { isSubmitting = false }
        do {
            try await container.signInWithGoogle(idToken: idToken, username: selectedUsername)
            clearPendingGoogleRegistration()
            dismiss()
        } catch {
            googleUsernameError = (error as? APIClientError)?.serverMessage ?? L10n.loginGoogleRegistrationFailed
            showingGoogleUsernamePrompt = true
        }
    }

    private func googleUsernameSuggestion(from error: Error) -> String? {
        guard let apiError = error as? APIClientError,
              case .httpStatus(409, let envelope) = apiError,
              let detail = envelope?.errors.first,
              detail.code == "username_required"
        else { return nil }
        return detail.params?["suggested_username"] ?? ""
    }

    private func clearPendingGoogleRegistration() {
        pendingGoogleIDToken = nil
        googleUsername = ""
        googleUsernameError = nil
    }

    private func clearMessages() {
        errorMessage = nil
        successMessage = nil
    }

    private func loadLegalTerms() async {
        guard legalTerms == nil, !isLoadingLegalTerms else { return }
        isLoadingLegalTerms = true
        defer { isLoadingLegalTerms = false }
        legalTerms = try? await container.account.legalTerms()
    }
}

enum AuthFormMode: String, Hashable, Identifiable {
    case login
    case register
    case passwordReset

    var id: String { rawValue }
}

private struct PresentationAnchor: UIViewControllerRepresentable {
    @Binding var viewController: UIViewController?

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        controller.view.isUserInteractionEnabled = false
        controller.view.backgroundColor = .clear
        DispatchQueue.main.async {
            viewController = controller
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        DispatchQueue.main.async {
            viewController = uiViewController
        }
    }
}

private struct GoogleGMark: View {
    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(
                    AngularGradient(
                        colors: [
                            Color(hex: 0x4285F4),
                            Color(hex: 0x34A853),
                            Color(hex: 0xFBBC05),
                            Color(hex: 0xEA4335),
                            Color(hex: 0x4285F4)
                        ],
                        center: .center
                    ),
                    lineWidth: 3
                )
            Text("G")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(Color(hex: 0x4285F4))
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}

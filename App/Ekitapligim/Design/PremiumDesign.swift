import SwiftUI
import EkitapligimCore

/// Screen-local presentation matching the Android Premium artwork and palette.
enum PremiumStyle {
    static let page = Color("PremiumPage")
    static let surface = Color("PremiumSurface")
    static let ink = Color("PremiumInk")
    static let muted = Color("PremiumMuted")
    static let border = Color("PremiumBorder")
    static let accent = Color("PremiumAccent")
    static let highlight = Color("PremiumHighlight")
    static let success = Color("PremiumSuccess")
    static let danger = Color("PremiumDanger")
    static let navy = Color(hex: 0x153E43)
    static let gold = Color(hex: 0xF2D19A)
    static let cream = Color(hex: 0xFFF9EB)
    /// Header of the order summary and purchase status cards, as on Android.
    static var statusHero: LinearGradient {
        LinearGradient(colors: [Color(hex: 0x101F34), Color(hex: 0x203A55), Color(hex: 0x101D30)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct PremiumHeroCard: View {
    var membershipStatus: String? = nil
    let onExplore: () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 32
    @ScaledMetric(relativeTo: .title2) private var headlineSize: CGFloat = 24
    @ScaledMetric(relativeTo: .subheadline) private var bodySize: CGFloat = 15

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(spacing: 8) {
                Image(systemName: "medal.fill")
                    .font(.system(size: 23))
                    .accessibilityHidden(true)
                Text(L10n.premiumEyebrow)
                    .font(.caption2.weight(.bold))
                    .tracking(1)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(PremiumStyle.gold)

            Text(PremiumDesignL10n.text("hero.title"))
                .font(.system(size: titleSize, weight: .bold, design: .serif))
                .foregroundStyle(PremiumStyle.cream)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            Text(PremiumDesignL10n.text("hero.headline"))
                .font(.system(size: headlineSize, design: .serif))
                .foregroundStyle(PremiumStyle.gold)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Text(PremiumDesignL10n.text("hero.subtitle"))
                .font(.system(size: bodySize))
                .foregroundStyle(Color(hex: 0xE3EFEB))
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)

            if let membershipStatus {
                Label(membershipStatus, systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(Color(hex: 0xD9EEE1))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: onExplore) {
                PremiumActionLabel(title: PremiumDesignL10n.text("hero.explore"), trailingSystemImage: "arrow.down")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(PremiumStyle.navy)
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .frame(minHeight: 52)
                .background(PremiumStyle.gold, in: RoundedRectangle(cornerRadius: 16))
                .contentShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("premium.explorePlans")
        }
        .fixedSize(horizontal: false, vertical: true)
        .multilineTextAlignment(.leading)
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            PremiumArtworkBackground(artwork: "catalog_scenic_reading", colors: [
                Color(hex: 0x0D363C).opacity(0.89),
                Color(hex: 0x123E43).opacity(0.84),
                Color(hex: 0x0B353A).opacity(0.98)
            ])
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("premium.hero")
    }
}

struct PremiumSectionHeading: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(PremiumStyle.ink)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(PremiumStyle.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct PremiumAudioBenefitCard: View {
    @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 27
    @ScaledMetric(relativeTo: .footnote) private var bodySize: CGFloat = 13

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(PremiumDesignL10n.text("audio.eyebrow"), systemImage: "headphones")
                .font(.caption.weight(.bold))
                .foregroundStyle(PremiumStyle.gold)
                .labelStyle(PremiumAudioLabelStyle())
            Text(PremiumDesignL10n.text("audio.title"))
                .font(.system(size: titleSize, weight: .bold, design: .serif))
                .foregroundStyle(PremiumStyle.cream)
                .accessibilityAddTraits(.isHeader)
            Text(PremiumDesignL10n.text("audio.subtitle"))
                .font(.system(size: bodySize))
                .foregroundStyle(Color(hex: 0xE1EFEB))
                .lineSpacing(6)
            Text(PremiumDesignL10n.text("audio.note"))
                .font(.caption2)
                .foregroundStyle(Color(hex: 0xF4DCAE))
        }
        .fixedSize(horizontal: false, vertical: true)
        .multilineTextAlignment(.leading)
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            PremiumArtworkBackground(artwork: "audio_story_landscape", colors: [
                Color(hex: 0x103D43).opacity(0.96),
                Color(hex: 0x174C50).opacity(0.90),
                Color(hex: 0x174C50).opacity(0.88)
            ], horizontal: true)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("premium.benefit.audio")
    }
}

private struct PremiumAudioLabelStyle: LabelStyle {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .top, spacing: 9) {
            if dynamicTypeSize <= .xLarge {
                configuration.icon.font(.title2).fixedSize().accessibilityHidden(true)
            }
            configuration.title
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
        }
    }
}

struct PremiumQuotaCards: View {
    let availableWidth: CGFloat
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let stackCards = availableWidth < 340 || dynamicTypeSize > .xLarge
        let layout = stackCards
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout {
            PremiumQuotaCard(kind: "reading", artwork: "audio_shelf_continue", systemImage: "book.fill")
            PremiumQuotaCard(kind: "downloads", artwork: "catalog_scenic_reading", systemImage: "icloud.and.arrow.down.fill")
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct PremiumQuotaCard: View {
    let kind: String
    let artwork: String
    let systemImage: String
    @ScaledMetric(relativeTo: .largeTitle) private var valueSize: CGFloat = 42

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(PremiumDesignL10n.text("\(kind).eyebrow"))
                .font(.caption2.weight(.bold))
                .foregroundStyle(Color(hex: 0xFFE5B1))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Color(hex: 0x143F43).opacity(0.92), in: RoundedRectangle(cornerRadius: 9))
                .padding(10)
                .frame(maxWidth: .infinity, minHeight: 96, alignment: .bottomLeading)
                .background {
                    PremiumArtworkBackground(artwork: artwork, colors: [
                        .clear, Color(hex: 0x123F43).opacity(0.5)
                    ])
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    Text(PremiumDesignL10n.text("\(kind).value"))
                        .font(.system(size: valueSize, weight: .bold, design: .serif))
                        .foregroundStyle(PremiumStyle.accent)
                        .accessibilityHidden(true)
                    Spacer(minLength: 0)
                    PremiumBenefitIcon(systemImage: systemImage)
                }
                Text(PremiumDesignL10n.text("\(kind).title"))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(PremiumStyle.ink)
                Text(PremiumDesignL10n.text("\(kind).subtitle"))
                    .font(.footnote)
                    .foregroundStyle(PremiumStyle.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .multilineTextAlignment(.leading)
        .background(PremiumStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(PremiumStyle.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("premium.benefit.\(kind)")
    }
}

private struct PremiumBenefitIcon: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 21))
            .foregroundStyle(PremiumStyle.accent)
            .frame(width: 40, height: 40)
            .background(PremiumStyle.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 13))
            .accessibilityHidden(true)
    }
}

struct PremiumExtraBenefitsCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            benefit("adFree", systemImage: "nosign")
            Divider().overlay(PremiumStyle.border)
            benefit("requests", systemImage: "timer")
            Divider().overlay(PremiumStyle.border)
            benefit("themes", systemImage: "paintpalette.fill")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 4)
        .premiumSurface()
        .accessibilityIdentifier("premium.benefits.more")
    }

    private func benefit(_ key: String, systemImage: String) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            PremiumBenefitIcon(systemImage: systemImage)
            VStack(alignment: .leading, spacing: 5) {
                Text(PremiumDesignL10n.text("\(key).title"))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(PremiumStyle.ink)
                Text(PremiumDesignL10n.text("\(key).subtitle"))
                    .font(.footnote)
                    .foregroundStyle(PremiumStyle.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.leading)
        .padding(.vertical, 16)
        .accessibilityElement(children: .combine)
    }
}

/// A plan row. With `isSelected` set it is a radio option and `PremiumCheckoutPanel` below it
/// starts the purchase; without it, the card keeps its inline purchase label.
struct PremiumPlanCard: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let name: String
    let price: String
    let period: String
    var tagline: String? = nil
    var isYearly = false
    var isSelected: Bool? = nil
    var dailyDownloads: Int? = nil

    private var highlighted: Bool { isSelected ?? isYearly }
    /// The selected plan becomes the dark scenic card of the Android checkout.
    private var featured: Bool { isSelected == true }
    private var ink: Color { featured ? Color(hex: 0xF3F7FF) : PremiumStyle.ink }
    private var muted: Color { featured ? Color(hex: 0xD2E8EA) : PremiumStyle.muted }
    private var accent: Color { featured ? Color(hex: 0x71E5CD) : PremiumStyle.accent }
    private var chip: Color { featured ? Color(hex: 0x105454) : PremiumStyle.accent.opacity(0.12) }
    private var line: Color { featured ? Color(hex: 0x316369) : PremiumStyle.border }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                if isSelected != nil {
                    Image(systemName: featured ? "medal.fill" : "calendar")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(featured ? PremiumStyle.gold : accent)
                        .frame(width: 32, height: 32)
                        .background(chip, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .accessibilityHidden(true)
                }
                Text(name)
                    .font(.headline)
                    .foregroundStyle(ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let isSelected {
                    radio(isSelected)
                } else if dynamicTypeSize <= .xLarge {
                    Image(systemName: "arrow.up.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PremiumStyle.accent)
                        .fixedSize()
                        .accessibilityHidden(true)
                }
            }
            if isYearly {
                Label(PremiumDesignL10n.text("plans.yearlyBadge"), systemImage: "star.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(PremiumStyle.navy)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(PremiumStyle.gold, in: RoundedRectangle(cornerRadius: 8))
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 10) {
                    priceText
                    Spacer(minLength: 0)
                    downloads
                }
                VStack(alignment: .leading, spacing: 8) {
                    priceText
                    downloads
                }
            }
            Text(period)
                .font(.caption)
                .foregroundStyle(muted)
                .fixedSize(horizontal: false, vertical: true)
            if featured {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(["plans.benefit.content", "plans.benefit.adFree"], id: \.self) { key in
                        Label {
                            Text(PremiumDesignL10n.text(key)).foregroundStyle(ink)
                        } icon: {
                            Image(systemName: "checkmark").foregroundStyle(accent)
                        }
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Rectangle().fill(line).frame(height: 1).accessibilityHidden(true)
            if let tagline {
                Text(tagline)
                    .font(.caption)
                    .foregroundStyle(muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if isSelected == nil {
                PremiumActionLabel(title: L10n.premiumPurchaseAction, systemImage: "lock.shield", trailingSystemImage: "arrow.right")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(isEnabled ? PremiumStyle.navy : PremiumStyle.ink)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .frame(minHeight: 48)
                    .background(isEnabled ? PremiumStyle.gold : PremiumStyle.border, in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .foregroundStyle(ink)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { cardBackground }
        .clipShape(shape)
        .overlay {
            shape
                .strokeBorder(featured ? PremiumStyle.gold : highlighted ? PremiumStyle.accent : PremiumStyle.border,
                              lineWidth: highlighted ? 2 : 1)
                .allowsHitTesting(false)
        }
        .shadow(color: featured ? Color(hex: 0x0A2232).opacity(0.22) : .clear, radius: 12, y: 6)
        .contentShape(shape)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected == true ? .isSelected : [])
    }

    private var priceText: some View {
        Text(price)
            .font(.title2.weight(.bold))
            .foregroundStyle(ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var downloads: some View {
        if let dailyDownloads {
            HStack(spacing: 4) {
                Image(systemName: "arrow.down.to.line").accessibilityHidden(true)
                Text(String(format: PremiumDesignL10n.text("plans.dailyDownloads"), dailyDownloads))
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(accent)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(chip, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func radio(_ selected: Bool) -> some View {
        ZStack {
            Circle().strokeBorder(selected ? PremiumStyle.gold : muted, lineWidth: 2)
            if selected { Circle().fill(PremiumStyle.gold).padding(5) }
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var cardBackground: some View {
        if featured {
            ZStack {
                LinearGradient(colors: [Color(hex: 0x0A2232), Color(hex: 0x092E3C), Color(hex: 0x0A4249)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Image("catalog_scenic_reading")
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .clipped()
                    .accessibilityHidden(true)
                LinearGradient(colors: [Color(hex: 0x081F2C), Color(hex: 0x082832).opacity(0.96),
                                        Color(hex: 0x07424A).opacity(0.83)],
                               startPoint: .leading, endPoint: .trailing)
            }
        } else {
            LinearGradient(
                colors: [highlighted ? PremiumStyle.highlight : PremiumStyle.surface, PremiumStyle.surface],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
    }
}

/// Payment methods for the selected plan, shown right under its card as on Android: card (iyzico,
/// the website price), App Store (StoreKit, unchanged) and restoring earlier purchases.
struct PremiumCheckoutPanel: View {
    let offer: PremiumOffer
    let isSignedIn: Bool
    var cardBusy = false
    var appStoreBusy = false
    var cardEnabled = true
    var appStoreEnabled = true
    var isRestoring = false
    var restoreEnabled = true
    var subscriptionOffer: MembershipOptions.Offer? = nil
    let onCard: () -> Void
    let onAppStore: () -> Void
    var onRestore: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(PremiumCheckoutPresentation.selectedPackage(offer.name))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(PremiumStyle.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if case .current(let remaining) = subscriptionOffer {
                Label(memberText("current"), systemImage: "checkmark.circle.fill").font(.headline)
                if let remaining, !remaining.isEmpty { Text(memberText("remaining", remaining)) }
            } else if case .longer = subscriptionOffer {
                Text(memberText("longer"))
            } else if case .active(let title) = subscriptionOffer {
                Text(memberText("active", title))
            } else if offer.isActiveOnWebsite, let card = offer.card {
                Label(card.endsAt > 0
                      ? String(format: IyzicoL10n.text("checkout.activeUntil"), Self.date(card.endsAt))
                      : IyzicoL10n.text("checkout.activeForever"),
                      systemImage: "checkmark.seal.fill")
                    .font(.headline)
                    .foregroundStyle(PremiumStyle.success)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("premium.checkout.active")
            } else if !isSignedIn {
                PremiumPayButtonLabel(title: PremiumDesignL10n.text("checkout.signIn"))
                    .environment(\.isEnabled, false)
            } else {
                if let card = offer.card {
                    Button(action: onCard) {
                        PremiumPayButtonLabel(
                            title: cardBusy ? IyzicoL10n.text("checkout.preparing")
                                : PremiumOffer.cardTitle(price: IyzicoCheckoutPolicy.lira(card.amountMinor)),
                            systemImage: "creditcard", isBusy: cardBusy)
                    }
                    .buttonStyle(PremiumPressStyle())
                    .disabled(!cardEnabled || cardBusy || appStoreBusy)
                    .accessibilityIdentifier("premium.checkout.card")
                    if subscriptionOffer == .upgrade {
                        PremiumMethodNote(text: memberText("nextTier"), systemImage: "bolt.fill")
                    } else if subscriptionOffer == .retry {
                        PremiumMethodNote(text: memberText("pendingAttempt"), systemImage: "clock")
                    } else if card.isSubscription {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12) { subscriptionAssurance }
                            VStack(alignment: .leading) { subscriptionAssurance }
                        }
                    } else {
                        PremiumMethodNote(text: IyzicoL10n.text("method.cardNote"), systemImage: "checkmark.shield")
                    }
                }
                if let product = offer.appStore {
                    Button(action: onAppStore) {
                        PremiumAppStoreButtonLabel(
                            title: appStoreBusy ? L10n.premiumPurchasing
                                : PremiumOffer.appStoreTitle(price: product.displayPrice),
                            isBusy: appStoreBusy)
                    }
                    .buttonStyle(PremiumPressStyle())
                    .disabled(!appStoreEnabled || cardBusy || appStoreBusy)
                    .accessibilityIdentifier("premium.checkout.appStore")
                    PremiumMethodNote(text: PremiumCheckoutPresentation.billingNote(for: product.id))
                }
            }
            if isSignedIn, let onRestore {
                Button(action: onRestore) {
                    PremiumRestoreButtonLabel(isRestoring: isRestoring)
                }
                .buttonStyle(PremiumPressStyle())
                .disabled(!restoreEnabled || isRestoring || cardBusy || appStoreBusy)
                .accessibilityIdentifier("premium.restore")
            }
        }
        .multilineTextAlignment(.leading)
        .padding(.horizontal, 2)
        .padding(.top, 2)
        .padding(.bottom, 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("premium.checkout")
    }

    @ViewBuilder private var subscriptionAssurance: some View {
        Label(memberText("secure"), systemImage: "lock.fill").font(.caption).fixedSize(horizontal: false, vertical: true)
        Label(memberText("activate"), systemImage: "bolt.fill").font(.caption).fixedSize(horizontal: false, vertical: true)
    }

    private static func date(_ seconds: Int64) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        formatter.timeZone = TimeZone(identifier: "Europe/Istanbul")
        return formatter.string(from: Date(timeIntervalSince1970: TimeInterval(seconds)))
    }
}

/// A short explanation under each payment method.
struct PremiumMethodNote: View {
    let text: String
    var systemImage = "info.circle"

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(PremiumStyle.accent)
                .accessibilityHidden(true)
            Text(text)
                .font(.footnote)
                .foregroundStyle(PremiumStyle.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The outlined pill that restores App Store purchases and re-reads card memberships.
struct PremiumRestoreButtonLabel: View {
    @Environment(\.isEnabled) private var isEnabled
    var isRestoring = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        HStack(spacing: 8) {
            if isRestoring {
                ProgressView().tint(PremiumStyle.accent).controlSize(.small).fixedSize()
            } else {
                Image(systemName: "clock.arrow.circlepath").accessibilityHidden(true)
            }
            Text(isRestoring ? IyzicoL10n.text("restore.checking") : L10n.premiumRestore)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(isEnabled || isRestoring ? PremiumStyle.accent : PremiumStyle.muted)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 48)
        .overlay { shape.strokeBorder(PremiumStyle.border, lineWidth: 1) }
        .contentShape(shape)
    }
}

/// The second payment method: an outlined App Store button sized like the card button.
struct PremiumAppStoreButtonLabel: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: String
    var isBusy = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        let active = isEnabled || isBusy
        let showIcons = dynamicTypeSize <= .xLarge
        HStack(spacing: 8) {
            if isBusy {
                ProgressView().controlSize(.small).frame(width: 20)
            } else if showIcons {
                Image(systemName: "apple.logo")
                    .font(.body)
                    .frame(width: 20)
                    .accessibilityHidden(true)
            }
            Text(title)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            if !isBusy, showIcons {
                Image(systemName: "arrow.right")
                    .font(.footnote.weight(.semibold))
                    .frame(width: 20)
                    .accessibilityHidden(true)
            }
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(active ? PremiumStyle.ink : PremiumStyle.muted)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(PremiumStyle.surface, in: shape)
        .overlay { shape.strokeBorder(PremiumStyle.border, lineWidth: 1) }
        .contentShape(shape)
    }
}

/// The gold card-payment button of the Android checkout: icon and label centred, arrow trailing.
struct PremiumPayButtonLabel: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: String
    var systemImage = "lock.fill"
    var isBusy = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        let active = isEnabled || isBusy
        let showIcons = dynamicTypeSize <= .xLarge
        HStack(spacing: 8) {
            if showIcons, !isBusy {
                Color.clear.frame(width: 20, height: 1).accessibilityHidden(true)
            }
            HStack(spacing: 8) {
                if isBusy {
                    ProgressView().tint(PremiumStyle.navy).controlSize(.small).fixedSize()
                } else if showIcons {
                    Image(systemName: systemImage).fixedSize().accessibilityHidden(true)
                }
                Text(title)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
            }
            .frame(maxWidth: .infinity)
            if showIcons, !isBusy {
                Image(systemName: "arrow.right")
                    .font(.footnote.weight(.semibold))
                    .frame(width: 20)
                    .accessibilityHidden(true)
            }
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(active ? PremiumStyle.navy : PremiumStyle.muted)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 52)
        .background {
            if active {
                shape.fill(LinearGradient(colors: [Color(hex: 0xFFE98C), Color(hex: 0xFFBC38)],
                                          startPoint: .top, endPoint: .bottom))
            } else {
                shape.fill(PremiumStyle.border.opacity(0.5))
            }
        }
        .overlay { shape.strokeBorder(active ? Color(hex: 0xF3D180) : PremiumStyle.border, lineWidth: 1) }
        .shadow(color: isEnabled && !isBusy ? Color(hex: 0xB7861F).opacity(0.3) : .clear, radius: 5, y: 3)
        .contentShape(shape)
    }
}

/// Purchase result card: a navy header with the state, then an optional retry.
struct PremiumPurchaseStatusCard: View {
    let status: PremiumPurchaseStatus
    var onRetry: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                ZStack {
                    Circle().fill(accent.opacity(0.15))
                    if status.tone == .progress {
                        ProgressView().tint(accent)
                    } else {
                        Image(systemName: status.tone == .success ? "checkmark.circle" : "exclamationmark.circle")
                            .font(.title2)
                            .foregroundStyle(accent)
                    }
                }
                .frame(width: 49, height: 49)
                .accessibilityHidden(true)
                Text(status.title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .accessibilityAddTraits(.isHeader)
                Text(status.detail)
                    .font(.subheadline)
                    .foregroundStyle(Color(hex: 0xDCE7F5))
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PremiumStyle.statusHero)
            if let onRetry, status.tone == .failure {
                Button(action: onRetry) {
                    PremiumPayButtonLabel(title: PremiumDesignL10n.text("status.retry"))
                }
                .buttonStyle(PremiumPressStyle())
                .padding(16)
            }
        }
        .multilineTextAlignment(.leading)
        .premiumSurface()
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("premium.purchase.status")
    }

    private var accent: Color {
        switch status.tone {
        case .progress: PremiumStyle.gold
        case .success: Color(hex: 0xA4E5C8)
        case .failure: Color(hex: 0xFFB7B5)
        }
    }
}


/// Decorative icons yield their width to the full, wrapping label at large text sizes.
struct PremiumActionLabel: View {
    let title: String
    var systemImage: String? = nil
    var trailingSystemImage: String? = nil
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 12) {
            if dynamicTypeSize <= .xLarge, let systemImage {
                Image(systemName: systemImage)
                    .fixedSize()
                    .accessibilityHidden(true)
            }
            Text(title)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            if dynamicTypeSize <= .xLarge, let trailingSystemImage {
                Image(systemName: trailingSystemImage)
                    .fixedSize()
                    .accessibilityHidden(true)
            }
        }
        .multilineTextAlignment(.leading)
    }
}

private struct PremiumArtworkBackground: View {
    let artwork: String
    let colors: [Color]
    var horizontal = false

    var body: some View {
        GeometryReader { geometry in
            Image(artwork)
                .resizable()
                .scaledToFill()
                .frame(width: geometry.size.width, height: geometry.size.height, alignment: .trailing)
                .clipped()
                .overlay {
                    LinearGradient(colors: colors,
                                   startPoint: horizontal ? .leading : .top,
                                   endPoint: horizontal ? .trailing : .bottom)
                }
        }
        .background(PremiumStyle.navy)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    func premiumSurface() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .background(PremiumStyle.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(PremiumStyle.border, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

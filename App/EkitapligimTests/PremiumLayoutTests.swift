import SwiftUI
import UIKit
import XCTest
import EkitapligimCore
@testable import Ekitapligim

/// Hosted rendering checks. Run on an iOS simulator; review the attached images for text clipping.
@MainActor
final class PremiumLayoutTests: XCTestCase {
    private let widths: [CGFloat] = [320, 375, 390, 393, 414]
    private let sizes: [DynamicTypeSize] = [.large, .xLarge, .accessibility3, .accessibility5]

    func testCardsFitNarrowScreensAndGrowWithDynamicType() {
        for card in Card.allCases {
            for width in widths {
                for darkAndDisabled in [false, true] {
                    var standardHeight: CGFloat = 0
                    for size in sizes {
                        let host = makeHost(card.view(availableWidth: width - 32), width: width, size: size,
                                            darkAndDisabled: darkAndDisabled)
                        let fitted = fittingSize(host, width: width)
                        let context = "\(card.rawValue), \(width)pt, \(size), dark/disabled=\(darkAndDisabled)"
                        XCTAssertTrue(fitted.width.isFinite && fitted.height.isFinite, context)
                        XCTAssertGreaterThan(fitted.width, 0, context)
                        XCTAssertLessThanOrEqual(fitted.width, width + 0.5, context)
                        XCTAssertGreaterThan(fitted.height, 0, context)
                        XCTAssertLessThan(fitted.height, 20_000, context)
                        if size == .large { standardHeight = fitted.height }
                        if size == .accessibility5 {
                            XCTAssertGreaterThan(fitted.height, standardHeight, context)
                        }
                    }
                }
            }
        }
    }

    func testLongTurkishAndEnglishPlanLabelsExpandVertically() {
        let longNames = [
            "Bir yıl boyunca bütün kitaplarını yanında taşıyabileceğin Premium üyelik planı",
            "Premium membership for a whole year of reading and listening wherever you go"
        ]
        for width in widths {
            for size in [DynamicTypeSize.large, .accessibility5] {
                let short = fittingSize(makeHost(plan(name: "Premium"), width: width, size: size), width: width)
                for name in longNames {
                    let long = fittingSize(makeHost(plan(name: name), width: width, size: size), width: width)
                    XCTAssertLessThanOrEqual(long.width, width + 0.5)
                    XCTAssertGreaterThan(long.height, short.height, "\(width)pt, \(size), \(name)")
                }
            }
        }
    }

    func testRenderNarrowLayoutReviewAttachments() async throws {
        let scenarios: [(CGFloat, DynamicTypeSize, Bool)] = [
            (320, .large, false), (375, .xLarge, false), (393, .large, false),
            (393, .accessibility3, true), (320, .accessibility5, true)
        ]
        for (width, size, darkAndDisabled) in scenarios {
            let page = VStack(alignment: .leading, spacing: 24) {
                PremiumHeroCard(membershipStatus: "Premium üyeliğiniz etkin") {}
                PremiumAudioBenefitCard()
                PremiumQuotaCards(availableWidth: width - 32)
                PremiumExtraBenefitsCard()
                plan(name: "Yıllık Premium / Annual Premium")
                Card.checkout.view(availableWidth: width - 32)
                Card.paid.view(availableWidth: width - 32)
            }
            let host = makeHost(AnyView(page), width: width, size: size,
                                darkAndDisabled: darkAndDisabled)
            let fitted = fittingSize(host, width: width)
            guard fitted.width.isFinite, fitted.height.isFinite,
                  fitted.height > 0, fitted.height < 20_000 else {
                XCTFail("Cannot render invalid fitted size: \(fitted)")
                continue
            }
            let bounds = CGRect(origin: .zero, size: CGSize(width: width, height: ceil(fitted.height)))
            try await LayoutReviewCapture.record(host: host, size: bounds.size,
                name: "Premium-\(Int(width))pt-\(size)-\(darkAndDisabled ? "dark-disabled" : "light")", test: self)
        }
    }

    private func makeHost(_ view: AnyView, width: CGFloat, size: DynamicTypeSize,
                          darkAndDisabled: Bool = false) -> UIHostingController<AnyView> {
        let content = view
            .fixedSize(horizontal: false, vertical: true)
            .padding(16)
            .background(PremiumStyle.page)
            .environment(\.dynamicTypeSize, size)
            .environment(\.colorScheme, darkAndDisabled ? .dark : .light)
            .disabled(darkAndDisabled)
        let host = UIHostingController(rootView: AnyView(content))
        host.safeAreaRegions = []
        host.overrideUserInterfaceStyle = darkAndDisabled ? .dark : .light
        host.view.frame = CGRect(x: 0, y: 0, width: width, height: 1)
        return host
    }

    private func fittingSize(_ host: UIHostingController<AnyView>, width: CGFloat) -> CGSize {
        host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }

    private func plan(name: String) -> AnyView {
        AnyView(Button {} label: {
            PremiumPlanCard(name: name, price: "₺ 123.456,78", period: "12 ay / 12 months",
                            tagline: "Kitaplarını yanında taşı. Take your library with you.", isYearly: true)
        }.buttonStyle(PremiumPressStyle()))
    }

    private enum Card: String, CaseIterable {
        case hero, audio, reading, downloads, quotas, extras, plan, selectedPlan, checkout, guestCheckout,
             cardOnlyCheckout, activeCheckout, verifying, paid, failed, vipLoading, vipBothMethods,
             cardOrderOpen, cardOrderPaid

        @MainActor func view(availableWidth: CGFloat) -> AnyView {
            switch self {
            case .hero:
                AnyView(PremiumHeroCard(membershipStatus: "Premium üyeliğiniz etkin") {})
            case .audio:
                AnyView(PremiumAudioBenefitCard())
            case .reading:
                AnyView(PremiumQuotaCard(kind: "reading", artwork: "audio_shelf_continue", systemImage: "book.fill"))
            case .downloads:
                AnyView(PremiumQuotaCard(kind: "downloads", artwork: "catalog_scenic_reading", systemImage: "icloud.and.arrow.down.fill"))
            case .quotas:
                AnyView(PremiumQuotaCards(availableWidth: availableWidth))
            case .extras:
                AnyView(PremiumExtraBenefitsCard())
            case .plan:
                AnyView(Button {} label: {
                    PremiumPlanCard(name: "Yıllık Premium / Annual Premium", price: "₺ 123.456,78",
                                    period: "12 ay / 12 months", tagline: "Kitaplığın yanında.", isYearly: true)
                }.buttonStyle(PremiumPressStyle()))
            case .selectedPlan:
                AnyView(Button {} label: {
                    PremiumPlanCard(name: "3 Aylık Premium / Three-Month Premium", price: "₺ 123.456,78",
                                    period: "3 ay / 3 months", tagline: "Kitaplığın yanında.", isSelected: true,
                                    dailyDownloads: 15)
                }.buttonStyle(PremiumPressStyle()))
            case .checkout:
                AnyView(Self.checkout(signedIn: true))
            case .guestCheckout:
                AnyView(Self.checkout(signedIn: false))
            case .verifying:
                AnyView(PremiumPurchaseStatusCard(status: PremiumPurchaseStatus(
                    tone: .progress, title: "Ödeme doğrulanıyor", detail: "Apple onayından sonra üyeliğin hesabına tanımlanacak.")))
            case .paid:
                AnyView(PremiumPurchaseStatusCard(status: PremiumPurchaseStatus(
                    tone: .success, title: "Ödeme onaylandı", detail: "VIP Premium üyeliğin hesabına tanımlandı.")))
            case .failed:
                AnyView(PremiumPurchaseStatusCard(status: PremiumPurchaseStatus(
                    tone: .failure, title: "Ödeme tamamlanamadı",
                    detail: "Apple satın alma işlemi tamamlanamadı. Payment could not be completed.")) {})
            case .vipLoading:
                AnyView(VipPremiumCard(isActive: false, price: nil, isSignedIn: true, isPurchasable: false,
                                       isBusy: false, isLoadingPrice: true) {})
            case .cardOnlyCheckout:
                AnyView(PremiumCheckoutPanel(offer: PremiumOffer(code: "altiaylik", card: Self.cardPlan, appStore: nil),
                                             isSignedIn: true, onCard: {}, onAppStore: {}))
            case .activeCheckout:
                AnyView(PremiumCheckoutPanel(offer: PremiumOffer(code: "ucaylik", card: Self.activePlan, appStore: Self.product),
                                             isSignedIn: true, onCard: {}, onAppStore: {}))
            case .vipBothMethods:
                AnyView(VipPremiumCard(isActive: false, price: "₺ 123.456,78", isSignedIn: true, isPurchasable: true,
                                       isBusy: false, cardPrice: "₺123.456,78", isCardPurchasable: true,
                                       onCardPurchase: {}) {})
            case .cardOrderOpen:
                AnyView(Self.order(.open))
            case .cardOrderPaid:
                AnyView(Self.order(.paid))
            }
        }

        private static let cardPlan = IyzicoPlan(
            id: 2, code: "ucaylik", title: "✨ 3 Aylık Premium / Three-Month Premium", amountMinor: 12_345_678,
            lengthUnit: "month", lengthAmount: 3, canPurchase: true, active: false, endsAt: 0)
        private static let activePlan = IyzicoPlan(
            id: 2, code: "ucaylik", title: "✨ 3 Aylık Premium / Three-Month Premium", amountMinor: 12_345_678,
            lengthUnit: "month", lengthAmount: 3, canPurchase: false, active: true, endsAt: 1_900_000_000)
        private static let product = StoreProduct(id: "com.ekitapligim.app.premium.quarterly",
                                                  displayName: "3 Aylık Premium", displayPrice: "₺ 123.456,78")

        @MainActor private static func checkout(signedIn: Bool) -> some View {
            PremiumCheckoutPanel(offer: PremiumOffer(code: "ucaylik", card: cardPlan, appStore: product),
                                 isSignedIn: signedIn, onCard: {}, onAppStore: {}, onRestore: {})
        }

        @MainActor private static func order(_ status: IyzicoOrderStatus) -> some View {
            IyzicoOrderCard(
                order: IyzicoOrder(reference: "ref", status: status, title: "✨ 3 Aylık Premium / Three-Month Premium",
                                   amountMinor: 12_345_678,
                                   checkoutURL: status == .open ? URL(string: "https://cpp.iyzipay.com/?token=t") : nil,
                                   planID: 2),
                justReturned: false, membershipSynced: status == .paid ? false : nil, checking: false,
                notice: "iyzico henüz bu ödeme için onay bildirmedi. iyzico hasn’t confirmed this payment yet.",
                onContinue: {}, onRefresh: {}, onSelectPlan: {}, onSync: {})
        }
    }
}

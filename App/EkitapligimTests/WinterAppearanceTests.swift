import SwiftUI
import UIKit
import XCTest
import EkitapligimCore
@testable import Ekitapligim

@MainActor
final class WinterAppearanceTests: XCTestCase {
    func testAppearanceAndIconUseSameBuildSetting() throws {
        let icon = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "EKAppearanceIcon") as? String)
        XCTAssertTrue(["AppIcon", "AppIconWinter"].contains(icon))
        XCTAssertEqual(WinterCampaign.isEnabled(cached: true), icon == "AppIconWinter")
        XCTAssertFalse(WinterCampaign.isEnabled(cached: false))
    }

    func testArtworkAndFontRegistration() {
        for name in ["Lora-Regular", "Lora-Italic", "EKWinterSans500", "EKWinterSans750"] {
            XCTAssertNotNil(UIFont(name: name, size: 16), name)
        }
        for name in ["yilbasi", "kitaplik", "bogaz", "ornaments", "hat", "logo", "stars", "dal", "masal",
                     "tren", "kupa", "kedili", "mektup", "kose", "okuma", "daily_selection", "new_arrivals",
                     "genre_discovery", "genre_roman", "genre_fantastik", "genre_kisisel_gelisim",
                     "genre_edebiyat", "genre_psikoloji", "genre_tarih", "genre_bilim", "genre_cocuk",
                     "mobil_900", "pul_0", "pul_1", "pul_2", "pul_3", "pul_4", "pul_5", "kitaplar", "kitap",
                     "more_720", "seals_720", "simgeler_400", "turler_1344", "cuzdan", "ses_1120",
                     "admin_frame", "premium_frame", "vip_frame", "pusula_960", "desk_900", "tramvay_1080",
                     "posta_960", "kutuphane_1080", "kalem_990", "istanbul_1080", "hediye", "wheel_kupa"] {
            XCTAssertNotNil(UIImage(named: "ny_" + name), name)
        }
    }

    func testBookAndIllustrationsFitPhoneAndTablet() async throws {
        let data = Data("""
        {"id":"14916","title":"Yeni Yıl Yeni Hayat","author":"Debbie Macomber","publisher":"Epsilon",
         "isbn":"9786254140396","category":"Roman","language":"Türkçe","publish_year":"2024","description":"",
         "cover_url":"","pdf_url":"","page_count":192,"is_premium_only":false}
        """.utf8)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let book = try decoder.decode(BookDTO.self, from: data)
        for (width, size) in [(CGFloat(320), DynamicTypeSize.large), (390, .large), (390, .accessibility3),
                              (580, .large), (820, .large), (1024, .large)] {
            let page = VStack(spacing: 14) {
                WinterBookHero(book: book, width: width - 20, source: ReaderOpeningSource()) {
                    WinterPill(text: L10n.bookDetailRead, icon: "play.fill")
                    WinterPill(text: WinterL10n.text("download"), icon: "arrow.down.to.line", style: .outline)
                }
                WinterBookFacts(book: book)
            }
            .padding(.horizontal, 10).background(Winter.paper)
            .environment(\.winter, true).environment(\.dynamicTypeSize, size)
            let host = UIHostingController(rootView: AnyView(page))
            host.safeAreaRegions = []
            let fitted = host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
            XCTAssertLessThanOrEqual(fitted.width, width + 0.5)
            XCTAssertTrue(fitted.height.isFinite && fitted.height > 0 && fitted.height < 10000)
            try await LayoutReviewCapture.record(host: host, size: CGSize(width: width, height: ceil(fitted.height)),
                                                  name: "winter-book-\(Int(width))-\(size)", test: self)
        }
    }
}

import SwiftUI
import UIKit
import EkitapligimCore

enum WinterCampaign {
    static let preferenceKey = "appearance.new_year_2027"

    static func isEnabled(cached: Bool) -> Bool {
        let bundled = Bundle.main.object(forInfoDictionaryKey: "EKAppearanceIcon") as? String == "AppIconWinter"
        #if DEBUG
        let fixtures = ["-modern-parity-ui-fixture", "-ai-ui-fixture", "-chat-ui-fixture"]
        if ProcessInfo.processInfo.arguments.contains(where: { fixtures.contains($0) }),
           let appearance = ProcessInfo.processInfo.environment["MODERN_PARITY_WINTER"] {
            return bundled && appearance == "1"
        }
        #endif
        return bundled && cached
    }
}

private enum WinterKey: EnvironmentKey {
    static let defaultValue = false
}

private enum WinterMenuKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    var winter: Bool {
        get { self[WinterKey.self] }
        set { self[WinterKey.self] = newValue }
    }

    var winterMenu: (() -> Void)? {
        get { self[WinterMenuKey.self] }
        set { self[WinterMenuKey.self] = newValue }
    }
}

enum Winter {
    static let paper = Color(hex: 0xFBF9F4)
    static let cream = Color(hex: 0xFFF9EC)
    static let ink = Color(hex: 0x112743)
    static let navy = Color(hex: 0x0C1E39)
    static let night = Color(hex: 0x071732)
    static let gold = Color(hex: 0xFFD683)
    static let red = Color(hex: 0xB51936)
    static let pine = Color(hex: 0x084A41)
    static let edge = Color(hex: 0xE5C793)
    static let mist = Color(hex: 0xDBE5F7)
    static let sky = LinearGradient(colors: [Color(hex: 0x091830), Color(hex: 0x102748), Color(hex: 0x091933)],
                                    startPoint: .leading, endPoint: .trailing)
    static let ruby = LinearGradient(colors: [Color(hex: 0xD72D43), Color(hex: 0xB5122D)],
                                     startPoint: .top, endPoint: .bottom)

    static func title(_ size: CGFloat, italic: Bool = false) -> Font {
        .custom(italic ? "Lora-Italic" : "Lora-Regular", size: size, relativeTo: .title2)
    }

    static func sans(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "EKWinterSans750" : "EKWinterSans500", size: size, relativeTo: .body)
    }

    static func backdrop(_ name: String) -> String? {
        switch name {
        case "community_reader_salon": return "ny_okur_1200"
        case "agenda_reader_community": return "ny_tramvay_1080"
        case "home_community_scene": return "ny_kedili"
        case "home_section_new_arrivals": return "ny_new_arrivals"
        case "home_section_daily_selection": return "ny_daily_selection"
        case "home_section_genre_discovery": return "ny_genre_discovery"
        case "catalog_scenic_reading": return "ny_kalem_990"
        case "directory_authors_hero": return "ny_yazar_960"
        case "directory_publishers_hero": return "ny_yayinevi_960"
        default: return nil
        }
    }
}

/// Keep the landscape's focal point as the card changes shape with Dynamic Type.
struct WinterArtwork: View {
    let name: String
    var focus: CGFloat = 0.75
    var vertical: CGFloat = 0.5

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let art = UIImage(named: name)
            let ratio = (art?.size.width ?? 1) / max(1, art?.size.height ?? 1)
            let width = max(size.width, size.height * ratio)
            let height = width / ratio
            Image(name).resizable()
                .frame(width: width, height: height)
                .offset(x: (size.width - width) * focus, y: (size.height - height) * vertical)
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct WinterLogo: View {
    var body: some View {
        Image("ny_logo").resizable().scaledToFit()
            .overlay {
                // The emblem and orange .com keep their original colors.
                GeometryReader { proxy in
                    Image("ny_logo").renderingMode(.template).resizable()
                        .foregroundStyle(Winter.cream)
                        .mask(alignment: .topTrailing) {
                            Rectangle().frame(width: proxy.size.width * 0.684, height: proxy.size.height * 0.70)
                        }
                    Image("ny_hat").resizable().scaledToFit()
                        .frame(width: proxy.size.width * 0.21)
                        .rotationEffect(.degrees(-12)).offset(x: 2, y: -5)
                }
            }
            .accessibilityLabel(L10n.menuBrandTitle)
    }
}

struct WinterEmblem: View {
    var body: some View {
        AIEmblem(size: 38)
            .overlay(alignment: .topLeading) {
                Image("ny_hat").resizable().scaledToFit().frame(width: 19)
                    .rotationEffect(.degrees(-12)).offset(x: 6, y: -2)
            }
            .accessibilityHidden(true)
    }
}

struct WinterBar<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 4, content: content)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background {
                Winter.sky.ignoresSafeArea(edges: .top)
                WinterArtwork(name: "ny_stars").opacity(0.3)
            }
    }
}

struct WinterPill: View {
    enum Style { case red, outline, cream, pine }
    let text: String
    var icon: String? = nil
    var arrow = false
    var style: Style = .red
    var compact = false
    var expanded = false

    private var fill: AnyShapeStyle {
        switch style {
        case .red: return AnyShapeStyle(Winter.ruby)
        case .outline: return AnyShapeStyle(Winter.navy.opacity(0.9))
        case .cream: return AnyShapeStyle(Winter.cream)
        case .pine: return AnyShapeStyle(Winter.pine)
        }
    }

    var body: some View {
        HStack(spacing: compact ? 6 : 9) {
            if let icon { Image(systemName: icon).accessibilityHidden(true) }
            Text(text).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if arrow { Image(systemName: "arrow.right").accessibilityHidden(true) }
        }
        .font(Winter.sans(compact ? 12 : 14, bold: true))
        .foregroundStyle(style == .cream ? Winter.pine : Color.white)
        .padding(.horizontal, compact ? 13 : 17).padding(.vertical, 10)
        .frame(maxWidth: expanded ? .infinity : nil, minHeight: compact ? 40 : 44)
        .background(fill, in: Capsule())
        .overlay { Capsule().strokeBorder(style == .red ? Color(hex: 0xFF7171) : Winter.edge.opacity(0.8)) }
        .frame(minHeight: 44)
        .contentShape(Capsule())
    }
}

import SwiftUI
import EkitapligimCore

// Frames, lettering and panoramas bought in the shop. The website's magaza styles are the reference.

private struct ReaderLooksModifier: ViewModifier {
    @Environment(ReaderShopModel.self) private var shop: ReaderShopModel?
    let userID: String?

    private struct Ask: Equatable {
        let userID: String?
        let version: Int
    }

    func body(content: Content) -> some View {
        content.task(id: Ask(userID: userID, version: shop?.version ?? 0)) {
            guard let shop, userID != nil else { return }
            while !Task.isCancelled {
                shop.want(userID)
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
            }
        }
    }
}

extension View {
    /// Keeps the styles of a visible reader up to date.
    func followsReaderLooks(_ userID: String?) -> some View { modifier(ReaderLooksModifier(userID: userID)) }
}

/// A round photo with the frame bought in the shop. Without a frame it shows the usual avatar.
struct ReaderAvatar<Usual: View>: View {
    @Environment(ReaderShopModel.self) private var shop: ReaderShopModel?
    let userID: String?
    let urlString: String?
    let username: String
    let size: CGFloat
    var background: Color = .white
    var foreground: Color = Winter.navy
    @ViewBuilder let usual: () -> Usual

    var body: some View {
        let looks = shop?.looks(of: userID) ?? []
        ZStack {
            if let shop, let userID, shop.framePath(looks) != nil || looks.portrait != nil {
                let path = shop.framePath(looks)
                // The picture keeps its place; the frame reaches slightly past it, as on the website.
                let inner = path == nil ? size : size * 0.86
                ZStack {
                    EKAvatar(urlString: urlString, username: username, size: inner, background: background, foreground: foreground)
                    if let portrait = looks.portrait {
                        ShopPicture(url: shop.mediaURL(userID: userID, look: portrait), side: inner, fills: true)
                            .frame(width: inner, height: inner)
                    }
                }
                .frame(width: inner, height: inner)
                .clipShape(Circle())
                if let path, let frame = looks.frame {
                    ShopFrameArt(id: frame.id, url: shop.siteURL(path), size: size * 1.16)
                }
            } else {
                usual()
            }
        }
        .followsReaderLooks(userID)
    }
}


struct ShopFrameArt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    let id: Int
    let url: URL?
    let size: CGFloat

    private var moves: Bool { [29, 30, 34, 35].contains(id) && !reduceMotion && scenePhase == .active }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !moves)) { timeline in
            let now = moves ? timeline.date.timeIntervalSinceReferenceDate : 0
            ShopPicture(url: url, side: size)
                .frame(width: size, height: size)
                .rotationEffect(.degrees(id == 30 || id == 35 ? now.truncatingRemainder(dividingBy: 26) / 26 * 360 : 0))
                .scaleEffect(pulse(now))
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func pulse(_ now: Double) -> CGFloat {
        guard moves, id == 29 || id == 34 else { return 1 }
        return 1 + 0.015 * (1 - cos(now / (id == 29 ? 1.1 : 2) * .pi))
    }
}

/// The lettering a reader chose in the shop. Colors follow name-effects.css for light and dark backgrounds.
struct ReaderName<Usual: View>: View {
    @Environment(ReaderShopModel.self) private var shop: ReaderShopModel?
    let userID: String?
    let name: String
    var dark = false
    @ViewBuilder let usual: () -> Usual

    var body: some View {
        ZStack(alignment: .leading) {
            if let effect = shop?.looks(of: userID).nameStyle {
                ShopLettering(name: name, effect: effect, dark: dark)
            } else {
                usual()
            }
        }
        .followsReaderLooks(userID)
    }
}

struct ShopLettering: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    let name: String
    let effect: ReaderLook
    let dark: Bool

    private static let inks: [String: (Int, Int)] = [
        "jade": (0x006254, 0x8AF5D5), "rose": (0xA12642, 0xFFB8C8), "indigo": (0x294694, 0xA7C9FF),
        "copper": (0x854406, 0xFFCF87), "plum": (0x72257F, 0xEFB7FF), "sea": (0x075B73, 0x8CE6FF)
    ]

    private var moves: Bool { [15, 16, 17, 20].contains(effect.id) && !reduceMotion && scenePhase == .active }

    private func shade(_ light: Int, _ night: Int) -> Color { Color(hex: UInt32(dark ? night : light)) }

    private func gradient(_ light: [Int], _ night: [Int]) -> [Color] { (dark ? night : light).map { Color(hex: UInt32($0)) } }

    var body: some View {
        HStack(spacing: 5) {
            Group {
                if [15, 16, 17, 20].contains(effect.id) {
                    TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !moves)) { timeline in
                        moving(moves ? timeline.date.timeIntervalSinceReferenceDate : 0)
                    }
                } else {
                    still
                }
            }
            .fontWeight(.heavy)
            if !suffix.isEmpty {
                Text(suffix).foregroundStyle(shade(0x965006, 0xFFDA7E)).scaleEffect(0.85).lineLimit(1).fixedSize()
            }
            if effect.id == 23, !effect.choice.isEmpty {
                Text(effect.choice).font(.caption2.weight(.heavy)).lineLimit(1)
                    .foregroundStyle(shade(0x804109, 0xFFE3AC))
                    .padding(.horizontal, 9).padding(.vertical, 3)
                    .background(shade(0xFFF3D9, 0x39284C), in: Capsule())
                    .overlay { Capsule().strokeBorder(shade(0xC88F36, 0xF2CB89)) }
                    .frame(maxWidth: 130)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
    }

    private var suffix: String {
        switch effect.id {
        case 18: return effect.choice.isEmpty ? "✦" : effect.choice
        case 21: return "📖"
        case 22: return "✦"
        default: return ""
        }
    }

    @ViewBuilder private var still: some View {
        switch effect.id {
        case 13:
            let ink = Self.inks[effect.choice] ?? (0x006254, 0x8AF5D5)
            Text(name).foregroundStyle(shade(ink.0, ink.1))
        case 14:
            Text(name).foregroundStyle(LinearGradient(
                colors: gradient([0xAA194A, 0x622F86, 0x006664], [0xFFBBD6, 0xD5BBFF, 0x80FFF6]),
                startPoint: .leading, endPoint: .trailing))
        case 18, 22:
            Text(name).foregroundStyle(shade(0x593490, 0xF1C6FF))
        case 19:
            Group {
                switch effect.choice {
                case "mono": Text(name).fontDesign(.monospaced)
                case "sans": Text(name).fontDesign(.default)
                default: Text(name).italic().fontDesign(.serif)
                }
            }.foregroundStyle(shade(0x046B60, 0xFFE19D))
        default:
            Text(name).foregroundStyle(dark ? Winter.cream : EKitapligimPalette.ink)
        }
    }

    /// From nought to one; a wave returns smoothly, a sweep starts over without a visible seam.
    private func step(_ now: Double, seconds: Double, returns: Bool) -> Double {
        returns ? (1 - cos(now / seconds * .pi)) / 2 : now.truncatingRemainder(dividingBy: seconds) / seconds
    }

    @ViewBuilder private func moving(_ now: Double) -> some View {
        switch effect.id {
        case 15:
            let colors = gradient([0x7941A7, 0xAB1551, 0x99450E, 0x006468], [0xBCAFFF, 0xFF9BDD, 0xFFDF8C, 0x69FFEF])
            let place = step(now, seconds: 4.8, returns: false)
            Text(name).foregroundStyle(LinearGradient(colors: colors + colors + colors.prefix(1),
                startPoint: UnitPoint(x: -place, y: 0.5), endPoint: UnitPoint(x: 2 - place, y: 0.5)))
        case 16:
            let colors = gradient([0x59250B, 0x955003, 0x562101, 0xA65E08, 0x8A4300, 0x4E1D07, 0xA15203],
                                  [0xFFB63E, 0xFFF0B8, 0xFBA226, 0xFFFEF6, 0xFFAC30, 0xFFF2B5, 0xF8AA37])
            let place = step(now, seconds: 4.3, returns: true)
            Text(name).foregroundStyle(LinearGradient(colors: colors,
                startPoint: UnitPoint(x: -place, y: 0), endPoint: UnitPoint(x: 2 - place, y: 1)))
        case 17:
            Text(name).foregroundStyle(shade(0x004A60, 0xCAFFFF))
                .shadow(color: Color(hex: 0x00CFEA).opacity(dark ? 0.9 : 0.36), radius: 3 + 4 * step(now, seconds: 3.8, returns: true))
        default:
            Text(name).foregroundStyle(shade(0x98205B, 0xFFF2FC))
                .shadow(color: Color(hex: 0xFF49B8).opacity(dark ? 0.95 : 0.3), radius: 3 + 5 * step(now, seconds: 2.7, returns: true))
        }
    }
}

/// Panorama behind the profile portrait. The first six scenes share two tall pictures with three parts.
struct ShopCover: View {
    @Environment(ReaderShopModel.self) private var shop: ReaderShopModel?
    let userID: String?

    var body: some View {
        let looks = shop?.looks(of: userID) ?? []
        GeometryReader { proxy in
            let size = proxy.size
            if let shop, let userID, let film = looks.film {
                ShopPicture(url: shop.mediaURL(userID: userID, look: film), side: size.width, fills: true)
            } else if let shop, let cover = looks.cover {
                if !cover.scene.isEmpty {
                    ShopPicture(url: shop.siteURL("magaza/vitrin-\(cover.scene).webp"), side: size.width * 1.4, fills: true,
                                focus: UnitPoint(x: 0.73, y: 0.5))
                } else {
                    let part = cover.id >= 101 ? cover.id - 101 : Int(cover.choice) ?? cover.id - 39
                    ShopPicture(url: shop.siteURL(part < 3 ? "magaza/lamplight.webp" : "magaza/sunset.webp"),
                                side: max(size.width, size.height * 3), fills: true)
                        .frame(width: size.width, height: size.height * 3)
                        .offset(y: -size.height * CGFloat(((part % 3) + 3) % 3))
                }
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

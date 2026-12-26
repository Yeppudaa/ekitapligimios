import SwiftUI

/// Only the illustration, text layout and tint change. Each caller supplies its existing action.
struct WinterCard<Action: View>: View {
    @Environment(\.dynamicTypeSize) private var type
    @State private var width: CGFloat = 358
    let artwork: String
    var eyebrow: String? = nil
    let title: String
    let subtitle: String
    var minHeight: CGFloat = 202
    @ViewBuilder let action: () -> Action

    private var wide: Bool { width >= 600 }
    private var spaciousText: Bool { type > .xLarge || width < 300 }
    private var light: Bool { ["ny_kupa", "ny_mektup", "ny_okuma", "ny_kose"].contains(artwork) }
    private var surface: Color {
        if light { return Winter.cream }
        return ["ny_tren", "ny_kedili"].contains(artwork) ? Color(hex: 0x072F30) : Winter.navy
    }
    private var focus: CGFloat {
        switch artwork {
        case "ny_tren": return 1
        case "ny_kupa": return 0.68
        case "ny_mektup": return 0.84
        default: return 0.76
        }
    }

    var body: some View {
        let textWidth: CGFloat = spaciousText ? 1 : (wide ? 0.55 : (eyebrow == nil ? 0.66 : 0.73))
        VStack(alignment: .leading, spacing: 10) {
            if let eyebrow {
                Text(eyebrow.uppercased()).tracking(1.1)
                    .font(Winter.sans(10, bold: true))
                    .foregroundStyle(light ? Winter.pine : Winter.gold)
            }
            Text(title).font(Winter.title(wide ? 29 : (light && eyebrow != nil ? 25 : 21)))
                .tracking(-0.55).accessibilityAddTraits(.isHeader)
            Text(subtitle).font(Winter.sans(wide ? 14 : 12.5)).lineSpacing(2)
            action()
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(light ? Winter.ink : Winter.cream)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 16).padding(.leading, wide ? 24 : 18).padding(.trailing, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, width * (1 - textWidth))
        .frame(minHeight: max(minHeight, wide ? 238 : 190))
        .background {
            WinterArtwork(name: artwork, focus: focus)
                .overlay {
                    LinearGradient(stops: [
                        .init(color: surface, location: 0),
                        .init(color: surface.opacity(0.95), location: 0.35),
                        .init(color: surface.opacity(spaciousText ? 0.9 : 0.72), location: 0.60),
                        .init(color: surface.opacity(spaciousText ? 0.78 : 0), location: 0.86)
                    ], startPoint: .leading, endPoint: .trailing)
                }
        }
        .background(surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Winter.edge.opacity(0.75)) }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement(children: .contain)
    }
}

struct WinterRecommendationArt: View {
    var body: some View {
        Winter.cream
            .overlay(alignment: .bottomTrailing) {
                WinterArtwork(name: "ny_masal").frame(width: 180, height: 90)
                    .mask(LinearGradient(colors: [.clear, .white], startPoint: .top, endPoint: .bottom))
                    .mask(LinearGradient(colors: [.clear, .white], startPoint: .leading, endPoint: .trailing))
                    .offset(x: 30)
            }
            .overlay(alignment: .topTrailing) { branch }
            .overlay(alignment: .bottomLeading) { branch.rotationEffect(.degrees(180)) }
            .accessibilityHidden(true).allowsHitTesting(false)
    }

    private var branch: some View {
        Image("ny_dal").resizable().scaledToFit().frame(width: 66).blendMode(.multiply)
    }
}

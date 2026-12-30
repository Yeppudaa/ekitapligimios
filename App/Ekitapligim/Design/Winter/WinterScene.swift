import SwiftUI
import EkitapligimCore

struct WinterScene<Actions: View>: View {
    let art: String
    var kicker: String = ""
    let title: String
    var accent: String = ""
    let subtitle: String
    var pictureFirst = false
    var aspect: CGFloat = 2.4
    var compact = false
    var snow = true
    var base = Winter.night
    @ViewBuilder let actions: () -> Actions
    @ScaledMetric private var scale: CGFloat = 1
    @State private var width: CGFloat = 360
    private var wide: Bool { width / scale >= 650 }
    private var leading: Bool { wide || pictureFirst }
    private var height: CGFloat { min(270, max(117, width / aspect)) }

    var body: some View {
        Group {
            if snow { scene.modifier(WinterSnow(home: !pictureFirst, externalRunning: compact ? false : nil, centeredControl: true)) }
            else { scene }
        }
        .background {
            if wide && !compact {
                WinterArtwork(name: art, focus: 1)
                    .overlay(LinearGradient(stops: [.init(color: base, location: 0),
                        .init(color: base.opacity(0.97), location: 0.32), .init(color: .clear, location: 0.65)],
                        startPoint: .leading, endPoint: .trailing))
            }
        }
        .background(base)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(Winter.edge.opacity(0.56)) }
        .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded(.down) } action: { if $0 > 0 { width = $0 } }
    }

    private var scene: some View {
        let size = max(25, min(43, (width / scale * (wide ? 0.047 : 0.1)).rounded(.down)))
        return VStack(alignment: .leading, spacing: 0) {
            if !compact && !wide && pictureFirst { picture }
            VStack(alignment: leading ? .leading : .center, spacing: 6) {
                if !compact {
                    if !kicker.isEmpty {
                        Text(kicker.uppercased()).font(Winter.sans(10, bold: true)).tracking(1.2).foregroundStyle(Winter.gold)
                    }
                    (Text(title).font(Winter.title(size)).foregroundColor(Winter.cream)
                     + Text(accent.isEmpty ? "" : " " + accent).font(Winter.title(size, italic: true)).foregroundColor(Winter.gold))
                        .accessibilityAddTraits(.isHeader)
                    if !subtitle.isEmpty {
                        Text(subtitle).font(Winter.sans(13)).foregroundStyle(Color(hex: 0xE3EDF9)).lineSpacing(3)
                    }
                }
                actions()
            }
            .multilineTextAlignment(leading ? .leading : .center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, wide ? 26 : 16)
            .padding(.top, compact ? 21 : (pictureFirst && !wide ? 0 : 16))
            .padding(.bottom, compact ? 13 : (leading ? 18 : 2))
            .frame(maxWidth: wide && !compact ? width * 0.53 : .infinity, minHeight: wide && !compact ? height : 0,
                   alignment: leading ? .leading : .center)
            if !compact && !wide && !pictureFirst { picture }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var picture: some View {
        WinterArtwork(name: art, focus: 0.97).frame(height: height)
            .overlay(LinearGradient(stops: [.init(color: base, location: 0),
                .init(color: .clear, location: pictureFirst ? 0.46 : 0.21)],
                startPoint: pictureFirst ? .bottom : .top, endPoint: pictureFirst ? .top : .bottom))
    }
}

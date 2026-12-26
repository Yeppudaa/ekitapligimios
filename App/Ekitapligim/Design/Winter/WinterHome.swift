import SwiftUI
import EkitapligimCore

@MainActor
struct WinterHomeBar: View {
    @EnvironmentObject private var container: AppContainer
    @Environment(\.dynamicTypeSize) private var type
    let onOpenMenu: (() -> Void)?

    private var plan: String {
        let name = container.subscription?.planName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return container.isPremium && !name.isEmpty ? name : L10n.premiumShortTitle
    }

    var body: some View {
        WinterBar {
            if let onOpenMenu { EKitapligimMenuButton(action: onOpenMenu) }
            WinterLogo().frame(maxWidth: 155)
            Spacer(minLength: 0)
            Button { container.open(route: .premium) } label: {
                HStack(spacing: 7) {
                    if type < .xxLarge {
                        Image(systemName: "rosette")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(Winter.gold)
                            .frame(width: 29, height: 29)
                            .background(Winter.navy, in: Circle())
                            .accessibilityHidden(true)
                    }
                    Text(plan).font(Winter.sans(12, bold: true))
                        .lineLimit(2).minimumScaleFactor(0.85)
                        .foregroundStyle(Color(hex: 0x482E0D))
                }
                .padding(.leading, type < .xxLarge ? 5 : 12).padding(.trailing, 12).padding(.vertical, 5)
                .frame(minHeight: 39)
                .background(LinearGradient(colors: [Color(hex: 0xF5BE5E), Color(hex: 0xFFE6AA), Color(hex: 0xF7C870)],
                                           startPoint: .leading, endPoint: .trailing), in: Capsule())
                .frame(minHeight: 44).contentShape(Capsule())
            }
            .buttonStyle(.plain).frame(maxWidth: 132, alignment: .trailing).layoutPriority(1)
            .accessibilityLabel(plan)
            .accessibilityIdentifier("shell.home.premium")
        }
    }
}

@MainActor
struct WinterHomeSearch: View {
    @EnvironmentObject private var container: AppContainer
    @Environment(\.dynamicTypeSize) private var type
    @State private var width: CGFloat = 390
    let search: () -> Void

    var body: some View {
        let stack = type > .xLarge || width < 320
        let layout = stack ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 2))
                           : AnyLayout(HStackLayout(spacing: 8))
        layout {
            Button(action: search) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").font(.subheadline)
                    Text(WinterL10n.text(width < 365 && !container.isSignedIn && !stack ? "shortSearch" : "search"))
                        .font(Winter.sans(11.5)).lineLimit(stack ? 2 : 1).minimumScaleFactor(0.86)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.right").font(.subheadline.bold()).foregroundStyle(Winter.gold)
                        .frame(width: 27, height: 27).background(.white.opacity(0.09), in: Circle())
                }
                .foregroundStyle(Winter.mist)
                .padding(.leading, 10).padding(.trailing, 6).padding(.vertical, 6)
                .background(.white.opacity(0.06), in: Capsule())
                .overlay { Capsule().strokeBorder(Color(hex: 0x50647F)) }
                .frame(minHeight: 44).contentShape(Capsule())
            }
            .accessibilityLabel(L10n.homeSearchPlaceholder)
            .accessibilityIdentifier("home.search")
            if !container.isSignedIn {
                HStack(spacing: 7) {
                    Button { container.open(route: .login) } label: {
                        Text(WinterL10n.text("login")).padding(.horizontal, 4)
                            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                    Button { container.open(route: .register) } label: {
                        Text(WinterL10n.text("register")).padding(.horizontal, 9).padding(.vertical, 10)
                            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.35)) }
                            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                }
                .foregroundStyle(.white).font(Winter.sans(12, bold: true))
                .fixedSize(horizontal: !stack, vertical: true)
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 11).padding(.bottom, 9)
        .background(Winter.sky)
        .overlay(alignment: .bottom) { Rectangle().fill(Winter.edge.opacity(0.55)).frame(height: 0.75) }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

struct WinterHero: View {
    @Environment(\.dynamicTypeSize) private var type
    @State private var width: CGFloat = 390
    let explore: () -> Void

    private var wide: Bool { width >= 680 && type <= .xLarge }
    private var artHeight: CGFloat {
        wide ? min(max(width * 0.31, 218), 475) : min(width * 0.52667, 314)
    }

    var body: some View {
        let size = min(51, max(26, width * (wide ? 0.049 : 0.096)))
        VStack(alignment: wide ? .leading : .center, spacing: 0) {
            HStack(spacing: 7) {
                flourish
                Text(WinterL10n.text("year")).font(Winter.title(17)).tracking(3.5)
                flourish.scaleEffect(x: -1)
            }
            .foregroundStyle(Winter.gold).padding(.bottom, 8)
            VStack(alignment: wide ? .leading : .center, spacing: 0) {
                Text(WinterL10n.text("lead")).font(Winter.title(size)).foregroundStyle(Winter.cream)
                Text(WinterL10n.text("emphasis")).font(Winter.title(size, italic: true)).foregroundStyle(Winter.gold)
            }
            .tracking(-1.2).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            Text(WinterL10n.text("subtitle")).font(Winter.sans(width < 360 ? 12 : 13.5))
                .foregroundStyle(Winter.mist).padding(.top, 8)
            Button(action: explore) {
                WinterPill(text: HomeRefreshL10n.text("catalog.explore"), icon: "book.fill", arrow: true)
            }
            .buttonStyle(.plain).padding(.top, 14)
            .accessibilityIdentifier("winter.explore")
        }
        .multilineTextAlignment(wide ? .leading : .center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: wide ? .leading : .center)
        .padding(.leading, wide ? width * 0.075 : 12)
        .padding(.trailing, wide ? width * 0.53 : 12)
        .padding(.top, wide || width < 360 ? 18 : 26)
        .padding(.bottom, wide ? 18 : artHeight + 4)
        .frame(minHeight: wide ? max(292, artHeight) : 0)
        .modifier(WinterSnow(home: true))
        .background(alignment: .bottom) {
            WinterArtwork(name: "ny_yilbasi", focus: 0.975, vertical: 1)
                .overlay {
                    LinearGradient(stops: [.init(color: Color(hex: 0x03102A), location: 0),
                                           .init(color: .clear, location: 0.10)], startPoint: .top, endPoint: .bottom)
                }
                .overlay {
                    if wide {
                        LinearGradient(stops: [.init(color: Color(hex: 0x03102A), location: 0),
                                               .init(color: Color(hex: 0x03102A).opacity(0.90), location: 0.31),
                                               .init(color: .clear, location: 0.55)], startPoint: .leading, endPoint: .trailing)
                    }
                }
                .frame(height: artHeight)
        }
        .background(alignment: .top) {
            HStack(alignment: .top) {
                Image("ny_ornaments").resizable().scaledToFit().frame(width: min(width * (wide ? 0.055 : 0.13), 66))
                Spacer()
                if !wide {
                    Image("ny_ornaments").resizable().scaledToFit().frame(width: min(width * 0.11, 60)).scaleEffect(x: -1)
                }
            }
            .padding(.horizontal, width * (wide ? 0.01 : 0.04)).accessibilityHidden(true)
        }
        .background(LinearGradient(colors: [Color(hex: 0x051631), Color(hex: 0x03102A)],
                                   startPoint: .top, endPoint: .bottom))
        .clipped()
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.scenicHero")
    }

    private var flourish: some View {
        LinearGradient(colors: [.clear, Winter.gold], startPoint: .leading, endPoint: .trailing)
            .frame(width: 44, height: 1)
            .overlay(alignment: .trailing) { Image(systemName: "sparkles").font(.caption) }
            .accessibilityHidden(true)
    }
}

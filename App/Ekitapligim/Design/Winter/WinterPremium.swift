import SwiftUI
import EkitapligimCore

private extension PremiumOffer {
    var styleIndex: Int {
        ["aylik", "ucaylik", "altiaylik", "yillik", "vip"].firstIndex(of: code) ?? 0
    }
    var shortName: String {
        WinterL10n.text(["month1", "month3", "month6", "year1", "forever"][styleIndex])
    }
    var wait: Int { [15, 10, 5, 0, 0][styleIndex] }
    var icon: String { "ny_plan_\(styleIndex)" }
    var color: Color { [Color(hex: 0xFFF1E5), Color(hex: 0xE0F7EE), Color(hex: 0xE6F0FF), Winter.navy, Color(hex: 0xF4E9FF)][styleIndex] }
    var perks: [String] {
        let additional = [["colorName", "premiumBadge"], ["colorName", "premiumBadge"], ["colorName", "rename"],
                          ["yearBadge", "support"], ["full", "lifetimeBadge", "supportFirst"]][styleIndex]
        return [WinterL10n.text("audioAccess"), WinterL10n.text("requestLimit"),
                wait > 0 ? WinterL10n.count("wait", wait) : WinterL10n.text("noWait")] + additional.map { WinterL10n.text($0) }
    }
}

struct WinterPremiumPlans: View {
    let offers: [PremiumOffer]
    let selected: String?
    let select: (String) -> Void
    @State private var comparing = false
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack { heading; Spacer(); compare }
                VStack(alignment: .leading) { heading; compare }
            }
            if type > .large {
                ScrollView(.horizontal, showsIndicators: false) { HStack { options } }
            } else {
                HStack(spacing: 4) { options }
            }
            if let offer = offers.first(where: { $0.code == selected }) {
                panel(offer)
            }
        }
        .sheet(isPresented: $comparing) {
            NavigationStack {
                ScrollView {
                    ScrollView(.horizontal) {
                        Grid(horizontalSpacing: 14, verticalSpacing: 16) {
                            GridRow {
                                ForEach(["membership","daily","monthly","waitTitle","total"], id: \.self) { key in
                                    Text(WinterL10n.text(key)).font(.caption.bold()).frame(maxWidth: 85)
                                }
                            }
                            ForEach(offers) { offer in
                                GridRow {
                                    Button(offer.shortName) { select(offer.code); comparing = false }
                                        .font(.headline).frame(minHeight: 44)
                                    Text(String(offer.dailyDownloads ?? 0))
                                    Text("5")
                                    Text(offer.wait > 0 ? WinterL10n.count("waitBrief", offer.wait) : WinterL10n.text("no"))
                                    Text(offer.price).bold()
                                }
                                .foregroundStyle(offer.code == selected ? Winter.red : Winter.ink)
                            }
                        }.font(.subheadline).padding()
                    }
                    Text(WinterL10n.text("chooseHint")).padding()
                }
                .navigationTitle(WinterL10n.text("compareTitle")).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L10n.commonClose) { comparing = false } } }
            }.preferredColorScheme(.light)
        }
    }

    private var heading: some View {
        Label(WinterL10n.text("choose"), systemImage: "sparkles").font(Winter.title(22)).foregroundStyle(Winter.ink)
    }
    private var compare: some View {
        Button { comparing = true } label: {
            Label(WinterL10n.text("compare"), systemImage: "chart.bar.fill").font(.caption.bold()).frame(minHeight: 44)
        }.accessibilityIdentifier("premium.compare")
    }
    private var options: some View {
        ForEach(offers) { offer in
            let active = offer.code == selected
            Button { select(offer.code) } label: {
                VStack(spacing: 4) {
                    Image(offer.icon).resizable().scaledToFit().frame(width: 40, height: 38).accessibilityHidden(true)
                    Text(offer.shortName).font(Winter.sans(11, bold: true)).lineLimit(1).minimumScaleFactor(0.74)
                }
                .padding(.vertical, 10).padding(.horizontal, 2)
                .frame(minWidth: 44, maxWidth: .infinity)
                .foregroundStyle(active ? Winter.gold : Winter.ink)
                .background(active ? Winter.navy : Color.white, in: RoundedRectangle(cornerRadius: 13))
                .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(active ? Winter.gold : Winter.edge, lineWidth: active ? 2 : 1) }
            }
            .buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
            .accessibilityIdentifier("premium.plan." + offer.code)
        }
    }

    private func panel(_ offer: PremiumOffer) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                VStack(alignment: .leading, spacing: 8) {
                    Text(offer.name).font(Winter.title(21)).fixedSize(horizontal: false, vertical: true)
                    Text(offer.price).font(Winter.sans(26, bold: true)).minimumScaleFactor(0.75)
                }
                Spacer(minLength: 0)
                if !type.isAccessibilitySize {
                    Image(offer.icon).resizable().scaledToFit().frame(width: 76, height: 84).accessibilityHidden(true)
                }
            }
            Label(WinterL10n.count("downloadsDay", offer.dailyDownloads ?? 0), systemImage: "arrow.down.to.line")
                .font(Winter.sans(14, bold: true)).frame(maxWidth: .infinity).padding(10)
                .background(.white.opacity(offer.isYearly ? 0.12 : 0.7), in: RoundedRectangle(cornerRadius: 12))
            ForEach(offer.perks, id: \.self) { perk in Label(perk, systemImage: "checkmark").font(Winter.sans(13)) }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(offer.isYearly ? Winter.cream : Winter.ink)
        .background(offer.color, in: RoundedRectangle(cornerRadius: 19))
        .overlay { RoundedRectangle(cornerRadius: 19).strokeBorder(Winter.edge) }
    }
}

struct WinterPremiumGuide: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text(WinterL10n.text("audioPromo")).font(Winter.title(24))
                Text(WinterL10n.text("audios")).font(.subheadline)
            }
            .foregroundStyle(Winter.cream)
            .fixedSize(horizontal: false, vertical: true)
            .padding(18).padding(.trailing, 76)
            .frame(maxWidth: .infinity, minHeight: 190, alignment: .leading)
            .background {
                WinterArtwork(name: "ny_gramofon_990", focus: 0.95)
                    .overlay(LinearGradient(colors: [Winter.night, Winter.night.opacity(0.84), .clear],
                                            startPoint: .leading, endPoint: .trailing))
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            Text(WinterL10n.text("faq")).font(Winter.title(23))
            ForEach(0..<5, id: \.self) { i in
                DisclosureGroup(WinterL10n.text("faq\(2 * i)")) {
                    Text(WinterL10n.text("faq\(2 * i + 1)")).font(.subheadline).padding(.top, 10)
                }.frame(minHeight: 44)
                Divider()
            }
        }
    }
}

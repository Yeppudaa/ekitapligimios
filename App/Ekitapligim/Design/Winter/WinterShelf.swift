import SwiftUI
import EkitapligimCore

struct WinterShelf: View {
    let books: [BookDTO]
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false
    @State private var width: CGFloat = 390
    @State private var position: String?
    private let picks = WinterPick.selection

    private var wide: Bool { width >= 680 }
    private var margin: CGFloat { wide ? 20 : 14 }
    private var gap: CGFloat { wide || expanded ? 22 : 14 }
    private var columns: Int { min(7, max(type.isAccessibilitySize ? 1 : 2, Int(width / (type.isAccessibilitySize ? 245 : 158)))) }
    private var tile: CGFloat {
        if !expanded && width < 480 {
            return (width - margin) * (type.isAccessibilitySize ? 0.60 : 0.34)
        }
        return max(1, (width - 2 * margin - gap * CGFloat(columns - 1)) / CGFloat(columns))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { heading.fixedSize(); Spacer(minLength: 0); controls.fixedSize() }
                VStack(alignment: .leading, spacing: 0) { heading; controls }
            }
            .padding(.horizontal, margin)
            if expanded {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap, alignment: .top),
                                         count: columns), alignment: .leading, spacing: 22) {
                    ForEach(picks) { pick in card(pick) }
                }
                .padding(.horizontal, margin)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: gap) {
                        ForEach(picks) { pick in card(pick).frame(width: tile) }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, margin, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $position, anchor: .leading)
            }
            Divider().padding(.horizontal, margin).padding(.top, 8)
        }
        .padding(.top, wide ? 18 : 12)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var heading: some View {
        HStack(spacing: 8) {
            Image(systemName: "bookmark.fill").resizable().foregroundStyle(Winter.red)
                .frame(width: wide ? 28 : 22, height: wide ? 39 : 31)
                .overlay { Image(systemName: "snowflake").font(.system(size: 13)).foregroundStyle(Winter.gold).offset(y: -3) }
                .accessibilityHidden(true)
            Text(WinterL10n.text("shelf")).font(Winter.title(wide ? 24 : 19))
                .tracking(-0.6).foregroundStyle(Winter.ink).accessibilityAddTraits(.isHeader)
        }
    }

    private var controls: some View {
        HStack(spacing: 4) {
            Button { expanded.toggle() } label: {
                HStack(spacing: 5) {
                    Text(expanded ? WinterL10n.text("collapse") : L10n.homeSeeAll)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down").accessibilityHidden(true)
                }
                .font(Winter.sans(wide ? 14 : 12, bold: true)).frame(minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityIdentifier("winter.expand")
            if wide && !expanded {
                pageButton(forward: false)
                pageButton(forward: true)
            }
        }
        .foregroundStyle(Winter.ink).buttonStyle(.plain)
    }

    private func pageButton(forward: Bool) -> some View {
        let start = picks.firstIndex { $0.id == position } ?? 0
        let last = max(0, picks.count - columns)
        let target = min(last, max(0, start + (forward ? columns : -columns)))
        return Button {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) { position = picks[target].id }
        } label: {
            Image(systemName: forward ? "chevron.right" : "chevron.left")
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(WinterL10n.text(forward ? "next" : "previous"))
        .disabled(forward ? start >= last : start == 0)
        .opacity((forward ? start >= last : start == 0) ? 0.35 : 1)
    }

    private func card(_ pick: WinterPick) -> some View {
        let known = books.first { $0.id == pick.id && $0.coverUrl.hasPrefix("https://") }
        return NavigationLink(value: pick.id) {
            VStack(alignment: .leading, spacing: 4) {
                EKitapligimRemoteCover(urlString: known?.coverUrl ?? pick.coverURL, title: pick.title, author: pick.author)
                    .aspectRatio(2.0 / 3.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Winter.navy.opacity(0.10)) }
                    .padding(.bottom, 6)
                Group {
                    if type.isAccessibilitySize {
                        Text(pick.title)
                    } else {
                        Text(pick.title).lineLimit(2, reservesSpace: true)
                    }
                }
                .font(Winter.sans(wide ? 15 : 13, bold: true)).tracking(-0.2)
                .foregroundStyle(Winter.ink).fixedSize(horizontal: false, vertical: true)
                Text(pick.author).font(Winter.sans(12)).foregroundStyle(Color(hex: 0x506079))
                    .lineLimit(type.isAccessibilitySize ? nil : 1).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(pick.title), \(pick.author)")
        .accessibilityIdentifier("winter.pick.\(pick.id)")
    }
}

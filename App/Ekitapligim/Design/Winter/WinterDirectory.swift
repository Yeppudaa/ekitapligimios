import SwiftUI
import EkitapligimCore

struct WinterDirectoryShelf: View {
    let kind: DirectoryKind
    @State private var shuffled: [WinterDirectoryPick]?
    @State private var firstID: String?
    @State private var viewportWidth: CGFloat = 0
    private let cardWidth: CGFloat = 106
    private let spacing: CGFloat = 10
    private var visibleCards: Int { max(1, Int((viewportWidth + spacing) / (cardWidth + spacing))) }
    private var entries: [WinterDirectoryPick] { shuffled ?? WinterDirectoryPick.entries(kind) }
    private var index: Int { entries.firstIndex { $0.id == firstID } ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 2) {
                Image(systemName: "sparkles").foregroundStyle(Color(hex: 0xB4740B))
                Text(WinterL10n.text(kind == .author ? "dir.authors" : "dir.publishers"))
                    .font(Winter.title(19).bold()).tracking(-0.5).frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    let next = entries.shuffled()
                    shuffled = next
                    firstID = next.first?.id
                } label: {
                    Image(systemName: "shuffle").frame(width: 44, height: 44)
                }.accessibilityLabel(WinterL10n.text("dir.shuffle")).accessibilityIdentifier("directory.shuffle")
                if entries.count > 1 {
                    step(-1)
                    step(1)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: spacing) {
                    ForEach(entries) { entry in
                        NavigationLink {
                            DirectoryBooksView(kind: kind, item: entry.item)
                        } label: {
                            VStack(spacing: 5) {
                                WinterDirectoryImage(entry: entry)
                                Text(entry.item.name).font(Winter.title(14).bold()).lineLimit(2)
                                Text(L10n.directoryBookCount(entry.item.bookCount)).font(Winter.sans(12)).foregroundStyle(Winter.pine)
                            }.multilineTextAlignment(.center).frame(width: cardWidth)
                        }.accessibilityIdentifier("directory.pick." + entry.item.slug)
                    }
                }.scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $firstID, anchor: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
        }.buttonStyle(.plain).foregroundStyle(Winter.ink)
    }

    private func step(_ step: Int) -> some View {
        let target = index + step
        return Button {
            if entries.indices.contains(target) { withAnimation { firstID = entries[target].id } }
        } label: {
            Image(systemName: step < 0 ? "chevron.left" : "chevron.right").frame(width: 44, height: 44)
        }.accessibilityLabel(AccountL10n.text(step < 0 ? "previous" : "next"))
            .disabled(!entries.indices.contains(target) || (step > 0 && index + visibleCards >= entries.count))
            .accessibilityIdentifier(step < 0 ? "directory.previous" : "directory.next")
    }
}

struct WinterDirectoryImage: View {
    let entry: WinterDirectoryPick
    var body: some View {
        ZStack {
            if entry.item.kind == "author" {
                ZStack {
                    Circle().fill(Winter.navy)
                    Text(String(entry.item.name.prefix(1))).font(Winter.title(30)).foregroundStyle(Winter.gold)
                    if let photo = entry.images.first {
                        AsyncImage(url: URL(string: photo)) { phase in
                            if let image = phase.image { image.resizable().scaledToFill() }
                        }.frame(width: 80, height: 80).clipShape(Circle())
                    }
                }.frame(width: 80, height: 80).padding(4).overlay { Circle().strokeBorder(Winter.edge) }
            } else {
                ForEach(Array(entry.images.prefix(3).enumerated()), id: \.offset) { i, url in
                    let side: CGFloat = i == 0 ? -1 : i == 1 ? 1 : 0
                    EKitapligimRemoteCover(urlString: url, title: entry.item.name, author: "", contentMode: .fit)
                        .frame(width: side == 0 ? 54 : 44, height: side == 0 ? 80 : 68)
                        .rotationEffect(.degrees(Double(side) * 13)).offset(x: side * 26, y: side == 0 ? 0 : 5)
                }
            }
        }.frame(width: 106, height: 88).accessibilityHidden(true)
    }
}

import SwiftUI
import EkitapligimCore

struct WinterBookFacts: View {
    let book: BookDTO
    @ScaledMetric(relativeTo: .body) private var cellWidth: CGFloat = 145

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 9) {
                LinearGradient(colors: [Winter.red, Winter.gold], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 24, height: 3)
                Text(WinterL10n.text("details")).font(Winter.title(21)).foregroundStyle(Winter.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: min(cellWidth, 225)), spacing: 10, alignment: .leading)],
                      alignment: .leading, spacing: 12) {
                fact("building.2.fill", WinterL10n.text("publisher"), book.publisher)
                fact("barcode", L10n.bookDetailInfoISBN, book.isbn)
                fact("calendar", L10n.bookDetailInfoYear, book.publishYear)
                fact("doc.text.fill", L10n.bookDetailInfoFormat, book.displayedFormat)
                fact("star.fill", WinterL10n.text("rating"), (book.rating ?? 0).formatted(.number.precision(.fractionLength(1))))
                fact("arrow.down.to.line", WinterL10n.text("downloads"), EKitapligimFormat.count(book.displayedDownloadCount))
            }
        }
        .padding(17)
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Winter.edge.opacity(0.65)) }
    }

    private func fact(_ symbol: String, _ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.subheadline).foregroundStyle(Winter.red)
                .frame(width: 33, height: 33)
                .background(Color(hex: 0xFDF1DE), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(label).font(Winter.sans(11)).foregroundStyle(Color(hex: 0x485C75))
                Text(value.isEmpty ? L10n.bookDetailUnspecified : value)
                    .font(Winter.sans(12, bold: true)).foregroundStyle(Winter.ink)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }
}

struct WinterResumeButton: View {
    let item: LibraryItemDTO
    let read: () -> Void

    var body: some View {
        Button(action: read) {
            VStack(alignment: .leading, spacing: 9) {
                Text(WinterL10n.count("progress", max(0, min(100, item.progressPercent))))
                    .font(Winter.title(18)).foregroundStyle(Winter.cream)
                Label(HomeRefreshL10n.text("continue.read"), systemImage: "arrow.right")
                    .font(Winter.sans(13, bold: true)).foregroundStyle(Winter.gold)
            }
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading).padding(18)
            .background {
                WinterArtwork(name: "ny_bogaz", focus: 1)
                    .overlay(LinearGradient(colors: [Winter.navy, Winter.navy.opacity(0.85), Winter.navy.opacity(0.15)],
                                            startPoint: .leading, endPoint: .trailing))
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }
}

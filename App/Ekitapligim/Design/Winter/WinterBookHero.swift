import SwiftUI
import EkitapligimCore

@MainActor
struct WinterBookHero<Actions: View>: View {
    let book: BookDTO
    let width: CGFloat
    let source: ReaderOpeningSource
    /// The reader's full-screen cover keeps this page alive underneath it.
    var paused = false
    var running: Bool? = nil
    @ViewBuilder let actions: () -> Actions
    @Environment(\.dynamicTypeSize) private var type
    @State private var preview = false

    private var wide: Bool { width >= 720 && type <= .xLarge }
    private var coverWidth: CGFloat { wide ? min(width * 0.17, 202) : min(width * 0.36, 157) }
    private var stageHeight: CGFloat { max(width * 0.333 + (wide ? 0 : 98), coverWidth * 1.5 + 36) }

    var body: some View {
        Group {
            if wide {
                HStack(spacing: width * 0.03) {
                    cover
                    details
                }
                .padding(.leading, width * 0.03).padding(.trailing, width * 0.435)
                .padding(.vertical, 24).frame(minHeight: stageHeight)
            } else {
                VStack(spacing: 0) {
                    cover.frame(maxWidth: .infinity).frame(height: stageHeight)
                    details.padding(.horizontal, 13).padding(.bottom, 21)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .modifier(WinterSnow(paused: paused || preview, externalRunning: running))
        .background(alignment: .top) {
            panorama.frame(height: wide ? nil : stageHeight)
        }
        .background(Winter.night)
        .clipShape(RoundedRectangle(cornerRadius: 19))
        .overlay { RoundedRectangle(cornerRadius: 19).strokeBorder(Winter.edge) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("winter.detail")
    }

    private var panorama: some View {
        ZStack(alignment: .topLeading) {
            if !wide {
                // Rasterized once so the snow above it does not re-run the blur every frame.
                Image("ny_kitaplik").resizable()
                    .blur(radius: 20).opacity(0.45)
                    .overlay(LinearGradient(stops: [.init(color: .clear, location: 0.73),
                                                    .init(color: Winter.night, location: 1)],
                                            startPoint: .top, endPoint: .bottom))
                    .drawingGroup()
            }
            Image("ny_kitaplik").resizable().scaledToFit()
                .mask(LinearGradient(stops: [
                    .init(color: .clear, location: 0), .init(color: .black, location: 0.09),
                    .init(color: .black, location: 0.89), .init(color: .clear, location: 1)
                ], startPoint: .top, endPoint: .bottom))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !wide {
                Image("ny_ornaments").resizable().scaledToFit()
                    .frame(width: min(width * 0.095, 51)).padding(.leading, 3)
            }
        }
        .accessibilityHidden(true).allowsHitTesting(false)
    }

    private var cover: some View {
        Group {
            if let url = URL(string: book.coverUrl), url.scheme?.lowercased() == "https" {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        coverButton(image)
                    } else if phase.error != nil {
                        coverButton(nil)
                    } else {
                        ProgressView().tint(Winter.gold)
                    }
                }
            } else {
                coverButton(nil)
            }
        }
        .frame(width: coverWidth, height: coverWidth * 1.5)
    }

    // The page edge and reader transition use the fitted image's actual bounds.
    private func coverButton(_ image: Image?) -> some View {
        Button { preview = true } label: {
            coverFace(image)
                .background(ReaderOpeningAnchor(source: source))
                .background {
                    LinearGradient(colors: [Color(hex: 0xD1B78E), .white, Color(hex: 0xD1C7B5)],
                                   startPoint: .leading, endPoint: .trailing)
                        .clipShape(RoundedRectangle(cornerRadius: 3)).padding(.vertical, 4).offset(x: 5)
                }
                .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("winter.cover")
        .accessibilityLabel(WinterL10n.text("zoom"))
        .accessibilityValue(book.title)
        .fullScreenCover(isPresented: $preview) {
            VStack(alignment: .trailing, spacing: 4) {
                Button { preview = false } label: {
                    Image(systemName: "xmark").font(.title3.weight(.semibold))
                        .frame(width: 48, height: 48).foregroundStyle(Winter.cream)
                        .background(.white.opacity(0.1), in: Circle())
                }
                .accessibilityLabel(WinterL10n.text("closePreview"))
                .accessibilityIdentifier("winter.closePreview")
                coverFace(image)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.libraryCoverAccessibility(book.title))
                    .accessibilityIdentifier("winter.preview")
            }
            .padding(14)
            .background(Winter.navy.ignoresSafeArea())
            .accessibilityAction(.escape) { preview = false }
        }
    }

    @ViewBuilder private func coverFace(_ image: Image?) -> some View {
        if let image {
            image.resizable().scaledToFit()
        } else {
            EKitapligimMissingBookCover(title: book.title, author: book.author)
                .aspectRatio(2.0 / 3.0, contentMode: .fit)
        }
    }

    private var details: some View {
        VStack(alignment: wide ? .leading : .center, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 7) { badges }.fixedSize()
                VStack(alignment: wide ? .leading : .center, spacing: 6) { badges }
            }
            Text(book.title).font(Winter.title(wide ? 30 : 26)).tracking(-0.7)
                .foregroundStyle(Winter.cream).accessibilityAddTraits(.isHeader)
            if !book.author.isEmpty {
                HStack(spacing: 7) {
                    Image(systemName: "pencil").font(.subheadline.bold()).frame(width: 25, height: 25)
                        .background(.white.opacity(0.09), in: Circle()).accessibilityHidden(true)
                    Text(book.author).font(Winter.sans(wide ? 17 : 15, bold: true))
                }.foregroundStyle(Winter.gold)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { metadata }.fixedSize()
                VStack(alignment: wide ? .leading : .center, spacing: 6) { metadata }
            }
            .padding(.vertical, 5)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 9) { actions() }.fixedSize()
                VStack(alignment: wide ? .leading : .center, spacing: 6) { actions() }
            }
            .buttonStyle(.plain)
        }
        .multilineTextAlignment(wide ? .leading : .center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: wide ? .leading : .center)
    }

    @ViewBuilder private var badges: some View {
        badge("book.closed.fill", WinterL10n.text("ebook"))
        let category = book.category.drop(while: { !$0.isLetter && !$0.isNumber })
        if !category.isEmpty {
            badge("sparkles", String(category).uppercased(with: Locale(identifier: "tr_TR")), red: true)
        }
        if book.isPremiumOnly { badge("crown.fill", L10n.premiumShortTitle) }
    }

    private func badge(_ icon: String, _ value: String, red: Bool = false) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(Winter.gold).accessibilityHidden(true)
            Text(value).tracking(0.65).foregroundStyle(.white)
        }
        .font(Winter.sans(10, bold: true))
        .padding(.horizontal, 11).padding(.vertical, 6)
        .background(red ? Winter.red : Winter.navy, in: Capsule())
        .overlay { Capsule().strokeBorder(red ? Color(hex: 0xE46768) : Winter.edge) }
    }

    @ViewBuilder private var metadata: some View {
        if book.pageCount > 0 {
            meta("book.closed.fill", WinterL10n.count("pages", book.pageCount))
            meta("clock", WinterL10n.count("minutes", book.pageCount / 2 + book.pageCount % 2))
        }
        if !book.language.isEmpty { meta("globe", book.language) }
    }

    private func meta(_ icon: String, _ value: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).foregroundStyle(Winter.gold).accessibilityHidden(true)
            Text(value).foregroundStyle(Winter.mist)
        }.font(Winter.sans(12))
    }
}

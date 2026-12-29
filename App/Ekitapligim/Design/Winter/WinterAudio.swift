import SwiftUI
import EkitapligimCore

/// The Android sheet is divided into equally sized cells. Crop only inside the selected cell.
struct WinterSprite: View {
    let name: String
    let index: Int
    let columns: Int
    let rows: Int
    var body: some View {
        GeometryReader { geo in
            let size = UIImage(named: name)?.size ?? CGSize(width: 1, height: 1)
            let ratio = size.width * CGFloat(rows) / (max(1, size.height) * CGFloat(columns))
            let width = max(geo.size.width, geo.size.height * ratio)
            let height = width / ratio
            Image(name).resizable().frame(width: width * CGFloat(columns), height: height * CGFloat(rows))
                .offset(x: -width * CGFloat(index % columns) + (geo.size.width - width) / 2,
                        y: -height * CGFloat(index / columns) + (geo.size.height - height) / 2)
        }.clipped().accessibilityHidden(true).allowsHitTesting(false)
    }
}

struct WinterAudioGenre: View {
    let category: AudioCategoryDTO
    let selected: Bool
    let select: () -> Void
    private var title: String { String(category.title.drop { !$0.isLetter && !$0.isNumber }) }
    private var index: Int {
        if title.hasPrefix("Roman") || title.hasPrefix("Fantastik") { return 0 }
        if title.hasPrefix("Kişisel") { return 2 }
        if title.hasPrefix("Tarih") { return 3 }
        if title.hasPrefix("Felsefe") { return 4 }
        if title.hasPrefix("Psikoloji") { return 5 }
        return 1
    }

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Winter.title(16).bold()).foregroundStyle(Winter.cream)
                Text(WinterL10n.count("feed.books", category.count)).font(Winter.sans(11)).foregroundStyle(Winter.gold)
            }.padding(11).frame(maxWidth: .infinity, minHeight: 92, alignment: .bottomLeading)
                .background(LinearGradient(colors: [.black.opacity(0.64), .clear], startPoint: .leading, endPoint: .trailing))
                .background { WinterSprite(name: "ny_turler_1344", index: index, columns: 2, rows: 3) }
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay { if selected { RoundedRectangle(cornerRadius: 14).strokeBorder(Winter.gold, lineWidth: 3) } }
        }.buttonStyle(.plain).multilineTextAlignment(.leading).accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct WinterRecord: View {
    let book: AudioBookDTO
    var detail = false
    var body: some View {
        Color.clear.aspectRatio(detail ? 1.32 / 1.39 : 0.94, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    let width = proxy.size.width
                    let disc = width * (detail ? 1.16 / 1.32 : 0.79)
                    ZStack(alignment: .leading) {
                        ZStack {
                            Circle().fill(AngularGradient(colors: [.black, .gray, .black, Winter.navy, .black, .gray, .black], center: .center))
                            ForEach(0..<14, id: \.self) { index in
                                Circle().strokeBorder(.white.opacity(0.14), lineWidth: 0.5).padding(CGFloat(index) * disc * 0.023)
                            }
                            Circle().fill(Winter.gold).frame(width: disc * 0.27)
                            Circle().fill(.black).frame(width: 5)
                        }.frame(width: disc, height: disc).frame(maxWidth: .infinity, alignment: .trailing)
                        EKitapligimRemoteCover(urlString: book.coverURL, title: book.title, author: book.author, contentMode: .fit)
                            .frame(width: width * 0.76, height: max(1, proxy.size.height - (detail ? 0 : 3)))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color(hex: 0xD8C7AD)) }
                            .padding(.leading, detail ? 0 : 4)
                    }.frame(height: proxy.size.height)
                }
            }.accessibilityHidden(true)
    }
}

struct WinterAudioActions {
    let state: (AudioBookDTO) -> AudioUserStateDTO
    let change: (AudioBookDTO, AudioShelfField) -> Void
    let play: (AudioBookDTO) -> Void
}

struct WinterAudioCard: View {
    let book: AudioBookDTO
    var rank: Int?
    var dark = false
    var controls: WinterAudioActions?
    let open: () -> Void
    private var state: AudioUserStateDTO { controls?.state(book) ?? book.state }
    private var accent: Color { dark ? Winter.gold : Winter.pine }
    private var muted: Color { dark ? Color(hex: 0xE1E8F4) : Color(hex: 0x425878) }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Button(action: open) { WinterRecord(book: book) }
                .accessibilityLabel(book.title).accessibilityIdentifier("audio.card.\(book.id)")
                .overlay(alignment: .bottomLeading) {
                    if let rank {
                        Text(String(rank)).font(Winter.title(18).bold()).foregroundStyle(Winter.gold)
                            .padding(6).background(Winter.navy, in: RoundedRectangle(cornerRadius: 9))
                            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Winter.gold) }.allowsHitTesting(false)
                    }
                }
                .overlay(alignment: .top) { if let controls { shelfButtons(controls) } }
                .overlay(alignment: .bottomTrailing) {
                    Button { if let controls { controls.play(book) } else { open() } } label: {
                        Image(systemName: controls == nil ? "headphones" : "play.fill")
                            .foregroundStyle(Color.white).frame(width: 36, height: 36)
                            .background(Winter.red, in: Circle()).frame(width: 44, height: 44)
                    }.accessibilityLabel(AudioL10n.text("play"))
                }
            Button(action: open) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(book.title).font(Winter.title(17).bold()).foregroundStyle(dark ? Winter.cream : Winter.ink).lineLimit(2)
                    Text(book.author).font(Winter.sans(13)).foregroundStyle(muted).lineLimit(2)
                    if let voice = book.winterVoice {
                        Label(voice, systemImage: "mic").font(Winter.sans(12)).foregroundStyle(muted).lineLimit(2)
                    }
                    Label(book.durationLabel.isEmpty ? AudioL10n.duration(book.duration) : book.durationLabel, systemImage: "clock")
                        .font(Winter.sans(12, bold: true)).foregroundStyle(accent)
                    if state.progress > 0 {
                        HStack {
                            ProgressView(value: state.progress, total: 100).tint(accent)
                            Text(state.progress / 100, format: .percent.precision(.fractionLength(0))).font(Winter.sans(11))
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }.buttonStyle(.plain).multilineTextAlignment(.leading)
    }

    private func shelfButtons(_ actions: WinterAudioActions) -> some View {
        HStack {
            Menu {
                Button(WinterL10n.text("openBook"), action: open)
                Button(WinterL10n.text(state.saved ? "listen.remove" : "listen.save")) { actions.change(book, .saved) }
                Button(WinterL10n.text(state.later ? "listen.unlater" : "listen.later")) { actions.change(book, .later) }
            } label: {
                Image(systemName: "ellipsis").frame(width: 31, height: 31).background(.white, in: Circle()).frame(width: 44, height: 44)
            }.accessibilityLabel(WinterL10n.text("listen.options"))
            Spacer(minLength: 0)
            Button { actions.change(book, .favorite) } label: {
                Image(systemName: state.favorite ? "heart.fill" : "heart").frame(width: 31, height: 31)
                    .background(.white, in: Circle()).frame(width: 44, height: 44)
            }.accessibilityLabel(AudioL10n.text(state.favorite ? "favorited" : "favorite"))
        }.foregroundStyle(Winter.red)
    }
}

struct WinterAudioShelf: View {
    let title: String
    let books: [AudioBookDTO]
    var controls: WinterAudioActions?
    let open: (Int) -> Void
    @State private var expanded = false
    private var dark: Bool { title.localizedCaseInsensitiveContains("editör") }
    private var ranked: Bool { title.localizedCaseInsensitiveContains("çok dinlenen") || title.localizedCaseInsensitiveContains("popüler") }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: dark ? "pencil" : ranked ? "waveform" : "sparkles")
                    .foregroundStyle(dark ? Winter.gold : Color(hex: 0xCD8212))
                Text(title).font(Winter.title(19, italic: dark).bold()).foregroundStyle(dark ? Color.white : Winter.ink)
                Spacer(minLength: 0)
                Button { expanded.toggle() } label: {
                    HStack(spacing: 3) {
                        Text(expanded ? WinterL10n.text("collapse") : L10n.homeSeeAll)
                        Image(systemName: expanded ? "arrow.up" : "arrow.right")
                    }.font(Winter.sans(12)).foregroundStyle(dark ? Winter.gold : Winter.red).frame(minHeight: 44)
                }
            }
            if expanded {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12, alignment: .top)], spacing: 12) {
                    cards(horizontal: false)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 16) { cards(horizontal: true) }
                }
            }
        }.padding(dark ? 10 : 0).background(dark ? Winter.navy : .clear, in: RoundedRectangle(cornerRadius: 18))
            .overlay { if dark { RoundedRectangle(cornerRadius: 18).strokeBorder(Winter.edge) } }
    }

    private func cards(horizontal: Bool) -> some View {
        ForEach(Array(books.enumerated()), id: \.element.id) { index, book in
            let card = WinterAudioCard(book: book, rank: ranked ? index + 1 : nil,
                                       dark: dark, controls: controls) { open(book.id) }
            if horizontal { card.containerRelativeFrame(.horizontal) { width, _ in min(196, max(145, width * 0.4)) } }
            else { card }
        }
    }
}

import SwiftUI
import EkitapligimCore

struct WinterListeningHero: View {
    let book: AudioBookDTO
    @ObservedObject var model: AudioDetailModel
    let signedIn: Bool
    let play: (Int?) -> Void
    let shelf: (AudioShelfField) -> Void
    let note: () -> Void
    let filter: ((String, String) -> Void)?
    @ScaledMetric private var breakpoint: CGFloat = 690
    @State private var width: CGFloat = 360
    private let midnight = Color(hex: 0x031226)
    private var wide: Bool { width >= breakpoint }

    var body: some View {
        let layout = wide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: -24))
        layout {
            art.frame(width: wide ? width / 2 : width, height: min(335, max(188, width * 0.70)))
            info.padding(.horizontal, wide ? 19 : 17).padding(.top, wide ? 19 : 0).padding(.bottom, 19)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minWidth: 0, maxWidth: .infinity)
        .background(LinearGradient(colors: [Color(hex: 0x0B2949), midnight], startPoint: .leading, endPoint: .trailing))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Winter.edge.opacity(0.5)) }
        .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded(.down) } action: { if $0 > 0 { width = $0 } }
    }

    private var art: some View {
        WinterArtwork(name: "ny_gramofon_990", focus: 1)
            .overlay(LinearGradient(stops: [.init(color: .clear, location: 0.68),
                .init(color: midnight, location: 1)], startPoint: .top, endPoint: .bottom))
            .overlay {
                GeometryReader { geo in
                    let cover = min(geo.size.width * 0.39, geo.size.height * 0.56)
                    WinterRecord(book: book, detail: true).frame(width: cover * 1.32, height: cover * 1.39)
                        .padding(.leading, geo.size.width * 0.10).frame(maxHeight: .infinity)
                }
            }.accessibilityHidden(true)
    }

    private var primary: String {
        if !signedIn { return "listen.signIn" }
        if !book.canListen { return "listen.membership" }
        if book.state.progress > 0 { return "listen.continue" }
        return book.isDemo ? "listen.sample" : "listen.start"
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(WinterL10n.text(book.isDemo ? "listen.demoTitle" : "listen.bookTitle"), systemImage: "waveform")
                .font(Winter.sans(10, bold: true)).tracking(1.3).foregroundStyle(Winter.gold)
            Text(book.title).font(Winter.title(29).bold()).tracking(-0.7).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("audio.detail.title")
            if !book.author.isEmpty {
                person("author", book.author) { Text(book.author).font(Winter.sans(18, bold: true)).foregroundStyle(Winter.gold) }
            }
            if let voice = book.winterVoice {
                person("narrator", voice) { Label(voice, systemImage: "mic").font(Winter.sans(13)) }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 15) {
                    Label(book.winterDuration, systemImage: "clock")
                    Label(AudioL10n.format("chapterCount", book.chapters.isEmpty ? book.chapterCount : book.chapters.count), systemImage: "list.bullet")
                    if !book.language.isEmpty { Label(book.language, systemImage: "globe") }
                    if let rating = book.rating, rating > 0 { Label(String(rating), systemImage: "star.fill") }
                }.font(Winter.sans(13, bold: true)).padding(.vertical, 6)
            }
            Button { play(nil) } label: {
                Label(WinterL10n.text(primary), systemImage: signedIn && !book.canListen ? "crown.fill" : "play.fill")
                    .font(Winter.sans(14, bold: true)).padding(.horizontal, 12).padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 46).background(Winter.ruby, in: Capsule())
                    .overlay { Capsule().strokeBorder(Winter.gold) }
            }.accessibilityIdentifier("audio.detail.listen")
            if signedIn {
                if book.isDemo, book.canListen, book.state.progress > 0, let first = book.chapters.first {
                    Button(WinterL10n.text("listen.restart")) { play(first.id) }.frame(minHeight: 44)
                }
                Button { shelf(.saved) } label: {
                    Label(WinterL10n.text(model.saved ? "listen.inLibrary" : "listen.add"), systemImage: model.saved ? "bookmark.fill" : "bookmark")
                        .font(Winter.sans(14)).frame(maxWidth: .infinity, minHeight: 44)
                        .overlay { Capsule().strokeBorder(Winter.gold.opacity(0.75)) }
                }.disabled(model.shelfBusy)
            }
            links
        }.buttonStyle(.plain).foregroundStyle(Winter.cream)
    }

    @ViewBuilder private func person<V: View>(_ key: String, _ name: String, @ViewBuilder label: () -> V) -> some View {
        if let filter { Button { filter(key, name) } label: { label().frame(minHeight: 44) } }
        else { label() }
    }

    private var links: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 95), spacing: 8)], spacing: 0) {
            if signedIn {
                Button { shelf(.favorite) } label: {
                    Label(WinterL10n.text("listen.favorite"), systemImage: model.favorite ? "heart.fill" : "heart").frame(minHeight: 44)
                }.disabled(model.shelfBusy).accessibilityAddTraits(model.favorite ? .isSelected : [])
                Button { shelf(.later) } label: {
                    Label(WinterL10n.text("listen.later"), systemImage: model.later ? "checkmark.circle.fill" : "clock").frame(minHeight: 44)
                }.disabled(model.shelfBusy).accessibilityAddTraits(model.later ? .isSelected : [])
                if book.canListen {
                    Button(action: note) { Label(AudioL10n.text("note"), systemImage: "square.and.pencil").frame(minHeight: 44) }
                }
            }
            if let url = URL(string: book.url), url.scheme == "https", url.user == nil, url.password == nil {
                ShareLink(item: url) { Label(AudioL10n.text("share"), systemImage: "square.and.arrow.up").frame(minHeight: 44) }
            }
        }.font(Winter.sans(12, bold: true))
    }
}

extension AudioBookDTO {
    var winterDuration: String { durationLabel.isEmpty ? AudioL10n.duration(duration) : durationLabel }
    var winterVoice: String? {
        let value = narrator.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty || value.lowercased() == "null" || value == WinterL10n.text("listen.unknown") ? nil : value
    }
}

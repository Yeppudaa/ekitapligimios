import SwiftUI
import EkitapligimCore

/// Keep the illustration below the copy, even on narrow devices with larger text.
struct WinterScene<Actions: View>: View {
    let art: String
    var kicker: String = ""
    let title: String
    var accent: String = ""
    let subtitle: String
    var pictureFirst = false
    var height: CGFloat = 150
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        VStack(spacing: 0) {
            if pictureFirst { picture }
            VStack(spacing: 10) {
                if !kicker.isEmpty {
                    Text(kicker.uppercased()).font(Winter.sans(10, bold: true)).tracking(1.2).foregroundStyle(Winter.gold)
                }
                (Text(title).font(Winter.title(30)).foregroundColor(Winter.cream)
                    + Text(accent.isEmpty ? "" : " " + accent).font(Winter.title(30, italic: true)).foregroundColor(Winter.gold))
                    .accessibilityAddTraits(.isHeader)
                if !subtitle.isEmpty {
                    Text(subtitle).font(Winter.sans(14)).foregroundStyle(Winter.mist).lineSpacing(3)
                }
                actions()
            }
            .multilineTextAlignment(pictureFirst ? .leading : .center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: pictureFirst ? .leading : .center)
            .padding(.horizontal, 18).padding(.top, pictureFirst ? 0 : 26).padding(.bottom, pictureFirst ? 22 : 0)
            if !pictureFirst { picture }
        }
        .modifier(WinterSnow(home: !pictureFirst, centeredControl: true))
        .background(Winter.night)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(Winter.edge.opacity(0.73)) }
    }

    private var picture: some View {
        WinterArtwork(name: art, focus: 0.79, vertical: 0.64).frame(height: height)
            .overlay(LinearGradient(colors: [Winter.night, .clear, .clear, .clear],
                                    startPoint: pictureFirst ? .bottom : .top, endPoint: pictureFirst ? .top : .bottom))
    }
}

struct WinterRecord: View {
    let book: AudioBookDTO
    var body: some View {
        ZStack(alignment: .trailing) {
            ZStack {
                Circle().fill(AngularGradient(colors: [.black, .gray, .black, Winter.navy, .black, .gray, .black], center: .center))
                ForEach(0..<14, id: \.self) { i in
                    Circle().strokeBorder(.white.opacity(0.15), lineWidth: 0.5).padding(CGFloat(i) * 2.3)
                }
                Circle().fill(Winter.gold).frame(width: 28, height: 28)
            }.frame(width: 100, height: 100).accessibilityHidden(true)
            AudioCoverView(book: book, width: 89).padding(.trailing, 35)
            Image(systemName: "headphones").foregroundStyle(Winter.gold)
                .padding(6).background(Winter.navy, in: Circle()).offset(y: 42).accessibilityHidden(true)
        }.frame(maxWidth: .infinity)
    }
}

import SwiftUI
import EkitapligimCore

struct WinterAssistant: View {
    @ObservedObject var model: AIAssistantModel
    @Binding var input: String
    let preview: Bool
    let history: () -> Void
    let settings: () -> Void
    let submit: (String) -> Void
    @State private var filters = false
    @State private var width: CGFloat = 350
    @ScaledMetric private var scale: CGFloat = 1
    @FocusState private var focused: Bool
    private var enabled: Bool { preview ? !model.busy : model.canSend }
    private var limit: Int { model.bootstrap?.constraints.maxMessageLength ?? 1000 }
    private var tooLong: Bool { input.unicodeScalars.count > limit }
    private var disabled: Bool { !enabled || input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || tooLong }

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 0) {
                header
                if !preview { introduction }
                WinterArtwork(name: "ny_pusula_960", focus: 1)
                    .frame(height: min(258, width / 2.12))
                    .overlay(LinearGradient(stops: [.init(color: Winter.night, location: 0),
                        .init(color: .clear, location: 0.18), .init(color: .clear, location: 0.86),
                        .init(color: Winter.navy, location: 1)], startPoint: .top, endPoint: .bottom))
                if preview { introduction }
                composer
                if filters { preferences }
                if tooLong {
                    Text(String(format: AIL10n.text("charactersFormat"), input.unicodeScalars.count, limit))
                        .font(.caption).foregroundStyle(Winter.cream).padding(.bottom, 6)
                }
                if let usage = model.bootstrap?.usage {
                    Text(String(format: WinterL10n.text("ai.quota"), usage.remaining, usage.limit))
                        .font(Winter.sans(12, bold: true)).foregroundStyle(Winter.gold).padding(.bottom, 12)
                } else { Spacer().frame(height: 8) }
            }
            .background(LinearGradient(colors: [Winter.night, Winter.navy, Color(hex: 0x0C3152)],
                                       startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 18))
            if preview || model.contextBookID == nil { winterSuggestions }
        }.buttonStyle(.plain).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var header: some View {
        HStack(spacing: 4) {
            Label(WinterL10n.text("ai.title"), systemImage: "location.north.circle.fill")
                .font(Winter.sans(12, bold: true)).foregroundStyle(Winter.gold)
            Spacer(minLength: 0)
            Button(action: history) {
                Image(systemName: preview ? "arrow.up.left.and.arrow.down.right" : "clock.arrow.circlepath")
                    .frame(width: 44, height: 44)
            }.accessibilityLabel(preview ? WinterL10n.text("ai.expand") : AIL10n.text("history"))
                .disabled(preview && model.busy)
                .accessibilityIdentifier(preview ? "ai.expand" : "ai.history")
            Button(action: settings) {
                Image(systemName: preview ? "xmark" : "gearshape.fill").frame(width: 44, height: 44)
            }.accessibilityLabel(preview ? L10n.commonClose : AIL10n.text("preferences"))
                .accessibilityIdentifier(preview ? "ai.close" : "ai.preferences")
        }.foregroundStyle(Winter.cream).padding(.leading, 14).padding(.trailing, 6).padding(.vertical, 5)
    }

    private var introduction: some View {
        VStack(spacing: 7) {
            (Text(WinterL10n.text("assistantLead") + " ").font(Winter.title(preview ? 28 : 32).bold()).foregroundColor(Winter.cream)
                + Text(WinterL10n.text("assistantEnd")).font(Winter.title(preview ? 28 : 32, italic: true)).foregroundColor(Winter.gold))
                .accessibilityAddTraits(.isHeader)
            Text(WinterL10n.text(preview ? "ai.mini" : "ai.lead")).font(Winter.sans(14)).lineSpacing(3)
                .foregroundStyle(Winter.cream).padding(.horizontal, 20)
        }.fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.center).padding(.bottom, 7)
    }

    private var composer: some View {
        HStack(spacing: 3) {
            Button { filters.toggle() } label: {
                Image(systemName: "slider.horizontal.3").foregroundStyle(Winter.pine).frame(width: 44, height: 44)
            }.accessibilityLabel(WinterL10n.text("ai.preferences")).accessibilityIdentifier("ai.filters")
                .accessibilityAddTraits(filters ? .isSelected : [])
            TextField(WinterL10n.text("ai.ask"), text: $input, axis: .vertical)
                .font(Winter.sans(14)).foregroundStyle(Winter.ink).tint(Winter.pine)
                .focused($focused).lineLimit(1...4).accessibilityIdentifier("ai-input")
            Button { focused = false; submit(input) } label: {
                Image(systemName: "paperplane.fill").foregroundStyle(.white).frame(width: 40, height: 40)
                    .background(Winter.red.opacity(disabled ? 0.8 : 1), in: RoundedRectangle(cornerRadius: 12))
                    .frame(width: 44, height: 44)
            }.disabled(disabled).accessibilityLabel(AIL10n.text("send")).accessibilityIdentifier("ai-send")
        }.padding(5).background(.white, in: RoundedRectangle(cornerRadius: 17))
            .overlay { RoundedRectangle(cornerRadius: 17).strokeBorder(Winter.edge) }
            .padding(.horizontal, 12).padding(.vertical, 6)
    }

    private var preferences: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 106), spacing: 8)], spacing: 5) {
            ForEach(0..<5, id: \.self) { index in
                let term = WinterL10n.text("ai.filter.\(index)")
                let next = input.isEmpty ? term : input + " · " + term
                Button { input = next; focused = true } label: {
                    Text(term).font(Winter.sans(13)).foregroundStyle(Winter.cream)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Winter.mist.opacity(0.55)) }
                }.disabled(next.unicodeScalars.count > limit)
            }
        }.padding(.horizontal, 12).padding(.bottom, 8)
    }

    private var winterSuggestions: some View {
        let washes = [Color(hex: 0xE2F6EF), Winter.cream, Color(hex: 0xEBEFFF), Color(hex: 0xFFEEE6)]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: width / scale >= 306 ? 2 : 1), spacing: 8) {
            ForEach(0..<4, id: \.self) { index in
                let key = "ai.\(index)"
                Button { submit(WinterL10n.text(key + ".prompt")) } label: {
                    HStack(spacing: 5) {
                        WinterSprite(name: "ny_simgeler_400", index: index, columns: 2, rows: 2)
                            .frame(width: 38, height: 38)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(WinterL10n.text(key)).font(Winter.sans(12, bold: true))
                            Text(WinterL10n.text(key + ".hint")).font(Winter.sans(11))
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }.padding(.horizontal, 6).padding(.vertical, 12)
                        .background(LinearGradient(colors: [washes[index], .white], startPoint: .leading, endPoint: .trailing))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Winter.edge.opacity(0.62)) }
                }.disabled(!enabled).accessibilityIdentifier("ai.suggestion.\(index)").buttonStyle(.plain).multilineTextAlignment(.leading)
            }
        }.foregroundStyle(Winter.ink).padding(.horizontal, 4)
    }

}

import SwiftUI
import EkitapligimCore

struct MembershipDashboard: View {
    let center: MembershipCenter
    let flow: IyzicoMembershipController
    let plans: () -> Void
    @State private var stopping: MembershipCenter.Item?
    @Environment(\.winter) private var winter
    private var history: MembershipCenter.History { center.history }

    var body: some View {
        summary
        let current = center.items.filter { !$0.archive }
        if !current.isEmpty {
            heading("manage")
            ForEach(current) { item in
                VStack(alignment: .leading, spacing: 10) {
                    itemSummary(item)
                    if item.refresh {
                        Button(memberText("refresh")) { Task { await flow.manage(item, action: .refresh) } }
                            .buttonStyle(.bordered).accessibilityIdentifier("membership.refresh")
                    }
                    if item.stop {
                        Button(memberText("stop"), role: .destructive) { stopping = item }
                            .frame(minHeight: 44).accessibilityIdentifier("membership.stop")
                    }
                }.memberCard()
            }
        }
        if current.contains(where: \.card) {
            heading("card")
            ForEach(current.filter(\.card)) { item in
                VStack(alignment: .leading, spacing: 8) {
                    Label(item.title, systemImage: "creditcard.fill").font(.headline)
                    Text(memberText("cardNote")).font(.caption)
                    Button(memberText("edit")) { Task { await flow.manage(item, action: .card) } }
                        .frame(minHeight: 44).buttonStyle(.bordered)
                        .accessibilityIdentifier("membership.card")
                }.memberCard()
            }
        }
        let old = center.items.filter(\.archive)
        if !old.isEmpty {
            DisclosureGroup(memberText("past", String(old.count))) {
                ForEach(old) { item in itemSummary(item).padding(.vertical, 8) }
            }.memberCard()
        }
        if !history.active.isEmpty || !history.upcoming.isEmpty {
            DisclosureGroup(memberText("details")) {
                events(history.active + history.upcoming)
            }.memberCard()
        }
        transactions
            .alert(memberText("stopTitle"), isPresented: Binding(
                get: { stopping != nil }, set: { if !$0 { stopping = nil } }
            ), presenting: stopping) { item in
                Button(memberText("stop"), role: .destructive) {
                    Task { await flow.manage(item, action: .stop, confirmed: true) }
                }
                Button(memberText("cancel"), role: .cancel) {}
            } message: { item in
                Text(memberText("stopBody", item.title) + (item.until > 0 ? "\n\n" + memberText("end", memberDate(item.until)) : ""))
            }
    }

    private var summary: some View {
        let membership = center.membership
        return VStack(alignment: .leading, spacing: 10) {
            Text(membership.title).font(Winter.title(24))
            if let remaining = membership.remaining, !remaining.isEmpty {
                Text(memberText("remaining", remaining)).foregroundStyle(Winter.gold)
            }
            if let end = membership.endDate, end > 0 { Text(memberText("until", memberDate(end))) }
            if let percent = membership.remainingPercent, (0...100).contains(percent) {
                ProgressView(value: Double(percent), total: 100).tint(Winter.gold)
            }
            Button(action: plans) {
                Label(memberText("plans"), systemImage: "crown.fill")
                    .frame(maxWidth: .infinity, minHeight: 46).foregroundStyle(Winter.navy)
                    .background(Winter.gold, in: RoundedRectangle(cornerRadius: 12))
            }.buttonStyle(.plain)
        }
        .foregroundStyle(.white).padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if winter {
                WinterArtwork(name: "ny_crown").overlay(Winter.navy.opacity(0.74))
            } else { Winter.navy }
        }.clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func heading(_ key: String) -> some View {
        Label(memberText(key), systemImage: "sparkles").font(Winter.title(21))
    }

    private func itemSummary(_ item: MembershipCenter.Item) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.title).font(.headline)
            Text([item.label, item.price ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")).foregroundStyle(Winter.pine)
            if item.created > 0 { stamp("start", item.created) }
            if item.scheduled > 0 { stamp("scheduled", item.scheduled) }
            if item.next > 0 { stamp("next", item.next) }
            if item.until > 0 { stamp("paidThrough", item.until) }
        }.font(.subheadline)
    }

    private func stamp(_ key: String, _ time: Int) -> some View {
        Text(memberText(key) + " · " + memberDate(time))
    }

    private func fetch(type: String? = nil, channel: String? = nil, page: Int = 1) {
        let query = MembershipHistoryQuery(type: type ?? history.filter, channel: channel ?? history.channel, page: page)
        Task { await flow.showCenter(query) }
    }

    private var transactions: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(memberText("history", String(history.count))).font(Winter.title(21))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(history.types.keys.sorted(), id: \.self) { type in
                        Button(history.types[type] ?? type) { fetch(type: type) }
                            .buttonStyle(.borderedProminent)
                            .foregroundStyle(.white)
                            .tint(type == history.filter ? Winter.navy : Winter.pine)
                    }
                }
            }
            if history.channels.count > 1 {
                Menu(history.channels[history.channel] ?? history.channel) {
                    ForEach(history.channels.keys.sorted(), id: \.self) { key in
                        Button(history.channels[key] ?? key) { fetch(channel: key) }
                    }
                }.frame(minHeight: 44)
            }
            if history.rows.isEmpty {
                if history.channel != "tumu" || history.filter != "tumu" {
                    Text(memberText("none"))
                    Button(memberText("all")) { fetch(type: "tumu", channel: "tumu") }
                } else { Text(memberText("empty")) }
            }
            events(history.rows)
            if history.pages > 1 {
                HStack {
                    Button(memberText("previous")) { fetch(page: history.page - 1) }.disabled(history.page <= 1)
                    Spacer()
                    Text("\(history.page) / \(history.pages)")
                    Spacer()
                    Button(memberText("more")) { fetch(page: history.page + 1) }.disabled(history.page >= history.pages)
                }.frame(minHeight: 44)
            }
        }.memberCard()
    }

    private func events(_ rows: [MembershipCenter.Event]) -> some View {
        ForEach(rows.indices, id: \.self) { index in
            let event = rows[index]
            Divider()
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 6) {
                    if let date = event.date, date > 0 { Text(memberDate(date)) }
                    if let renewal = event.renewal { Text(renewal) }
                    if let end = event.end?.date, end > 0 { stamp("paidThrough", end) }
                    let details = event.details ?? []
                    ForEach(details.indices, id: \.self) { i in
                        let detail = details[i]
                        Text(detail.name + " · " + (detail.value ?? detail.date.map(memberDate) ?? ""))
                    }
                    if event.retry == true { Button(memberText("open"), action: plans) }
                }.font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Text(event.title).font(.headline)
                    Text(event.source + " · " + event.kind).font(.caption)
                    Text([event.label, event.amount].compactMap { $0 }.joined(separator: " · ")).font(.subheadline)
                }.padding(.vertical, 6)
            }
        }
    }
}

private extension View {
    func memberCard() -> some View {
        frame(maxWidth: .infinity, alignment: .leading).padding(16)
            .background(.white, in: RoundedRectangle(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Winter.edge.opacity(0.52)) }
    }
}

import SwiftUI
import EkitapligimCore

struct WinterPortrait<Details: View>: View {
    let username: String
    let avatar: String?
    let banner: String?
    let admin: Bool
    let vip: Bool
    let premium: Bool
    let verified: Bool
    var staff = false
    var userID: String? = nil
    var edit: (() -> Void)? = nil
    var logout: (() -> Void)? = nil
    @ViewBuilder let details: () -> Details
    @State private var width: CGFloat = 360
    @State private var showBanner = false
    private var background: Color {
        Color(hex: admin ? 0x071931 : vip ? 0x02241E : premium ? 0x290E20 : 0x052E38)
    }
    private var accent: Color {
        admin ? Color(hex: 0xA8DEFF) : vip ? Color(hex: 0x70EEC4) : premium ? Winter.gold : Color(hex: 0xADEADA)
    }
    private var size: CGFloat { admin || vip ? 122 : premium ? 100 : 90 }
    private var art: String { admin ? "ny_admin" : vip ? "ny_vip" : premium ? "ny_premium" : "ny_member" }

    var body: some View {
        let height = min(292, max(145, width * 0.414))
        VStack(spacing: 7) {
            if let edit {
                Button(action: edit) {
                    photo.overlay(alignment: .bottomTrailing) {
                        Image(systemName: "camera.fill").foregroundStyle(Winter.ink).frame(width: 32, height: 32)
                            .background(Winter.cream, in: Circle()).overlay { Circle().strokeBorder(Winter.gold) }
                    }
                }.buttonStyle(.plain).accessibilityLabel(WinterL10n.text("portrait.edit"))
                    .accessibilityIdentifier(premium ? "premium.avatar.frame" : "profile.avatar.edit")
            } else {
                photo.accessibilityElement(children: .ignore)
                    .accessibilityLabel(username)
                    .accessibilityIdentifier(premium ? "premium.avatar.frame" : "member.avatar")
            }
            HStack(spacing: 9) {
                ReaderName(userID: userID, name: username, dark: true) { Text(username) }.font(Winter.title(27).bold())
                    .accessibilityIdentifier(logout == nil ? "member.username" : "profile.username")
                    .accessibilityValue(premium ? PremiumAvatarL10n.verifiedMember : (verified ? L10n.membersVerified : ""))
                if verified || admin || vip || premium {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 19)).foregroundStyle(accent)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 7) { badges }.fixedSize()
                VStack(spacing: 6) { badges }
            }
            details()
        }
        .multilineTextAlignment(.center).foregroundStyle(Winter.cream)
        .padding(.horizontal, 9).padding(.top, height - size / 2).padding(.bottom, 12).frame(maxWidth: .infinity)
        .modifier(WinterSnow())
        .overlay(alignment: .topLeading) {
            if let logout {
                Button(action: logout) {
                    HStack(spacing: 5) {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                        if width >= 285 { Text(AccountL10n.text("logout.title")).lineLimit(1) }
                    }.font(Winter.sans(12, bold: true)).padding(.horizontal, 11).frame(minHeight: 39)
                        .foregroundStyle(Winter.cream).background(Winter.night.opacity(0.94), in: Capsule())
                        .overlay { Capsule().strokeBorder(Winter.cream.opacity(0.5)) }.frame(minHeight: 44)
                }.buttonStyle(.plain).padding(5).accessibilityLabel(L10n.profileLogout)
                    .accessibilityIdentifier("profile.quickLogout")
            }
        }
        .overlay(alignment: logout == nil ? .topLeading : .topTrailing) {
            if let banner, let url = URL(string: banner), url.scheme == "https", url.host != nil, url.user == nil, url.password == nil {
                Button { showBanner = true } label: {
                    Image(systemName: "photo").frame(width: 39, height: 39)
                        .foregroundStyle(Winter.cream).background(Winter.night.opacity(0.94), in: Circle())
                        .overlay { Circle().strokeBorder(Winter.cream.opacity(0.5)) }.frame(width: 48, height: 48)
                }.padding(6).padding(.trailing, logout == nil ? 0 : 48).accessibilityLabel(WinterL10n.text("portrait.banner"))
                    .sheet(isPresented: $showBanner) {
                        NavigationStack {
                            AsyncImage(url: url) { phase in
                                if let image = phase.image { image.resizable().scaledToFit() }
                                else if phase.error != nil { Image(systemName: "photo") }
                                else { ProgressView() }
                            }.navigationTitle(WinterL10n.text("portrait.banner")).navigationBarTitleDisplayMode(.inline)
                                .toolbar { Button(L10n.commonClose) { showBanner = false } }
                        }.presentationDetents([.medium, .large])
                    }
            }
        }
        .background(alignment: .top) {
            WinterArtwork(name: art + "_900", focus: 0.5, vertical: 0).frame(height: height)
                .overlay { ShopCover(userID: userID) }
                .overlay(LinearGradient(stops: [.init(color: .clear, location: 0.74), .init(color: background, location: 1)],
                                        startPoint: .top, endPoint: .bottom))
        }
        .background(background).clipShape(UnevenRoundedRectangle(topLeadingRadius: 17, topTrailingRadius: 17))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { if $0 > 0 { width = $0 } }
    }

    @ViewBuilder private var badges: some View {
        if admin || staff {
            badge(admin ? WinterL10n.text("portrait.admin").uppercased(with: Locale.current) : WinterL10n.text("portrait.staff"),
                  icon: "checkmark.shield")
        }
        if vip { badge(WinterL10n.text("vip").uppercased(with: Locale.current), icon: "diamond") }
        else if premium { badge(WinterL10n.text("coverTitle").uppercased(), icon: "crown", gold: true) }
        else if !admin && !staff { badge(WinterL10n.text("portrait.member"), icon: "book") }
    }

    private func badge(_ title: String, icon: String, gold: Bool = false) -> some View {
        Label(title, systemImage: icon).font(Winter.sans(11, bold: true))
            .foregroundStyle(gold ? Color(hex: 0x583410) : vip ? Winter.gold : Winter.cream)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(gold ? Winter.gold : accent.opacity(0.11), in: Capsule())
            .overlay { Capsule().strokeBorder(gold || vip ? Winter.gold : accent.opacity(0.55)) }
    }

    private var photo: some View {
        WinterReaderPhoto(name: username, avatar: avatar, size: size, admin: admin, vip: vip, premium: premium, userID: userID)
    }
}

struct WinterReaderPhoto: View {
    let name: String
    let avatar: String?
    let size: CGFloat
    let admin, vip, premium: Bool
    var userID: String? = nil
    private var frame: String? { admin ? "ny_admin_frame" : vip ? "ny_vip_frame" : premium ? "ny_premium_frame" : nil }

    var body: some View {
        // A frame or portrait bought in the shop takes the place of the membership frame.
        ReaderAvatar(userID: userID, urlString: avatar, username: name, size: size) { membership }
    }

    private var membership: some View {
        ZStack {
            if frame == nil {
                Circle().fill(AngularGradient(colors: [Color(hex: 0x64C9B6), Winter.cream, Color(hex: 0x975909),
                    Winter.gold, Color(hex: 0x68D2C9), Winter.cream, Color(hex: 0x64C9B6)], center: .center))
            }
            EKAvatar(urlString: avatar, username: name, size: size * (admin || vip ? 0.68 : premium ? 0.79 : 0.87),
                     background: Winter.cream, foreground: Winter.navy)
            if let frame {
                Image(frame).resizable().scaledToFit().accessibilityHidden(true).allowsHitTesting(false)
            }
        }.frame(width: size, height: size)
    }
}

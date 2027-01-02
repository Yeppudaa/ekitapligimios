import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass
import EkitapligimCore

private let rewardSurface = LinearGradient(colors: [Color(hex: 0x09213B), Color(hex: 0x09213B), Color(hex: 0x0B5B50)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)

/// The daily Jeton card and reward messages of the website, in the app's own corner.
struct ReaderRewardsView: View {
    @Environment(ReaderShopModel.self) private var shop: ReaderShopModel?
    let onEarn: () -> Void

    var body: some View {
        if let shop, shop.isMember {
            VStack(alignment: .trailing, spacing: 9) {
                if let item = shop.news.first {
                    note(item, shop: shop)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .task(id: shop.news.count) {
                            do { try await Task.sleep(for: .seconds(5.5)) } catch { return }
                            withAnimation { shop.dismissNews() }
                        }
                }
                if shop.showsDaily, let daily = shop.wallet?.daily {
                    DailyCoinCard(shop: shop, daily: daily, onEarn: onEarn)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(maxWidth: 352, alignment: .trailing)
            .padding(.horizontal, 12)
            .animation(.easeOut(duration: 0.3), value: shop.showsDaily)
            .animation(.easeOut(duration: 0.3), value: shop.news.count)
        }
    }

    private func note(_ item: RewardNews, shop: ReaderShopModel) -> some View {
        Button(action: onEarn) {
            HStack(spacing: 11) {
                ShopPicture(url: shop.siteURL("magaza/jeton.webp"), side: 34).frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(ShopL10n.text(item.waits ? "plusCoinsWaits" : "plusCoins", ShopL10n.coins(item.amount)))
                        .font(.subheadline.weight(.heavy)).foregroundStyle(Winter.gold)
                    Text(item.title).font(.caption).foregroundStyle(Color(hex: 0xD9E6E6)).lineLimit(2)
                }.multilineTextAlignment(.leading)
            }
            .padding(.leading, 11).padding(.trailing, 18).padding(.vertical, 9)
            .background(rewardSurface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color(hex: 0xD9B066)) }
        }
        .buttonStyle(.plain)
        .shadow(color: .black.opacity(0.22), radius: 12, y: 5)
        .accessibilityIdentifier("reward.note")
        .onAppear {
            UIAccessibility.post(notification: .announcement,
                argument: ShopL10n.text("plusCoins", ShopL10n.coins(item.amount)) + ", " + item.title)
        }
    }
}

struct DailyCoinCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let shop: ReaderShopModel
    let daily: DailyCoin
    let onEarn: () -> Void
    @State private var busy = false
    @State private var failed = false
    @State private var turn = 0.0

    private var title: String {
        if daily.justTaken { return daily.amount > 0 ? ShopL10n.text("daily.mine", ShopL10n.coins(daily.amount)) : ShopL10n.text("daily.forward") }
        if daily.saved { return ShopL10n.text("daily.saved") }
        return daily.day > 1 ? ShopL10n.text("daily.day", String(daily.day)) : ShopL10n.text("daily.title")
    }

    private var message: String {
        if failed { return ShopL10n.text("daily.failed") }
        if daily.justTaken { return daily.amount == 0 ? ShopL10n.text("daily.limit") : ShopL10n.text("daily.takenBody", String(daily.day)) }
        if daily.saved { return ShopL10n.text("daily.savedBody") }
        return ShopL10n.text(daily.day > 1 ? "daily.grow" : "daily.start")
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                ShopPicture(url: shop.siteURL("magaza/jeton.webp"), side: 58).frame(width: 58, height: 58)
                    .rotation3DEffect(.degrees(turn), axis: (x: 0, y: 1, z: 0))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(Winter.title(21).bold()).foregroundStyle(Color(hex: 0xFFE3A6)).padding(.trailing, 30)
                    Text(message).font(.footnote).foregroundStyle(Color(hex: 0xD9E6E6)).padding(.bottom, 5)
                    week
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !daily.justTaken {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { actions }
                    VStack(spacing: 4) { actions }
                }
            }
        }
        .padding(15)
        .background(rewardSurface, in: RoundedRectangle(cornerRadius: 21, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 21, style: .continuous).strokeBorder(Color(hex: 0xD9B066)) }
        .overlay(alignment: .topTrailing) {
            Button { shop.closeDaily() } label: {
                Image(systemName: "xmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color(hex: 0xE8EEF0))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(ShopL10n.text("daily.close")).accessibilityIdentifier("daily.coin.close")
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .shadow(color: .black.opacity(0.25), radius: 16, y: 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("daily.coin")
        .task(id: daily.justTaken) {
            guard daily.justTaken else { return }
            if !reduceMotion { withAnimation(.easeInOut(duration: 0.9)) { turn = 720 } }
            UIAccessibility.post(notification: .announcement, argument: title)
            do { try await Task.sleep(for: .seconds(6.4)) } catch { return }
            shop.closeDaily()
        }
    }

    private var week: some View {
        let now = max(0, daily.day - 1) % 7
        return HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { day in
                Capsule().frame(height: 6).foregroundStyle(day < now || day == now && daily.justTaken ? Color(hex: 0xF4BE5F)
                    : day == now ? Color(hex: 0xFFF0C9) : Color.white.opacity(0.15))
            }
        }.accessibilityHidden(true)
    }

    @ViewBuilder private var actions: some View {
        Button {
            busy = true
            failed = false
            Task {
                failed = !(await shop.takeDaily())
                busy = false
            }
        } label: {
            Text(busy ? ShopL10n.text("daily.taking") : failed ? ShopL10n.text("retry")
                 : ShopL10n.text("daily.take", ShopL10n.coins(daily.amount)))
                .font(.subheadline.weight(.heavy)).foregroundStyle(Color(hex: 0x33200A)).lineLimit(1)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(Color(hex: 0xFBD27F).opacity(busy ? 0.7 : 1), in: Capsule())
        }.buttonStyle(.plain).disabled(busy).accessibilityIdentifier("daily.coin.take")
        Button(action: onEarn) {
            Text(ShopL10n.text("daily.tasks")).font(.footnote.weight(.bold)).foregroundStyle(Color(hex: 0xFFE3A6)).lineLimit(1)
                .padding(.horizontal, 10).frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("daily.coin.tasks")
    }
}

/// A short line with the coin picture, shown where a rating or comment can earn Jeton.
struct CoinHint: View {
    @Environment(ReaderShopModel.self) private var shop: ReaderShopModel?
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            ShopPicture(url: shop?.siteURL("magaza/jeton.webp"), side: 18).frame(width: 18, height: 18)
            Text(text).font(.footnote.weight(.bold)).foregroundStyle(Color(hex: 0x87531A))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Presence

/// Notices touches anywhere in the window without taking part in them, so active minutes are counted only while the reader is here.
struct TouchWatcher: UIViewRepresentable {
    let onTouch: () -> Void

    func makeUIView(context: Context) -> Probe { Probe() }

    func updateUIView(_ view: Probe, context: Context) { view.watch.onTouch = onTouch }

    static func dismantleUIView(_ view: Probe, coordinator: ()) { view.watch.view?.removeGestureRecognizer(view.watch) }

    final class Probe: UIView {
        let watch: Watch = {
            let watch = Watch(target: nil, action: nil)
            watch.cancelsTouchesInView = false
            watch.delaysTouchesEnded = false
            return watch
        }()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let window, watch.view !== window else { return }
            watch.view?.removeGestureRecognizer(watch)
            window.addGestureRecognizer(watch)
        }
    }

    final class Watch: UIGestureRecognizer {
        var onTouch: () -> Void = {}

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            onTouch()
            state = .failed
        }

        override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
        override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    }
}

private struct CountsReading: ViewModifier {
    @Environment(ReaderShopModel.self) private var shop: ReaderShopModel?
    func body(content: Content) -> some View {
        content.onAppear { shop?.openReaders += 1 }.onDisappear { shop?.openReaders -= 1 }
    }
}

extension View {
    /// A page being read may stay untouched longer than other screens.
    func countsAsReading() -> some View { modifier(CountsReading()) }
}

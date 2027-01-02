import SwiftUI
import UIKit
import WebKit
import EkitapligimCore

enum ShopStyle {
    static let night = Color(hex: 0x18112F)
    static let blue = Color(hex: 0x091E33)
    static let promotion = Color(hex: 0x071931)
    static let card = LinearGradient(colors: [Color(hex: 0x2A1A50), night, Color(hex: 0x3B1D4E)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// Shared settings of the two small web areas: the shop itself and the showcase on a profile.
@MainActor
enum ShopWeb {
    /// The app already has its own menu, reward cards and assistant; the page's copies stay hidden here.
    static let pageStyle = """
    (function(){if(!/(^|\\.)ekitapligim\\.com$/.test(location.hostname)||document.getElementById('ekUygulama')||!document.documentElement)return;
    var s=document.createElement('style');s.id='ekUygulama';s.textContent=
    '.shopFoot,.ekJetonCard,.ekJetonToasts,.ekAndroidAppPrompt,.ekIosAppPrompt,#ek-app-reminder,#ekAiWidget{display:none!important}'+
    'html{-webkit-tap-highlight-color:transparent;overscroll-behavior-y:none;-webkit-text-size-adjust:100%}';
    document.documentElement.appendChild(s)})()
    """

    static let promotionStyle = """
    (function(){if(!/(^|\\.)ekitapligim\\.com$/.test(location.hostname)||document.getElementById('ekOneCikar')||!document.documentElement)return;
    var s=document.createElement('style');s.id='ekOneCikar';s.textContent=
    'html,body{background:#071931!important}body>*:not(dialog){visibility:hidden!important}'+
    '.vipPick::backdrop{backdrop-filter:none!important}.vipPick input[type=radio]{color-scheme:light}';
    document.documentElement.appendChild(s)})()
    """

    static let closeDialog = """
    (function(){var d=[].slice.call(document.querySelectorAll('dialog[open]')).pop();
    if(!d)return 0;var b=d.querySelector('.vipPick-close,.x,[aria-label="Kapat"],[data-close]');if(b)b.click();else d.close();return 1})()
    """

    static let isMember = """
    (function(){try{if(typeof user==='object'&&user&&user.member===false)return 0}catch(e){}
    var h=document.documentElement;return h.dataset.loggedIn==='false'?0:1})()
    """

    static func make(data: WKWebsiteDataStore, scripts: [String]) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = data
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.allowsInlineMediaPlayback = true
        for script in scripts {
            // The early copy avoids a flash; the late copy covers a page that was not ready yet.
            for time in [WKUserScriptInjectionTime.atDocumentStart, .atDocumentEnd] {
                configuration.userContentController.addUserScript(
                    WKUserScript(source: script, injectionTime: time, forMainFrameOnly: true))
            }
        }
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.allowsLinkPreview = false
        view.allowsBackForwardNavigationGestures = false
        view.isOpaque = false
        view.overrideUserInterfaceStyle = .light
        view.scrollView.bounces = false
        return view
    }

    /// Cancelled loads are our own interceptions, not failures.
    static func isFailure(_ error: Error) -> Bool {
        let error = error as NSError
        return error.code != NSURLErrorCancelled && !(error.domain == "WebKitErrorDomain" && error.code == 102)
    }
}

/// Drives one visit to the shop. Prices, purchases and balances are decided by the website only.
@MainActor
final class ShopBrowser: NSObject, ObservableObject {
    enum Phase { case opening, ready, failed }

    struct Message {
        let text: String
        let asks: Bool
        let answer: (Bool) -> Void
    }

    @Published private(set) var phase = Phase.opening
    @Published private(set) var header: Color
    @Published private(set) var attempt = 0
    @Published var message: Message?
    let web: WKWebView
    let promotion: Bool
    var onClose: () -> Void = {}
    var onNative: (AppRoute) -> Void = { _ in }

    private let shop: ReaderShopModel
    private var page: String
    private var renewed = false
    /// A page may ask to leave more than once; only the first one moves the app.
    private var left = false

    init(shop: ReaderShopModel, page: String) {
        self.shop = shop
        let safe = ReaderShopPolicy.safePage(page)
        let promotion = ReaderShopPolicy.isPromotion(safe)
        self.page = safe
        self.promotion = promotion
        header = promotion ? ShopStyle.promotion : Self.header(for: shop.siteURL(safe))
        web = ShopWeb.make(data: shop.webData, scripts: promotion ? [ShopWeb.pageStyle, ShopWeb.promotionStyle] : [ShopWeb.pageStyle])
        super.init()
        let night = UIColor(promotion ? ShopStyle.promotion : ShopStyle.night)
        web.backgroundColor = night
        web.scrollView.backgroundColor = night
        web.navigationDelegate = self
        web.uiDelegate = self
        let edge = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(edgeSwiped))
        edge.edges = .left
        web.addGestureRecognizer(edge)
    }

    private static func header(for url: URL?) -> Color {
        guard let url else { return ShopStyle.night }
        return ReaderShopPolicy.hasBlueHeader(url) ? ShopStyle.blue : ShopStyle.night
    }

    func open() async {
        phase = .opening
        do {
            let request = try await shop.webRequest(page: page, again: attempt > 0)
            guard !Task.isCancelled else { return }
            web.load(request)
            try await Task.sleep(for: .seconds(40))
            if phase == .opening { phase = .failed }
        } catch {
            if !Task.isCancelled { phase = .failed }
        }
    }

    /// The promotion window is the whole screen here, so closing it leaves the screen.
    func watchPromotion() async {
        guard promotion else { return }
        while !Task.isCancelled {
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            guard phase == .ready, let url = web.url, isOurs(url) else { continue }
            if await number("document.querySelector('dialog[open]')?1:0") == 0 { close() }
        }
    }

    func retry() { attempt += 1 }

    func close() {
        guard !left else { return }
        left = true
        onClose()
    }

    private func native(_ route: AppRoute) {
        guard !left else { return }
        left = true
        onNative(route)
    }

    @objc private func edgeSwiped(_ gesture: UIScreenEdgePanGestureRecognizer) {
        if gesture.state == .ended, gesture.translation(in: web).x > 60 { back() }
    }

    /// Closes an open window first, then returns to the previous shop page, then leaves.
    func back() {
        guard phase == .ready else { return close() }
        Task {
            if await number(ShopWeb.closeDialog) == 1, !promotion { return }
            let steps = ReaderShopPolicy.backSteps(web.backForwardList.backList.map(\.url), root: shop.root)
            if !promotion, steps != 0, let item = web.backForwardList.item(at: steps) { web.go(to: item) } else { close() }
        }
    }

    func stop() {
        web.stopLoading()
        message?.answer(false)
        message = nil
    }

    private func number(_ script: String) async -> Int? {
        let value = try? await web.evaluateJavaScript(script)
        return (value as? NSNumber)?.intValue
    }

    private func isOurs(_ url: URL) -> Bool {
        let home = shop.root.host ?? ""
        return url.scheme == "https" && (url.host == home || url.host == "www." + home)
    }

    /// True when the page itself should load the address.
    private func allows(_ url: URL) -> Bool {
        switch ReaderShopPolicy.step(to: url, from: web.url, root: shop.root, promotion: promotion) {
        case .stay: return true
        case .refuse: break
        case .close: close()
        case .native(let route): native(route)
        case .outside(let url): UIApplication.shared.open(url)
        }
        return false
    }

    /// A session closed on the server is opened once more without asking the reader.
    private func renewOnce() -> Bool {
        shop.expireWebSession()
        guard !renewed, shop.isMember else { return false }
        renewed = true
        attempt += 1
        return true
    }

    private func keep(_ url: URL) {
        let root = shop.root.absoluteString
        guard url.absoluteString.hasPrefix(root) else { return }
        var next = String(url.absoluteString.dropFirst(root.count).prefix { $0 != "#" })
        // Payment results are never opened a second time.
        if next.hasPrefix("magaza/cuzdan/") || next.hasPrefix("magaza/premium/") { next = String(next.prefix { $0 != "?" }) }
        if next.hasPrefix("magaza/"), ReaderShopPolicy.safePage(next) == next { page = next }
    }
}

extension ShopBrowser: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let target = navigationAction.request.url else { return decisionHandler(.cancel) }
        guard let frame = navigationAction.targetFrame else {
            // A page asking for a new window opens in this one.
            if allows(target) { webView.load(navigationAction.request) }
            return decisionHandler(.cancel)
        }
        decisionHandler(!frame.isMainFrame || allows(target) ? .allow : .cancel)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        guard navigationResponse.isForMainFrame, let http = navigationResponse.response as? HTTPURLResponse,
              http.statusCode >= 400 else { return decisionHandler(.allow) }
        decisionHandler(.cancel)
        if http.statusCode == 401, renewOnce() { return }
        shop.expireWebSession()
        phase = .failed
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        guard !promotion, let url = webView.url else { return }
        keep(url)
        header = Self.header(for: url)
        phase = .ready
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        Task {
            if let url = webView.url, isOurs(url), shop.isMember, await number(ShopWeb.isMember) == 0, renewOnce() { return }
            if promotion { try? await Task.sleep(for: .milliseconds(900)) }
            if phase == .opening { phase = .ready }
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if ShopWeb.isFailure(error) { phase = .failed }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if ShopWeb.isFailure(error) { phase = .failed }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { phase = .failed }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        ask(message, asks: false) { _ in completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        ask(message, asks: true, answer: completionHandler)
    }

    /// WebKit requires exactly one answer for every window.
    private func ask(_ text: String, asks: Bool, answer: @escaping (Bool) -> Void) {
        message?.answer(false)
        var answered = false
        message = Message(text: text, asks: asks) { value in
            guard !answered else { return }
            answered = true
            answer(value)
        }
    }
}

private struct ShopWebContainer: UIViewRepresentable {
    let web: WKWebView
    func makeUIView(context: Context) -> WKWebView { web }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

/// The shop, wallet, Premium with Jeton and the earning page, inside the member's own session.
struct ReaderShopView: View {
    @StateObject private var browser: ShopBrowser
    private let shop: ReaderShopModel
    private let onClose: () -> Void
    private let onNative: (AppRoute) -> Void

    init(shop: ReaderShopModel, page: String, onClose: @escaping () -> Void, onNative: @escaping (AppRoute) -> Void) {
        self.shop = shop
        self.onClose = onClose
        self.onNative = onNative
        _browser = StateObject(wrappedValue: ShopBrowser(shop: shop, page: page))
    }

    var body: some View {
        VStack(spacing: 0) {
            bar
            ZStack {
                ShopWebContainer(web: browser.web)
                    .opacity(browser.phase == .ready ? 1 : 0.01)
                    .accessibilityHidden(browser.phase != .ready)
                if browser.phase != .ready { curtain }
            }
        }
        .background(browser.header.ignoresSafeArea())
        // The page moves itself above the keyboard.
        .ignoresSafeArea(.keyboard)
        .preferredColorScheme(.dark)
        .task(id: browser.attempt) { await browser.open() }
        .task { await browser.watchPromotion() }
        .onAppear {
            browser.onClose = onClose
            browser.onNative = onNative
        }
        .onDisappear {
            browser.stop()
            shop.shopClosed()
        }
        .alert(ShopL10n.text("title"), isPresented: Binding(get: { browser.message != nil },
                                                            set: { if !$0 { browser.message = nil } }),
               presenting: browser.message) { message in
            Button(ShopL10n.text("ok")) { message.answer(true) }
            if message.asks { Button(ShopL10n.text("cancel"), role: .cancel) { message.answer(false) } }
        } message: { Text($0.text) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reader.shop")
    }

    private var bar: some View {
        HStack(spacing: 4) {
            barButton("chevron.left", label: "back") { browser.back() }
            Text(ShopL10n.text("title")).font(Winter.title(16).bold()).lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            barButton("xmark", label: "close") { browser.close() }
        }
        .foregroundStyle(Winter.cream)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, 4)
    }

    private func barButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 17, weight: .semibold)).frame(width: 48, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ShopL10n.text(label))
        .accessibilityIdentifier("reader.shop." + label)
    }

    private var curtain: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 14) {
                    ShopPicture(url: shop.siteURL("magaza/jeton.webp"), side: 74).frame(width: 74, height: 74)
                    if browser.phase == .failed {
                        Text(ShopL10n.text("unreachable")).font(Winter.title(21).bold())
                            .accessibilityIdentifier("reader.shop.error")
                        Text(ShopL10n.text("unreachableBody")).font(.subheadline).opacity(0.82)
                        Button { browser.retry() } label: {
                            Text(ShopL10n.text("retry")).font(.subheadline.weight(.bold)).foregroundStyle(Winter.navy)
                                .padding(.horizontal, 24).frame(minHeight: 48).background(Winter.gold, in: Capsule())
                        }.accessibilityIdentifier("reader.shop.retry")
                        Button { browser.close() } label: {
                            Text(ShopL10n.text("back")).font(.subheadline.weight(.semibold)).frame(minWidth: 88, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                    } else {
                        ProgressView().tint(Winter.gold).controlSize(.large)
                        Text(ShopL10n.text("opening")).font(Winter.title(18))
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Winter.cream)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(26)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(LinearGradient(colors: browser.promotion ? [ShopStyle.promotion, ShopStyle.promotion] : [Color(hex: 0x2A1A50), ShopStyle.night],
                                   startPoint: .top, endPoint: .bottom))
    }
}

// MARK: - Wallet card

/// Wallet and shop entrances on the member's own profile.
struct ShopPocket: View {
    @Environment(ReaderShopModel.self) private var shop: ReaderShopModel?
    let open: (String) -> Void

    private struct Entry: Identifiable {
        let id: String
        let icon: String
        let page: String
    }

    private let entries = [Entry(id: "shop", icon: "storefront.fill", page: ReaderShopPolicy.front),
                           Entry(id: "collection", icon: "sparkles", page: "magaza/?koleksiyonum=1"),
                           Entry(id: "earn", icon: "gift.fill", page: "magaza/kazan/")]

    var body: some View {
        let wallet = shop?.wallet
        let gifts = wallet?.giftCoins ?? 0
        VStack(spacing: 12) {
            Button { open("magaza/cuzdan/") } label: {
                HStack(spacing: 12) {
                    ShopPicture(url: shop?.siteURL("magaza/jeton.webp"), side: 46).frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(wallet?.coins.map { ShopL10n.text("coins", ShopL10n.coins($0)) } ?? ShopL10n.text("walletEmpty"))
                            .font(Winter.title(22).bold()).foregroundStyle(Winter.gold)
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .accessibilityIdentifier("shop.balance")
                        Text(gifts > 0 ? ShopL10n.text("giftCoins", ShopL10n.coins(gifts)) : ShopL10n.text("walletHint"))
                            .font(Winter.sans(12)).foregroundStyle(Winter.cream.opacity(0.84))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right").foregroundStyle(Winter.gold).accessibilityHidden(true)
                }.contentShape(Rectangle())
            }.accessibilityIdentifier("shop.wallet").accessibilityHint(ShopL10n.text("wallet"))
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 7) { buttons(single: true) }
                VStack(spacing: 7) { buttons(single: false) }
            }
        }
        .buttonStyle(.plain)
        .padding(14)
        .background(ShopStyle.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Winter.gold.opacity(0.55)) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("shop.pocket")
    }

    private func buttons(single: Bool) -> some View {
        ForEach(entries) { entry in
            Button { open(entry.page) } label: {
                HStack(spacing: 5) {
                    Image(systemName: entry.icon).font(.system(size: 14)).foregroundStyle(Winter.gold).accessibilityHidden(true)
                    Text(ShopL10n.text(entry.id)).font(Winter.sans(12, bold: true)).foregroundStyle(Winter.cream)
                        .lineLimit(single ? 1 : nil).fixedSize(horizontal: single, vertical: true)
                }
                .padding(.horizontal, 7).padding(.vertical, 9)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(.white.opacity(0.16)) }
                .contentShape(Rectangle())
            }.accessibilityIdentifier("shop.entry." + entry.id)
        }
    }
}

// MARK: - Showcase

/// Keeps the shelf ready while its screen is open, so scrolling away and back never loads it again.
@MainActor
final class ReaderShelf: NSObject, ObservableObject, WKNavigationDelegate {
    struct Visit: Equatable {
        let userID: String
        let member: Bool
        let looks: [ReaderLook]
    }

    @Published private(set) var web: WKWebView?
    @Published private(set) var height: CGFloat = 0
    @Published private(set) var gone = true
    var onShop: (String) -> Void = { _ in }
    var onNative: (AppRoute) -> Void = { _ in }
    private var shop: ReaderShopModel?
    private var data: WKWebsiteDataStore?
    private var loaded: Visit?
    private var shown = false

    private static let script = """
    (function(){var d=document,e=d.documentElement;if(!e||!d.body)return -1;
    if(!d.getElementById('ekVitrinStil')){var s=d.createElement('style');s.id='ekVitrinStil';s.textContent=
    'html,body{background:transparent!important;min-height:0!important;padding:0!important;margin:0!important;overflow:visible!important}'+
    'body:not(.ekKalsin){visibility:hidden!important}'+
    '.ekKalsin>:not(.ekKalsin):not(.okurShelf):not(dialog){display:none!important}'+
    '.ekKalsin:not(body){margin:0!important;padding:0!important;border:0!important;box-shadow:none!important;background:none!important;display:block!important;max-width:none!important;min-height:0!important;width:auto!important;transform:none!important}'+
    '#XF .folio .outfitList{max-height:none!important;overflow:visible!important}.ekKalsin::before,.ekKalsin::after{display:none!important}.okurShelf{margin:0!important;border-radius:20px!important;overflow:hidden!important}';e.appendChild(s);
    d.addEventListener('click',function(x){var t=x.target;if(!t||!t.closest||!t.closest('.okurShelf'))return;
    var a=t.closest('a[href*="urun="]'),b=t.closest('.okurCollection,.inventoryJump,.storyEdit');if(!a&&!b)return;
    x.preventDefault();x.stopImmediatePropagation();location.href=a?a.href:'/magaza/?koleksiyonum=1'},true)}
    var v=d.querySelector('.okurShelf');if(!v)return d.readyState==='complete'?0:-1;
    for(var p=v.parentElement;p&&p!==e;p=p.parentElement)p.classList.add('ekKalsin');
    return Math.ceil(v.getBoundingClientRect().height)})()
    """

    /// Runs while the shelf is on screen. Returning to an unchanged shelf only measures it again.
    func follow(_ visit: Visit, shop: ReaderShopModel) async {
        guard !visit.looks.isEmpty else { return close() }
        do {
            if loaded != visit || web == nil || data !== shop.webData {
                if data !== shop.webData { close() }
                let request = try await shop.webRequest(page: "members/\(visit.userID)/")
                try Task.checkCancellation()
                self.shop = shop
                data = shop.webData
                let view = web ?? makeWeb(shop)
                web = view
                shown = false
                gone = false
                loaded = visit
                view.load(request)
            }
            guard let web else { return }
            var quiet = 0
            while !gone {
                try await Task.sleep(for: .milliseconds(height == 0 ? 350 : 700))
                var result = -1
                if shown {
                    let value = try await web.evaluateJavaScript(Self.script)
                    result = (value as? NSNumber)?.intValue ?? -1
                }
                if result > 40 {
                    if CGFloat(result) != height { height = CGFloat(result) }
                } else if height == 0 {
                    // Half a minute without an answer, or a finished page without a shelf, leaves the place empty.
                    quiet += result == 0 ? 4 : 1
                    if quiet > 90 { gone = true }
                }
            }
        } catch {
            // A profile without a reachable shelf simply shows none; the next visit tries again.
            if !Task.isCancelled, height == 0 { close() }
        }
    }

    private func makeWeb(_ shop: ReaderShopModel) -> WKWebView {
        let view = ShopWeb.make(data: shop.webData, scripts: [ShopWeb.pageStyle])
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.navigationDelegate = self
        return view
    }

    private func close() {
        web?.stopLoading()
        web?.navigationDelegate = nil
        web = nil
        loaded = nil
        height = 0
        gone = true
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.targetFrame?.isMainFrame == false { return decisionHandler(.allow) }
        // The first page and its redirects load here; every later step belongs to the app.
        guard shown, let target = navigationAction.request.url, let root = shop?.root else { return decisionHandler(.allow) }
        decisionHandler(.cancel)
        switch ReaderShopPolicy.step(to: target, from: webView.url, root: root) {
        case .native(let route): onNative(route)
        case .stay where target.absoluteString.hasPrefix(root.absoluteString + ReaderShopPolicy.front):
            onShop(String(target.absoluteString.dropFirst(root.absoluteString.count)))
        default: break
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        guard navigationResponse.isForMainFrame, let http = navigationResponse.response as? HTTPURLResponse,
              http.statusCode >= 400 else { return decisionHandler(.allow) }
        decisionHandler(.cancel)
        shop?.expireWebSession()
        close()
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) { shown = true }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if ShopWeb.isFailure(error) { close() }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { close() }
}

/// The reader's shelf, companion, badges and seal, drawn by the website itself so motion and artwork stay identical.
struct ReaderShowcase: View {
    @Environment(ReaderShopModel.self) private var shop: ReaderShopModel?
    @ObservedObject var shelf: ReaderShelf
    let userID: String
    let onShop: (String) -> Void
    let onNative: (AppRoute) -> Void

    var body: some View {
        let visit = ReaderShelf.Visit(userID: userID, member: shop?.isMember ?? false, looks: shop?.looks(of: userID) ?? [])
        ZStack(alignment: .top) {
            // Keeps the row alive, so a shelf that arrives later still appears.
            Color.clear.frame(height: 1)
            if let web = shelf.web, !shelf.gone {
                ShopWebContainer(web: web)
                    .frame(height: max(shelf.height, 120))
                    .opacity(shelf.height > 0 ? 1 : 0.01)
                if shelf.height == 0 {
                    HStack(spacing: 10) {
                        ProgressView().tint(Winter.gold)
                        Text(ShopL10n.text("showcaseLoading")).font(.subheadline).foregroundStyle(Winter.cream)
                    }
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .background(Color(hex: 0x0B2A38), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reader.showcase")
        .followsReaderLooks(userID)
        .onAppear {
            shelf.onShop = onShop
            shelf.onNative = onNative
        }
        .task(id: visit) {
            guard let shop else { return }
            await shelf.follow(visit, shop: shop)
        }
    }
}

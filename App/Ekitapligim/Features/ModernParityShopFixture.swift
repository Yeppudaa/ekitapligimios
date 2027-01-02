#if DEBUG
import UIKit

/// Offline shop, wallet and reward answers for UI tests. Nothing here reaches the website.
enum ModernParityShopFixture {
    private static let lock = NSLock()
    private static var coins = 120
    private static var gifts = 20
    private static var taken = false
    private static var vote = 0

    static var enabled: Bool {
        let process = ProcessInfo.processInfo
        return process.arguments.contains("-modern-parity-ui-fixture") && process.environment["MODERN_PARITY_SHOP"] == "1"
    }

    static func response(for request: URLRequest) -> (mime: String, data: Data)? {
        guard enabled, let url = request.url else { return nil }
        lock.lock()
        defer { lock.unlock() }
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func asks(_ name: String) -> Bool { query.contains { $0.name == name } }
        let path = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path == "magaza/jeton.webp" { return ("image/png", coin) }
        if path.hasPrefix("magaza/"), path.hasSuffix(".webp") { return ("image/png", panorama) }
        if path.hasPrefix("mobil-magaza/halka/") { return ("image/png", ring) }
        if path == "magaza/looks.php" {
            return json(["900001": own, "900002": [["id": 15, "title": "Renk geçişi"], ["id": 31, "title": "Çerçeve"]]])
        }
        if path.hasSuffix("/comments"), request.httpMethod == "POST" {
            vote = 4
            return json(["success": true])
        }
        guard path == "mobil-magaza" else { return nil }
        if asks("puan") {
            return json(["puan": vote, "ortalama": vote == 0 ? 4.5 : 4.3, "sayi": vote == 0 ? 2 : 3, "puanOdulu": vote == 0 ? 2 : 0,
                         "yorumOdulu": 10, "yorumBoyu": 50, "yazarlar": [String: Any]()])
        }
        if asks("al") {
            let first = !taken
            if first { coins += 3; gifts += 3; taken = true }
            return json(["claimed": first, "amount": 3, "streak": 2, "balance": coins, "hediye": gifts])
        }
        if asks("nabiz") { return json(["last": 1, "news": [Any](), "balance": coins, "hediye": gifts]) }
        return json(["owner": "900001", "jeton": coins, "hediye": gifts, "urun": 3, "pins": [910005], "vitrin": true,
                     "cerceveler": ["30": "mobil-magaza/halka/30.webp", "31": "mobil-magaza/halka/31.webp"],
                     "gunluk": ["gun": 2, "alindi": taken, "korundu": false, "miktar": 3], "gorunum": own])
    }

    private static let own: [[String: Any]] = [["id": 30, "title": "Çerçeve"], ["id": 16, "title": "Altın isim"],
                                               ["id": 219, "title": "Panorama", "scene": "deneme"]]

    private static func json(_ value: [String: Any]) -> (mime: String, data: Data)? {
        (try? JSONSerialization.data(withJSONObject: value)).map { ("application/json", $0) }
    }

    private static func picture(_ size: CGSize, _ draw: @escaping (CGContext) -> Void) -> Data {
        UIGraphicsImageRenderer(size: size).pngData { draw($0.cgContext) }
    }

    private static let coin = picture(CGSize(width: 120, height: 120)) {
        $0.setFillColor(UIColor.systemYellow.cgColor)
        $0.fillEllipse(in: CGRect(x: 4, y: 4, width: 112, height: 112))
    }

    private static let ring = picture(CGSize(width: 240, height: 240)) {
        $0.setStrokeColor(UIColor.systemPurple.cgColor)
        $0.setLineWidth(18)
        $0.strokeEllipse(in: CGRect(x: 12, y: 12, width: 216, height: 216))
    }

    private static let panorama = picture(CGSize(width: 600, height: 240)) {
        $0.setFillColor(UIColor.systemIndigo.cgColor)
        $0.fill(CGRect(x: 0, y: 0, width: 600, height: 240))
        $0.setFillColor(UIColor.systemTeal.cgColor)
        $0.fillEllipse(in: CGRect(x: 380, y: 50, width: 140, height: 140))
    }
}
#endif

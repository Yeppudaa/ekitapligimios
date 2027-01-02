import ImageIO
import SwiftUI

/// Decodes shop pictures away from the main thread. Moving pictures are read frame by frame, so a long film stays small in memory.
actor ShopPictureStore {
    static let shared = ShopPictureStore()

    final class Source: @unchecked Sendable {
        fileprivate let image: CGImageSource
        let count: Int
        fileprivate init(_ image: CGImageSource) {
            self.image = image
            count = CGImageSourceGetCount(image)
        }
    }

    private let known = NSCache<NSURL, Source>()
    private var loading: [URL: Task<Source, Error>] = [:]

    init() { known.countLimit = 90 }

    func source(_ url: URL) async throws -> Source {
        if let source = known.object(forKey: url as NSURL) { return source }
        if let task = loading[url] { return try await task.value }
        let task = Task<Source, Error> {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let image = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(image) > 0 else {
                throw URLError(.cannotDecodeContentData)
            }
            return Source(image)
        }
        loading[url] = task
        defer { loading[url] = nil }
        let source = try await task.value
        known.setObject(source, forKey: url as NSURL)
        return source
    }

    func frame(_ source: Source, _ index: Int, pixels: Int) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source.image, index, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(16, pixels)
        ] as CFDictionary)
    }

    /// Seconds a frame stays on screen. Like browsers, missing or tiny values become a tenth of a second.
    func delay(_ source: Source, _ index: Int) -> Double {
        let all = CGImageSourceCopyPropertiesAtIndex(source.image, index, nil) as? [CFString: Any] ?? [:]
        let groups: [(CFString, CFString, CFString)] = [
            (kCGImagePropertyWebPDictionary, kCGImagePropertyWebPUnclampedDelayTime, kCGImagePropertyWebPDelayTime),
            (kCGImagePropertyGIFDictionary, kCGImagePropertyGIFUnclampedDelayTime, kCGImagePropertyGIFDelayTime),
            (kCGImagePropertyPNGDictionary, kCGImagePropertyAPNGUnclampedDelayTime, kCGImagePropertyAPNGDelayTime)
        ]
        for (group, exact, rounded) in groups {
            guard let values = all[group] as? [CFString: Any] else { continue }
            let seconds = (values[exact] as? NSNumber ?? values[rounded] as? NSNumber)?.doubleValue ?? 0
            return seconds < 0.011 ? 0.1 : seconds
        }
        return 0.1
    }
}

/// A picture from the shop. Animated WebP, GIF and PNG files start moving by themselves.
struct ShopPicture: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.displayScale) private var displayScale
    let url: URL?
    /// The longest side on screen in points.
    let side: CGFloat
    var fills = false
    var focus = UnitPoint.center
    @State private var image: CGImage?

    private struct Key: Equatable {
        let url: URL?
        let moves: Bool
        let pixels: Int
    }

    private var key: Key {
        Key(url: url, moves: !reduceMotion && scenePhase != .background, pixels: Int(side * displayScale))
    }

    var body: some View {
        GeometryReader { proxy in
            if let image {
                let picture = CGSize(width: max(1, image.width), height: max(1, image.height))
                let across = proxy.size.width / picture.width
                let down = proxy.size.height / picture.height
                let scale = fills ? max(across, down) : min(across, down)
                let size = CGSize(width: picture.width * scale, height: picture.height * scale)
                Image(decorative: image, scale: 1).resizable()
                    .frame(width: size.width, height: size.height)
                    .offset(x: (proxy.size.width - size.width) * focus.x, y: (proxy.size.height - size.height) * focus.y)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: key) { await play(key) }
    }

    private func play(_ key: Key) async {
        guard let url = key.url, key.pixels > 0 else { image = nil; return }
        let store = ShopPictureStore.shared
        var source: ShopPictureStore.Source?
        for attempt in 0..<3 where source == nil && !Task.isCancelled {
            if attempt > 0 { try? await Task.sleep(for: .seconds(4)) }
            source = try? await store.source(url)
        }
        guard !Task.isCancelled else { return }
        guard let source, let first = await store.frame(source, 0, pixels: key.pixels) else { image = nil; return }
        guard !Task.isCancelled else { return }
        image = first
        guard source.count > 1, key.moves else { return }
        var index = 0
        while !Task.isCancelled {
            let wait = await store.delay(source, index)
            index = (index + 1) % source.count
            let clock = ContinuousClock.now
            let next = await store.frame(source, index, pixels: key.pixels)
            do { try await Task.sleep(until: clock + .seconds(wait), clock: .continuous) } catch { return }
            if let next { image = next }
        }
    }
}

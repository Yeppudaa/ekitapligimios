import SwiftUI
import EkitapligimCore

/// A separate draw pass keeps the display clock out of the surrounding list and image loaders.
struct WinterSnow: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    // Snow starts on every page, matching Android; the button still stops it.
    @State private var running = true
    // Start visible: if the first geometry callback is late, snow must not stay off.
    @State private var visible = true
    // A page pushed on top keeps this view alive but hidden.
    @State private var onScreen = false
    var home = false
    var paused = false
    var externalRunning: Bool? = nil
    var centeredControl = false

    func body(content: Content) -> some View {
        content
            .background {
                if (externalRunning ?? running) && visible && onScreen && !paused && scenePhase == .active {
                    TimelineView(.animation(minimumInterval: 1.0 / 30)) { frame in
                        Canvas { context, size in
                            let time = frame.date.timeIntervalSinceReferenceDate
                            Self.draw(in: &context, size: size, time: time, distant: true)
                            Self.draw(in: &context, size: size, time: time, distant: false)
                        }
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .onGeometryChange(for: Bool.self) { proxy in
                guard let viewport = proxy.bounds(of: .scrollView) else { return true }
                return viewport.intersects(CGRect(origin: .zero, size: proxy.size))
            } action: { visible = $0 }
            .onAppear { onScreen = true }
            .onDisappear { onScreen = false }
            .overlay(alignment: home ? .bottomTrailing : .topTrailing) {
                if externalRunning == nil {
                Button { running.toggle() } label: {
                    Image(systemName: "snowflake")
                        .font(.system(size: 20, weight: .medium))
                        .overlay {
                            if !running {
                                Capsule().frame(width: 2, height: 26).rotationEffect(.degrees(45))
                            }
                        }
                        .foregroundStyle(running ? .white : Winter.gold)
                        .frame(width: 38, height: 38)
                        .background(Winter.navy.opacity(0.94), in: Circle())
                        .overlay { Circle().strokeBorder(.white.opacity(0.45)) }
                        .frame(width: 48, height: 48).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("winter.snow")
                .accessibilityLabel(WinterL10n.text(running ? "pause" : "play"))
                .padding(home ? 7 : 3)
                .padding(.trailing, home && !centeredControl ? 64 : 0)
                }
            }
    }

    private struct Flake {
        let x = CGFloat.random(in: 0...1)
        let y = CGFloat.random(in: 0...1)
        let radius = CGFloat.random(in: 0.6...1.85)
        let opacity = Double.random(in: 0.32...0.87)
    }

    private static let flakes = (0..<360).map { _ in Flake() }

    private static func draw(in context: inout GraphicsContext, size: CGSize, time: TimeInterval, distant: Bool) {
        let count = min(180, max(12, Int(size.width * size.height / 2600)))
        let phase = CGFloat((time / (distant ? 10.5 : 5.8)).truncatingRemainder(dividingBy: 1))
        for i in 0..<count {
            let flake = flakes[i + (distant ? 180 : 0)]
            let y = (flake.y + phase).truncatingRemainder(dividingBy: 1)
            let x = flake.x * size.width + sin((y + flake.x) * 2 * .pi) * 10
            let radius = flake.radius * (distant ? 0.63 : 1)
            let rect = CGRect(x: x - radius, y: y * size.height - radius, width: 2 * radius, height: 2 * radius)
            context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(flake.opacity * (distant ? 0.67 : 1))))
        }
    }
}

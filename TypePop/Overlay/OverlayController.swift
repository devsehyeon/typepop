import AppKit
import QuartzCore

/// 화면마다 하나씩 띄우는 투명한 창. 클릭은 그대로 아래 앱으로 지나간다.
final class OverlayPanel: NSPanel {
    init(screen: NSScreen) {
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        // 손쉬운 사용 도구용 높은 층: 메뉴 막대, 독, 전체 화면 앱 위에도 보인다.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.assistiveTechHighWindow)))
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        animationBehavior = .none
        setFrame(screen.frame, display: false)

        let view = NSView(frame: CGRect(origin: .zero, size: screen.frame.size))
        view.wantsLayer = true
        view.layer = CALayer()
        view.layer?.masksToBounds = false
        contentView = view
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    var host: CALayer { contentView!.layer! }
}

@MainActor
final class OverlayController {
    private var panels: [(screen: NSScreen, panel: OverlayPanel)] = []
    private var observer: NSObjectProtocol?

    init() {
        rebuild()
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.rebuild() }
        }
    }

    func rebuild() {
        panels.forEach { $0.panel.orderOut(nil) }
        panels = NSScreen.screens.map { screen in
            let panel = OverlayPanel(screen: screen)
            panel.orderFrontRegardless()
            return (screen, panel)
        }
    }

    /// 전역 좌표를 품은 화면의 효과 레이어와, 그 레이어 안의 좌표를 돌려준다.
    func locate(_ point: CGPoint) -> (CALayer, CGPoint)? {
        guard let entry = entry(for: point) else { return nil }
        let frame = entry.screen.frame
        return (entry.panel.host, CGPoint(x: point.x - frame.minX, y: point.y - frame.minY))
    }

    func localPoint(_ point: CGPoint) -> CGPoint {
        guard let entry = entry(for: point) else { return point }
        return CGPoint(x: point.x - entry.screen.frame.minX, y: point.y - entry.screen.frame.minY)
    }

    /// 데모 녹화용: 효과가 없을 때도 창이 늘 그려지게 해서, 첫 효과가 뜰 때 녹화 화면이 잠깐 검게 끊기지 않게 한다.
    /// (눈에 보이지 않을 만큼 옅은 배경을 깐다.)
    func keepComposited() {
        panels.forEach { $0.panel.host.backgroundColor = CGColor(gray: 1, alpha: 0.004) }
    }

    func clearEffects() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        panels.forEach { $0.panel.host.sublayers?.forEach { $0.removeFromSuperlayer() } }
        CATransaction.commit()
    }

    private func entry(for point: CGPoint) -> (screen: NSScreen, panel: OverlayPanel)? {
        if let hit = panels.first(where: { $0.screen.frame.insetBy(dx: -1, dy: -1).contains(point) }) {
            return hit
        }
        // 화면 사이 틈에 걸리면 가장 가까운 화면으로.
        return panels.min { a, b in
            distance(point, a.screen.frame) < distance(point, b.screen.frame)
        }
    }

    private func distance(_ p: CGPoint, _ r: CGRect) -> CGFloat {
        let dx = max(r.minX - p.x, 0, p.x - r.maxX)
        let dy = max(r.minY - p.y, 0, p.y - r.maxY)
        return hypot(dx, dy)
    }
}

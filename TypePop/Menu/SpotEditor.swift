import AppKit
import SwiftUI

/// 위치 '직접'에서 글자가 터질 자리를 끌어다 놓는 작은 창.
/// 과녁의 한가운데가 글자의 한가운데가 된다. 놓을 때마다 그 자리에서 "팡"이 한 번 터진다.
@MainActor
final class SpotEditor {
    static let shared = SpotEditor()

    private var panel: SpotPanel?
    private var moveObserver: NSObjectProtocol?
    private var settle: DispatchWorkItem?
    private weak var model: AppModel?

    /// 창 안에서 과녁 한가운데의 위치 (창 왼쪽 아래 기준).
    static let size = CGSize(width: 210, height: 156)
    static let target = CGPoint(x: 105, y: 156 - 14 - 40)

    var isOpen: Bool { panel != nil }

    /// 마우스가 있는 화면에 지금 '직접' 자리를 보여 준다.
    func open(model: AppModel) {
        self.model = model
        if let panel {
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
            return
        }
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens[0]
        let center = model.customSpotCenter(in: screen.visibleFrame)

        let panel = SpotPanel(
            contentRect: CGRect(origin: Self.origin(forTarget: center), size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        // 효과 창(맨 위)보다 아래에 둬서, 미리 터지는 글자가 이 창 위로 보이게 한다.
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = true
        panel.onCancel = { [weak self] in self?.close() }
        let host = NSHostingView(rootView: SpotEditorView(onDone: { [weak self] in self?.close() }))
        host.frame = CGRect(origin: .zero, size: Self.size)
        panel.contentView = host

        moveObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.panelMoved() }
        }
        self.panel = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        schedulePreview(after: 0.25)
    }

    func close() {
        settle?.cancel()
        if let moveObserver { NotificationCenter.default.removeObserver(moveObserver) }
        moveObserver = nil
        panel?.orderOut(nil)
        panel = nil
    }

    /// 쇼케이스 스크린샷용
    var window: NSWindow? { panel }

    private static func origin(forTarget center: CGPoint) -> CGPoint {
        CGPoint(x: center.x - target.x, y: center.y - target.y)
    }

    private var targetCenter: CGPoint? {
        guard let frame = panel?.frame else { return nil }
        return CGPoint(x: frame.minX + Self.target.x, y: frame.minY + Self.target.y)
    }

    private func panelMoved() {
        guard let center = targetCenter else { return }
        model?.setCustomSpot(center: center)
        schedulePreview(after: 0.3)
    }

    private func schedulePreview(after delay: TimeInterval) {
        settle?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let center = self.targetCenter else { return }
            self.model?.engine.previewInPlace(center: center)
        }
        settle = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }
}

final class SpotPanel: NSPanel {
    var onCancel: () -> Void = {}
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onCancel() }
}

private struct SpotEditorView: View {
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    .background(Circle().fill(Color.accentColor.opacity(0.08)))
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 80, height: 80)
            .overlay(WindowDragArea())
            .padding(.top, 14)
            Text("Drag me to where letters should pop")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Button("Done", action: onDone)
                .keyboardShortcut(.defaultAction)
                .controlSize(.small)
        }
        .frame(width: SpotEditor.size.width, height: SpotEditor.size.height, alignment: .top)
        .background(WindowDragArea())
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.regularMaterial)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.1))
        )
    }
}

/// 이 영역을 누르고 끌면 창이 따라 움직인다.
private struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}

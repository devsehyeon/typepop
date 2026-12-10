import AppKit
import SwiftUI

/// 설정 창의 탭
enum SettingsTab: String, CaseIterable, Identifiable {
    case general, look, effects, position, apps, stats, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "일반"
        case .look: return "모양"
        case .effects: return "효과"
        case .position: return "위치"
        case .apps: return "앱"
        case .stats: return "기록"
        case .about: return "정보"
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .look: return "paintpalette"
        case .effects: return "sparkles"
        case .position: return "scope"
        case .apps: return "square.grid.2x2"
        case .stats: return "chart.bar.xaxis"
        case .about: return "info.circle"
        }
    }
}

/// 일반적인 맥 앱처럼 도구 막대에 탭이 있는 설정 창. 메뉴의 "설정…"이나 ⌘,로 연다.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()

    private var window: SettingsWindow?
    private var tabs: NSTabViewController?

    var frame: CGRect? { window?.isVisible == true ? window?.frame : nil }
    var settingsWindow: NSWindow? { window }

    func show(_ tab: SettingsTab? = nil) {
        if window == nil { build() }
        if let tab, let index = SettingsTab.allCases.firstIndex(of: tab) {
            tabs?.selectedTabViewItemIndex = index
        }
        // 메뉴 막대 앱이라 직접 앞으로 가져와야 다른 앱 창 뒤에 숨지 않는다.
        NSApp.activate(ignoringOtherApps: true)
        if window?.isVisible != true { window?.center() }
        window?.makeKeyAndOrderFront(nil)
    }

    private func build() {
        let model = AppModel.shared
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        tabs.transitionOptions = [.crossfade, .allowUserInteraction]
        tabs.canPropagateSelectedChildViewControllerTitle = true
        for tab in SettingsTab.allCases {
            let host = NSHostingController(rootView: SettingsPage(tab: tab, model: model))
            host.sizingOptions = [.preferredContentSize]
            host.title = tab.title
            let item = NSTabViewItem(viewController: host)
            item.label = tab.title
            item.image = NSImage(systemSymbolName: tab.symbol, accessibilityDescription: tab.title)
            tabs.addTabViewItem(item)
        }
        let window = SettingsWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.setFrameAutosaveName("TypePopSettings")
        self.tabs = tabs
        self.window = window
    }
}

/// ⌘W로 닫히게 한다 (메뉴 막대 앱이라 앱 메뉴가 없다).
final class SettingsWindow: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.charactersIgnoringModifiers == "w" {
            performClose(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

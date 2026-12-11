import AppKit
import Combine
import SwiftUI

// 시스템 설정처럼 생긴 설정 창: 왼쪽은 검색과 색 아이콘이 있는 하얀 사이드바, 오른쪽은 페이지.
// 창 크기는 정해져 있고 페이지가 길면 그 안에서 스크롤한다(화면보다 길어져 잘리지 않게).
// 창·분할·도구 막대는 AppKit(SettingsWindowController), 사이드바와 페이지는 SwiftUI.

/// 설정 창의 페이지. 사이드바에 묶음별로 나온다.
enum SettingsTab: String, CaseIterable, Identifiable {
    case general, look, effects, position, apps, stats, about

    var id: String { rawValue }

    /// 사이드바의 묶음. 묶음 사이에는 조금 띄운다.
    static let groups: [[SettingsTab]] = [[.general], [.look, .effects, .position], [.apps, .stats], [.about]]

    var title: String {
        switch self {
        case .general: return String(localized: "General")
        case .look: return String(localized: "Appearance")
        case .effects: return String(localized: "Effects")
        case .position: return String(localized: "Position")
        case .apps: return String(localized: "Apps")
        case .stats: return String(localized: "History")
        case .about: return String(localized: "About")
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape.fill"
        case .look: return "paintpalette.fill"
        case .effects: return "sparkles"
        case .position: return "scope"
        case .apps: return "square.grid.2x2.fill"
        case .stats: return "chart.bar.fill"
        case .about: return "info.circle.fill"
        }
    }

    /// 아이콘 타일의 색 (위 → 아래)
    var tile: [Color] {
        switch self {
        case .general: return [Color(white: 0.64), Color(white: 0.47)]
        case .look: return [Color(red: 1.00, green: 0.45, blue: 0.55), Color(red: 0.90, green: 0.22, blue: 0.40)]
        case .effects: return [Color(red: 0.70, green: 0.46, blue: 0.99), Color(red: 0.43, green: 0.27, blue: 0.87)]
        case .position: return [Color(red: 0.38, green: 0.63, blue: 1.00), Color(red: 0.15, green: 0.41, blue: 0.94)]
        case .apps: return [Color(red: 0.36, green: 0.82, blue: 0.47), Color(red: 0.16, green: 0.64, blue: 0.30)]
        case .stats: return [Color(red: 1.00, green: 0.69, blue: 0.25), Color(red: 0.97, green: 0.47, blue: 0.11)]
        case .about: return [Color(red: 0.55, green: 0.60, blue: 0.68), Color(red: 0.36, green: 0.41, blue: 0.50)]
        }
    }

    /// 사이드바 검색이 제목 말고도 찾아 주는 말
    var keywords: [String] {
        switch self {
        case .general: return ["켜기", "끄기", "로그인", "메뉴 막대", "숫자", "권한", "입력 모니터링", "손쉬운 사용",
                                "on", "off", "login", "menu bar", "count", "permissions", "Input Monitoring", "Accessibility"]
        case .look: return ["스타일", "스티커", "네온", "픽셀", "터미널", "글래스", "골드", "글꼴", "색", "무지개", "받침", "배경", "크기",
                             "style", "sticker", "neon", "pixel", "terminal", "glass", "gold", "font", "color", "rainbow", "backing", "background", "size"]
        case .effects: return ["효과", "단계", "조각", "거리", "시간", "높이", "Enter", "지우기", "스페이스", "콤보", "빠르게",
                                "effect", "level", "particles", "spread", "time", "height", "delete", "backspace", "space", "combo", "heat"]
        case .position: return ["자리", "커서", "화면", "모니터", "아래", "오른쪽", "직접",
                                 "spot", "cursor", "caret", "screen", "display", "bottom", "right", "custom"]
        case .apps: return ["앱", "끄기", "발표", "화면 공유", "제외", "app", "off", "presentation", "screen sharing", "exclude"]
        case .stats: return ["기록", "키 수", "통계", "보관", "지우기", "차트", "history", "keys", "stats", "keep", "clear", "chart"]
        case .about: return ["버전", "업데이트", "개인정보", "GitHub", "소스", "안내", "version", "update", "privacy", "source", "welcome"]
        }
    }

    func matches(_ query: String) -> Bool {
        let search = query.trimmingCharacters(in: .whitespaces)
        guard !search.isEmpty else { return true }
        return ([title] + keywords).contains { $0.localizedCaseInsensitiveContains(search) }
    }
}

/// 설정 창이 보여 주는 페이지. 브라우저처럼 뒤로·앞으로 갈 수 있다.
@MainActor
final class SettingsNavigator: ObservableObject {
    static let shared = SettingsNavigator()

    @Published private(set) var tab: SettingsTab = .general
    private var back: [SettingsTab] = []
    private var forward: [SettingsTab] = []

    var canGoBack: Bool { !back.isEmpty }
    var canGoForward: Bool { !forward.isEmpty }

    func go(_ next: SettingsTab) {
        guard next != tab else { return }
        back.append(tab)
        forward.removeAll()
        tab = next
    }

    func goBack() {
        guard let previous = back.popLast() else { return }
        forward.append(tab)
        tab = previous
    }

    func goForward() {
        guard let next = forward.popLast() else { return }
        back.append(tab)
        tab = next
    }
}

enum SettingsLook {
    static let windowSize = NSSize(width: 800, height: 620)
    static let minimumSize = NSSize(width: 760, height: 460)
    static let sidebarWidth: CGFloat = 215

    static let sidebar = adaptive(0xFFFFFF, 0x262628)
    static let page = adaptive(0xF9F9F9, 0x1E1E1F)
    static let selection = adaptive(0xEDEDEE, 0x3A3A3D)
    static let search = adaptive(0xF0F0F1, 0x333336)

    private static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let value = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat((value >> 16) & 255) / 255, green: CGFloat((value >> 8) & 255) / 255,
                           blue: CGFloat(value & 255) / 255, alpha: 1)
        })
    }
}

/// 메뉴의 "설정…"이나 ⌘,로 여는 설정 창.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate, NSToolbarDelegate {
    static let shared = SettingsWindowController()

    private var window: SettingsWindow?
    private var arrows: NSToolbarItemGroup?
    private var subscription: AnyCancellable?
    private let navigator = SettingsNavigator.shared

    private static let arrowsItem = NSToolbarItem.Identifier("settings.arrows")

    /// 페이지 영역(사이드바를 뺀 곳)의 화면 좌표. 설정을 바꿀 때 미리 터뜨리는 자리를 정하는 데 쓴다.
    var frame: CGRect? {
        guard let window, window.isVisible else { return nil }
        var page = window.frame
        page.origin.x += SettingsLook.sidebarWidth
        page.size.width -= SettingsLook.sidebarWidth
        return page
    }

    var settingsWindow: NSWindow? { window }

    func show(_ tab: SettingsTab? = nil) {
        if window == nil { build() }
        if let tab { navigator.go(tab) }
        // 메뉴 막대 앱이라 직접 앞으로 가져와야 다른 앱 창 뒤에 숨지 않는다.
        NSApp.activate(ignoringOtherApps: true)
        let opening = window?.isVisible != true
        if opening { fitOnScreen() }
        window?.makeKeyAndOrderFront(nil)
        if opening {
            // 열자마자 검색칸에 커서가 들어가면 치는 글자가 그리로 들어가니, 처음엔 아무것도 고르지 않는다.
            DispatchQueue.main.async { [weak self] in self?.window?.makeFirstResponder(nil) }
        }
    }

    private func build() {
        let model = AppModel.shared
        let split = NSSplitViewController()
        split.splitView = SeamlessSplitView()
        split.splitView.isVertical = true

        let sidebar = NSSplitViewItem(sidebarWithViewController: Self.host(SettingsSidebar(model: model, navigator: navigator)))
        sidebar.canCollapse = false
        sidebar.minimumThickness = SettingsLook.sidebarWidth
        sidebar.maximumThickness = SettingsLook.sidebarWidth
        sidebar.titlebarSeparatorStyle = .none
        let page = NSSplitViewItem(viewController: Self.host(SettingsDetail(model: model, navigator: navigator)))
        page.titlebarSeparatorStyle = .none
        split.addSplitViewItem(sidebar)
        split.addSplitViewItem(page)

        let window = SettingsWindow(contentViewController: split)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.toolbarStyle = .unified
        let toolbar = NSToolbar(identifier: "settings")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        window.toolbar = toolbar
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.setContentSize(SettingsLook.windowSize)
        window.contentMinSize = SettingsLook.minimumSize
        window.center()
        window.setFrameAutosaveName("TypePopSettingsWindow")
        self.window = window

        subscription = navigator.$tab.sink { [weak self] tab in
            MainActor.assumeIsolated { self?.showTitle(tab) }
        }
    }

    private static func host<Content: View>(_ view: Content) -> NSViewController {
        let controller = NSHostingController(rootView: view)
        controller.sizingOptions = []
        return controller
    }

    /// 저장해 둔 크기가 지금 화면보다 크면 화면 안에 들어오게 줄인다.
    private func fitOnScreen() {
        guard let window, let visible = (window.screen ?? NSScreen.main)?.visibleFrame else { return }
        var frame = window.frame
        frame.size.width = min(frame.width, visible.width)
        frame.size.height = min(frame.height, visible.height)
        frame.origin.x = min(max(frame.minX, visible.minX), visible.maxX - frame.width)
        frame.origin.y = min(max(frame.minY, visible.minY), visible.maxY - frame.height)
        window.setFrame(frame, display: false)
    }

    /// 창 제목은 페이지 제목이다. macOS가 뒤로·앞으로 버튼 다음에 그린다.
    private func showTitle(_ tab: SettingsTab) {
        window?.title = tab.title
        guard let arrows, arrows.subitems.count == 2 else { return }
        arrows.subitems[0].isEnabled = navigator.canGoBack
        arrows.subitems[1].isEnabled = navigator.canGoForward
    }

    @objc private func navigate(_ sender: NSToolbarItemGroup) {
        if sender.selectedIndex == 0 { navigator.goBack() } else { navigator.goForward() }
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.sidebarTrackingSeparator, Self.arrowsItem, .flexibleSpace]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        guard identifier == Self.arrowsItem else { return nil }
        // Finder처럼 두 화살표를 캡슐 하나에 담는다.
        let group = NSToolbarItemGroup(
            itemIdentifier: identifier,
            images: [NSImage(systemSymbolName: "chevron.left", accessibilityDescription: String(localized: "Back"))!,
                     NSImage(systemSymbolName: "chevron.right", accessibilityDescription: String(localized: "Forward"))!],
            selectionMode: .momentary, labels: [String(localized: "Back"), String(localized: "Forward")], target: self, action: #selector(navigate(_:)))
        group.label = String(localized: "Navigation")
        group.isNavigational = true
        group.autovalidates = false
        group.subitems.forEach { $0.autovalidates = false }
        arrows = group
        showTitle(navigator.tab)
        return group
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

/// 사이드바와 페이지 사이에 선을 그리지 않는 분할 보기.
private final class SeamlessSplitView: NSSplitView {
    override var dividerThickness: CGFloat { 0 }
    override var dividerColor: NSColor { .clear }
}

// MARK: - 사이드바

/// 검색, TypePop 상태, 그리고 묶음별 페이지.
struct SettingsSidebar: View {
    @ObservedObject var model: AppModel
    @ObservedObject var navigator: SettingsNavigator
    @State private var query = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search", text: $query)
                    .textFieldStyle(.plain)
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(SettingsLook.search, in: Capsule())
            .padding(.bottom, 16)

            Button { navigator.go(.general) } label: {
                HStack(spacing: 10) {
                    AppIconBadge(size: 26, state: status.badge)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("TypePop")
                        Text(status.text)
                            .font(.subheadline)
                            .foregroundStyle(status.badge == .attention ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.secondary))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 5)
                .frame(height: 34)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.bottom, 18)

            ForEach(SettingsTab.groups.indices, id: \.self) { index in
                let tabs = SettingsTab.groups[index].filter { $0.matches(query) }
                if !tabs.isEmpty {
                    VStack(spacing: 2) {
                        ForEach(tabs) { row($0) }
                    }
                    .padding(.bottom, 13)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.top, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(SettingsLook.sidebar.ignoresSafeArea())
    }

    /// 사이드바 위의 한 줄 상태
    private var status: (text: String, badge: AppIconBadge.State) {
        if model.enabled && !model.isListening { return (String(localized: "Turn on permissions"), .attention) }
        if !model.enabled { return (String(localized: "status.off", defaultValue: "Off"), .off) }
        if model.countingEnabled {
            return (String(localized: "On · \(CountFormat.full(model.typingLog.count(on: Date()))) keys today"), .ready)
        }
        return (String(localized: "status.on", defaultValue: "On"), .ready)
    }

    private func row(_ tab: SettingsTab) -> some View {
        Button { navigator.go(tab) } label: {
            HStack(spacing: 7) {
                IconTile(symbol: tab.symbol, colors: tab.tile)
                Text(tab.title)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .frame(height: 30)
            .background(navigator.tab == tab ? SettingsLook.selection : .clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(navigator.tab == tab ? .isSelected : [])
    }
}

/// 사이드바 아이콘: 색 둥근 네모 위의 하얀 기호.
struct IconTile: View {
    let symbol: String
    let colors: [Color]

    var body: some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            .frame(width: 20, height: 20)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

/// 앱 아이콘과, 상태를 알리는 작은 표시(켜짐 초록 체크, 권한 필요 주황 느낌표, 꺼짐 회색).
struct AppIconBadge: View {
    enum State { case ready, attention, off }
    let size: CGFloat
    let state: State

    var body: some View {
        Image(nsImage: NSApp.applicationIconImage ?? NSImage())
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: symbol)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, color)
                    .font(.system(size: size * 0.38, weight: .bold))
                    .background(Circle().fill(.white).padding(1))
                    .offset(x: size * 0.06, y: size * 0.06)
            }
            .accessibilityHidden(true)
    }

    private var symbol: String {
        switch state {
        case .ready: return "checkmark.circle.fill"
        case .attention: return "exclamationmark.circle.fill"
        case .off: return "minus.circle.fill"
        }
    }

    private var color: Color {
        switch state {
        case .ready: return .green
        case .attention: return .orange
        case .off: return .gray
        }
    }
}

// MARK: - 페이지

/// 사이드바가 고른 페이지. 페이지가 창보다 길면 스크롤한다.
struct SettingsDetail: View {
    @ObservedObject var model: AppModel
    @ObservedObject var navigator: SettingsNavigator

    var body: some View {
        SettingsPage(tab: navigator.tab, model: model)
            .id(navigator.tab)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(SettingsLook.page.ignoresSafeArea())
    }
}

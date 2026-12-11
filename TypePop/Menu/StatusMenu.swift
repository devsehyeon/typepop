import AppKit
import Combine
import SwiftUI

/// 메뉴 막대 아이콘과, 누르면 나오는 간단한 메뉴.
/// 아이콘 옆에는 오늘 친 키 수가 붙고, 메뉴에는 오늘 기록·켜기·지금 앱에서 끄기·설정·종료만 둔다.
/// 나머지 설정은 모두 설정 창에 있다.
@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    static let shared = StatusMenuController()

    let menu = NSMenu()
    private var item: NSStatusItem?
    private var bag = Set<AnyCancellable>()
    private var lastLabel: (count: String?, enabled: Bool)?
    private var clock: Timer?

    override init() {
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
    }

    func install() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.menu = menu
        item.button?.imagePosition = .imageOnly
        self.item = item
        // 값이 바뀐 뒤에 그리도록 한 번 미루고, 빠르게 칠 때는 0.2초에 한 번만 다시 그린다.
        AppModel.shared.objectWillChange
            .receive(on: RunLoop.main)
            .throttle(for: .milliseconds(200), scheduler: RunLoop.main, latest: true)
            .sink { [weak self] _ in self?.refreshButton() }
            .store(in: &bag)
        // 자정이 지나면 칠 때까지 기다리지 않고 숫자를 0으로 바꾼다.
        clock = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshButton() }
        }
        refreshButton()
    }

    private func refreshButton() {
        let model = AppModel.shared
        let label = (count: model.menuBarCountText, enabled: model.enabled && model.isListening)
        if let lastLabel, lastLabel.count == label.count, lastLabel.enabled == label.enabled { return }
        lastLabel = label
        item?.button?.image = MenuBarIcon.image(enabled: label.enabled, count: label.count)
        item?.button?.setAccessibilityLabel(label.count.map { String(localized: "TypePop, \($0) keys today") } ?? "TypePop")
    }

    // MARK: 메뉴

    func menuNeedsUpdate(_ menu: NSMenu) {
        rebuild()
    }

    /// 메뉴를 열 때마다 지금 값으로 다시 만든다.
    func rebuild() {
        let model = AppModel.shared
        menu.removeAllItems()

        let header = NSMenuItem()
        let host = NSHostingView(rootView: MenuStatsView(log: model.typingLog, counting: model.countingEnabled) { [weak self] in
            self?.menu.cancelTracking()
            SettingsWindowController.shared.show(.stats)
        })
        host.frame.size = host.fittingSize
        header.view = host
        menu.addItem(header)
        menu.addItem(.separator())

        if let version = Updates.shared.pendingVersion {
            let update = action(String(localized: "Install Version \(version)…"), #selector(installUpdate))
            update.image = NSImage(systemSymbolName: "arrow.down.circle.fill", accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(paletteColors: [.controlAccentColor]))
            menu.addItem(update)
        }

        if model.enabled && !model.isListening && model.allPermissionsGranted {
            // 입력 모니터링은 켠 뒤 앱을 다시 열어야 적용된다.
            menu.addItem(action(String(localized: "Reopen to Start"), #selector(relaunch)))
        } else if model.enabled && !model.isListening {
            let permission = action(String(localized: "Turn On Permissions…"), #selector(openPermissions))
            permission.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(paletteColors: [.systemOrange]))
            menu.addItem(permission)
        }

        let enabled = action(String(localized: "Enable TypePop"), #selector(toggleEnabled))
        enabled.state = model.enabled ? .on : .off
        menu.addItem(enabled)

        if let front = model.frontApp {
            let app = action(String(localized: "Turn Off in \(front.name)"), #selector(toggleFrontApp))
            app.state = model.isExcluded(front.id) ? .on : .off
            if let icon = model.icon(for: front.id) {
                let small = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
                    icon.draw(in: rect)
                    return true
                }
                app.image = small
            }
            menu.addItem(app)
        }

        menu.addItem(.separator())
        menu.addItem(action(String(localized: "Settings…"), #selector(openSettings), key: ","))
        menu.addItem(action(String(localized: "Quit TypePop"), #selector(quit), key: "q"))
    }

    private func action(_ title: String, _ selector: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: selector, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func toggleEnabled() {
        AppModel.shared.enabled.toggle()
    }

    @objc private func toggleFrontApp() {
        let model = AppModel.shared
        guard let front = model.frontApp else { return }
        model.setExcluded(front.id, !model.isExcluded(front.id))
    }

    @objc private func openSettings() {
        SettingsWindowController.shared.show()
    }

    @objc private func openPermissions() {
        SettingsWindowController.shared.show(.general)
    }

    @objc private func installUpdate() {
        Updates.shared.checkNow()
    }

    @objc private func relaunch() {
        AppModel.shared.relaunch()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

/// 메뉴 맨 위: 오늘 친 키 수와 최근 7일 막대. 누르면 설정의 '기록'이 열린다.
private struct MenuStatsView: View {
    let log: TypingLog
    let counting: Bool
    let onTap: () -> Void
    @State private var hovering = false

    var body: some View {
        let days = log.lastDays(7, endingAt: Date())
        let today = days.last?.count ?? 0
        let week = days.reduce(0) { $0 + $1.count }
        let top = max(days.map(\.count).max() ?? 0, 1)
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Keys today")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(CountFormat.full(today))
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("keys")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Text(counting ? "Last 7 days: \(CountFormat.full(week)) keys" : "Key counting is off")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    Capsule()
                        .fill(index == days.count - 1 ? Color.accentColor : Color.secondary.opacity(0.3))
                        .frame(width: 6, height: 3 + 27 * CGFloat(day.count) / CGFloat(top))
                }
            }
            .frame(height: 30, alignment: .bottom)
        }
        // 아래 메뉴 항목의 글자 줄(체크 표시와 아이콘 칸 다음)에 맞춘다.
        .padding(.leading, 30)
        .padding(.trailing, 17)
        .padding(.vertical, 6)
        .frame(width: 260)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.primary.opacity(hovering ? 0.06 : 0))
                .padding(.horizontal, 5)
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture(perform: onTap)
        .help("Click to see history")
    }
}

import AppKit
import SwiftUI

/// 처음 켰을 때 권한 두 개를 켜는 법을 알려 주는 창.
@MainActor
final class OnboardingWindowController {
    let window: NSWindow

    init(model: AppModel) {
        window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 520, height: 520),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        // 권한을 켜면 문구와 줄이 바뀌므로, 창 크기를 내용에 맞춰 계속 따라가게 한다 (글자가 잘리지 않게).
        let host = NSHostingController(rootView: OnboardingView(model: model) { [weak window] in window?.close() })
        host.sizingOptions = [.preferredContentSize]
        window.contentViewController = host
        window.setContentSize(host.view.fittingSize)
        window.center()
    }

    func present() {
        window.level = .floating
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }
}

struct OnboardingView: View {
    @ObservedObject var model: AppModel
    var close: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 88, height: 88)
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
            VStack(spacing: 6) {
                Text(model.isListening ? "All set! Start typing anywhere" : "Every letter you type goes pop!")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                Text(model.isListening
                     ? "Use the menu bar icon to turn it on or off, or to change counting and per-app settings."
                     : "Turn on TypePop yourself in the two System Settings lists below.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 10) {
                ForEach(Array(Permission.allCases.enumerated()), id: \.element) { index, permission in
                    PermissionRow(number: index + 1, permission: permission, granted: model.permissions[permission] == true)
                }
            }
            if model.allPermissionsGranted && !model.isListening {
                HStack {
                    Text("If it doesn’t start after you turn on permissions, reopen it.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Reopen") { model.relaunch() }
                }
                .padding(.horizontal, 4)
            }
            HStack(spacing: 6) {
                Image(systemName: "lock.shield.fill").foregroundStyle(.green)
                Text("Keys you press are used only to draw the effect, then thrown away. Nothing you type is stored or sent. Only a daily count stays on this Mac.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(model.isListening ? "Get Started" : "Later", action: close)
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
        }
        .padding(.horizontal, 32)
        .padding(.top, 36)
        .padding(.bottom, 24)
        .frame(width: 520)
    }
}

/// 목록에 앱이 없을 때 + 로 직접 추가하라는 안내.
struct AddByHandHint: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "plus.square.fill")
                .font(.system(size: 13))
                .foregroundStyle(Color.accentColor)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.08)))
    }
}

private struct PermissionRow: View {
    let number: Int
    let permission: Permission
    let granted: Bool

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(granted ? Color.green : Color.accentColor).frame(width: 26, height: 26)
                if granted {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                } else {
                    Text("\(number)").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(.white)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(permission.title).font(.system(size: 13, weight: .semibold))
                Text(permission.purpose)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("System Settings › Privacy & Security › \(permission.title)")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                if !granted, let hint = permission.addByHandHint {
                    AddByHandHint(text: hint)
                        .padding(.top, 6)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if granted {
                Text("On").font(.system(size: 12, weight: .medium)).foregroundStyle(.green)
            } else {
                Button("Open Settings") {
                    permission.request()
                    permission.openSettings()
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.05)))
    }
}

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
        let host = NSHostingView(rootView: OnboardingView(model: model) { [weak window] in window?.close() })
        window.contentView = host
        window.setContentSize(host.fittingSize)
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
                Text(model.isListening ? "준비 끝! 아무 데서나 타자를 쳐 보세요" : "타자 칠 때마다 글자가 팡!")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                Text(model.isListening
                     ? "메뉴 막대의 아이콘에서 끄고 켜거나, 세기와 앱별 끄기를 바꿀 수 있어요."
                     : "TypePop이 동작하려면 시스템 설정에서 권한 두 개를 직접 켜 주세요.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            VStack(spacing: 10) {
                ForEach(Array(Permission.allCases.enumerated()), id: \.element) { index, permission in
                    PermissionRow(number: index + 1, permission: permission, granted: model.permissions[permission] == true)
                }
            }
            if model.allPermissionsGranted && !model.isListening {
                HStack {
                    Text("권한을 켰는데 시작하지 않으면 다시 열어 주세요.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("다시 열기") { model.relaunch() }
                }
                .padding(.horizontal, 4)
            }
            HStack(spacing: 6) {
                Image(systemName: "lock.shield.fill").foregroundStyle(.green)
                Text("누른 키는 효과를 띄우는 데만 쓰고 바로 버려요. 내용은 저장하거나 보내지 않고, 하루에 몇 번 쳤는지 숫자만 이 Mac에 남겨요.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Button(model.isListening ? "시작하기" : "나중에 할게요", action: close)
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
        }
        .padding(.horizontal, 32)
        .padding(.top, 36)
        .padding(.bottom, 24)
        .frame(width: 520)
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
                Text(permission.purpose).font(.system(size: 11)).foregroundStyle(.secondary)
                Text("시스템 설정 › 개인정보 보호 및 보안 › \(permission.title)에서 TypePop 켜기")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            if granted {
                Text("켜짐").font(.system(size: 12, weight: .medium)).foregroundStyle(.green)
            } else {
                Button("설정 열기") {
                    permission.request()
                    permission.openSettings()
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.05)))
    }
}

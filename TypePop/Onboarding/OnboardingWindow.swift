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
                Text(model.isListening ? "준비 끝! 아무 데서나 타자를 쳐 보세요" : "타자 칠 때마다 글자가 팡!")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                Text(model.isListening
                     ? "메뉴 막대의 아이콘에서 끄고 켜거나, 세기와 앱별 끄기를 바꿀 수 있어요."
                     : "시스템 설정의 아래 두 목록에서 TypePop을 직접 켜 주세요.")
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
                    Text("권한을 켰는데 시작하지 않으면 다시 열어 주세요.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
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
                    .fixedSize(horizontal: false, vertical: true)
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
                Text("시스템 설정 › 개인정보 보호 및 보안 › \(permission.title)")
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

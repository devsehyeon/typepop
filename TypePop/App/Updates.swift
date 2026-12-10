import AppKit
import Sparkle

/// 새 버전을 찾아 설치한다 (Sparkle).
///
/// - 업데이트 정보는 최신 GitHub 릴리스에 붙은 appcast.xml이다(Info.plist의 SUFeedURL).
///   scripts/release.sh가 zip과 함께 만들고, Sparkle 키로 서명한다(공개 키는 SUPublicEDKey).
///   받은 새 버전은 그 서명과 같은 Developer ID 서명이 맞아야만 설치된다.
/// - Sparkle은 두 번째로 켰을 때 스스로 확인해도 되는지 묻고, 허락하면 하루에 한 번 확인한다.
///   확인할 때는 GitHub에서 appcast.xml을 받아 올 뿐, 키 입력이나 기록은 보내지 않는다.
/// - SUFeedURL은 배포판에만 넣는다(release.sh). 직접 빌드한 앱과 데모·스크린샷 실행은 스스로 업데이트하지 않는다.
/// - 타자를 치는 중에 업데이트 창이 떠서 키 입력을 가로채지 않게, 스스로 확인하다 찾은 새 버전은
///   창 대신 메뉴에 "새 버전 설치하기"로 알린다(Sparkle의 gentle reminders).
@MainActor
final class Updates: NSObject, ObservableObject {
    static let shared = Updates()

    /// 사용자에게 보이는 버전 (예: 0.2.0)
    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    private var controller: SPUStandardUpdaterController?

    /// 스스로 확인하다 찾았지만 아직 보여 주지 않은 새 버전.
    @Published private(set) var pendingVersion: String?

    @Published var checksAutomatically = false {
        didSet {
            guard let updater = controller?.updater, updater.automaticallyChecksForUpdates != checksAutomatically else { return }
            updater.automaticallyChecksForUpdates = checksAutomatically
        }
    }

    /// 이 앱이 스스로 업데이트할 수 있는지 (배포판만).
    var isAvailable: Bool { controller != nil }

    /// 설정 창에 업데이트 버튼을 보여 줄지. 스크린샷 실행에서는 배포판처럼 보여 준다.
    var showsControls: Bool { isAvailable || LaunchOptions.current.showcase != nil }

    private override init() {
        super.init()
        guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil, !LaunchOptions.current.isDemo else {
            checksAutomatically = LaunchOptions.current.showcase != nil
            return
        }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
        checksAutomatically = controller?.updater.automaticallyChecksForUpdates ?? false
    }

    /// 앱을 켤 때 부른다. 만들어지면서 Sparkle이 일정대로 확인을 시작한다.
    func start() {}

    /// 지금 확인하고, 새 버전이 없어도 결과를 보여 준다.
    func checkNow() {
        // 메뉴 막대 앱은 앞에 있지 않아서, 먼저 앞으로 가져오지 않으면 Sparkle 창이 다른 앱 뒤에 열린다.
        NSApp.activate(ignoringOtherApps: true)
        controller?.checkForUpdates(nil)
    }
}

extension Updates: SPUStandardUserDriverDelegate {
    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    /// 스스로 확인하다 새 버전을 찾았을 때: 사용자가 다른 앱에서 타자를 치는 중일 수 있으므로
    /// Sparkle 창을 띄우지 않고 메뉴에만 알린다. 사용자가 직접 확인한 경우(immediateFocus)는 바로 보여 준다.
    nonisolated func standardUserDriverShouldHandleShowingScheduledUpdate(
        _ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool
    ) -> Bool {
        immediateFocus
    }

    nonisolated func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState
    ) {
        let version = update.displayVersionString
        MainActor.assumeIsolated {
            if handleShowingUpdate {
                NSApp.activate(ignoringOtherApps: true)
            } else {
                pendingVersion = version
            }
        }
    }

    nonisolated func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        MainActor.assumeIsolated { pendingVersion = nil }
    }

    nonisolated func standardUserDriverWillFinishUpdateSession() {
        MainActor.assumeIsolated { pendingVersion = nil }
    }
}

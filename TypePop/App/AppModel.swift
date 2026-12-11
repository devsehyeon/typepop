import AppKit
import Combine
import ServiceManagement
import SwiftUI

/// 앱 전체 상태와 설정. 설정과 날짜별 친 키 수(숫자)만 UserDefaults에 저장하고, 키 입력 내용은 저장하지 않는다.
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    // MARK: 설정

    @Published var enabled: Bool {
        didSet {
            defaults.set(enabled, forKey: Keys.enabled)
            applyRunning()
        }
    }

    /// 효과: 0 글자만, 1 은은하게, 2 보통, 3 화끈하게
    @Published var effectLevel: Int {
        didSet {
            defaults.set(effectLevel, forKey: Keys.effect)
            Self.apply(effect: effectLevel, to: engine)
        }
    }

    // MARK: 모양

    /// 글자 크기 배율 (0.5 ~ 1.8). 메뉴의 작게/보통/크게는 0.72 / 1 / 1.35.
    @Published var glyphScale: Double {
        didSet {
            defaults.set(glyphScale, forKey: Keys.glyphScale)
            engine.sizeScale = CGFloat(glyphScale)
        }
    }

    /// 글꼴 PostScript 이름. 빈 문자열이면 스타일 기본. 픽셀 스타일에는 쓰지 않는다.
    @Published var fontName: String {
        didSet {
            defaults.set(fontName, forKey: Keys.font)
            if !FontCatalog.isInstalled(fontName) {
                FontDownloader.ensure([fontName]) { [weak self] in self?.applyLook() }
            }
            applyLook()
        }
    }

    /// 색: style 스타일 기본 / rainbow 무지개 / single 한 가지 색
    @Published var colorModeID: String {
        didSet {
            defaults.set(colorModeID, forKey: Keys.colorMode)
            applyLook()
        }
    }

    /// '한 가지 색'의 색 (0xRRGGBB)
    @Published var singleColor: Int {
        didSet {
            defaults.set(singleColor, forKey: Keys.singleColor)
            if colorModeID == "single" { applyLook() }
        }
    }

    var glyphColor: GlyphColor {
        switch colorModeID {
        case "rainbow": return .rainbow
        case "single": return .single(singleColor)
        default: return .style
        }
    }

    // MARK: 효과 세부 조정

    /// 조각 양 배율 (0.2 ~ 2.5)
    /// 친 글자 뒤 받침: "none" / "dark" / "light"
    @Published var plateTone: String {
        didSet { defaults.set(plateTone, forKey: Keys.plate); engine.plate = Self.plate(plateTone, plateOpacity) }
    }
    /// 받침 진하기 (0.2 ~ 1)
    @Published var plateOpacity: Double {
        didSet { defaults.set(plateOpacity, forKey: Keys.plateOpacity); engine.plate = Self.plate(plateTone, plateOpacity) }
    }

    static func plate(_ tone: String, _ opacity: Double) -> GlyphPlate? {
        GlyphPlate.Tone(rawValue: tone).map { GlyphPlate(tone: $0, opacity: CGFloat(opacity)) }
    }

    @Published var amountScale: Double {
        didSet { defaults.set(amountScale, forKey: Keys.amount); engine.amountScale = CGFloat(amountScale) }
    }
    /// 퍼지는 거리 배율 (0.5 ~ 1.8)
    @Published var spreadScale: Double {
        didSet { defaults.set(spreadScale, forKey: Keys.spread); engine.spreadScale = CGFloat(spreadScale) }
    }
    /// 글자가 떠 있다가 터지기까지 (초, 0.15 ~ 1.0)
    @Published var holdTime: Double {
        didSet { defaults.set(holdTime, forKey: Keys.hold); engine.timing.hold = holdTime }
    }
    /// 커서 위로 튀어 오르는 높이 배율 (0.4 ~ 2.0)
    @Published var riseScale: Double {
        didSet { defaults.set(riseScale, forKey: Keys.rise); engine.riseScale = CGFloat(riseScale) }
    }
    @Published var heatEnabled: Bool {
        didSet { defaults.set(heatEnabled, forKey: Keys.heat); engine.heatEnabled = heatEnabled }
    }
    @Published var enterEnabled: Bool {
        didSet { defaults.set(enterEnabled, forKey: Keys.enterFX); engine.enterEnabled = enterEnabled }
    }
    @Published var backspaceEnabled: Bool {
        didSet { defaults.set(backspaceEnabled, forKey: Keys.backspaceFX); engine.backspaceEnabled = backspaceEnabled }
    }
    @Published var spaceEnabled: Bool {
        didSet { defaults.set(spaceEnabled, forKey: Keys.spaceFX); engine.spaceEnabled = spaceEnabled }
    }

    /// 세부 조정을 처음 값으로
    func resetFineTuning() {
        amountScale = 1
        spreadScale = 1
        holdTime = PopEngine.Timing().hold
        riseScale = 1
    }

    // MARK: 메뉴 막대

    /// 메뉴 막대 아이콘 옆에 오늘 친 키 수를 띄울지
    @Published var showsMenuBarCount: Bool {
        didSet { defaults.set(showsMenuBarCount, forKey: Keys.menuBarCount) }
    }
    /// 줄이지 않고 전부 (12,345). false면 줄여서 (1.2만)
    @Published var menuBarCountFull: Bool {
        didSet { defaults.set(menuBarCountFull, forKey: Keys.menuBarCountFull) }
    }

    /// 메뉴 막대에 띄울 글. 끄면 nil.
    var menuBarCountText: String? {
        guard showsMenuBarCount, countingEnabled else { return nil }
        let n = typingLog.count(on: Date())
        return menuBarCountFull ? CountFormat.full(n) : CountFormat.compact(n, korean: AppLanguage.isKorean)
    }

    // MARK: 기록

    /// 키 수를 셀지
    @Published var countingEnabled: Bool {
        didSet { defaults.set(countingEnabled, forKey: Keys.counting) }
    }
    /// 며칠 동안 남길지
    @Published var keepDays: Int {
        didSet {
            defaults.set(keepDays, forKey: Keys.keepDays)
            typingLog.keepDays = keepDays
            saveLog()
        }
    }

    /// 고정 위치를 늘 주 화면(메뉴 막대가 있는 화면)에 띄울지
    @Published var fixedOnMainScreen: Bool {
        didSet { defaults.set(fixedOnMainScreen, forKey: Keys.fixedMainScreen); coordinator.fixedOnMainScreen = fixedOnMainScreen }
    }

    /// 콤보 배지(30 콤보! 같은)를 보일지
    @Published var showsCombo: Bool {
        didSet {
            defaults.set(showsCombo, forKey: Keys.combo)
            engine.showsCombo = showsCombo
        }
    }

    @Published var styleID: PopStyleID {
        didSet {
            defaults.set(styleID.rawValue, forKey: Keys.style)
            engine.clearAll()
            engine.style = configure(Self.makeStyle(styleID))
            coordinator.reset()
        }
    }

    /// 글자가 터지는 자리: 커서 옆(기본) / 화면 아래 가운데 / 화면 오른쪽 아래
    @Published var position: PopPosition {
        didSet {
            defaults.set(position.rawValue, forKey: Keys.position)
            coordinator.position = position
        }
    }

    /// '직접' 자리: 글자 한가운데가 놓일 곳을 화면(Dock 제외)에서 차지하는 비율로 (왼쪽 아래가 0,0).
    @Published private(set) var customSpot: CGPoint {
        didSet {
            defaults.set(Double(customSpot.x), forKey: Keys.spotX)
            defaults.set(Double(customSpot.y), forKey: Keys.spotY)
            coordinator.customSpot = customSpot
        }
    }

    @Published private(set) var excludedApps: [String] {
        didSet { defaults.set(excludedApps, forKey: Keys.excluded) }
    }

    @Published var launchAtLogin: Bool = SMAppService.mainApp.status == .enabled {
        didSet {
            guard launchAtLogin != (SMAppService.mainApp.status == .enabled) else { return }
            do {
                if launchAtLogin { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                launchAtLogin = SMAppService.mainApp.status == .enabled
            }
        }
    }

    // MARK: 상태

    @Published private(set) var permissions: [Permission: Bool] = [:]
    @Published private(set) var isListening = false
    /// 날짜별로 친 키 수. 숫자만 담고, 어떤 키였는지는 담지 않는다.
    @Published private(set) var typingLog: TypingLog
    @Published private(set) var frontApp: (id: String, name: String)?

    var allPermissionsGranted: Bool { Permission.allCases.allSatisfy { permissions[$0] == true } }

    // MARK: 부품

    let overlay: OverlayController
    let engine: PopEngine
    let coordinator: TypingCoordinator
    private let inputSource = InputSourceWatcher()
    private let caretLocator = CaretLocator()
    private var monitor: KeyboardMonitor?
    private var permissionTimer: Timer?
    private var thumbnails: [PopStyleID: NSImage] = [:]
    private var logSave: DispatchWorkItem?
    private let defaults = UserDefaults.standard

    private enum Keys {
        static let enabled = "enabled"
        /// 예전 효과 세기(0 은은 / 1 보통 / 2 화끈). effect로 옮겨 간다.
        static let intensity = "intensity"
        static let effect = "effect"
        /// 예전 글자 크기 단계(0 작게 / 1 보통 / 2 크게). glyphScale로 옮겨 간다.
        static let size = "glyphSize"
        static let glyphScale = "glyphScale"
        static let font = "font"
        static let colorMode = "colorMode"
        static let singleColor = "singleColor"
        static let plate = "glyphPlate"
        static let plateOpacity = "glyphPlateOpacity"
        static let amount = "amountScale"
        static let spread = "spreadScale"
        static let hold = "holdTime"
        static let rise = "riseScale"
        static let heat = "heatEnabled"
        static let enterFX = "enterEffect"
        static let backspaceFX = "backspaceEffect"
        static let spaceFX = "spaceEffect"
        static let menuBarCount = "menuBarCount"
        static let menuBarCountFull = "menuBarCountFull"
        static let counting = "countingEnabled"
        static let keepDays = "keepDays"
        static let fixedMainScreen = "fixedOnMainScreen"
        static let combo = "showCombo"
        static let log = "typingLog"
        static let style = "style"
        static let excluded = "excludedApps"
        static let position = "position"
        static let spotX = "customSpotX"
        static let spotY = "customSpotY"
    }

    private init() {
        defaults.register(defaults: [
            Keys.enabled: true, Keys.combo: true, Keys.style: PopStyleID.sticker.rawValue,
            Keys.spotX: 0.5, Keys.spotY: 0.3,
            Keys.font: "", Keys.colorMode: "style", Keys.singleColor: 0xFF5A7A,
            Keys.plate: "none", Keys.plateOpacity: 0.6,
            Keys.amount: 1.0, Keys.spread: 1.0, Keys.hold: PopEngine.Timing().hold, Keys.rise: 1.0,
            Keys.heat: true, Keys.enterFX: true, Keys.backspaceFX: true, Keys.spaceFX: true,
            Keys.menuBarCount: true, Keys.menuBarCountFull: false,
            Keys.counting: true, Keys.keepDays: 60, Keys.fixedMainScreen: false,
        ])
        // 예전 효과 세기 값이 있으면 한 칸 밀어서(앞에 '글자만'이 생겼다) 옮긴다.
        let effect = defaults.object(forKey: Keys.effect) != nil ? defaults.integer(forKey: Keys.effect)
            : defaults.object(forKey: Keys.intensity) != nil ? defaults.integer(forKey: Keys.intensity) + 1 : 2
        // 예전 글자 크기 단계가 있으면 배율로 옮긴다.
        let scale = defaults.object(forKey: Keys.glyphScale) != nil ? defaults.double(forKey: Keys.glyphScale)
            : defaults.object(forKey: Keys.size) != nil ? Double(Self.sizeScale(for: defaults.integer(forKey: Keys.size))) : 1
        let style = PopStyleID(rawValue: defaults.string(forKey: Keys.style) ?? "") ?? .sticker
        enabled = defaults.bool(forKey: Keys.enabled)
        effectLevel = effect
        glyphScale = scale
        fontName = defaults.string(forKey: Keys.font) ?? ""
        colorModeID = defaults.string(forKey: Keys.colorMode) ?? "style"
        singleColor = defaults.integer(forKey: Keys.singleColor)
        plateTone = defaults.string(forKey: Keys.plate) ?? "none"
        plateOpacity = defaults.double(forKey: Keys.plateOpacity)
        amountScale = defaults.double(forKey: Keys.amount)
        spreadScale = defaults.double(forKey: Keys.spread)
        holdTime = defaults.double(forKey: Keys.hold)
        riseScale = defaults.double(forKey: Keys.rise)
        heatEnabled = defaults.bool(forKey: Keys.heat)
        enterEnabled = defaults.bool(forKey: Keys.enterFX)
        backspaceEnabled = defaults.bool(forKey: Keys.backspaceFX)
        spaceEnabled = defaults.bool(forKey: Keys.spaceFX)
        showsMenuBarCount = defaults.bool(forKey: Keys.menuBarCount)
        menuBarCountFull = defaults.bool(forKey: Keys.menuBarCountFull)
        countingEnabled = defaults.bool(forKey: Keys.counting)
        keepDays = defaults.integer(forKey: Keys.keepDays)
        fixedOnMainScreen = defaults.bool(forKey: Keys.fixedMainScreen)
        let combo = defaults.bool(forKey: Keys.combo)
        showsCombo = combo
        styleID = style
        excludedApps = defaults.stringArray(forKey: Keys.excluded) ?? []
        position = PopPosition(rawValue: defaults.string(forKey: Keys.position) ?? "") ?? .caret
        let spot = CGPoint(x: defaults.double(forKey: Keys.spotX), y: defaults.double(forKey: Keys.spotY))
        customSpot = spot
        var log = TypingLog(counts: defaults.dictionary(forKey: Keys.log) as? [String: Int] ?? [:])
        log.keepDays = max(7, defaults.integer(forKey: Keys.keepDays))
        log.prune(now: Date())
        typingLog = log

        overlay = OverlayController()
        engine = PopEngine(overlay: overlay, style: Self.makeStyle(style))
        coordinator = TypingCoordinator(engine: engine)
        coordinator.position = position
        coordinator.customSpot = spot
        applyEngineSettings()
        coordinator.isKoreanTwoSet = { [inputSource] in inputSource.isKoreanTwoSet }
        inputSource.onChange = { [weak self] in self?.coordinator.dropComposition() }

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.appDidActivate(app) }
        }
        appDidActivate(NSWorkspace.shared.frontmostApplication)
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.saveLog() }
        }
    }

    private var isShowcase = false

    /// 스크린샷용 쇼케이스에서만 쓴다. 화면에 보일 상태만 정하고 설정(UserDefaults)은 건드리지 않는다.
    func useShowcaseState(granted: Bool, sampleLog: TypingLog?, frontAppID: String, listening: Bool? = nil) {
        isShowcase = true
        permissions = Dictionary(uniqueKeysWithValues: Permission.allCases.map { ($0, granted) })
        isListening = listening ?? (granted && enabled)
        if let sampleLog { typingLog = sampleLog }
        frontApp = (frontAppID, displayName(for: frontAppID))
    }

    /// 데모 대본의 {set 이름 값}. 설정에 저장하지 않는다.
    func useSettingForDemo(_ name: String, _ value: String) {
        switch name {
        case "fx": if let level = Int(value) { Self.apply(effect: level, to: engine) }
        case "size":
            if let level = Int(value) { engine.sizeScale = Self.sizeScale(for: level) }
            else if let scale = Double(value) { engine.sizeScale = CGFloat(scale) }
        case "font": (engine.style as? StyleKit)?.fontOverride = value == "default" ? nil : value
        case "color":
            let kit = engine.style as? StyleKit
            if value == "rainbow" { kit?.colorMode = .rainbow }
            else if value.hasPrefix("#"), let hex = Int(value.dropFirst(), radix: 16) { kit?.colorMode = .single(hex) }
            else { kit?.colorMode = .style }
        case "heat": engine.heatEnabled = value != "off"
        case "enter": engine.enterEnabled = value != "off"
        case "space": engine.spaceEnabled = value != "off"
        case "backspace": engine.backspaceEnabled = value != "off"
        case "amount": if let v = Double(value) { engine.amountScale = CGFloat(v) }
        case "spread": if let v = Double(value) { engine.spreadScale = CGFloat(v) }
        case "hold": if let v = Double(value) { engine.timing.hold = v }
        case "rise": if let v = Double(value) { engine.riseScale = CGFloat(v) }
        case "combo": engine.showsCombo = value != "off"
        case "plate":
            // {set plate dark} 또는 {set plate light:0.8}
            let parts = value.split(separator: ":")
            engine.plate = Self.plate(String(parts.first ?? ""), parts.count > 1 ? Double(parts[1]) ?? 0.6 : 0.6)
        case "spot":
            let n = value.split(separator: ",").compactMap { Double($0) }
            if n.count == 2 { coordinator.customSpot = CGPoint(x: n[0], y: n[1]) }
        default: break
        }
    }

    /// 데모 창에서만 쓴다. 설정(UserDefaults)은 건드리지 않는다.
    func useStyleForDemo(_ id: PopStyleID, keepEffects: Bool = false) {
        // 데모 중간에 바꿀 때는 앞 스타일의 효과가 마저 터지게 둔다.
        if !keepEffects { engine.clearAll() }
        engine.style = Self.makeStyle(id)
    }

    /// 저장된 설정을 모두 효과 엔진에 반영한다 (시작할 때).
    private func applyEngineSettings() {
        Self.apply(effect: effectLevel, to: engine)
        engine.sizeScale = CGFloat(glyphScale)
        engine.plate = Self.plate(plateTone, plateOpacity)
        engine.showsCombo = showsCombo
        engine.amountScale = CGFloat(amountScale)
        engine.spreadScale = CGFloat(spreadScale)
        engine.timing.hold = holdTime
        engine.riseScale = CGFloat(riseScale)
        engine.heatEnabled = heatEnabled
        engine.enterEnabled = enterEnabled
        engine.backspaceEnabled = backspaceEnabled
        engine.spaceEnabled = spaceEnabled
        coordinator.fixedOnMainScreen = fixedOnMainScreen
        configure(engine.style)
    }

    /// 데모는 사용자의 설정과 상관없이 기본값으로 시작한다 (설정은 그대로 둔다).
    func useDefaultsForDemo() {
        coordinator.position = .caret
        Self.apply(effect: 2, to: engine)
        engine.sizeScale = 1
        engine.plate = nil
        engine.showsCombo = true
        engine.amountScale = 1
        engine.spreadScale = 1
        engine.timing.hold = PopEngine.Timing().hold
        engine.riseScale = 1
        engine.heatEnabled = true
        engine.enterEnabled = true
        engine.backspaceEnabled = true
        engine.spaceEnabled = true
        coordinator.fixedOnMainScreen = false
        if let kit = engine.style as? StyleKit {
            kit.fontOverride = nil
            kit.colorMode = .style
        }
    }

    /// 글꼴과 색 설정을 스타일에 입힌다.
    @discardableResult
    func configure(_ style: PopStyle) -> PopStyle {
        if let kit = style as? StyleKit {
            kit.colorMode = glyphColor
            kit.fontOverride = (style.id == .pixel || fontName.isEmpty) ? nil : fontName
        }
        return style
    }

    /// 글꼴·색을 바꾸면 글자 그림과 스타일 미리 보기를 다시 만든다.
    private func applyLook() {
        thumbnails = [:]
        configure(engine.style)
        objectWillChange.send()
    }

    static func makeStyle(_ id: PopStyleID) -> PopStyle {
        switch id {
        case .sticker: return StickerStyle()
        case .neon: return NeonStyle()
        case .pixel: return PixelStyle()
        case .terminal: return TerminalStyle()
        case .glass: return GlassStyle()
        case .gold: return GoldStyle()
        }
    }

    /// 효과 단계를 엔진에 반영한다. 0은 글자만(글자 크기는 보통), 1~3은 은은하게/보통/화끈하게.
    static func apply(effect level: Int, to engine: PopEngine) {
        let level = max(0, min(3, level))
        engine.lettersOnly = level == 0
        engine.punch = [.normal, .soft, .normal, .hot][level]
    }

    static func sizeScale(for level: Int) -> CGFloat {
        [0.72, 1.0, 1.35][max(0, min(2, level))]
    }

    // MARK: 오늘 친 키

    /// 키 한 번. 숫자만 더한다. 저장은 잠깐 모았다가 한다.
    private func countKey() {
        guard countingEnabled else { return }
        typingLog.add(at: Date())
        guard logSave == nil else { return }
        let work = DispatchWorkItem { [weak self] in self?.saveLog() }
        logSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
    }

    private func saveLog() {
        logSave?.cancel()
        logSave = nil
        // 데모·스크린샷용으로 띄운 앱은 기록을 저장하지 않는다 (설치된 앱의 기록을 덮어쓰지 않게).
        guard !isShowcase, !LaunchOptions.current.isDemo else { return }
        typingLog.prune(now: Date())
        defaults.set(typingLog.counts, forKey: Keys.log)
    }

    /// 메뉴의 "기록 지우기".
    func clearLog() {
        logSave?.cancel()
        logSave = nil
        typingLog = TypingLog()
        defaults.removeObject(forKey: Keys.log)
    }

    // MARK: 시작

    /// 실제 키 입력으로 동작을 시작한다 (데모 모드에서는 부르지 않는다).
    func startListening() {
        FontDownloader.ensure(FontDownloader.names + [fontName]) { [weak self] in self?.reloadStyleArt() }
        refreshPermissions()
        applyRunning()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refreshPermissions()
                self?.applyRunning()
            }
        }
    }

    /// 글꼴을 새로 받은 뒤 글자 그림과 미리 보기를 다시 만든다.
    private func reloadStyleArt() {
        thumbnails = [:]
        engine.clearAll()
        engine.style = configure(Self.makeStyle(styleID))
        objectWillChange.send()
    }

    /// 설정에서 위치를 고르면 그 자리에서 한 번 터뜨려 보여 준다.
    /// 고정 위치는 설정 창이 있는 화면을 기준으로 미리 보여 준다 (실제로는 치고 있는 앱 창의 화면).
    func pickPosition(_ value: PopPosition) {
        position = value
        guard let window = SettingsWindowController.shared.frame else { return }
        let screen = fixedOnMainScreen ? FallbackLine.mainScreen
            : (NSScreen.screens.first { $0.frame.intersects(window) } ?? NSScreen.main)?.visibleFrame ?? window
        switch value {
        case .caret: engine.preview(at: CGPoint(x: window.midX, y: window.maxY - 180))
        case .bottomCenter: engine.preview(at: FallbackLine.fixedPoint(.bottomCenter, in: screen))
        case .bottomRight: engine.preview(at: FallbackLine.fixedPoint(.bottomRight, in: screen))
        case .custom: break
        }
    }

    /// 위치 고르기. '직접'을 고르면 자리를 옮기는 창을 연다.
    func choosePosition(_ value: PopPosition) {
        if value == .custom {
            position = .custom
            SpotEditor.shared.open(model: self)
        } else {
            SpotEditor.shared.close()
            pickPosition(value)
        }
    }

    /// '직접' 자리의 글자 한가운데 (화면 좌표).
    func customSpotCenter(in screen: CGRect) -> CGPoint {
        FallbackLine.fixedPoint(.custom(customSpot), in: screen)
    }

    /// 자리를 옮기는 창에서 놓은 곳을, 그 곳이 있는 화면에서 차지하는 비율로 저장한다.
    func setCustomSpot(center: CGPoint) {
        let screen = (NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main)?.visibleFrame
        guard let screen, screen.width > 0, screen.height > 0 else { return }
        let x = (center.x - screen.minX) / screen.width
        let y = (center.y - screen.minY) / screen.height
        customSpot = CGPoint(x: min(max(x, 0.02), 0.98), y: min(max(y, 0.02), 0.98))
    }

    /// 데모 창에서만 쓴다. 설정에 저장하지 않는다.
    func usePositionForDemo(_ value: PopPosition) {
        coordinator.position = value
    }

    /// 스타일 고르기 버튼에 쓰는 작은 미리 보기 그림.
    func styleThumbnail(_ id: PopStyleID) -> NSImage {
        if let cached = thumbnails[id] { return cached }
        let style = configure(Self.makeStyle(id))
        let sprite = style.glyph(AppLanguage.sampleLetter, tone: id.thumbnailTone)
        let target: CGFloat = 40
        let scale = target / max(sprite.size.width, sprite.size.height)
        let size = NSSize(width: sprite.size.width * scale, height: sprite.size.height * scale)
        let image = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.interpolationQuality = sprite.pixelated ? .none : .high
            ctx.draw(sprite.image, in: rect)
            return true
        }
        thumbnails[id] = image
        return image
    }

    func refreshPermissions() {
        var map: [Permission: Bool] = [:]
        for p in Permission.allCases { map[p] = p.isGranted }
        if map != permissions { permissions = map }
    }

    private func applyRunning() {
        let canListen = Permission.inputMonitoring.isGranted
        if enabled && canListen {
            if monitor == nil {
                let locator = caretLocator
                monitor = KeyboardMonitor { input in
                    // 이벤트 탭 스레드 → 커서 찾기 → 메인 스레드에서 효과
                    locator.locate { caret in
                        AppModel.shared.receive(input, caret: caret)
                    }
                }
            }
            if monitor?.isRunning == false {
                monitor?.start()
            }
        } else {
            if monitor?.isRunning == true {
                monitor?.stop()
                coordinator.reset()
                engine.clearAll()
            }
        }
        let running = (monitor?.isRunning ?? false) && canListen
        if running != isListening { isListening = running }
    }

    private func receive(_ input: KeyInput, caret: CaretInfo) {
        guard enabled else { return }
        if let front = frontApp, excludedApps.contains(front.id) { return }
        // 비밀번호 칸과 꾹 눌러 반복되는 키는 세지 않는다.
        if !input.isMouseDown, !input.isRepeat, !caret.secure { countKey() }
        coordinator.handle(input, caret: caret)
    }

    // MARK: 앱별 끄기

    private func appDidActivate(_ app: NSRunningApplication?) {
        guard !isShowcase, let app, app.bundleIdentifier != Bundle.main.bundleIdentifier else { return }
        coordinator.dropComposition()
        frontApp = app.bundleIdentifier.map { ($0, app.localizedName ?? $0) }
    }

    func isExcluded(_ bundleID: String) -> Bool { excludedApps.contains(bundleID) }

    func setExcluded(_ bundleID: String, _ excluded: Bool) {
        if excluded {
            if !excludedApps.contains(bundleID) { excludedApps.append(bundleID) }
        } else {
            excludedApps.removeAll { $0 == bundleID }
        }
    }

    /// 설정의 '앱'에서 고른 앱을 꺼 둔 목록에 넣는다.
    func excludeApp(at url: URL) {
        guard let id = Bundle(url: url)?.bundleIdentifier, id != Bundle.main.bundleIdentifier else { return }
        setExcluded(id, true)
    }

    func displayName(for bundleID: String) -> String {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
        return bundleID
    }

    func icon(for bundleID: String) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }

    /// 권한을 켠 뒤 이벤트 탭이 안 잡히면 앱을 다시 열어야 한다.
    func relaunch() {
        let url = Bundle.main.bundleURL
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: url, configuration: config) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }
}

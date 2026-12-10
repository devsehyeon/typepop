import AppKit
import Charts
import SwiftUI

/// 설정 창의 탭 하나. 폭은 모두 같게 하고 높이는 내용에 맞춘다.
struct SettingsPage: View {
    let tab: SettingsTab
    @ObservedObject var model: AppModel

    var body: some View {
        Group {
            switch tab {
            case .general: GeneralPage(model: model)
            case .look: LookPage(model: model)
            case .effects: EffectsPage(model: model)
            case .position: PositionPage(model: model)
            case .apps: AppsPage(model: model)
            case .stats: StatsPage(model: model)
            case .about: AboutPage(model: model)
            }
        }
        .formStyle(.grouped)
        .frame(width: 560)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// 설정을 바꾸면 설정 창 위에서 한 번 터뜨려 보여 준다. 슬라이더를 끄는 동안 쏟아지지 않게 잠깐 모았다가 터뜨린다.
@MainActor
enum SettingsPreview {
    enum Kind { case letter, enter, combo }
    private static var pending: DispatchWorkItem?

    static func pop(_ kind: Kind = .letter) {
        pending?.cancel()
        let model = AppModel.shared
        let work = DispatchWorkItem {
            guard let frame = SettingsWindowController.shared.frame else { return }
            let center = CGPoint(x: frame.midX, y: frame.maxY - 150)
            let engine = model.engine
            switch kind {
            case .letter:
                engine.previewInPlace(center: center)
            case .enter:
                let anchor = CaretAnchor(rect: CGRect(x: center.x, y: center.y - 30, width: 0, height: 20), isFallback: true)
                engine.enter(anchor: anchor, heat: 0.6)
            case .combo:
                let anchor = CaretAnchor(rect: CGRect(x: center.x, y: center.y - 90, width: 0, height: 20), isFallback: true)
                engine.milestone(30, anchor: anchor, heat: 0.6)
            }
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }
}

// MARK: - 일반

private struct GeneralPage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $model.enabled) {
                    Text("TypePop 켜기")
                    Text("끄면 메뉴 막대 아이콘이 흐려지고 아무것도 띄우지 않아요.")
                }
                Toggle("로그인할 때 열기", isOn: $model.launchAtLogin)
            }

            Section {
                Toggle("오늘 친 키 수 보이기", isOn: $model.showsMenuBarCount)
                Picker("숫자 표시", selection: $model.menuBarCountFull) {
                    Text("줄여서 (1.2만)").tag(false)
                    Text("전부 (12,345)").tag(true)
                }
                .disabled(!model.showsMenuBarCount)
                LabeledContent("미리 보기") {
                    Image(nsImage: MenuBarIcon.image(enabled: true, count: model.menuBarCountText))
                        .renderingMode(.template)
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.06)))
                }
            } header: {
                Text("메뉴 막대")
            } footer: {
                Text("9,999타까지는 그대로, 만 타가 넘으면 1.2만처럼 줄여서 메뉴 막대 자리를 덜 차지해요. 키 수 세기를 끄면 숫자도 사라져요.")
            }

            Section {
                ForEach(Permission.allCases) { permission in
                    LabeledContent {
                        if model.permissions[permission] == true {
                            Label("켜짐", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        } else {
                            Button("시스템 설정 열기") {
                                permission.request()
                                permission.openSettings()
                            }
                        }
                    } label: {
                        Text(permission.title)
                    }
                    if model.permissions[permission] != true, let hint = permission.addByHandHint {
                        AddByHandHint(text: hint)
                    }
                }
                if model.allPermissionsGranted && !model.isListening && model.enabled {
                    LabeledContent("권한을 켰다면 앱을 다시 열어 주세요") {
                        Button("다시 열기") { model.relaunch() }
                    }
                }
            } header: {
                Text("권한")
            } footer: {
                Text("시스템 설정 › 개인정보 보호 및 보안에서 직접 켜요. 입력 모니터링은 켠 뒤 앱을 다시 열어야 적용돼요.")
            }
        }
    }
}

// MARK: - 모양

private struct LookPage: View {
    @ObservedObject var model: AppModel

    private static let swatches: [Int] = [0xFF5A7A, 0xFF8A3D, 0xFFC93C, 0x5BC85B, 0x22C3A6, 0x4D8DFF, 0x9D5CFF, 0x2B2D42]

    var body: some View {
        Form {
            Section {
                styleRow("팡팡 터지게", PopStyleID.allCases.filter { !$0.isCalm })
                styleRow("차분하고 세련되게", PopStyleID.allCases.filter(\.isCalm))
            } header: {
                Text("스타일")
            } footer: {
                Text(styleFooter)
            }

            Section {
                Picker("글꼴", selection: $model.fontName) {
                    ForEach(FontCatalog.all) { choice in
                        Text(choice.title).tag(choice.id)
                    }
                }
                .disabled(model.styleID == .pixel)
                .onChange(of: model.fontName) { SettingsPreview.pop() }
                LabeledContent("견본") {
                    Text("팡! 한글 타자")
                        .font(previewFont)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("글꼴")
            } footer: {
                Text(model.styleID == .pixel
                     ? "픽셀 스타일은 도트로 깎기 좋은 굵은 고딕을 그대로 써요. 글꼴은 픽셀을 뺀 스타일에 적용돼요."
                     : "macOS가 무료로 주는 한글 글꼴이에요. 이 Mac에 없는 글꼴은 고를 때 내려받아요.")
            }

            Section {
                Picker("색", selection: $model.colorModeID) {
                    Text("스타일 기본").tag("style")
                    Text("무지개").tag("rainbow")
                    Text("한 가지 색").tag("single")
                }
                .pickerStyle(.segmented)
                .onChange(of: model.colorModeID) { SettingsPreview.pop() }
                if model.colorModeID == "single" {
                    LabeledContent("고르기") {
                        HStack(spacing: 6) {
                            ForEach(Self.swatches, id: \.self) { hex in
                                Button {
                                    model.singleColor = hex
                                    SettingsPreview.pop()
                                } label: {
                                    Circle()
                                        .fill(Color(nsColor: NSColor(cgColor: .hex(UInt32(hex))) ?? .gray))
                                        .frame(width: 18, height: 18)
                                        .overlay(Circle().strokeBorder(Color.primary.opacity(model.singleColor == hex ? 0.9 : 0.15),
                                                                       lineWidth: model.singleColor == hex ? 2 : 1))
                                }
                                .buttonStyle(.plain)
                            }
                            ColorPicker("", selection: customColor, supportsOpacity: false)
                                .labelsHidden()
                        }
                    }
                }
            } header: {
                Text("색")
            } footer: {
                Text(colorFooter)
            }

            Section {
                Picker("받침", selection: $model.plateTone) {
                    Text("없음").tag("none")
                    Text("어둡게").tag("dark")
                    Text("밝게").tag("light")
                }
                .pickerStyle(.segmented)
                .onChange(of: model.plateTone) { SettingsPreview.pop() }
                if model.plateTone != "none" {
                    LabeledContent("진하기") {
                        HStack {
                            Slider(value: $model.plateOpacity, in: 0.2...1)
                                .frame(width: 220)
                                .onChange(of: model.plateOpacity) { SettingsPreview.pop() }
                            Text("\(Int((model.plateOpacity * 100).rounded()))%")
                                .monospacedDigit()
                                .frame(width: 52, alignment: .trailing)
                        }
                    }
                }
            } header: {
                Text("글자 뒤 받침")
            } footer: {
                Text(plateFooter)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                LabeledContent("글자 크기") {
                    HStack {
                        Slider(value: $model.glyphScale, in: 0.5...1.8)
                            .frame(width: 220)
                            .onChange(of: model.glyphScale) { SettingsPreview.pop() }
                        Text(String(format: "%.2f배", model.glyphScale))
                            .monospacedDigit()
                            .frame(width: 52, alignment: .trailing)
                    }
                }
                HStack {
                    ForEach([("작게", 0.72), ("보통", 1.0), ("크게", 1.35)], id: \.0) { item in
                        Button(item.0) { model.glyphScale = item.1 }
                            .controlSize(.small)
                    }
                    Spacer()
                    Button("미리 터뜨려 보기") { SettingsPreview.pop() }
                }
            } header: {
                Text("크기")
            }
        }
    }

    private func styleRow(_ title: String, _ ids: [PopStyleID]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                ForEach(ids) { id in
                    StyleCard(title: id.title, image: model.styleThumbnail(id), selected: model.styleID == id,
                              pixelated: id == .pixel) {
                        model.styleID = id
                        SettingsPreview.pop()
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var styleFooter: String {
        switch model.styleID {
        case .sticker: return "통통한 스티커 글자가 색종이와 별로 터져요."
        case .neon: return "빛나는 간판 글자가 유리 조각과 불꽃으로 흩어져요."
        case .pixel: return "도트 글자가 자기 픽셀로 와르르 무너져요."
        case .terminal: return "형광 모니터 글자가 지지직 어긋났다가 코드 조각으로 흩어져요. Enter를 치면 결과 한 줄이 찍혀요."
        case .glass: return "말랑한 유리 글자가 물방울 구슬로 튀고, 무지갯빛 고리가 퍼져요."
        case .gold: return "금박 명조 글자에 빛이 한 번 스치고, 금가루로 부서져 흩날려요."
        }
    }

    private var previewFont: Font {
        let name = model.fontName.isEmpty || model.styleID == .pixel ? model.styleID.defaultFont : model.fontName
        if name.isEmpty { return .system(size: 24, weight: .heavy, design: .rounded) }
        return .custom(name, size: 24)
    }

    private var plateFooter: String {
        switch model.plateTone {
        case "dark": return "친 글자 뒤에 어두운 반투명 받침을 깔아요. 밝은 화면에서 글자가 또렷해져요."
        case "light": return "친 글자 뒤에 밝은 반투명 받침을 깔아요. 어두운 화면에서 글자가 또렷해져요."
        default: return "글자가 화면에 묻혀 잘 안 보이면 받침을 깔아 보세요. 글자와 함께 튀어 오르고 함께 사라져요."
        }
    }

    private var colorFooter: String {
        switch model.colorModeID {
        case "rainbow": return "글자마다 스타일의 색 중 하나를 골라요."
        case "single": return "고른 색의 연한 색부터 진한 색까지 써요. 빨리 칠수록 진해져요."
        default: return "스타일이 정한 색이에요. 빨리 칠수록 차가운 색에서 뜨거운 색으로 달아올라요."
        }
    }

    private var customColor: Binding<Color> {
        Binding {
            Color(nsColor: NSColor(cgColor: .hex(UInt32(model.singleColor))) ?? .systemPink)
        } set: { color in
            guard let c = NSColor(color).usingColorSpace(.deviceRGB) else { return }
            let r = Int((c.redComponent * 255).rounded()), g = Int((c.greenComponent * 255).rounded()), b = Int((c.blueComponent * 255).rounded())
            model.singleColor = (r << 16) | (g << 8) | b
            SettingsPreview.pop()
        }
    }
}

// MARK: - 효과

private struct EffectsPage: View {
    @ObservedObject var model: AppModel

    private var lettersOnly: Bool { model.effectLevel == 0 }

    var body: some View {
        Form {
            Section {
                Picker("효과 단계", selection: $model.effectLevel) {
                    Text("글자만").tag(0)
                    Text("은은하게").tag(1)
                    Text("보통").tag(2)
                    Text("화끈하게").tag(3)
                }
                .pickerStyle(.segmented)
                .onChange(of: model.effectLevel) { SettingsPreview.pop() }
            } footer: {
                Text(levelFooter)
            }

            Section {
                fineSlider("조각 양", value: $model.amountScale, range: 0.2...2.5, format: "%.1f배")
                    .disabled(lettersOnly)
                fineSlider("퍼지는 거리", value: $model.spreadScale, range: 0.5...1.8, format: "%.1f배")
                    .disabled(lettersOnly)
                fineSlider("떠 있는 시간", value: $model.holdTime, range: 0.15...1.0, format: "%.2f초")
                fineSlider("튀어 오르는 높이", value: $model.riseScale, range: 0.4...2.0, format: "%.1f배")
                HStack {
                    Spacer()
                    Button("기본값으로") {
                        model.resetFineTuning()
                        SettingsPreview.pop()
                    }
                }
            } header: {
                Text("세부 조정")
            } footer: {
                Text("효과 단계 위에 곱해져요. 떠 있는 시간은 글자가 터지기 전에 머무는 시간이에요. 고정 위치에서는 이만큼 쉬면 마지막 글자가 저절로 터져요.")
            }

            Section {
                Toggle(isOn: $model.heatEnabled) {
                    Text("빠르게 칠수록 달아오르기")
                    Text("빨리 칠수록 글자가 커지고 색이 뜨거워지고 조각이 늘어나요.")
                }
                .onChange(of: model.heatEnabled) { SettingsPreview.pop() }
                Toggle("Enter: 크게 폭발하며 \"팡!\"", isOn: $model.enterEnabled)
                    .disabled(lettersOnly)
                    .onChange(of: model.enterEnabled) { if model.enterEnabled { SettingsPreview.pop(.enter) } }
                Toggle("지우기: 지운 글자가 커서로 빨려 들어가기", isOn: $model.backspaceEnabled)
                Toggle("스페이스: 커서 양옆으로 물결", isOn: $model.spaceEnabled)
                    .disabled(lettersOnly)
                Toggle("콤보 숫자 (30, 60, 100 콤보마다)", isOn: $model.showsCombo)
                    .disabled(lettersOnly)
                    .onChange(of: model.showsCombo) { if model.showsCombo { SettingsPreview.pop(.combo) } }
            } header: {
                Text("키별 효과")
            } footer: {
                if lettersOnly {
                    Text("'글자만'일 때는 조각, Enter 폭발, 물결, 콤보 숫자가 나오지 않아요.")
                }
            }
        }
    }

    private func fineSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, format: String) -> some View {
        LabeledContent(title) {
            HStack {
                Slider(value: value, in: range)
                    .frame(width: 220)
                    .onChange(of: value.wrappedValue) { SettingsPreview.pop() }
                Text(String(format: format, value.wrappedValue))
                    .monospacedDigit()
                    .frame(width: 52, alignment: .trailing)
            }
        }
    }

    private var levelFooter: String {
        switch model.effectLevel {
        case 0: return "터지는 조각 없이 글자만 떴다가 살짝 커지며 사라져요. 일하면서 조용히 쓰기 좋아요."
        case 1: return "조각 몇 개만 가볍게 터지고, 빨리 쳐도 색이 차분해요."
        case 3: return "처음부터 달아오른 색으로 조각이 넓게 퍼지고, Enter가 크게 터져요."
        default: return "칠수록 점점 달아올라요."
        }
    }
}

// MARK: - 위치

private struct PositionPage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Form {
            Section("글자가 터지는 자리") {
                Picker("", selection: Binding(get: { model.position }, set: { model.choosePosition($0) })) {
                    ForEach(PopPosition.allCases) { position in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(position.longTitle)
                            Text(position.detail).font(.caption).foregroundStyle(.secondary)
                        }
                        .tag(position)
                    }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
                if model.position == .custom {
                    LabeledContent("지금 자리") {
                        HStack {
                            Text("가로 \(Int((model.customSpot.x * 100).rounded()))%, 세로 \(Int((model.customSpot.y * 100).rounded()))%")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Button("자리 옮기기") { SpotEditor.shared.open(model: model) }
                        }
                    }
                }
            }

            Section {
                Picker("띄울 화면", selection: $model.fixedOnMainScreen) {
                    Text("치고 있는 앱 창이 있는 화면").tag(false)
                    Text("주 화면 (메뉴 막대가 있는 화면)").tag(true)
                }
                .disabled(model.position == .caret)
            } header: {
                Text("모니터가 여러 대일 때")
            } footer: {
                Text("아래 가운데·오른쪽 아래·직접 정한 자리에 적용돼요. '커서 옆'은 늘 커서를 따라가요.")
            }

            Section {
                Text("'커서 옆'은 마우스 포인터가 아니라 깜빡이는 텍스트 커서를 따라가요. Chrome이나 일부 Electron 앱처럼 커서 위치를 알려 주지 않는 앱에서는 화면 아래 가운데에 한 줄로 떠요.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - 앱

private struct AppsPage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Form {
            Section {
                if model.excludedApps.isEmpty {
                    Text("아직 없어요. 발표나 화면 공유에 쓰는 앱을 넣어 두면 좋아요.")
                        .foregroundStyle(.secondary)
                }
                ForEach(model.excludedApps, id: \.self) { id in
                    HStack(spacing: 10) {
                        if let icon = model.icon(for: id) {
                            Image(nsImage: icon).resizable().frame(width: 22, height: 22)
                        } else {
                            Image(systemName: "app.dashed").frame(width: 22, height: 22)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(model.displayName(for: id))
                            Text(id).font(.caption).foregroundStyle(.tertiary)
                        }
                        Spacer()
                        Button {
                            model.setExcluded(id, false)
                        } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("다시 켜기")
                    }
                }
            } header: {
                Text("이 앱에서는 끄기")
            }

            Section {
                HStack {
                    Button("앱 추가…") { addFromPanel() }
                    Menu("실행 중인 앱에서 고르기") {
                        ForEach(runningApps, id: \.bundleIdentifier) { app in
                            Button(app.localizedName ?? app.bundleIdentifier ?? "") {
                                if let id = app.bundleIdentifier { model.setExcluded(id, true) }
                            }
                        }
                    }
                    .fixedSize()
                    Spacer()
                }
            } footer: {
                Text("비밀번호 칸에서는 어느 앱이든 저절로 쉬어요. 메뉴에서 지금 쓰는 앱을 바로 끌 수도 있어요.")
            }
        }
    }

    private var runningApps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil
                && $0.bundleIdentifier != Bundle.main.bundleIdentifier
                && !model.excludedApps.contains($0.bundleIdentifier!) }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }

    private func addFromPanel() {
        let panel = NSOpenPanel()
        panel.title = "끌 앱 고르기"
        panel.prompt = "추가"
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK else { return }
        panel.urls.forEach { model.excludeApp(at: $0) }
    }
}

// MARK: - 기록

private struct StatsPage: View {
    @ObservedObject var model: AppModel
    @State private var confirmingClear = false

    private static let keepOptions = [30, 60, 90, 180, 365]

    var body: some View {
        let now = Date()
        let month = model.typingLog.lastDays(30, endingAt: now)
        let week = month.suffix(7)
        let today = month.last?.count ?? 0
        let activeDays = month.filter { $0.count > 0 }
        Form {
            Section {
                HStack(spacing: 10) {
                    tile("오늘", CountFormat.full(today))
                    tile("최근 7일", CountFormat.full(week.reduce(0) { $0 + $1.count }))
                    tile("최근 30일", CountFormat.full(month.reduce(0) { $0 + $1.count }))
                    tile("하루 최고", model.typingLog.best.map { CountFormat.full($0.count) } ?? "0",
                         note: model.typingLog.best.map { Self.dayTitle($0.day) })
                }
                .padding(.vertical, 4)
            } footer: {
                if !activeDays.isEmpty {
                    Text("친 날 하루 평균 \(CountFormat.full(activeDays.reduce(0) { $0 + $1.count } / activeDays.count))타")
                }
            }

            Section("최근 30일") {
                Chart(month, id: \.day) { day in
                    BarMark(
                        x: .value("날짜", day.day, unit: .day),
                        y: .value("타", day.count)
                    )
                    .foregroundStyle(Calendar.current.isDateInToday(day.day) ? Color.accentColor : Color.secondary.opacity(0.45))
                    .cornerRadius(2)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.month(.defaultDigits).day())
                    }
                }
                .frame(height: 150)
                .padding(.vertical, 4)
            }

            Section {
                Toggle(isOn: $model.countingEnabled) {
                    Text("키 수 세기")
                    Text("끄면 새로 세지 않아요. 이미 센 기록은 남아 있어요.")
                }
                Picker("보관 기간", selection: $model.keepDays) {
                    ForEach(Self.keepOptions, id: \.self) { Text("\($0)일").tag($0) }
                }
                HStack {
                    Spacer()
                    Button("기록 모두 지우기…", role: .destructive) { confirmingClear = true }
                }
            } header: {
                Text("기록")
            } footer: {
                Text("날짜별 숫자만 이 Mac에 저장해요(예: 12월 9일 = 3,214타). 어떤 키였는지, 어느 앱이었는지, 몇 시였는지는 남기지 않아요. 비밀번호 칸과 꾹 눌러 반복되는 키는 세지 않아요.")
            }
        }
        .confirmationDialog("기록을 모두 지울까요?", isPresented: $confirmingClear) {
            Button("모두 지우기", role: .destructive) { model.clearLog() }
        } message: {
            Text("지운 기록은 되돌릴 수 없어요.")
        }
    }

    private func tile(_ title: String, _ value: String, note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("타").font(.caption).foregroundStyle(.secondary)
            }
            Text(note ?? " ").font(.caption2).foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))
    }

    /// "2026-12-09" → "12월 9일"
    static func dayTitle(_ key: String) -> String {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return key }
        return "\(parts[1])월 \(parts[2])일"
    }
}

// MARK: - 정보

private enum AboutLinks {
    static let repository = URL(string: "https://github.com/devsehyeon/typepop")!
    static let releases = URL(string: "https://github.com/devsehyeon/typepop/releases")!
}

private struct AboutPage: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var updates = Updates.shared

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        return "버전 \(short)"
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("TypePop").font(.title2.bold())
                        Text("타자를 칠 때마다 방금 친 글자가 팡 터지는 메뉴 막대 앱")
                            .foregroundStyle(.secondary)
                        Text(version).font(.caption).foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 6)
            }

            Section("개인정보") {
                Label("친 내용은 저장하거나 어디로 보내지 않아요. 인터넷에는 새 버전을 확인할 때만 연결해요.", systemImage: "lock.shield")
                Label("오늘 친 키는 날짜별 숫자만 이 Mac에 남겨요.", systemImage: "number")
                Label("비밀번호 칸에서는 아무것도 띄우지 않아요.", systemImage: "key")
                Label("로그에도 키 내용을 남기지 않아요.", systemImage: "doc.text.magnifyingglass")
            }

            Section {
                LabeledContent("새 버전") {
                    if updates.showsControls {
                        Button("업데이트 확인") { updates.checkNow() }
                    } else {
                        Link("릴리스 페이지 열기", destination: AboutLinks.releases)
                    }
                }
                if updates.showsControls {
                    Toggle("자동으로 확인", isOn: $updates.checksAutomatically)
                }
                LabeledContent("소스 코드") {
                    Link("GitHub에서 보기", destination: AboutLinks.repository)
                }
            } header: {
                Text("업데이트")
            } footer: {
                Text(updates.showsControls
                     ? "켜 두면 하루에 한 번 GitHub에서 새 버전을 확인해요. 찾으면 타자를 방해하지 않게 창을 띄우지 않고 메뉴에 알려요. 확인할 때 키 입력이나 기록은 보내지 않아요."
                     : "직접 빌드한 앱은 스스로 업데이트하지 않아요. 새 버전은 릴리스 페이지에서 받을 수 있어요.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Button("처음 안내 다시 보기") {
                        (NSApp.delegate as? AppDelegate)?.showOnboarding()
                    }
                    Spacer()
                }
            }
        }
    }
}

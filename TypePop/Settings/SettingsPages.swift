import AppKit
import Charts
import SwiftUI

/// 설정 창의 페이지 하나. 창 크기는 정해져 있고, 내용이 길면 Form이 스크롤한다.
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
        .scrollContentBackground(.hidden)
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
                    Text("Enable TypePop")
                    Text("When it's off, the menu bar icon dims and nothing pops.")
                }
                Toggle("Open at login", isOn: $model.launchAtLogin)
            }

            Section {
                Toggle("Show today's key count", isOn: $model.showsMenuBarCount)
                Picker("Number format", selection: $model.menuBarCountFull) {
                    Text("Short (12.3K)").tag(false)
                    Text("Full (12,345)").tag(true)
                }
                .disabled(!model.showsMenuBarCount)
                LabeledContent("Preview") {
                    Image(nsImage: MenuBarIcon.image(enabled: true, count: model.menuBarCountText))
                        .renderingMode(.template)
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.06)))
                }
            } header: {
                Text("Menu Bar")
            } footer: {
                Text("Up to 9,999 the full number shows. Past that it shortens to something like 12.3K to save menu bar space. Turning off key counting hides the number too.")
            }

            Section {
                ForEach(Permission.allCases) { permission in
                    LabeledContent {
                        if model.permissions[permission] == true {
                            Label("On", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        } else {
                            Button("Open System Settings") {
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
                    LabeledContent("If you just turned on permissions, reopen the app") {
                        Button("Reopen") { model.relaunch() }
                    }
                }
            } header: {
                Text("Permissions")
            } footer: {
                Text("Turn these on yourself in System Settings › Privacy & Security. Input Monitoring takes effect after you reopen the app.")
            }
        }
    }
}

// MARK: - 모양

private struct LookPage: View {
    @ObservedObject var model: AppModel

    private static let sizes: [(LocalizedStringKey, Double)] = [("Small", 0.72), ("Medium", 1.0), ("Large", 1.35)]
    private static let swatches: [Int] = [0xFF5A7A, 0xFF8A3D, 0xFFC93C, 0x5BC85B, 0x22C3A6, 0x4D8DFF, 0x9D5CFF, 0x2B2D42]

    var body: some View {
        Form {
            Section {
                styleRow("Loud & bouncy", PopStyleID.allCases.filter { !$0.isCalm })
                styleRow("Calm & polished", PopStyleID.allCases.filter(\.isCalm))
            } header: {
                Text("Style")
            } footer: {
                Text(styleFooter)
            }

            Section {
                Picker("Font", selection: $model.fontName) {
                    ForEach(FontCatalog.all) { choice in
                        Text(choice.title).tag(choice.id)
                    }
                }
                .disabled(model.styleID == .pixel)
                .onChange(of: model.fontName) { SettingsPreview.pop() }
                LabeledContent("Sample") {
                    Text("Pop! Type away")
                        .font(previewFont)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Font")
            } footer: {
                Text(model.styleID == .pixel
                     ? "Pixel keeps its own bold gothic that pixelates cleanly. Fonts apply to every style except Pixel."
                     : "Free fonts that macOS provides, mostly Korean typefaces with Latin letters. Fonts missing on this Mac download when you pick them.")
            }

            Section {
                Picker("Color", selection: $model.colorModeID) {
                    Text("Style default").tag("style")
                    Text("Rainbow").tag("rainbow")
                    Text("Single color").tag("single")
                }
                .pickerStyle(.segmented)
                .onChange(of: model.colorModeID) { SettingsPreview.pop() }
                if model.colorModeID == "single" {
                    LabeledContent("Pick") {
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
                Text("Color")
            } footer: {
                Text(colorFooter)
            }

            Section {
                Picker("Backing", selection: $model.plateTone) {
                    Text("None").tag("none")
                    Text("Dark").tag("dark")
                    Text("Light").tag("light")
                }
                .pickerStyle(.segmented)
                .onChange(of: model.plateTone) { SettingsPreview.pop() }
                if model.plateTone != "none" {
                    LabeledContent("Opacity") {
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
                Text("Backing Behind Letters")
            } footer: {
                Text(plateFooter)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                LabeledContent("Letter size") {
                    HStack {
                        Slider(value: $model.glyphScale, in: 0.5...1.8)
                            .frame(width: 220)
                            .onChange(of: model.glyphScale) { SettingsPreview.pop() }
                        Text("\(model.glyphScale, specifier: "%.2f")×")
                            .monospacedDigit()
                            .frame(width: 52, alignment: .trailing)
                    }
                }
                HStack {
                    ForEach(Self.sizes, id: \.1) { item in
                        Button(item.0) { model.glyphScale = item.1 }
                            .controlSize(.small)
                    }
                    Spacer()
                    Button("Preview Pop") { SettingsPreview.pop() }
                }
            } header: {
                Text("Size")
            }
        }
    }

    private func styleRow(_ title: LocalizedStringKey, _ ids: [PopStyleID]) -> some View {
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
        case .sticker: return String(localized: "Chunky sticker letters burst into confetti and stars.")
        case .neon: return String(localized: "Glowing sign letters scatter into glass shards and sparks.")
        case .pixel: return String(localized: "Dot letters crumble into their own pixels.")
        case .terminal: return String(localized: "Phosphor-screen letters glitch, then scatter into code fragments. Press Enter to print a result line.")
        case .glass: return String(localized: "Squishy glass letters bounce off as droplets, and an iridescent ring spreads out.")
        case .gold: return String(localized: "Gold-leaf serif letters catch a glint, then crumble into drifting gold dust.")
        }
    }

    private var previewFont: Font {
        let name = model.fontName.isEmpty || model.styleID == .pixel ? model.styleID.defaultFont : model.fontName
        if name.isEmpty { return .system(size: 24, weight: .heavy, design: .rounded) }
        return .custom(name, size: 24)
    }

    private var plateFooter: String {
        switch model.plateTone {
        case "dark": return String(localized: "Puts a dark translucent backing behind each letter, so letters stay crisp on light screens.")
        case "light": return String(localized: "Puts a light translucent backing behind each letter, so letters stay crisp on dark screens.")
        default: return String(localized: "If letters get lost against the screen, try a backing. It pops up and fades with each letter.")
        }
    }

    private var colorFooter: String {
        switch model.colorModeID {
        case "rainbow": return String(localized: "Each letter picks one of the style's colors.")
        case "single": return String(localized: "Uses shades of your color, from light to deep. The faster you type, the deeper it gets.")
        default: return String(localized: "The style's own colors. The faster you type, the more they heat up from cool to hot.")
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
                Picker("Effect level", selection: $model.effectLevel) {
                    Text("Letters only").tag(0)
                    Text("Subtle").tag(1)
                    Text("Normal").tag(2)
                    Text("Wild").tag(3)
                }
                .pickerStyle(.segmented)
                .onChange(of: model.effectLevel) { SettingsPreview.pop() }
            } footer: {
                Text(levelFooter)
            }

            Section {
                fineSlider("Particle amount", value: $model.amountScale, range: 0.2...2.5) { Text("\($0, specifier: "%.1f")×") }
                    .disabled(lettersOnly)
                fineSlider("Spread", value: $model.spreadScale, range: 0.5...1.8) { Text("\($0, specifier: "%.1f")×") }
                    .disabled(lettersOnly)
                fineSlider("Hang time", value: $model.holdTime, range: 0.15...1.0) { Text("\($0, specifier: "%.2f")s") }
                fineSlider("Rise height", value: $model.riseScale, range: 0.4...2.0) { Text("\($0, specifier: "%.1f")×") }
                HStack {
                    Spacer()
                    Button("Reset to Defaults") {
                        model.resetFineTuning()
                        SettingsPreview.pop()
                    }
                }
            } header: {
                Text("Fine-Tuning")
            } footer: {
                Text("These multiply on top of the effect level. Hang time is how long a letter lingers before it bursts. In a fixed spot, pausing this long pops the last letter on its own.")
            }

            Section {
                Toggle(isOn: $model.heatEnabled) {
                    Text("Heat up as you type faster")
                    Text("The faster you type, the bigger the letters, the hotter the colors, and the more particles.")
                }
                .onChange(of: model.heatEnabled) { SettingsPreview.pop() }
                Toggle("Enter: a big \"POP!\" explosion", isOn: $model.enterEnabled)
                    .disabled(lettersOnly)
                    .onChange(of: model.enterEnabled) { if model.enterEnabled { SettingsPreview.pop(.enter) } }
                Toggle("Delete: erased letters get sucked into the cursor", isOn: $model.backspaceEnabled)
                Toggle("Space: a ripple on both sides of the cursor", isOn: $model.spaceEnabled)
                    .disabled(lettersOnly)
                Toggle("Combo counter (at 30, 60, 100)", isOn: $model.showsCombo)
                    .disabled(lettersOnly)
                    .onChange(of: model.showsCombo) { if model.showsCombo { SettingsPreview.pop(.combo) } }
            } header: {
                Text("Per-Key Effects")
            } footer: {
                if lettersOnly {
                    Text("In Letters only, particles, the Enter explosion, ripples, and the combo counter are off.")
                }
            }
        }
    }

    private func fineSlider(_ title: LocalizedStringKey, value: Binding<Double>, range: ClosedRange<Double>,
                            label: (Double) -> Text) -> some View {
        LabeledContent(title) {
            HStack {
                Slider(value: value, in: range)
                    .frame(width: 220)
                    .onChange(of: value.wrappedValue) { SettingsPreview.pop() }
                label(value.wrappedValue)
                    .monospacedDigit()
                    .frame(width: 52, alignment: .trailing)
            }
        }
    }

    private var levelFooter: String {
        switch model.effectLevel {
        case 0: return String(localized: "Letters appear, grow a little, and fade, with no particles. Good for quiet work.")
        case 1: return String(localized: "Just a few light particles, and colors stay calm even when you type fast.")
        case 3: return String(localized: "Starts out hot, particles spread wide, and Enter goes off big.")
        default: return String(localized: "Heats up the more you type.")
        }
    }
}

// MARK: - 위치

private struct PositionPage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Form {
            Section("Where Letters Pop") {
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
                    LabeledContent("Current spot") {
                        HStack {
                            Text("X \(Int((model.customSpot.x * 100).rounded()))%, Y \(Int((model.customSpot.y * 100).rounded()))%")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Button("Move Spot") { SpotEditor.shared.open(model: model) }
                        }
                    }
                }
            }

            Section {
                Picker("Show on", selection: $model.fixedOnMainScreen) {
                    Text("The display with the app you're typing in").tag(false)
                    Text("Main display (the one with the menu bar)").tag(true)
                }
                .disabled(model.position == .caret)
            } header: {
                Text("With Multiple Displays")
            } footer: {
                Text("Applies to bottom center, bottom right, and custom spot. Next to cursor always follows the cursor.")
            }

            Section {
                Text("Next to cursor follows the blinking text cursor, not the mouse pointer. In apps that don't report their cursor position, like Chrome and some Electron apps, letters pop in a line at the bottom center of the screen.")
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
                    Text("None yet. Add the apps you present or share your screen with.")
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
                        .help("Turn back on")
                    }
                }
            } header: {
                Text("Turn Off in These Apps")
            }

            Section {
                HStack {
                    Button("Add App…") { addFromPanel() }
                    Menu("Choose from Running Apps") {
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
                Text("TypePop rests on its own in password fields, in any app. You can also turn it off for the current app from the menu.")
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
        panel.title = String(localized: "Choose Apps to Turn Off")
        panel.prompt = String(localized: "Add")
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
                    tile("Today", CountFormat.full(today))
                    tile("Last 7 days", CountFormat.full(week.reduce(0) { $0 + $1.count }))
                    tile("Last 30 days", CountFormat.full(month.reduce(0) { $0 + $1.count }))
                    tile("Best day", model.typingLog.best.map { CountFormat.full($0.count) } ?? "0",
                         note: model.typingLog.best.map { Self.dayTitle($0.day) })
                }
                .padding(.vertical, 4)
            } footer: {
                if !activeDays.isEmpty {
                    Text("Average on days you typed: \(CountFormat.full(activeDays.reduce(0) { $0 + $1.count } / activeDays.count)) keys")
                }
            }

            Section("Last 30 days") {
                Chart(month, id: \.day) { day in
                    BarMark(
                        x: .value("Date", day.day, unit: .day),
                        y: .value("Keys", day.count)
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
                    Text("Count keys")
                    Text("When it's off, nothing new is counted. Your existing history stays.")
                }
                Picker("Keep history for", selection: $model.keepDays) {
                    ForEach(Self.keepOptions, id: \.self) { Text("\($0) days").tag($0) }
                }
                HStack {
                    Spacer()
                    Button("Clear All History…", role: .destructive) { confirmingClear = true }
                }
            } header: {
                Text("History")
            } footer: {
                Text("Only one number per day is saved, on this Mac (for example, Dec 9 = 3,214 keys). Which keys, which app, and what time are never recorded. Password fields and held-down repeating keys aren't counted.")
            }
        }
        .confirmationDialog("Clear all history?", isPresented: $confirmingClear) {
            Button("Clear All", role: .destructive) { model.clearLog() }
        } message: {
            Text("This can't be undone.")
        }
    }

    private func tile(_ title: LocalizedStringKey, _ value: String, note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("keys").font(.caption).foregroundStyle(.secondary)
            }
            Text(note ?? " ").font(.caption2).foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))
    }

    /// "2026-12-09" → "12월 9일" / "Dec 9" (앱 언어를 따른다)
    static func dayTitle(_ key: String) -> String {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return key }
        let formatter = DateFormatter()
        formatter.locale = AppLanguage.locale
        formatter.setLocalizedDateFormatFromTemplate("MMMd")
        return formatter.string(from: date)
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
        return String(localized: "Version \(short)")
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
                        Text("A menu bar app that pops every letter you type")
                            .foregroundStyle(.secondary)
                        Text(version).font(.caption).foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 6)
            }

            Section("Privacy") {
                Label("What you type is never stored or sent anywhere. TypePop goes online only to check for new versions.", systemImage: "lock.shield")
                Label("Only a daily key count is kept, on this Mac.", systemImage: "number")
                Label("Nothing pops in password fields.", systemImage: "key")
                Label("Keystrokes never go into logs either.", systemImage: "doc.text.magnifyingglass")
            }

            Section {
                LabeledContent("New version") {
                    if updates.showsControls {
                        Button("Check for Updates") { updates.checkNow() }
                    } else {
                        Link("Open Releases Page", destination: AboutLinks.releases)
                    }
                }
                if updates.showsControls {
                    Toggle("Check automatically", isOn: $updates.checksAutomatically)
                }
                LabeledContent("Source code") {
                    Link("View on GitHub", destination: AboutLinks.repository)
                }
            } header: {
                Text("Updates")
            } footer: {
                Text(updates.showsControls
                     ? "When on, TypePop checks GitHub for a new version once a day. If it finds one, it tells you in the menu instead of opening a window that would interrupt your typing. No keystrokes or history are sent when checking."
                     : "Apps you build yourself don't update on their own. Get new versions from the Releases page.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Button("Show Welcome Guide Again") {
                        (NSApp.delegate as? AppDelegate)?.showOnboarding()
                    }
                    Spacer()
                }
            }
        }
    }
}

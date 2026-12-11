// TypePop 소개 영상 합치기 (Screen Studio 풍): 실제 화면 녹화(build/promo/real/*.mp4, record-real.sh)에서 창만 잘라
// 파스텔 배경 위에 띄우고, 입력하는 자리를 따라 카메라가 부드럽게 다가간다. 자막은 아래 한 줄, 끝 화면 하나.
// 메뉴 막대의 TypePop 항목은 화면에서의 실제 자리(창 위 오른쪽)에 그대로 두고, 카메라가 올라가서 보여 준다.
// ffmpeg 없이 AVFoundation만 쓴다. 소리는 넣지 않는다.
//
// 빌드와 실행 (저장소 맨 위에서):
//   swiftc -O -suppress-warnings -o build/promo/compose design/promo/compose.swift
//   build/promo/compose                       16:9(X·README)와 4:5(Threads) 두 편을 build/promo/에 쓴다
//   build/promo/compose wide|tall [out.mp4]   한 편만
//   build/promo/compose --still wide 12.3 a.png  그 시각의 한 프레임만 그림으로 (점검용)
//   PROMO_LANG=en build/promo/compose         영어판 (build/promo/real-en 녹화, typepop-intro-en-*.mp4)
import AppKit
import AVFoundation
import CoreText

// MARK: 설정

let fps: Int32 = 60
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let english = ProcessInfo.processInfo.environment["PROMO_LANG"] == "en"
let real = root.appendingPathComponent(english ? "build/promo/real-en" : "build/promo/real")
/// 한국어판과 영어판 문구
func tr(_ ko: String, _ en: String) -> String { english ? en : ko }

/// 녹화 안에서 창 자리 (record-real.sh의 WIN, pt). 녹화는 2배 해상도다.
let window = CGRect(x: 406, y: 130, width: 700, height: 700)
let windowRadius: CGFloat = 16
let pixelScale: CGFloat = 2

/// 창과 메뉴 막대 항목이 다 보이는 자리
let overview = CGRect(x: 360, y: -36, width: 792, height: 900)
/// 창만 꽉 차게
let fullWindow = window.insetBy(dx: -34, dy: -34)

struct Move {
    var at: Double
    var duration: Double
    var rect: CGRect
}

enum Content {
    case clip(name: String, from: Double, to: Double, camera: CGRect, moves: [Move], masks: [CGRect])
    case ending
}

struct Segment {
    var content: Content
    var duration: Double
    var caption: String?
}

/// masks: 앞 장면에서 남은 글자처럼 녹화에 끼어든 것을 바로 옆 배경색으로 덮을 자리 (pt)
func clip(_ name: String, _ a: Double, _ b: Double, camera: CGRect, _ moves: [Move] = [], masks: [CGRect] = [], caption: String?) -> Segment {
    Segment(content: .clip(name: name, from: a, to: b, camera: camera, moves: moves, masks: masks), duration: b - a, caption: caption)
}

func rect(cx: CGFloat, cy: CGFloat, w: CGFloat, h: CGFloat) -> CGRect { CGRect(x: cx - w / 2, y: cy - h / 2, width: w, height: h) }

// 메모(TextEdit) 장면: 가운데 정렬로 친 줄과 그 위로 터지는 글자
let comboLine = rect(cx: 756, cy: 420, w: 480, h: 360)
let styleLine = rect(cx: 756, cy: 370, w: 420, h: 330)
/// 메뉴 막대 항목과 창 위 오른쪽이 같이 보이는 자리
let menubarView = CGRect(x: 640, y: -46, width: 560, height: 546)
/// 콤보가 한창일 때: 창 너비가 다 들어오되 터지는 글자는 크게
let comboWide = rect(cx: 756, cy: 390, w: 620, h: 520)

let koreanTimeline: [Segment] = [
    // 1. 콤보: 줄 가까이에서 시작해 터질수록 물러나고, 끝에 메뉴 막대로 올라가 오른 숫자를 보여 준다.
    clip("combo", 1.0, 5.6, camera: comboLine, [
        Move(at: 0.6, duration: 1.6, rect: comboWide),
        Move(at: 3.45, duration: 0.8, rect: menubarView),
    ], caption: "타자 칠 때마다 글자가 팡"),
    // 2. 구글 검색창: 검색창 가까이에서 한글이 조합되는 걸 보고, Enter 뒤 물러나 결과와 메뉴 막대 숫자를 본다.
    clip("google", 0.8, 7.6, camera: rect(cx: 560, cy: 400, w: 420, h: 340), [
        Move(at: 5.15, duration: 0.7, rect: fullWindow),
        Move(at: 5.95, duration: 0.65, rect: menubarView),
    ], caption: "구글 검색창에서도, 한글 조합 그대로"),
    // 3. 스타일 6가지: 같은 자리에서 스타일만 바뀐다.
    clip("style-sticker", 0.95, 1.95, camera: styleLine, caption: "스타일 6가지 · 스티커"),
    clip("style-neon", 0.95, 1.95, camera: styleLine, caption: "스타일 6가지 · 네온"),
    clip("style-pixel", 0.95, 1.95, camera: styleLine, caption: "스타일 6가지 · 픽셀"),
    clip("style-terminal", 0.95, 1.95, camera: styleLine, caption: "스타일 6가지 · 터미널"),
    clip("style-glass", 0.95, 1.95, camera: styleLine, caption: "스타일 6가지 · 글래스"),
    clip("style-gold", 0.95, 1.95, camera: styleLine, caption: "스타일 6가지 · 골드"),
    // 4. 고정 위치: 글은 위에서 치는데 글자는 오른쪽 아래 한 자리에서만 터진다.
    clip("spot", 1.05, 4.3, camera: rect(cx: 770, cy: 488, w: 640, h: 590), caption: "자리를 고정하면 그곳에서만"),
    // 5. 비밀번호 칸
    clip("password", 0.8, 4.5, camera: rect(cx: 756, cy: 505, w: 560, h: 470), caption: "비밀번호 칸에서는 아무것도 안 떠요"),
    Segment(content: .ending, duration: 3.4, caption: nil),
]

/// 영어판: 터미널 장면이 들어가고, 콤보는 문장 하나를 두 줄로 빠르게 친다.
let terminalLine = rect(cx: 600, cy: 450, w: 360, h: 300)
let englishTimeline: [Segment] = [
    clip("combo", 1.0, 6.9, camera: comboLine, [
        Move(at: 0.8, duration: 1.4, rect: comboWide),
        Move(at: 4.6, duration: 0.7, rect: menubarView),
    ], caption: "Every keystroke goes pop"),
    clip("terminal", 1.0, 5.3, camera: terminalLine, caption: "Right in your terminal"),
    clip("google", 0.8, 7.6, camera: rect(cx: 560, cy: 400, w: 420, h: 340), [
        Move(at: 5.6, duration: 0.7, rect: fullWindow),
    ], caption: "Anywhere you type"),
    clip("style-sticker", 0.95, 1.85, camera: styleLine, caption: "6 styles · Sticker"),
    clip("style-neon", 0.95, 1.85, camera: styleLine, caption: "6 styles · Neon"),
    clip("style-pixel", 0.95, 1.85, camera: styleLine, caption: "6 styles · Pixel"),
    clip("style-terminal", 0.95, 1.85, camera: styleLine, caption: "6 styles · Terminal"),
    clip("style-glass", 0.95, 1.85, camera: styleLine, caption: "6 styles · Glass"),
    clip("style-gold", 0.95, 1.85, camera: styleLine, caption: "6 styles · Gold"),
    clip("spot", 1.0, 3.9, camera: rect(cx: 770, cy: 488, w: 640, h: 590), caption: "Or pin it to one spot"),
    clip("password", 0.8, 4.3, camera: rect(cx: 756, cy: 505, w: 560, h: 470), caption: "Nothing pops in password fields"),
    Segment(content: .ending, duration: 3.2, caption: nil),
]

// 맨 위 코드는 위에서부터 차례로 값을 만들어서, 두 장면표를 다 만든 뒤에 고른다.
let timeline: [Segment] = english ? englishTimeline : koreanTimeline

/// 장면마다 메뉴 막대 항목 자리 (record-real.sh가 meta.txt에 남긴다). 없으면 그 장면에선 그리지 않는다.
let menubarFrames: [String: CGRect] = {
    var out: [String: CGRect] = [:]
    let text = (try? String(contentsOf: real.appendingPathComponent("meta.txt"), encoding: .utf8)) ?? ""
    for line in text.split(separator: "\n") {
        let parts = line.split(separator: " ")
        guard parts.count == 2, let eq = parts[1].firstIndex(of: "=") else { continue }
        let n = parts[1][parts[1].index(after: eq)...].split(separator: ",").compactMap { Double($0) }
        if n.count == 4 { out[String(parts[0])] = CGRect(x: n[0], y: n[1], width: n[2], height: n[3]) }
    }
    return out
}()

// MARK: 색과 글꼴

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
let backdrop = [rgb(1.00, 0.86, 0.78), rgb(0.98, 0.80, 0.86), rgb(0.84, 0.82, 0.98)]
let ink = rgb(0.12, 0.12, 0.14)
func sans(_ size: CGFloat, _ weight: String = "Bold") -> NSFont {
    NSFont(name: "AppleSDGothicNeo-\(weight)", size: size) ?? .boldSystemFont(ofSize: size)
}
func mono(_ size: CGFloat) -> NSFont { .monospacedSystemFont(ofSize: size, weight: .semibold) }

// MARK: 움직임

func clamp(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(max(x, a), b) }
func easeOut(_ x: Double) -> Double { let t = clamp(x); return 1 - pow(1 - t, 3) }
func easeInOut(_ x: Double) -> Double { let t = clamp(x); return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2 }

// MARK: 녹화 읽기

/// 녹화 파일에서 원하는 시각의 프레임을 차례로 꺼낸다. 화면이 바뀔 때만 프레임이 있어서(가변 프레임) 그 시각 바로 앞의 프레임을 쓴다.
final class ClipReader {
    private let reader: AVAssetReader
    private let output: AVAssetReaderTrackOutput
    private var current: CGImage?
    private var pending: (time: Double, image: CGImage)?
    private var finished = false
    private let origin: Double

    init(name: String) throws {
        let asset = AVURLAsset(url: real.appendingPathComponent("\(name).mp4"))
        let track = asset.tracks(withMediaType: .video)[0]
        origin = track.timeRange.start.seconds
        reader = try AVAssetReader(asset: asset)
        output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        ])
        reader.add(output)
        reader.startReading()
    }

    func frame(at time: Double) -> CGImage? {
        while !finished {
            if pending == nil {
                guard let sample = output.copyNextSampleBuffer(), let buffer = CMSampleBufferGetImageBuffer(sample) else {
                    finished = true
                    break
                }
                pending = (CMSampleBufferGetPresentationTimeStamp(sample).seconds - origin, Self.image(buffer))
            }
            guard let next = pending, next.time <= time else { break }
            current = next.image
            pending = nil
        }
        return current
    }

    private static func image(_ buffer: CVPixelBuffer) -> CGImage {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: CVPixelBufferGetWidth(buffer),
                            height: CVPixelBufferGetHeight(buffer), bitsPerComponent: 8,
                            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        return ctx.makeImage()!
    }
}

// MARK: 화면 비율

struct Format {
    var name: String
    var width: Int
    var height: Int
    /// 자막 줄을 위해 아래에 남겨 둘 높이 (카메라가 쓰는 영역에서 뺀다)
    var captionSpace: CGFloat
    var captionSize: CGFloat
}

let wide = Format(name: "16x9", width: 1920, height: 1080, captionSpace: 120, captionSize: 40)
let tall = Format(name: "4x5", width: 1080, height: 1350, captionSpace: 170, captionSize: 44)

// MARK: 카메라

struct Camera {
    var center: CGPoint
    var scale: CGFloat

    static func fit(_ r: CGRect, _ f: Format) -> Camera {
        let area = CGSize(width: CGFloat(f.width), height: CGFloat(f.height) - f.captionSpace)
        let scale = min(area.width / r.width, area.height / r.height)
        // 창보다 작게 다가간 장면에서 세로로 남는 자리는 아래로 보낸다. 위로 보내면 4:5에서 창 위쪽 도구 막대가 끼어든다.
        let spare = area.height / scale - r.height
        let cy = r.height < window.height && spare > 0 ? r.midY + spare / 2 : r.midY
        return Camera(center: CGPoint(x: r.midX, y: cy), scale: scale)
    }

    static func mix(_ a: Camera, _ b: Camera, _ t: Double) -> Camera {
        let k = CGFloat(easeInOut(t))
        return Camera(center: CGPoint(x: a.center.x + (b.center.x - a.center.x) * k, y: a.center.y + (b.center.y - a.center.y) * k),
                      scale: a.scale * pow(b.scale / a.scale, k))
    }

    /// pt → 프레임 픽셀 (위가 0)
    func apply(_ ctx: CGContext, _ f: Format) {
        ctx.translateBy(x: CGFloat(f.width) / 2, y: (CGFloat(f.height) - f.captionSpace) / 2 + 6)
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: -center.x, y: -center.y)
    }
}

func camera(start: CGRect, moves: [Move], t: Double, _ f: Format) -> Camera {
    var cam = Camera.fit(start, f)
    for m in moves {
        let target = Camera.fit(m.rect, f)
        if t >= m.at + m.duration { cam = target; continue }
        if t > m.at { cam = Camera.mix(cam, target, (t - m.at) / m.duration) }
        break
    }
    return cam
}

// MARK: 그리기 (위가 0인 좌표)

final class Canvas {
    let ctx: CGContext
    let f: Format
    init(_ ctx: CGContext, _ f: Format) {
        self.ctx = ctx
        self.f = f
        ctx.translateBy(x: 0, y: CGFloat(f.height))
        ctx.scaleBy(x: 1, y: -1)
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    }

    func image(_ image: CGImage, in rect: CGRect) {
        ctx.saveGState()
        ctx.translateBy(x: rect.minX, y: rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(origin: .zero, size: rect.size))
        ctx.restoreGState()
    }

    func text(_ string: String, font: NSFont, color: CGColor, center p: CGPoint, alpha: CGFloat = 1) {
        let ns = NSColor(cgColor: color)!
        let s = NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: ns.withAlphaComponent(ns.alphaComponent * alpha)])
        let size = s.size()
        s.draw(at: CGPoint(x: p.x - size.width / 2, y: p.y - size.height / 2))
    }

    func textSize(_ string: String, font: NSFont) -> CGSize { NSAttributedString(string: string, attributes: [.font: font]).size() }

    func rounded(_ rect: CGRect, _ r: CGFloat, fill: CGColor) {
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
        ctx.setFillColor(fill)
        ctx.fillPath()
    }

    func background() {
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: backdrop as CFArray, locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: CGFloat(f.width), y: CGFloat(f.height)), options: [])
    }
}

func crop(_ frame: CGImage, _ r: CGRect) -> CGImage? {
    frame.cropping(to: CGRect(x: r.minX * pixelScale, y: r.minY * pixelScale, width: r.width * pixelScale, height: r.height * pixelScale))
}

/// 카메라 공간(pt)에서 창과 메뉴 막대 항목을 그린다.
/// 녹화 프레임에서 한 점(pt)의 색
func pixel(_ frame: CGImage, at p: CGPoint) -> CGColor {
    guard let one = frame.cropping(to: CGRect(x: p.x * pixelScale, y: p.y * pixelScale, width: 1, height: 1)) else { return rgb(1, 1, 1) }
    var data = [UInt8](repeating: 255, count: 4)
    let ctx = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(one, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    return rgb(CGFloat(data[0]) / 255, CGFloat(data[1]) / 255, CGFloat(data[2]) / 255)
}

func drawScreen(_ c: Canvas, _ frame: CGImage, menubar: CGRect?, masks: [CGRect] = []) {
    let path = CGPath(roundedRect: window, cornerWidth: windowRadius, cornerHeight: windowRadius, transform: nil)
    c.ctx.saveGState()
    c.ctx.setShadow(offset: CGSize(width: 0, height: 18), blur: 46, color: rgb(0.35, 0.15, 0.25, 0.28))
    c.ctx.addPath(path)
    c.ctx.setFillColor(rgb(1, 1, 1))
    c.ctx.fillPath()
    c.ctx.restoreGState()
    if let img = crop(frame, window) {
        c.ctx.saveGState()
        c.ctx.addPath(path)
        c.ctx.clip()
        c.image(img, in: window)
        for m in masks {
            c.ctx.setFillColor(pixel(frame, at: CGPoint(x: m.minX - 4, y: m.midY)))
            c.ctx.fill(m)
        }
        c.ctx.restoreGState()
    }
    // 메뉴 막대 항목: 실제 자리에 메뉴 막대 조각처럼 둔다.
    if let item = menubar, let img = crop(frame, CGRect(x: item.minX + 2, y: 3, width: item.width - 4, height: 27)) {
        let r = CGRect(x: item.minX + 2, y: 3, width: item.width - 4, height: 27)
        let pill = r.insetBy(dx: -10, dy: -5)
        c.ctx.saveGState()
        c.ctx.setShadow(offset: CGSize(width: 0, height: 8), blur: 22, color: rgb(0.2, 0.05, 0.15, 0.3))
        c.rounded(pill, pill.height / 2, fill: rgb(0.06, 0.06, 0.07))
        c.ctx.restoreGState()
        c.image(img, in: r)
        c.text(tr("메뉴 막대", "Menu bar"), font: sans(13, "SemiBold"), color: rgb(0.25, 0.18, 0.22, 0.75), center: CGPoint(x: pill.minX - 38, y: pill.midY))
    }
}

/// 아래 한 줄 자막
func drawCaption(_ c: Canvas, _ text: String, alpha: CGFloat) {
    guard alpha > 0.01 else { return }
    let font = sans(c.f.captionSize, "Bold")
    let size = c.textSize(text, font: font)
    let h = c.f.captionSize * 1.9
    let y = CGFloat(c.f.height) - c.f.captionSpace / 2 - h / 2 - 8
    let pill = CGRect(x: CGFloat(c.f.width) / 2 - size.width / 2 - h * 0.55, y: y, width: size.width + h * 1.1, height: h)
    c.ctx.saveGState()
    c.ctx.setAlpha(alpha)
    c.ctx.setShadow(offset: CGSize(width: 0, height: 8), blur: 24, color: rgb(0.3, 0.1, 0.2, 0.18))
    c.rounded(pill, h / 2, fill: rgb(1, 1, 1, 0.92))
    c.ctx.restoreGState()
    c.text(text, font: font, color: ink, center: CGPoint(x: pill.midX, y: pill.midY + 1), alpha: alpha)
}

let appIcon: CGImage = {
    let src = CGImageSourceCreateWithURL(root.appendingPathComponent("docs/images/icon.png") as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(src, 0, nil)!
}()

func drawEnding(_ c: Canvas, t: Double) {
    let W = CGFloat(c.f.width), H = CGFloat(c.f.height)
    let unit = min(W, H) / 1080
    func k(_ delay: Double) -> (CGFloat, CGFloat) {
        let e = easeOut((t - delay) / 0.45)
        return (CGFloat(e), CGFloat((1 - e) * 16) * unit)
    }
    let cy = H / 2 - 40 * unit
    var (a, dy) = k(0)
    c.ctx.saveGState()
    c.ctx.setAlpha(a)
    c.ctx.setShadow(offset: CGSize(width: 0, height: 16 * unit), blur: 40 * unit, color: rgb(0.4, 0.1, 0.2, 0.3))
    let s = 210 * unit
    c.image(appIcon, in: CGRect(x: W / 2 - s / 2, y: cy - 250 * unit + dy, width: s, height: s))
    c.ctx.restoreGState()
    (a, dy) = k(0.1)
    c.text("TypePop", font: sans(104 * unit, "Bold"), color: ink, center: CGPoint(x: W / 2, y: cy + 30 * unit + dy), alpha: a)
    (a, dy) = k(0.2)
    c.text(tr("타자 칠 때마다 글자가 팡 터지는 macOS 앱", "Every letter you type pops on your Mac"), font: sans(38 * unit, "Medium"), color: rgb(0.2, 0.2, 0.24),
           center: CGPoint(x: W / 2, y: cy + 120 * unit + dy), alpha: a)
    (a, dy) = k(0.3)
    c.text(tr("무료 · 오픈소스 (MIT) · macOS 14 이상", "Free · Open source (MIT) · macOS 14+"), font: sans(32 * unit, "SemiBold"), color: rgb(0.35, 0.3, 0.36),
           center: CGPoint(x: W / 2, y: cy + 182 * unit + dy), alpha: a)
    (a, dy) = k(0.42)
    let url = "github.com/devsehyeon/typepop"
    let font = mono(36 * unit)
    let size = c.textSize(url, font: font)
    let pill = CGRect(x: W / 2 - size.width / 2 - 34 * unit, y: cy + 250 * unit + dy, width: size.width + 68 * unit, height: 76 * unit)
    c.ctx.saveGState()
    c.ctx.setAlpha(a)
    c.rounded(pill, pill.height / 2, fill: rgb(0.1, 0.1, 0.12))
    c.ctx.restoreGState()
    c.text(url, font: font, color: rgb(1, 1, 1), center: CGPoint(x: pill.midX, y: pill.midY), alpha: a)
}

// MARK: 한 프레임

final class Renderer {
    let f: Format
    var readers: [Int: ClipReader] = [:]
    let starts: [Double]
    let total: Double

    init(_ f: Format) {
        self.f = f
        var acc = 0.0
        starts = timeline.map { s in defer { acc += s.duration }; return acc }
        total = acc
    }

    func render(_ c: Canvas, time: Double) {
        c.background()
        guard let index = starts.lastIndex(where: { $0 <= time + 1e-9 }) else { return }
        let seg = timeline[index]
        let t = time - starts[index]
        switch seg.content {
        case let .clip(name, from, _, start, moves, masks):
            if readers[index] == nil { readers[index] = try! ClipReader(name: name) }
            if let frame = readers[index]!.frame(at: from + t) {
                c.ctx.saveGState()
                camera(start: start, moves: moves, t: t, f).apply(c.ctx, f)
                drawScreen(c, frame, menubar: menubarFrames[name], masks: masks)
                c.ctx.restoreGState()
            }
            if let caption = seg.caption {
                // 같은 앞부분(예: '스타일 6가지')이 이어지면 자막 상자는 그대로 두고 글만 바뀐다.
                let prev = index > 0 ? timeline[index - 1].caption : nil
                let next = index + 1 < timeline.count ? timeline[index + 1].caption : nil
                let family = { (s: String?) in s?.components(separatedBy: " · ").first }
                let fadeIn = family(prev) == family(caption) || index == 0 ? 1 : easeOut(t / 0.25)
                let fadeOut = family(next) == family(caption) ? 1 : clamp((seg.duration - t) / 0.15)
                drawCaption(c, caption, alpha: CGFloat(fadeIn * fadeOut))
            }
        case .ending:
            drawEnding(c, t: t)
        }
    }
}

func bitmapContext(_ f: Format, data: UnsafeMutableRawPointer? = nil, bytesPerRow: Int = 0) -> CGContext {
    CGContext(data: data, width: f.width, height: f.height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
              space: CGColorSpace(name: CGColorSpace.sRGB)!,
              bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
}

func write(_ f: Format, to url: URL) {
    let renderer = Renderer(f)
    try? FileManager.default.removeItem(at: url)
    let writer = try! AVAssetWriter(outputURL: url, fileType: .mp4)
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: f.width, AVVideoHeightKey: f.height,
        AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: 16_000_000,
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
            AVVideoMaxKeyFrameIntervalKey: 120,
        ],
        AVVideoColorPropertiesKey: [
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ],
    ])
    input.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: f.width, kCVPixelBufferHeightKey as String: f.height,
    ])
    writer.add(input)
    writer.startWriting()
    writer.startSession(atSourceTime: .zero)
    let frameCount = Int((renderer.total * Double(fps)).rounded())
    for i in 0..<frameCount {
        while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &buffer)
        guard let buffer else { fatalError("버퍼를 못 만듦") }
        CVPixelBufferLockBaseAddress(buffer, [])
        autoreleasepool {
            let ctx = bitmapContext(f, data: CVPixelBufferGetBaseAddress(buffer), bytesPerRow: CVPixelBufferGetBytesPerRow(buffer))
            renderer.render(Canvas(ctx, f), time: Double(i) / Double(fps))
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: fps))
    }
    input.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    print(writer.status == .completed ? "저장: \(url.path) (\(String(format: "%.1f", renderer.total))초)" : "실패: \(String(describing: writer.error))")
}

// MARK: 실행

let args = Array(CommandLine.arguments.dropFirst())
func format(_ name: String) -> Format { name == "tall" ? tall : wide }

if args.first == "--still" {
    let f = format(args[1])
    let time = Double(args[2])!
    let ctx = bitmapContext(f)
    Renderer(f).render(Canvas(ctx, f), time: time)
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: args[3]) as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(dest)
    exit(0)
}

if let name = args.first {
    let f = format(name)
    write(f, to: URL(fileURLWithPath: args.count > 1 ? args[1] : "build/promo/typepop-intro\(english ? "-en" : "")-\(f.name).mp4"))
} else {
    for f in [wide, tall] { write(f, to: URL(fileURLWithPath: "build/promo/typepop-intro\(english ? "-en" : "")-\(f.name).mp4")) }
}

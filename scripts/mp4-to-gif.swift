import AVFoundation
import ImageIO
import UniformTypeIdentifiers
// 녹화한 mp4를 README용 GIF로 바꾼다. ffmpeg 없이 macOS 기본 기능(AVFoundation, ImageIO)만 쓴다.
// swift scripts/mp4-to-gif.swift <in.mp4> <out.gif> <가로 px> <초당 장수> [시작 초] [길이 초] [자르기 x,y,w,h (원본 픽셀)]
// README의 GIF: swift scripts/mp4-to-gif.swift demo.mp4 docs/images/demo.gif 760 20 0 99 0,180,1280,900
let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let width = Double(a[3])!, fps = Double(a[4])!
let start = a.count > 5 ? Double(a[5])! : 0
let total = try await asset.load(.duration).seconds
let dur = a.count > 6 ? min(Double(a[6])!, total - start) : total - start
let track = try await asset.loadTracks(withMediaType: .video).first!
let size = try await track.load(.naturalSize)
let gen = AVAssetImageGenerator(asset: asset)
gen.appliesPreferredTrackTransform = true
gen.requestedTimeToleranceBefore = .zero; gen.requestedTimeToleranceAfter = .zero
let crop: CGRect? = a.count > 7 ? { let v = a[7].split(separator: ",").map { Double($0)! }; return CGRect(x: v[0], y: v[1], width: v[2], height: v[3]) }() : nil
let n = Int(dur * fps)
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[2]) as CFURL, UTType.gif.identifier as CFString, n, nil)!
CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
let frameProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1.0 / fps, kCGImagePropertyGIFUnclampedDelayTime: 1.0 / fps]] as CFDictionary
for i in 0..<n {
    let t = CMTime(seconds: start + Double(i) / fps, preferredTimescale: 600)
    var (img, _) = try await gen.image(at: t)
    if let crop { img = img.cropping(to: crop)! }
    let outW = Int(width), outH = Int(width * Double(img.height) / Double(img.width))
    let ctx = CGContext(data: nil, width: outW, height: outH, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: outW, height: outH))
    CGImageDestinationAddImage(dest, ctx.makeImage()!, frameProps)
}
guard CGImageDestinationFinalize(dest) else { fatalError("GIF를 만들지 못했어요") }
print("\(Int(size.width))x\(Int(size.height)) \(String(format: "%.1f", total))s → \(n) frames")

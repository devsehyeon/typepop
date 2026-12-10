// TypePop 창만 녹화한다. 다른 앱 창, 바탕화면, 마우스 포인터는 찍히지 않는다.
// 사용: screc <pid> <out.mp4> <seconds> <x,y,w,h>   (좌표는 주 화면 기준 pt, 왼쪽 위 원점)
// 화면 녹화 권한이 있는 터미널에서 실행해야 한다.
import AVFoundation
import CoreMedia
import ScreenCaptureKit

let args = CommandLine.arguments
guard args.count >= 5, let pid = Int32(args[1]), let seconds = Double(args[3]) else {
    print("사용: screc <pid> <out.mp4> <seconds> <x,y,w,h>")
    exit(2)
}
let out = URL(fileURLWithPath: args[2])
let n = args[4].split(separator: ",").compactMap { Double($0) }
let rect = CGRect(x: n[0], y: n[1], width: n[2], height: n[3])
let scale = 2.0
let width = Int(rect.width * scale), height = Int(rect.height * scale)

final class Recorder: NSObject, SCStreamOutput, SCStreamDelegate {
    let writer: AVAssetWriter
    let input: AVAssetWriterInput
    var started = false
    var frames = 0
    let queue = DispatchQueue(label: "screc")

    init(url: URL) throws {
        try? FileManager.default.removeItem(at: url)
        writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 14_000_000,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoExpectedSourceFrameRateKey: 60,
            ],
        ])
        input.expectsMediaDataInRealTime = true
        writer.add(input)
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, sample.isValid else { return }
        // 바뀐 게 없는 프레임(idle)도 영상 시간을 채우려고 그대로 쓴다. 비어 있는 버퍼만 건너뛴다.
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let raw = attachments.first?[.status] as? Int,
              let status = SCFrameStatus(rawValue: raw), status == .complete,
              CMSampleBufferGetImageBuffer(sample) != nil else { return }
        if !started {
            writer.startWriting()
            writer.startSession(atSourceTime: sample.presentationTimeStamp)
            started = true
        }
        if input.isReadyForMoreMediaData {
            input.append(sample)
            frames += 1
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        print("녹화 멈춤: \(error.localizedDescription)")
    }
}

let semaphore = DispatchSemaphore(value: 0)
Task {
    do {
        // 앱 창이 뜰 때까지 잠깐 기다린다.
        var app: SCRunningApplication?
        var display: SCDisplay?
        for _ in 0..<40 {
            let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
            app = content.applications.first { $0.processID == pid }
            display = content.displays.first { $0.displayID == CGMainDisplayID() }
            if app != nil, content.windows.contains(where: { $0.owningApplication?.processID == pid && $0.isOnScreen }) { break }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        guard let app, let display else {
            print("앱 창을 찾지 못했어요")
            exit(1)
        }
        let filter = SCContentFilter(display: display, including: [app], exceptingWindows: [])
        let config = SCStreamConfiguration()
        config.sourceRect = rect
        config.width = width
        config.height = height
        config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        config.showsCursor = false
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.colorSpaceName = CGColorSpace.sRGB
        config.queueDepth = 8
        let recorder = try Recorder(url: out)
        let stream = SCStream(filter: filter, configuration: config, delegate: recorder)
        try stream.addStreamOutput(recorder, type: .screen, sampleHandlerQueue: recorder.queue)
        try await stream.startCapture()
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        try await stream.stopCapture()
        recorder.queue.sync {}
        recorder.input.markAsFinished()
        await recorder.writer.finishWriting()
        print("저장: \(out.path) (\(recorder.frames)프레임)")
    } catch {
        print("녹화 실패: \(error.localizedDescription)")
        exit(1)
    }
    semaphore.signal()
}
semaphore.wait()

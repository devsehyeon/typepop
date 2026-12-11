// 소개 영상 녹화용: 주 화면 전체를 실제 해상도 그대로 녹화한다 (마우스 포인터와 알림 배너는 빼고).
// 자르기는 나중에 compose에서 한다. 화면 녹화 권한이 있는 터미널(또는 앱)에서 실행해야 한다.
// 사용: screenrec <out.mp4> <seconds>
import AVFoundation
import CoreMedia
import ScreenCaptureKit

let args = CommandLine.arguments
guard args.count >= 3, let seconds = Double(args[2]) else {
    print("사용: screenrec <out.mp4> <seconds>")
    exit(2)
}
let out = URL(fileURLWithPath: args[1])
// 파일로 보낼 때도 "녹화 시작"이 바로 보이게 버퍼를 끈다 (record-real.sh가 이 줄을 기다린다).
setvbuf(stdout, nil, _IONBF, 0)

final class Recorder: NSObject, SCStreamOutput, SCStreamDelegate {
    let writer: AVAssetWriter
    let input: AVAssetWriterInput
    var started = false
    var frames = 0
    let queue = DispatchQueue(label: "screenrec")

    init(url: URL, width: Int, height: Int) throws {
        try? FileManager.default.removeItem(at: url)
        writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 40_000_000,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoExpectedSourceFrameRateKey: 60,
            ],
        ])
        input.expectsMediaDataInRealTime = true
        writer.add(input)
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, sample.isValid else { return }
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let raw = attachments.first?[.status] as? Int,
              let status = SCFrameStatus(rawValue: raw), status == .complete,
              CMSampleBufferGetImageBuffer(sample) != nil else { return }
        if !started {
            writer.startWriting()
            writer.startSession(atSourceTime: sample.presentationTimeStamp)
            started = true
            print("녹화 시작")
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
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.displayID == CGMainDisplayID() }) else {
            print("주 화면을 찾지 못했어요")
            exit(1)
        }
        // 녹화 중에 알림이 와도 찍히지 않게 알림 센터는 뺀다.
        let hidden = content.applications.filter { $0.bundleIdentifier == "com.apple.notificationcenterui" }
        let filter = SCContentFilter(display: display, excludingApplications: hidden, exceptingWindows: [])
        let scale = Int(filter.pointPixelScale)
        let config = SCStreamConfiguration()
        config.width = display.width * scale
        config.height = display.height * scale
        config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        config.showsCursor = false
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.colorSpaceName = CGColorSpace.sRGB
        config.queueDepth = 8
        let recorder = try Recorder(url: out, width: config.width, height: config.height)
        let stream = SCStream(filter: filter, configuration: config, delegate: recorder)
        try stream.addStreamOutput(recorder, type: .screen, sampleHandlerQueue: recorder.queue)
        try await stream.startCapture()
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        try await stream.stopCapture()
        recorder.queue.sync {}
        recorder.input.markAsFinished()
        await recorder.writer.finishWriting()
        print("저장: \(out.path) (\(recorder.frames)프레임, \(config.width)×\(config.height))")
    } catch {
        print("녹화 실패: \(error.localizedDescription)")
        exit(1)
    }
    semaphore.signal()
}
semaphore.wait()

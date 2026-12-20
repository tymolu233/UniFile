import AVFoundation
import Foundation

enum UITestSeed {
    static let argument = "-UITestSeedDocuments"
    static let textName = "uitest-readme.txt"
    static let videoName = "uitest-clip.mp4"

    static func applyIfNeeded(documentsURL: URL) {
        guard ProcessInfo.processInfo.arguments.contains(argument) else { return }
        let textURL = documentsURL.appendingPathComponent(textName)
        try? "UniFile UI test".write(to: textURL, atomically: true, encoding: .utf8)
        let videoURL = documentsURL.appendingPathComponent(videoName)
        if !FileManager.default.fileExists(atPath: videoURL.path) {
            try? writeSilentVideo(to: videoURL)
        }
    }

    private static func writeSilentVideo(to url: URL) throws {
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: 160,
            AVVideoHeightKey: 120
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32ARGB),
                kCVPixelBufferWidthKey as String: 160,
                kCVPixelBufferHeightKey as String: 120
            ]
        )
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        guard let pool = adaptor.pixelBufferPool else {
            throw UniFileError.operationFailed("pixel buffer")
        }
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
        guard let buffer else {
            throw UniFileError.operationFailed("pixel buffer")
        }
        CVPixelBufferLockBaseAddress(buffer, [])
        if let base = CVPixelBufferGetBaseAddress(buffer) {
            memset(base, 0, CVPixelBufferGetDataSize(buffer))
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        while !input.isReadyForMoreMediaData {
            Thread.sleep(forTimeInterval: 0.01)
        }
        adaptor.append(buffer, withPresentationTime: .zero)
        adaptor.append(buffer, withPresentationTime: CMTime(seconds: 1, preferredTimescale: 600))
        input.markAsFinished()
        let finished = DispatchSemaphore(value: 0)
        writer.finishWriting { finished.signal() }
        finished.wait()
        if writer.status != .completed {
            throw writer.error ?? UniFileError.operationFailed("video seed")
        }
    }
}

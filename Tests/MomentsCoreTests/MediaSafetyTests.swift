import AVFoundation
import XCTest

@testable import MomentsCore

final class MediaSafetyTests: XCTestCase {
    func testSilentRotatedPhoneRecording() async throws {
        guard let path = ProcessInfo.processInfo.environment["SAMPLE_FOLDER"] else {
            throw XCTSkip("requires synthetic fixtures")
        }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = URL(fileURLWithPath: path).appendingPathComponent("golden hour.mp4")
        let asset = AVURLAsset(url: source)
        let track = try await asset.loadTracks(withMediaType: .video)[0]
        let size = try await track.load(.naturalSize)
        let composition = AVMutableComposition()
        let picture = try XCTUnwrap(
            composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid))
        try picture.insertTimeRange(
            .init(start: .zero, duration: CMTime(value: 38, timescale: 1)), of: track, at: .zero)
        picture.preferredTransform = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: size.height, ty: 0)
        let file = dir.appendingPathComponent("my Trip 手机 🎞.MOV")
        let encoder = try XCTUnwrap(
            AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough))
        try await encoder.export(to: file, as: .mov)
        let original = try await Media.inspect(file)
        XCTAssertFalse(original.hasAudio)
        XCTAssertEqual(original.name, file.lastPathComponent)
        let sourceFrame = try await Media.frame(original, time: 1)
        XCTAssertGreaterThan(sourceFrame.height, sourceFrame.width)
        let result = try await Analyzer.find(in: original, request: .init(mode: .local))
        XCTAssertEqual(result.moments.count, 4)
        let pick = result.moments[3]
        let exported = try await Media.export(pick, from: original, into: dir)
        XCTAssertTrue(exported.lastPathComponent.hasPrefix("my Trip 手机 🎞"))
        let info = try await Media.inspect(exported)
        let still = try await Media.frame(info, time: 0)
        XCTAssertGreaterThan(still.height, still.width)
        XCTAssertEqual(Double(still.height) / Double(still.width), 1.6, accuracy: 0.03)
        XCTAssertFalse(info.hasAudio)
        XCTAssertEqual(info.duration, pick.duration, accuracy: 0.15)
    }

    func testTwelveMinuteRecordingGetsASecondPass() async throws {
        guard let path = ProcessInfo.processInfo.environment["SAMPLE_FOLDER"] else {
            throw XCTSkip("requires synthetic fixtures")
        }
        let source = URL(fileURLWithPath: path).appendingPathComponent("golden hour.mp4")
        let video = AVURLAsset(url: source)
        let track = try await video.loadTracks(withMediaType: .video)[0]
        let composition = AVMutableComposition()
        let picture = try XCTUnwrap(
            composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid))
        let duration = try await video.load(.duration)
        for i in 0..<7 {
            try picture.insertTimeRange(
                .init(start: .zero, duration: duration), of: track,
                at: CMTimeMultiply(duration, multiplier: Int32(i)))
        }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mov")
        defer { try? FileManager.default.removeItem(at: file) }
        let encoder = try XCTUnwrap(
            AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough))
        try await encoder.export(to: file, as: .mov)
        let original = try await Media.inspect(file)
        XCTAssertGreaterThan(original.duration, 720)
        let review = try await Analyzer.find(in: original, request: .init(mode: .local))
        try review.validate()
        XCTAssertEqual(review.moments.count, 4)
        XCTAssertGreaterThan(review.analyzed, 480)
        XCTAssertLessThanOrEqual(review.analyzed, 480 + 16 * 14)
        print("long review", original.duration, review.analyzed, review.moments.map { [$0.start, $0.end] })
    }

    func testReviewCancellationAndTimeout() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let executable = URL(fileURLWithPath: "/bin/sleep")
        let log = dir.appendingPathComponent("status.log")
        let job = ReviewProcess()
        let task = Task {
            try await withTaskCancellationHandler {
                try await job.start(executable, arguments: ["15"], prompt: "", folder: dir, log: log, timeout: 6)
            } onCancel: {
                job.cancel()
            }
        }
        for _ in 0..<100 where !FileManager.default.fileExists(atPath: log.path) {
            try await Task.sleep(for: .milliseconds(15))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: log.path))
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("unexpected completion")
        } catch { XCTAssertTrue(error is CancellationError) }

        do {
            _ = try await ReviewProcess().start(
                executable, arguments: ["15"], prompt: "", folder: dir, log: log, timeout: 0.1)
            XCTFail("unexpected completion")
        } catch MomentError.timedOut {
        } catch { XCTFail("unexpected error \(error)") }
    }
}

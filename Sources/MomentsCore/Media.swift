import AVFoundation
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

public enum Media {
    public static func inspect(_ input: URL) async throws -> MediaInfo {
        guard input.isFileURL else { throw MomentError.unsupported }
        let url = input.standardizedFileURL
        guard
            let meta = try? url.resourceValues(forKeys: [
                .isRegularFileKey, .contentModificationDateKey, .fileSizeKey,
            ]),
            meta.isRegularFile == true, let byteCount = meta.fileSize, let modified = meta.contentModificationDate
        else {
            throw MomentError.missing
        }
        let asset = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        guard let duration = try? await asset.load(.duration).seconds, duration.isFinite,
            let tracks = try? await asset.loadTracks(withMediaType: .video), let track = tracks.first,
            (try? await asset.load(.isPlayable)) == true
        else { throw MomentError.unsupported }
        guard duration >= 1 else { throw MomentError.tooShort }
        let rate = Double((try? await track.load(.nominalFrameRate)) ?? 30)
        let audio = (try? await asset.loadTracks(withMediaType: .audio)) ?? []
        return MediaInfo(
            url: url, duration: duration, rate: rate.isFinite && rate > 0 ? rate : 30, hasAudio: !audio.isEmpty,
            byteCount: Int64(byteCount), modified: modified)
    }

    static func generator(_ info: MediaInfo, pixels: CGFloat, tolerance: Double) -> AVAssetImageGenerator {
        let gen = AVAssetImageGenerator(asset: AVURLAsset(url: info.url))
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: pixels, height: pixels)
        let slack = CMTime(seconds: tolerance, preferredTimescale: 60_000)
        gen.requestedTimeToleranceBefore = slack
        gen.requestedTimeToleranceAfter = slack
        gen.dynamicRangePolicy = .forceSDR
        return gen
    }
    public static func frame(_ info: MediaInfo, time: Double, pixels: CGFloat = 440) async throws -> CGImage {
        try info.checkSource()
        let gen = generator(info, pixels: pixels, tolerance: 0.075)
        let when = max(0, min(info.duration - info.step, time))
        let image = try await gen.image(at: CMTime(seconds: when, preferredTimescale: 60_000)).image
        try Task.checkCancellation()
        return image
    }
}

struct VisualScanner {
    static func scan(_ media: MediaInfo, progress: Report) async throws -> [Glimpse] {
        let points = Picker.sampleTimes(media.duration)
        let interval = media.duration / Double(max(1, points.count))
        let gen = Media.generator(media, pixels: 420, tolerance: min(0.4, interval * 0.21))
        var frames = [Glimpse]()
        for (i, seconds) in points.enumerated() {
            try Task.checkCancellation()
            if i.isMultiple(of: max(1, points.count / 80)) {
                await progress(
                    ProgressNote(
                        0.04 + Double(i) / Double(points.count) * 0.45,
                        "looking through your video · \(stamp(seconds)) of \(stamp(media.duration))"))
            }
            let requested = CMTime(seconds: seconds, preferredTimescale: 60_000)
            guard let result = try? await gen.image(at: requested) else { continue }
            let time = result.actualTime.seconds
            guard time.isFinite, time >= 0, time < media.duration,
                frames.last.map({ $0.time < time }) ?? true
            else { continue }
            let previous = frames.last
            if let sample = autoreleasepool(invoking: { measure(result.image, at: time, previous: previous) }) {
                frames.append(sample)
            }
        }
        try Task.checkCancellation()
        guard !frames.isEmpty else { throw MomentError.vision }
        guard frames.count >= max(1, points.count / 4) else { throw MomentError.empty }
        return frames
    }

    /// When the overview becomes sparse, check the rest of each candidate in
    /// detail. Skip gaps when calculating movement between sampled frames.
    static func refine(_ choices: [Candidate], media: MediaInfo, vibe: Vibe, progress: Report) async throws -> (
        windows: [Candidate], count: Int
    ) {
        let gen = Media.generator(media, pixels: 420, tolerance: 0.08)
        var refined = [Candidate]()
        var decoded = 0
        for (i, choice) in choices.enumerated() {
            try Task.checkCancellation()
            await progress(
                ProgressNote(
                    0.5 + Double(i) / Double(choices.count) * 0.16, "checking movement · \(i+1) of \(choices.count)"))
            var frames = [Glimpse]()
            let count = min(14, max(8, Int(choice.length.rounded())))
            for j in 0..<count {
                try Task.checkCancellation()
                let t = choice.start + (Double(j) + 0.5) * choice.length / Double(count)
                guard let result = try? await gen.image(at: CMTime(seconds: t, preferredTimescale: 60_000)) else {
                    continue
                }
                let actual = result.actualTime.seconds
                guard actual.isFinite, actual >= choice.start, actual < choice.end,
                    frames.last.map({ $0.time < actual }) ?? true
                else { continue }
                let previous = frames.last
                if let frame = autoreleasepool(invoking: { measure(result.image, at: actual, previous: previous) }) {
                    frames.append(frame)
                    decoded += 1
                }
            }
            if frames.count >= 3,
                let better = Picker.evaluate(frames, start: choice.start, end: choice.end, vibe: vibe)
            {
                refined.append(better)
            }
        }
        try Task.checkCancellation()
        guard decoded > 0 else { throw MomentError.vision }
        guard !refined.isEmpty else { throw MomentError.noVisuals }
        return (refined.sorted { $0.score == $1.score ? $0.start < $1.start : $0.score > $1.score }, decoded)
    }

    static func measure(_ image: CGImage, at time: Double, previous: Glimpse?) -> Glimpse? {
        let beauty = VNCalculateImageAestheticsScoresRequest()
        let face = VNDetectFaceCaptureQualityRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do { try handler.perform([beauty, face]) } catch { try? handler.perform([beauty]) }
        guard let observation = beauty.results?.first else { return nil }
        let faces = face.results ?? []
        let presence: Double =
            faces.map { f -> Double in
                let area = Double(f.boundingBox.width * f.boundingBox.height)
                let center = abs(Double(f.boundingBox.midX) - 0.5)
                let quality = Double(f.faceCaptureQuality ?? 0.35) * 0.68
                let framing = 0.25 * min(1.0, area * 9.0) + 0.07 * max(0.0, 1.0 - center * 2.0)
                return quality + framing
            }.max() ?? 0
        let w = 48
        let h = 36
        var gray = [UInt8](repeating: 0, count: w * h)
        gray.withUnsafeMutableBytes { bytes in
            let ctx = CGContext(
                data: bytes.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            ctx?.interpolationQuality = .medium
            ctx?.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        var edges = 0.0
        var brightness = 0.0
        for i in gray.indices {
            let v = Double(gray[i])
            brightness += v
            if i >= w && i % w != 0 {
                edges += abs(v - Double(gray[i - 1])) + abs(v - Double(gray[i - w]))
            }
        }
        let motion = previous.map { Picker.distance(gray, $0.fingerprint) } ?? 0
        let aesthetic = (1 + Double(observation.overallScore)) * 0.5
        guard aesthetic.isFinite else { return nil }
        return Glimpse(
            time: time, aesthetics: aesthetic, quality: min(1, edges / Double(gray.count) / 45),
            brightness: brightness / Double(gray.count) / 255, face: presence, motion: motion,
            fingerprint: gray, utility: observation.isUtility)
    }
}

extension Media {
    /// Highest-quality MP4 saved beside a temporary file, then moved without replacing anything.
    public static func export(_ pick: Moment, from info: MediaInfo, into folder: URL) async throws -> URL {
        try info.checkSource()
        try pick.check(in: info.duration)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let temp = folder.appendingPathComponent(".best-moments-\(UUID().uuidString).mp4")
        defer { try? FileManager.default.removeItem(at: temp) }
        let asset = AVURLAsset(url: info.url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        guard let encoder = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality),
            encoder.supportedFileTypes.contains(.mp4)
        else { throw MomentError.export }
        encoder.timeRange = CMTimeRange(
            start: CMTime(seconds: pick.start, preferredTimescale: 60_000),
            end: CMTime(seconds: pick.end, preferredTimescale: 60_000))
        encoder.shouldOptimizeForNetworkUse = true
        encoder.metadata = []
        try await encoder.export(to: temp, as: .mp4)
        try Task.checkCancellation()
        try info.checkSource()
        let copy = try await inspectExport(temp)
        guard abs(copy - pick.duration) < max(0.3, 2 * info.step) else { throw MomentError.export }
        var stem = String(info.url.deletingPathExtension().lastPathComponent.prefix(44))
        while stem.utf8.count > 185 { stem.removeLast() }
        if stem.isEmpty || stem.hasPrefix(".") { stem = "clip" }
        let since = stamp(pick.start, precise: true).replacingOccurrences(of: ":", with: "-")
        let filename = "\(stem) · \(since)"
        try Task.checkCancellation()
        for suffix in 1...9999 {
            let url = folder.appendingPathComponent(filename + (suffix == 1 ? "" : " (\(suffix))") + ".mp4")
            if FileManager.default.fileExists(atPath: url.path) { continue }
            do {
                try FileManager.default.moveItem(at: temp, to: url)
                return url
            } catch let error as CocoaError where error.code == .fileWriteFileExists { continue }
        }
        throw MomentError.export
    }
    private static func inspectExport(_ url: URL) async throws -> Double {
        let exported = AVURLAsset(url: url)
        guard try await !exported.loadTracks(withMediaType: .video).isEmpty else { throw MomentError.export }
        return try await exported.load(.duration).seconds
    }
}

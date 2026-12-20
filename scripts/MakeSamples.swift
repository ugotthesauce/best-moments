// Deterministic, synthetic video fixtures only. Run in an empty directory.
import AVFoundation
import AppKit
import CoreText

@main struct Fixtures {
    static func main() async throws {
        let root = URL(fileURLWithPath: CommandLine.arguments[1])
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        for (name, w, h, length) in [
            ("golden hour", 960, 600, 104), ("portrait", 480, 832, 25), ("tiny", 352, 288, 3),
        ] {
            let silent = root.appendingPathComponent(UUID().uuidString + "-silent.mp4")
            let final = root.appendingPathComponent(name + ".mp4")
            if FileManager.default.fileExists(atPath: final.path) { continue }
            try await movie(url: silent, width: w, height: h, seconds: length)
            let wav = root.appendingPathComponent(UUID().uuidString + ".wav")
            try audio(url: wav, seconds: length)
            let videoAsset = AVURLAsset(url: silent)
            let audioAsset = AVURLAsset(url: wav)
            let composition = AVMutableComposition()
            let v = try await videoAsset.loadTracks(withMediaType: .video)[0]
            let a = try await audioAsset.loadTracks(withMediaType: .audio)[0]
            let range = CMTimeRange(start: .zero, duration: CMTime(seconds: Double(length), preferredTimescale: 600))
            try composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
                .insertTimeRange(range, of: v, at: .zero)
            try composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!
                .insertTimeRange(range, of: a, at: .zero)
            let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality)!
            try await export.export(to: final, as: .mp4)
            try FileManager.default.removeItem(at: silent)
            try FileManager.default.removeItem(at: wav)
            print("Created \(name).mp4 with audio (\(length)s)")
        }
    }
    static func movie(url: URL, width: Int, height: Int, seconds: Int) async throws {
        guard !FileManager.default.fileExists(atPath: url.path) else { throw CocoaError(.fileWriteFileExists) }
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
            ])
        let adapter = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
                kCVPixelBufferCGImageCompatibilityKey as String: true,
                kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        let frames = seconds * 12
        for i in 0..<frames {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(2)) }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, adapter.pixelBufferPool!, &buffer)
            let b = buffer!
            CVPixelBufferLockBaseAddress(b, [])
            let context = CGContext(
                data: CVPixelBufferGetBaseAddress(b), width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(b), space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
            let w = CGFloat(width)
            let h = CGFloat(height)
            let t = CGFloat(i) / CGFloat(frames)
            let sec = Double(i) / 12.0
            drawScene(context, w, h, sec, t)
            CVPixelBufferUnlockBaseAddress(b, [])
            guard adapter.append(b, withPresentationTime: CMTime(value: Int64(i), timescale: 12)) else {
                throw writer.error!
            }
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error! }
    }

    static func drawScene(_ g: CGContext, _ w: Double, _ h: Double, _ sec: Double, _ t: Double) {
        func color(_ value: Int, _ a: CGFloat = 1) -> CGColor {
            .init(
                red: CGFloat((value >> 16) & 255) / 255, green: CGFloat((value >> 8) & 255) / 255,
                blue: CGFloat(value & 255) / 255, alpha: a)
        }
        let palettes = [
            [0x7dafbd, 0xffdfa6, 0xfff6c6, 0x437582],
            [0x76afce, 0xffe6db, 0xfef0c4, 0x598d9c],
            [0x98bbbf, 0xf9c890, 0xfff0ba, 0x366373],
            [0x3a6685, 0xffab74, 0xffddb5, 0x365569],
            [0x619ca5, 0xdfeec3, 0xfffae6, 0x356975],
            [0x267e9d, 0xf2e6d3, 0xffffff, 0x538b99],
            [0x7a959e, 0xffad76, 0xffce70, 0x274959],
            [0x26455f, 0xf9ac89, 0xffecc9, 0x173a4e],
        ]
        let index = Int(sec / 13) % palettes.count
        let p = palettes[index]
        let f = sec.truncatingRemainder(dividingBy: 13) / 13.0
        let sky = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [color(p[0]), color(p[1]), color(p[2])] as CFArray,
            locations: [0, 0.52, 1])!
        g.drawLinearGradient(sky, start: .init(x: 0, y: h), end: .init(x: 0, y: 0), options: [])
        let sx = w * (0.45 + 0.19 * sin(Double(index + 1) * 1.2) + 0.04 * f)
        let sy = h * (0.62 + 0.1 * cos(Double(index)) - 0.11 * f)
        let r = min(w, h) * 0.056
        let glow = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [color(p[2], 0.95), color(p[1], 0.03)] as CFArray,
            locations: [0, 1])!
        g.drawRadialGradient(
            glow, startCenter: .init(x: sx, y: sy), startRadius: r, endCenter: .init(x: sx, y: sy), endRadius: 4 * r,
            options: [])
        g.setFillColor(color(p[2]))
        g.fillEllipse(in: .init(x: sx - r, y: sy - r, width: r * 2, height: r * 2))
        for layer in 0..<5 {
            let factor = Double(layer)
            let sweep = 0.1 * Double(index) + factor * 2.43
            g.setFillColor(color(0x173b44, 0.17 + factor * 0.07))
            g.beginPath()
            g.move(to: .init(x: 0, y: 0))
            for i in 0...300 {
                let x = Double(i) / 300
                let ex = abs(x * 2 - 1)
                let saw =
                    0.042 * sin(x * 16 + sweep) + 0.017 * sin(x * 41 - sweep) + 0.007 * cos(x * 93) + 0.003
                    * sin(x * 370)
                let y = 0.505 - factor * 0.04 + ex * (0.24 - factor * 0.027) + saw
                g.addLine(to: .init(x: w * x, y: y * h))
            }
            g.addLine(to: .init(x: w, y: 0))
            g.closePath()
            g.fillPath()
        }
        let water = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [color(p[1]), color(p[3])] as CFArray,
            locations: [0, 1])!
        g.drawLinearGradient(water, start: .init(x: 0, y: h * 0.34), end: .init(x: 0, y: 0), options: [])
        for j in 1...430 {
            let n = Double(j)
            let v = (sin(n * 41.79) * 0.5 + 0.5)
            let x = (cos(n * 83.3) * 0.5 + 0.5) * w
            let y = v * 0.326 * h + 0.9 * sin(sec * 2 + n * 0.93)
            g.setFillColor(color(p[2], (abs(x - sx) < r * 1.1 ? 0.58 : 0.16) * (0.7 + 0.3 * sin(n + sec * 2))))
            g.fill(.init(x: x, y: y, width: 8 + 12 * cos(n * 5.19), height: 0.6 + v * 0.9))
        }
        g.setStrokeColor(color(0x25464a))
        g.setLineWidth(2.2)
        for j in 0...2 {
            let x = w * (0.15 + 0.65 * f) + Double(j * 27)
            let y = h * (0.8 + 0.03 * sin(sec * 0.4 + Double(j)))
            let lift = (2 + 4 * sin(sec * 4 + Double(j)))
            g.move(to: .init(x: x - 10, y: y + lift))
            g.addQuadCurve(to: .init(x: x, y: y), control: .init(x: x - 4, y: y + 2))
            g.addQuadCurve(to: .init(x: x + 10, y: y + lift), control: .init(x: x + 4, y: y + 2))
            g.strokePath()
        }
        if [1, 3, 6].contains(index) {
            let x = w * (0.16 + 0.62 * f)
            let y = h * 0.21 + 0.6 * sin(sec * 2)
            g.setFillColor(color(0x243f41))
            g.move(to: .init(x: x - 50, y: y))
            g.addLine(to: .init(x: x + 50, y: y))
            g.addLine(to: .init(x: x + 36, y: y - 11))
            g.addLine(to: .init(x: x - 36, y: y - 11))
            g.fillPath()
            g.fill(.init(x: x, y: y, width: 2, height: 73))
            g.setFillColor(color(index == 1 ? 0xfff9e1 : 0xeb7650))
            g.move(to: .init(x: x + 4, y: y + 6))
            g.addLine(to: .init(x: x + 4, y: y + 75))
            g.addLine(to: .init(x: x + 42, y: y + 6))
            g.fillPath()
        }
        if [2, 4, 7].contains(index) {
            let x = w * (0.16 + 0.36 * f)
            let y = h * (0.52 + 0.24 * f)
            g.setFillColor(color(0x984c32))
            g.fill(.init(x: x - 6, y: y - 47, width: 12, height: 8))
            g.setFillColor(color(0xe35836))
            g.fillEllipse(in: .init(x: x - 27, y: y - 30, width: 54, height: 62))
            g.setFillColor(color(0xffd78d))
            g.fillEllipse(in: .init(x: x - 11, y: y - 30, width: 22, height: 62))
        }
        for side in 0...1 {
            for j in 0..<42 {
                let n = Double(j)
                let scale = (1 - n / 46)
                let x = (side == 0 ? n * 0.0042 : 1 - n * 0.0042) * w
                let base = h * (0.08 + 0.04 * cos(n * 0.18)) * scale
                let high = h * (0.25 + 0.15 * abs(sin(n * 32 + Double(side)))) * scale
                g.setFillColor(color(0x173339))
                g.fill(.init(x: x - 1, y: 0, width: 2, height: high))
                for k in 0..<13 {
                    let ratio = Double(k) / 13
                    let y = base + ratio * high
                    let spread = 1 + 0.09 * high * (1 - ratio)
                    g.move(to: .init(x: x - spread, y: y))
                    g.addLine(to: .init(x: x, y: y + high * 0.19))
                    g.addLine(to: .init(x: x + spread, y: y))
                    g.fillPath()
                }
            }
        }
        if (index != 0 && f < 0.03) || f > 0.97 {
            g.setFillColor(color(0x111111, max(0, 1 - min(f, 1 - f) / 0.03)))
            g.fill(.init(x: 0, y: 0, width: w, height: h))
        }
    }
    static func audio(url: URL, seconds: Int) throws {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        let count = AVAudioFrameCount(seconds * 44100)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
        buffer.frameLength = count
        for i in 0..<Int(count) {
            buffer.floatChannelData![0][i] = Float(sin(Double(i) * 2 * .pi * 220 / 44100) * 0.04)
        }
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: buffer)
    }
}

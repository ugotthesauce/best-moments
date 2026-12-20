import AVFoundation
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Each row is a candidate, and each cell is labeled with its actual source timestamp.
/// The renderer never accepts a filename, path, location, or soundtrack as a label.
struct Sheets {
    static let columns = 8
    static let rows = 4
    static func make(_ choices: [Candidate], media: MediaInfo, folder: URL, startProgress: Double, report: Report)
        async throws -> [URL]
    {
        var images = [URL]()
        let generator = Media.generator(media, pixels: 320, tolerance: 0.045)
        for group in stride(from: 0, to: choices.count, by: rows) {
            let count = min(rows, choices.count - group)
            let cellWidth = 210
            let cellHeight = 229
            let width = cellWidth * columns
            let rowHeight = cellHeight + 60
            let height = count * rowHeight
            guard
                let ctx = CGContext(
                    data: nil, width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            else { throw MomentError.disk }
            ctx.setFillColor(CGColor(gray: 0.08, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            for row in 0..<count {
                let i = group + row
                let c = choices[i]
                let bottom = height - (row + 1) * rowHeight
                await report(
                    ProgressNote(
                        startProgress + (0.74 - startProgress) * Double(i) / Double(choices.count),
                        "taking a closer look · \(i+1) of \(choices.count)"))
                label(
                    "option \(i+1)    \(seconds(c.start)) – \(seconds(c.end)) seconds", x: 8,
                    y: bottom + cellHeight + 37, size: 19, in: ctx)
                var decoded = 0
                for j in 0..<columns {
                    try Task.checkCancellation()
                    let position =
                        c.start + min(c.length - 0.04, max(0.04, Double(j) / Double(columns - 1) * c.length))
                    guard
                        let r = try? await generator.image(at: CMTime(seconds: position, preferredTimescale: 60_000))
                    else { continue }
                    let image = r.image
                    let scale = min(
                        CGFloat(cellWidth - 4) / CGFloat(image.width), CGFloat(cellHeight) / CGFloat(image.height))
                    let w = CGFloat(image.width) * scale
                    let h = CGFloat(image.height) * scale
                    let x = j * cellWidth
                    let y = bottom + 26
                    ctx.draw(
                        image,
                        in: CGRect(
                            x: CGFloat(x) + (CGFloat(cellWidth) - w) / 2,
                            y: CGFloat(y) + (CGFloat(cellHeight) - h) / 2, width: w, height: h))
                    label(seconds(r.actualTime.seconds) + "s", x: x + 68, y: bottom + 7, size: 16, in: ctx)
                    decoded += 1
                }
                guard decoded >= 3 else { throw MomentError.empty }
            }
            let path = folder.appendingPathComponent("sheet-\(images.count+1).jpg")
            guard let sheet = ctx.makeImage(),
                let dest = CGImageDestinationCreateWithURL(path as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
            else { throw MomentError.disk }
            CGImageDestinationAddImage(
                dest, sheet, [kCGImageDestinationLossyCompressionQuality: 0.84] as CFDictionary)
            guard CGImageDestinationFinalize(dest) else { throw MomentError.disk }
            images.append(path)
        }
        return images
    }
    static func seconds(_ d: Double) -> String {
        String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), d)
    }
    private static func label(_ s: String, x: Int, y: Int, size: CGFloat, in ctx: CGContext) {
        let font = CTFontCreateWithName("Menlo" as CFString, size, nil)
        let attrs =
            [
                kCTFontAttributeName as String: font,
                kCTForegroundColorAttributeName as String: CGColor(gray: 1, alpha: 1),
            ] as [String: Any]
        let text = CFAttributedStringCreate(nil, s as CFString, attrs as CFDictionary)!
        ctx.textPosition = CGPoint(x: x, y: y)
        CTLineDraw(CTLineCreateWithAttributedString(text), ctx)
    }
}

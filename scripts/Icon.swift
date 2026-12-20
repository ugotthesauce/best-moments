import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
func color(_ v: Int, _ alpha: Double = 1) -> NSColor {
    NSColor(
        srgbRed: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255,
        alpha: alpha)
}
func shadow(_ radius: Double, _ opacity: Double, _ y: Double) {
    let s = NSShadow()
    s.shadowBlurRadius = radius
    s.shadowOffset = NSSize(width: 0, height: y)
    s.shadowColor = color(0x8b5334, opacity)
    s.set()
}
func star(_ x: Double, _ y: Double, _ side: Double) -> NSBezierPath {
    let p = NSBezierPath()
    let r = side / 2
    p.move(to: NSPoint(x: x, y: y + r))
    for k in 0..<4 {
        let a = (.pi / 2) - Double(k) * (.pi / 2)
        func pt(_ u: Double, _ v: Double) -> NSPoint {
            .init(x: x + r * (u * cos(a) + v * sin(a)), y: y + r * (u * sin(a) - v * cos(a)))
        }
        p.curve(to: pt(0, 1), controlPoint1: pt(0.22, 0.10), controlPoint2: pt(0.10, 0.22))
    }
    p.close()
    return p
}
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = size * scale
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        let gc = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.current = gc
        gc.cgContext.scaleBy(x: Double(px) / 1024, y: Double(px) / 1024)
        let rect = NSRect(x: 87, y: 87, width: 850, height: 850)
        let edge = NSBezierPath(roundedRect: rect, xRadius: 202, yRadius: 202)
        NSGraphicsContext.saveGraphicsState()
        shadow(20 * Double(px) / 1024, 0.24, -10 * Double(px) / 1024)
        color(0xd3a474).setFill()
        edge.fill()
        NSGraphicsContext.restoreGraphicsState()
        let shine = NSGradient(colors: [
            color(0xfffbeb), color(0xffefd6), color(0xfffdf7), color(0xf9d6c7), color(0xfff1ce),
        ])!
        shine.draw(in: edge, angle: -54)
        color(0xfffef6, 0.96).setStroke()
        edge.lineWidth = 6
        edge.stroke()
        let orb = NSBezierPath(ovalIn: NSRect(x: 172, y: 163, width: 667, height: 667))
        NSGraphicsContext.saveGraphicsState()
        shadow(36 * Double(px) / 1024, 0.33, -25 * Double(px) / 1024)
        color(0xf5d8a8).setFill()
        orb.fill()
        NSGraphicsContext.restoreGraphicsState()
        let pearl = NSGradient(
            colors: [
                color(0xffffff), color(0xfffcf1), color(0xffeccc), color(0xf6c8b6), color(0xe4bd8a), color(0xfffdeb),
            ], atLocations: [0, 0.31, 0.53, 0.69, 0.83, 1], colorSpace: .sRGB)!
        pearl.draw(in: orb, relativeCenterPosition: .init(x: -0.18, y: 0.24))
        color(0xfffff5, 0.74).setStroke()
        orb.lineWidth = 5
        orb.stroke()
        let play = NSBezierPath()
        play.move(to: NSPoint(x: 398, y: 638))
        play.curve(
            to: NSPoint(x: 462, y: 678), controlPoint1: .init(x: 398, y: 687), controlPoint2: .init(x: 427, y: 697))
        play.line(to: .init(x: 661, y: 547))
        play.curve(
            to: .init(x: 661, y: 468), controlPoint1: .init(x: 691, y: 529), controlPoint2: .init(x: 691, y: 488))
        play.line(to: .init(x: 462, y: 338))
        play.curve(
            to: .init(x: 398, y: 377), controlPoint1: .init(x: 427, y: 317), controlPoint2: .init(x: 398, y: 329))
        play.close()
        NSGradient(colors: [color(0x9f593c), color(0xb87450), color(0xd39463)])!.draw(in: play, angle: 48)
        color(0xffffff, 0.85).setStroke()
        play.lineWidth = 6
        play.stroke()
        let diamond = star(758, 759, 255)
        color(0xffffff).setStroke()
        diamond.lineWidth = 17
        diamond.lineJoinStyle = .round
        diamond.stroke()
        NSGradient(colors: [color(0xb67a4a), color(0xe6b981)])!.draw(in: diamond, angle: 56)
        if px >= 64 {
            color(0xfffdf4).setFill()
            star(274, 310, 105).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        let file = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(file))
    }
}

import AppKit
import SwiftUI

// soft bloom: four layers that take turns. see design/soft-bloom-handoff.md.
// layer 0 Backdrop (shimmer) · layer 1 FrostedPanel · layer 2 Shimmer · layer 3 Frost (controls)

extension Color {
    init(pearl n: Int, alpha: Double = 1) {
        self.init(
            .sRGB, red: Double((n >> 16) & 255) / 255, green: Double((n >> 8) & 255) / 255,
            blue: Double(n & 255) / 255, opacity: alpha)
    }
}
enum Palette {
    /// headings, button text, selected items
    static let ink = Color(pearl: 0x2a2229)
    /// nav items, body text
    static let body = Color(pearl: 0x3f363d)
    /// small section labels
    static let label = Color(pearl: 0x5d5259)
    /// secondary text on shimmer boxes
    static let soft = Color(pearl: 0x62575f)
    /// captions, counts, icons
    static let muted = Color(pearl: 0x72686f)
    /// the small "original on mac" dot only
    static let onMac = Color(pearl: 0x5f9b72)
    static let secondary = muted
    /// fill behind a thumbnail that hasn't loaded yet
    static let frame = Color(pearl: 0xf7f1ea)
    static let line = ink.opacity(0.10)
    fileprivate static let controlShadow = Color(pearl: 0x281e28)
    fileprivate static let panelShadow = Color(pearl: 0x965a64)
    static let cardShadow = Color(pearl: 0x78505a)
}
typealias P = Palette

/// plus jakarta sans, falling back to the apple system font when it isn't installed.
func jakarta(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    .custom("Plus Jakarta Sans", fixedSize: size).weight(weight)
}

/// one soft color bloom, sized and placed like css radial-gradient(rx ry at x y, color 0%, transparent fade).
struct Bloom {
    let color: Int
    let rx: Double
    let ry: Double
    let x: Double
    let y: Double
    var fade = 0.70
}
struct BloomField: View {
    let base: [Int]
    let blooms: [Bloom]
    var body: some View {
        GeometryReader { box in
            let w = box.size.width
            let h = box.size.height
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    stops: base.indices.map { i in
                        Gradient.Stop(
                            color: Color(pearl: base[i]), location: Double(i) / Double(max(1, base.count - 1)))
                    }, startPoint: .topLeading, endPoint: .bottomTrailing)
                // css paints the first bloom on top, so draw them in reverse.
                ForEach(Array(blooms.indices.reversed()), id: \.self) { i in
                    let b = blooms[i]
                    EllipticalGradient(stops: [
                        .init(color: Color(pearl: b.color), location: 0),
                        .init(color: Color(pearl: b.color, alpha: 0), location: b.fade),
                    ])
                    .frame(width: max(1, w * b.rx * 2), height: max(1, h * b.ry * 2))
                    .position(x: w * b.x, y: h * b.y)
                }
            }
        }
        .allowsHitTesting(false)
    }
    /// layer 0: the richest shimmer, behind everything.
    static let backdrop = BloomField(
        base: [0xe7b8bd, 0xe9c6b3, 0xe9d8cc],
        blooms: [
            Bloom(color: 0xf2b9c4, rx: 0.38, ry: 0.55, x: 0.08, y: 0.18),
            Bloom(color: 0xf5e3c3, rx: 0.40, ry: 0.50, x: 0.92, y: 0.12),
            Bloom(color: 0xf5c9a4, rx: 0.45, ry: 0.55, x: 0.70, y: 0.95),
            Bloom(color: 0xb7dccb, rx: 0.35, ry: 0.45, x: 0.30, y: 0.92),
            Bloom(color: 0xf3e3a9, rx: 0.30, ry: 0.40, x: 0.55, y: 0.40, fade: 0.75),
        ])
    /// layer 2: a lighter, softer shimmer for boxes inside panels.
    static let inner = BloomField(
        base: [0xfbeef0, 0xf7f1ea, 0xf8f1e6],
        blooms: [
            Bloom(color: 0xfbe3e8, rx: 0.60, ry: 0.80, x: 0, y: 0),
            Bloom(color: 0xfbf0db, rx: 0.60, ry: 0.80, x: 1, y: 0),
            Bloom(color: 0xfbe7d8, rx: 0.70, ry: 0.90, x: 0.80, y: 1),
            Bloom(color: 0xe1f1e8, rx: 0.60, ry: 0.80, x: 0.15, y: 1),
        ])
}

/// faint white grain so panels read as fogged glass.
enum Grain {
    static let image: Image = {
        let side = 180
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        for i in 0..<(side * side) {
            let a = UInt8.random(in: 0...140)
            bytes[i * 4] = a
            bytes[i * 4 + 1] = a
            bytes[i * 4 + 2] = a
            bytes[i * 4 + 3] = a
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
            let cg = CGImage(
                width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider,
                decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return Image(nsImage: NSImage()) }
        return Image(decorative: cg, scale: 2)
    }()
}

/// layer 0
struct Backdrop: View {
    var body: some View { BloomField.backdrop.ignoresSafeArea() }
}

/// layer 1: frosted glass panel, white at 70% with grain.
struct FrostedPanel: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        ZStack {
            // the drop shadow sits outside the glass only, like css box-shadow.
            shape.fill(Color.white)
                .shadow(color: P.panelShadow.opacity(0.16), radius: 20, y: 18)
                .mask {
                    ZStack {
                        Rectangle().padding(-90)
                        shape.blendMode(.destinationOut)
                    }.compositingGroup()
                }
            shape.fill(Color.white.opacity(0.70))
            Grain.image.resizable(resizingMode: .tile).opacity(0.35).blendMode(.softLight).clipShape(shape)
            shape.strokeBorder(Color.white.opacity(0.75), lineWidth: 1)
        }
        .allowsHitTesting(false)
    }
}

/// layer 2: shimmer box.
struct Shimmer: View {
    var radius: CGFloat
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        BloomField.inner.clipShape(shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.70), lineWidth: 1))
            .allowsHitTesting(false)
    }
}

/// layer 3: frosted white control. the main action is whiter, never darker.
struct Frost: View {
    var radius: CGFloat
    var primary = false
    var pressed = false
    var shadow = true
    var fill: Double? = nil
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let lift = shadow && !pressed
        shape.fill(Color.white.opacity(fill ?? (primary ? 0.94 : 0.84)))
            .overlay(shape.strokeBorder(Color.white.opacity(primary ? 1 : 0.90), lineWidth: 1))
            .shadow(color: P.controlShadow.opacity(shadow ? (primary ? 0.08 : 0.06) : 0), radius: 1, y: 1)
            .shadow(
                color: P.controlShadow.opacity(lift ? (primary ? 0.10 : 0.06) : 0), radius: primary ? 11 : 6,
                y: primary ? 8 : 4)
    }
}

extension View {
    func panel() -> some View { background { FrostedPanel() } }
    func shimmer(_ radius: CGFloat) -> some View { background { Shimmer(radius: radius) } }
}

struct PearlButton: ButtonStyle {
    var primary = false
    var small = false
    var fill = false
    var height: CGFloat? = nil
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(jakarta(primary ? 14 : 13.5, primary ? .semibold : .medium))
            .foregroundStyle(P.ink).lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, small ? 12 : 16)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: height ?? (small ? 36 : (primary ? 44 : 38)))
            .contentShape(Rectangle())
            .background { Frost(radius: 11, primary: primary, pressed: configuration.isPressed) }
            .offset(y: configuration.isPressed ? 1 : 0).opacity(enabled ? 1 : 0.5)
    }
}
struct Quiet: ButtonStyle {
    var color: Color = P.body
    var size: CGFloat = 12.5
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(jakarta(size, .medium)).foregroundStyle(color)
            .contentShape(Rectangle()).opacity(!enabled ? 0.42 : (configuration.isPressed ? 0.5 : 1))
    }
}
/// frosted round chip, like "4 moments".
struct Tag: View {
    let text: String
    var body: some View {
        Text(text).font(jakarta(12, .semibold)).foregroundStyle(P.ink)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background { Frost(radius: 99) }.fixedSize()
    }
}
struct Caption: View {
    let text: String
    var body: some View {
        Text(text).font(jakarta(11.5)).foregroundStyle(P.muted)
    }
}
struct ActionLabel: View {
    let symbol: String
    let text: String
    var primary = false
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 13, weight: .regular))
                .foregroundStyle(primary ? P.ink : P.muted)
            Text(text)
        }
    }
}
/// shimmer track with a frosted white selected segment.
struct GlassSegments<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value
    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, name in
                let on = selection == value
                Button {
                    selection = value
                } label: {
                    Text(name).font(jakarta(13, on ? .semibold : .medium))
                        .foregroundStyle(on ? P.ink : P.muted).lineLimit(1).minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .background { if on { Frost(radius: 8) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            }
        }.padding(3).shimmer(11)
    }
}
/// a panel's title row. pass Text so one word can be the italic accent.
struct Masthead: View {
    let title: Text
    var size: CGFloat = 15
    var detail: String? = nil
    init(_ title: Text, size: CGFloat = 15, detail: String? = nil) {
        self.title = title
        self.size = size
        self.detail = detail
    }
    var body: some View {
        HStack(spacing: 9) {
            title.font(jakarta(size, .bold)).tracking(size > 16 ? -0.4 : -0.2).foregroundStyle(P.ink)
                .lineLimit(1)
            Spacer(minLength: 4)
            if let detail { Tag(text: detail) }
        }.frame(height: 56)
    }
}

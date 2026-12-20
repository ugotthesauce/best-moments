import SwiftUI

extension Color {
    init(pearl n: Int, alpha: Double = 1) {
        self.init(
            .sRGB, red: Double((n >> 16) & 255) / 255, green: Double((n >> 8) & 255) / 255,
            blue: Double(n & 255) / 255, opacity: alpha)
    }
}
enum Palette {
    static let ink = Color(pearl: 0x302b26)
    static let secondary = Color(pearl: 0x695b4e)
    static let accent = Color(pearl: 0x90593e)
    static let deep = Color(pearl: 0x68402c)
    static let honey = Color(pearl: 0xc49766)
    static let edge = Color(pearl: 0xdfcdb6)
    static let shadow = Color(pearl: 0x784c2a)
    static let line = shadow.opacity(0.15)
    static let vanilla = Color(pearl: 0xfffbf1)
    static let cream = Color(pearl: 0xfff5dd)
    static let pink = Color(pearl: 0xffdfd9)
    static let muted = Color(pearl: 0xbfa88e)
}
typealias P = Palette

struct PearlBackground: View {
    var body: some View {
        GeometryReader { box in
            let size = box.size
            ZStack {
                LinearGradient(
                    colors: [
                        Color(pearl: 0xfff9ef), Color(pearl: 0xf9ecd3), .white, Color(pearl: 0xfff6e6),
                        Color(pearl: 0xfff5ea),
                    ], startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(
                    colors: [P.pink.opacity(0.86), .clear], center: .init(x: 0.97, y: 0.95), startRadius: 1,
                    endRadius: size.width * 0.36)
                RadialGradient(
                    colors: [Color(pearl: 0xffded5).opacity(0.60), .clear], center: .init(x: 0.12, y: 0.10),
                    startRadius: 2, endRadius: size.width * 0.37)
                RadialGradient(
                    colors: [Color(pearl: 0xf3d9a5).opacity(0.50), .clear], center: .init(x: 0.04, y: 0.71),
                    startRadius: 1, endRadius: size.width * 0.34)
                RadialGradient(
                    colors: [.white.opacity(0.95), .clear], center: .init(x: 0.5, y: 0.45), startRadius: 1,
                    endRadius: size.width * 0.45)
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0.55), location: 0),
                        .init(color: .white.opacity(0.07), location: 0.22),
                        .init(color: .white.opacity(0.58), location: 0.39),
                        .init(color: .clear, location: 0.5),
                        .init(color: .white.opacity(0.62), location: 0.7),
                        .init(color: .clear, location: 0.91),
                    ],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }.allowsHitTesting(false)
    }
}
struct GlassPanel: View {
    var right = false
    var body: some View {
        LinearGradient(
            colors: [.white.opacity(0.59), .white.opacity(0.25), .white.opacity(0.6), .white.opacity(0.34)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        .overlay(
            RadialGradient(
                colors: [P.pink.opacity(right ? 0.29 : 0.24), .clear],
                center: right ? .init(x: 0.05, y: 0.93) : .init(x: 0.95, y: 0.18),
                startRadius: 0, endRadius: 245)
        )
        .overlay(
            RadialGradient(
                colors: [Color(pearl: 0xf5dfb7).opacity(0.3), .clear],
                center: right ? .init(x: 1, y: 0.12) : .init(x: 0.07, y: 0.55),
                startRadius: 0, endRadius: 280))
    }
}
struct PearlFace: View {
    var rounded: CGFloat = 10
    var highlighted = false
    var pressed = false
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: rounded, style: .continuous)
        shape.fill(
            LinearGradient(
                colors: [
                    .white, .white, highlighted ? P.vanilla : Color(pearl: 0xfffdf8),
                    highlighted ? Color(pearl: 0xfff8e9) : P.vanilla,
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .overlay(shape.strokeBorder(.white.opacity(0.96), lineWidth: 1.2))
        .overlay(
            shape.stroke(
                (highlighted ? P.honey : P.shadow).opacity(pressed ? 0.49 : (highlighted ? 0.42 : 0.15)),
                lineWidth: 0.8)
        )
        .shadow(color: P.shadow.opacity(pressed ? 0.03 : 0.13), radius: pressed ? 0.7 : 2.0, y: pressed ? 0 : 1.9)
        .shadow(color: P.shadow.opacity(pressed ? 0 : 0.075), radius: 6, y: 4)
    }
}
struct PearlButton: ButtonStyle {
    var primary = false
    var small = false
    var fill = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: small ? 11.5 : 13, weight: primary ? .semibold : .medium))
            .foregroundStyle(P.ink).lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, small ? 10 : 13)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: small ? 29 : 39)
            .contentShape(Rectangle())
            .background { PearlFace(rounded: small ? 8 : 10, highlighted: primary, pressed: configuration.isPressed) }
            .offset(y: configuration.isPressed ? 1 : 0).opacity(enabled ? 1 : 0.5)
    }
}
struct Quiet: ButtonStyle {
    var color: Color = P.secondary
    var size: CGFloat = 11.5
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: size, weight: .medium)).foregroundStyle(color)
            .contentShape(Rectangle()).opacity(!enabled ? 0.42 : (configuration.isPressed ? 0.5 : 1))
    }
}
struct Tag: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 11, weight: .medium)).foregroundStyle(P.secondary)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(.white.opacity(0.58), in: Capsule())
            .overlay(Capsule().stroke(P.line, lineWidth: 0.7)).fixedSize()
    }
}
struct Caption: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 11, weight: .medium)).foregroundStyle(P.secondary)
    }
}
struct ActionLabel: View {
    let symbol: String
    let text: String
    var primary = false
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol).foregroundStyle(primary ? P.accent : P.ink)
            Text(text)
        }
    }
}
struct GlassSegments<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value
    var body: some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.0) { value, name in
                Button {
                    selection = value
                } label: {
                    Text(name).font(.system(size: 12, weight: selection == value ? .semibold : .regular))
                        .foregroundStyle(selection == value ? P.ink : P.secondary)
                        .frame(maxWidth: .infinity, minHeight: 29)
                        .background {
                            if selection == value {
                                RoundedRectangle(cornerRadius: 7).fill(.white).shadow(
                                    color: P.shadow.opacity(0.15), radius: 2, y: 1)
                            }
                        }.contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityAddTraits(selection == value ? .isSelected : [])
            }
        }.padding(4).background(P.shadow.opacity(0.065), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(P.line, lineWidth: 0.65))
    }
}
struct Masthead: View {
    let symbol: String
    let name: String
    var detail: String? = nil
    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: symbol).font(.system(size: 16, weight: .medium)).foregroundStyle(P.accent)
            Text(name).font(.system(size: 16, weight: .semibold)).tracking(-0.4).lineLimit(1)
            Spacer(minLength: 4)
            if let detail { Tag(text: detail) }
        }.frame(height: 26)
    }
}

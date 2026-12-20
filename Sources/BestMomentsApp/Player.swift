import MomentsCore
import SwiftUI

struct Stage: View {
    @Bindable var desk: Desk
    let media: MediaInfo
    var player: Transport { desk.playback }
    var body: some View {
        ZStack {
            Color(white: 0.065)
            FilmView(player: player.player).allowsHitTesting(false)
            Color.clear.contentShape(Rectangle()).onTapGesture { player.toggle() }
            VStack(spacing: 0) {
                HStack {
                    Text(badge).modifier(StageTag())
                    Spacer()
                    Text(
                        desk.playingSelection
                            ? lengthText(player.range.upperBound - player.range.lowerBound) + " clip"
                            : stamp(media.duration)
                    ).modifier(StageTag())
                }.padding(15)
                Spacer()
                HStack {
                    Text(displayTime).font(.system(size: 12, weight: .medium)).monospacedDigit()
                    Spacer()
                    if media.hasAudio {
                        Button {
                            player.muted.toggle()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: player.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                Text(player.muted ? "sound off" : "sound on")
                            }.font(.system(size: 12, weight: .medium)).contentShape(Rectangle())
                        }.buttonStyle(.plain).help(player.muted ? "play original audio" : "mute")
                    } else {
                        Text("no audio").font(.system(size: 11))
                    }
                }.foregroundStyle(.white).shadow(color: .black.opacity(0.27), radius: 3).padding(17).padding(.top, 18)
                    .background(
                        LinearGradient(colors: [.clear, .black.opacity(0.54)], startPoint: .top, endPoint: .bottom))
            }
            if let message = player.playbackError {
                Text(message).foregroundStyle(.white).multilineTextAlignment(.center).padding().background(
                    .black.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
            } else if !player.playing && !player.seeking {
                Button {
                    player.toggle()
                } label: {
                    Image(systemName: player.finished ? "arrow.counterclockwise" : "play.fill")
                        .font(.system(size: 23, weight: .medium)).offset(x: player.finished ? 0 : 2)
                        .foregroundStyle(Color(pearl: 0x353535)).frame(width: 62, height: 62)
                        .background(.white.opacity(0.88), in: Circle()).shadow(
                            color: .black.opacity(0.10), radius: 5, y: 2)
                }.buttonStyle(.plain).accessibilityLabel(player.finished ? "replay video" : "play video")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).clipShape(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(.black.opacity(0.11), lineWidth: 0.65))
    }
    private var badge: String {
        if desk.panel == .trim { return desk.savedGroup ? "adjusting saved clip" : "adjusting pick \(desk.number)" }
        if desk.savedGroup && desk.playingSelection { return "saved clip" }
        guard desk.playingSelection, let m = desk.active else { return "original video" }
        return "previewing pick \(desk.number) · \(lengthText(m.duration))"
    }
    private var displayTime: String {
        if desk.playingSelection && !player.playing && !player.finished
            && abs(player.position - player.range.lowerBound) < 0.1
        {
            return "\(stamp(player.range.lowerBound,precise:true)) – \(stamp(player.range.upperBound,precise:true))"
        }
        return "\(stamp(player.position,precise:true)) / \(stamp(player.range.upperBound,precise:true))"
    }
}
struct StageTag: ViewModifier {
    func body(content: Content) -> some View {
        content.font(.system(size: 11, weight: .medium)).tracking(0.15).foregroundStyle(.white)
            .padding(.horizontal, 9).padding(.vertical, 6)
            .background(Color(pearl: 0x172d34).opacity(0.61), in: RoundedRectangle(cornerRadius: 7))
    }
}

struct ClipTimeline: View {
    @Bindable var desk: Desk
    let media: MediaInfo
    private var visible: [Moment] { desk.panel == .picks ? desk.review?.moments ?? [] : [] }
    struct Marker: Identifiable {
        let id: UUID
        let number: Int
        let left: Double
        let width: Double
    }
    /// Markers expand to usable targets on long videos; distribute touching labels
    /// without swapping identities. Thin in-place ticks preserve exact source times.
    static func markers(moments: [Moment], width: Double, duration: Double) -> [Marker] {
        guard duration > 0, width > Double(moments.count) * 2 else { return [] }
        let u = width / duration
        let minWidth = min(24, width / Double(max(1, moments.count)) - 2)
        var leftEdge = 0.0
        var result = [Marker]()
        for (i, m) in moments.enumerated() {
            let right = max(leftEdge, width - Double(moments.count - i - 1) * (minWidth + 1))
            let len = min(right - leftEdge, max(minWidth, m.duration * u - 1))
            let left = min(right - len, max(leftEdge, (m.start + m.end) / 2 * u - len / 2))
            result.append(Marker(id: m.id, number: i + 1, left: left, width: len))
            leftEdge = left + len + 1
        }
        return result
    }
    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { box in
                let w = box.size.width
                let scale = w / media.duration
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 7).fill(
                        LinearGradient(
                            colors: [Color(pearl: 0xf2e4ce), Color(pearl: 0xfff8ee)], startPoint: .top,
                            endPoint: .bottom))
                    Canvas { ctx, size in
                        var ticks = Path()
                        for x in stride(from: 0.5, to: size.width, by: 11) {
                            ticks.move(to: CGPoint(x: x, y: 0))
                            ticks.addLine(to: CGPoint(x: x, y: size.height))
                        }
                        ctx.stroke(ticks, with: .color(P.shadow.opacity(0.17)), lineWidth: 0.8)
                    }.allowsHitTesting(false)
                    if desk.panel == .trim {
                        RoundedRectangle(cornerRadius: 4).fill(P.accent.opacity(0.46))
                            .frame(width: max(1, (desk.trimEnd - desk.trimStart) * scale), height: 34)
                            .offset(x: desk.trimStart * scale)
                    }
                    Color.clear.contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0).onChanged { value in
                                guard !desk.busy && desk.panel != .trim else { return }
                                desk.seek(min(media.duration, max(0, value.location.x / scale)))
                            }
                        )
                        .accessibilityLabel("video timeline")
                    ForEach(Self.markers(moments: visible, width: w, duration: media.duration)) { marker in
                        let active = !desk.showFull && marker.id == desk.selection
                        Button {
                            desk.choose(marker.id)
                        } label: {
                            Text(desk.savedGroup ? "✓" : String(marker.number)).font(
                                .system(size: 11, weight: .semibold)
                            ).monospacedDigit()
                                .foregroundStyle(active ? .white : P.deep).frame(width: marker.width, height: 34)
                                .background(
                                    active ? P.accent : Color(pearl: 0xead2ac), in: RoundedRectangle(cornerRadius: 4)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4).stroke(P.accent.opacity(0.40), lineWidth: 0.8)
                                )
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain).offset(x: marker.left).accessibilityLabel(
                            desk.savedGroup ? "saved selection" : "timeline pick \(marker.number)"
                        )
                        .accessibilityIdentifier("timeline-pick-\(marker.number)")
                        .accessibilityAddTraits(active ? .isSelected : [])
                        .help(
                            desk.savedGroup
                                ? "replay this clip"
                                : "\(marker.number) · \(desk.review?.moment(marker.id)?.title ?? "")")
                    }
                    Rectangle().fill(P.ink).frame(width: 1.7, height: 34)
                        .offset(x: min(w - 1.7, max(0, desk.playback.position * scale)))
                        .allowsHitTesting(false)
                }.frame(height: 34).clipShape(RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(P.line, lineWidth: 0.75))
                    .overlay(alignment: .bottomLeading) {
                        ForEach(visible) { m in
                            Rectangle().fill(P.deep.opacity(0.65)).frame(
                                width: max(1, m.duration * scale), height: 2.0
                            )
                            .offset(x: m.start * scale, y: 3).allowsHitTesting(false)
                        }
                    }
            }.frame(height: 34)
            HStack {
                Text("0:00")
                Spacer()
                if desk.playingSelection {
                    Text(
                        "selected \(stamp(desk.playback.range.lowerBound,precise:true)) – \(stamp(desk.playback.range.upperBound,precise:true))"
                    )
                    .foregroundStyle(P.accent)
                } else {
                    Text("full video")
                }
                Spacer()
                Text(stamp(media.duration))
            }.font(.system(size: 11.5)).monospacedDigit().foregroundStyle(P.secondary)
        }
    }
}

struct CenterColumn: View {
    @Bindable var desk: Desk
    let media: MediaInfo
    private var label: String {
        guard desk.playingSelection, let m = desk.active else { return "original video · \(stamp(media.duration))" }
        if desk.panel == .trim { return "current trim · \(lengthText(desk.trimEnd - desk.trimStart))" }
        if desk.savedGroup { return "saved clip · \(lengthText(m.duration))" }
        return "pick \(desk.number)\(m.favorite ? " · top pick" : "") · \(lengthText(m.duration))"
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Stage(desk: desk, media: media).frame(minHeight: 175)
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(desk.playingSelection ? (desk.active?.title ?? media.name) : media.name)
                        .font(.system(size: 15, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                    Text(label).font(.system(size: 11.5)).foregroundStyle(P.secondary)
                }
                Spacer(minLength: 4)
                if desk.panel == .picks {
                    Button {
                        desk.toggleFull()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "film")
                            Text(desk.showFull ? "back to clip" : "full video")
                        }
                    }.buttonStyle(Quiet()).disabled(desk.busy)
                }
            }
            ClipTimeline(desk: desk, media: media)
            HStack(spacing: 10) {
                Button {
                    desk.playback.toggle()
                } label: {
                    Image(systemName: desk.playback.playing ? "pause.fill" : "play.fill").font(.system(size: 12))
                        .frame(width: 13)
                }.buttonStyle(PearlButton()).accessibilityLabel(desk.playback.playing ? "pause" : "play")
                Button("replay") { desk.playback.replay() }.buttonStyle(PearlButton())
                Spacer()
                if desk.panel == .picks, let review = desk.review, review.moments.count > 1 {
                    Button {
                        desk.next()
                    } label: {
                        HStack(spacing: 8) {
                            Text(desk.number == review.moments.count ? "first pick" : "next pick")
                            Image(systemName: "arrow.right").foregroundStyle(P.accent)
                        }
                    }.buttonStyle(PearlButton(primary: true)).disabled(desk.busy)
                } else if desk.panel == .setup && desk.review != nil && !desk.savedGroup {
                    Button("back to picks") { desk.showPicks() }.buttonStyle(PearlButton(primary: true))
                } else if desk.panel == .setup {
                    Caption(text: "ready when you are")
                }
            }
            Text(
                desk.panel == .picks
                    ? "space to play or pause  ·  choose any pick to preview it here."
                    : "space to play or pause  ·  your original stays intact."
            )
            .font(.system(size: 11.5)).foregroundStyle(P.secondary).lineLimit(1).minimumScaleFactor(0.85)
        }.padding(.horizontal, 23).padding(.vertical, 20)
    }
}

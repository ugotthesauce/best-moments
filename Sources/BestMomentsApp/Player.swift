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
                }
                Spacer()
                HStack {
                    Text(displayTime).monospacedDigit().modifier(StageTag(strong: true))
                    Spacer()
                    if media.hasAudio {
                        Button {
                            player.muted.toggle()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: player.muted ? "speaker.slash" : "speaker.wave.2")
                                    .font(.system(size: 11))
                                Text(player.muted ? "sound off" : "sound on")
                            }.modifier(StageTag()).contentShape(Capsule())
                        }.buttonStyle(.plain).help(player.muted ? "play original audio" : "mute")
                    } else {
                        Text("no audio").modifier(StageTag())
                    }
                }
            }.padding(.horizontal, 14).padding(.vertical, 12)
            if let message = player.playbackError {
                Text(message).font(jakarta(13, .medium)).foregroundStyle(P.ink).multilineTextAlignment(.center)
                    .padding().background { Frost(radius: 13, primary: true) }
            } else if !player.playing && !player.seeking {
                Button {
                    player.toggle()
                } label: {
                    Image(systemName: player.finished ? "arrow.counterclockwise" : "play.fill")
                        .font(.system(size: 22, weight: .medium)).offset(x: player.finished ? 0 : 2)
                        .foregroundStyle(P.ink).frame(width: 62, height: 62)
                        .background { Frost(radius: 31, primary: true) }.contentShape(Circle())
                }.buttonStyle(.plain).accessibilityLabel(player.finished ? "replay video" : "play video")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: P.cardShadow.opacity(0.18), radius: 13, y: 10)
    }
    private var badge: String {
        if desk.panel == .trim { return desk.savedGroup ? "adjusting saved clip" : "adjusting moment \(desk.number)" }
        if desk.savedGroup && desk.playingSelection { return "saved clip" }
        guard desk.playingSelection, let m = desk.active else { return "original video" }
        return "previewing moment \(desk.number) · \(lengthText(m.duration))"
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
/// frosted round label on top of the video. the video itself is never tinted.
struct StageTag: ViewModifier {
    var strong = false
    func body(content: Content) -> some View {
        content.font(jakarta(strong ? 12.5 : 12, .semibold)).foregroundStyle(P.ink)
            .padding(.horizontal, 11).padding(.vertical, 5)
            .background { Frost(radius: 99) }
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
        VStack(spacing: 6) {
            GeometryReader { box in
                let w = box.size.width
                let scale = w / media.duration
                ZStack(alignment: .topLeading) {
                    Shimmer(radius: 11)
                    Canvas { ctx, size in
                        var ticks = Path()
                        for i in 1..<40 {
                            let x = (size.width * Double(i) / 40).rounded() + 0.5
                            ticks.move(to: CGPoint(x: x, y: 14))
                            ticks.addLine(to: CGPoint(x: x, y: size.height - 14))
                        }
                        ctx.stroke(ticks, with: .color(.white.opacity(0.55)), lineWidth: 1)
                    }.allowsHitTesting(false)
                    if desk.panel == .trim {
                        Frost(radius: 7, primary: true)
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .stroke(P.ink.opacity(0.55), lineWidth: 2).padding(-2)
                            )
                            .frame(width: max(1, (desk.trimEnd - desk.trimStart) * scale), height: 30)
                            .offset(x: desk.trimStart * scale, y: 6)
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
                        let label = desk.savedGroup ? "✓" : String(marker.number)
                        if active, let m = desk.review?.moment(marker.id) {
                            // the selected moment's block: click or drag inside it to jump within the clip.
                            Text(label).font(jakarta(12, .bold)).monospacedDigit().foregroundStyle(P.ink)
                                .frame(width: marker.width, height: 30)
                                .background { Frost(radius: 7, primary: true) }
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(P.ink.opacity(0.55), lineWidth: 2).padding(-2)
                                )
                                .contentShape(Rectangle())
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { value in
                                            desk.scrub(to: m.start + Self.fraction(value.location.x, marker.width) * m.duration)
                                        }
                                        .onEnded { value in
                                            desk.endScrub(at: m.start + Self.fraction(value.location.x, marker.width) * m.duration)
                                        }
                                )
                                .offset(x: marker.left, y: 6)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(
                                    desk.savedGroup ? "saved selection" : "timeline moment \(marker.number), selected")
                                .accessibilityValue(stamp(desk.playback.position, precise: true))
                                .accessibilityAdjustableAction { direction in
                                    switch direction {
                                    case .increment: desk.stepInMoment(0.5)
                                    case .decrement: desk.stepInMoment(-0.5)
                                    @unknown default: break
                                    }
                                }
                                .accessibilityIdentifier("timeline-moment-\(marker.number)")
                                .accessibilityAddTraits(.isSelected)
                                .help("click or drag to jump anywhere in this moment")
                        } else {
                            Button {
                                desk.choose(marker.id)
                            } label: {
                                Text(label).font(jakarta(12, .semibold)).monospacedDigit().foregroundStyle(P.ink)
                                    .frame(width: marker.width, height: 30)
                                    .background { Frost(radius: 7) }
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).offset(x: marker.left, y: 6).accessibilityLabel(
                                desk.savedGroup ? "saved selection" : "timeline moment \(marker.number)"
                            )
                            .accessibilityIdentifier("timeline-moment-\(marker.number)")
                            .help(
                                desk.savedGroup
                                    ? "replay this clip"
                                    : "\(marker.number) · \(desk.review?.moment(marker.id)?.title ?? "")")
                        }
                    }
                    Rectangle().fill(P.ink).frame(width: 1.5, height: 42)
                        .offset(x: min(w - 1.5, max(0, desk.playback.position * scale)))
                        .allowsHitTesting(false)
                }.frame(height: 42).clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(alignment: .bottomLeading) {
                        ForEach(visible) { m in
                            Rectangle().fill(P.ink.opacity(0.3)).frame(width: max(1, m.duration * scale), height: 2)
                                .offset(x: m.start * scale, y: -2).allowsHitTesting(false)
                        }
                    }
            }.frame(height: 42)
            HStack {
                Text("0:00")
                Spacer()
                if desk.playingSelection {
                    Text(
                        "selected \(stamp(desk.playback.range.lowerBound,precise:true)) – \(stamp(desk.playback.range.upperBound,precise:true))"
                    )
                    .font(jakarta(11.5, .semibold)).foregroundStyle(P.body)
                } else {
                    Text("full video")
                }
                Spacer()
                Text(stamp(media.duration))
            }.font(jakarta(11.5)).monospacedDigit().foregroundStyle(P.muted)
        }
    }
    static func fraction(_ x: Double, _ width: Double) -> Double {
        guard width > 0 else { return 0 }
        return min(1, max(0, x / width))
    }
}

/// "this moment": a thin line for the selected clip. click or drag anywhere on it to jump to that time.
struct MomentScrubber: View {
    @Bindable var desk: Desk
    var body: some View {
        let range = desk.playback.range
        let length = max(0.001, range.upperBound - range.lowerBound)
        let now = min(range.upperBound, max(range.lowerBound, desk.playback.position))
        let done = (now - range.lowerBound) / length
        HStack(spacing: 10) {
            Text("this moment").font(jakarta(11.5, .semibold)).foregroundStyle(P.body).fixedSize()
            Text(stamp(range.lowerBound, precise: true)).font(jakarta(11.5)).monospacedDigit()
                .foregroundStyle(P.muted).fixedSize()
            GeometryReader { box in
                let w = box.size.width
                let x = w * done
                ZStack(alignment: .leading) {
                    Shimmer(radius: 7).frame(height: 14)
                    Frost(radius: 5, shadow: false).frame(width: max(0, x), height: 10).padding(.leading, 2)
                    Frost(radius: 10, primary: true).frame(width: 20, height: 20).offset(x: x - 10)
                    Text(stamp(now, precise: true)).font(jakarta(11, .semibold)).monospacedDigit()
                        .foregroundStyle(P.ink).padding(.horizontal, 8).padding(.vertical, 2)
                        .background { Frost(radius: 99) }.fixedSize()
                        .position(x: min(max(x, 24), max(24, w - 24)), y: -11)
                        .allowsHitTesting(false)
                }
                .frame(width: w, height: 20)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            desk.scrub(to: range.lowerBound + ClipTimeline.fraction(value.location.x, w) * length)
                        }
                        .onEnded { value in
                            desk.endScrub(at: range.lowerBound + ClipTimeline.fraction(value.location.x, w) * length)
                        }
                )
            }.frame(height: 20)
            Text(stamp(range.upperBound, precise: true)).font(jakarta(11.5)).monospacedDigit()
                .foregroundStyle(P.muted).fixedSize()
        }
        .padding(.top, 16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("jump within this moment")
        .accessibilityValue(
            "\(stamp(now, precise: true)), from \(stamp(range.lowerBound, precise: true)) to \(stamp(range.upperBound, precise: true))"
        )
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: desk.stepInMoment(0.5)
            case .decrement: desk.stepInMoment(-0.5)
            @unknown default: break
            }
        }
        .help("click or drag to jump anywhere in this moment · shift + arrow keys move one second")
    }
}

struct CenterColumn: View {
    @Bindable var desk: Desk
    let media: MediaInfo
    private var label: String {
        guard desk.playingSelection, let m = desk.active else { return "original video · \(stamp(media.duration))" }
        if desk.panel == .trim { return "current trim · \(lengthText(desk.trimEnd - desk.trimStart))" }
        if desk.savedGroup { return "saved clip · \(lengthText(m.duration))" }
        return "moment \(desk.number)\(m.favorite ? " · top choice" : "") · \(lengthText(m.duration))"
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Stage(desk: desk, media: media).frame(minHeight: 175)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(desk.playingSelection ? (desk.active?.title ?? media.name) : media.name)
                        .font(jakarta(16, .bold)).tracking(-0.3).foregroundStyle(P.ink).lineLimit(1)
                        .truncationMode(.middle)
                    Text(label).font(jakarta(12.5)).foregroundStyle(P.muted)
                }
                Spacer(minLength: 4)
                if desk.panel == .picks {
                    Button {
                        desk.toggleFull()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "film").foregroundStyle(P.muted)
                            Text(desk.showFull ? "back to clip" : "full video")
                        }
                    }.buttonStyle(Quiet()).disabled(desk.busy)
                }
            }
            ClipTimeline(desk: desk, media: media)
            if desk.panel == .picks && desk.playingSelection {
                MomentScrubber(desk: desk)
            }
            HStack(spacing: 8) {
                Button {
                    desk.playback.toggle()
                } label: {
                    Image(systemName: desk.playback.playing ? "pause.fill" : "play.fill").font(.system(size: 12))
                        .frame(width: 14)
                }.buttonStyle(PearlButton(small: true)).accessibilityLabel(desk.playback.playing ? "pause" : "play")
                Button("replay") { desk.playback.replay() }.buttonStyle(PearlButton())
                Text(
                    desk.panel == .picks
                        ? "space to play or pause · click a clip’s line to jump anywhere in it."
                        : "space to play or pause · your original stays intact."
                )
                .font(jakarta(12)).foregroundStyle(P.muted).multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.8).frame(maxWidth: .infinity)
                if desk.panel == .picks, let review = desk.review, review.moments.count > 1 {
                    Button {
                        desk.next()
                    } label: {
                        HStack(spacing: 8) {
                            Text(desk.number == review.moments.count ? "first moment" : "next moment")
                            Image(systemName: "arrow.right").foregroundStyle(P.muted)
                        }
                    }.buttonStyle(PearlButton()).disabled(desk.busy)
                } else if desk.panel == .setup && desk.review != nil && !desk.savedGroup {
                    Button("back to moments") { desk.showPicks() }.buttonStyle(PearlButton())
                } else if desk.panel == .setup {
                    Caption(text: "ready when you are")
                }
            }
        }.padding(.horizontal, 18).padding(.bottom, 14)
    }
}

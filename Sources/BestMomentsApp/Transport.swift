import AVFoundation
import AppKit
import MomentsCore
import SwiftUI

@MainActor @Observable final class Transport {
    @ObservationIgnored let player = AVPlayer()
    private(set) var position: Double = 0
    private(set) var playing = false
    private(set) var range: ClosedRange<Double> = 0...0
    private(set) var finished = false
    private(set) var seeking = false
    private(set) var playbackError: String?
    var muted: Bool = true { didSet { player.isMuted = muted } }

    @ObservationIgnored private var tick: Any?
    @ObservationIgnored private var status: NSKeyValueObservation?
    @ObservationIgnored private var ended: NSObjectProtocol?
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var step = 1.0 / 30
    @ObservationIgnored private var duration: Double = 0
    init() {
        player.isMuted = true
        player.actionAtItemEnd = .pause
    }

    func load(_ info: MediaInfo) {
        unload()
        let asset = AVURLAsset(url: info.url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        let item = AVPlayerItem(asset: asset)
        duration = info.duration
        step = info.step
        range = 0...duration
        player.replaceCurrentItem(with: item)
        tick = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 30), queue: .main) {
            [weak self, weak item] time in
            MainActor.assumeIsolated {
                guard let self, let item, self.player.currentItem === item, !self.seeking,
                    !self.finished, time.isValid, time.seconds.isFinite
                else { return }
                let t = self.player.currentTime().seconds
                guard t.isFinite else { return }
                self.position = max(self.range.lowerBound, min(self.range.upperBound, t))
                if self.playing && t >= self.range.upperBound - 0.002 { self.finish() }
            }
        }
        status = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            if item.status == .failed {
                Task { @MainActor [weak self] in
                    guard self?.player.currentItem === item else { return }
                    self?.playbackError = "playback stopped. check that your video is still available."
                    self?.pause()
                }
            }
        }
        ended = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
        ) { [weak self, weak item] _ in
            MainActor.assumeIsolated {
                guard let self, let item, self.player.currentItem === item, !self.seeking,
                    self.player.currentTime().seconds >= self.range.upperBound - max(0.1, self.step)
                else { return }
                self.finish()
            }
        }
    }
    func unload() {
        pause()
        if let tick { player.removeTimeObserver(tick) }
        if let ended { NotificationCenter.default.removeObserver(ended) }
        tick = nil
        ended = nil
        status = nil
        player.replaceCurrentItem(with: nil)
        duration = 0
        position = 0
        range = 0...0
        finished = false
        playbackError = nil
    }
    func setRange(_ m: Moment?, autoplay: Bool = false) {
        guard duration > 0 else { return }
        pause()
        range = m.map { $0.start...$0.end } ?? 0...duration
        player.currentItem?.forwardPlaybackEndTime =
            m == nil ? .invalid : CMTime(seconds: range.upperBound, preferredTimescale: 60_000)
        player.currentItem?.reversePlaybackEndTime =
            m == nil ? .invalid : CMTime(seconds: range.lowerBound, preferredTimescale: 60_000)
        seek(range.lowerBound, play: autoplay)
    }
    func seek(_ t: Double, play: Bool = false) {
        guard duration > 0, t.isFinite else { return }
        pause()
        finished = false
        let target = max(range.lowerBound, min(max(range.lowerBound, range.upperBound - step), t))
        let request = UUID()
        generation = request
        seeking = true
        position = target
        player.seek(
            to: CMTime(seconds: target, preferredTimescale: 60_000), toleranceBefore: .zero, toleranceAfter: .zero
        ) { [weak self] done in
            Task { @MainActor in
                guard let self, self.generation == request else { return }
                self.seeking = false
                if done && play { self.play() }
            }
        }
    }
    private func finish() {
        player.pause()
        playing = false
        finished = true
        position = range.upperBound
    }
    private func play() {
        guard !seeking, duration > 0 else { return }
        player.play()
        playing = true
    }
    func pause() {
        generation = UUID()
        player.pause()
        playing = false
        seeking = false
    }
    func toggle() {
        if playing {
            pause()
        } else if finished || position >= range.upperBound - 0.005 {
            replay()
        } else if seeking {
            seek(position, play: true)
        } else {
            play()
        }
    }
    func replay() { seek(range.lowerBound, play: true) }
    func nudge(_ sign: Int) { seek(position + Double(sign) * step) }
}

private final class VideoSurface: NSView {
    private let surface = AVPlayerLayer()
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        surface.videoGravity = .resizeAspect
        surface.backgroundColor = NSColor(calibratedWhite: 0.067, alpha: 1).cgColor
        layer = surface
    }
    required init?(coder: NSCoder) { nil }
    func connect(_ player: AVPlayer?) {
        if surface.player !== player { surface.player = player }
    }
}
struct FilmView: NSViewRepresentable {
    let player: AVPlayer
    func makeNSView(context: Context) -> NSView {
        let v = VideoSurface(frame: .zero)
        v.connect(player)
        return v
    }
    func updateNSView(_ nsView: NSView, context: Context) { (nsView as? VideoSurface)?.connect(player) }
    static func dismantleNSView(_ v: NSView, coordinator: ()) { (v as? VideoSurface)?.connect(nil) }
}

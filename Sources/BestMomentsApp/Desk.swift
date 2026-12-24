import AVFoundation
import MomentsCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor @Observable final class Desk {
    enum Panel { case setup, scanning, picks, saved, trim }
    enum Notice {
        case info(String)
        case error(String)
        case exported(URL)
    }
    private(set) var video: MediaInfo?
    private(set) var review: Review?
    private(set) var selection: UUID?
    private(set) var panel: Panel = .setup
    private(set) var loading = false
    private(set) var exporting = false
    private(set) var keeps: [SavedClip] = []
    private(set) var savedGroup = false
    private(set) var progress = ProgressNote(0, "")
    private(set) var failure: String?
    private(set) var thumbnails: [UUID: NSImage] = [:]
    private(set) var showFull = true
    var banner: Notice?
    var count = 4
    var size = ClipSize.short
    var vibe = Vibe.best
    var brief = ""
    var mode: ReviewMode {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: "reviewMode")
            failure = nil
        }
    }
    var trimStart: Double = 0
    var trimEnd: Double = 0
    var dragging = false
    let playback = Transport()
    @ObservationIgnored private var store: ClipStore
    @ObservationIgnored private var analysisTask: Task<Void, Never>?
    @ObservationIgnored private var openTask: Task<Void, Never>?
    @ObservationIgnored private var exportTask: Task<Void, Never>?
    @ObservationIgnored private var thumbTask: Task<Void, Never>?
    @ObservationIgnored private var messageTask: Task<Void, Never>?
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var libraryReadable = true
    @ObservationIgnored private var lastPanel = Panel.setup
    @ObservationIgnored private var previousReview: Review?
    @ObservationIgnored private var previousSelection: UUID?
    @ObservationIgnored private var suggestionSource: URL?
    @ObservationIgnored private var resumeAfterScrub: Bool?

    init(store: ClipStore = ClipStore()) {
        self.store = store
        self.mode =
            ReviewMode(rawValue: UserDefaults.standard.string(forKey: "reviewMode") ?? "")
            ?? (Analyzer.chatAvailable ? .chat : .local)
        do { keeps = try store.load() } catch {
            libraryReadable = false
            failure = MomentError.corrupt.localizedDescription
        }
        Analyzer.removePastJobs()
    }

    var active: Moment? { review?.moment(selection) }
    var number: Int { selection.flatMap { review?.slot($0) } ?? 0 }
    var playingSelection: Bool { !showFull && active != nil }
    var busy: Bool { loading || exporting || panel == .scanning }
    var canFind: Bool { video != nil && !busy }
    var canExport: Bool { playingSelection && !busy && panel == .picks }
    var bounds: ClosedRange<Double> {
        guard let selection else { return 0...0 }
        return review?.trimBounds(selection) ?? 0...0
    }
    var example: URL? { Bundle.main.url(forResource: "golden hour", withExtension: "mp4") }
    var hasPrevious: Bool { previousReview != nil }
    var visiblePicks: Review? { savedGroup ? previousReview : review }
    var suggestedDir: URL { ClipStore.exports }
    func openDialog() {
        guard !busy else { return }
        let chooser = NSOpenPanel()
        chooser.allowedContentTypes = [.movie, .video, .mpeg4Movie, .quickTimeMovie]
        chooser.allowsMultipleSelection = false
        chooser.canChooseDirectories = false
        chooser.prompt = "open video"
        chooser.message = "choose one video"
        if chooser.runModal() == .OK, let url = chooser.url { open(url) }
    }
    func open(_ url: URL, saved: SavedClip? = nil) {
        guard !exporting else {
            say(.info("let the current export finish first."))
            return
        }
        stopJobs()
        let run = UUID()
        generation = run
        loading = true
        failure = nil
        banner = nil
        playback.pause()
        if panel == .scanning { panel = .setup }
        if panel == .trim { cancelTrim() }
        openTask = Task { [weak self] in
            guard let self else { return }
            defer {
                if run == generation {
                    loading = false
                    openTask = nil
                }
            }
            do {
                if let saved { try saved.video.checkSource() }
                let info = try await Media.inspect(url)
                try Task.checkCancellation()
                guard generation == run else { return }
                if let saved {
                    if suggestionSource != nil && suggestionSource != url {
                        brief = ""
                        vibe = .best
                    }
                    suggestionSource = url
                    var m = saved.pick
                    m.favorite = true
                    let kept = try Review(video: info, mode: saved.mode, moments: [m], analyzed: 0)
                    if !savedGroup {
                        previousReview = review
                        previousSelection = selection
                    }
                    savedGroup = true
                    video = info
                    playback.load(info)
                    install(kept, focus: m.id)
                } else {
                    previousReview = nil
                    previousSelection = nil
                    savedGroup = false
                    video = info
                    review = nil
                    thumbnails = [:]
                    selection = nil
                    playback.load(info)
                    panel = .setup
                    showFull = true
                    if suggestionSource != nil && suggestionSource != url {
                        brief = ""
                        vibe = .best
                    }
                    suggestionSource = url
                }
            } catch is CancellationError {} catch {
                if run == generation { say(.error(describe(error, .unsupported))) }
            }
        }
    }
    func restorePrevious() {
        guard let previousReview, !busy else { return }
        do {
            try previousReview.video.checkSource()
            savedGroup = false
            video = previousReview.video
            playback.load(previousReview.video)
            if suggestionSource != previousReview.video.url {
                brief = ""
                vibe = .best
            }
            suggestionSource = previousReview.video.url
            install(previousReview, focus: previousSelection)
            self.previousReview = nil
            previousSelection = nil
        } catch { say(.error(describe(error, .missing))) }
    }
    func setup() {
        guard !busy else { return }
        panel = .setup
        failure = nil
        banner = nil
        if !showFull { playback.setRange(nil) }
        showFull = true
    }
    func preset(_ chosen: Vibe) {
        vibe = chosen
        if mode == .chat { brief = "" }
    }
    func fullVideo() {
        guard !busy else { return }
        guard video != nil else {
            openDialog()
            return
        }
        if panel == .trim { cancelTrim() }
        if review != nil {
            panel = .picks
            if !showFull { toggleFull() }
        } else {
            panel = .setup
        }
        showFull = true
        playback.replay()
    }
    func find() {
        guard let video, canFind else { return }
        let request = ReviewRequest(
            count: count, size: size, vibe: vibe, brief: mode == .chat ? brief : "", mode: mode)
        if panel != .setup { setup() }
        let run = UUID()
        generation = run
        playback.pause()
        panel = .scanning
        banner = nil
        failure = nil
        progress = ProgressNote(0, "getting ready")
        analysisTask = Task { [weak self] in
            guard let self else { return }
            defer { if run == generation { analysisTask = nil } }
            do {
                let result = try await Analyzer.find(in: video, request: request) { [weak self] note in
                    await self?.receive(note, for: run)
                }
                try Task.checkCancellation()
                guard generation == run else { return }
                savedGroup = false
                previousReview = nil
                previousSelection = nil
                install(result, focus: result.top?.id)
            } catch is CancellationError {
                if generation == run { panel = .setup }
            } catch {
                if generation == run {
                    failure = describe(error, .chatFailed)
                    panel = .setup
                }
            }
        }
    }
    func useLocal() {
        mode = .local
        find()
    }
    private func receive(_ note: ProgressNote, for run: UUID) {
        guard generation == run else { return }
        progress = note
    }
    func cancelAnalysis() {
        guard panel == .scanning else { return }
        generation = UUID()
        analysisTask?.cancel()
        analysisTask = nil
        panel = .setup
    }
    func install(_ result: Review, focus: UUID?) {
        review = result
        selection = result.moment(focus)?.id ?? result.top?.id
        panel = .picks
        showFull = false
        failure = nil
        banner = nil
        playback.setRange(active)
        makeThumbs()
    }
    private func makeThumbs() {
        thumbTask?.cancel()
        thumbnails = [:]
        guard let review else { return }
        thumbTask = Task { [weak self] in
            for m in review.moments {
                guard !Task.isCancelled else { return }
                guard let image = try? await Media.frame(review.video, time: m.imageTime) else { continue }
                guard !Task.isCancelled, self?.review?.id == review.id else { return }
                self?.thumbnails[m.id] = NSImage(cgImage: image, size: .zero)
            }
        }
    }
    func choose(_ id: UUID, play: Bool = true) {
        guard !busy, let moment = review?.moment(id) else { return }
        banner = nil
        failure = nil
        panel = .picks
        showFull = false
        selection = moment.id
        playback.setRange(moment, autoplay: play)
    }
    func showPicks() {
        if savedGroup && !hasPrevious {
            setup()
            return
        }
        if savedGroup && hasPrevious {
            restorePrevious()
            return
        }
        if let id = selection ?? review?.top?.id { choose(id, play: false) }
    }
    func chooseSlot(_ i: Int) {
        guard let review, review.moments.indices.contains(i), panel == .picks else { return }
        choose(review.moments[i].id)
    }
    func next() {
        guard let review, !review.moments.isEmpty else { return }
        chooseSlot(number % review.moments.count)
    }
    func toggleFull() {
        guard let active, !busy else { return }
        if showFull {
            choose(active.id, play: false)
        } else {
            let pos = playback.position
            showFull = true
            playback.setRange(nil)
            playback.seek(pos)
        }
    }
    func seek(_ t: Double) {
        if !showFull && !playback.range.contains(t) {
            showFull = true
            playback.setRange(nil)
        }
        playback.seek(t)
    }
    /// moves playback to a time inside the selected moment while its line is clicked or dragged.
    func scrub(to t: Double) {
        guard playingSelection, !loading else { return }
        if resumeAfterScrub == nil { resumeAfterScrub = playback.playing }
        playback.seek(t)
    }
    /// finishes a click or drag on the moment's line, and keeps playing if it was playing before.
    func endScrub(at t: Double) {
        let resume = resumeAfterScrub ?? playback.playing
        resumeAfterScrub = nil
        guard playingSelection, !loading else { return }
        playback.seek(t, play: resume)
    }
    /// steps through the selected moment by a number of seconds, for the keyboard and voiceover.
    func stepInMoment(_ seconds: Double) {
        guard playingSelection, !loading else { return }
        let resume = playback.playing
        playback.seek(playback.position + seconds, play: resume)
    }
    func startTrim() {
        guard let m = active, !busy else { return }
        playback.pause()
        banner = nil
        trimStart = m.start
        trimEnd = m.end
        panel = .trim
        showFull = false
        previewTrim()
    }
    func previewTrim(play: Bool = false, atEnd: Bool = false) {
        guard let video, let active,
            let m = try? active.trimmed(from: trimStart, to: trimEnd, duration: video.duration)
        else { return }
        playback.setRange(m, autoplay: play)
        if atEnd { playback.seek(max(m.start, m.end - video.step)) }
    }
    func cancelTrim() {
        panel = .picks
        showFull = false
        playback.setRange(active)
    }
    func applyTrim() {
        guard let selection, var changed = review else { return }
        do {
            try changed.trim(selection, from: trimStart, to: trimEnd)
            if isKept(selection), let m = changed.moment(selection) {
                try replaceSaved(m, in: changed)
            }
            install(changed, focus: selection)
        } catch { say(.error(describe(error, .disk))) }
    }

    func isKept(_ id: UUID) -> Bool { keeps.contains { $0.id == id } }
    func keep() {
        guard let active, let review, !isKept(active.id), !busy else { return }
        do {
            try replaceSaved(active, in: review)
            say(.info("kept in saved clips · your original stays intact"))
        } catch { say(.error(describe(error, .disk))) }
    }
    private func replaceSaved(_ m: Moment, in review: Review) throws {
        guard libraryReadable else { throw MomentError.corrupt }
        let clip = SavedClip(video: review.video, pick: m, mode: review.mode)
        let all = [clip] + keeps.filter { $0.id != m.id }
        try store.write(all)
        keeps = all
    }
    func showSaved() {
        guard !busy else { return }
        if panel == .trim { cancelTrim() }
        if panel != .saved { lastPanel = panel }
        playback.pause()
        banner = nil
        panel = .saved
    }
    func leaveSaved() { panel = lastPanel }
    func unkeep(_ id: UUID) {
        guard libraryReadable else { return }
        let all = keeps.filter { $0.id != id }
        do {
            try store.write(all)
            keeps = all
            say(.info("removed the bookmark only. the video is unchanged."))
        } catch { say(.error(describe(error, .disk))) }
    }
    func export() {
        guard let video, let active, canExport else { return }
        playback.pause()
        banner = nil
        exporting = true
        let dir = suggestedDir
        exportTask = Task { [weak self] in
            guard let self else { return }
            defer {
                exporting = false
                exportTask = nil
            }
            do {
                let url = try await Media.export(active, from: video, into: dir)
                say(.exported(url))
            } catch is CancellationError {} catch { if !Task.isCancelled { say(.error(describe(error, .export))) } }
        }
    }
    func cancelExport() { exportTask?.cancel() }
    func revealExports() {
        do {
            try FileManager.default.createDirectory(at: suggestedDir, withIntermediateDirectories: true)
            NSWorkspace.shared.open(suggestedDir)
        } catch { say(.error(MomentError.disk.localizedDescription)) }
    }
    func say(_ notice: Notice) {
        messageTask?.cancel()
        banner = notice
        guard case .info = notice else { return }
        messageTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(3.3)) } catch { return }
            self?.banner = nil
        }
    }
    private func describe(_ error: Error, _ fallback: MomentError) -> String {
        (error as? MomentError ?? fallback).localizedDescription
    }
    private func stopJobs() {
        generation = UUID()
        openTask?.cancel()
        analysisTask?.cancel()
        thumbTask?.cancel()
        messageTask?.cancel()
    }
    func shutDown() {
        stopJobs()
        cancelExport()
        playback.unload()
    }
}

import AVFoundation
import Foundation

public enum Analyzer {
    public static var chatAvailable: Bool { ChatPicker.executable != nil }
    public static let jobs = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("com.zoe.best-moments/reviews", isDirectory: true)
    public static func removePastJobs() {
        guard
            let urls = try? FileManager.default.contentsOfDirectory(
                at: jobs, includingPropertiesForKeys: [.creationDateKey])
        else { return }
        for url in urls where UUID(uuidString: url.lastPathComponent) != nil {
            if let created = try? url.resourceValues(forKeys: [.creationDateKey]).creationDate,
                Date().timeIntervalSince(created) > 600
            {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    public static func find(in media: MediaInfo, request: ReviewRequest, progress: Report = { _ in }) async throws
        -> Review
    {
        try media.checkSource()
        try Task.checkCancellation()
        if request.mode == .chat && !chatAvailable { throw MomentError.noAI }
        await progress(ProgressNote(0.02, "checking the light and framing"))
        let samples = try await VisualScanner.scan(media, progress: progress)
        try Task.checkCancellation()
        var windows = try Picker.shortlist(samples, duration: media.duration, request: request)
        var analyzed = samples.count
        let sparse = media.duration > Double(samples.count) * 1.25
        if sparse {
            let detail = try await VisualScanner.refine(windows, media: media, vibe: request.vibe, progress: progress)
            windows = detail.windows
            analyzed += detail.count
        }
        let moments: [Moment]
        if request.mode == .local {
            await progress(ProgressNote(0.86, "choosing distinct moments on this mac"))
            moments = Picker.onDevice(windows, request: request)
        } else {
            let folder = jobs.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(
                at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            defer { try? FileManager.default.removeItem(at: folder) }
            let sheets = try await Sheets.make(
                windows, media: media, folder: folder, startProgress: sparse ? 0.66 : 0.50, report: progress)
            try Task.checkCancellation()
            try media.checkSource()
            await progress(ProgressNote(0.76, "chatgpt is comparing the strongest sections"))
            moments = try await ChatPicker.review(windows, in: folder, images: sheets, request: request)
        }
        try Task.checkCancellation()
        try media.checkSource()
        await progress(ProgressNote(0.96, "lining up your previews"))
        return try Review(video: media, mode: request.mode, moments: moments, analyzed: analyzed)
    }
}

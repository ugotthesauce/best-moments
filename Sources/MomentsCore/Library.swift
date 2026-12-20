import Foundation

public struct SavedClip: Codable, Identifiable, Sendable, Equatable {
    public var id: UUID { pick.id }
    public let video: MediaInfo
    public let pick: Moment
    public let mode: ReviewMode
    public let date: Date
    public init(video: MediaInfo, pick: Moment, mode: ReviewMode, date: Date = Date()) {
        self.video = video
        self.pick = pick
        self.mode = mode
        self.date = date
    }
}

/// Keeps are independent of automatic review history. No source or thumbnail data is stored.
public struct ClipStore {
    public let file: URL
    public static var libraryURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("best moments/saved-clips.json")
    }
    public static var exports: URL {
        FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask)[0].appendingPathComponent(
            "best moments", isDirectory: true)
    }
    public init(file: URL = ClipStore.libraryURL) { self.file = file }

    public func load() throws -> [SavedClip] {
        guard FileManager.default.fileExists(atPath: file.path) else { return [] }
        do {
            let clips = try JSONDecoder().decode([SavedClip].self, from: Data(contentsOf: file))
            guard Set(clips.map(\.id)).count == clips.count else { throw MomentError.corrupt }
            for clip in clips {
                guard clip.video.url.isFileURL, clip.video.duration.isFinite, clip.video.duration >= 1 else {
                    throw MomentError.corrupt
                }
                try clip.pick.check(in: clip.video.duration)
            }
            return clips
        } catch { throw MomentError.corrupt }
    }
    public func write(_ clips: [SavedClip]) throws {
        _ = try load()
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let data = try JSONEncoder().encode(clips)
        try data.write(to: file, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
}

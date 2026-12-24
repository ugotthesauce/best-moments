import Foundation

public enum ReviewMode: String, Codable, CaseIterable, Sendable {
    case chat = "chatgpt"
    case local = "on this mac"
}
public enum ClipSize: String, Codable, CaseIterable, Sendable {
    case short = "5–15 seconds"
    case long = "15–30 seconds"
    public var minimum: Double { self == .short ? 5 : 15 }
    public var maximum: Double { self == .short ? 15 : 30 }
    public var target: Double { self == .short ? 10 : 21 }
}
public enum Vibe: String, CaseIterable, Sendable {
    case best = "best visuals"
    case cute = "cute & flirty"
    case natural = "natural"
    public var guidance: String {
        switch self {
        case .best:
            return
                "Find standout visual moments with expressive movement, appealing light and clean, intentional framing."
        case .cute:
            return
                "Look for playful expressions, spontaneous smiles, warm eye contact, and confident moments with good light."
        case .natural: return "Favor relaxed, candid movement and genuine, unposed expressions with natural light."
        }
    }
}
public struct ReviewRequest: Sendable {
    public var count: Int
    public var size: ClipSize
    public var vibe: Vibe
    public var brief: String
    public var mode: ReviewMode
    public init(
        count: Int = 4, size: ClipSize = .short, vibe: Vibe = .best, brief: String = "", mode: ReviewMode = .chat
    ) {
        self.count = min(4, max(1, count))
        self.size = size
        self.vibe = vibe
        self.brief = String(brief.trimmingCharacters(in: .whitespacesAndNewlines).prefix(600))
        self.mode = mode
    }
    public var guidance: String { brief.isEmpty ? vibe.guidance : brief }
}

public struct MediaInfo: Codable, Equatable, Sendable {
    public let url: URL
    public let duration: Double
    public let rate: Double
    public let hasAudio: Bool
    public let byteCount: Int64
    public let modified: Date
    public init(url: URL, duration: Double, rate: Double, hasAudio: Bool, byteCount: Int64, modified: Date) {
        self.url = url
        self.duration = duration
        self.rate = rate
        self.hasAudio = hasAudio
        self.byteCount = byteCount
        self.modified = modified
    }
    public var step: Double { 1 / max(1, min(240, rate)) }
    public var name: String { url.lastPathComponent }

    public func checkSource() throws {
        guard let s = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]),
            let fileSize = s.fileSize, let date = s.contentModificationDate
        else { throw MomentError.missing }
        guard Int64(fileSize) == byteCount, abs(date.timeIntervalSince(modified)) < 0.002 else {
            throw MomentError.changed
        }
    }
}

public struct Moment: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public var start: Double
    public var end: Double
    public var imageTime: Double
    public var title: String
    public var reason: String
    public var favorite: Bool
    public var duration: Double { end - start }

    public init(
        id: UUID = UUID(), start: Double, end: Double, imageTime: Double? = nil,
        title: String, reason: String, favorite: Bool = false
    ) {
        self.id = id
        self.start = start
        self.end = end
        self.imageTime = imageTime ?? (start + end) / 2
        self.title = title
        self.reason = reason
        self.favorite = favorite
    }
    public func check(in duration: Double) throws {
        guard duration.isFinite, start.isFinite, end.isFinite, start >= 0,
            end <= duration + 0.0001, end - start >= 0.2, imageTime.isFinite,
            imageTime >= start, imageTime < end
        else { throw MomentError.invalidRange }
    }
    public func trimmed(from a: Double, to b: Double, duration: Double) throws -> Moment {
        var m = self
        m.start = a
        m.end = b
        if imageTime < a || imageTime >= b { m.imageTime = (a + b) / 2 }
        try m.check(in: duration)
        return m
    }
}

/// Always number in time order. Preference and selection are independent of slot.
public struct Review: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let video: MediaInfo
    public let mode: ReviewMode
    public private(set) var moments: [Moment]
    public let analyzed: Int
    public init(id: UUID = UUID(), video: MediaInfo, mode: ReviewMode, moments: [Moment], analyzed: Int) throws {
        self.id = id
        self.video = video
        self.mode = mode
        self.moments = moments.sorted { $0.start < $1.start }
        self.analyzed = analyzed
        try validate()
    }
    public func validate() throws {
        guard (1...4).contains(moments.count), Set(moments.map(\.id)).count == moments.count,
            moments.filter(\.favorite).count == 1
        else { throw MomentError.invalidRange }
        var previous = 0.0
        for m in moments {
            try m.check(in: video.duration)
            guard m.start + 0.0001 >= previous else { throw MomentError.invalidRange }
            previous = m.end
        }
    }
    public func slot(_ id: UUID) -> Int? { moments.firstIndex { $0.id == id }.map { $0 + 1 } }
    public func moment(_ id: UUID?) -> Moment? { moments.first { $0.id == id } }
    public var top: Moment? { moments.first(where: \.favorite) }
    public func trimBounds(_ id: UUID) -> ClosedRange<Double>? {
        guard let i = moments.firstIndex(where: { $0.id == id }) else { return nil }
        let low = i == 0 ? 0 : moments[i - 1].end
        let high = i + 1 == moments.count ? video.duration : moments[i + 1].start
        guard low < high else { return nil }
        return low...high
    }
    public mutating func trim(_ id: UUID, from: Double, to: Double) throws {
        guard let i = moments.firstIndex(where: { $0.id == id }),
            let span = trimBounds(id), span.contains(from), span.contains(to)
        else { throw MomentError.invalidRange }
        moments[i] = try moments[i].trimmed(from: from, to: to, duration: video.duration)
    }
}
public struct ProgressNote: Sendable {
    public let value: Double
    public let text: String
    public init(_ value: Double, _ text: String) {
        self.value = value
        self.text = text
    }
}
public typealias Report = @Sendable (ProgressNote) async -> Void

public enum MomentError: Error, LocalizedError, Sendable {
    case missing, changed, tooShort, invalidRange, unsupported, empty, noVisuals, noAI, signedOut, timedOut,
        chatFailed, badAnswer, usage, disk, corrupt, export, vision
    public var errorDescription: String? {
        switch self {
        case .missing: return "i can’t find that video. reconnect its drive or open it again."
        case .changed: return "this file has changed. open it again to find new moments."
        case .tooShort: return "choose a video at least one second long."
        case .invalidRange: return "that selection is outside the video or overlaps another moment."
        case .unsupported: return "this file won’t play here. try a downloaded mov or mp4 with a video track."
        case .empty: return "i couldn’t read enough frames. try another video."
        case .noVisuals: return "the sampled frames look blank. try another video or check the original."
        case .noAI: return "open and sign in to chatgpt for mac or codex, or choose on this mac."
        case .signedOut: return "sign in to chatgpt or codex on this mac, then try again."
        case .usage: return "your chatgpt limit was reached. you can still find moments on this mac."
        case .timedOut: return "chatgpt took too long. check your connection or find moments on this mac."
        case .chatFailed: return "chatgpt couldn’t finish. check your connection and sign-in, or try on this mac."
        case .badAnswer:
            return "chatgpt didn’t return usable moments for this video. try a different vibe or find moments on this mac."
        case .disk: return "i couldn’t save your selection. check free space and folder permissions."
        case .corrupt: return "the saved clip list couldn’t be read. it has been left untouched."
        case .export:
            return "i couldn’t export that clip. check that the video is available and there’s room in movies."
        case .vision: return "apple vision couldn’t score these frames. try a different video."
        }
    }
}

public func stamp(_ seconds: Double, precise: Bool = false) -> String {
    let safe = seconds.isFinite ? min(999_999_999, max(0, seconds)) : 0
    let n = Int(precise ? (safe * 10).rounded() : safe.rounded(.down))
    let whole = precise ? n / 10 : n
    let t =
        whole >= 3600
        ? String(format: "%d:%02d:%02d", whole / 3600, whole / 60 % 60, whole % 60)
        : String(format: "%d:%02d", whole / 60, whole % 60)
    return precise ? t + ".\(n % 10)" : t
}
public func lengthText(_ n: Double) -> String {
    abs(n - n.rounded()) < 0.05 ? "\(Int(n.rounded()))s" : String(format: "%.1fs", n)
}

import Foundation

struct Glimpse: Sendable {
    var time: Double
    var aesthetics: Double
    var quality: Double
    var brightness: Double
    var face: Double
    var motion: Double
    var fingerprint: [UInt8]
    var utility: Bool

    // Ignore blank leader, black pauses and blown-out slates. A dark scene with
    // real edges or a visible subject still contributes to the ranking.
    var blank: Bool {
        guard face < 0.1, quality < 0.04 else { return false }
        return brightness <= 0.065 || brightness >= 0.969
    }

    func score(_ vibe: Vibe) -> Double {
        let light = max(0, 1 - abs(brightness - 0.53) * 1.85)
        let movement = min(1, motion / 0.05) - max(0, motion - 0.16) * 4
        let emphasis: Double = vibe == .cute ? 0.36 : (vibe == .natural ? 0.21 : 0.10)
        let exposurePenalty: Double = (brightness < 0.045 || brightness > 0.966) ? 0.8 : 0
        return 0.46 * aesthetics + 0.16 * quality + 0.15 * light + emphasis * face + 0.10 * movement
            - exposurePenalty - (utility ? 0.16 : 0)
    }
}
struct Candidate: Sendable {
    let start: Double
    let end: Double
    let score: Double
    let best: Glimpse
    let movement: Double
    var length: Double { end - start }
    var middle: Double { (start + end) / 2 }

    func overlaps(_ other: Candidate) -> Bool {
        min(end, other.end) - max(start, other.start) > 0.00001
    }
}
struct CandidateChoice: Decodable, Sendable {
    let number: Int
    let title: String
    let reason: String
    let start: Double
    let end: Double
}
struct Response: Decodable, Sendable {
    let picks: [CandidateChoice]
}
enum Picker {
    /// A dense scan for short takes, a bounded overview plus close passes for long takes.
    static func sampleTimes(_ duration: Double) -> [Double] {
        guard duration >= 1, duration.isFinite else { return [] }
        let n = max(6, Int(min(480, ceil(duration * 2))))
        return (0..<n).map { (Double($0) + 0.5) * duration / Double(n) }
    }

    /// On a shorter source, split the available length fairly across the requested
    /// number of clips. Use a sliding set of candidate windows on longer takes.
    static func shortlist(_ frames: [Glimpse], duration: Double, request: ReviewRequest) throws -> [Candidate] {
        guard !frames.isEmpty, duration >= 1, duration.isFinite else { throw MomentError.empty }
        let need = min(max(1, request.count), max(1, Int(min(4.0, (duration + 1e-6) / request.size.minimum))))
        let fairShare = duration / Double(need)
        let preferred = min(request.size.target, fairShare)
        let possible = max(need, Int(min(16.0, duration / preferred)))
        let step = max(0.5, duration / 550)
        let samples = frames.sorted { $0.time < $1.time }
        func candidates(length: Double) -> [Candidate] {
            let last = max(0, duration - length)
            var offsets = (0...Int(last / step)).map { Double($0) * step }
            offsets.append(last)
            for i in 0..<need {
                offsets.append(min(last, Double(i) * fairShare + (fairShare - length) / 2))
            }
            for sample in samples { offsets.append(min(last, max(0, sample.time - length * 0.5))) }
            return Set(offsets.map { min(last, ($0 * 10).rounded() / 10) }).compactMap { start in
                let end = min(duration, start + length)
                let window = samples.filter { $0.time >= start && $0.time < end }
                return evaluate(window, start: start, end: end, vibe: request.vibe)
            }.sorted { $0.start < $1.start }
        }
        // Weighted interval scheduling finds a complete first set even when the best
        // individual frame is in the middle of a short source.
        func bestSet(_ options: [Candidate]) -> [Candidate] {
            var table = Array(
                repeating: Array(repeating: -Double.infinity, count: need + 1), count: options.count + 1)
            table[0][0] = 0
            var previous = [Int]()
            var p = 0
            for (i, c) in options.enumerated() {
                while p < i && options[p].end <= c.start + 0.00001 { p += 1 }
                previous.append(p)
                table[i + 1][0] = 0
                for k in 1...need {
                    table[i + 1][k] = max(table[i][k], table[p][k - 1] + c.score)
                }
            }
            var i = options.count
            var k = (0...need).last { table[i][$0].isFinite } ?? 0
            var result = [Candidate]()
            while i > 0 && k > 0 {
                if table[i - 1][k] == table[i][k] {
                    i -= 1
                    continue
                }
                result.append(options[i - 1])
                i = previous[i - 1]
                k -= 1
            }
            return result.sorted { $0.score == $1.score ? $0.start < $1.start : $0.score > $1.score }
        }
        let length = duration <= request.size.minimum ? duration : min(duration, max(1, floor(preferred * 10) / 10))
        let options = candidates(length: length)
        var chosen = bestSet(options)
        if chosen.isEmpty { throw MomentError.noVisuals }
        var available = options.filter { item in !chosen.contains { $0.overlaps(item) } }
        while chosen.count < possible && !available.isEmpty {
            // Add coverage from different settings and sections of the recording.
            let next = available.map { item -> (Candidate, Double) in
                let separation = chosen.map { abs($0.middle - item.middle) }.min() ?? 0
                let difference = chosen.map { distance($0.best.fingerprint, item.best.fingerprint) }.min() ?? 0
                let score = item.score + 0.20 * min(1, separation * 5 / duration) + 0.13 * min(1, difference * 6)
                return (item, score)
            }.max { $0.1 < $1.1 }!.0
            chosen.append(next)
            available.removeAll { next.overlaps($0) }
        }
        return chosen
    }

    static func evaluate(_ window: [Glimpse], start: Double, end: Double, vibe: Vibe) -> Candidate? {
        let length = end - start
        let usable = window.indices.filter { !window[$0].blank }
        guard length > 0, !window.isEmpty, usable.count * 2 >= window.count else { return nil }
        let values = window.map { $0.score(vibe) }
        // Show an interior frame rather than a stray frame at a scene boundary.
        // Reject a dark fade or fast cut for the card if a stable frame is available.
        let interior = usable.filter { i in
            let fraction = (window[i].time - start) / length
            let next = min(i + 1, window.count - 1)
            return (0.12...0.88).contains(fraction) && window[i].motion < 0.18 && window[next].motion < 0.18
        }
        func thumbnailScore(_ i: Int) -> Double {
            let offCenter = abs((window[i].time - start) / length - 0.5)
            return values[i] - offCenter * 0.19 - 0.12 * min(1, window[i].motion / 0.08)
        }
        let peak = (interior.isEmpty ? usable : interior).max { thumbnailScore($0) < thumbnailScore($1) }!
        let n = Double(window.count)
        let mean = values.reduce(0, +) / n
        let edges = (values[0] + values[window.count - 1]) / 2
        let motion = window.dropFirst().reduce(0) { $0 + $1.motion } / max(1, n - 1)
        let transitionPenalty = window.dropFirst().map { max(0, $0.motion - 0.23) }.reduce(0, +) / n
        let cutPenalty = window.dropFirst().contains { $0.motion > 0.22 } ? 0.12 : 0
        let score = 0.54 * mean + 0.31 * values[peak] + 0.15 * edges - 0.35 * transitionPenalty - cutPenalty
        return Candidate(start: start, end: end, score: score, best: window[peak], movement: motion)
    }

    static func distance(_ a: [UInt8], _ b: [UInt8]) -> Double {
        guard !a.isEmpty, a.count == b.count else { return 0 }
        var sum = 0
        for i in a.indices { sum += abs(Int(a[i]) - Int(b[i])) }
        return Double(sum) / Double(255 * a.count)
    }

    static func onDevice(_ items: [Candidate], request: ReviewRequest) -> [Moment] {
        var pool = items
        var result = [Candidate]()
        while !pool.isEmpty && result.count < request.count {
            var best = 0
            var score = -Double.infinity
            for (i, c) in pool.enumerated() {
                let diversity = result.map { distance($0.best.fingerprint, c.best.fingerprint) }.min() ?? 0
                let gap = result.map { abs($0.middle - c.middle) / c.length }.min() ?? 0
                let adjusted = c.score + 0.23 * min(1, diversity * 5) + 0.04 * min(1, gap / 4)
                if adjusted > score {
                    score = adjusted
                    best = i
                }
            }
            result.append(pool.remove(at: best))
        }
        var used = Set<String>()
        return result.enumerated().map { index, c in
            let peers = result.filter { $0.start != c.start }
            let position = peers.filter { $0.start < c.start }.count
            let at = stamp(c.best.time)
            var labels: [(String, String)] = []
            if c.best.face > 0.22 && peers.allSatisfy({ c.best.face >= $0.best.face }) {
                labels.append(("clear portrait", "a face is especially clear in the frame around \(at)."))
            }
            if !peers.isEmpty {
                if peers.allSatisfy({ c.movement < $0.movement }) {
                    labels.append(("steadiest shot", "the picture changes the least between samples in this clip."))
                }
                if peers.allSatisfy({ c.best.brightness > $0.best.brightness }) {
                    labels.append(("brightest frame", "the frame at \(at) is the lightest of these previews."))
                }
                if peers.allSatisfy({ c.best.quality > $0.best.quality }) {
                    labels.append(("fine detail", "the frame at \(at) has the clearest edges in this set."))
                }
                if peers.allSatisfy({ c.movement > $0.movement }) && c.movement > 0.009 {
                    labels.append(("in motion", "this clip shows the most movement between samples."))
                }
            }
            if c.best.face > 0.2 {
                labels.append(("in focus", "a face stands out in the frame at \(at)."))
            }
            if (0.36...0.7).contains(c.best.brightness) {
                labels.append(("balanced light", "the frame at \(at) sits between deep shadow and bright light."))
            } else if c.best.brightness < 0.36 {
                labels.append(("low light", "the darker frame at \(at) stood out in the visual review."))
            } else {
                labels.append(("bright frame", "the frame at \(at) is especially light."))
            }
            if c.movement < 0.045 {
                labels.append(("quiet moment", "the composition stays steady across the sampled frames."))
            } else {
                labels.append(("changing scene", "there’s a visible shift across these frames."))
            }
            let titles = ["early highlight", "second look", "later highlight", "closing highlight"]
            let label = labels.first { !used.contains($0.0) } ?? (titles[min(3, position)], labels[0].1)
            used.insert(label.0)
            return Moment(
                start: c.start, end: c.end, imageTime: c.best.time, title: label.0, reason: label.1,
                favorite: index == 0)
        }
    }

    static func decode(
        _ data: Data, candidates: [Candidate], request: ReviewRequest,
        duration: Double
    ) throws -> [Moment] {
        guard data.count < 24_576, let reply = try? JSONDecoder().decode(Response.self, from: data) else {
            throw MomentError.badAnswer
        }
        var seen = Set<Int>()
        var results = [Moment]()
        for pick in reply.picks where results.count < request.count {
            guard (1...candidates.count).contains(pick.number), !seen.contains(pick.number),
                pick.start.isFinite, pick.end.isFinite, pick.start < pick.end
            else { continue }
            let c = candidates[pick.number - 1]
            let title = clean(pick.title, limit: 40)
            let reason = clean(pick.reason, limit: 160)
            guard !title.isEmpty, !reason.isEmpty else { continue }
            var a = max(c.start, pick.start)
            var b = min(c.end, pick.end)
            guard b > a else { continue }
            if c.length < request.size.minimum || b - a < request.size.minimum - 0.001 {
                a = c.start
                b = c.end
            }
            let center = (a...b).contains(c.best.time) && c.best.time < b ? c.best.time : (a + b) / 2
            let m = Moment(
                start: a, end: b, imageTime: center, title: title, reason: reason, favorite: results.isEmpty)
            try m.check(in: duration)
            seen.insert(pick.number)
            results.append(m)
        }
        guard !results.isEmpty else { throw MomentError.badAnswer }
        return results
    }
    private static func clean(_ text: String, limit: Int) -> String {
        String(text.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased().prefix(limit))
    }
}

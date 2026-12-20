import XCTest

@testable import MomentsCore

final class PickerTests: XCTestCase {
    func video(_ duration: Double = 100) -> MediaInfo {
        MediaInfo(
            url: URL(fileURLWithPath: "/sample/Video.MOV"), duration: duration, rate: 30,
            hasAudio: false, byteCount: 1000, modified: Date(timeIntervalSince1970: 325))
    }
    func glimpse(_ seconds: Double, n: Int) -> Glimpse {
        Glimpse(
            time: seconds, aesthetics: 0.5 + 0.4 * sin(seconds * 0.7), quality: 0.44,
            brightness: 0.45, face: 0.8, motion: 0.071, fingerprint: [UInt8(n % 256)], utility: false)
    }
    func testBlankDefaultsAndShortSources() throws {
        let request = ReviewRequest(brief: "  \n")
        XCTAssertFalse(request.guidance.isEmpty)
        XCTAssertEqual(request.count, 4)
        XCTAssertEqual(request.size, .short)
        let hours: Double = 2 * 60 * 60
        XCTAssertEqual(Picker.sampleTimes(hours).count, 480)
        for seconds in [
            1, 3, 4.99, 5, 9.93, 10, 14.2, 15, 19.9, 20, 20.1, 20.2, 20.3, 20.4, 21, 23.6, 32.6, 37.7, 39.99, 40, 51,
            120, 657, 1800, 3600, hours,
        ] {
            let samples = Picker.sampleTimes(seconds).enumerated().map { glimpse($0.element, n: $0.offset) }
            for size in ClipSize.allCases {
                let choice = ReviewRequest(size: size)
                let windows = try Picker.shortlist(samples, duration: seconds, request: choice)
                let picks = Picker.onDevice(windows, request: choice)
                let result = try Review(video: video(seconds), mode: .local, moments: picks, analyzed: samples.count)
                XCTAssertEqual(
                    result.moments.count, min(4, max(1, Int(seconds / size.minimum))), "duration \(seconds) \(size)")
                for m in result.moments {
                    XCTAssertLessThanOrEqual(m.duration, size.maximum + 1e-5)
                    XCTAssertGreaterThanOrEqual(m.duration + 0.0001, min(seconds, size.minimum))
                }
            }
        }
    }
    func testSkipBlackLeaderAndBlankSections() throws {
        let timeline = Picker.sampleTimes(80)
        var frames = timeline.enumerated().map { glimpse($0.element, n: $0.offset) }
        for i in frames.indices {
            frames[i].face = 0
            frames[i].quality = 0
            frames[i].brightness = i.isMultiple(of: 2) ? 0.022 : 1
        }
        XCTAssertThrowsError(try Picker.shortlist(frames, duration: 80, request: .init())) { error in
            XCTAssertEqual(error as? MomentError, .noVisuals)
        }
        for i in frames.indices where (24...36).contains(frames[i].time) {
            frames[i] = glimpse(frames[i].time, n: i)
            frames[i].brightness = 0.06
        }
        let choices = try Picker.shortlist(frames, duration: 80, request: .init())
        let picks = Picker.onDevice(choices, request: .init())
        XCTAssertGreaterThan(picks.count, 0)
        XCTAssertLessThan(picks.count, 4)
        XCTAssertTrue(picks.allSatisfy { (24...36).contains($0.imageTime) })
    }
    func testThumbnailAvoidsEdgeAndCut() throws {
        var frames = (0..<10).map { glimpse(Double($0) + 0.1, n: $0) }
        for i in frames.indices { frames[i].aesthetics = 0.43 }
        frames[0].aesthetics = 1
        frames[9].aesthetics = 1
        frames[4].motion = 0.6
        frames[4].aesthetics = 0.95
        let choice = try XCTUnwrap(Picker.evaluate(frames, start: 0, end: 10, vibe: .best))
        XCTAssertTrue((1.2...8.8).contains(choice.best.time))
        XCTAssertLessThan(choice.best.motion, 0.18)
        XCTAssertNotEqual(choice.best.time, 3.1)
    }

    func testThirdFourthOrderingAndSelection() throws {
        let peaks = [91.0, 11.0, 61.0, 31.0]
        let names = ["balloon", "light", "sail", "lake"]
        let options = peaks.indices.map {
            Candidate(
                start: peaks[$0] - 4, end: peaks[$0] + 4, score: 1,
                best: glimpse(peaks[$0], n: $0), movement: 0.08)
        }
        let payload = try JSONSerialization.data(withJSONObject: [
            "picks": peaks.indices.map { i -> [String: Any] in
                [
                    "number": i + 1, "title": names[i].uppercased(), "reason": "a \(names[i])", "start": peaks[i] - 4,
                    "end": peaks[i] + 4,
                ]
            }
        ])
        let picks = try Picker.decode(payload, candidates: options, request: ReviewRequest(), duration: 100)
        var review = try Review(video: video(), mode: .chat, moments: picks, analyzed: 200)
        XCTAssertEqual(review.moments.map(\.title), ["light", "lake", "sail", "balloon"])
        XCTAssertEqual(review.slot(picks[0].id), 4)
        XCTAssertEqual(review.top?.title, "balloon")
        XCTAssertEqual(review.moments[2].reason, "a sail")
        XCTAssertEqual(review.moments[3].reason, "a balloon")
        XCTAssertEqual(review.moments[2].imageTime, 61)
        XCTAssertEqual(review.moments[3].imageTime, 91)
        let originalID = review.moments[3].id
        XCTAssertThrowsError(try review.trim(originalID, from: 40, to: 92))
        try review.trim(originalID, from: 92, to: 93)
        XCTAssertEqual(review.slot(originalID), 4)
        XCTAssertEqual(review.moment(originalID)?.imageTime, 92.5)
        XCTAssertEqual(review.top?.start, 92)
        XCTAssertEqual(review.moments[2].start, 57)
        try review.validate()
    }
    func testUntrustedResponse() throws {
        let c = Candidate(start: 2, end: 10, score: 0.5, best: glimpse(4, n: 1), movement: 0.2)
        let request = ReviewRequest()
        for invalid in [
            "[]", "{}", "{\"picks\":[]}",
            "{\"picks\":[{\"number\":4,\"title\":\"x\",\"reason\":\"y\",\"start\":2,\"end\":8}]}",
        ] {
            XCTAssertThrowsError(
                try Picker.decode(Data(invalid.utf8), candidates: [c], request: request, duration: 20))
        }
        let one = #"{"number":1,"title":"TITLE","reason":"safe\nreason","start":-10,"end":100}"#
        let valid = "{\"picks\":[\(one),\(one)]}"
        let decoded = try Picker.decode(Data(valid.utf8), candidates: [c], request: request, duration: 20)
        XCTAssertEqual(decoded.count, 1)
        XCTAssertEqual(decoded.first?.title, "title")
        XCTAssertEqual(decoded.first?.reason, "safe reason")
        XCTAssertEqual(decoded.first?.start, 2)
        XCTAssertEqual(decoded.first?.end, 10)
        XCTAssertThrowsError(
            try Picker.decode(Data(repeating: 0, count: 25000), candidates: [c], request: request, duration: 20))
    }
    func testInvalidRangesAndChangedSources() throws {
        let v = video()
        let valid = Moment(start: 4, end: 9, title: "one", reason: "light", favorite: true)
        XCTAssertThrowsError(try Review(video: v, mode: .local, moments: [valid, valid], analyzed: 10))
        XCTAssertThrowsError(try valid.trimmed(from: 4, to: Double.nan, duration: 9))
        XCTAssertThrowsError(try valid.trimmed(from: 5, to: 4, duration: 9))
        XCTAssertThrowsError(try valid.trimmed(from: -1, to: 2, duration: 9))
        XCTAssertThrowsError(try valid.trimmed(from: 1, to: 10, duration: 9))
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let fake = MediaInfo(url: dir, duration: 5, rate: 30, hasAudio: false, byteCount: 123, modified: Date())
        XCTAssertThrowsError(try fake.checkSource())
        try Data("different file".utf8).write(to: dir)
        XCTAssertThrowsError(try fake.checkSource())
    }
    func testSaveRestoreAndCorruptionProtection() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let lib = ClipStore(file: root.appendingPathComponent("saved.json"))
        let pick = Moment(start: 2, end: 10, title: "one", reason: "look at the light")
        let clip = SavedClip(video: video(), pick: pick, mode: .chat, date: Date(timeIntervalSince1970: 10))
        XCTAssertTrue(try lib.load().isEmpty)
        try lib.write([clip])
        XCTAssertEqual(try lib.load(), [clip])
        try lib.write([])
        XCTAssertTrue(try lib.load().isEmpty)
        let corrupt = Data("corrupt".utf8)
        try corrupt.write(to: lib.file)
        XCTAssertThrowsError(try lib.write([clip]))
        XCTAssertEqual(try Data(contentsOf: lib.file), corrupt)
    }
    func testOneAndThreeRequested() throws {
        let samples = Picker.sampleTimes(121.2).enumerated().map { glimpse($0.element, n: $0.offset) }
        for n in [1, 3] {
            let request = ReviewRequest(count: n)
            let options = try Picker.shortlist(samples, duration: 121.2, request: request)
            let picks = Picker.onDevice(options, request: request)
            XCTAssertEqual(picks.count, n)
            XCTAssertEqual(picks.filter(\.favorite).count, 1)
        }
    }
    func testCancelledBeforeSending() async {
        let task = Task {
            try await Task.sleep(for: .seconds(1))
            return try await Analyzer.find(in: video(), request: ReviewRequest())
        }
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("should cancel")
        } catch { XCTAssertTrue(error is CancellationError) }
    }
    func testTimeFormatting() {
        XCTAssertEqual(stamp(61.65, precise: true), "1:01.7")
        XCTAssertEqual(stamp(3601), "1:00:01")
        XCTAssertEqual(stamp(59.98, precise: true), "1:00.0")
        XCTAssertEqual(lengthText(10), "10s")
    }
}

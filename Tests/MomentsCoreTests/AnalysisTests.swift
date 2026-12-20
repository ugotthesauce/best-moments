import AVFoundation
import XCTest

@testable import MomentsCore

final class AnalysisTests: XCTestCase {
    private func sample(_ name: String) throws -> URL {
        guard let path = ProcessInfo.processInfo.environment["SAMPLE_FOLDER"] else {
            throw XCTSkip("generate the synthetic fixtures and set SAMPLE_FOLDER")
        }
        return URL(fileURLWithPath: path).appendingPathComponent(name + ".mp4")
    }
    func testMacMediaAndExport() async throws {
        for (name, expected) in [("golden hour", 4), ("portrait", 4), ("tiny", 1)] {
            let url = try sample(name)
            let media = try await Media.inspect(url)
            XCTAssertTrue(media.hasAudio)
            let original = try Data(contentsOf: url)
            let result = try await Analyzer.find(in: media, request: .init(mode: .local))
            XCTAssertEqual(result.moments.count, expected)
            XCTAssertGreaterThanOrEqual(result.analyzed, 4)
            try result.validate()
            XCTAssertEqual(Set(result.moments.map(\.title)).count, expected)
            XCTAssertFalse(result.moments.contains { $0.title.hasPrefix("at ") })
            print(
                "on mac", name, result.analyzed,
                result.moments.map { "\($0.title) · \($0.start) to \($0.end) · \($0.imageTime)" })
            let out = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: out) }
            let pick = try XCTUnwrap(result.top)
            let file = try await Media.export(pick, from: media, into: out)
            let second = try await Media.export(pick, from: media, into: out)
            XCTAssertNotEqual(file, second)
            let exported = try await Media.inspect(file)
            XCTAssertEqual(exported.duration, pick.duration, accuracy: 0.18)
            XCTAssertTrue(exported.hasAudio)
            let image = try await Media.frame(exported, time: 0)
            XCTAssertEqual(image.width < image.height, name == "portrait")
            XCTAssertEqual(try Data(contentsOf: url), original)
        }
    }
    func testChatOnGeneratedMovie() async throws {
        guard ProcessInfo.processInfo.environment["RUN_CHAT_SAMPLE"] == "1" else {
            throw XCTSkip("online sample test is opt-in")
        }
        let media = try await Media.inspect(sample("golden hour"))
        let request = ReviewRequest()
        XCTAssertEqual(request.brief, "")
        let result = try await Analyzer.find(in: media, request: request) { note in
            if note.value > 0.49 { print(note.text) }
        }
        print("chatgpt", result.analyzed)
        for pick in result.moments {
            print(
                "sample pick \(result.slot(pick.id)!) \(pick.start) to \(pick.end), top \(pick.favorite): \(pick.title), \(pick.reason)"
            )
        }
        try result.validate()
        XCTAssertEqual(result.moments.count, 4)
        XCTAssertEqual(result.mode, .chat)
        XCTAssertGreaterThan(result.video.duration, 90)
        XCTAssertTrue(result.moments.allSatisfy { $0.title == $0.title.lowercased() && !$0.reason.isEmpty })
        let saveDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: saveDir) }
        let url = try await Media.export(result.moments[3], from: media, into: saveDir)
        let exported = try await Media.inspect(url)
        XCTAssertEqual(exported.duration, result.moments[3].duration, accuracy: 0.18)
        XCTAssertTrue(exported.hasAudio)
    }
}

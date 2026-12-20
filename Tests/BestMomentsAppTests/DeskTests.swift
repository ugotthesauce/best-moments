import MomentsCore
import XCTest

@testable import BestMomentsApp

@MainActor final class DeskTests: XCTestCase {
    func testMarkerLayoutKeepsIdentity() async throws {
        var moments: [Moment] = []
        for i in 1...4 {
            let start = Double(i * 10)
            moments.append(Moment(start: start, end: start + 6, title: "pick \(i)", reason: "", favorite: i == 4))
        }
        for size in [320.0, 550, 1000] {
            for d in [60.0, 600, 36_000] {
                let markers = ClipTimeline.markers(moments: moments, width: size, duration: d)
                XCTAssertEqual(markers.map(\.number), [1, 2, 3, 4])
                XCTAssertEqual(markers.map(\.id), moments.map(\.id))
                var right = 0.0
                for m in markers {
                    XCTAssertGreaterThanOrEqual(m.left, right - 0.1)
                    XCTAssertGreaterThanOrEqual(m.width, 23.99)
                    right = m.left + m.width
                }
                XCTAssertLessThanOrEqual(right, size + 0.05)
            }
        }
    }
    func testPlaybackTransitionsAndRecovery() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SAMPLE_FOLDER"] else {
            throw XCTSkip("requires synthetic sample")
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ClipStore(file: root.appendingPathComponent("saved.json"))
        let desk = Desk(store: store)
        defer { desk.shutDown() }
        let video = URL(fileURLWithPath: dir).appendingPathComponent("golden hour.mp4")
        desk.brief = "Keep My Case"
        desk.open(video)
        try await waitUntil { !desk.loading }
        XCTAssertEqual(desk.brief, "Keep My Case")
        let info = try XCTUnwrap(desk.video)
        var moments: [Moment] = []
        for i in 1...4 {
            let start = Double(i * 20)
            moments.append(
                Moment(start: start, end: start + 1, title: "pick \(i)", reason: "option \(i)", favorite: i == 4))
        }
        let review = try Review(video: info, mode: .local, moments: moments.reversed(), analyzed: 100)
        desk.install(review, focus: review.top?.id)
        XCTAssertEqual(desk.number, 4)
        desk.chooseSlot(2)
        desk.chooseSlot(3)
        desk.chooseSlot(2)
        XCTAssertEqual(desk.active?.title, "pick 3")
        XCTAssertEqual(desk.playback.range, 60.0...61.0)
        try await waitUntil { desk.playback.finished }
        XCTAssertEqual(desk.playback.position, 61.0, accuracy: 0.09)
        desk.next()
        try await waitUntil { desk.playback.playing }
        XCTAssertEqual(desk.number, 4)
        XCTAssertEqual(desk.playback.range, 80.0...81.0)
        desk.startTrim()
        desk.trimStart = 80.25
        desk.previewTrim()
        desk.applyTrim()
        XCTAssertEqual(desk.number, 4)
        XCTAssertEqual(desk.playback.range, 80.25...81)
        desk.keep()
        desk.keep()
        XCTAssertEqual(desk.keeps.count, 1)
        XCTAssertEqual(try store.load().first?.pick.start, 80.25)
        desk.toggleFull()
        XCTAssertFalse(desk.canExport)
        desk.toggleFull()
        XCTAssertTrue(desk.canExport)
        desk.showSaved()
        desk.leaveSaved()
        desk.next()
        XCTAssertEqual(desk.number, 1)
        let fresh = Desk(store: store)
        defer { fresh.shutDown() }
        let clip = try XCTUnwrap(fresh.keeps.first)
        fresh.open(clip.video.url, saved: clip)
        try await waitUntil { !fresh.loading }
        XCTAssertEqual(fresh.playback.range, 80.25...81)
        XCTAssertEqual(fresh.active?.id, clip.id)
        fresh.unkeep(clip.id)
        XCTAssertTrue(try store.load().isEmpty)
        XCTAssertNoThrow(try info.checkSource())
    }

    private func waitUntil(_ check: () -> Bool) async throws {
        for _ in 0..<240 {
            if check() { return }
            try await Task.sleep(for: .milliseconds(25))
        }
        throw MomentError.timedOut
    }
}

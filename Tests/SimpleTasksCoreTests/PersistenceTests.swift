import Foundation
import Testing
@testable import SimpleTasksCore

struct PersistenceTests {
    let dir: URL
    let persistence: Persistence
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    init() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("SimpleTasksTests-\(UUID().uuidString)")
        // Nested folder that doesn't exist yet: save must create it.
        persistence = Persistence(fileURL: dir.appendingPathComponent("SimpleTasks/tasks.json"))
    }

    @Test func missingFileIsEmpty() {
        #expect(persistence.load() == .empty)
        #expect(persistence.load().board == Board())
    }

    @Test func roundTrip() throws {
        var board = Board()
        let a = board.add(title: "A", note: "note A", now: t0)!
        board.add(title: "B", now: t0)
        let c = board.add(title: "C", now: t0)!
        board.move(a.id, to: .onHold, now: t0)
        board.complete(c.id, now: t0.addingTimeInterval(60))

        try persistence.save(board)
        #expect(persistence.load() == .loaded(board))
    }

    @Test func fileMatchesDocumentedFormat() throws {
        var board = Board()
        board.add(title: "Write Q4 report", now: t0)
        try persistence.save(board)

        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: persistence.fileURL)) as? [String: Any])
        #expect(json["version"] as? Int == 2)
        #expect(Set(json.keys) == ["version", "todo", "onHold", "done", "repeats"])
        let first = try #require((json["todo"] as? [[String: Any]])?.first)
        #expect(first["title"] as? String == "Write Q4 report")
        #expect(first["createdAt"] as? String == "2027-01-15T08:00:00Z")
    }

    @Test func corruptFileIsMovedAsideNotOverwritten() throws {
        try FileManager.default.createDirectory(at: persistence.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json {".utf8).write(to: persistence.fileURL)

        guard case .recoveredFromCorruptFile(let backup) = persistence.load() else {
            Issue.record("expected recovery")
            return
        }
        #expect(!FileManager.default.fileExists(atPath: persistence.fileURL.path))
        #expect(backup.lastPathComponent.hasPrefix("tasks.corrupt-"))
        #expect(try String(contentsOf: backup, encoding: .utf8) == "not json {")
    }

    @Test func fileBreakingInvariantsIsTreatedAsCorrupt() throws {
        let card = """
        {"id":"8F2C0000-0000-0000-0000-000000000000","title":"X","note":"","createdAt":"2026-12-10T09:00:00Z"}
        """
        let json = #"{"version":1,"todo":[\#(card)],"onHold":[\#(card)],"done":[]}"#
        try FileManager.default.createDirectory(at: persistence.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(json.utf8).write(to: persistence.fileURL)

        guard case .recoveredFromCorruptFile = persistence.load() else {
            Issue.record("duplicate ids should not load")
            return
        }
    }

    @Test func newerVersionIsNotLoadedOrDestroyed() throws {
        let json = #"{"version":3,"todo":[],"onHold":[],"done":[]}"#
        try FileManager.default.createDirectory(at: persistence.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(json.utf8).write(to: persistence.fileURL)

        guard case .recoveredFromCorruptFile(let backup) = persistence.load() else {
            Issue.record("expected recovery")
            return
        }
        #expect(FileManager.default.fileExists(atPath: backup.path))
    }
}

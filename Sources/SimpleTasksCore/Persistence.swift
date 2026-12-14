import Foundation

/// Reads and writes `tasks.json` (data-model.md → Storage file).
///
/// - Writes are atomic: a crash mid-write never leaves a half-written file.
/// - An unreadable file is never overwritten: it's renamed to `tasks.corrupt-<timestamp>.json`
///   and the app starts empty.
public struct Persistence: Sendable {
    /// 2 adds `wakeAt`, `repeatID`, `dueDate` on cards and the `repeats` list. Version 1 files load
    /// unchanged (no repeats) and are saved as 2.
    public static let currentVersion = 2

    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// `~/Library/Application Support/SimpleTasks/tasks.json`
    public static func defaultLocation() -> Persistence {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return Persistence(fileURL: support.appendingPathComponent("SimpleTasks/tasks.json"))
    }

    public enum LoadResult: Equatable, Sendable {
        /// File read fine.
        case loaded(Board)
        /// No file yet (first launch).
        case empty
        /// File couldn't be read; it was moved aside to `backupURL`. Starting empty.
        case recoveredFromCorruptFile(backupURL: URL)

        public var board: Board {
            if case .loaded(let board) = self { return board }
            return Board()
        }
    }

    public func load() -> LoadResult {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return .empty }
        do {
            let data = try Data(contentsOf: fileURL)
            let file = try Self.decoder.decode(TaskFile.self, from: data)
            guard file.version <= Self.currentVersion else { throw LoadError.unsupportedVersion(file.version) }
            let board = Board(todo: file.todo, onHold: file.onHold, done: file.done, repeats: file.repeats ?? [])
            guard board.invariantViolations.isEmpty else { throw LoadError.invalid(board.invariantViolations) }
            return .loaded(board)
        } catch {
            return .recoveredFromCorruptFile(backupURL: moveAside())
        }
    }

    public func save(_ board: Board) throws {
        let file = TaskFile(version: Self.currentVersion, todo: board.todo, onHold: board.onHold, done: board.done, repeats: board.repeats)
        let data = try Self.encoder.encode(file)
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }

    // MARK: Private

    private enum LoadError: Error {
        case unsupportedVersion(Int)
        case invalid([String])
    }

    private struct TaskFile: Codable {
        var version: Int
        var todo: [Card]
        var onHold: [Card]
        var done: [Card]
        var repeats: [RepeatRule]?
    }

    private func moveAside() -> URL {
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let backup = fileURL.deletingLastPathComponent().appendingPathComponent("tasks.corrupt-\(stamp).json")
        try? FileManager.default.moveItem(at: fileURL, to: backup)
        return backup
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

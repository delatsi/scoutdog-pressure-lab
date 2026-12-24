import Foundation

/// Rounds in one file on the phone. Kept out of backups, so they go nowhere else.
public struct RoundStore: Sendable {
    let file: URL

    public init(file: URL) { self.file = file }

    /// Newest first.
    public func load() throws -> [Round] {
        guard FileManager.default.fileExists(atPath: file.path) else { return [] }
        return try JSONDecoder().decode([Round].self, from: Data(contentsOf: file))
    }

    public func save(_ round: Round) throws {
        var rounds = try load().filter { $0.id != round.id }
        rounds.append(round)
        try write(rounds.sorted { $0.date > $1.date })
    }

    public func delete(_ id: Round.ID) throws {
        try write(load().filter { $0.id != id })
    }

    public func deleteAll() throws {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        try FileManager.default.removeItem(at: file)
    }

    private func write(_ rounds: [Round]) throws {
        var folder = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // On the folder, because each save replaces the file.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        try JSONEncoder().encode(rounds).write(to: file, options: [.atomic, .completeFileProtection])
    }
}

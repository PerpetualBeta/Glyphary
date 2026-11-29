import Foundation

/// The favorites list, in the order characters were added.
///
/// Persisted as JSON to `favorites.json` in the app's Application Support
/// folder: 0600, written atomically via a sibling temp file and rename. The
/// in-memory list is authoritative while the app runs; the file carries it
/// between launches.
public final class GlypharyStore {

    public struct Favorite: Codable, Hashable, Sendable {
        public let codePoint: UInt32
        public let added: Date
    }

    private let fileURL: URL
    private let lock = NSLock()
    private var items: [Favorite] = []

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let base = FileManager.default
                .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Glyphary", isDirectory: true)
            self.fileURL = base.appendingPathComponent("favorites.json")
        }
        self.items = Self.read(from: self.fileURL)
        Self.sweepStaleTemps(in: self.fileURL.deletingLastPathComponent())
    }

    /// A crash between the temp write and the rename leaves a `.favorites-<pid>.json`
    /// behind; a new process has a new pid and would never reuse it. Remove anything
    /// that is not this process's own temp.
    private static func sweepStaleTemps(in dir: URL) {
        let own = ".favorites-\(ProcessInfo.processInfo.processIdentifier).json"
        guard let entries = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return }
        for name in entries where name.hasPrefix(".favorites-") && name != own {
            try? FileManager.default.removeItem(atPath: dir.appendingPathComponent(name).path)
        }
    }

    public var all: [Favorite] {
        lock.lock()
        defer { lock.unlock() }
        return items
    }

    public func isFavorite(_ codePoint: UInt32) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return items.contains { $0.codePoint == codePoint }
    }

    /// Add a code point, or remove it if it is already there. Returns the new
    /// state: true means it is a favorite now.
    @discardableResult
    public func toggle(_ codePoint: UInt32) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if let i = items.firstIndex(where: { $0.codePoint == codePoint }) {
            items.remove(at: i)
        } else {
            items.append(Favorite(codePoint: codePoint, added: Date()))
        }
        persistLocked()
        return items.contains { $0.codePoint == codePoint }
    }

    private func persistLocked() {
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(items) else { return }
        let temp = dir.appendingPathComponent(".favorites-\(ProcessInfo.processInfo.processIdentifier).json")
        guard (try? data.write(to: temp, options: .atomic)) != nil else { return }
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: temp.path)
        // POSIX rename atomically REPLACES an existing destination. Do not use
        // FileManager.moveItem here: it throws FileExists (NSCocoaErrorDomain 516,
        // underlying EEXIST) when the destination is already there, which made
        // every persist after the first a silent no-op.
        guard rename(temp.path, fileURL.path) == 0 else { return }
    }

    private static func read(from url: URL) -> [Favorite] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([Favorite].self, from: data)) ?? []
    }
}

import Foundation

/// Name and general category for every assigned code point.
///
/// The data is UnicodeData.txt, shipped in the app's Resources and parsed
/// once at launch. The file format is fixed by the Unicode standard:
/// `codepoint;name;category;...`, one line per assigned code point, `#`
/// comments at the top. Unassigned code points have no line and so no entry.
public struct UnicodeTable: Sendable {

    public struct Entry: Sendable, Hashable {
        public let codePoint: UInt32
        public let name: String
        public let category: String
    }

    public private(set) var entries: [UInt32: Entry] = [:]

    public init() {}

    /// Load the copy bundled with the app.
    public static func load() throws -> UnicodeTable {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("UnicodeData.txt"),
              FileManager.default.fileExists(atPath: url.path) else {
            throw UnicodeTableError.missingData
        }
        return try load(from: url)
    }

    public static func load(from url: URL) throws -> UnicodeTable {
        let text = try String(contentsOf: url, encoding: .utf8)
        var table = UnicodeTable()
        table.entries.reserveCapacity(16_000)
        for line in text.split(whereSeparator: \.isNewline) {
            guard !line.hasPrefix("#") else { continue }
            let fields = line.split(separator: ";", omittingEmptySubsequences: false)
            guard fields.count >= 3,
                  let code = UInt32(fields[0].trimmingCharacters(in: .whitespaces), radix: 16) else { continue }
            let name = String(fields[1])
            guard !name.isEmpty else { continue }
            table.entries[code] = Entry(codePoint: code, name: name, category: String(fields[2]))
        }
        return table
    }

    public func entry(for codePoint: UInt32) -> Entry? { entries[codePoint] }
    public func name(of codePoint: UInt32) -> String? {
        if let entry = entries[codePoint] { return entry.name }
        return Self.cjkGeneratedName(of: codePoint)
    }

    /// The CJK Unified Ideograph blocks that Unicode 16.0.0's UnicodeData.txt
    /// lists only by `<block, First/Last>` boundary lines instead of one line
    /// per ideograph. The standard defines those names algorithmically, as
    /// "CJK UNIFIED IDEOGRAPH-" plus the code point in uppercase hex, so the
    /// table supplies them here. (CJK Compatibility Ideographs F900–FAFF are
    /// listed per character in the file and need no generation. A position
    /// that is unassigned inside one of these spans still gets the
    /// conventional name; the spans are the published block ranges.)
    private static let cjkUnifiedSpans: [ClosedRange<UInt32>] = [
        0x3400...0x4DBF,      // CJK Extension A
        0x4E00...0x9FFF,      // CJK Unified Ideographs
        0x20000...0x2EBEF,    // CJK Extensions B–F
        0x30000...0x323AF,    // CJK Extensions G–H
    ]

    static func cjkGeneratedName(of codePoint: UInt32) -> String? {
        for span in cjkUnifiedSpans where span.contains(codePoint) {
            return "CJK UNIFIED IDEOGRAPH-\(String(codePoint, radix: 16).uppercased())"
        }
        return nil
    }

    public enum UnicodeTableError: Error {
        case missingData
    }
}

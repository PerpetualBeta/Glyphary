import Foundation

/// Name, general category and alias for every assigned code point, plus the
/// named blocks that partition the code point space.
///
/// The data is UnicodeData.txt and Blocks.txt, shipped in the app's Resources
/// and parsed once at launch. The file formats are fixed by the Unicode
/// standard: UnicodeData.txt is `codepoint;name;category;...`, one line per
/// assigned code point; Blocks.txt is `first..last; block name`. Unassigned
/// code points have no line and so no entry.
public struct UnicodeTable: Sendable {

    public struct Entry: Sendable, Hashable {
        public let codePoint: UInt32
        public let name: String
        public let category: String
        /// The "other name" field: the former name of a code point. The
        /// control characters all carry the name "<control>" in Unicode
        /// 16.0.0, and this is what says which one is which.
        public let alias: String?
    }

    /// One named block from Blocks.txt.
    public struct UnicodeBlock: Sendable, Hashable {
        public let name: String
        public let range: ClosedRange<UInt32>

        public init(name: String, range: ClosedRange<UInt32>) {
            self.name = name
            self.range = range
        }
    }

    public private(set) var entries: [UInt32: Entry] = [:]
    public private(set) var blocks: [UnicodeBlock] = []

    /// Every code point whose general category is Cc. In the standard this is
    /// exactly the three spans U+0000–001F, U+007F and U+0080–009F; deriving
    /// the set from the data keeps the parser the single source of truth.
    public private(set) var controlPoints: Set<UInt32> = []

    public init() {}

    init(entries: [UInt32: Entry], blocks: [UnicodeBlock]) {
        self.entries = entries
        self.blocks = blocks
        self.controlPoints = Set(entries.values.filter { $0.category == "Cc" }.map(\.codePoint))
    }

    /// Load the copies bundled with the app: the data file and, beside it,
    /// the block file.
    public static func load() throws -> UnicodeTable {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("UnicodeData.txt"),
              FileManager.default.fileExists(atPath: url.path) else {
            throw UnicodeTableError.missingData
        }
        var table = try load(from: url)
        let blocksURL = url.deletingLastPathComponent().appendingPathComponent("Blocks.txt")
        if FileManager.default.fileExists(atPath: blocksURL.path) {
            table.blocks = try loadBlocks(from: blocksURL)
        }
        return table
    }

    public static func load(from url: URL) throws -> UnicodeTable {
        let text = try String(contentsOf: url, encoding: .utf8)
        var entries: [UInt32: Entry] = [:]
        entries.reserveCapacity(16_000)
        for line in text.split(whereSeparator: \.isNewline) {
            guard !line.hasPrefix("#") else { continue }
            let fields = line.split(separator: ";", omittingEmptySubsequences: false)
            guard fields.count >= 3,
                  let code = UInt32(fields[0].trimmingCharacters(in: .whitespaces), radix: 16) else { continue }
            let name = String(fields[1])
            guard !name.isEmpty else { continue }
            // The "other name" column is the eleventh: name, category,
            // combining class and bidi class, the decomposition fields and
            // the numeric-value columns come before it.
            let alias = fields.count > 10 ? String(fields[10]).trimmingCharacters(in: .whitespaces) : ""
            entries[code] = Entry(codePoint: code, name: name, category: String(fields[2]),
                                  alias: alias.isEmpty ? nil : alias)
        }
        return UnicodeTable(entries: entries, blocks: [])
    }

    /// Parse the block file. Lines are `0000..007F; Basic Latin`; anything
    /// else (comments, blanks) is skipped. The result is in code point order.
    public static func loadBlocks(from url: URL) throws -> [UnicodeBlock] {
        let text = try String(contentsOf: url, encoding: .utf8)
        var blocks: [UnicodeBlock] = []
        for line in text.split(whereSeparator: \.isNewline) {
            guard !line.hasPrefix("#") else { continue }
            let fields = line.split(separator: ";", omittingEmptySubsequences: false)
            guard fields.count >= 2 else { continue }
            let ends = fields[0].trimmingCharacters(in: .whitespaces).split(separator: ".")
            guard ends.count == 2,
                  let first = UInt32(String(ends[0]), radix: 16),
                  let last = UInt32(String(ends[1]), radix: 16),
                  first <= last else { continue }
            let name = String(fields[1]).trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }
            blocks.append(UnicodeBlock(name: name, range: first...last))
        }
        return blocks.sorted { $0.range.lowerBound < $1.range.lowerBound }
    }

    public func entry(for codePoint: UInt32) -> Entry? { entries[codePoint] }
    public func name(of codePoint: UInt32) -> String? {
        if let entry = entries[codePoint] { return entry.name }
        return Self.cjkGeneratedName(of: codePoint)
    }
    public func category(of codePoint: UInt32) -> String? { entries[codePoint]?.category }

    /// The block containing a code point, if one is named for it. Ranges the
    /// standard leaves ungrouped (for instance U+2100–214F has no block in
    /// 16.0.0) belong to none.
    public func block(containing codePoint: UInt32) -> UnicodeBlock? {
        var low = 0, high = blocks.count - 1
        var found: UnicodeBlock?
        while low <= high {
            let mid = (low + high) / 2
            if blocks[mid].range.lowerBound > codePoint {
                high = mid - 1
            } else {
                found = blocks[mid]
                low = mid + 1
            }
        }
        if let found, found.range.contains(codePoint) { return found }
        return nil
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

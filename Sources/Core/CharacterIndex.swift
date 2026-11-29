import Foundation

/// One search hit: a code point and, when the Unicode data names it, the name.
public struct SearchHit: Hashable, Sendable {
    public let codePoint: UInt32
    public let name: String?

    public init(codePoint: UInt32, name: String?) {
        self.codePoint = codePoint
        self.name = name
    }
}

/// Search the Unicode table by code point, by the character itself, or by name.
public enum CharacterIndex {

    /// The code point's label: `U+0041`, `U+1F600`. Above the BMP the width
    /// grows to five hex digits.
    public static func label(for codePoint: UInt32) -> String {
        codePoint > 0xFFFF
            ? String(format: "U+%05X", codePoint)
            : String(format: "U+%04X", codePoint)
    }

    /// The forms the code point is accepted in: `1F600`, `u+1F600`, `U+1f600`,
    /// `0x1F600`. Case-insensitive, one to six hex digits.
    public static func parseCodePoint(_ query: String) -> UInt32? {
        var s = query
        if s.hasPrefix("U+") || s.hasPrefix("u+") {
            s.removeFirst(2)
        } else if s.hasPrefix("0x") {
            s.removeFirst(2)
        }
        guard !s.isEmpty, s.count <= 6, s.allSatisfy({ $0.isHexDigit }) else { return nil }
        return UInt32(s, radix: 16)
    }

    /// Run a search. Code point forms win first (so `A` is U+0041, not the
    /// name "A"), then the literal characters typed, then a case-insensitive
    /// substring of the Unicode name or its alias (the control characters'
    /// former names: `bell` finds U+0007). Results are capped and sorted by
    /// code point.
    public static func search(_ query: String, in table: UnicodeTable, limit: Int = 512) -> [SearchHit] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }

        if let cp = parseCodePoint(q) {
            let name = table.name(of: cp)
            return [SearchHit(codePoint: cp, name: name)]
        }

        let scalars = Array(q.unicodeScalars)
        if scalars.count == 1, let only = scalars.first {
            let cp = UInt32(only)
            let name = table.name(of: cp)
            return [SearchHit(codePoint: cp, name: name)]
        }

        let lower = q.lowercased()
        let hits = table.entries.values
            .filter { $0.name.lowercased().contains(lower)
                      || ($0.alias?.lowercased().contains(lower) ?? false) }
            .sorted { $0.codePoint < $1.codePoint }
            .prefix(limit)
            .map { SearchHit(codePoint: $0.codePoint, name: $0.name) }
        return Array(hits)
    }
}

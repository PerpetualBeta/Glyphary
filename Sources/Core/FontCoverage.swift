import AppKit

/// Which code points a font can draw, read from the font's own character set.
public enum FontCoverage {

    public static func font(family: String, size: CGFloat = 18) -> NSFont {
        NSFont(name: family, size: size) ?? NSFont.systemFont(ofSize: size)
    }

    /// Every code point in `range` that the font covers.
    public static func available(codePoints range: ClosedRange<UInt32>, in font: NSFont) -> Set<UInt32> {
        let set = CTFontCopyCharacterSet(font as CTFont) as CharacterSet
        var result = Set<UInt32>()
        result.reserveCapacity(min(range.count, 0x20000))
        var cp = range.lowerBound
        while cp <= range.upperBound {
            if let scalar = Unicode.Scalar(cp), set.contains(scalar) {
                result.insert(cp)
            }
            cp &+= 1
        }
        return result
    }
}

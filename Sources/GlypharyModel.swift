import AppKit
import Foundation
import GlypharyCore
import Observation

/// The state of the main window: which view is showing, what is searched,
/// which font draws the grid, and what was just copied.
@MainActor
@Observable
final class GlypharyModel {

    enum Mode: String, CaseIterable, Identifiable {
        case unicode = "Unicode"
        case emoji = "Emoji"
        case favorites = "Favorites"
        var id: String { rawValue }
    }

    /// The Basic Multilingual Plane, one page of 4,096 code points each.
    static let unicodePageCount = 16
    static let unicodePageSize: UInt32 = 0x1000

    /// The picker's name for the system font. The font's own family name on
    /// modern macOS is private (".AppleSystemUIFont") and is not in the
    /// available-families list, so the picker shows "System" and
    /// `FontCoverage.font` resolves it to `NSFont.systemFont`.
    static let systemFamily = "System"

    let table: UnicodeTable
    let store: GlypharyStore

    /// Every code point Apple Color Emoji can draw on this Mac, in code point
    /// order. Follows the operating system: new emoji in a new macOS appear
    /// here without an update to the app.
    let emojiList: [SearchHit]
    /// The font the Emoji view is drawn in: Apple Color Emoji, or the grid
    /// font when the emoji font is missing (it is present on every Mac).
    let emojiFont: NSFont
    let fontFamilies: [String]

    var favorites: [SearchHit]

    var mode: Mode = .unicode
    var search = ""
    var currentPage = 0
    private(set) var fontFamily: String
    private(set) var glyphFont: NSFont
    var lastCopied: SearchHit?

    /// The BMP code points the current font can draw. Recomputed on launch
    /// and on every font change, never during a view update.
    private var coverage: Set<UInt32> = []

    init(table: UnicodeTable, store: GlypharyStore) {
        self.table = table
        self.store = store
        self.fontFamily = Self.systemFamily
        self.glyphFont = NSFont.systemFont(ofSize: 20)
        if let emojiFont = NSFont(name: "Apple Color Emoji", size: 20) {
            self.emojiFont = emojiFont
            let points = FontCoverage.available(codePoints: 0 ... 0x10FFFF, in: emojiFont)
            self.emojiList = points.sorted().map { SearchHit(codePoint: $0, name: table.name(of: $0)) }
        } else {
            self.emojiFont = NSFont.systemFont(ofSize: 20)
            self.emojiList = []
            glLog("Apple Color Emoji not found; the Emoji view will be empty")
        }
        let available = NSFontManager.shared.availableFontFamilies.sorted()
        self.fontFamilies = available.contains(Self.systemFamily) ? available : [Self.systemFamily] + available
        self.favorites = store.all.map { SearchHit(codePoint: $0.codePoint, name: table.name(of: $0.codePoint)) }
        self.coverage = FontCoverage.available(codePoints: 0 ... 0xFFFF, in: self.glyphFont)
        glLog("Launch: \(table.entries.count) named characters, \(self.emojiList.count) emoji, font \(self.fontFamily) covers \(self.coverage.count) of 65536 BMP code points")
    }

    // MARK: - Grid data

    /// What the grid shows, in order.
    var cells: [SearchHit] {
        if !search.isEmpty {
            return CharacterIndex.search(search, in: table)
        }
        switch mode {
        case .unicode:
            let base = UInt32(currentPage) * Self.unicodePageSize
            var hits: [SearchHit] = []
            hits.reserveCapacity(Int(Self.unicodePageSize))
            var cp = base
            while cp < base + Self.unicodePageSize {
                hits.append(SearchHit(codePoint: cp, name: table.name(of: cp)))
                cp &+= 1
            }
            return hits
        case .emoji:
            return emojiList
        case .favorites:
            return favorites
        }
    }

    var cellCount: Int { cells.count }

    /// Can the selected font draw this code point?
    func isCovered(_ codePoint: UInt32) -> Bool {
        coverage.contains(codePoint)
    }

    /// Pick the font the grid is drawn in and recompute its coverage.
    func selectFont(_ family: String) {
        guard family != fontFamily else { return }
        fontFamily = family
        glyphFont = FontCoverage.font(family: family, size: 20)
        coverage = FontCoverage.available(codePoints: 0 ... 0xFFFF, in: glyphFont)
        glLog("Font: \(family), \(coverage.count) of 65536 BMP code points")
    }

    // MARK: - Actions

    func isFavorite(_ codePoint: UInt32) -> Bool {
        favorites.contains { $0.codePoint == codePoint }
    }

    func toggleFavorite(_ hit: SearchHit) {
        let now = store.toggle(hit.codePoint)
        favorites = store.all.map { SearchHit(codePoint: $0.codePoint, name: table.name(of: $0.codePoint)) }
        glLog("\(now ? "Favorited" : "Removed favorite") U+\(String(format: "%04X", hit.codePoint)) \(hit.name ?? "unassigned")")
    }

    func copy(_ hit: SearchHit) {
        guard let scalar = Unicode.Scalar(hit.codePoint) else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(String(scalar), forType: .string)
        lastCopied = hit
        glLog("Copied U+\(String(format: "%04X", hit.codePoint)) \(hit.name ?? "unassigned")")
    }

    /// The label for a character in the status line.
    func display(_ hit: SearchHit) -> String {
        if hit.name == "<control>" { return "control character" }
        return hit.name ?? "unassigned"
    }
}

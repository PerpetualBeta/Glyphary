import AppKit
import Foundation
import GlypharyCore
import Observation

/// The state of the main window: which view is showing, which group is
/// selected, what is searched, whether the control characters are shown,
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

    /// The picker's name for the system font. The font's own family name on
    /// modern macOS is private (".AppleSystemUIFont") and is not in the
    /// available-families list, so the picker shows "System" and
    /// `FontCoverage.font` resolves it to `NSFont.systemFont`.
    static let systemFamily = "System"

    /// The control characters are hidden by default; the toggle's choice is
    /// remembered between launches.
    private static let showControlsKey = "showControls"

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

    var mode: Mode = .unicode {
        didSet {
            guard oldValue != mode else { return }
            lastGroupID[oldValue] = selectedGroupID
            let groups = self.groups
            selectedGroupID = lastGroupID[mode].flatMap { id in
                groups.first(where: { $0.id == id })?.id
            } ?? groups.first?.id
        }
    }
    var search = ""
    /// The group selected in the sidebar, and where the grid shows it.
    var selectedGroupID: String? {
        didSet {
            guard oldValue != selectedGroupID else { return }
            rebuildCells()
        }
    }
    /// Show or hide the control characters in the Unicode view. Off by
    /// default, remembered between launches.
    var showControls: Bool {
        didSet {
            guard oldValue != showControls else { return }
            UserDefaults.standard.set(showControls, forKey: Self.showControlsKey)
            rebuildCells()
        }
    }
    private(set) var fontFamily: String
    private(set) var glyphFont: NSFont
    var lastCopied: SearchHit?
    /// The last selected group per mode, so switching views returns to the
    /// group the view was on.
    private var lastGroupID: [Mode: String] = [:]

    /// The cells the grid shows for the selected group. Rebuilt when the
    /// selection, the mode, the control toggle or the favorites change, never
    /// during a view update.
    private(set) var visibleCells: [SearchHit] = []

    /// The code points the current font can draw, across the whole of
    /// Unicode. Recomputed on launch and on every font change, never during a
    /// view update.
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
        self.showControls = (UserDefaults.standard.object(forKey: Self.showControlsKey) as? Bool) ?? false
        // Last of the stored properties, so the glyph font can be read for
        // the coverage pass.
        self.coverage = FontCoverage.available(codePoints: 0 ... 0x10FFFF, in: self.glyphFont)
        // Direct assignment in init does not fire the observers, so the
        // first grid build is explicit.
        selectedGroupID = groups.first?.id
        rebuildCells()
        glLog("Launch: \(table.entries.count) named characters, \(table.blocks.count) blocks, " +
              "\(self.emojiList.count) emoji, font \(self.fontFamily) covers \(self.coverage.count) " +
              "of 1114112 code points")
    }

    // MARK: - Groups and grid data

    /// The groups the sidebar shows for the current mode.
    var groups: [GlyphGroup] {
        switch mode {
        case .unicode:
            return CharacterGroups.groups(kind: .unicode, table: table, showControls: showControls)
        case .emoji:
            return CharacterGroups.groups(kind: .emoji, table: table, emoji: emojiList,
                                          showControls: showControls)
        case .favorites:
            return CharacterGroups.groups(kind: .favorites, table: table, favorites: favorites,
                                          showControls: showControls)
        }
    }

    /// What the grid shows, in order: the search results, or the cells of the
    /// selected group.
    var cells: [SearchHit] {
        if !search.isEmpty {
            return CharacterIndex.search(search, in: table)
        }
        return visibleCells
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
        coverage = FontCoverage.available(codePoints: 0 ... 0x10FFFF, in: glyphFont)
        glLog("Font: \(family), \(coverage.count) of 1114112 code points")
    }

    private func rebuildCells() {
        guard let id = selectedGroupID,
              let group = groups.first(where: { $0.id == id }) else {
            visibleCells = []
            return
        }
        switch mode {
        case .unicode:
            visibleCells = CharacterGroups.cells(for: group, table: table, showControls: showControls)
        case .emoji:
            // The group's cells are the covered emoji in the block, not the
            // block's span.
            guard let range = group.range else { visibleCells = []; return }
            visibleCells = emojiList.filter { range.contains($0.codePoint) }
        case .favorites:
            if id == CharacterGroups.allFavoritesID {
                visibleCells = favorites
            } else if let range = group.range {
                visibleCells = favorites
                    .filter { range.contains($0.codePoint) }
                    .sorted { $0.codePoint < $1.codePoint }
            } else {
                visibleCells = []
            }
        }
    }

    // MARK: - Actions

    func isFavorite(_ codePoint: UInt32) -> Bool {
        favorites.contains { $0.codePoint == codePoint }
    }

    func toggleFavorite(_ hit: SearchHit) {
        let now = store.toggle(hit.codePoint)
        favorites = store.all.map { SearchHit(codePoint: $0.codePoint, name: table.name(of: $0.codePoint)) }
        if mode == .favorites {
            rebuildCells()
        }
        glLog("\(now ? "Favorited" : "Removed favorite") \(CharacterIndex.label(for: hit.codePoint)) \(hit.name ?? "unassigned")")
    }

    func copy(_ hit: SearchHit) {
        guard let scalar = Unicode.Scalar(hit.codePoint) else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(String(scalar), forType: .string)
        lastCopied = hit
        glLog("Copied \(CharacterIndex.label(for: hit.codePoint)) \(hit.name ?? "unassigned")")
    }

    /// The label for a character in the status line and the hover help. A
    /// control character goes by its former name (its Unicode 16.0.0 name is
    /// the undifferentiated "<control>").
    func display(_ hit: SearchHit) -> String {
        if let entry = table.entry(for: hit.codePoint), entry.name == "<control>" {
            if let alias = entry.alias { return alias }
            return "control character"
        }
        return hit.name ?? "unassigned"
    }
}

import Foundation

/// One row of the group sidebar: a named Unicode block, or the synthetic
/// "All favorites" group.
public struct GlyphGroup: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    /// The block's span. Nil for the synthetic "All favorites" group, whose
    /// cells the model supplies.
    public let range: ClosedRange<UInt32>?
    /// The number of cells the grid shows for this group.
    public let count: Int

    public init(id: String, name: String, range: ClosedRange<UInt32>?, count: Int) {
        self.id = id
        self.name = name
        self.range = range
        self.count = count
    }
}

/// Builds the sidebar groups and the cells a group shows.
public enum CharacterGroups {

    /// Which mode the groups are for. The app's own mode enum maps onto this.
    public enum Kind: Hashable, Sendable {
        case unicode
        case emoji
        case favorites
    }

    public static let allFavoritesID = "favorites:all"

    /// The id of a block group, namespaced by mode: the same block is a
    /// different group in each mode (the cells it shows differ), and a mode
    /// switch must always change the selection so the grid rebuilds.
    public static func id(of block: UnicodeTable.UnicodeBlock, kind: Kind) -> String {
        "\(prefix(for: kind)):\(block.range.lowerBound)"
    }

    private static func prefix(for kind: Kind) -> String {
        switch kind {
        case .unicode: return "unicode"
        case .emoji: return "emoji"
        case .favorites: return "favorites"
        }
    }

    /// The groups a mode offers, in code point order.
    ///
    /// Unicode: every named block. Emoji: the blocks that contain at least
    /// one code point the emoji font covers, with the covered count.
    /// Favorites: "All favorites" first, then the blocks that hold one.
    public static func groups(kind: Kind, table: UnicodeTable,
                              emoji: [SearchHit] = [], favorites: [SearchHit] = [],
                              showControls: Bool) -> [GlyphGroup] {
        switch kind {
        case .unicode:
            return table.blocks.map { group(for: $0, kind: kind, table: table, showControls: showControls) }
        case .emoji:
            return table.blocks.compactMap { block in
                let count = emojiCount(in: block.range, list: emoji)
                return count > 0 ? GlyphGroup(id: id(of: block, kind: kind), name: block.name,
                                              range: block.range, count: count) : nil
            }
        case .favorites:
            var groups: [GlyphGroup] = []
            if !favorites.isEmpty {
                groups.append(GlyphGroup(id: allFavoritesID, name: "All favorites",
                                         range: nil, count: favorites.count))
            }
            for block in table.blocks {
                let count = favorites.count { block.range.contains($0.codePoint) }
                if count > 0 {
                    groups.append(GlyphGroup(id: id(of: block, kind: kind), name: block.name,
                                             range: block.range, count: count))
                }
            }
            return groups
        }
    }

    /// The cells a block group shows, in code point order: every code point
    /// of the span (unassigned positions included), minus the control
    /// characters when they are hidden.
    public static func cells(for group: GlyphGroup, table: UnicodeTable,
                             showControls: Bool) -> [SearchHit] {
        guard let range = group.range else { return [] }
        var hits: [SearchHit] = []
        hits.reserveCapacity(Int(range.count))
        var cp = range.lowerBound
        while cp <= range.upperBound {
            if showControls || table.category(of: cp) != "Cc" {
                hits.append(SearchHit(codePoint: cp, name: table.name(of: cp)))
            }
            cp &+= 1
        }
        return hits
    }

    // MARK: - Private

    private static func group(for block: UnicodeTable.UnicodeBlock, kind: Kind,
                              table: UnicodeTable, showControls: Bool) -> GlyphGroup {
        GlyphGroup(id: id(of: block, kind: kind), name: block.name, range: block.range,
                   count: visibleCount(in: block.range, table: table, showControls: showControls))
    }

    /// The cells the grid would show in a span: the span's size, minus the
    /// control characters when they are hidden.
    static func visibleCount(in range: ClosedRange<UInt32>, table: UnicodeTable,
                             showControls: Bool) -> Int {
        guard !showControls else { return Int(range.count) }
        let hidden = table.controlPoints.count { range.contains($0) }
        return Int(range.count) - hidden
    }

    /// The emoji list is sorted by code point, so a block's share is a range
    /// count: the first covered point at or after the block's start, then the
    /// run inside the block.
    private static func emojiCount(in range: ClosedRange<UInt32>, list: [SearchHit]) -> Int {
        guard !list.isEmpty else { return 0 }
        var low = 0, high = list.count
        while low < high {
            let mid = (low + high) / 2
            if list[mid].codePoint < range.lowerBound { low = mid + 1 } else { high = mid }
        }
        var count = 0
        while low < list.count, list[low].codePoint <= range.upperBound {
            count += 1
            low += 1
        }
        return count
    }
}

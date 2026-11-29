import XCTest
@testable import GlypharyCore

/// A small hand-written slice of UnicodeData.txt, shaped exactly like the
/// real file, so the parser is tested against the format and not the data.
func makeSampleTable() throws -> UnicodeTable {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("glyphary-tests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("UnicodeData.txt")
    let text = """
    # A comment line the parser must skip
    0000;<control>;Cc;0;BN;;;;;N;NULL;;;;
    0007;<control>;Cc;0;S;;;;;N;BELL;;;;
    0041;LATIN CAPITAL LETTER A;Lu;6;L;;;;;N;;;;
    0061;LATIN SMALL LETTER A;Ll;6;L;;;;;N;;;;
    263A;WHITE SMILING FACE;So;0;ON;;;;;N;;;;
    1F600;GRINNING FACE;So;0;ON;;;;;N;;;;
    1F601;GRINNING FACE WITH SWEAT;So;0;ON;;;;;N;;;;
    """
    try text.write(to: url, atomically: true, encoding: .utf8)
    return try UnicodeTable.load(from: url)
}

/// A small slice of Blocks.txt, in the standard's `first..last; name` format.
func makeSampleBlocks() throws -> [UnicodeTable.UnicodeBlock] {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("glyphary-tests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("Blocks.txt")
    let text = """
    # A comment line the parser must skip
    0000..007F; Basic Latin
    1F600..1F64F; Emoticons
    not a block line
    0080..00FF; Latin-1 Supplement
    """
    try text.write(to: url, atomically: true, encoding: .utf8)
    return try UnicodeTable.loadBlocks(from: url)
}

/// The sample table with the sample blocks attached.
func makeFullTable() throws -> UnicodeTable {
    let entries = try makeSampleTable()
    let blocks = try makeSampleBlocks()
    return UnicodeTable(entries: entries.entries, blocks: blocks)
}

final class UnicodeTableTests: XCTestCase {

    func testNamesAndCategories() throws {
        let table = try makeSampleTable()
        XCTAssertEqual(table.name(of: 0x41), "LATIN CAPITAL LETTER A")
        XCTAssertEqual(table.entry(for: 0x263A)?.category, "So")
        XCTAssertEqual(table.name(of: 0x1F600), "GRINNING FACE")
        XCTAssertEqual(table.entries.count, 7)
        XCTAssertEqual(table.entry(for: 0x0000)?.alias, "NULL")
        XCTAssertEqual(table.entry(for: 0x0007)?.alias, "BELL")
        XCTAssertEqual(Set(table.controlPoints), [0x0000, 0x0007])
    }

    func testUnassignedHasNoEntry() throws {
        let table = try makeSampleTable()
        XCTAssertNil(table.name(of: 0x0378))
    }

    func testCJKGeneratedNames() throws {
        // The sample table has no CJK lines, like the real 16.0.0 file: the
        // unified-ideograph blocks are listed only by First/Last boundary
        // lines, and their names come from the standard's convention.
        let table = try makeSampleTable()
        XCTAssertEqual(table.name(of: 0x4E00), "CJK UNIFIED IDEOGRAPH-4E00")
        XCTAssertEqual(table.name(of: 0x5000), "CJK UNIFIED IDEOGRAPH-5000")
        XCTAssertEqual(table.name(of: 0x3401), "CJK UNIFIED IDEOGRAPH-3401")
        XCTAssertEqual(table.name(of: 0x20000), "CJK UNIFIED IDEOGRAPH-20000")
        XCTAssertEqual(table.name(of: 0x31351), "CJK UNIFIED IDEOGRAPH-31351")
        // Compatibility ideographs are listed per character in the file; not
        // generated here.
        XCTAssertNil(table.name(of: 0xF901))
        // Outside the CJK spans: no entry, no generated name.
        XCTAssertNil(table.name(of: 0xE000))
    }

    func testBlockParsing() throws {
        let blocks = try makeSampleBlocks()
        // Out-of-order input comes back in code point order; the malformed
        // line is dropped.
        XCTAssertEqual(blocks.map(\.name), ["Basic Latin", "Latin-1 Supplement", "Emoticons"])
        XCTAssertEqual(blocks[0].range, 0x0000...0x007F)
        XCTAssertEqual(blocks[2].range, 0x1F600...0x1F64F)
    }

    func testBlockContaining() throws {
        let table = try makeFullTable()
        XCTAssertEqual(table.block(containing: 0x41)?.name, "Basic Latin")
        XCTAssertEqual(table.block(containing: 0x0080)?.name, "Latin-1 Supplement")
        XCTAssertEqual(table.block(containing: 0x1F600)?.name, "Emoticons")
        // U+263A sits in a range the standard leaves ungrouped, and 0x1F650
        // is just past the Emoticons block.
        XCTAssertNil(table.block(containing: 0x263A))
        XCTAssertNil(table.block(containing: 0x1F650))
    }
}

final class CharacterGroupsTests: XCTestCase {

    func testUnicodeGroupsCarryVisibleCounts() throws {
        let table = try makeFullTable()
        let off = CharacterGroups.groups(kind: .unicode, table: table, showControls: false)
        XCTAssertEqual(off.count, 3)
        // Basic Latin's 128 code points minus the two sample controls.
        XCTAssertEqual(off.first { $0.name == "Basic Latin" }?.count, 126)
        let on = CharacterGroups.groups(kind: .unicode, table: table, showControls: true)
        XCTAssertEqual(on.first { $0.name == "Basic Latin" }?.count, 128)
    }

    func testEmojiGroupsOnlyShowCoveredBlocks() throws {
        let table = try makeFullTable()
        // The list is sorted by code point, as the model builds it. U+263A is
        // covered by the emoji font but sits in no sample block.
        let emoji = [
            SearchHit(codePoint: 0x263A, name: "WHITE SMILING FACE"),
            SearchHit(codePoint: 0x1F600, name: "GRINNING FACE"),
            SearchHit(codePoint: 0x1F601, name: "GRINNING FACE WITH SWEAT"),
        ]
        let groups = CharacterGroups.groups(kind: .emoji, table: table, emoji: emoji, showControls: true)
        XCTAssertEqual(groups.map(\.name), ["Emoticons"])
        XCTAssertEqual(groups[0].count, 2)
    }

    func testFavoriteGroups() throws {
        let table = try makeFullTable()
        let favorites = [
            SearchHit(codePoint: 0x41, name: "LATIN CAPITAL LETTER A"),
            SearchHit(codePoint: 0x61, name: "LATIN SMALL LETTER A"),
        ]
        let groups = CharacterGroups.groups(kind: .favorites, table: table,
                                            favorites: favorites, showControls: true)
        XCTAssertEqual(groups.map(\.name), ["All favorites", "Basic Latin"])
        XCTAssertEqual(groups[0].id, CharacterGroups.allFavoritesID)
        XCTAssertNil(groups[0].range)
        XCTAssertEqual(groups[1].count, 2)
        XCTAssertTrue(CharacterGroups.groups(kind: .favorites, table: table,
                                             favorites: [], showControls: true).isEmpty)
    }

    func testCellsSkipControlsWhenHidden() throws {
        let table = try makeFullTable()
        let block = table.blocks.first { $0.name == "Basic Latin" }!
        let group = GlyphGroup(id: CharacterGroups.id(of: block, kind: .unicode), name: block.name,
                               range: block.range, count: 128)
        let shown = CharacterGroups.cells(for: group, table: table, showControls: true)
        XCTAssertEqual(shown.count, 128)
        let hidden = CharacterGroups.cells(for: group, table: table, showControls: false)
        XCTAssertEqual(hidden.count, 126)
        XCTAssertFalse(hidden.contains { $0.codePoint == 0x0000 })
        XCTAssertFalse(hidden.contains { $0.codePoint == 0x0007 })
        // Unassigned positions still show.
        XCTAssertTrue(hidden.contains { $0.codePoint == 0x0008 })
    }
}

final class GlypharyStoreTests: XCTestCase {

    private func storeURL() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("glyphary-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("favorites.json")
    }

    func testToggleIsAdditiveUntilRemoved() throws {
        let url = try storeURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let store = GlypharyStore(fileURL: url)
        XCTAssertTrue(store.toggle(0x263A))
        XCTAssertTrue(store.isFavorite(0x263A))
        XCTAssertTrue(store.toggle(0x1F600))
        XCTAssertFalse(store.toggle(0x263A))
        XCTAssertFalse(store.isFavorite(0x263A))
        XCTAssertTrue(store.isFavorite(0x1F600))
    }

    func testPersistsAcrossInstances() throws {
        let url = try storeURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let first = GlypharyStore(fileURL: url)
        first.toggle(0x263A)
        first.toggle(0x1F600)
        first.toggle(0x0041)

        let second = GlypharyStore(fileURL: url)
        XCTAssertEqual(second.all.map(\.codePoint), [0x263A, 0x1F600, 0x0041])
    }

    func testMissingFileStartsEmpty() throws {
        let url = try storeURL().appendingPathComponent("never-written.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = GlypharyStore(fileURL: url)
        XCTAssertTrue(store.all.isEmpty)
    }
}

final class CharacterIndexTests: XCTestCase {

    private var table: UnicodeTable!
    override func setUp() {
        table = try? makeSampleTable()
    }

    func testCodePointForms() {
        for q in ["1F600", "1f600", "u+1F600", "U+1f600", "0x1F600", "0x1f600"] {
            let hits = CharacterIndex.search(q, in: table)
            XCTAssertEqual(hits.count, 1, "query: \(q)")
            XCTAssertEqual(hits.first?.codePoint, 0x1F600, "query: \(q)")
            XCTAssertEqual(hits.first?.name, "GRINNING FACE")
        }
    }

    func testCodePointNotInTableStillReturnsTheCodePoint() {
        let hits = CharacterIndex.search("0378", in: table)
        XCTAssertEqual(hits.count, 1)
        XCTAssertEqual(hits.first?.codePoint, 0x0378)
        XCTAssertNil(hits.first?.name)
    }

    func testNameSubstringIsCaseInsensitive() {
        let hits = CharacterIndex.search("smiling", in: table)
        XCTAssertEqual(hits.map(\.codePoint), [0x263A])
        let upper = CharacterIndex.search("GRINNING", in: table)
        XCTAssertEqual(upper.map(\.codePoint), [0x1F600, 0x1F601])
    }

    func testAliasSearchFindsControlCharacters() {
        // The control characters' 16.0.0 names are all "<control>"; it is
        // the alias that says which one is which.
        XCTAssertEqual(CharacterIndex.search("bell", in: table).map(\.codePoint), [0x0007])
        XCTAssertEqual(CharacterIndex.search("NULL", in: table).map(\.codePoint), [0x0000])
    }

    func testLiteralCharacter() {
        let hits = CharacterIndex.search("\u{263A}", in: table)
        XCTAssertEqual(hits.count, 1)
        XCTAssertEqual(hits.first?.codePoint, 0x263A)
    }

    func testEmptyQuery() {
        XCTAssertTrue(CharacterIndex.search("", in: table).isEmpty)
        XCTAssertTrue(CharacterIndex.search("   ", in: table).isEmpty)
    }

    func testCodePointLabels() {
        XCTAssertEqual(CharacterIndex.label(for: 0x41), "U+0041")
        XCTAssertEqual(CharacterIndex.label(for: 0x1F600), "U+1F600")
        XCTAssertEqual(CharacterIndex.label(for: 0x20000), "U+20000")
    }
}

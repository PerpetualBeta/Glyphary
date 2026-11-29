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
    0041;LATIN CAPITAL LETTER A;Lu;6;L;;;;;N;;;;
    0061;LATIN SMALL LETTER A;Ll;6;L;;;;;N;;;;
    263A;WHITE SMILING FACE;So;0;ON;;;;;N;;;;
    1F600;GRINNING FACE;So;0;ON;;;;;N;;;;
    1F601;GRINNING FACE WITH SWEAT;So;0;ON;;;;;N;;;;
    """
    try text.write(to: url, atomically: true, encoding: .utf8)
    return try UnicodeTable.load(from: url)
}

final class UnicodeTableTests: XCTestCase {

    func testNamesAndCategories() throws {
        let table = try makeSampleTable()
        XCTAssertEqual(table.name(of: 0x41), "LATIN CAPITAL LETTER A")
        XCTAssertEqual(table.entry(for: 0x263A)?.category, "So")
        XCTAssertEqual(table.name(of: 0x1F600), "GRINNING FACE")
        XCTAssertEqual(table.entries.count, 6)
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

    func testLiteralCharacter() {
        let hits = CharacterIndex.search("\u{263A}", in: table)
        XCTAssertEqual(hits.count, 1)
        XCTAssertEqual(hits.first?.codePoint, 0x263A)
    }

    func testEmptyQuery() {
        XCTAssertTrue(CharacterIndex.search("", in: table).isEmpty)
        XCTAssertTrue(CharacterIndex.search("   ", in: table).isEmpty)
    }
}

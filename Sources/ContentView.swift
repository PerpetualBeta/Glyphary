import SwiftUI
import GlypharyCore

struct ContentView: View {
    @Bindable var model: GlypharyModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            grid
            Divider()
            statusBar
        }
        .frame(minWidth: 760, minHeight: 480)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            Picker("View", selection: $model.mode) {
                ForEach(GlypharyModel.Mode.allCases) { m in
                    Text(m.rawValue).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 250)

            if model.mode == .unicode {
                pageControls
            }

            Spacer()

            fontMenu
                .frame(maxWidth: 220)

            searchField
                .frame(width: 230)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var pageControls: some View {
        HStack(spacing: 4) {
            Button {
                model.currentPage = max(0, model.currentPage - 1)
            } label: {
                Image(systemName: "chevron.left")
            }
            .disabled(model.currentPage == 0)

            let base = UInt32(model.currentPage) * GlypharyModel.unicodePageSize
            Text(String(format: "U+%04X \u{2013} U+%04X", base, base + 0xFFF))
                .font(.system(size: 11, design: .monospaced))
                .frame(width: 150)

            Button {
                model.currentPage = min(GlypharyModel.unicodePageCount - 1, model.currentPage + 1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(model.currentPage == GlypharyModel.unicodePageCount - 1)
        }
        .buttonStyle(.borderless)
    }

    private var fontMenu: some View {
        Menu {
            ForEach(model.fontFamilies, id: \.self) { family in
                Button(family) {
                    model.selectFont(family)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "textformat")
                Text(model.fontFamily)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .menuIndicator(.hidden)
    }

    private var searchField: some View {
        HStack(spacing: 4) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Name, code point or character", text: $model.search)
                .textFieldStyle(.plain)
            if !model.search.isEmpty {
                Button {
                    model.search = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    // MARK: - Grid

    private let columns: [GridItem] = Array(repeating: GridItem(.fixed(62), spacing: 3), count: 16)

    private var grid: some View {
        ScrollView {
            if model.search.isEmpty && model.mode == .favorites && model.favorites.isEmpty {
                emptyFavorites
            } else {
                LazyVGrid(columns: columns, spacing: 3) {
                    ForEach(model.cells, id: \.codePoint) { hit in
                        GlyphCellView(model: model, hit: hit)
                    }
                }
                .padding(10)
            }
        }
    }

    private var emptyFavorites: some View {
        VStack(spacing: 8) {
            Image(systemName: "star")
                .font(.system(size: 28))
                .foregroundStyle(.secondary)
            Text("No favorites yet")
                .font(.headline)
            Text("Hover a character in the Unicode or Emoji view and click the star.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 80)
    }

    // MARK: - Status bar

    private var statusBar: some View {
        HStack(spacing: 8) {
            if let copied = model.lastCopied {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(statusCopyText(copied))
                }
            }
            Spacer()
            Text("\(model.cellCount) characters")
                .foregroundStyle(.secondary)
        }
        .font(.system(size: 11))
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
    }

    private func statusCopyText(_ hit: SearchHit) -> String {
        let name = model.display(hit)
        return "Copied \(String(format: "U+%04X", hit.codePoint))  \(name)"
    }
}

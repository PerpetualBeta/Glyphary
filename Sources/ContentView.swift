import SwiftUI
import GlypharyCore

struct ContentView: View {
    @Bindable var model: GlypharyModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HStack(spacing: 0) {
                groupSidebar
                    .frame(width: 240)
                Divider()
                grid
            }
            Divider()
            statusBar
        }
        .frame(minWidth: 900, minHeight: 480)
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
                controlsToggle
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

    /// The control characters are hidden by default; the toggle reveals them
    /// in the Unicode view. Its state is the icon: an open eye means they are
    /// showing.
    private var controlsToggle: some View {
        Button {
            model.showControls.toggle()
        } label: {
            Image(systemName: model.showControls ? "eye.fill" : "eye")
        }
        .buttonStyle(.borderless)
        .foregroundStyle(model.showControls ? Color.accentColor : Color.secondary)
        .help("Show or hide the control characters (U+0000–U+001F, U+007F, U+0080–U+009F)")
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

    // MARK: - Group sidebar

    private var groupSidebar: some View {
        List(selection: $model.selectedGroupID) {
            ForEach(model.groups) { group in
                HStack(spacing: 6) {
                    Text(group.name)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer()
                    Text("\(group.count)")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                .tag(group.id)
            }
        }
        .listStyle(.sidebar)
    }

    // MARK: - Grid

    // As many 58–62pt columns as the pane holds; the pane width moves with
    // the sidebar and the window.
    private let columns = [GridItem(.adaptive(minimum: 58, maximum: 62), spacing: 3)]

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
        return "Copied \(CharacterIndex.label(for: hit.codePoint))  \(name)"
    }
}

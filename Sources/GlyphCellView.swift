import SwiftUI
import GlypharyCore

/// One character in the grid: the glyph in the selected font, its code point,
/// a star on hover, a check flash when copied.
struct GlyphCellView: View {
    var model: GlypharyModel
    let hit: SearchHit

    @State private var hovering = false
    @State private var justCopied = false

    private var character: String {
        guard let scalar = Unicode.Scalar(hit.codePoint) else { return "\u{FFFD}" }
        return String(scalar)
    }

    /// The Emoji view is a list of what Apple Color Emoji covers, so it is
    /// always drawn in that font at full strength; the other views are drawn
    /// in the picked grid font, dimmed where it does not cover the character.
    private var cellFont: NSFont {
        model.mode == .emoji ? model.emojiFont : model.glyphFont
    }

    private var covered: Bool {
        model.mode == .emoji || model.isCovered(hit.codePoint)
    }

    private var isFavorite: Bool { model.isFavorite(hit.codePoint) }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(covered
                      ? Color(nsColor: .controlBackgroundColor)
                      : Color(nsColor: .controlBackgroundColor).opacity(0.35))

            VStack(spacing: 1) {
                Text(character)
                    .font(Font(cellFont))
                    .lineLimit(1)
                    .minimumScaleFactor(0.35)
                    .frame(height: 30)
                    .opacity(covered ? 1 : 0.25)
                Text(CharacterIndex.label(for: hit.codePoint))
                    .font(.system(size: 8))
                    .foregroundStyle(.secondary)
            }

            if justCopied {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(.white, .green)
                    .transition(.scale)
            }
        }
        .overlay(alignment: .topTrailing) {
            if isFavorite || hovering {
                Button {
                    model.toggleFavorite(hit)
                } label: {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                        .font(.system(size: 9))
                        .foregroundStyle(isFavorite ? .yellow : .secondary)
                }
                .buttonStyle(.plain)
                .padding(2)
            }
        }
        .frame(width: 58, height: 52)
        .contentShape(Rectangle())
        .help(helpText)
        .onTapGesture(perform: copy)
        .onHover { hovering = $0 }
    }

    private var helpText: String {
        let name = model.display(hit)
        if let entry = model.table.entry(for: hit.codePoint) {
            return "\(name)  (\(entry.category))"
        }
        return name
    }

    private func copy() {
        model.copy(hit)
        justCopied = true
        Task {
            try? await Task.sleep(nanoseconds: 700_000_000)
            withAnimation(.easeOut(duration: 0.2)) {
                justCopied = false
            }
        }
    }
}

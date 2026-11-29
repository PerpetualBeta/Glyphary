# Glyphary

Every glyph and emoji your Mac can show, in one grid. Tag the ones you use. Copy them in one click.

Glyphary draws the whole of Unicode 16.0.0 in any font you pick. The sidebar lists the 338 named blocks the standard defines, from Basic Latin to the last CJK extension. Pick a block and the grid on the right shows its full span, with the code point under each character and its Unicode name and category on hover. A second mode shows every emoji Apple Color Emoji can draw on this Mac. A third shows the characters you have tagged as favorites.

![The Unicode view — the block sidebar with Basic Latin selected, and the block's characters in the grid, code point under each one](Documentation/screenshots/unicode-view.png)

## Requirements

- macOS 14 (Sonoma) or later. Universal binary (Apple silicon and Intel).

## Installation

Download the [installer](https://github.com/PerpetualBeta/Glyphary/releases/latest/download/Glyphary.pkg), or:

1. Download `Glyphary.zip` from the [latest release](https://github.com/PerpetualBeta/Glyphary/releases/latest).
2. Unzip it and drag `Glyphary.app` to your Applications folder.
3. Open Glyphary.

Or install it with [Homebrew](https://brew.sh):

```
brew install --cask perpetualbeta/jorvik/glyphary
```

## The three views

**Unicode** is the map. The sidebar lists the 338 named blocks of Unicode 16.0.0, each with its visible count. Pick a block and the grid shows the block's full span, unassigned positions included. The code point sits under each character, and the Unicode name and category appear on hover. Blocks above the Basic Multilingual Plane work the same way: the CJK blocks, the emoji blocks and the private use areas are browsable like any other, with five-digit code points. A cell drawn faint is one the selected font does not cover. The character can still be copied; it will render in whatever font has it. Your last group is remembered when you switch away and back.

**Emoji** lists the blocks Apple Color Emoji covers, with how many of each it draws. Pick a block and the grid shows the emoji in it. The list follows the operating system: when macOS ships new emoji, they appear here without an update to Glyphary.

**Favorites** shows all your favorites first, in the order you tagged them, then the blocks that hold a favorite.

## Control characters

The control characters (U+0000 through U+001F, U+007F and U+0080 through U+009F) are hidden by default. The eye in the header shows them, and the choice is remembered. In Unicode 16.0.0 the controls sit inside the Basic Latin and Latin-1 Supplement blocks, so showing them adds cells to those blocks rather than a group of their own. The toggle does not affect search or favorites.

## Copying

Click a character and it goes to the clipboard, with a check flash on the cell and the code point and name in the status line at the bottom. There is no selection to make.

## Favourites

Hover a cell and a star appears in its top corner. Click it and the character is tagged; the star stays, in yellow. Click it again and the tag is removed. Favorites live in `~/Library/Application Support/Glyphary/favorites.json` and survive relaunches.

## Search

The search field in the top right accepts four things:

- A code point, in any of `1F600`, `u+1F600`, `0x1f600`.
- A name, or part of one: `smiling` finds WHITE SMILING FACE.
- A former name: `bell` finds U+0007. The standard names every control character `<control>`, and its former name (BELL, NULL, DELETE and the rest) is searched as an alias.
- The character itself, typed or pasted.

Search runs over the whole table and the emoji list, not just the group in front of you. While a search is active, the grid shows the matches instead of the group.

## The font picker

The menu at the top right picks the font the grid is drawn in. Glyphary is a font viewer as much as a character map: pick a monospaced face and watch the columns stay honest, or a font with heavy Greek coverage and see its letters light up while the rest dims. Coverage is computed across all of Unicode, so a font's gaps in the CJK blocks show up too.

## Updates

Updates come through [Sparkle](https://sparkle-project.org/). Glyphary checks once a day in the background. To check now, choose **Check for Updates…** from the app menu.

## Permissions

Glyphary asks for no permissions. It copies to the clipboard and stores its favorites in its own Application Support folder.

## Building from Source

The build uses the shared Jorvik release makefile. You must check it out next to this repository. The build also needs GNU Make 4 or later. The `make` that macOS supplies is version 3.81, which is too old, so install GNU Make from [Homebrew](https://brew.sh) and use it as `gmake`.

```
brew install make
git clone https://github.com/PerpetualBeta/jorvik-release.git
git clone https://github.com/PerpetualBeta/Glyphary.git
cd Glyphary
gmake build
open .build/Glyphary.app
```

To run the tests, put the Sparkle framework on the search path:

```
swift test -Xswiftc -F -Xswiftc "$PWD"
```

## Troubleshooting

Glyphary writes nothing to a log by default. To turn logging on:

```
defaults write cc.jorviksoftware.Glyphary debugLogging -bool YES
```

and back off again with:

```
defaults delete cc.jorviksoftware.Glyphary debugLogging
```

Lines go to `~/Library/Logs/Glyphary/glyphary.log`, which rotates to `glyphary.log.1` once it passes 4 MB, so a log left on cannot grow past 8 MB. The limit is a knob: `defaults write cc.jorviksoftware.Glyphary debugLogMaxBytes -int 8388608`.

## The Unicode data

Character names and general categories come from `UnicodeData.txt`, Unicode 16.0.0, shipped in the app's Resources. The block boundaries come from `Blocks.txt` of the same release. The emoji list is not a fixed file: it is read from the coverage of Apple Color Emoji on your Mac at launch.

Since Unicode 16.0.0, `UnicodeData.txt` no longer carries one line per CJK Unified Ideograph: those blocks are listed only by their first and last code points. Glyphary supplies their names the way the standard defines them, as `CJK UNIFIED IDEOGRAPH-XXXX`, for the unified ideograph blocks (U+3400–U+4DBF, U+4E00–U+9FFF, U+20000–U+2EBEF, U+30000–U+323AF).

---

Glyphary is provided by [Jorvik Software](https://jorviksoftware.cc/). If you find it useful, consider [buying me a coffee](https://jorviksoftware.cc/donate).

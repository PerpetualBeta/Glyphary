# Glyphary

Every glyph and emoji your Mac can show, in one grid. Tag the ones you use. Copy them in one click.

Glyphary draws the whole Unicode Basic Multilingual Plane, 65,536 code points across sixteen pages of 4,096, in any font you pick, with the code point under each character and its Unicode name on hover. A second view lists every emoji Apple Color Emoji can draw on this Mac. A third shows the characters you have tagged as favorites.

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

**Unicode** is the grid: sixteen pages of 4,096 code points each, covering the Basic Multilingual Plane. Every cell shows the character drawn in the font you have picked, its code point below, and its Unicode name and category on hover. A cell drawn faint is one the selected font does not cover. The character can still be copied; it will render in whatever font has it.

**Emoji** lists every code point Apple Color Emoji can draw on this Mac, in code point order. The list follows the operating system: when macOS ships new emoji, they appear here without an update to Glyphary.

**Favorites** shows the characters you have tagged, in the order you tagged them.

## Copying

Click a character and it goes to the clipboard, with a check flash on the cell and the code point and name in the status line at the bottom. There is no selection to make.

## Favourites

Hover a cell and a star appears in its top corner. Click it and the character is tagged; the star stays, in yellow. Click it again and the tag is removed. Favorites live in `~/Library/Application Support/Glyphary/favorites.json` and survive relaunches.

## Search

The search field in the top right accepts three things:

- A code point, in any of `1F600`, `u+1F600`, `0x1f600`.
- A name, or part of one: `smiling` finds WHITE SMILING FACE.
- The character itself, typed or pasted.

Search runs over the whole table and the emoji list, not just the page in front of you. While a search is active, the grid shows the matches instead of the page.

## The font picker

The menu at the top right picks the font the grid is drawn in. Glyphary is a font viewer as much as a character map: pick a monospaced face and watch the columns stay honest, or a font with heavy Greek coverage and see its letters light up while the rest dims.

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

Character names and general categories come from `UnicodeData.txt`, Unicode 16.0.0, shipped in the app's Resources. The emoji list is not a fixed file: it is read from the coverage of Apple Color Emoji on your Mac at launch.

Since Unicode 16.0.0, `UnicodeData.txt` no longer carries one line per CJK Unified Ideograph: those blocks are listed only by their first and last code points. Glyphary supplies their names the way the standard defines them, as `CJK UNIFIED IDEOGRAPH-XXXX`, for the unified ideograph blocks (U+3400–U+4DBF, U+4E00–U+9FFF, U+20000–U+2EBEF, U+30000–U+323AF). Searching by a CJK character works; searching for the generated names is a v0.2 candidate.

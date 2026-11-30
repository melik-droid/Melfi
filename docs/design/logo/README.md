# melik — logo kit

Melik means king, so the mark is a heavy lowercase m wearing a crown. The crown is tilted 15° so it stays playful rather than pompous. The m stays neutral and the crown carries the colour.

## Files

| Folder | What | Use |
|---|---|---|
| `symbol/melik-symbol-color.svg` | Ink m, cobalt crown | Light backgrounds (master) |
| `symbol/melik-symbol-dark.svg` | Light m, light-cobalt crown | Dark backgrounds |
| `symbol/melik-symbol-black.svg` / `-white.svg` | One colour | Print, stamps, embroidery, single-colour contexts |
| `symbol/melik-symbol-cobalt.svg` | All cobalt | On white when only the brand colour is allowed |
| `symbol/melik-symbol-small-*.svg` | Small-size cut: heavier crown, wider counters | 16–32 px only |
| `lockup/melik-horizontal-*.svg` | Crowned "melik" wordmark (color, dark, black, white) | Site header, CV, README |
| `icons/` | `favicon.svg`, `favicon.ico` (16/32/48), `favicon-16/32/48.png`, `apple-touch-icon.png`, `icon-192.png`, `icon-512.png`, `maskable-512.png`, `app-icon.svg` | Web and app icons |
| `png/` | 1024 px PNGs of every symbol, 1600 px lockups | Slides, docs, social |
| `board.html`, `slides/` | Presentation with mockups | Sharing the identity |

## Colour

| Role | Light theme | Dark theme |
|---|---|---|
| Background | `#FCFCFD` | `#0E0F12` |
| Surface | `#F3F4F6` | `#17181C` |
| Line | `#E4E5E9` | `#26282D` |
| Text, the m | `#16171B` | `#EDEEF1` |
| Secondary text | `#62656D` | `#9A9DA6` |
| Accent, the crown | Cobalt `#2D5BE3` | Light cobalt `#7D9BFF` |

Contrast: cobalt on the light background is 5.5:1, and white text on cobalt is 5.6:1. Light cobalt on the dark background is 7.3:1; use dark text (`#0E0F12`) on light-cobalt buttons.

Use the accent sparingly: the crown, the primary button, the selected item, links. Backgrounds, surfaces and lines stay neutral.

## Clear space and minimum size

- Clear space on every side equals one stem of the m (48 units on the 256 grid, about 19 % of the symbol's width).
- The master symbol is for 40 px and up. Use the small-size cut from 16 to 32 px.
- The horizontal lockup is for 96 px width and up. Below that, use the symbol.

## Don't

- Straighten, re-angle or move the crown, or put it on another letter.
- Swap the colours (cobalt m, ink crown) or add gradients, glows or shadows.
- Set the wordmark in a font. The letters are drawn, so use the lockup files.
- Use the master below 40 px or the small cut above 64 px.
- Place the colour version on mid-tone or busy backgrounds. Use the one-colour white or black version there.

## Notes

- Everything is outlined paths, with no live text, rasters or filters. Built on a 256 grid.
- The crown edges sit at deliberate rotated angles. The audit tool flags them as near-miss angles, which is expected for a rotated element.
- The "elik" letters were drawn by hand to match the m. If the wordmark is used large (more than 600 px wide), a final spacing pass by eye is worth doing.
- Trademark clearance has not been checked.

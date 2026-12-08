# melfi — logo kit

The mark is Mannaz, the letter for m in the old rune alphabet, whose name means "person". Two strands cross once: one goes over, the other passes under. Both turn down, so the mark stands on four legs. It is meant to read as calm, clear and disciplined.

## Files

| Folder | What | Use |
|---|---|---|
| `symbol/melfi-symbol-color.svg` | Cobalt mark | Light backgrounds (master) |
| `symbol/melfi-symbol-dark.svg` | Light cobalt, slightly lighter strokes | Dark backgrounds |
| `symbol/melfi-symbol-black.svg` / `-white.svg` | One colour | Single-colour contexts |
| `symbol/melfi-symbol-small-*.svg` | Small-size cut: heavier strokes, pixel-snapped legs | 16 to 32 px only |
| `lockup/melfi-horizontal-*.svg` | Mark and name side by side | Web header, README |
| `lockup/melfi-stacked-*.svg` | Mark above the name | Splash screens, square spaces |
| `lockup/melfi-wordmark-*.svg` | Name alone | Where the mark is already visible |
| `icons/` | `favicon.svg`, `favicon.ico` (16/32/48), PNG favicons, `apple-touch-icon.png`, `icon-192.png`, `icon-512.png`, `maskable-512.png`, `app-icon.svg` | Web and app icons |
| `android/` | Adaptive icon (foreground and monochrome vector drawables, background colour) and the status bar icon | Android launcher, including themed icons, and notifications |
| `app/` | `mark-*.svg`, `lockup-*.svg` | Phone header and web sidebar |
| `png/` | Large PNGs of the symbols and lockups | Documents, social |
| `board.html` | Presentation with mockups | Sharing the identity |
| `build.py` | Draws every file above | Changing the geometry or colours |

Lockup suffixes: `color` (cobalt mark, ink name), `dark`, `black`, `white`, `cobalt`.

## Construction

On a 256 grid: four vertical legs and two diagonals at 45°, one stroke weight of 22 units. The space between an outer and an inner leg is also 22 units. The gap where one strand passes under the other is 9 units. Tops and feet are cut flat.

## Colour

| Role | Light theme | Dark theme | RGB (light) | CMYK (light, approximate) |
|---|---|---|---|---|
| Mark | Cobalt `#2D5BE3` | `#7D9BFF` | 45 91 227 | 80 60 0 11 |
| Name | Ink `#16171B` | `#EDEEF1` | 22 23 27 | 19 15 0 89 |
| Background | `#FCFCFD` | `#0E0F12` | | |

Contrast: cobalt on the light background 5.5:1, white on cobalt 5.7:1, light cobalt on the dark background 7.3:1.

The CMYK values are a plain conversion and no Pantone match was made. Proof them before printing.

## Type

The name is set in Geist SemiBold, the app's own font, with tracking of -30 units per 1000, and converted to paths. Geist is under the SIL Open Font License (`assets/fonts/OFL.txt`). Use the lockup files and do not retype the name.

## Clear space and minimum size

- Keep two stroke widths (44 units, about a quarter of the mark's width) clear on every side.
- Use the small-size cut from 16 to 32 screen pixels and the master above that. The app header draws the master: its 28 logical pixels are 56 or more on a phone.
- Use the horizontal lockup from 96 px wide. Below that, use the symbol.

## Don't

- Close the gap at the crossing, or swap which strand is on top.
- Round the corners, change the stroke weight or tilt the mark.
- Add gradients, shadows or a second colour inside the mark.
- Put the cobalt mark on a mid-tone or busy background. Use white or black there.

## Notes

- All files are filled paths: no live text, rasters, filters or masks.
- At 16 px the gap at the crossing is no longer visible and the mark reads as an M. This is expected.
- Some other runes, such as Othala, are used by hate groups. Keep the mark as drawn and do not derive diamond-and-leg shapes from it.
- Trademark clearance has not been checked.
- `tool/gen_app_icons.sh` copies these files into the app. Run `build.py` first after a change.

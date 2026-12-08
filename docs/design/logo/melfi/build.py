#!/usr/bin/env python3
"""Rebuild the Melfi logo kit from its geometry.

Run from anywhere: python3 docs/design/logo/melfi/build.py
Needs rsvg-convert for the PNG files. The wordmark is outlined from the app's
own Geist SemiBold (SIL Open Font License), so no font tool is needed.
"""
import math
import pathlib
import struct
import subprocess

HERE = pathlib.Path(__file__).resolve().parent
FONT = HERE.parents[3] / 'assets/fonts/Geist-SemiBold.ttf'

COBALT, COBALT_DARK = '#2D5BE3', '#7D9BFF'
INK, INK_DARK = '#16171B', '#EDEEF1'
PAPER, NIGHT = '#FCFCFD', '#0E0F12'


# ---------------------------------------------------------------- symbol

def num(v):
    return f'{v:.2f}'.rstrip('0').rstrip('.')


def poly(points):
    return 'M' + 'L'.join(f'{num(x)} {num(y)}' for x, y in points) + 'Z'


def mark(w=22, gap=9, xo=50, xi=94, y1=148, top=25, base=232):
    """The Mannaz mark on a 256 grid as three filled polygons.

    One strand runs from the left inner leg up the diagonal and down the right
    stave. The other is its mirror image and passes underneath, so it is split
    where they cross.
    """
    h = w / 2
    k = h * math.sqrt(2)
    far = 256 - xo                      # centre of the right stave
    c = xi + y1                         # the upper diagonal is x + y = c
    d = (h + gap) * math.sqrt(2)

    over = [(xi - h, base), (xi - h, c - k - (xi - h)), (c - k - top, top),
            (far + h, top), (far + h, base), (far - h, base),
            (far - h, c + k - (far - h)), (xi + h, c + k - (xi + h)),
            (xi + h, base)]

    def end(offset, cut):               # meet y = x + offset with x + y = cut
        x = (cut - offset) / 2
        return (x, cut - x)

    ne, sw = c - k - 256, c + k - 256
    left = [(xo - h, base), (xo - h, top), (256 - (c - k - top), top),
            end(ne, c - d), end(sw, c - d),
            (xo + h, c + k - (far - h)), (xo + h, base)]
    right = [end(ne, c + d), (256 - (xi - h), c - k - (xi - h)),
             (256 - (xi - h), base), (256 - (xi + h), base),
             (256 - (xi + h), c + k - (xi + h)), end(sw, c + d)]
    return ''.join(poly(p) for p in (over, left, right))


MASTER = mark()
# White on dark looks heavier, so the reversed cut is a little lighter.
REVERSED = mark(w=21.4, gap=9.6)
# For 16-32 px: heavier strokes, every vertical edge on a 16-unit pixel grid.
SMALL = mark(w=32, gap=14, xo=48, xi=96, y1=160, top=32, base=224)


# ---------------------------------------------------------------- wordmark

class Font:
    def __init__(self, path):
        self.data = path.read_bytes()
        count = struct.unpack_from('>H', self.data, 4)[0]
        self.tables = {}
        for i in range(count):
            tag, _, offset, _ = struct.unpack_from('>4sIII', self.data, 12 + 16 * i)
            self.tables[tag.decode()] = offset
        self.long_loca = struct.unpack_from('>h', self.data, self.tables['head'] + 50)[0]
        self.metrics = struct.unpack_from('>H', self.data, self.tables['hhea'] + 34)[0]

    def glyph_id(self, char):
        base = self.tables['cmap']
        for i in range(struct.unpack_from('>H', self.data, base + 2)[0]):
            offset = base + struct.unpack_from('>I', self.data, base + 8 + 8 * i)[0]
            if struct.unpack_from('>H', self.data, offset)[0] != 4:
                continue
            n = struct.unpack_from('>H', self.data, offset + 6)[0] // 2
            ends = offset + 14
            starts = ends + 2 * n + 2
            deltas = starts + 2 * n
            ranges = deltas + 2 * n
            code = ord(char)
            for s in range(n):
                end = struct.unpack_from('>H', self.data, ends + 2 * s)[0]
                start = struct.unpack_from('>H', self.data, starts + 2 * s)[0]
                if not start <= code <= end:
                    continue
                delta = struct.unpack_from('>h', self.data, deltas + 2 * s)[0]
                ro = struct.unpack_from('>H', self.data, ranges + 2 * s)[0]
                if ro == 0:
                    return (code + delta) % 65536
                at = ranges + 2 * s + ro + 2 * (code - start)
                return (struct.unpack_from('>H', self.data, at)[0] + delta) % 65536
        raise KeyError(char)

    def advance(self, gid):
        at = self.tables['hmtx'] + 4 * min(gid, self.metrics - 1)
        return struct.unpack_from('>H', self.data, at)[0]

    def contours(self, gid):
        """Contours as lists of (x, y, on_curve) in font units."""
        loca = self.tables['loca']
        if self.long_loca:
            start, end = struct.unpack_from('>II', self.data, loca + 4 * gid)
        else:
            start, end = (2 * v for v in struct.unpack_from('>HH', self.data, loca + 2 * gid))
        if start == end:
            return []
        at = self.tables['glyf'] + start
        count = struct.unpack_from('>h', self.data, at)[0]
        at += 10
        if count < 0:
            return self._composite(at)
        ends = struct.unpack_from(f'>{count}H', self.data, at)
        at += 2 * count
        at += 2 + struct.unpack_from('>H', self.data, at)[0]
        flags = []
        while len(flags) <= ends[-1]:
            flag = self.data[at]
            at += 1
            flags.append(flag)
            if flag & 8:
                flags += [flag] * self.data[at]
                at += 1
        axes = []
        for short, same in ((2, 16), (4, 32)):
            value, values = 0, []
            for flag in flags:
                if flag & short:
                    value += self.data[at] if flag & same else -self.data[at]
                    at += 1
                elif not flag & same:
                    value += struct.unpack_from('>h', self.data, at)[0]
                    at += 2
                values.append(value)
            axes.append(values)
        points = [(x, y, f & 1) for x, y, f in zip(axes[0], axes[1], flags)]
        first, result = 0, []
        for end in ends:
            result.append(points[first:end + 1])
            first = end + 1
        return result

    def _composite(self, at):
        result = []
        while True:
            flags, gid = struct.unpack_from('>HH', self.data, at)
            at += 4
            if flags & 1:
                dx, dy = struct.unpack_from('>hh', self.data, at)
                at += 4
            else:
                dx, dy = struct.unpack_from('>bb', self.data, at)
                at += 2
            if not flags & 2 or flags & (8 | 64 | 128):
                raise ValueError('transformed components are not supported')
            result += [[(x + dx, y + dy, on) for x, y, on in c] for c in self.contours(gid)]
            if not flags & 32:
                return result


def contour_path(points, ox, oy, s):
    """One TrueType contour as SVG path data, flipped to y-down."""
    def at(p):
        return f'{num(ox + p[0] * s)} {num(oy - p[1] * s)}'

    def mid(a, b):
        return ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 1)

    if not points[0][2]:
        points = [mid(points[-1], points[0])] + points
    out, control = 'M' + at(points[0]), None
    for p in points[1:] + [points[0]]:
        if p[2]:
            out += f'Q{at(control)} {at(p)}' if control else f'L{at(p)}'
            control = None
        else:
            if control:
                out += f'Q{at(control)} {at(mid(control, p))}'
            control = p
    return out + 'Z'


class Word:
    def __init__(self, text='melfi', tracking=-30):
        font = Font(FONT)
        pen, self.glyphs = 0, []
        for char in text:
            gid = font.glyph_id(char)
            self.glyphs.append((pen, font.contours(gid)))
            pen += font.advance(gid) + tracking
        xs = [pen_x + x for pen_x, cs in self.glyphs for c in cs for x, _, _ in c]
        ys = [y for _, cs in self.glyphs for c in cs for _, y, _ in c]
        self.left, self.right = min(xs), max(xs)
        self.ascent, self.descent = max(ys), -min(ys)

    def path(self, x, baseline, s):
        """Path data with the ink starting at x."""
        return ''.join(contour_path(c, x + (pen - self.left) * s, baseline, s)
                       for pen, cs in self.glyphs for c in cs)

    def width(self, s):
        return (self.right - self.left) * s


# ---------------------------------------------------------------- files

def svg(viewbox, body, title='Melfi'):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{viewbox}">'
            f'<title>{title}</title>{body}</svg>\n')


def path(d, fill):
    return f'<path fill="{fill}" d="{d}"/>'


def write(name, text):
    target = HERE / name
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text)
    return target


def png(source, name, width=None, height=None):
    target = HERE / name
    target.parent.mkdir(parents=True, exist_ok=True)
    size = []
    if width:
        size += ['-w', str(width)]
    if height:
        size += ['-h', str(height)]
    subprocess.run(['rsvg-convert', *size, str(source), '-o', str(target)], check=True)
    return target


def ico(entries, name):
    """An .ico that holds PNG images."""
    blobs = [(size, p.read_bytes()) for size, p in entries]
    offset = 6 + 16 * len(blobs)
    head, body = struct.pack('<HHH', 0, 1, len(blobs)), b''
    for size, blob in blobs:
        head += struct.pack('<BBBBHHII', size, size, 0, 0, 1, 32, len(blob), offset)
        offset += len(blob)
        body += blob
    (HERE / name).write_bytes(head + body)


def tile(size, d, fraction, radius, bg=COBALT, fg='#FFFFFF', bbox_height=207, cy=128.5):
    """A square icon with the mark centred, its height `fraction` of the tile."""
    s = size * fraction / bbox_height
    move = f'translate({num(size / 2 - 128 * s)} {num(size / 2 - cy * s)}) scale({s:.5f})'
    return svg(f'0 0 {size} {size}',
               f'<rect width="{size}" height="{size}" rx="{num(size * radius)}" fill="{bg}"/>'
               f'<g transform="{move}">{path(d, fg)}</g>')


def symbols():
    versions = {
        'color': (MASTER, COBALT),
        'dark': (REVERSED, COBALT_DARK),
        'black': (MASTER, '#000000'),
        'white': (REVERSED, '#FFFFFF'),
        'small-color': (SMALL, COBALT),
        'small-dark': (SMALL, COBALT_DARK),
    }
    for name, (d, fill) in versions.items():
        source = write(f'symbol/melfi-symbol-{name}.svg', svg('0 0 256 256', path(d, fill)))
        if not name.startswith('small'):
            png(source, f'png/melfi-symbol-{name}.png', width=1024)


def horizontal(word):
    """Scale, start and baseline of the name beside the mark.

    The symbol is 1.36 times the ascender and centred on it.
    """
    s = 207 / 1.36 / word.ascent
    return s, 217 + 62, 128.5 + word.ascent * s / 2


def lockups():
    word = Word()
    versions = {
        'color': (MASTER, COBALT, INK),
        'dark': (REVERSED, COBALT_DARK, INK_DARK),
        'black': (MASTER, '#000000', '#000000'),
        'white': (REVERSED, '#FFFFFF', '#FFFFFF'),
        'cobalt': (MASTER, COBALT, COBALT),
    }
    s, start, baseline = horizontal(word)
    h_box = f'14 0 {num(start + word.width(s) + 25 - 14)} 256'
    # Stacked: the word is 1.45 times as wide as the symbol.
    t = 178 * 1.45 / word.width(1)
    t_width = word.width(t) + 50
    t_base = 232 + 46 + word.ascent * t
    t_box = f'{num(128 - t_width / 2)} 0 {num(t_width)} {num(t_base + word.descent * t + 25)}'
    # Wordmark alone, on the horizontal baseline.
    w_box = (f'0 {num(baseline - word.ascent * s - 16)} {num(word.width(s) + 32)} '
             f'{num((word.ascent + word.descent) * s + 32)}')

    for name, (d, mark_fill, word_fill) in versions.items():
        h = write(f'lockup/melfi-horizontal-{name}.svg',
                  svg(h_box, path(d, mark_fill) + path(word.path(start, baseline, s), word_fill)))
        v = write(f'lockup/melfi-stacked-{name}.svg',
                  svg(t_box, path(d, mark_fill)
                      + path(word.path(128 - word.width(t) / 2, t_base, t), word_fill)))
        write(f'lockup/melfi-wordmark-{name}.svg',
              svg(w_box, path(word.path(16, baseline, s), word_fill)))
        png(h, f'png/melfi-horizontal-{name}.png', width=1600)
        png(v, f'png/melfi-stacked-{name}.png', width=1024)


def icons():
    app = write('icons/app-icon.svg', tile(1024, REVERSED, 0.60, 0.225))
    square = write('icons/app-icon-square.svg', tile(1024, REVERSED, 0.60, 0))
    maskable = write('icons/maskable.svg', tile(1024, REVERSED, 0.56, 0))
    small = write('icons/favicon.svg', tile(256, SMALL, 0.75, 0.19, bbox_height=192, cy=128))
    png(app, 'icons/icon-192.png', width=192)
    png(app, 'icons/icon-512.png', width=512)
    png(square, 'icons/apple-touch-icon.png', width=180)
    png(maskable, 'icons/maskable-512.png', width=512)
    ico([(n, png(small, f'icons/favicon-{n}.png', width=n)) for n in (16, 32, 48)],
        'icons/favicon.ico')


def android():
    """Adaptive icon: a 108 dp canvas whose mark stays inside the safe circle."""
    s = 64 / math.hypot(178, 207)

    def vector(colour):
        return ('<?xml version="1.0" encoding="utf-8"?>\n'
                '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
                '    android:width="108dp" android:height="108dp"\n'
                '    android:viewportWidth="108" android:viewportHeight="108">\n'
                f'    <group android:scaleX="{s:.5f}" android:scaleY="{s:.5f}"\n'
                f'        android:translateX="{54 - 128 * s:.3f}" '
                f'android:translateY="{54 - 128.5 * s:.3f}">\n'
                f'        <path android:fillColor="{colour}"\n'
                f'            android:pathData="{REVERSED}"/>\n'
                '    </group>\n'
                '</vector>\n')

    write('android/drawable/ic_launcher_foreground.xml', vector('#FFFFFF'))
    write('android/drawable/ic_launcher_monochrome.xml', vector('#FF000000'))
    write('android/mipmap-anydpi-v26/ic_launcher.xml',
          '<?xml version="1.0" encoding="utf-8"?>\n'
          '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
          '    <background android:drawable="@color/ic_launcher_background"/>\n'
          '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
          '    <monochrome android:drawable="@drawable/ic_launcher_monochrome"/>\n'
          '</adaptive-icon>\n')
    # The status bar icon is the small cut in white.
    write('android/drawable/ic_stat_melfi.xml',
          '<?xml version="1.0" encoding="utf-8"?>\n'
          '<!-- The small cut of the Melfi mark, for the status bar. -->\n'
          '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
          '    android:width="24dp" android:height="24dp"\n'
          '    android:viewportWidth="256" android:viewportHeight="256">\n'
          '    <path android:fillColor="#FFFFFFFF"\n'
          f'        android:pathData="{SMALL}"/>\n'
          '</vector>\n')
    write('android/values/ic_launcher_background.xml',
          '<?xml version="1.0" encoding="utf-8"?>\n'
          '<resources>\n'
          f'    <color name="ic_launcher_background">{COBALT}</color>\n'
          '</resources>\n')


def app_header():
    """Sources of the PNG files the app headers load.

    The phone header shows the mark alone, with a little air around it. The web
    sidebar shows the horizontal lockup, cropped to the mark's height.
    """
    word = Word()
    scale, start, baseline = horizontal(word)
    width = start + word.width(scale) - 39
    for name, d, mark_fill, word_fill in (('light', MASTER, COBALT, INK),
                                          ('dark', REVERSED, COBALT_DARK, INK_DARK)):
        write(f'app/mark-{name}.svg', svg('7.5 8 241 241', path(d, mark_fill)))
        write(f'app/lockup-{name}.svg',
              svg(f'39 25 {num(width)} 207',
                  path(d, mark_fill) + path(word.path(start, baseline, scale), word_fill)))


if __name__ == '__main__':
    symbols()
    lockups()
    icons()
    android()
    app_header()
    print('kit written to', HERE)

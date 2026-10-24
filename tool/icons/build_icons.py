"""Builds the app's own icon font, assets/fonts/AwfIcons.ttf: palm pictures
for the five tree grades and some tree issue types (PALM_ICONS_PLAN.md),
and the owner's drawn icons from tool/icons/svg (ICONS_UPDATE_PLAN.md).

The palms are drawn here from simple shapes (tapered fronds, leaflets, a
trunk, ground); the SVGs are read as they are. Each icon is merged into one
outline and written as a glyph in the Private Use Area.
lib/app/theme/awf_icons.dart lists the code points.

  python3 -m venv /tmp/iconvenv
  /tmp/iconvenv/bin/pip install fonttools skia-pathops
  /tmp/iconvenv/bin/python tool/icons/build_icons.py [preview.html]

With a path it also writes an HTML preview of every icon as a white
picture on its coloured circle, at the sizes the app uses.
"""
import math
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.misc.transform import Transform
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.svgLib.path import parse_path
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.svgPathPen import SVGPathPen

ROOT = Path(__file__).resolve().parents[2]
FONT = ROOT / 'assets/fonts/AwfIcons.ttf'
SIZE = 96.0  # drawing grid, y down
UPEM = 1000

# --- geometry -------------------------------------------------------------


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def quad(p0, p1, p2, n=24):
    out = []
    for i in range(n + 1):
        t = i / n
        a, b = lerp(p0, p1, t), lerp(p1, p2, t)
        out.append(lerp(a, b, t))
    return out


def cubic(p0, p1, p2, p3, n=28):
    out = []
    for i in range(n + 1):
        t = i / n
        a, b, c = lerp(p0, p1, t), lerp(p1, p2, t), lerp(p2, p3, t)
        d, e = lerp(a, b, t), lerp(b, c, t)
        out.append(lerp(d, e, t))
    return out


def unit(v):
    length = math.hypot(*v) or 1.0
    return (v[0] / length, v[1] / length)


def tangents(points):
    out = []
    for i in range(len(points)):
        a = points[max(i - 1, 0)]
        b = points[min(i + 1, len(points) - 1)]
        out.append(unit((b[0] - a[0], b[1] - a[1])))
    return out


def ribbon(points, widths):
    """A filled band along [points], [widths] wide at each point."""
    tans = tangents(points)
    left, right = [], []
    for p, t, w in zip(points, tans, widths):
        n = (-t[1], t[0])
        left.append((p[0] + n[0] * w / 2, p[1] + n[1] * w / 2))
        right.append((p[0] - n[0] * w / 2, p[1] - n[1] * w / 2))
    return left + right[::-1]


def taper(points, start, end, shape=1.0):
    n = len(points) - 1
    return ribbon(points, [start + (end - start) * (i / n) ** shape
                           for i in range(n + 1)])


def leaf(p0, p1, width, bend=0.0, n=16):
    """A pointed leaf from p0 to p1, widest a third of the way."""
    mid = lerp(p0, p1, 0.5)
    d = unit((p1[0] - p0[0], p1[1] - p0[1]))
    ctrl = (mid[0] - d[1] * bend, mid[1] + d[0] * bend)
    pts = quad(p0, ctrl, p1, n)
    widths = [width * math.sin(math.pi * min(1.0, (i / n) ** 0.75)) + 0.3
              for i in range(n + 1)]
    return ribbon(pts, widths)


def ellipse(cx, cy, rx, ry, n=48):
    return [(cx + rx * math.cos(2 * math.pi * i / n),
             cy + ry * math.sin(2 * math.pi * i / n)) for i in range(n)]


def circle(cx, cy, r, n=40):
    return ellipse(cx, cy, r, r, n)


def rotate(v, degrees):
    a = math.radians(degrees)
    return (v[0] * math.cos(a) - v[1] * math.sin(a),
            v[0] * math.sin(a) + v[1] * math.cos(a))


def polar(origin, degrees, length):
    """[degrees] counter-clockwise from east, on the y-down grid."""
    a = math.radians(degrees)
    return (origin[0] + math.cos(a) * length, origin[1] - math.sin(a) * length)


# --- palm parts -----------------------------------------------------------


def frond(crown, angle, length, droop, leaflets=10, leaflet=10.0,
          rachis=4.2, spread=42, leaflet_width=3.0):
    """A feather frond arching out of [crown] at [angle] degrees, its tip
    dropped by [droop]; leaflets on both sides, longest mid-frond."""
    tip = polar(crown, angle, length)
    tip = (tip[0], tip[1] + droop)
    c1 = polar(crown, angle, length * 0.45)
    c2 = polar(crown, angle, length * 0.85)
    c2 = (c2[0], c2[1] + droop * 0.25)
    pts = cubic(crown, c1, c2, tip, 32)
    shapes = [taper(pts, rachis, 0.8)]
    tans = tangents(pts)
    for k in range(leaflets):
        t = 0.14 + 0.82 * k / max(leaflets - 1, 1)
        i = round(t * (len(pts) - 1))
        p, d = pts[i], tans[i]
        size = leaflet * (0.55 + 0.6 * math.sin(math.pi * min(t * 1.15, 1.0)))
        if t > 0.8:
            size *= 1 - (t - 0.8) * 2.2
        for side in (1, -1):
            v = rotate(d, side * spread)
            end = (p[0] + v[0] * size, p[1] + v[1] * size)
            shapes.append(leaf(p, end, leaflet_width))
    return shapes


def trunk(base, top, width_base, width_top, bend=0.0, notches=0):
    mid = lerp(base, top, 0.5)
    ctrl = (mid[0] + bend, mid[1])
    pts = quad(base, ctrl, top, 20)
    body = taper(pts, width_base, width_top)
    cuts = []
    if notches:
        tans = tangents(pts)
        for k in range(notches):
            t = (k + 0.7) / (notches + 0.6)
            i = round(t * (len(pts) - 1))
            p, d = pts[i], tans[i]
            w = width_base + (width_top - width_base) * t
            for side in (1, -1):
                n = (-d[1] * side, d[0] * side)
                edge = (p[0] + n[0] * w / 2, p[1] + n[1] * w / 2)
                inner = (p[0] + n[0] * (w / 2 - 1.6), p[1] + n[1] * (w / 2 - 1.6))
                cuts.append([
                    (edge[0] + d[0] * 1.3 + n[0], edge[1] + d[1] * 1.3 + n[1]),
                    inner,
                    (edge[0] - d[0] * 1.3 + n[0], edge[1] - d[1] * 1.3 + n[1]),
                ])
    return [body], cuts


def mound(cx, y, half, height=5.0):
    top = [(cx - half + 2 * half * i / 24,
            y - height * math.sin(math.pi * i / 24)) for i in range(25)]
    return top + [(cx + half, y + 2.2), (cx - half, y + 2.2)]


def palm(cx=48, ground=88, height=50, trunk_base=10.0, trunk_top=6.6,
         bend=0.0, fronds=(), spear=True, notches=4, ground_half=20):
    crown = (cx + bend * 0.6, ground - height)
    shapes, cuts = trunk((cx, ground), crown, trunk_base, trunk_top, bend,
                         notches)
    for spec in fronds:
        shapes += frond(crown, **spec)
    if spear:
        shapes.append(leaf((crown[0], crown[1] + 2),
                           (crown[0] + 0.5, crown[1] - 20), 5.0))
    shapes.append(mound(cx, ground, ground_half))
    return shapes, cuts, crown


def fan(angles, length, droop, **kw):
    return [dict(angle=a, length=length(a) if callable(length) else length,
                 droop=droop(a) if callable(droop) else droop, **kw)
            for a in angles]


# --- glyphs ---------------------------------------------------------------


def g_excellent():
    # The fullest crown: more and longer fronds, the top ones rising.
    fronds = fan([-6, 16, 38, 62, 118, 142, 164, 186], 47,
                 lambda a: 28 if a < 5 or a > 175 else 16 if a < 25 or a > 155
                 else 5 if a < 50 or a > 130 else 0, leaflets=10, leaflet=10)
    fronds += fan([80, 100], 34, 0, leaflets=8, leaflet=8)
    shapes, cuts, _ = palm(height=52, fronds=fronds, trunk_base=11,
                           trunk_top=7.4, ground_half=22)
    return shapes, cuts


def g_good():
    fronds = fan([4, 30, 60, 120, 150, 176], 43,
                 lambda a: 22 if a < 15 or a > 165 else 9 if a < 40 or a > 140
                 else 1, leaflets=10, leaflet=10)
    shapes, cuts, _ = palm(height=52, fronds=fronds)
    return shapes, cuts


def g_average():
    fronds = fan([10, 48, 132, 170], 40,
                 lambda a: 20 if a < 25 or a > 155 else 6, leaflets=9,
                 leaflet=9)
    shapes, cuts, _ = palm(height=52, fronds=fronds, trunk_base=9,
                           trunk_top=6)
    return shapes, cuts


def g_weak():
    fronds = fan([22, 62, 118, 158], 34,
                 lambda a: 18 if a < 40 or a > 140 else 9, leaflets=7,
                 leaflet=7, rachis=3.4, leaflet_width=2.6, spread=36)
    shapes, cuts, _ = palm(height=54, fronds=fronds, trunk_base=7,
                           trunk_top=4.8, spear=False, notches=3,
                           ground_half=17)
    return shapes, cuts


def g_very_weak():
    # A trunk bent over like an arch, its few fronds hanging limp.
    crown = (64, 30)
    shapes, cuts = trunk((26, 88), crown, 8.5, 5.6, bend=-20, notches=3)
    for spec in (
        dict(angle=0, length=28, droop=34),
        dict(angle=-45, length=22, droop=26),
        dict(angle=165, length=24, droop=30),
        dict(angle=105, length=14, droop=16),
    ):
        shapes += frond(crown, rachis=3.6, leaflet_width=2.8, spread=30,
                        leaflets=7, leaflet=8, **spec)
    shapes.append(mound(26, 88, 16))
    return shapes, cuts


def place(drawing, scale, dx, dy):
    """[drawing] scaled about the grid's top-left corner, then moved."""
    shapes, cuts = drawing[0], drawing[1]

    def move(poly):
        return [(x * scale + dx, y * scale + dy) for x, y in poly]

    return [move(p) for p in shapes], [move(c) for c in cuts]


# The issue icons reuse the grade palms, smaller, to leave room.
def palm_at(drawing, scale, cx, ground, mound=True):
    shapes, cuts = drawing()
    if not mound:
        shapes = shapes[:-1]
    return place((shapes, cuts), scale, cx - 48 * scale, ground - 88 * scale)


# --- the owner's drawn icons (ICONS_UPDATE_PLAN.md) -----------------------
# 64 x 64 badge SVGs from the owner's icons guide, in tool/icons/svg. Only
# the white picture becomes the glyph: the app draws the coloured circle
# itself. Shapes in the badge colour (the gap around a slash, a weevil's
# ridges) are cut out, so the circle shows through them as in the SVG.

SVG_DIR = Path(__file__).resolve().parent / 'svg'
SVG_NS = '{http://www.w3.org/2000/svg}'
# The app draws this font at 0.68 of a badge: one 64-unit SVG badge spans
# SIZE / 0.68 grid units around the grid's centre.
SVG_SCALE = SIZE / 0.68 / 64


def svg_transform(text):
    t = Transform()
    for name, args in re.findall(r'(\w+)\(([^)]*)\)', text or ''):
        v = [float(n) for n in re.split(r'[\s,]+', args.strip())]
        if name == 'translate':
            t = t.translate(v[0], v[1] if len(v) > 1 else 0)
        elif name == 'scale':
            t = t.scale(v[0], v[1] if len(v) > 1 else v[0])
        elif name == 'rotate':
            cx, cy = (v[1], v[2]) if len(v) == 3 else (0, 0)
            t = t.translate(cx, cy).rotate(math.radians(v[0])).translate(-cx, -cy)
        else:
            raise ValueError(f'unsupported transform {name}')
    return t


def svg_shape(element):
    """The element's geometry as a pathops path in its own units."""
    path = pathops.Path()
    pen = path.getPen()
    tag = element.tag.replace(SVG_NS, '')
    num = lambda key, default=0.0: float(element.get(key, default))
    if tag == 'path':
        parse_path(element.get('d'), pen)
    elif tag in ('circle', 'ellipse'):
        rx = num('r') if tag == 'circle' else num('rx')
        ry = num('r') if tag == 'circle' else num('ry')
        poly = ellipse(num('cx'), num('cy'), rx, ry, n=64)
        pen.moveTo(poly[0])
        for point in poly[1:]:
            pen.lineTo(point)
        pen.closePath()
    elif tag == 'rect':
        x, y, w, h = num('x'), num('y'), num('width'), num('height')
        r = min(num('rx'), w / 2, h / 2)
        poly = []
        for cx, cy, start in ((x + w - r, y + r, -90), (x + w - r, y + h - r, 0),
                              (x + r, y + h - r, 90), (x + r, y + r, 180)):
            for step in range(9):
                angle = math.radians(start + step * 10)
                poly.append((cx + r * math.cos(angle), cy + r * math.sin(angle)))
        pen.moveTo(poly[0])
        for point in poly[1:]:
            pen.lineTo(point)
        pen.closePath()
    else:
        raise ValueError(f'unsupported element {tag}')
    return path


def svg_icon(name, widths=None):
    """The drawing of tool/icons/svg/[name].svg. [widths] maps stroke
    widths to thicker ones, for lines too thin at chip size."""
    root = ET.parse(SVG_DIR / f'{name}.svg').getroot()
    result = pathops.Path()

    def is_white(colour):
        return colour is not None and colour.lower() in ('#fff', '#ffffff', 'white')

    def visit(element, style, transform):
        tag = element.tag.replace(SVG_NS, '')
        if tag in ('title', 'desc'):
            return
        style = dict(style)
        for key in ('fill', 'stroke', 'stroke-width', 'stroke-linecap',
                    'stroke-linejoin'):
            if element.get(key) is not None:
                style[key] = element.get(key)
        transform = transform.transform(svg_transform(element.get('transform')))
        if tag in ('svg', 'g'):
            for child in element:
                visit(child, style, transform)
            return
        # The badge's own circle is the app's, not the glyph's.
        if tag == 'circle' and float(element.get('r', 0)) >= 31:
            return
        nonlocal result
        shape = svg_shape(element)
        parts = []
        if style.get('fill', '#000') != 'none':
            parts.append((shape, style.get('fill')))
        if style.get('stroke') not in (None, 'none'):
            width = float(style.get('stroke-width', 1))
            width = (widths or {}).get(width, width)
            stroked = pathops.Path()
            shape.draw(stroked.getPen())
            stroked.stroke(
                width,
                pathops.LineCap.ROUND_CAP
                if style.get('stroke-linecap') == 'round'
                else pathops.LineCap.BUTT_CAP,
                pathops.LineJoin.ROUND_JOIN
                if style.get('stroke-linejoin') == 'round'
                else pathops.LineJoin.MITER_JOIN,
                4,
            )
            # Round caps come back as conics, which glyphs can't hold.
            stroked.convertConicsToQuads()
            parts.append((stroked, style.get('stroke')))
        for part, colour in parts:
            placed = pathops.Path()
            part.draw(TransformPen(placed.getPen(), transform))
            result = pathops.op(
                result,
                placed,
                pathops.PathOp.UNION if is_white(colour)
                else pathops.PathOp.DIFFERENCE,
            )

    visit(root, {}, Transform())
    # SVG units (badge centre 32, 32) to the grid (centre 48, 48).
    grid = pathops.Path()
    to_grid = Transform().translate(48, 48).scale(SVG_SCALE).translate(-32, -32)
    result.draw(TransformPen(grid.getPen(), to_grid))
    return grid


def arrow_down(cx, top, length, width=4.4, head=11):
    shaft = [(cx - width / 2, top), (cx + width / 2, top),
             (cx + width / 2, top + length - head * 0.7),
             (cx - width / 2, top + length - head * 0.7)]
    tip = [(cx - head / 2 - 1, top + length - head),
           (cx + head / 2 + 1, top + length - head), (cx, top + length)]
    return [shaft, tip]


def g_dwarf():
    # A short, squat palm under the usual height (dashed), arrow down.
    fronds = fan([2, 30, 62, 118, 150, 178], 30,
                 lambda a: 16 if a < 15 or a > 165 else 6 if a < 40 or a > 140
                 else 1, leaflets=8, leaflet=8)
    shapes, cuts, _ = palm(cx=38, ground=88, height=22, fronds=fronds,
                           trunk_base=12, trunk_top=10, ground_half=20,
                           notches=1, spear=False)
    for y in (8, 20, 32):
        shapes.append([(76, y), (83, y), (83, y + 7), (76, y + 7)])
    return shapes + arrow_down(79.5, 46, 30, width=5.4, head=14), cuts


def g_yellow():
    # Fronds wilting down all round, and leaflets falling.
    fronds = fan([5, 30, 70, 110, 150, 175], 38,
                 lambda a: 34 if a < 20 or a > 160 else 26 if a < 45 or a > 135
                 else 14, leaflets=9, leaflet=8)
    shapes, cuts, _ = palm(height=50, fronds=fronds)
    shapes.append(leaf((80, 62), (86, 72), 3.8, 1.5))
    shapes.append(leaf((12, 66), (18, 76), 3.8, -1.5))
    return shapes, cuts


def g_other():
    shapes, cuts = palm_at(g_good, 0.74, 34, 88)
    hook = [polar((70, 28), a, 10.5) for a in range(200, -91, -10)]
    hook += [(70, 46), (70, 53)]
    shapes.append(ribbon(hook, [6.4] * len(hook)))
    shapes.append(circle(70, 64, 4.2))
    return shapes, cuts


GLYPHS = [
    # name, code point, drawing, colour for the preview
    ('grade_very_weak', 0xE001, g_very_weak, '#8E3B2E'),
    ('grade_weak', 0xE002, g_weak, '#D9822B'),
    ('grade_average', 0xE003, g_average, '#B8963A'),
    ('grade_good', 0xE004, g_good, '#6FA83A'),
    ('grade_excellent', 0xE005, g_excellent, '#1B5E20'),
    # The owner's icons guide (ICONS_UPDATE_PLAN.md).
    ('issue_dry', 0xE010, lambda: svg_icon('water-drop-slash'), '#2F6E99'),
    ('issue_flood', 0xE011, lambda: svg_icon('too-much-water'), '#1A7FA6'),
    ('issue_dripper', 0xE012, lambda: svg_icon('dripper-problem'), '#1F7A74'),
    # Antennae and legs a little thicker, to stay visible at chip size.
    ('issue_weevil', 0xE015,
     lambda: svg_icon('palm-weevil', widths={1.9: 2.4, 2.4: 2.8}), '#5A2318'),
    ('issue_dwarf', 0xE016, g_dwarf, '#7A5235'),
    ('issue_yellow', 0xE017, g_yellow, '#8E7A22'),
    ('issue_other', 0xE018, g_other, '#6B6B66'),
    ('tree_inspection', 0xE020, lambda: svg_icon('tree-inspection'),
     '#285C36'),
    ('dripper', 0xE021, lambda: svg_icon('dripper-maintenance'), '#1F7A74'),
]

# --- outlines -------------------------------------------------------------


def to_path(polygons):
    path = pathops.Path()
    pen = path.getPen()
    for poly in polygons:
        pen.moveTo(poly[0])
        for p in poly[1:]:
            pen.lineTo(p)
        pen.closePath()
    return path


def outline(drawing):
    result = drawing()
    if isinstance(result, pathops.Path):  # an SVG icon, already one outline
        result.simplify()
        return result
    shapes, cuts = result[0], result[1]
    extra = result[2] if len(result) > 2 else None
    filled = pathops.Path()
    pathops.union([to_path([s]) for s in shapes], filled.getPen())
    if cuts:
        holes = pathops.Path()
        pathops.union([to_path([c]) for c in cuts], holes.getPen())
        filled = pathops.op(filled, holes, pathops.PathOp.DIFFERENCE)
    if extra:
        if isinstance(extra, tuple):  # a second drawing with its own cuts
            more = pathops.Path()
            pathops.union([to_path([s]) for s in extra[0]], more.getPen())
            if extra[1]:
                holes = pathops.Path()
                pathops.union([to_path([c]) for c in extra[1]], holes.getPen())
                more = pathops.op(more, holes, pathops.PathOp.DIFFERENCE)
        else:
            more = pathops.Path()
            pathops.union([to_path([s]) for s in extra], more.getPen())
        filled = pathops.op(filled, more, pathops.PathOp.UNION)
    filled.simplify()
    return filled


def build(preview=None):
    names = ['.notdef'] + [name for name, *_ in GLYPHS]
    fb = FontBuilder(UPEM, isTTF=True)
    fb.setupGlyphOrder(names)
    fb.setupCharacterMap({code: name for name, code, *_ in GLYPHS})
    scale = UPEM / SIZE
    glyphs, metrics, svgs = {}, {}, {}
    empty = TTGlyphPen(None)
    glyphs['.notdef'] = empty.glyph()
    metrics['.notdef'] = (UPEM, 0)
    for name, code, drawing, colour in GLYPHS:
        path = outline(drawing)
        pen = TTGlyphPen(None)
        # Grid y runs down; font y runs up with the baseline at the bottom.
        # TrueType holds quadratic curves only; the SVGs have cubics.
        path.draw(TransformPen(Cu2QuPen(pen, max_err=1.0),
                               (scale, 0, 0, -scale, 0, UPEM)))
        glyphs[name] = pen.glyph()
        metrics[name] = (UPEM, 0)
        svg = SVGPathPen(None)
        path.draw(svg)
        svgs[name] = (svg.getCommands(), colour, code)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=UPEM, descent=0)
    fb.setupNameTable({'familyName': 'AwfIcons', 'styleName': 'Regular'})
    fb.setupOS2(sTypoAscender=UPEM, sTypoDescender=0, sTypoLineGap=0,
                usWinAscent=UPEM, usWinDescent=0)
    fb.setupPost()
    fb.font.save(FONT)
    print(f'wrote {FONT.relative_to(ROOT)} ({len(GLYPHS)} icons)')
    if preview:
        write_preview(Path(preview), svgs)


def write_preview(path, svgs):
    cells = []
    for name, (d, colour, code) in svgs.items():
        icons = ''.join(
            f'<div class="b" style="width:{s}px;height:{s}px;background:{colour}">'
            f'<svg viewBox="0 0 96 96" overflow="visible" width="{s * 0.68:.0f}" '
            f'height="{s * 0.68:.0f}"><path fill="#fff" d="{d}"/></svg></div>'
            for s in (180, 64, 36))
        cells.append(f'<div class="c"><div class="r">{icons}</div>'
                     f'<div class="n">{name}<br>U+{code:04X}</div></div>')
    path.write_text(
        '<!doctype html><meta charset="utf-8"><style>'
        'body{margin:0;padding:16px;background:#FBF8F1;font:13px sans-serif;'
        'color:#1F3D2B;display:grid;grid-template-columns:repeat(4,1fr);gap:14px}'
        '.r{display:flex;align-items:end;gap:8px}.b{border-radius:50%;display:'
        'flex;align-items:center;justify-content:center}.n{margin-top:6px}'
        '</style>' + ''.join(cells))
    print(f'wrote {path}')


if __name__ == '__main__':
    build(sys.argv[1] if len(sys.argv) > 1 else None)

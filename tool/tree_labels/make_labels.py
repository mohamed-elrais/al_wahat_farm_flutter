#!/usr/bin/env python3
"""Print files for the tree QR labels.

Each label holds a QR link https://al-wahat-farm.pages.dev/t/<token>: the
in-app scanner reads the token from it, and a phone camera opens the app
through tool/hosting/_redirects. Under the code the label shows the tree
(A-284) and its row, so a worker can still tell trees apart if a label will
not scan.

Steps:
  1. Export the rows (from the Al-Wahat-Farm-supabase checkout):
       npx supabase db query --linked -f <this dir>/labels.sql > labels.json
  2. Make the files:
       python3 make_labels.py labels.json --out <dir>
     Needs: pip install reportlab segno
  3. <dir> then holds
       tree_labels.pdf     for the print shop: one label per page at its
                           final size plus bleed (trim box set)
       tree_labels_a4.pdf  the same labels on A4 sheets with cut marks, for
                           a test print in the office
       tree_labels.csv     the list in printing order, to check off while
                           putting labels up

--by-section puts each section's three files in its own folder
(section_A/tree_labels_A.pdf, ...). --section and --code pick a part (one
section, or one replaced label).
The files hold the label tokens: keep them out of git.
"""

import argparse
import csv
import json
import os
import re
import sys

import segno
from reportlab.lib.units import mm
from reportlab.pdfgen import canvas

BASE_URL = 'https://al-wahat-farm.pages.dev'
FARM_NAME = 'AL WAHAT FARM'
UUID = re.compile(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')

# Label size in mm. The QR takes the full width inside the margin, with its
# 4-module quiet zone included.
WIDTH = 50.0
HEIGHT = 75.0
MARGIN = 3.0
BLEED = 3.0
QR_SIZE = WIDTH - 2 * MARGIN
# Q recovers about 25% of a damaged or dirty code.
QR_ERROR = 'q'


def load_rows(path):
    text = open(path, encoding='utf-8').read()
    # The Supabase CLI may print a status line before the JSON.
    data = json.loads(text[min(i for i in (text.find('{'), text.find('['))
                               if i >= 0):])
    rows = data['rows'] if isinstance(data, dict) else data
    trees = []
    for row in rows:
        token = str(row['qr_token']).lower()
        if not UUID.match(token):
            sys.exit(f'error: {row["tree_code"]} has a malformed token')
        trees.append({
            'section': str(row['section_code']),
            'code': str(row['tree_code']),
            'row': int(row['row_number']),
            'number': int(row['tree_number']),
            'token': token,
        })
    for key in ('code', 'token'):
        seen = set()
        for tree in trees:
            if tree[key] in seen:
                sys.exit(f'error: {key} {tree[key]} appears twice')
            seen.add(tree[key])
    return trees


def short_code(code):
    """TREE-A-284 -> A-284: the prefix is the same on every label."""
    return code[5:] if code.upper().startswith('TREE-') else code


def draw_qr(pdf, link, x, y, size):
    qr = segno.make(link, error=QR_ERROR, micro=False, boost_error=False)
    matrix = [list(row) for row in qr.matrix_iter(scale=1, border=4)]
    module = size / len(matrix)
    path = pdf.beginPath()
    for r, row in enumerate(matrix):
        top = y + size - (r + 1) * module
        c = 0
        while c < len(row):
            if not row[c]:
                c += 1
                continue
            start = c
            while c < len(row) and row[c]:
                c += 1
            path.rect(x + start * module, top, (c - start) * module, module)
    pdf.drawPath(path, stroke=0, fill=1)
    return qr.version


def draw_label(pdf, tree, link, x, y):
    """One label with its trim corner at (x, y), in points."""
    w, h, m = WIDTH * mm, HEIGHT * mm, MARGIN * mm
    pdf.setFillColorRGB(0, 0, 0)
    pdf.setFont('Helvetica-Bold', 8)
    pdf.drawCentredString(x + w / 2, y + h - m - 3.5 * mm, FARM_NAME)
    qr_size = QR_SIZE * mm
    version = draw_qr(pdf, link, x + m, y + h - 8 * mm - qr_size, qr_size)

    code = short_code(tree['code'])
    size = 34
    while pdf.stringWidth(code, 'Helvetica-Bold', size) > w - 2 * m:
        size -= 1
    pdf.setFont('Helvetica-Bold', size)
    pdf.drawCentredString(x + w / 2, y + 11 * mm, code)
    pdf.setFont('Helvetica', 9)
    pdf.drawCentredString(x + w / 2, y + m + 1.5 * mm, f'ROW {tree["row"]}')
    return version


def single_labels(trees, links, path):
    bleed = BLEED * mm
    page = (WIDTH * mm + 2 * bleed, HEIGHT * mm + 2 * bleed)
    pdf = canvas.Canvas(path, pagesize=page, pageCompression=1)
    pdf.setTitle('Al Wahat tree labels')
    versions = set()
    for tree in trees:
        pdf.setTrimBox((bleed, bleed, page[0] - bleed, page[1] - bleed))
        pdf.setBleedBox((0, 0, page[0], page[1]))
        versions.add(draw_label(pdf, tree, links[tree['code']], bleed, bleed))
        pdf.showPage()
    pdf.save()
    return versions


def a4_sheets(trees, links, path):
    page_w, page_h = 210 * mm, 297 * mm
    gap = 8 * mm
    w, h = WIDTH * mm, HEIGHT * mm
    cols = int((page_w - 20 * mm + gap) // (w + gap))
    rows = int((page_h - 30 * mm + gap) // (h + gap))
    left = (page_w - cols * w - (cols - 1) * gap) / 2
    top = page_h - (page_h - rows * h - (rows - 1) * gap) / 2
    per_page = cols * rows
    pdf = canvas.Canvas(path, pagesize=(page_w, page_h), pageCompression=1)
    pdf.setTitle('Al Wahat tree labels (A4 test sheets)')
    for start in range(0, len(trees), per_page):
        chunk = trees[start:start + per_page]
        for i, tree in enumerate(chunk):
            x = left + (i % cols) * (w + gap)
            y = top - (i // cols + 1) * h - (i // cols) * gap
            draw_label(pdf, tree, links[tree['code']], x, y)
            cut_marks(pdf, x, y, w, h)
        pdf.setFont('Helvetica', 8)
        pdf.drawCentredString(
            page_w / 2, 8 * mm,
            f'{short_code(chunk[0]["code"])} to {short_code(chunk[-1]["code"])}'
            f'  ·  sheet {start // per_page + 1}'
            f' of {(len(trees) + per_page - 1) // per_page}'
            f'  ·  label {WIDTH:g} x {HEIGHT:g} mm, print at 100%')
        pdf.showPage()
    pdf.save()


def cut_marks(pdf, x, y, w, h):
    pdf.setLineWidth(0.25)
    pdf.setStrokeColorRGB(0, 0, 0)
    out, length = 1 * mm, 3 * mm
    for cx, dx in ((x, -1), (x + w, 1)):
        for cy, dy in ((y, -1), (y + h, 1)):
            pdf.line(cx + dx * out, cy, cx + dx * (out + length), cy)
            pdf.line(cx, cy + dy * out, cx, cy + dy * (out + length))


def write_files(trees, links, folder, suffix):
    """The three print files for these trees; returns the QR versions used."""
    os.makedirs(folder, exist_ok=True)
    versions = single_labels(
        trees, links, os.path.join(folder, f'tree_labels{suffix}.pdf'))
    a4_sheets(trees, links, os.path.join(folder, f'tree_labels{suffix}_a4.pdf'))
    with open(os.path.join(folder, f'tree_labels{suffix}.csv'), 'w',
              newline='', encoding='utf-8') as out:
        writer = csv.writer(out)
        writer.writerow(['order', 'tree', 'section', 'row', 'number', 'link'])
        for i, t in enumerate(trees, 1):
            writer.writerow([i, t['code'], t['section'], t['row'], t['number'],
                             links[t['code']]])
    return versions


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('rows', help='JSON exported with labels.sql')
    parser.add_argument('--out', required=True, help='folder for the files')
    parser.add_argument('--base-url', default=BASE_URL)
    parser.add_argument('--section', action='append', default=[],
                        help='only this section (repeatable), e.g. A')
    parser.add_argument('--code', action='append', default=[],
                        help='only this tree (repeatable), e.g. TREE-A-284')
    parser.add_argument('--by-section', action='store_true',
                        help='one folder per section (section_A/...)')
    args = parser.parse_args()

    trees = load_rows(args.rows)
    if args.section:
        wanted = {s.upper() for s in args.section}
        trees = [t for t in trees if t['section'].upper() in wanted]
    if args.code:
        wanted = {c.upper() for c in args.code}
        trees = [t for t in trees if t['code'].upper() in wanted]
        missing = wanted - {t['code'].upper() for t in trees}
        if missing:
            sys.exit('error: no active label for ' + ', '.join(sorted(missing)))
    if not trees:
        sys.exit('error: nothing to print')

    base = args.base_url.rstrip('/')
    links = {t['code']: f'{base}/t/{t["token"]}' for t in trees}
    sections = {}
    for t in trees:
        sections.setdefault(t['section'], []).append(t)
    versions = set()
    if args.by_section:
        for section, part in sections.items():
            versions |= write_files(part, links,
                                    os.path.join(args.out, f'section_{section}'),
                                    f'_{section}')
    else:
        versions = write_files(trees, links, args.out, '')

    sections = {s: len(part) for s, part in sections.items()}
    print(f'{len(trees)} labels '
          f'({", ".join(f"{s}: {n}" for s, n in sections.items())}), '
          f'QR version {"/".join(map(str, sorted(versions)))}, '
          f'module {QR_SIZE / (17 + 4 * max(versions) + 8):.2f} mm')


if __name__ == '__main__':
    main()

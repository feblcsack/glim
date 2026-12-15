#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Cove's app icon: Pip on a strip of dithered sea, on an ink tile in the macOS icon grid. Writes PNGs per size into
the folder given (default: a .iconset in packaging/macos), ready for `iconutil -c icns`. Needs only Python."""
import json, math, os, struct, sys, zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tokens = json.load(open(os.path.join(ROOT, 'design/tokens.json')))
pip = json.load(open(os.path.join(ROOT, 'design/sprites/pip.json')))
BAYER = tokens['tide']['bayer']

def rgb(h): return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
INK = rgb('#0B0F12')
SEA, DEEP, FOAM = rgb('#5ED3B1'), rgb('#2E8F76'), rgb('#D7F3EA')
SAND = rgb('#EBDDBF')
sprite = pip['moods'][0]['frames'][0]
palette = {k: rgb(v) for k, v in pip['palette'].items() if isinstance(v, str) and v.startswith('#')}

def render(size):
    s = size / 1024
    x0, w, r = 100 * s, 824 * s, 185 * s
    cell = 32 * s                      # the sea's and Pip's pixel
    sea_top = x0 + w * 0.66
    px0 = x0 + (w - 16 * 30 * s) / 2   # Pip at 30 px a pixel, standing on the sea
    py0 = sea_top - 15 * 30 * s
    rows = []
    for y in range(size):
        row = bytearray()
        for x in range(size):
            # Coverage of the rounded tile, 4×4 supersampled at its edge.
            a = 0
            for sy in range(4):
                for sx in range(4):
                    fx, fy = x + (sx + .5) / 4, y + (sy + .5) / 4
                    dx = max(x0 + r - fx, 0, fx - (x0 + w - r))
                    dy = max(x0 + r - fy, 0, fy - (x0 + w - r))
                    inside = x0 <= fx <= x0 + w and x0 <= fy <= x0 + w and dx * dx + dy * dy <= r * r
                    a += inside
            if not a:
                row += b'\0\0\0\0'
                continue
            c = INK
            if y >= sea_top - cell:
                cx, cy = int((x - x0) // cell), int((y - sea_top + cell) // cell)
                depth = cy / 3
                t = (BAYER[(cy % 4) * 4 + (cx % 4)] + .5) / 16
                if cy == 0:
                    c = FOAM if t < 0.07 else c
                else:
                    c = DEEP if depth > 1 else SEA if depth > t * 0.9 else FOAM
            sx_, sy_ = int((x - px0) // (30 * s)), int((y - py0) // (30 * s))
            if 0 <= sx_ < 16 and 0 <= sy_ < 16 and x >= px0 and y >= py0:
                ch = sprite[sy_][sx_]
                if ch in palette:
                    c = palette[ch]
            row += bytes(c) + bytes([round(255 * a / 16)])
        rows.append(bytes(row))
    raw = b''.join(b'\0' + r_ for r_ in rows)
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    return b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, 6, 0, 0, 0)) + \
        chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b'')

out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'packaging/macos/Cove.iconset')
os.makedirs(out, exist_ok=True)
cache = {}
for base in (16, 32, 128, 256, 512):
    for scale in (1, 2):
        n = base * scale
        cache.setdefault(n, render(n))
        name = f'icon_{base}x{base}' + ('@2x' if scale == 2 else '') + '.png'
        open(os.path.join(out, name), 'wb').write(cache[n])
print('wrote', out)

#!/usr/bin/env python3
"""The advance width of each letter of some TrueType fonts, in em, as a Lua table { FONT = { [code point] = width } }.

    tools/font_widths.py <font.ttf> ... > fonts.lua

For tools/kit_png.sh: its pictures measure texts as the client does. Reads a font's cmap (format 4) and hmtx alone.
"""

import struct
import sys
from pathlib import Path


def widths(data: bytes) -> dict[int, float]:
    tables = {}
    for i in range(struct.unpack_from(">H", data, 4)[0]):
        tag, _, at, _ = struct.unpack_from(">4sLLL", data, 12 + 16 * i)
        tables[tag.decode()] = at
    em = struct.unpack_from(">H", data, tables["head"] + 18)[0]
    count = struct.unpack_from(">H", data, tables["hhea"] + 34)[0]
    cmap = tables["cmap"]
    for i in range(struct.unpack_from(">H", data, cmap + 2)[0]):
        sub = cmap + struct.unpack_from(">HHL", data, cmap + 4 + 8 * i)[2]
        if struct.unpack_from(">H", data, sub)[0] == 4:
            break
    else:
        raise ValueError("no cmap of format 4")
    n = struct.unpack_from(">H", data, sub + 6)[0] // 2
    ends = struct.unpack_from(f">{n}H", data, sub + 14)
    starts = struct.unpack_from(f">{n}H", data, sub + 16 + 2 * n)
    deltas = struct.unpack_from(f">{n}H", data, sub + 16 + 4 * n)
    offsets = sub + 16 + 6 * n
    out = {}
    for i in range(n):
        shift = struct.unpack_from(">H", data, offsets + 2 * i)[0]
        for char in range(starts[i], min(ends[i], 0xFFFE) + 1):
            glyph = char
            if shift:
                glyph = struct.unpack_from(">H", data, offsets + 2 * i + shift + 2 * (char - starts[i]))[0]
            glyph = (glyph + deltas[i]) & 0xFFFF if glyph or not shift else 0
            at = tables["hmtx"] + 4 * min(glyph, count - 1)
            out[char] = struct.unpack_from(">H", data, at)[0] / em
    return out


print("return {")
for name in sys.argv[1:]:
    path = Path(name)
    print(f"{path.stem} = {{")
    print(",".join(f"[{c}]={w:.4f}" for c, w in widths(path.read_bytes()).items()))
    print("},")
print("}")

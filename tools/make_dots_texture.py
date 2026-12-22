#!/usr/bin/env python3
"""Writes src/Hekili/Textures/Dots.tga: two white lines, two empty ones, 8x8. The UI kit's list repeats it down a group's
guide line, one texel a screen pixel (UI/Kit/List.lua), and tints it. Stdlib only; run from the repository root."""

import struct

# uncompressed true colour, 32 bpp, 8 alpha bits, top-left origin; the empty texels are white too
header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, 8, 8, 32, 0x28)
rows = b"".join(bytes((255, 255, 255, 0 if y % 4 >= 2 else 255)) * 8 for y in range(8))
with open("src/Hekili/Textures/Dots.tga", "wb") as f:
    f.write(header + rows)

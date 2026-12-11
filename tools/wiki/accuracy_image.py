"""The Accuracy page's board as a PNG: python3 -I tools/wiki/accuracy_image.py <accuracy.json> <out.png>.

A port of the design board (dark theme only): per class a band row, per spec three cells (big percent, a top bar for
the full-information number over a bottom bar for the live-like one, a small "down" number when the drop is 2 points or
more) and a rating tile. Rendered at 2x. Fonts and class icons sit next to this file and a missing one is an error.
"""

import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
S = 2  # render scale
W = 1200

T = dict(bg="#15171c", stripe="#20232a", line="#2d3139", fg="#e8e6e1", muted="#a3a199", track="#2a2e36")
CLASS = {
    "Druid": "#FF7C0A", "Hunter": "#AAD372", "Mage": "#3FC7EB", "Paladin": "#F48CBA", "Priest": "#FFFFFF",
    "Rogue": "#FFF468", "Shaman": "#0070DD", "Warlock": "#8788EE", "Warrior": "#C69B6D",
}  # fmt: skip
TIERS = [("S", 98, "#ff7f7f"), ("A", 95, "#ffbf7f"), ("B", 92, "#ffdf7f"), ("C", 88, "#ffff7f"), ("D", 80, "#bfff7f"), ("E", 0, "#7fff7f")]  # fmt: skip


def rnd(x):  # JavaScript Math.round (half up), not Python's banker's rounding
    return int(math.floor(x + 0.5))


# ---- colour maths, ported from the board ----
def lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def unlin(c):
    return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055


def rgb(h):
    return [lin(int(h[i : i + 2], 16) / 255) for i in (1, 3, 5)]


def hexof(r):
    return "#" + "".join("%02x" % rnd(max(0, min(1, unlin(c))) * 255) for c in r)


def lum(r):
    return 0.2126 * r[0] + 0.7152 * r[1] + 0.0722 * r[2]


def contrast(a, b):
    x, y = lum(a), lum(b)
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)


def to_lab(c):
    r, g, b = c
    l = math.cbrt(0.4122214708 * r + 0.5363137641 * g + 0.0514459929 * b)
    m = math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    s = math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    return [
        0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
        1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
        0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s,
    ]


def from_lab(lab):
    L, A, B = lab
    l, m, s = (L + 0.3963377774 * A + 0.2158037573 * B) ** 3, (L - 0.1055613458 * A - 0.0638541728 * B) ** 3, (L - 0.0894841775 * A - 1.291485548 * B) ** 3  # fmt: skip
    return [
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s,
    ]


BG = rgb(T["bg"])


def base(h):
    """The class hex, or (only below 3:1 on the surface) the same hue stepped in OKLab lightness to 3:1."""
    c = rgb(h)
    if contrast(c, BG) >= 3:
        return c
    lab = to_lab(c)
    d = -1 if lum(BG) > 0.5 else 1
    L = lab[0]
    while 0 <= L <= 1:
        c = from_lab([L, lab[1], lab[2]])
        if contrast(c, BG) >= 3:
            break
        L += d * 0.005
    return c


def toward(c, target):
    """The base mixed toward the surface (in OKLab) until it sits at the target contrast."""
    a, b = to_lab(BG), to_lab(c)
    lo, hi = 0.0, 1.0
    for _ in range(24):
        k = (lo + hi) / 2
        m = from_lab([v + (b[j] - v) * k for j, v in enumerate(a)])
        if contrast(m, BG) < target:
            lo = k
        else:
            hi = k
    return hexof(from_lab([v + (b[j] - v) * hi for j, v in enumerate(a)]))


def shades():
    out = {}
    for k, h in CLASS.items():
        b = base(h)
        out[k] = dict(mark=hexof(b), soft=toward(b, 2.0), band=toward(b, 1.2))
    return out


# ---- rows from the json ----
def pair(full, live):
    ok = lambda v: isinstance(v, (int, float)) and not isinstance(v, bool)
    return (full, live) if ok(full) and ok(live) else None


def rating(pairs):
    nums = [v for p in pairs if p for v in p]
    if not nums:  # a row with no numbers has nothing to rate
        return None
    avg = 100 * sum(nums) / len(nums)
    return next(t for t in TIERS if avg >= t[1])


def build_rows(data):
    """[{cls, name, cells: [(full, live) | None] x3, tier | None}] in spec id order, with the class and specialization names the image prints."""
    specs = data["specs"]
    rows, seen = [], []
    for id_ in sorted(specs, key=int):
        s = specs[id_]
        loop = s.get("loop") if isinstance(s.get("loop"), dict) else {}
        live = s.get("liveLike") if isinstance(s.get("liveLike"), dict) else {}
        w = s.get("wowsims") if isinstance(s.get("wowsims"), dict) else {}
        cells = [
            pair(w.get("replay"), live.get("replay")),
            pair((loop.get("worst") or {}).get("agreement"), live.get("solo")),
            pair((loop.get("crowdedTarget39") or {}).get("agreement"), live.get("crowd")),
        ]
        cls = s["class"]
        if not rows or rows[-1]["cls"] != cls:
            assert cls not in seen, "class %s is not contiguous in spec id order" % cls
            seen.append(cls)
        name = s["spec"]
        if " L" in name and name.rsplit(" L", 1)[1].isdigit():
            name = "%s (level %s)" % tuple(name.rsplit(" L", 1))
        rows.append(dict(cls=cls, name=name, cells=cells, tier=rating(cells)))
    return rows


def label(cell):
    """('full %', 'small label') for one cell, or None when there is no pair. The label is empty under a 2-point drop."""
    if not cell:
        return None
    fp, lp = rnd(cell[0] * 100), rnd(cell[1] * 100)
    return "%d%%" % fp, ("%s %d%%" % ("↓" if lp < fp else "↑", lp)) if abs(lp - fp) >= 2 else ""


def pretty_date(iso):
    y, m, d = (int(x) for x in iso.split("-"))
    months = "January February March April May June July August September October November December".split()
    return "%d %s %d" % (d, months[m - 1], y)


# ---- drawing ----
def font(name, size):
    path = os.path.join(HERE, "fonts", name)
    if not os.path.isfile(path):
        raise SystemExit("accuracy_image: missing font " + path)
    return ImageFont.truetype(path, size * S)


def wrap(f, text, width):
    lines, cur = [], ""
    for word in text.split():
        t = (cur + " " + word).strip()
        if cur and f.getlength(t) > width * S:
            lines.append(cur)
            cur = word
        else:
            cur = t
    return lines + [cur]


def render(data, out):
    sh = shades()
    rows = build_rows(data)
    F = dict(
        sans13=font("IBMPlexSans-Regular.ttf", 13), sans14=font("IBMPlexSans-Regular.ttf", 14),
        sans15=font("IBMPlexSans-Regular.ttf", 15), semi13=font("IBMPlexSans-SemiBold.ttf", 13),
        semi14=font("IBMPlexSans-SemiBold.ttf", 14), semi16=font("IBMPlexSans-SemiBold.ttf", 16),
        semi17=font("IBMPlexSans-SemiBold.ttf", 17), mono13=font("IBMPlexMono-Regular.ttf", 13),
    )  # fmt: skip
    heads = [
        ("Matches wowsims", "How often its first suggestion was the spell wowsims.com cast next"),
        ("Hidden values, alone", "Same suggestion whether the game hides values or shows them"),
        ("Hidden values, busy target", "The same, with 39 other players hitting your target"),
    ]
    PAD, CW = 48, W - 96
    X0 = PAD + 12  # grid left edge
    colw = (CW - 24 - 220 - 40 - 4 * 28) / 3
    colx = [X0 + 220 + 28 + i * (colw + 28) for i in range(3)]
    tilex = X0 + 220 + 28 + 3 * (colw + 28)

    desc = [wrap(F["sans13"], d, colw) for _, d in heads]
    head_h = 16 * 1.3 + 4 + 18.2 * max(len(d) for d in desc) + 12  # title line + gap + description lines + padding
    n_class = len({r["cls"] for r in rows})
    H = int(PAD + head_h + 2 + n_class * (10 + 32) + len(rows) * 36 + 28 + 14 + 1 + 14 * 1.4 + PAD)

    img = Image.new("RGB", (W * S, H * S), T["bg"])
    d = ImageDraw.Draw(img)
    px = lambda v: int(round(v * S))

    def rect(x, y, w, h, fill, r=0):
        d.rounded_rectangle([px(x), px(y), max(px(x + w) - 1, px(x)), px(y + h) - 1], radius=px(r), fill=fill)  # a tiny value still draws one pixel

    def text(x, y, s, f, fill, anchor="lm", spacing=0.0):
        if spacing:
            for ch in s:
                d.text((px(x), px(y)), ch, font=f, fill=fill, anchor=anchor)
                x += f.getlength(ch) / S + spacing
        else:
            d.text((px(x), px(y)), s, font=f, fill=fill, anchor=anchor)

    # header
    y = PAD
    text(X0, PAD + head_h - 12, "Spec", F["sans13"], T["muted"], "ls")
    for i, (title, _) in enumerate(heads):
        text(colx[i], y + 8, title, F["semi16"], T["fg"])
        for j, ln in enumerate(desc[i]):
            text(colx[i], y + 16 * 1.3 + 4 + 18.2 * j + 9.1, ln, F["sans13"], T["muted"])
    y += head_h
    rect(PAD, y, CW, 2, T["line"])
    y += 2

    last, n = None, 0
    for r in rows:
        c = sh[r["cls"]]
        if r["cls"] != last:
            last, n = r["cls"], 0
            y += 10
            band = Image.new("RGB", (px(CW), px(32)), c["band"])  # clipped to a rounded rectangle below
            bd = ImageDraw.Draw(band)
            bd.rectangle([0, 0, px(6) - 1, px(32)], fill=CLASS[r["cls"]])
            bd.rectangle([px(6), 0, px(6 + 32) - 1, px(32)], fill="#141414")
            icon = Image.open(os.path.join(HERE, "icons", "classicon_%s.jpg" % r["cls"].lower())).convert("RGB")
            icon = icon.resize((px(24), px(24)), Image.LANCZOS)
            m = Image.new("L", icon.size, 0)
            ImageDraw.Draw(m).rounded_rectangle([0, 0, icon.size[0] - 1, icon.size[1] - 1], radius=px(3), fill=255)
            band.paste(icon, (px(6 + 4), px(4)), m)
            mask = Image.new("L", band.size, 0)
            ImageDraw.Draw(mask).rounded_rectangle([0, 0, band.size[0] - 1, band.size[1] - 1], radius=px(4), fill=255)
            img.paste(band, (px(PAD), px(y)), mask)
            text(PAD + 6 + 32 + 10, y + 16, r["cls"].upper(), F["semi13"], T["fg"], spacing=0.06 * 13)
            y += 32
        if n % 2:
            rect(PAD, y, CW, 36, T["stripe"], 4)
        n += 1
        text(X0 + 20, y + 18, r["name"], F["sans15"], T["fg"])
        for i, cell in enumerate(r["cells"]):
            x = colx[i]
            lab = label(cell)
            if not lab:
                text(x, y + 18, "no wowsims fight log", F["sans13"], T["muted"])
                continue
            text(x + 48, y + 18, lab[0], F["semi17"], T["fg"], "rm")
            bx, bw = x + 48 + 10, colw - 48 - 10 - 10 - 52
            for (top, h, v, col) in ((y + 18 - 7.5, 8, cell[0], c["mark"]), (y + 18 - 7.5 + 11, 4, cell[1], c["soft"])):
                rect(bx, top, bw, h, T["track"], h / 2)
                if v > 0:
                    rect(bx, top, bw * min(v, 1), h, col, h / 2)
            if lab[1]:
                text(bx + bw + 10, y + 18, lab[1], F["mono13"], T["fg"])
        if r["tier"]:
            rect(tilex + 40 - 32, y + 4, 32, 28, r["tier"][2], 4)
            text(tilex + 40 - 16, y + 18, r["tier"][0], F["semi17"], "#1a1a1a", "mm")
        y += 36

    y += 28
    rect(PAD, y, CW, 1, T["line"])
    y += 1 + 14
    fy = y + 14 * 1.4 / 2
    text(PAD, fy, "Hekili Forever ", F["sans14"], T["muted"])
    text(PAD + F["sans14"].getlength("Hekili Forever ") / S, fy, data["version"], F["semi14"], T["fg"])
    right = "Compared with wowsims.com as of " + pretty_date(data["wowsimsAsOf"])
    text(PAD + CW, fy, right, F["sans14"], T["muted"], "rm")

    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    img.save(out)
    return img.size


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    with open(sys.argv[1], encoding="utf-8") as f:
        size = render(json.load(f), sys.argv[2])
    print("accuracy_image: %s %dx%d" % (sys.argv[2], *size))

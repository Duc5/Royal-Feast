#!/usr/bin/env python3
"""Generates the pixel art for Level 4 (assets/level4/).

Everything is drawn at 1:1 world pixels (32 px grid) from one limited palette,
so the forest matches the concept art. Rerun after changing a colour:
    python3 tools/make_level4_art.py
"""
import math
import os
import random

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "level4")

PAL = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) for k, v in dict(
    P0="0b0716", P1="170f2b", P2="241944", P3="35245e", P4="4c357f", P5="6f52aa", P6="9e86d6", P7="d2c4f2",
    K1="b0249a", K2="ff4fd8", K3="ff9ef0", K4="ffe3fb",
    G1="6e4410", G2="c08a1c", G3="f2c94c", G4="fff1a8",
    T1="173a63", T2="2f7fbf", T3="8fe0ff",
    S1="3a3352", S2="5d5582", S3="8c84b4",
    B1="2a1a2a", B2="4a2e3e", R2="d0557a", WH="f6f0ff",
).items()}


class Img:
    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.w, self.h = w, h

    def px(self, x, y, c, a=255):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.im.putpixel((x, y), PAL[c] + (a,))

    def rect(self, x, y, w, h, c):
        for j in range(int(y), int(y + h)):
            for i in range(int(x), int(x + w)):
                self.px(i, j, c)

    def disc(self, cx, cy, r, c, ry=None, dither=None, seed=0):
        ry = ry or r
        rnd = random.Random(seed)
        for j in range(int(cy - ry - 1), int(cy + ry + 2)):
            for i in range(int(cx - r - 1), int(cx + r + 2)):
                if ((i - cx) / r) ** 2 + ((j - cy) / ry) ** 2 <= 1:
                    if dither and rnd.random() > dither:
                        continue
                    self.px(i, j, c)

    def line(self, x0, y0, x1, y1, c, w=1):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for k in range(n + 1):
            t = k / max(n, 1)
            for a in range(w):
                for b in range(w):
                    self.px(x0 + (x1 - x0) * t + a - w // 2, y0 + (y1 - y0) * t + b - w // 2, c)

    def art(self, x, y, rows, cmap):
        for j, row in enumerate(rows.strip("\n").split("\n")):
            for i, ch in enumerate(row):
                if ch in cmap:
                    self.px(x + i, y + j, cmap[ch])

    def save(self, name):
        self.im.save(os.path.join(OUT, name))


def moon_tile(pale):
    img = Img(32, 32)
    rnd = random.Random(7 if pale else 8)
    base, edge, etch = ("P3", "P2", "P4") if pale else ("P2", "P1", "P3")
    img.rect(0, 0, 32, 32, base)
    img.rect(0, 0, 32, 1, edge)
    img.rect(0, 0, 1, 32, edge)
    for _ in range(10):
        img.px(rnd.randint(2, 29), rnd.randint(2, 29), edge)
    # etched diagonal: the face a crystal stone shows on this tile
    for k in range(16):
        if pale:
            img.px(8 + k, 23 - k, etch)
            img.px(9 + k, 23 - k, etch)
        else:
            img.px(8 + k, 8 + k, etch)
            img.px(9 + k, 8 + k, etch)
    img.save("tile_pale.png" if pale else "tile_dark.png")


def bush(variant, withered=False):
    img = Img(32, 32)
    rnd = random.Random(variant * 13 + 1)
    dark, mid, hi, top = ("P1", "P2", "T1", "P3") if not withered else ("S1", "S1", "S2", "S3")
    img.rect(0, 0, 32, 32, "P0")
    for _ in range(9):
        cx, cy, r = rnd.uniform(4, 28), rnd.uniform(4, 28), rnd.uniform(6, 10)
        img.disc(cx, cy + 1, r, dark)
        img.disc(cx, cy, r - 1, mid)
        img.disc(cx - 2, cy - 2, r * 0.5, hi if rnd.random() < 0.5 else top, dither=0.7, seed=rnd.random())
    for _ in range(6):
        img.px(rnd.uniform(2, 30), rnd.uniform(2, 30), "K1" if not withered else "S3")
    return img


def tree():
    """80 x 80: canopy over the 2x2 trunk footprint, overhanging only a few
    pixels, so it never hides the crystal stones or grooves next to it."""
    img = Img(80, 80)
    rnd = random.Random(3)
    for k in range(5):
        a = math.pi * (0.1 + 0.8 * k / 4)
        img.line(40, 74, 40 + math.cos(a) * 26, 74 + math.sin(a) * 6, "B1", w=3)
    img.rect(29, 46, 22, 32, "B2")
    img.rect(29, 46, 6, 32, "B1")
    img.rect(45, 50, 3, 24, "B1")
    lobes = [(40 + math.cos(a) * 20, 33 + math.sin(a) * 12, 17) for a in [k * 2 * math.pi / 7 for k in range(7)]]
    for x, y, r in lobes:
        img.disc(x, y + 2, r + 2, "P0", ry=r * 0.8 + 2)
    for x, y, r in lobes:
        img.disc(x, y, r, "P3", ry=r * 0.8)
    img.disc(40, 33, 22, "P3", ry=17)
    for x, y, r in lobes:
        img.disc(x - 3, y - 4, r * 0.6, "T1", ry=r * 0.42)
        img.disc(x - 6, y - 6, r * 0.3, "T2", ry=r * 0.2, dither=0.6, seed=x)
        img.px(x - 7, y - 8, "T3")
    for _ in range(50):
        a, d = rnd.uniform(0, 6.28), rnd.uniform(0, 34)
        img.px(40 + math.cos(a) * d, 33 + math.sin(a) * d * 0.62, rnd.choice(["K1", "K2", "P6", "K1"]))
    img.save("tree.png")


def lantern(on):
    img = Img(12, 18)
    img.line(6, 0, 6, 4, "P0")
    img.rect(2, 5, 8, 2, "B1")
    body, core = ("K2", "K4") if on else ("S1", "P2")
    img.rect(3, 7, 6, 8, body)
    img.rect(5, 9, 2, 4, core)
    img.rect(2, 15, 8, 2, "B1")
    img.save("lantern_on.png" if on else "lantern_off.png")


def facet(slash):
    img = Img(32, 32)
    for k in range(16):
        x = 8 + k
        y = 23 - k if slash else 8 + k
        img.px(x, y, "T3")
        img.px(x + 1, y, "T2")
        img.px(x - 1, y, "WH")
    img.save("facet_slash.png" if slash else "facet_backslash.png")


def moonwell():
    img = Img(40, 32)
    img.disc(20, 20, 19, "P0", ry=11)
    img.disc(20, 18, 18, "S2", ry=10)
    img.disc(20, 18, 13, "T1", ry=6.5)
    img.disc(20, 18, 9, "T2", ry=4)
    img.disc(18, 17, 4, "T3", ry=1.5)
    for k in range(12):
        a = k * math.pi / 6
        img.px(20 + 17 * math.cos(a), 18 + 9.5 * math.sin(a), "S3")
    img.save("moonwell.png")
    for name, (a, b) in {"well_crystal.png": ("P7", "P5"), "well_crystal_gold.png": ("G4", "G3")}.items():
        c = Img(12, 20)
        for j in range(20):
            half = int(min(j, 19 - j) * 0.55) + 1
            for i in range(-half, half + 1):
                c.px(6 + i, j, a if i < 0 else b)
        c.save(name)


def briar(withered):
    img = Img(32, 32)
    rnd = random.Random(5)
    for _ in range(44):
        a, r = rnd.uniform(0, 6.28), rnd.uniform(2, 13)
        x, y = 16 + math.cos(a) * r * 0.8, 18 + math.sin(a) * r * 0.9
        img.line(x, y, x + rnd.uniform(-4, 4), y + rnd.uniform(-4, 4), "S2" if withered else rnd.choice(["P4", "P5", "T1"]))
        if not withered and rnd.random() < 0.25:
            img.px(x, y, "K2")
    img.save("briar_withered.png" if withered else "briar.png")


def sapling(withered):
    img = Img(32, 32)
    img.disc(16, 28, 9, "P1", ry=3)
    stem, leaf, tip = ("B2", "T1", "T3") if not withered else ("S1", "S2", "S3")
    img.line(16, 28, 16, 12, stem, w=2)
    for side in (-1, 1):
        for k, y in enumerate((14, 19, 24)):
            img.disc(16 + side * (5 - k), y, 4 - k * 0.5, leaf, ry=2)
            img.px(16 + side * (7 - k), y - 1, tip)
    img.disc(16, 10, 3, "K2" if not withered else "S2")
    img.save("sapling_withered.png" if withered else "sapling.png")


def scar():
    img = Img(32, 32)
    rnd = random.Random(9)
    for _ in range(70):
        img.px(16 + rnd.gauss(0, 6), 16 + rnd.gauss(0, 5), rnd.choice(["S1", "S2", "S3", "S2"]))
    for _ in range(7):
        x = rnd.uniform(6, 26)
        img.line(x, 22, x + rnd.uniform(-3, 3), 12, "S3")
    img.save("scar.png")


STAG = [
"""
..a...a.................
...a.a...a..............
a...aaa.a...............
.a...a.aa...............
..aaaaaa................
......HH................
.....HHHH...............
....eHHHH...............
....HHHHHh..............
.....HH.HBBBBBBBBBB.....
........BBBBBBBBBBBBt...
........BBBBBBBBBBBBtt..
........bBBBBBBBBBBb....
.........bbbbbbbbbb.....
.........L.L....L.L.....
.........L.L....L.L.....
.........L.L....L.L.....
.........h.h....h.h.....
""",
"""
..a...a.................
...a.a...a..............
a...aaa.a...............
.a...a.aa...............
..aaaaaa................
......HH................
.....HHHH...............
....eHHHH...............
....HHHHHh..............
.....HH.HBBBBBBBBBB.....
........BBBBBBBBBBBBt...
........BBBBBBBBBBBBtt..
........bBBBBBBBBBBb....
.........bbbbbbbbbb.....
.........L..L..L...L....
........L...L...L...L...
.......L....L....L...L..
.......h....h....h...h..
""",
]
STAG_MAP = {"a": "G4", "H": "G3", "e": "P0", "h": "G1", "B": "G3", "b": "G2", "L": "G2", "t": "G4"}


def stag():
    sheet = Img(48 * 4, 40)
    for f in range(4):
        frame = STAG[f % 2]
        ox = f * 48 + 12
        sheet.art(ox, 12 + (1 if f in (1, 3) else 0), frame, STAG_MAP)
        # rim highlight along the back
        for i in range(10):
            sheet.px(ox + 9 + i, 21 + (1 if f in (1, 3) else 0), "G4")
    sheet.save("stag.png")


def wren():
    img = Img(32, 24)
    for f in range(2):
        ox, oy = f * 16 + 4, 4 + f
        img.art(ox, oy, """
...cc...
..cccc..
.cceec..
.cCCCCc.
.cccccc.
.cccccc.
..cccc..
..c..c..
""", {"c": "T1", "C": "T2", "e": "K3"})
        img.line(ox + 10, oy + 9, ox + 10, oy - 2, "B2")
        img.rect(ox + 9, oy - 4, 3, 3, "K2")
    img.save("wren.png")


def small_bits():
    hoof = Img(6, 6)
    hoof.disc(2, 3, 1.4, "G3")
    hoof.disc(4, 2, 1.2, "G4")
    hoof.save("hoofprint.png")
    icon = Img(16, 16)
    icon.disc(8, 9, 6, "G2", ry=5)
    icon.disc(7, 8, 5, "G3", ry=4)
    icon.disc(6, 7, 2, "G4", ry=1.5)
    icon.line(12, 4, 14, 2, "G4")
    icon.line(11, 4, 11, 1, "G4")
    icon.line(3, 13, 13, 13, "G1")
    icon.save("venison.png")


def main():
    os.makedirs(OUT, exist_ok=True)
    moon_tile(True)
    moon_tile(False)
    sheet = Img(32 * 4, 64)
    for v in range(4):
        sheet.im.paste(bush(v).im, (v * 32, 0))
        sheet.im.paste(bush(v, withered=True).im, (v * 32, 32))
    sheet.save("bushes.png")
    tree()
    lantern(True)
    lantern(False)
    facet(True)
    facet(False)
    moonwell()
    briar(False)
    briar(True)
    sapling(False)
    sapling(True)
    scar()
    stag()
    wren()
    small_bits()
    print("wrote", sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()

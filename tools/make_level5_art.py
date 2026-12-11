#!/usr/bin/env python3
"""Generates the lava spring and gate art for Level 5 (assets/level5/).

Same palette as the rest of the volcano (the basalt greys and lava oranges from
the cave tileset). Rerun after changing anything:
    python3 tools/make_level5_art.py
"""
import os
import random

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "level5")

INK = (20, 16, 28)
S1, S2, S3, S4 = (46, 38, 44), (66, 54, 58), (90, 74, 74), (122, 104, 100)
L1, L2, L3, L4 = (176, 52, 30), (240, 110, 40), (255, 190, 80), (255, 240, 170)
C1, C2 = (24, 12, 14), (40, 26, 26)


def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def put(im, x, y, c, a=255):
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), c + (a,))


def rect(im, x0, y0, x1, y1, c):
    for y in range(y0, y1):
        for x in range(x0, x1):
            put(im, x, y, c)


# the spring is a carved basalt spout in the west wall. lava pours out of its
# mouth into a short stone trough that runs east into the gate. heat goes from
# 1 (flowing) to 0 (cold) over the cooling frames
def spring_frame(phase, heat, stream):
    im = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    rng = random.Random(7)

    # the trough: stone kerbs top and bottom, molten (or crusted) inside
    rect(im, 18, 6, 64, 9, S2)
    rect(im, 18, 6, 64, 7, S3)
    rect(im, 18, 24, 64, 27, S1)
    rect(im, 18, 24, 64, 25, S2)
    for x in range(18, 64):
        put(im, x, 27, INK)
        for y in range(9, 24):
            # bands of hotter and cooler lava drifting east with the phase
            wave = ((x - phase * 4 + (y * 3) % 7) % 16) / 16
            hot = (L2 if wave > 0.6 else L1) if heat > 0 else C1
            if heat < 1:
                hot = mix(C2, hot, heat)
            put(im, x, y, hot)
    # crust texture shows through as it cools, a few embers last longest
    if heat < 1:
        for _ in range(int(60 * (1 - heat))):
            put(im, rng.randrange(18, 64), rng.randrange(9, 24), C1)
        for _ in range(6):
            x, y = rng.randrange(20, 62), rng.randrange(10, 23)
            put(im, x, y, mix(C2, L2, min(1, heat * 2 + 0.25)))

    # the stream: a short bright pour off the lip that lands in the trough a
    # few pixels on, with a splash, then streaks carry on east with the flow
    if stream > 0:
        for x in range(26, 37):
            sag = (x - 26) ** 2 // 18
            width = max(0, round(stream * 2))
            mid = 15 + sag
            for y in range(mid - width, mid + width + 1):
                put(im, x, y, L4 if abs(y - mid) < width else L3)
        for dx, dy in ((35, 19), (37, 21), (38, 18), (36, 23), (39, 20)):
            if (dx + dy + phase) % 3:
                put(im, dx, dy, L4)
        # bright streaks moving east, fewer as it slows down
        for row in (11, 15, 19, 22):
            for k in range(3):
                x0 = 40 + (row * 5 + k * 9 + phase * 3) % 24
                for x in range(x0, min(64, x0 + round(4 * stream))):
                    put(im, x, row, L3)
    elif heat > 0.2:
        # the last drip hanging off the lip
        put(im, 27, 18 + phase % 3, L3)

    # the spout: a block of dressed basalt with a round mouth facing east
    rect(im, 0, 2, 22, 30, S2)
    rect(im, 0, 2, 22, 4, S4)
    rect(im, 0, 4, 22, 6, S3)
    rect(im, 20, 4, 22, 30, S1)
    rect(im, 0, 28, 22, 30, S1)
    for x in range(0, 22):
        put(im, x, 30, INK)
    for y in range(2, 31):
        put(im, 22, y, INK)
    # carved bands across the front, like the forge brickwork
    for x in range(2, 20, 6):
        rect(im, x, 12, x + 4, 13, S1)
        rect(im, x + 3, 20, x + 7, 21, S1)
    # the lip sticks out over the trough
    rect(im, 18, 11, 26, 20, S3)
    rect(im, 18, 11, 26, 12, S4)
    rect(im, 18, 19, 26, 20, S1)
    for y in range(11, 21):
        put(im, 26, y, INK)
    # the mouth glows while it's hot, then fills up with dark rock
    for y in range(13, 18):
        for x in range(20, 25):
            put(im, x, y, mix(C1, L3, heat) if (x, y) not in ((20, 13), (20, 17)) else S1)
    return im


def spring_sheet():
    # 4 flowing frames, 5 cooling, 1 cold
    frames = [spring_frame(p, 1.0, 1.0) for p in range(4)]
    for i, (heat, stream) in enumerate(((0.9, 0.6), (0.75, 0.3), (0.55, 0.0), (0.35, 0.0), (0.15, 0.0))):
        frames.append(spring_frame(i, heat, stream))
    frames.append(spring_frame(0, 0.0, 0.0))
    sheet = Image.new("RGBA", (64 * len(frames), 32), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (i * 64, 0))
    sheet.save(os.path.join(OUT, "lava_spring.png"))


# the gate is a square slot cut into the floor with a stone kerb all the way
# round, and a gap on the west and east sides where the lava runs through.
# the slab fills it. no side is open to the south any more, so it doesn't
# read as an arch pointing down
def socket():
    im = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
    for y in range(40):
        for x in range(40):
            if 3 <= x < 37 and 3 <= y < 37:
                continue
            gap = (x < 3 or x >= 37) and 12 <= y < 28
            if gap:
                continue
            put(im, x, y, S3 if y < 3 else (S1 if y >= 37 else S2))
    for x in range(40):
        put(im, x, 39, INK)
    # corner studs, like the iron on the forge door
    for cx, cy in ((1, 1), (36, 1), (1, 36), (36, 36)):
        rect(im, cx, cy, cx + 3, cy + 3, S4)
        put(im, cx + 1, cy + 1, (190, 190, 204))
    im.save(os.path.join(OUT, "gate_socket.png"))


if __name__ == "__main__":
    spring_sheet()
    socket()
    print("wrote lava_spring.png and gate_socket.png")

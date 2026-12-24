#!/usr/bin/env python3
"""Paints the world art of A Git Story: parallax backdrops for each sky mood, the stone and turf the
islands are built from (with a matching normal map, so lamps and spells light the stone), and the
arcane slabs that spells build. Writes PNGs to assets/world/.

Everything is shaded as a height or light value first, then snapped to a short hue-shifted colour
ramp with a 4x4 ordered dither, so the whole world reads as one hand-made pixel palette.

Run: python3 tools/art/make_world.py   (needs numpy and pillow), then re-import the project.
"""
import os
import sys
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "world")
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 + 1 / 32.0
W = 640  # backdrop layers repeat every W pixels


def hexc(s):
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float)


def ramp(v, colors, dither=0.6):
    """v in 0..1 -> RGB from a list of hex colours, dithered between neighbours."""
    v = np.asarray(v, float)
    h, w = v.shape
    b = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    pal = np.array([hexc(c) for c in colors])
    i = np.floor(np.clip(v, 0, 1) * (len(colors) - 1) + 0.5 + (b - 0.5) * dither).astype(int)
    return pal[np.clip(i, 0, len(colors) - 1)]


def noise1(n, cells, rng):
    """Tileable smooth 1D noise, n samples, `cells` lattice points."""
    p = rng.random(cells)
    x = np.arange(n) * cells / n
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    return p[i % cells] * (1 - f) + p[(i + 1) % cells] * f


def noise2(h, w, ch, cw, rng):
    """Tileable smooth 2D noise."""
    p = rng.random((ch, cw))
    y, x = np.arange(h) * ch / h, np.arange(w) * cw / w
    yi, xi = y.astype(int), x.astype(int)
    fy, fx = (y - yi)[:, None], (x - xi)[None, :]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    g = lambda a, b: p[(yi + a) % ch][:, (xi + b) % cw]
    return (g(0, 0) * (1 - fx) + g(0, 1) * fx) * (1 - fy) + (g(1, 0) * (1 - fx) + g(1, 1) * fx) * fy


def fbm(h, w, ch, cw, rng, octs=3):
    out, amp, tot = np.zeros((h, w)), 1.0, 0.0
    for o in range(octs):
        out += amp * noise2(h, w, max(1, ch << o), max(1, cw << o), rng)
        tot += amp
        amp *= 0.5
    return out / tot


class Layer:
    """An RGBA canvas that wraps sideways, plus a light layer (lit windows, lava)."""

    def __init__(self, h, w=W):
        self.h, self.w = h, w
        self.a = np.zeros((h, w, 4))
        self.glow = np.zeros((h, w, 4))

    def put(self, x, y, c, layer=None):
        t = self.a if layer is None else layer
        if 0 <= y < self.h:
            t[int(y), int(x) % self.w] = (*c, 255)

    def fill_mask(self, m, rgb):
        self.a[m, :3] = rgb[m] if getattr(rgb, "ndim", 1) == 3 else rgb
        self.a[m, 3] = 255

    def haze(self, color, start, amount):
        """Blend toward the haze colour from row `start` down, dithered."""
        c = hexc(color)
        y = np.arange(self.h)
        k = np.clip((y - start) / max(1, self.h - start), 0, 1) * amount
        b = np.tile(BAYER, (self.h // 4 + 1, self.w // 4 + 1))[:self.h, :self.w]
        k2 = np.floor(k[:, None] * 6 + b) / 6
        self.a[..., :3] = self.a[..., :3] * (1 - k2[..., None]) + c * k2[..., None]

    def save(self, name):
        save(name, self.a)
        if self.glow[..., 3].any():
            save(name + "_lit", self.glow)


def save(name, a):
    os.makedirs(OUT, exist_ok=True)
    im = Image.fromarray(np.clip(np.round(a), 0, 255).astype(np.uint8), "RGBA")
    im.save(os.path.join(OUT, name + ".png"), optimize=True)


# --- Backdrop painters ---------------------------------------------------------------------------

def mountains(L, tall, step, cols, snow, snowline, seed, sharp=1.0, light=1):
    """Ranges with a wandering ridge line per peak, a lit and a shaded face, spurs running down the
    faces and snow that thins out along the gullies. cols: dark -> light rock ramp."""
    rng = np.random.default_rng(seed)
    n = max(3, int(round(L.w / step)))
    px = (np.arange(n) + rng.uniform(-0.28, 0.28, n)) * L.w / n
    ph = tall * rng.uniform(0.5, 1.0, n)
    ph[rng.integers(n)] = tall
    sl, sr = rng.uniform(0.62, 1.05, n) * sharp, rng.uniform(0.62, 1.05, n) * sharp
    xs = np.arange(L.w)
    rough = (noise1(L.w, 90, rng) - 0.5) * 5 + (noise1(L.w, 260, rng) - 0.5) * 3
    Y, X = np.mgrid[0:L.h, 0:L.w]
    order = np.argsort(ph)[::-1]  # tallest first; the lower, nearer peaks go over them
    streak = fbm(L.h, L.w, 6, 80, rng, 3)
    fine = fbm(L.h, L.w, 14, 150, rng, 2)
    for i in order:
        dx = (xs - px[i] + L.w / 2) % L.w - L.w / 2
        top = L.h - (ph[i] - np.where(dx < 0, -dx * sl[i], dx * sr[i]) ** 0.96) - rough * np.clip(np.abs(dx) / 8, 0.25, 1)
        m = Y >= top[None, :]
        depth = Y - (L.h - ph[i])
        meander = (noise1(L.h, 7, rng) - 0.5) * 16 + (noise1(L.h, 22, rng) - 0.5) * 6
        ridge = meander[:, None] * np.clip(depth / 26, 0, 1.6)
        side = (dx[None, :] - ridge) * light
        face = np.clip(side / 3.0, -1, 1)
        # Spurs: noise sheared along each face, so the creases run downhill.
        sh = (X + np.where(side > 0, -1, 1) * light * (depth * 0.8).astype(int)) % L.w
        crease = np.take_along_axis(streak, sh, 1)
        crease = (crease - 0.5) * 2.4
        v = 0.42 + 0.3 * face + 0.34 * crease * (0.6 + 0.4 * (face > 0)) + (fine - 0.5) * 0.25
        edge = Y - top[None, :]
        v = np.where((edge < 1.2) & (side > 0), v + 0.25, v)
        v -= np.clip(depth / L.h, 0, 1) * 0.12
        rgb = ramp(v, cols, 0.7)
        if snow:
            line = ph[i] * snowline + crease * ph[i] * 0.2 + (fine - 0.5) * 9
            sm = depth < line
            rgb = np.where(sm[..., None], ramp(0.52 + 0.45 * face + crease * 0.35, snow, 0.6), rgb)
        L.fill_mask(m, rgb)


def pine(L, x, base, h, cols, snow=None, rng=None, lean=0):
    """A layered pine: boughs that step out toward the ground, lit on the right."""
    for j in range(h):
        t = j / h                       # 0 at the tip
        bough = (j % 4) / 4.0
        hw = (0.35 + 0.65 * bough) * t * h * 0.36 + 0.4
        y = base - h + j
        for dx in range(-int(round(hw)), int(round(hw)) + 1):
            u = dx / (hw + 0.5)
            v = 0.45 + 0.4 * u - 0.35 * (j % 4 == 0) + (rng.random() - 0.5) * 0.3
            c = hexc(cols[int(np.clip(v * len(cols), 0, len(cols) - 1))])
            if snow and j % 4 <= 1 and u > -0.35 and rng.random() < 0.75:
                c = hexc(snow[1] if u > 0.1 else snow[0])
            L.put(x + dx + int(lean * (1 - t)), y, c)
    for y in range(base, min(L.h, base + 2)):
        L.put(x, y, hexc(cols[0]))


def ground_line(L, base, amp, seed, cells=(5, 13)):
    rng = np.random.default_rng(seed)
    return base - amp * (noise1(L.w, cells[0], rng) * 0.7 + noise1(L.w, cells[1], rng) * 0.3)


def fill_ground(L, line, cols, seed, depth=46.0):
    rng = np.random.default_rng(seed)
    Y = np.arange(L.h)[:, None]
    m = Y >= np.round(line)[None, :]
    d = (Y - line[None, :])
    v = 0.85 - np.clip(d / depth, 0, 1) * 0.8 + (fbm(L.h, L.w, 10, 90, rng, 2) - 0.5) * 0.5
    v = np.where(d < 1.2, 1.0, v)
    L.fill_mask(m, ramp(v, cols, 0.7))


def tower(L, x, base, w, h, cols, roof, lit, rng, windows=True, ruin=False, flag=None):
    """A round stone tower: cylinder shading, courses, a corbelled top, a cone roof or battlements."""
    top = base - h
    ragged = (rng.random(w) * h * 0.3).astype(int) if ruin else np.zeros(w, int)
    if ruin:
        ragged = np.sort(ragged)[:: rng.choice([-1, 1])]
    for i in range(w):
        u = (i + 0.5) / w
        shade = 0.18 + 0.72 * np.sin(np.clip(u * 0.92 + 0.02, 0, 1) * np.pi * 0.62)
        for y in range(top + ragged[i], base):
            v = shade - 0.2 * ((y - top) % 4 == 3) - 0.12 * ((i + (3 if ((y - top) // 4) % 2 else 0)) % 6 == 0)
            v += (rng.random() - 0.5) * 0.12
            L.put(x + i, y, hexc(cols[int(np.clip(v * len(cols), 0, len(cols) - 1))]))
    if ruin:
        return
    # Corbelled top.
    for i in range(-1, w + 1):
        u = (i + 1) / (w + 1)
        c = cols[int(np.clip((0.35 + 0.6 * u) * len(cols), 0, len(cols) - 1))]
        L.put(x + i, top, hexc(c))
        L.put(x + i, top - 1, hexc(c))
        if not roof and (i // 2) % 2 == 0:
            L.put(x + i, top - 2, hexc(c))
            L.put(x + i, top - 3, hexc(c))
    if roof:
        rh = int(w * rng.uniform(1.1, 1.7)) + 2
        for j in range(rh):
            hw = (w / 2 + 1.5) * (1 - j / rh) ** 0.9
            for dx in range(-int(round(hw)), int(round(hw)) + 1):
                u = dx / (hw + 0.5)
                v = 0.5 + 0.45 * u - (0.18 if j % 3 == 0 else 0)
                L.put(x + w // 2 + dx, top - 2 - j, hexc(roof[int(np.clip(v * len(roof), 0, len(roof) - 1))]))
        if flag:
            for k in range(6):
                L.put(x + w // 2, top - 2 - rh - k, hexc(cols[1]))
            for k in range(4):
                for q in range(2 if k < 3 else 1):
                    L.put(x + w // 2 + 1 + k, top - 7 - rh + q, hexc(flag))
    if windows:
        for wy in range(top + 6, base - 5, 9):
            for wx in range(2, w - 2, 5):
                if rng.random() < 0.55:
                    on = rng.random() < 0.7
                    for q in range(3):
                        L.put(x + wx, wy + q, hexc(lit[0] if on else cols[0]))
                        L.put(x + wx + 1, wy + q, hexc(lit[1] if on else cols[0]))
                        if on:
                            L.put(x + wx, wy + q, hexc(lit[0]), L.glow)
                            L.put(x + wx + 1, wy + q, hexc(lit[1]), L.glow)
                    L.put(x + wx, wy - 1, hexc(cols[0]))


def house(L, x, base, w, h, cols, roof, lit, rng):
    for i in range(w):
        for y in range(base - h, base):
            v = 0.3 + 0.5 * i / w + (rng.random() - 0.5) * 0.15 - 0.2 * (i % 5 == 0)
            L.put(x + i, y, hexc(cols[int(np.clip(v * len(cols), 0, len(cols) - 1))]))
    rh = int(w * 0.5) + 2
    for j in range(rh):
        hw = (w / 2 + 2) * (1 - j / rh)
        for dx in range(-int(hw), int(hw) + 1):
            v = 0.45 + 0.4 * dx / (hw + 1) - 0.2 * (j % 3 == 0)
            L.put(x + w // 2 + dx, base - h - j, hexc(roof[int(np.clip(v * len(roof), 0, len(roof) - 1))]))
    for wx in range(2, w - 3, 5):
        if rng.random() < 0.75:
            for q in range(3):
                for p in range(2):
                    L.put(x + wx + p, base - h + 3 + q, hexc(lit[p]))
                    L.put(x + wx + p, base - h + 3 + q, hexc(lit[p]), L.glow)


def dead_tree(L, x, base, h, col, hi, rng):
    def limb(px, py, ang, ln, th):
        for k in range(int(ln)):
            px += np.cos(ang)
            py -= np.sin(ang)
            ang += rng.uniform(-0.16, 0.16)
            for q in range(max(1, int(th * (1 - k / ln * 0.5)))):
                L.put(int(px) + q, int(py), hexc(hi if q and q == int(th) - 1 else col))
        if ln > 5:
            for s in (-1, 1):
                if rng.random() < 0.95:
                    limb(px, py, ang + s * rng.uniform(0.35, 0.8), ln * rng.uniform(0.5, 0.72), th * 0.6)
    limb(x, base, np.pi / 2 + rng.uniform(-0.15, 0.15), h * 0.42, 3)


LIT = ["ffb45c", "ffe39a"]


def backdrops():
    # DUSK (chapters 1-4): violet snow peaks, a castle town, pine hills.
    rng = np.random.default_rng(3)
    far = Layer(128)
    mountains(far, 112, 74, ["241d48", "2e2558", "3b2f6b", "4c3d80", "625096"], ["7466ac", "a497d4", "d3caf0"], 0.3, 11)
    far.haze("4a3a68", 60, 0.8)
    far.save("dusk_far")
    mid = Layer(100)
    line = ground_line(mid, 72, 22, 5)
    stone = ["1c1838", "272049", "332b5c", "41386f", "524883"]
    roof = ["241a3c", "3a2850", "553a66", "74507c"]
    x = 6
    while x < W - 26:
        b = int(line[(x + 5) % W]) + 5
        r = rng.random()
        if r < 0.34:
            tower(mid, x, b, int(rng.integers(8, 14)), int(rng.integers(24, 46)), stone, roof if rng.random() < 0.7 else None, LIT, rng, flag="c4522a")
            x += 13
        elif r < 0.74:
            hw = int(rng.integers(11, 19))
            house(mid, x, b, hw, int(rng.integers(9, 14)), stone, roof, LIT, rng)
            x += hw + 2
        else:
            pine(mid, x + 4, b, int(rng.integers(14, 22)), ["16142e", "1f1c3e", "2b2850"], rng=rng)
            x += 9
    fill_ground(mid, line, ["17142e", "1f1a3c", "28224a", "3a3262"], 6)
    mid.haze("3a2f5e", 62, 0.7)
    mid.save("dusk_mid")
    near = Layer(84)
    line = ground_line(near, 58, 20, 8, (4, 11))
    for x in range(0, W, 6):
        if rng.random() < 0.8:
            pine(near, x + int(rng.integers(0, 5)), int(line[x]) + 3, int(rng.integers(12, 34)), ["100e22", "171430", "1f1c40", "2a2752"], rng=rng)
    fill_ground(near, line, ["0f0d1e", "14122a", "1b1836", "262248"], 9)
    near.save("dusk_near")

    # AURORA (5-8 and GIT + AI): ice peaks, a frozen forest with watchtowers.
    rng = np.random.default_rng(21)
    far = Layer(128)
    mountains(far, 116, 92, ["10203a", "173050", "214468", "306084", "4a84a4"], ["4f86a8", "8cc3d6", "d6f4f6"], 0.55, 31, sharp=1.15)
    far.haze("22405c", 60, 0.8)
    far.save("aurora_far")
    mid = Layer(100)
    line = ground_line(mid, 74, 24, 25)
    ice = ["12213a", "1a3050", "254466", "355c80", "4a7898"]
    for x in range(2, W, 8):
        b = int(line[x]) + 4
        if x % 128 == 58:
            tower(mid, x, b, 11, 44, ice, ["1c3a58", "2c5678", "4a86a4", "a8dbe6"], LIT, rng, flag="4fd1c5")
        elif abs(x % 128 - 58) > 10 and rng.random() < 0.85:
            pine(mid, x, b, int(rng.integers(16, 34)), ["10223a", "183250", "234866"], ["5b93b0", "a9dbe4"], rng)
    fill_ground(mid, line, ["12253e", "1c3a58", "3a6c88", "9fd2de"], 26, 26)
    mid.haze("1d3a56", 64, 0.7)
    mid.save("aurora_mid")
    near = Layer(84)
    line = ground_line(near, 58, 18, 28, (4, 11))
    for x in range(0, W, 7):
        if rng.random() < 0.72:
            pine(near, x, int(line[x]) + 3, int(rng.integers(14, 38)), ["0a1424", "0f1e32", "162a42"], ["2c5270", "5688a0"], rng)
    fill_ground(near, line, ["0a1322", "0f1c30", "1c3850", "4a7c94"], 29, 22)
    near.save("aurora_near")

    # STORM (9-12): bare crags, a ruined fortress, dead trees.
    rng = np.random.default_rng(41)
    far = Layer(128)
    mountains(far, 110, 66, ["15171f", "1d2029", "282c37", "363b47", "4a505d"], None, 0, 51, sharp=1.45)
    far.haze("363c48", 50, 0.85)
    far.save("storm_far")
    mid = Layer(100)
    line = ground_line(mid, 74, 24, 45)
    slate = ["14161c", "1c1f27", "272b35", "343945", "464c59"]
    x = 4
    while x < W - 22:
        b = int(line[(x + 5) % W]) + 5
        r = rng.random()
        if r < 0.45:
            tw = int(rng.integers(9, 19))
            tower(mid, x, b, tw, int(rng.integers(22, 52)), slate, None, LIT, rng, windows=False, ruin=True)
            x += tw + int(rng.integers(1, 8))
        elif r < 0.6:
            tower(mid, x, b, 10, int(rng.integers(30, 44)), slate, None, LIT, rng)
            x += 14
        else:
            dead_tree(mid, x + 8, b, int(rng.integers(26, 40)), "14161c", "2a2e38", rng)
            x += 22
    fill_ground(mid, line, ["111318", "181b22", "20242c", "323742"], 46)
    mid.haze("2a2f39", 62, 0.75)
    mid.save("storm_mid")
    near = Layer(84)
    line = ground_line(near, 58, 20, 48, (5, 15))
    for x in range(8, W, 46):
        dead_tree(near, x + int(rng.integers(0, 26)), int(line[x]) + 6, int(rng.integers(34, 56)), "0b0c10", "191c23", rng)
    fill_ground(near, line, ["0a0b0f", "0f1116", "15181f", "242933"], 49, 30)
    near.save("storm_near")

    # DAWN (13-16 and the deploy academy): warm mesas, a harbour town with banners, soft hills.
    rng = np.random.default_rng(61)
    far = Layer(128)
    mountains(far, 92, 104, ["6a3f66", "80496c", "9a5870", "b86d74", "d98c7c"], ["c98a8e", "eab49a", "ffe0b4"], 0.22, 71, sharp=0.75)
    far.haze("d08a78", 56, 0.8)
    far.save("dawn_far")
    mid = Layer(100)
    line = ground_line(mid, 74, 18, 65)
    sand = ["4a2c4c", "643a56", "844e60", "a86a68", "cc8c72"]
    roofd = ["5c2a44", "7e3a4c", "a85450", "cf7a58"]
    x = 4
    while x < W - 26:
        b = int(line[(x + 5) % W]) + 5
        r = rng.random()
        if r < 0.32:
            tower(mid, x, b, int(rng.integers(8, 13)), int(rng.integers(26, 50)), sand, roofd if rng.random() < 0.8 else None, ["ffd98c", "fff3c4"], rng, flag="ffe0b4")
            x += 13
        elif r < 0.84:
            hw = int(rng.integers(12, 20))
            house(mid, x, b, hw, int(rng.integers(9, 15)), sand, roofd, ["ffd98c", "fff3c4"], rng)
            x += hw + 1
        else:
            x += 12
    fill_ground(mid, line, ["40264a", "523052", "6a3e5a", "a4646a"], 66)
    mid.haze("8a5068", 62, 0.7)
    mid.save("dawn_mid")
    near = Layer(84)
    line = ground_line(near, 58, 18, 68, (4, 10))
    for x in range(0, W, 9):
        if rng.random() < 0.6:
            pine(near, x, int(line[x]) + 3, int(rng.integers(10, 26)), ["241634", "30203e", "46304c", "6a4658"], rng=rng)
    fill_ground(near, line, ["1e1430", "2a1c3a", "382644", "68445a"], 69, 34)
    near.save("dawn_near")

    # EMBER (17-20 and GitHub Actions): a smoking volcano, black spires, rivers of lava.
    rng = np.random.default_rng(81)
    far = Layer(128)
    mountains(far, 74, 60, ["220c14", "30121a", "431a20", "5c2526", "7a352c"], None, 0, 91, sharp=1.3)
    # The volcano, twice across the strip.
    for cx, tall, half in ((170, 118, 96), (500, 92, 78)):
        n1, n2 = noise1(far.h, 9, rng), noise1(W, 70, rng)
        for x in range(cx - half, cx + half):
            u = abs(x - cx) / half
            crater = 9
            hgt = tall * (1 - u) ** 1.35 if abs(x - cx) > crater else tall * (1 - crater / half) ** 1.35 - 3 + abs(x - cx) * 0.4
            hgt += (n2[x % W] - 0.5) * 5
            for y in range(int(far.h - hgt), far.h):
                d = y - (far.h - hgt)
                side = (x - cx) - (n1[y] - 0.5) * 22
                v = 0.4 + 0.22 * np.clip(side / 10, -1, 1) + (rng.random() - 0.5) * 0.12 + (n2[(x * 2 + y) % W] - 0.5) * 0.5 - 0.1 * (y / far.h)
                if d < 1:
                    v += 0.2
                far.put(x, y, hexc(["1e0a12", "2c1018", "40181e", "5a2424", "7c3a2c"][int(np.clip(v * 5, 0, 4))]))
        # Lava streams wander down from the crater.
        for s in range(4):
            lx = cx + rng.uniform(-6, 6)
            drift = rng.uniform(-0.75, 0.75)
            y0 = int(far.h - tall * (1 - 9 / half) ** 1.35 + 2)
            for y in range(y0, y0 + int(rng.integers(34, 72))):
                if y >= far.h:
                    break
                lx += drift + rng.uniform(-0.6, 0.6)
                wdt = 2 if y < y0 + 26 else 1
                for q in range(wdt):
                    c = "ffd070" if y < y0 + 12 else "ff8c3a" if y < y0 + 34 else "d84a22"
                    far.put(int(lx) + q, y, hexc(c))
                    far.put(int(lx) + q, y, hexc(c), far.glow)
        for x in range(cx - 8, cx + 9):
            for q in range(2):
                y = int(far.h - tall * (1 - 9 / half) ** 1.35 + 1 + q - abs(x - cx) * 0.25)
                far.put(x, y, hexc("ffb050"))
                far.put(x, y, hexc("ffb050"), far.glow)
    far.haze("6a2620", 62, 0.8)
    far.save("ember_far")
    mid = Layer(100)
    line = ground_line(mid, 76, 24, 85, (7, 19))
    basalt = ["140a10", "1e0f16", "2c161c", "3e2024", "57302c"]
    x = 2
    while x < W - 20:
        b = int(line[(x + 5) % W]) + 5
        r = rng.random()
        if r < 0.4:
            # A basalt spire.
            h, w = int(rng.integers(22, 58)), int(rng.integers(9, 17))
            k = rng.uniform(-0.2, 0.2)
            for j in range(h):
                hw = w / 2 * (j / h) ** 0.7
                for dx in range(-int(hw), int(hw) + 1):
                    v = 0.35 + 0.45 * dx / (hw + 1) + (rng.random() - 0.5) * 0.15 - 0.15 * ((j + dx * 2) % 7 == 0)
                    mid.put(int(x + w / 2 + dx + (h - j) * k), b - h + j, hexc(basalt[int(np.clip(v * 5, 0, 4))]))
            x += w
        elif r < 0.75:
            tower(mid, x, b, int(rng.integers(8, 13)), int(rng.integers(24, 46)), basalt, ["1c0c14", "30141c", "4c2022", "6c302a"], ["ff7a3a", "ffc060"], rng, flag="ff7a3a")
            x += 14
        else:
            x += 10
    fill_ground(mid, line, ["12080e", "1a0c12", "261218", "4c2622"], 86)
    mid.haze("4a1c1c", 62, 0.75)
    mid.save("ember_mid")
    near = Layer(84)
    line = ground_line(near, 58, 22, 88, (8, 26))
    fill_ground(near, line, ["0c060a", "12080d", "1a0c12", "38191a"], 89, 26)
    for x in range(10, W, 64):
        dead_tree(near, x + int(rng.integers(0, 30)), int(line[x]) + 5, int(rng.integers(24, 42)), "0c060a", "2a1214", rng)
    # Molten cracks.
    for s in range(26):
        cx, cy = rng.integers(0, W), 0
        cy = int(line[cx]) + int(rng.integers(6, 22))
        for k in range(int(rng.integers(6, 18))):
            c = "ff8c3a" if k % 5 else "ffc864"
            near.put(cx + k, cy, hexc(c))
            near.put(cx + k, cy, hexc(c), near.glow)
            cy += int(rng.integers(-1, 2))
    near.save("ember_near")
    dungeon()


def stones(h, w, rng, rows=(9, 15), widths=(14, 32), bevel=2.6):
    """A tileable wall of uneven dressed stones. Returns (height map, stone id, joint mask)."""
    H, ident, joint = np.zeros((h, w)), np.zeros((h, w), int), np.zeros((h, w), bool)
    y, k = 0, 1
    warp = fbm(h, w, 12, 12, rng, 2) - 0.5
    while y < h:
        rh = int(rng.integers(*rows))
        if h - y - rh < rows[0]:
            rh = h - y
        x0 = int(rng.integers(0, w))
        x = 0
        while x < w:
            sw = int(rng.integers(*widths))
            if w - x - sw < widths[0]:
                sw = w - x
            tilt = rng.uniform(-0.5, 0.5, 2)
            lift = rng.uniform(0.0, 0.6)
            for j in range(rh):
                for i in range(sw):
                    yy, xx = y + j, (x0 + x + i) % w
                    edge = min(i, j, sw - 1 - i - 0.0, rh - 1 - j) + warp[yy, xx] * 1.2
                    corner = min(i, sw - 1 - i) + min(j, rh - 1 - j)
                    if min(i, j) == 0 or corner < 2:
                        joint[yy, xx] = True
                        continue
                    H[yy, xx] = min(edge, bevel) + lift + tilt[0] * i / sw + tilt[1] * j / rh
                    ident[yy, xx] = k
            x += sw
            k += 1
        y += rh
    return H, ident, joint


def normals(H):
    gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) * 0.5
    gy = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) * 0.5
    n = np.stack([-gx, -gy, np.full_like(H, 1.0)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def dungeon():
    """Trials and riddles: a far vaulted wall, and nearer pillars with arches you look through."""
    rng = np.random.default_rng(101)
    far = Layer(272, 320)
    H, ident, joint = stones(272, 320, rng, (10, 16), (18, 36))
    n = normals(H)
    tone = rng.random(ident.max() + 1)
    v = 0.4 + (n[..., 0] * -0.25 + n[..., 1] * -0.4) + (tone[ident] - 0.5) * 0.3 + (fbm(272, 320, 30, 34, rng, 2) - 0.5) * 0.35
    v = np.where(joint, 0.02, v)
    far.fill_mask(np.ones((272, 320), bool), ramp(v, ["0e0b18", "161224", "1f1930", "2a223f", "383050"], 0.6))
    # Blind arches with a barred, moonlit window in each.
    for cx in (80, 240):
        for y in range(70, 190):
            hw = 17 if y > 90 else int(np.sqrt(max(0, 17 ** 2 - (90 - y) ** 2 * 0.72)))
            for dx in range(-hw - 3, hw + 4):
                x = cx + dx
                if abs(dx) > hw:
                    if hw > 2:
                        far.put(x, y, hexc("453b60" if dx > 0 else "2c2442"))
                elif dx % 8 == 0 or y % 24 == 0:
                    far.put(x, y, hexc("14101f"))
                else:
                    t = (y - 70) / 120
                    c = "3c4a86" if (t + BAYER[y % 4, x % 4] * 0.25) < 0.4 else "2e3868" if (t + BAYER[y % 4, x % 4] * 0.25) < 0.75 else "232a50"
                    far.put(x, y, hexc(c))
                    far.put(x, y, (*hexc(c),), far.glow)
    far.save("dungeon_far")
    near = Layer(272, 176)
    H, ident, joint = stones(272, 176, rng, (9, 14), (12, 24))
    n = normals(H)
    tone = rng.random(ident.max() + 1)
    Y, X = np.mgrid[0:272, 0:176]
    cx = 88
    half = 62
    spring = 96
    arch = np.where(Y > spring, half, np.sqrt(np.clip(half ** 2 - ((spring - Y) * 1.02) ** 2, 0, None)))
    dist = np.abs(X - cx) - arch
    solid = dist > 0
    ring = solid & (dist < 7) & (Y < 272)
    d2 = np.hypot(X - cx, np.minimum(0, (Y - spring) * 1.02)) - half
    ring = (d2 > 0) & (d2 < 8)
    v = 0.42 + (n[..., 0] * -0.3 + n[..., 1] * -0.4) + (tone[ident] - 0.5) * 0.25 + (fbm(272, 176, 34, 22, rng, 2) - 0.5) * 0.3
    v = np.where(joint, 0.05, v)
    # The pillar reads round: lit in the middle right, falling off at both edges.
    v += np.where(Y > spring, 0.28 * np.cos((np.abs(X - cx) - 75) / 14 * 1.4) - 0.16, 0)
    ang = np.arctan2(np.minimum(0, Y - spring) * 1.02, X - cx)
    vous = np.where(Y > spring, (Y // 11) % 2 * 0.0 + (Y % 11 == 0) * -0.5, ((np.abs(ang) * half) % 13 < 1.2) * -0.5)
    v = np.where(ring, 0.62 + vous + np.where(d2 < 1.2, -0.35, 0) + np.where(d2 > 6.8, -0.3, 0), v)
    near.fill_mask((d2 > 0), ramp(v, ["0c0915", "171226", "241c38", "352b4e", "4a3e68", "62548a"], 0.6))
    # Capitals where the arch springs.
    for y in range(spring - 4, spring + 5):
        e = 3 if y in (spring - 4, spring - 3) else 2 if y < spring + 2 else 1
        for x in range(176):
            if abs(x - cx) > half - e:
                near.put(x, y, hexc("6c5e94" if y == spring - 4 else "4a3e68" if y < spring + 3 else "241c38"))
    near.save("dungeon_near")


# --- Island stone ---------------------------------------------------------------------------------

WALL = 256
BIOMES = {
    # wall ramp (dark -> light), joints, turf ramp, blade colours, soil ramp, accent flowers
    "dusk": (["17131f", "231d2b", "312937", "423847", "56495a", "6d5d6c"], ["1d3a33", "2c5445", "3f7257", "5f9a6c", "93c47d"], ["211822", "33242c", "4a3436"], ["e07a3d", "c9b6ff"]),
    "aurora": (["101a2a", "182638", "24364a", "33495e", "476176", "638294"], ["3d7088", "6aa6b8", "9fd3da", "d2f1ee", "ffffff"], ["15202e", "20303e", "304452"], ["7ec8ff", "c9b6ff"]),
    "storm": (["121419", "1b1e25", "272b33", "363b44", "484e58", "606772"], ["1d2c28", "2b3f35", "3f5744", "5a7353", "82946a"], ["15161a", "222226", "323034"], ["8d8fbf", "4a4744"]),
    "dawn": (["2e1c30", "452a3c", "603c48", "805554", "a37463", "c79a7a"], ["3a4a34", "5c6b3c", "879045", "b9b456", "ecd97c"], ["34202e", "4c2e36", "6a4440"], ["ff8f8f", "fff0c0"]),
    "ember": (["120a0e", "1d1014", "2b181b", "3c2224", "52302e", "6e443a"], ["2a1a1c", "40282a", "5c3c38", "80594c", "a88068"], ["160b0e", "241214", "38191a"], ["ff8c3a", "ffc864"]),
    "dungeon": (["14101c", "1f192a", "2d253a", "3f344d", "544763", "6f6080"], ["2d2738", "433a50", "5c5069", "7c6d88", "a393ac"], ["14101c", "1f192a", "2d253a"], ["7ec8ff", "e0b15a"]),
}
CAP_UP = 6      # rows of turf blades above the walking line
CAP_H = 34
ATLAS_W, ATLAS_H = 304, 352


def island_atlas():
    """One atlas per biome with the same layout, plus one normal atlas for all of them:
    (0,0) 256x256 wall; (256,0) 16x256 left corner stones; (272,0) 16x256 right corner stones;
    (0,256) 256x34 turf cap; (0,292)/(16,292) 12x34 cap ends; (32,292)... wall ornaments."""
    rng = np.random.default_rng(7)
    H, ident, joint = stones(WALL, WALL, rng, (10, 17), (15, 34))
    rough = fbm(WALL, WALL, 34, 34, rng, 3)
    H = H + (rough - 0.5) * 1.6
    # Cracks: random walks cut into the height map.
    crack = np.zeros((WALL, WALL), bool)
    for _ in range(34):
        x, y = rng.integers(0, WALL, 2)
        for _k in range(int(rng.integers(5, 17))):
            crack[y % WALL, x % WALL] = True
            x += int(rng.integers(-1, 2))
            y += 1
    H = np.where(crack, H - 1.6, H)
    N = normals(H * 0.8)
    tone = rng.random(ident.max() + 1)
    tone[0] = 0.5
    base = 0.42 + (N[..., 0] * -0.22 + N[..., 1] * -0.42) + (tone[ident] - 0.5) * 0.24 + (rough - 0.5) * 0.5
    base = np.where(joint, 0.03, base)
    base = np.where(crack, base - 0.22, base)
    moss_n = fbm(WALL, WALL, 12, 12, rng, 3)
    moss = (moss_n > 0.6) & ~joint & ((N[..., 1] < 0.05) | (moss_n > 0.68))

    norm = np.zeros((ATLAS_H, ATLAS_W, 4))
    norm[..., 0:2] = 128
    norm[..., 3] = 255

    def put_norm(x, y, n, emis=None):
        h, w = n.shape[:2]
        norm[y:y + h, x:x + w, 0] = np.round((n[..., 0] * 0.5 + 0.5) * 255)
        norm[y:y + h, x:x + w, 1] = np.round((n[..., 1] * 0.5 + 0.5) * 255)
        if emis is not None:
            norm[y:y + h, x:x + w, 2] = np.maximum(norm[y:y + h, x:x + w, 2], emis * 255)

    put_norm(0, 0, N)
    # Corner stones: alternating long and short quoins.
    qh, qmask = np.zeros((WALL, 16)), np.zeros((WALL, 16), bool)
    y, k = 0, 0
    qt = np.zeros((WALL, 16))
    while y < WALL:
        rh = 16
        qw = 15 if k % 2 == 0 else 10
        t = rng.random()
        for j in range(rh):
            for i in range(qw):
                e = min(j, rh - 1 - j, qw - 1 - i, i + 2)
                if j == 0 or i == qw - 1:
                    qh[y + j, i] = 0
                else:
                    qh[y + j, i] = min(e, 3) + 1.2
                qt[y + j, i] = t
                qmask[y + j, i] = True
        y += rh
        k += 1
    qh += (fbm(WALL, 16, 32, 3, rng, 2) - 0.5) * 1.4
    qn = normals(qh)
    qv = 0.56 + (qn[..., 0] * -0.2 + qn[..., 1] * -0.4) + (qt - 0.5) * 0.14
    qv = np.where(qh < 0.7, 0.05, qv)
    qnr = qn[:, ::-1].copy()
    qnr[..., 0] *= -1
    put_norm(256, 0, qn)
    put_norm(272, 0, qnr)

    # Turf cap, shared shapes: blades above the line, a thick sod, drips, soil with roots and pebbles.
    cy, cx = np.mgrid[0:CAP_H, 0:WALL]
    drip = (noise1(WALL, 40, rng) * 7 + noise1(WALL, 96, rng) * 5).astype(int)
    sod = CAP_UP + 4 + drip                    # turf reaches down to here
    soil = CAP_UP + 13 + (noise1(WALL, 34, rng) * 9).astype(int)
    blades = np.zeros((CAP_H, WALL), int)      # 1..: which blade shade
    x = 0
    while x < WALL:
        h = int(rng.choice([1, 1, 2, 2, 3, 4]))
        for j in range(h):
            blades[CAP_UP - 1 - j, (x + (1 if j > 2 else 0)) % WALL] = 1 + (j == h - 1)
        x += int(rng.integers(1, 4))
    cap_n = np.zeros((CAP_H, WALL, 3))
    cap_n[..., 1] = np.where(cy < CAP_UP + 3, -0.8, -0.1)
    cap_n[..., 2] = 0.6
    put_norm(0, 256, cap_n)
    for ex in (0, 16):
        put_norm(ex, 292, cap_n[:, :12])
    turf_n = fbm(CAP_H, WALL, 10, 70, rng, 2)
    peb = rng.random((CAP_H, WALL))

    orn, orn_n, orn_e = ornaments(rng)

    for name, (wall, turf, dirt, accents) in BIOMES.items():
        a = np.zeros((ATLAS_H, ATLAS_W, 4))
        a[..., 3] = 0
        rgb = ramp(base, wall, 0.55)
        if name == "ember":
            # Molten seams between some of the stones.
            hot = joint & (fbm(WALL, WALL, 9, 9, np.random.default_rng(5), 2) > 0.62)
            rgb[hot] = hexc("d8541f")
            hotter = hot & (fbm(WALL, WALL, 20, 20, np.random.default_rng(6), 2) > 0.55)
            rgb[hotter] = hexc("ffb04a")
            emb = hot
        elif name != "dungeon":
            mv = np.clip(0.25 + (moss_n - 0.6) * 3 + N[..., 1] * -0.5, 0, 1)
            mossc = turf[:3] if name != "aurora" else ["33586c", "5f97aa", "a6d6dc"]
            keep = moss if name != "dawn" else moss & (moss_n > 0.7)
            rgb[keep] = ramp(mv, mossc, 0.7)[keep]
        a[:WALL, :WALL, :3] = rgb
        a[:WALL, :WALL, 3] = 255
        if name == "ember":
            save("stone_ember_hot", np.dstack([np.where(emb[..., None], rgb, 0), np.where(emb, 255, 0)]))
        q = ramp(qv, wall, 0.55)
        a[:WALL, 256:272, :3] = q
        a[:WALL, 256:272, 3] = np.where(qmask, 255, 0)
        a[:WALL, 272:288, :3] = np.clip(ramp(qv - 0.14, wall, 0.55), 0, 255)[:, ::-1]
        a[:WALL, 272:288, 3] = np.where(qmask, 255, 0)[:, ::-1]
        # Cap.
        c = np.zeros((CAP_H, WALL, 4))
        sm = (cy >= CAP_UP) & (cy < soil)
        d = cy - CAP_UP
        sv = 0.75 - d / 26 + (turf_n - 0.5) * 0.7
        c[sm, :3] = ramp(sv, dirt, 0.7)[sm]
        pebm = sm & (peb > 0.965)
        c[pebm, :3] = hexc(wall[4])
        c[sm, 3] = 255
        edge = (cy >= soil) & (cy < soil + 2)
        c[edge] = (*hexc(wall[0]), 170)
        if name != "dungeon":
            tm = (cy >= CAP_UP) & (cy < sod)
            tv = 0.92 - (cy - CAP_UP) / np.maximum(sod - CAP_UP, 1) * 0.85 + (turf_n - 0.5) * 0.55
            tv = np.where(cy == CAP_UP, np.maximum(tv, 0.8), tv)
            c[tm, :3] = ramp(tv, turf, 0.6)[tm]
            c[tm, 3] = 255
            under = (cy == sod)
            c[under] = (*hexc(dirt[0]), 255)
            for s in (1, 2):
                bm = blades == s
                c[bm] = (*hexc(turf[2 + s] if name != "ember" else turf[1 + s]), 255)
            # Flowers.
            frng = np.random.default_rng(len(name))
            for _ in range(9):
                fx, fc = int(frng.integers(4, WALL - 4)), hexc(accents[int(frng.integers(2))])
                c[CAP_UP - 3, fx] = (*fc, 255)
                c[CAP_UP - 4, fx + 1] = (*fc, 255)
                c[CAP_UP - 3, fx + 2] = (*fc, 255)
                c[CAP_UP - 2, fx + 1] = (*hexc(turf[3]), 255)
                c[CAP_UP - 1, fx + 1] = (*hexc(turf[2]), 255)
        else:
            # Dungeon: worn flagstones instead of turf, with a carved nosing.
            j = np.zeros(WALL, int)
            x = 0
            frng = np.random.default_rng(12)
            tones = np.zeros(WALL)
            while x < WALL:
                w = int(frng.integers(18, 34))
                if WALL - x - w < 16:
                    w = WALL - x
                j[x] = 1
                tones[x:x + w] = frng.uniform(-0.1, 0.1)
                x += w
            for y in range(CAP_UP, CAP_UP + 11):
                k = y - CAP_UP
                v = (0.95 if k == 0 else 0.72 if k < 3 else 0.55 if k < 7 else 0.3 if k < 9 else 0.05) + tones + (turf_n[y] - 0.5) * 0.4
                row = ramp(v[None, :], wall, 0.4)[0]
                row = np.where((j[:, None] == 1) & (k < 9), hexc(wall[0]), row)
                c[y, :, :3], c[y, :, 3] = row, 255
        a[256:256 + CAP_H, :WALL] = c
        # Rounded ends of the cap: the sod folds over the corner.
        for ex, flip in ((0, False), (16, True)):
            e = c[:, 40:52].copy()
            for i in range(12):
                fall = max(0, int(round(5.0 * (1 - i / 5.0) ** 2))) if i < 5 else 0
                if name == "dungeon":
                    fall = 1 if i == 0 else 0
                extra = max(0, 9 - i * 2) if name != "dungeon" else 0
                col = c[:, 40 + i].copy()
                new = np.zeros_like(col)
                new[fall:] = col[:CAP_H - fall]
                if i < 5:
                    new[:CAP_UP + fall] = 0
                for y in range(CAP_UP + fall, min(CAP_H, CAP_UP + fall + 4 + extra + 4)):
                    if name != "dungeon":
                        v = 0.95 - (y - CAP_UP - fall) / (8 + extra) * 0.8 + (0.1 if not flip else -0.18)
                        new[y] = (*ramp(np.array([[v]]), turf, 0)[0, 0], 255)
                e[:, i] = new
            a[292:292 + CAP_H, ex:ex + 12] = e if not flip else e[:, ::-1]
        # Wall ornaments, tinted with this biome's stone.
        ox = 32
        for (v, mask, glowc), n, em in zip(orn, orn_n, orn_e):
            h, w = v.shape
            o = np.dstack([ramp(v, wall, 0.5), np.where(mask, 255, 0)])
            o[em > 0, :3] = glowc[em > 0]
            a[292:292 + h, ox:ox + w] = o
            put_norm(ox, 292, n, em)
            ox += w + 2
        if name == "ember":
            pass
        save("stone_" + name, a)
    save("stone_n", norm)


def ornaments(rng):
    """Things set into the walls: a shrine niche with a candle, a carved commit graph, an iron ring
    with a chain. Returns value maps, normals and which pixels glow."""
    out, ns, es = [], [], []
    # Candle niche, 22x34.
    h, w = 34, 22
    v, m, g, e = np.zeros((h, w)), np.zeros((h, w), bool), np.zeros((h, w, 3)), np.zeros((h, w))
    H = np.zeros((h, w))
    for y in range(h):
        for x in range(w):
            dx = abs(x - 10.5)
            r = np.hypot(dx, min(0, y - 11))
            if r < 7.5 and y < 28:
                m[y, x], v[y, x] = True, 0.02 + 0.1 * (y > 22)
                H[y, x] = 0
            elif r < 10.8 and y < 30:
                m[y, x] = True
                seam = (y % 7 == 0) if y > 11 else (int(np.degrees(np.arctan2(11 - y, x - 10.5))) % 30 < 7)
                v[y, x] = 0.78 - 0.35 * seam - (0.3 if r > 9.9 else 0)
                H[y, x] = 2.5
            elif 28 <= y < 33 and dx < 11:
                m[y, x] = True
                v[y, x] = 0.95 if y == 28 else 0.7 if y < 31 else 0.35
                H[y, x] = 4 - (y - 28) * 0.4
    for y in range(20, 28):
        for x in (10, 11):
            v[y, x] = 1.0
            g[y, x], e[y, x] = hexc("e7d7b1" if x == 10 else "b89c78"), 0.35
    for x in (7, 8, 14):
        for y in range(24 if x != 14 else 25, 28):
            g[y, x], e[y, x] = hexc("c9b48c"), 0.3
    out.append((v, m, g)), ns.append(normals(H)), es.append(e)
    # Carved commit graph, 40x30: a main line with one branch that merges back.
    h, w = 30, 40
    v, m, g, e = np.zeros((h, w)), np.zeros((h, w), bool), np.zeros((h, w, 3)), np.zeros((h, w))
    m[:] = True
    m[0, 0] = m[0, -1] = m[-1, 0] = m[-1, -1] = False
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    v[:] = 0.6
    v[edge == 0] = 0.05
    v[(edge == 1)] = 0.85
    v[(edge == 2)] = 0.4
    v += (fbm(h, w, 6, 8, rng, 2) - 0.5) * 0.3 * (edge > 2)
    H = np.minimum(edge, 2).astype(float)
    teal, pale = hexc("3fa79c"), hexc("9ff0e2")
    line = [(x, 20) for x in range(6, 34)] + [(12 + i, 20 - i) for i in range(1, 10)] + [(x, 11) for x in range(21, 26)] + [(25 + i, 11 + i) for i in range(1, 9)]
    for x, y in line:
        g[y, x], e[y, x], H[y, x] = teal, 0.6, 1
        v[y + 1, x] = 0.12
    for x, y in ((7, 20), (13, 20), (22, 11), (32, 20)):
        for j in range(-2, 3):
            for i in range(-2, 3):
                if abs(i) + abs(j) < 4:
                    g[y + j, x + i], e[y + j, x + i] = pale if abs(i) + abs(j) < 2 else teal, 0.8
    out.append((v, m, g)), ns.append(normals(H)), es.append(e)
    # Iron ring and chain, 12x34.
    h, w = 34, 12
    v, m, g, e = np.zeros((h, w)), np.zeros((h, w), bool), np.zeros((h, w, 3)), np.zeros((h, w))
    for y in range(0, 5):
        for x in range(3, 9):
            m[y, x], v[y, x] = True, 0.8 if y == 0 or x == 3 else 0.35
    for k in range(5):
        y0 = 5 + k * 5
        for j in range(5):
            for x in ((4, 7) if k % 2 == 0 else (5, 6)):
                if j in (0, 4) and k % 2 == 0:
                    for q in range(4, 8):
                        m[y0 + j, q], v[y0 + j, q] = True, 0.6
                m[y0 + j, x], v[y0 + j, x] = True, 0.9 if x < 6 else 0.4
    out.append((v, m, g)), ns.append(normals(np.where(m, 2.0, 0))), es.append(e)
    return out, ns, es


# --- Spell-built slabs ----------------------------------------------------------------------------

def slabs():
    """The stones a spell sets in the air, 16 wide and tileable: 4 body variants, then a left and a
    right end; row 0 the stone, row 1 the inlay (white, tinted with the command's colour)."""
    rng = np.random.default_rng(17)
    cw, ch = 16, 20       # 8 rows of slab, then the broken rock hanging under it
    cols = ["15121f", "262035", "3d3550", "5a4f70", "7f7396", "b3a8c4"]
    a = np.zeros((ch * 2, cw * 6, 4))
    for k in range(6):
        hang = np.array([3 + 5 * abs(np.sin(i * 0.42 + k * 1.7)) * (0.5 + 0.5 * rng.random()) for i in range(cw)])
        if k == 4:
            hang *= np.clip(np.arange(cw) / 9.0, 0.1, 1)
        if k == 5:
            hang *= np.clip((15 - np.arange(cw)) / 9.0, 0.1, 1)
        for x in range(cw):
            for y in range(ch):
                d = y - 8
                if d >= hang[x]:
                    continue
                if y < 8:
                    v = [0.95, 0.72, 0.5, 0.5, 0.5, 0.44, 0.34, 0.12][y] + (rng.random() - 0.5) * 0.12
                    if (x == 0 and k not in (4,)) and y > 0:
                        v -= 0.25          # seam
                    if x == 1 and y > 0:
                        v += 0.1
                    if (k == 4 and x == 0) or (k == 5 and x == 15):
                        v = 0.05 if y > 0 else 0.5
                else:
                    v = 0.42 - d * 0.05 + (0.18 if (x + d * 2 + k) % 6 < 2 else 0) + (rng.random() - 0.5) * 0.15
                    if d + 1 >= hang[x]:
                        v = 0.02
                a[y, k * cw + x, :3] = ramp(np.array([[v]]), cols, 0)[0, 0]
                a[y, k * cw + x, 3] = 255
        # Inlay: a line of light under the lip, with a rune in the middle of each stone.
        for x in range(cw):
            if not ((k == 4 and x < 2) or (k == 5 and x > 13)):
                a[ch, k * cw + x] = (255, 255, 255, 255)
                a[ch + 1, k * cw + x] = (255, 255, 255, 120)
        runes = [["X.X", ".X.", "X.X"], ["XX.", "X.X", ".XX"], [".X.", "XXX", ".X."], ["X..", "XX.", "X.X"], ["X.X", "XXX", "..X"], [".XX", "X..", ".XX"]][k]
        for j, row in enumerate(runes):
            for i, ch2 in enumerate(row):
                if ch2 == "X":
                    a[ch + 3 + j, k * cw + 7 + i] = (255, 255, 255, 230)
        a[ch + 4, k * cw + 4] = a[ch + 4, k * cw + 12] = (255, 255, 255, 130)
    save("slab", a)


def lights():
    """Soft round light in dithered rings (white, alpha = strength) and a puffy cloud set."""
    n = 128
    y, x = np.mgrid[0:n, 0:n]
    r = np.hypot(x - 63.5, y - 63.5) / 64
    v = np.clip(1 - r, 0, 1) ** 1.8
    a = np.zeros((n, n, 4))
    a[..., :3] = 255
    a[..., 3] = v * 255
    save("glow", a)
    rng = np.random.default_rng(23)
    c = np.zeros((4 * 36, 128, 4))
    for k in range(4):
        H = np.zeros((36, 128))
        yy, xx = np.mgrid[0:36, 0:128]
        for _ in range(16):
            t = rng.uniform(-1, 1)
            cx, rad = 64 + t * 46, rng.uniform(5, 13) * (1 - abs(t) * 0.55)
            cyy = 25 - rad * 0.55
            d = 1 - ((xx - cx) ** 2 / (rad * 1.45) ** 2 + (yy - cyy) ** 2 / rad ** 2)
            H = np.maximum(H, np.sqrt(np.clip(d, 0, None)) * rad)
        m = (H > 0) & (yy < 27)
        nn = normals(H)
        v = np.clip(0.5 - nn[..., 1] * 0.45 + nn[..., 0] * 0.2, 0, 1) * np.clip(1.15 - (yy - 12) / 24, 0.3, 1)
        g = ramp(v, ["707070", "949494", "b8b8b8", "dcdcdc", "ffffff"], 0.7)
        c[k * 36:(k + 1) * 36, :, :3] = g
        c[k * 36:(k + 1) * 36, :, 3] = np.where(m, 255, 0)
    save("clouds", c)


def moon():
    """The moon, lit from the upper right, with maria and rayed craters; tinted per mood in game."""
    n = 40
    rng = np.random.default_rng(31)
    y, x = np.mgrid[0:n, 0:n] - (n - 1) / 2
    r = np.hypot(x, y)
    R = 15.5
    z = np.sqrt(np.clip(R ** 2 - r ** 2, 0, None)) / R
    v = 0.5 + 0.42 * (x / R * 0.55 - y / R * 0.45 + z * 0.55)
    v -= np.clip(fbm(n, n, 5, 5, rng, 2) - 0.52, 0, 1) * 1.3
    for cx, cy, cr in ((-5, 3, 3.2), (4, -5, 2.4), (6, 5, 2.0), (-2, -8, 1.8), (-9, -3, 1.6), (1, 9, 1.7)):
        d = np.hypot(x - cx, y - cy)
        v = np.where(d < cr, v - 0.16, v)
        v = np.where((d >= cr) & (d < cr + 1) & (x - cx < 0) , v + 0.12, v)
    a = np.zeros((n, n, 4))
    a[..., :3] = ramp(v, ["6e6484", "9c90a8", "c9bcbc", "e8dcc4", "fbf4dc", "ffffff"], 0.6)
    a[..., 3] = np.where(r <= R, 255, 0)
    save("moon", a)


def prop_sheets():
    """Six small things to stand on the islands, one 24x24 cell each, drawn to suit each biome."""
    yy, xx = np.mgrid[0:24, 0:24]

    def cell(H, cols, m=None, bias=0.0, outline=True):
        c = np.zeros((24, 24, 4))
        m = H > 0 if m is None else m
        n = normals(np.where(m, H, 0))
        v = 0.45 + n[..., 0] * 0.28 - n[..., 1] * 0.5 + bias
        c[m, :3] = ramp(v, cols, 0.5)[m]
        c[m, 3] = 255
        if outline:
            rim = np.zeros_like(m)
            for ax, s in ((0, 1), (0, -1), (1, 1), (1, -1)):
                rim |= np.roll(m, s, ax)
            rim &= ~m
            rim[23] = rim[0] = False
            c[rim] = (*(hexc(cols[0]) * 0.55), 255)
        return c

    def blobs(bs):
        H = np.zeros((24, 24))
        for cx, cy, r in bs:
            H = np.maximum(H, np.sqrt(np.clip(r * r - (xx - cx) ** 2 - (yy - cy) ** 2, 0, None)))
        return H

    def crystal(cols, shards, glow=False):
        c = np.zeros((24, 24, 4))
        for x0, h, w, lean in shards:
            for j in range(h):
                t = j / h
                hw = w * min(1, t * 2.6 + 0.12) / 2
                mid = x0 + lean * (1 - t)
                for x in range(int(np.floor(mid - hw)), int(np.ceil(mid + hw)) + 1):
                    y = 23 - h + 1 + j
                    if 0 <= x < 24 and 0 <= y < 24:
                        u = (x - mid) / max(hw, 0.5)
                        k = 0 if abs(u) > 0.95 else 4 if 0.05 < u < 0.4 else 3 if u >= 0.4 else 2 if u > -0.4 else 1
                        c[y, x] = (*hexc(cols[k]), 255)
        return c

    def barrel(wood):
        c = np.zeros((24, 24, 4))
        for y in range(10, 24):
            hw = 5 + (1 if 12 < y < 21 else 0)
            for x in range(12 - hw, 12 + hw):
                u = (x - 12 + hw) / (2 * hw)
                v = 0.2 + 0.75 * np.sin(u * 2.4) - 0.2 * ((x - 12) % 4 == 0)
                if y in (12, 20):
                    c[y, x] = (*hexc("3a3a44" if u < 0.6 else "7a7a88"), 255)
                else:
                    c[y, x] = (*ramp(np.array([[v]]), wood, 0)[0, 0], 255)
                if y == 10 or x in (12 - hw, 11 + hw) or y == 23:
                    c[y, x] = (*(hexc(wood[0]) * 0.6), 255)
        return c

    def mush(cap, stem, spots):
        c = np.zeros((24, 24, 4))
        for cx, top, r in ((10, 11, 6), (17, 17, 3)):
            for y in range(top + 3, 24):
                for x in range(cx - 1, cx + 2):
                    c[y, x] = (*hexc(stem[0 if x < cx else 1]), 255)
            for y in range(top - 1, top + 5):
                hw = int(r * np.sqrt(max(0.0, 1 - ((top + 4 - y) / 6) ** 2)))
                for x in range(cx - hw, cx + hw + 1):
                    v = 0.75 - (y - top) / 7 + (x - cx) / r * 0.2
                    c[y, x] = (*ramp(np.array([[v]]), cap, 0)[0, 0], 255)
            for sx, sy in ((-2, 1), (2, 0), (0, 3), (4, 3)):
                if abs(sx) < r - 1:
                    c[top + sy, cx + sx] = (*hexc(spots), 255)
        return c

    def fern(cols):
        c = np.zeros((24, 24, 4))
        for a in (-1.25, -0.8, -0.35, 0.1, 0.5, 0.95, 1.3):
            ln = 13 - abs(a) * 3
            for k in range(int(ln * 2)):
                t = k / (ln * 2)
                x = 12 + np.sin(a) * t * ln + a * t * t * 3
                y = 23 - np.cos(a) * t * ln * 1.15 + t * t * abs(a) * 7
                for s in (-1, 0, 1):
                    q = int(round(y + abs(s) * 1.0))
                    p = int(round(x + s * (1 - t) * 1.6))
                    if 0 <= p < 24 and 0 <= q < 24:
                        c[q, p] = (*hexc(cols[int(np.clip((0.3 + t * 0.6 + (0.2 if a > 0 else 0)) * len(cols), 0, len(cols) - 1))]), 255)
        return c

    def bones(col):
        c = np.zeros((24, 24, 4))
        art = ["...kkkkk........", "..kwwwwwk.......", ".kwwwwwwwk......", ".kwkkwkkwk......", ".kwkkwkkwk......", ".kswwkwwsk..kk..", "..kswwwsk..kwwk.", "..kwkwkwkkkkwsk.", "...kkkkkkwwwwk..", "........kkkkk..."]
        for j, row in enumerate(art):
            for i, ch in enumerate(row):
                if ch != ".":
                    c[14 + j, 4 + i] = (*hexc({"k": "17121f", "w": col, "s": "9c8c84"}[ch]), 255)
        return c

    wood = ["2c1c16", "4a3022", "6e4a32", "946848", "ba8c60"]
    bush = blobs([(7, 18, 5), (12, 15, 6), (17, 18, 5), (12, 20, 6)])
    leaf = fbm(24, 24, 9, 9, np.random.default_rng(3), 1)
    rockH = np.where(yy <= 23, blobs([(9, 23, 7), (16, 24, 6), (12, 21, 5)]) * 0.7, 0)
    rockH = np.where(rockH > 0, np.floor(rockH * 1.2 + leaf * 2.0) * 0.9 + 0.4, 0)
    ice = ["12344e", "2f6f92", "66b4cc", "a8e4ea", "f4ffff"]
    obs = ["0c070c", "231018", "4a1c22", "8a3426", "ff9a4a"]
    amy = ["1d1238", "46307a", "7a58b8", "b492e6", "f0e0ff"]
    for name, (wall, turf, dirt, acc) in BIOMES.items():
        b = cell(bush + (leaf - 0.5) * 3 * (bush > 0), turf[:4] if name != "aurora" else ["1d4050", "2f6476", "6aa6b8", "d2f1ee"])
        r = cell(rockH, wall[1:])
        if name in ("aurora",):
            top = np.zeros((24, 24), bool)
            for x in range(24):
                ys = np.where(r[:, x, 3] > 0)[0]
                if len(ys) > 3:
                    r[ys[0]:ys[0] + 3, x] = (*hexc("e8fbfa"), 255)
        set_ = {
            "dusk": [b, r, mush(["5a1c1c", "8c2f28", "c4522a", "e88a50"], ["b8a288", "e7d7b1"], "f7ecd0"), fern(turf), barrel(wood), crystal(amy, [(8, 11, 4, -2), (13, 16, 5, 1), (17, 9, 4, 3)])],
            "aurora": [b, r, crystal(ice, [(8, 12, 4, -2), (13, 18, 5, 1), (18, 10, 4, 3)]), crystal(ice, [(10, 8, 4, -1), (15, 11, 4, 2)]), barrel(wood), r],
            "storm": [r, r, fern(["1d2c28", "2b3f35", "4c6248", "7c8a62"]), bones("cfc6b8"), barrel(["1c1814", "302820", "4a3e32", "685848", "887660"]), b],
            "dawn": [b, r, fern(["5c6b3c", "879045", "c9b456", "f4dc84"]), fern(["6a3e4a", "a85a5a", "e08a70", "ffc89a"]), barrel(wood), mush(["6a3e2a", "a86a3c", "d8a04c", "f4d07c"], ["c8b090", "f4e4c0"], "fff4d8")],
            "ember": [r, r, crystal(obs, [(8, 13, 5, -2), (14, 19, 6, 1), (19, 9, 4, 2)]), crystal(obs, [(10, 9, 5, -2), (16, 12, 5, 1)]), bones("b8a090"), r],
            "dungeon": [r, bones("d8ccb8"), barrel(["1e1520", "38262e", "56403e", "7a5e50", "a08468"]), crystal(amy, [(8, 11, 4, -2), (13, 16, 5, 1), (17, 9, 4, 3)]), barrel(["1e1520", "38262e", "56403e", "7a5e50", "a08468"]), mush(["1c3a5c", "2c6a94", "4fb0d0", "b0f0f4"], ["8a94b4", "c4d4ec"], "ffffff")],
        }[name]
        save("props_" + name, np.concatenate(set_, 1))


if __name__ == "__main__":
    which = sys.argv[1:] or ["backdrops", "island", "slabs", "lights", "props"]
    if "props" in which:
        prop_sheets()
        moon()
    if "backdrops" in which:
        backdrops()
    if "island" in which:
        island_atlas()
    if "slabs" in which:
        slabs()
    if "lights" in which:
        lights()
    print("wrote", len(os.listdir(OUT)), "files to", os.path.normpath(OUT))

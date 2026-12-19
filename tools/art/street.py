"""Outside: rain, steel, signs, vehicles and things you can hide behind."""
from kit import *
from pawn import wall


def dumpster():
    s = S("dumpster", 56, 28, 16)
    s.box(0, 0, 56, 28, 16, "3c7a5c", "285440")
    for x in (2, 28):
        s.bevel(x, -14, x + 25, 9, "4a8c6a")
        for k in range(4):
            s.r(x + 4 + k * 5, -12, x + 4 + k * 5, 7, "3a7256")
    s.r(1, 14, 54, 14, "4f9a74"); s.r(4, 19, 14, 24, "1e4032"); s.r(41, 19, 51, 24, "1e4032")
    s.text(20, 18, "CITY", "7fc09c")
    s.r(5, 26, 9, 28, OUT); s.r(46, 26, 50, 28, OUT)
    return s


def trash(i):
    s = S(f"trash{i}", 22, 14, 8)
    for x, y, q in [(0, -3, 12), (9, -5, 12), (6, 1, 11)][: 3 - i]:
        s.el(x, y, x + q, y + q, "2c2c3c", OUT); s.el(x + 2, y + 1, x + 6, y + 4, "4a4a60")
        s.r(x + q // 2, y - 1, x + q // 2 + 1, y, "5a5a72")
    return s


def phonebox():
    s = S("payphone", 20, 14, 30)
    s.box(0, 0, 20, 14, 30, "3f6f9c", "1c2c40")
    s.glow(1, -15, 18, -12, "bfeaff", .9)
    s.r(3, -10, 16, 11, "101822")
    s.frame(5, -8, 14, 4, "59657a"); s.r(6, -6, 7, 1, "14161f"); s.r(5, -7, 8, -6, "14161f"); s.r(5, 1, 8, 2, "14161f")
    for k in range(6):
        s.p(10 + (k % 3), -5 + (k // 3) * 2, "e8ecf2")
    s.glow(10, 0, 12, 0, "60ff90"); s.ln(7, 3, 9, 8, "8a94a4")
    return s


def lamp():
    s = S("lamp", 10, 8, 46, 14, shadow=False)
    s.soft(1, 4, 12, 9, (8, 5, 16, 90))
    s.r(1, 0, 8, 7, OUT); s.r(2, 1, 7, 6, "59566c"); s.r(2, 1, 7, 1, "8f8ca6")
    s.r(3, -42, 6, 2, OUT); s.r(4, -42, 5, 1, "6d6a82"); s.r(4, -42, 4, 1, "8f8ca6")
    s.r(3, -45, 20, -41, OUT); s.r(4, -44, 19, -42, "6d6a82"); s.r(4, -44, 19, -44, "8f8ca6")
    s.glow(11, -42, 18, -41, "ffe0a0")
    return s


def bollard():
    s = S("bollard", 9, 8, 10)
    s.r(1, -8, 7, 6, OUT); s.r(2, -7, 6, 5, "d8a028"); s.r(2, -4, 6, -2, "2a2230"); s.r(2, 1, 6, 3, "2a2230")
    s.r(2, -7, 2, 5, "f8d870"); s.el(1, -10, 7, -5, "e8b838", OUT)
    return s


def hydrant():
    s = S("hydrant", 13, 10, 12)
    s.r(3, -8, 9, 8, OUT); s.r(4, -7, 8, 7, "d83c3c"); s.r(1, -4, 11, 1, OUT); s.r(2, -3, 10, 0, "e85a50")
    s.el(3, -12, 9, -6, "e85a50", OUT); s.r(4, -7, 4, 7, "ff8a78"); s.p(6, -1, "f2ead6")
    return s


def newsbox(i):
    s = S(f"newsbox{i}", 15, 12, 18)
    c = ["d8483f", "3f7fb0"][i]
    s.box(0, 0, 15, 12, 18, c, tone(c, -1)); s.frame(2, -4, 12, 4, "e8e2d2"); s.r(3, -3, 11, -2, "3a3a48")
    s.r(3, 0, 7, 3, "9aa0a8"); s.r(9, 0, 11, 2, "9aa0a8")
    return s


def propane(gone=False):
    s = S("propane" + ("_x" if gone else ""), 36, 17, 20)
    if gone:
        s.r(0, 4, 35, 16, "14121a"); s.r(3, 2, 8, 12, "3a3840"); s.r(22, 6, 33, 9, "4a4650")
        return s
    s.box(0, 0, 36, 17, 20, "8f9aac", "2a2f3e")
    for row in range(2):
        for k in range(4):
            x, y = 2 + k * 8, -1 + row * 8
            s.r(x, y, x + 6, y + 6, OUT); s.r(x + 1, y + 1, x + 5, y + 5, "e8ecf0")
            s.r(x + 4, y + 1, x + 5, y + 5, "a8b4c4"); s.r(x + 2, y, x + 4, y, "d8483f")
    for x in range(1, 35, 4):
        s.r(x, -2, x, 14, "78849a")
    s.poly([(14, -18), (8, -8), (20, -8)], "f2c020", OUT); s.r(14, -15, 14, -12, OUT); s.p(14, -10, OUT)
    return s


def ac():
    s = S("ac", 32, 22, 10)
    s.box(0, 0, 32, 22, 10, "8a94a4", "5c6474")
    s.el(5, -8, 20, 8, "2a2f3e", OUT)
    for a in range(4):
        t = a * math.pi / 2 + .4
        s.ln(12, 0, round(12 + math.cos(t) * 6), round(math.sin(t) * 6), "6a7486", 2)
    s.el(11, -1, 14, 2, "c8d0dc")
    for y in range(-6, 9, 3):
        s.r(23, y, 29, y, "4a5262")
    return s


def pallets():
    s = S("pallets", 34, 26, 8)
    for z in (0, 4):
        s.box(0, 0, 34, 26, 4, "a8804c", "5c4028", z=z)
    for y in range(-6, 16, 5):
        s.r(1, y + 3, 32, y + 3, "5c4028")
    return s


def bench():
    s = S("bench", 44, 14, 8)
    s.box(0, 0, 44, 14, 6, "a8744a", "5c3a28")
    for y in (-2, 2):
        s.r(1, y, 42, y, "6a4430")
    s.r(0, -5, 2, 12, "3a3848"); s.r(41, -5, 43, 12, "3a3848")
    return s


def planter():
    s = S("planter", 44, 18, 8)
    s.box(0, 0, 44, 18, 8, "6a6478", "484256")
    s.r(3, -5, 40, 5, "2a1e24")
    for _ in range(70):
        x, y = s.rng.randint(3, 39), s.rng.randint(-9, 4)
        s.r(x, y, x + 1, y, s.rng.choice(["2f7a50", "3f945c", "235c42", "6ab46c"]))
    for _ in range(5):
        x, y = s.rng.randint(5, 38), s.rng.randint(-8, 2)
        s.r(x, y, x + 1, y + 1, s.rng.choice(["e0629a", "f2c83f"]))
    return s


# ------------------------------------------------------------------ signs and wall fittings
NEON_OWL = [
    "..X..............X..",
    "..XX............XX..",
    "..X.XXXXXXXXXXXX.X..",
    ".X................X.",
    "X...YYYY....YYYY...X",
    "X..Y....Y..Y....Y..X",
    "X..Y.ZZ.Y..Y.ZZ.Y..X",
    "X..Y.ZZ.Y..Y.ZZ.Y..X",
    "X..Y....Y..Y....Y..X",
    "X...YYYY.WW.YYYY...X",
    ".X.......WW.......X.",
    "..X......W.......X..",
    "...XXX........XXX...",
    "......XXXXXXXX......",
]
BIG = {
    "N": "X...X XX..X X.X.X X.X.X X..XX X...X X...X", "I": "XXX .X. .X. .X. .X. .X. XXX",
    "T": "XXXXX ..X.. ..X.. ..X.. ..X.. ..X.. ..X..", "E": "XXXX X... X... XXX. X... X... XXXX",
    "O": ".XXX. X...X X...X X...X X...X X...X .XXX.", "W": "X...X X...X X...X X.X.X X.X.X XX.XX X...X",
    "L": "X... X... X... X... X... X... XXXX", "C": ".XXX X... X... X... X... X... .XXX",
    "R": "XXX. X..X X..X XXX. X.X. X..X X..X", "P": "XXX. X..X X..X XXX. X... X... X...",
    "A": ".XX. X..X X..X XXXX X..X X..X X..X", "J": "...X ...X ...X ...X X..X X..X .XX.",
    "S": ".XXX X... X... .XX. ...X ...X XXX.", "&": ".XX.. X..X. .XX.. .X.X. X.X.. X..X. .XX.X",
    "H": "X..X X..X X..X XXXX X..X X..X X..X", "D": "XXX. X..X X..X X..X X..X X..X XXX.",
}


def neon(s, x, y, text, col, on):
    for ch in text:
        g = BIG[ch].split()
        for j, row in enumerate(g):
            for i, v in enumerate(row):
                if v == "X":
                    if on:
                        s.glow(x + i, y + j, x + i, y + j, col)
                    else:
                        s.p(x + i, y + j, tone(col, -4))
        x += len(g[0]) + 2
    return x


def owl_sign(on=True):
    s = wall("sign_owl" + ("" if on else "_off"), 148, 20)
    s.r(0, -19, 147, 0, OUT); s.r(1, -18, 146, -1, "241a36"); s.r(1, -18, 146, -18, "4a3868")
    pink, cyan = "ff4fa4", "52e8ff"
    put = s.glow if on else s.r
    for y in (-13, -10, -7):
        for a, b in [(4, 16), (130, 143)]:
            put(a, y, b, y, pink if on else "5a2a48")
    neon(s, 21, -13, "NITE", pink, on)
    pal = {"X": pink, "Y": "ffd84a", "Z": "ffffff", "W": "ffa040"}
    for j, row in enumerate(NEON_OWL):
        for i, v in enumerate(row):
            if v != ".":
                put(54 + i, -17 + j, 54 + i, -17 + j, pal[v] if on else tone(pal[v], -4))
    neon(s, 84, -13, "OWL", cyan, on)
    s.text(113, -12, "24H", "ff5a5a" if on else "5a2a30", e=on)
    return s


def pawn_sign(on=True):
    s = wall("sign_pawn" + ("" if on else "_off"), 178, 20)
    s.r(0, -19, 177, 0, OUT); s.r(1, -18, 176, -1, "2c1a1e"); s.r(1, -18, 176, -18, "6a4438"); s.r(1, -2, 176, -2, "6a4438")
    gold = "ffc24a" if on else "5a4420"
    put = s.glow if on else s.r
    x = neon(s, 12, -13, "CROWN", "ffc24a", on)
    rows = ["....g.....g....", "g...gg...gg...g", "gg..gg.g.gg..gg", "ggg.ggggggg.ggg", "ggggggggggggggg", "ggggggggggggggg", "g.r.g.c.c.g.r.g", "ggggggggggggggg"]
    pal = {"g": gold, "r": "ff5a6a" if on else "5a2430", "c": "9ff4ff" if on else "3a5058"}
    for j, row in enumerate(rows):
        for i, v in enumerate(row):
            if v != ".":
                put(x + 3 + i, -14 + j, x + 3 + i, -14 + j, pal[v])
    x = neon(s, x + 23, -13, "PAWN", "ffc24a", on)
    x = neon(s, x + 3, -13, "&", "ff5a6a", on)
    neon(s, x + 3, -13, "JEWELS", "ffc24a", on)
    return s


def open_sign(on=True):
    s = wall("sign_open" + ("" if on else "_off"), 22, 12)
    s.frame(0, -11, 21, 0, "1c1830")
    s.text(3, -8, "OPEN", "ff5a5a" if on else "5a2a30", e=on)
    (s.glow if on else s.r)(2, -2, 19, -2, "52a8ff" if on else "1c3050")
    return s


def camera(off=False):
    s = wall("camera" + ("_x" if off else ""), 13, 12)
    s.r(5, -11, 7, -7, "8a94a4")
    if off:
        s.r(3, -7, 9, -4, "3a3848"); s.ln(4, -3, 2, 0, "8a94a4"); s.glow(7, -5, 7, -5, "ffb040")
        return s
    s.box(1, -4, 11, 4, 4, "dfe4ec", "8a94a4"); s.el(4, -4, 8, 0, "14161f", OUT); s.glow(10, -6, 10, -6, "ff4040")
    return s


def extinguisher(used=False):
    s = wall("extinguisher" + ("_x" if used else ""), 9, 14)
    if used:
        s.r(3, -12, 5, -11, "8a94a4")
        return s
    s.r(1, -10, 7, 0, OUT); s.r(2, -9, 6, -1, "d8303c"); s.r(2, -9, 2, -1, "ff7a70"); s.r(3, -6, 5, -4, "f2ead6")
    s.r(2, -13, 6, -10, OUT); s.r(3, -12, 5, -11, "343848")
    return s


def alarm():
    s = wall("alarm_box", 11, 12)
    s.frame(0, -11, 10, -1, "e8ecf0"); s.r(3, -8, 7, -4, "d8303c"); s.p(5, -6, "ffd0d0")
    return s


def clock():
    s = wall("clock", 11, 16)
    s.el(0, -15, 10, -5, "f4efe2", OUT); s.ln(5, -10, 5, -13, OUT); s.ln(5, -10, 7, -9, OUT); s.p(5, -10, "d8303c")
    return s


def poster(i):
    s = wall(f"poster{i}", 13, 20)
    a, b = [("ee8a36", "f2c83f"), ("3f9fd6", "f0ece0"), ("e0629a", "8a5fc6"), ("2c6a5c", "f2ead6")][i]
    s.frame(0, -19, 12, -4, a); s.r(2, -17, 10, -15, b); s.el(3, -13, 9, -7, b); s.r(5, -11, 7, -9, a)
    return s


def wall_lamp():
    s = wall("walllamp", 9, 12)
    s.r(3, -11, 5, -8, "59566c"); s.poly([(1, -4), (2, -8), (6, -8), (7, -4)], "8a6a40", OUT); s.glow(2, -4, 6, -3, "ffe0a0")
    return s


def strip():
    """Ceiling tube, drawn over everything."""
    s = S("strip", 44, 4, 0, shadow=False)
    s.r(0, 0, 43, 3, OUT); s.glow(1, 1, 42, 2, "f0fff8")
    t = S("strip_off", 44, 4, 0, shadow=False)
    t.r(0, 0, 43, 3, OUT); t.r(1, 1, 42, 2, "59646c")
    return s


def detector():
    s = S("detector", 9, 7, 0, shadow=False)
    s.el(0, 0, 8, 6, "e8ecf0", OUT); s.el(2, 2, 6, 4, "b8c0cc"); s.glow(4, 3, 4, 3, "ff4040")
    return s


# ------------------------------------------------------------------ vehicles, facing east, seen from directly above
def car(name, L, W, col, cab, kind="car", stripe=None):
    s = S(name, L, W, 0, 7, shadow=False)
    hi, lo, vlo = tone(col, 1.4), tone(col, -1.5), tone(col, -2.8)
    glass, gl2 = "1d2a42", "5f86aa"
    for x in (round(L * .14), round(L * .74)):      # tyres peeking out
        s.r(x, -1, x + 13, 1, "0e0d14"); s.r(x, W - 2, x + 13, W, "0e0d14")

    def shell(i, c):
        q = 5 - i
        s.poly([(i + q, i), (L - 2 - i - q, i), (L - 1 - i, i + q + 1), (L - 1 - i, W - 2 - i - q),
                (L - 2 - i - q, W - 1 - i), (i + q, W - 1 - i), (i, W - 1 - i - q), (i, i + q)], c)
    shell(0, OUT); shell(1, col)
    s.r(6, 1, L - 9, 1, hi); s.r(5, 2, L - 8, 2, tone(col, .7)); s.r(6, W - 3, L - 8, W - 2, lo)
    x0, x1 = cab
    ws, rw = 13, (0 if kind in ("van", "truck") else 9)
    bx = x1 + ws + 1
    s.r(bx + 2, 6, L - 8, 6, hi); s.r(bx + 2, W - 7, L - 8, W - 7, lo)
    s.r(bx + 2, W // 2 - 5, L - 12, W // 2 - 5, tone(col, .7)); s.r(bx + 2, W // 2 + 5, L - 12, W // 2 + 5, tone(col, -.8))
    s.r(bx, 4, bx, W - 5, vlo)
    if rw:
        s.r(5, 6, x0 - rw - 2, 6, tone(col, .7)); s.r(x0 - rw - 2, 4, x0 - rw - 2, W - 5, vlo); s.r(8, W - 7, x0 - rw - 3, W - 7, lo)
    s.poly([(x1, 3), (x1 + ws, 6), (x1 + ws, W - 7), (x1, W - 4)], glass, OUT)
    for k in range(5):
        s.ln(x1 + 3, 8 + k, x1 + ws - 3, 11 + k, gl2 if k < 3 else tone(gl2, -1.5))
    s.ln(x1 + 3, W - 12, x1 + ws - 4, W - 10, tone(gl2, -1.5))
    if rw:
        s.poly([(x0 - rw, 6), (x0, 3), (x0, W - 4), (x0 - rw, W - 7)], glass, OUT)
        s.ln(x0 - rw + 2, 10, x0 - 2, 13, gl2)
    s.r(x0, 2, x1, 4, glass); s.r(x0, W - 5, x1, W - 3, glass)
    mid = x0 + (x1 - x0) // 2
    s.r(mid, 2, mid + 1, 4, col); s.r(mid, W - 5, mid + 1, W - 3, col)
    s.r(x0, 5, x1, W - 6, OUT); s.r(x0 + 1, 5, x1 - 1, W - 6, tone(col, .5))
    s.r(x0 + 1, 5, x1 - 1, 6, tone(col, 2.0)); s.r(x0 + 1, W - 8, x1 - 1, W - 6, tone(col, -1.0))
    for a, b in [(-2, 0), (W - 1, W + 1)]:              # mirrors
        s.r(x1 + 4, a, x1 + 7, b, OUT); s.r(x1 + 5, a + 1, x1 + 6, a + 1, lo)
    s.glow(L - 5, 4, L - 3, 9, "fff0c0"); s.glow(L - 5, W - 10, L - 3, W - 5, "fff0c0")
    s.r(L - 3, 11, L - 2, W - 12, "2a2c38")
    s.glow(1, 6, 3, 11, "ff3040", .8); s.glow(1, W - 12, 3, W - 7, "ff3040", .8)
    s.r(1, W // 2 - 4, 2, W // 2 + 3, "e8e2d2")
    if stripe:
        for y in (W // 2 - 4, W // 2 + 2):
            s.r(bx + 2, y, L - 9, y + 1, stripe); s.r(x0 + 1, y, x1 - 1, y + 1, stripe); s.r(5, y, x0 - rw - 3, y + 1, stripe)
    return s


def vehicles():
    for i, (c, st) in enumerate((("e0a020", "241c2c"), ("3a5fb4", "e8e2d2"), ("e0508c", "f6e8f0"), ("343444", "d8303c"), ("6fc8a8", "f2ead6"), ("e8e2d2", "e8602c"))):
        car("getaway" + (f"_{i}" if i else ""), 112, 46, c, (38, 66), stripe=st)
    car("sedan0", 108, 43, "7a8498", (34, 64)); car("sedan1", 108, 43, "a8343c", (34, 64)); car("sedan2", 104, 42, "3c6f8c", (30, 60))
    v = car("van", 122, 49, "e6e2d4", (6, 88), "van")
    for x in range(16, 86, 12):
        v.r(x, 9, x, 39, "bdb8a8")
    v.r(8, 22, 86, 25, "d8483f"); v.r(8, 26, 86, 26, "3f7fb0")
    t = car("pickup", 124, 47, "b8502c", (66, 90), "truck")
    t.r(5, 5, 62, 41, OUT); t.r(7, 7, 60, 39, "4a2620")
    for y in range(9, 39, 5):
        t.r(7, y, 60, y, "5f332a")
    t.r(11, 11, 31, 29, OUT); t.r(12, 12, 30, 28, "c08a52"); t.r(12, 12, 30, 12, "e0b078"); t.r(20, 12, 22, 28, "d8a468")
    t.el(38, 16, 55, 33, "23232e", OUT); t.el(43, 21, 50, 28, "8a94a4")
    w = car("tow", 132, 50, "d8a828", (78, 102), "truck")
    w.r(5, 6, 74, 43, OUT); w.r(7, 8, 72, 41, "3c4050")
    w.el(28, 16, 42, 33, "2a2c38", "98a2b4")
    w.r(9, 22, 78, 27, OUT); w.r(10, 23, 76, 26, "f0c850"); w.r(4, 20, 14, 29, OUT); w.r(5, 21, 13, 28, "98a2b4")
    w.glow(88, 10, 92, 14, "ff9020"); w.glow(88, 35, 92, 39, "ff9020")
    c = car("cruiser", 114, 46, "2a2e42", (38, 68))
    c.r(39, 5, 67, 40, "eef0f6"); c.r(39, 5, 67, 6, "ffffff"); c.r(39, 38, 67, 40, "a8aebc")
    c.r(42, 1, 62, 1, "eef0f6"); c.r(42, 44, 62, 44, "c8ccd8")
    c.r(48, 5, 57, 40, OUT); c.r(49, 6, 56, 21, "b0202c"); c.r(49, 24, 56, 39, "2448b0"); c.r(49, 22, 56, 23, "d8dce6")
    c.r(51, 8, 54, 12, "ff7080"); c.r(51, 33, 54, 37, "78a0ff")
    left = c.copy("cruiser_l")
    for k in ("img", "emi"):
        getattr(left, k).paste(getattr(c, k).transpose(Image.FLIP_LEFT_RIGHT))
    for q, x in ((c, 8), (left, 86)):
        q.r(x - 2, 17, x + 20, 27, "eef0f6"); q.text(x + 4, 20, "COP", "1c2238")


def register_all():
    dumpster(); trash(0); trash(1); phonebox(); lamp(); bollard(); hydrant(); newsbox(0); newsbox(1)
    propane(); propane(True); ac(); pallets(); bench(); planter(); owl_sign(); owl_sign(False); pawn_sign(); pawn_sign(False)
    open_sign(); open_sign(False); camera(); camera(True); extinguisher(); extinguisher(True); alarm(); clock(); wall_lamp(); strip(); detector()
    for i in range(4):
        poster(i)
    vehicles()

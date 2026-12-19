"""Nite Owl: the corner shop. Mint light, loud packaging, tired fixtures."""
from kit import *

STEEL = "8d96a6"
DARK = "343848"


# ------------------------------------------------------------------ coolers
BOTTLES = [["d8483f", "f0ece0"], ["3f9fd6", "d8f2ff"], ["7fbf4c", "eaf7c0"], ["f2a83f", "fff0c0"], ["8a5fc6", "ead8ff"]]


def bottle(s, x, y, col, cap, lit=True):
    s.r(x, y + 2, x + 2, y + 7, col)
    s.r(x, y + 2, x, y + 7, tone(col, 1.6))
    s.r(x + 2, y + 3, x + 2, y + 7, tone(col, -1.0))
    s.r(x, y + 4, x + 2, y + 5, cap)
    s.p(x + 1, y, cap)
    s.p(x + 1, y + 1, tone(col, 0.8))


def cooler(i, broken=False):
    name = f"cooler{i}" + ("_x" if broken else "")
    s = S(name, 24, 19, 28)
    s.box(0, 0, 24, 19, 28, "4a5468", "2a3040")
    # Vents and dust on the roof.
    for x in range(4, 20, 3):
        s.r(x, -25, x + 1, -15, "39425a")
    s.r(3, -13, 20, -12, "5c6880")
    # Light box with brand strip.
    col, cap = BOTTLES[i % 5]
    f0 = -9
    s.r(1, f0, 22, f0 + 3, tone(col, -0.6))
    if broken:
        s.r(2, f0 + 1, 21, f0 + 2, "59626e")
    else:
        s.glow(2, f0 + 1, 21, f0 + 2, "eafff4")
    # Door opening.
    s.r(2, -4, 21, 16, "101c2a")
    if not broken:
        s.r(3, -3, 20, 15, "bfeee6")
        s.r(3, -3, 20, 15, "7fc4c0", e=True)
        s.r(3, -3, 20, -2, "e8fffa")
    for row in range(2):
        y = -2 + row * 9
        for k in range(5):
            x = 3 + k * 4 - (1 if k > 3 else 0)
            if broken and s.rng.random() < 0.62:
                continue
            c2 = col if (k + row) % 3 else GOODS[(i * 3 + row + k) % len(GOODS)]
            bottle(s, x, y, c2, cap)
        s.r(2, y + 8, 21, y + 8, "e6fff8" if not broken else "566878")
        s.r(2, y + 9, 21, y + 9, "3b5060")
    if not broken:
        # Glass: two crossing glints and a frame with a handle.
        for k in range(7):
            s.soft(5 + k, 6 - k, 6 + k, 6 - k, (255, 255, 255, 70))
            s.soft(11 + k, 12 - k, 13 + k, 12 - k, (255, 255, 255, 46))
    else:
        for a, b in [((2, -4), (6, 1)), ((2, -4), (3, 5)), ((21, 16), (16, 12)), ((21, 16), (20, 8)), ((21, -4), (17, -1))]:
            s.ln(*a, *b, "d8f6f4")
    s.r(1, -4, 1, 17, "6b7890")
    s.r(22, -4, 22, 17, "4a566c")
    s.r(20, 3, 21, 9, "c8d4dc")
    s.r(1, 17, 22, 17, "1b2030")
    return s


# ------------------------------------------------------------------ gondolas
def packet(s, x, y, w, h, kind, col):
    """One product, seen from above and slightly in front."""
    rng = s.rng
    s.r(x, y, x + w - 1, y + h - 1, tone(col, -1.8))
    s.r(x, y, x + w - 1, y + h - 2, col)
    s.r(x, y, x + w - 1, y, tone(col, 1.8))
    if kind == 0:      # crisps: pinched bag with a logo
        s.r(x + 1, y + 2, x + w - 2, y + h - 3, tone(col, 0.7))
        s.r(x + w // 2 - 1, y + 2, x + w // 2, y + 3, "fff3cf")
    elif kind == 1:    # box
        s.r(x + 1, y + h // 2, x + w - 2, y + h // 2, "fff3cf")
        s.r(x + w - 1, y + 1, x + w - 1, y + h - 2, tone(col, -1))
    else:              # tins
        s.r(x + w // 2, y, x + w // 2, y + h - 2, tone(col, -1.6))
        s.p(x, y, "f6f2e6")
        s.p(x + w - 1, y, "f6f2e6")


def gondola_v(i, wreck=False):
    """North-south shelf unit, stocked on both long sides. 1.25 x 3.5 m."""
    s = S(f"gondola_v{i}" + ("_x" if wreck else ""), 30, 84, 12)
    s.box(0, 0, 30, 84, 12, "59606e", "3c4250")
    y = -10
    n = 0
    while y < 66:
        h = [7, 9, 7, 8][n % 4]
        for side in range(2):
            x0 = 2 if side == 0 else 17
            kind = (n + side + i) % 3
            col = GOODS[(n * 3 + side * 5 + i * 2) % len(GOODS)]
            s.r(x0 - 1, y - 1, x0 + 11, y + h, "2a2e3a")
            if wreck and s.rng.random() < 0.75:
                if s.rng.random() < 0.6:
                    packet(s, x0 + s.rng.randint(0, 6), y + 1, 5, h - 2, kind, col)
                continue
            w = [6, 4, 4][kind]
            for k in range(12 // w):
                c = col if (k + n) % 4 else tone(col, 0.8)
                packet(s, x0 + k * w, y, w, h, kind, c)
        y += h + 2
        n += 1
    # Spine with price rail.
    s.r(14, -11, 15, 70, "a8b0bc")
    s.r(14, -11, 14, 70, "d4dae2")
    for yy in range(-7, 70, 9):
        s.r(14, yy, 15, yy + 1, "f2c83f")
    # End cap: a promo basket facing the door.
    s.r(1, 72, 28, 82, "2e3340")
    s.r(3, 73, 26, 79, "171b26")
    for k in range(5):
        c = GOODS[(k + i * 3) % len(GOODS)]
        if not wreck or k % 2:
            packet(s, 4 + k * 5 - (k > 3), 74, 4, 6, k % 2, c)
    s.r(3, 80, 26, 81, "f2c83f")
    s.text(9, 76 + 4, "", "2a2030")
    s.r(11, 80, 18, 81, "d8483f")
    return s


def gondola_h(i, wreck=False):
    """East-west shelf, seen mostly from its front. 3 x 0.9 m."""
    s = S(f"gondola_h{i}" + ("_x" if wreck else ""), 72, 21, 16)
    s.box(0, 0, 72, 21, 16, "6b7280", "2b303c")
    for k in range(11):     # goods along the top shelf, seen from above
        if wreck and s.rng.random() < 0.6:
            continue
        col = GOODS[(k + i * 4) % len(GOODS)]
        packet(s, 3 + k * 6, -13, 5, 8, (k // 3 + i) % 3, col)
        packet(s, 3 + k * 6, -5, 5, 8, (k // 3 + i + 1) % 3, GOODS[(k * 3 + i) % len(GOODS)])
    for row in range(2):
        y = 5 + row * 7
        s.r(2, y, 69, y + 5, "191c27")
        for k in range(17):
            if wreck and s.rng.random() < 0.65:
                continue
            col = GOODS[((k // 4) * 3 + row * 2 + i) % len(GOODS)]
            packet(s, 2 + k * 4, y + (k // 4) % 2, 4, 5 - (k // 4) % 2, (k // 4 + row) % 3, col)
        s.r(1, y + 5, 70, y + 5, "c9d0da")
        for k in range(6):
            s.r(6 + k * 12, y + 5, 9 + k * 12, y + 5, "f2c83f")
    return s


# ------------------------------------------------------------------ till area
def counter_h():
    s = S("counter_h", 84, 19, 10)
    top, front = s.box(0, 0, 84, 19, 10, "d9a35c", "8a5734")
    s.grain(top, "d9a35c", 3)
    s.r(1, 8, 82, 8, "f0c890")
    # Panelled front with sweets on display where bored children can reach them.
    for x in range(1, 83, 14):
        s.r(x, 10, x, 17, "5f3822")
    s.r(3, 10, 40, 16, "241a26")
    for k in range(9):
        c = GOODS[(k * 3 + 1) % len(GOODS)]
        packet(s, 4 + k * 4, 11, 4, 3, 1, c)
        packet(s, 4 + k * 4, 14, 4, 3, 2, GOODS[(k * 7 + 2) % len(GOODS)])
    # Lottery mat, card reader, a jar of lollies.
    s.frame(46, -6, 61, 5, "f2ead0")
    s.r(47, -5, 60, -3, "d8483f")
    for k in range(6):
        s.r(47 + k * 2 + (k % 2), -1 + (k % 3) * 2, 48 + k * 2, -1 + (k % 3) * 2, "3f9fd6")
    s.frame(66, -5, 72, 3, "2c3040")
    s.glow(67, -4, 71, -2, "7fffd0", 0.7)
    for k in range(4):
        s.p(67 + (k % 2) * 2, 0 + k // 2, "c8d0d8")
    s.el(75, -6, 81, 0, "cfe9ee", OUT)
    for x, y, c in [(77, -4, "d8483f"), (79, -3, "f2c83f"), (78, -2, "7fbf4c"), (77, -2, "e0629a")]:
        s.p(x, y, c)
    return s


def counter_v():
    s = S("counter_v", 19, 46, 10)
    top, _ = s.box(0, 0, 19, 46, 10, "d9a35c", "8a5734")
    s.grain(top, "d9a35c", 3, vertical=True)
    s.r(1, -9, 1, 33, "f0c890")
    s.frame(5, -4, 14, 7, "e8e2d0")         # newspaper
    s.r(6, -3, 13, -2, "3a3a48")
    s.r(6, 0, 9, 4, "9aa0a8")
    s.r(11, 0, 13, 0, "8a8a92")
    s.r(11, 2, 13, 2, "8a8a92")
    s.r(11, 4, 13, 4, "8a8a92")
    s.frame(6, 14, 13, 20, "3f7f5a")        # scratch cards
    s.r(7, 15, 12, 15, "f2c83f")
    s.r(7, 17, 12, 17, "9fe0a8")
    return s


def register(open_=False):
    s = S("till_open" if open_ else "till", 20, 14, 9, shadow=False)
    if open_:
        s.box(1, 8, 18, 8, 3, "454b5c", "2c3140")
        s.r(3, 6, 16, 10, "14161f")
        for k in range(4):
            s.r(3 + k * 4 - (k > 2), 7, 5 + k * 4 - (k > 2), 9, "1f2230")
    s.box(0, 0, 20, 11, 8, "59617a", "363c50")
    s.r(3, -1, 11, 1, "232838")
    for y in range(2):
        for k in range(4):
            s.p(3 + k * 2, 0 + y * 2 - 1, "e8ecf2")
    s.frame(5, -8, 17, -3, "232838")
    s.glow(6, -7, 16, -4, "57f0c0", 0.8)
    s.text(8, -8 + 1, "", "0f3028")
    s.r(8, -6, 13, -6, "1c6a58")
    s.r(8, -5, 11, -5, "1c6a58")
    s.r(5, 6, 14, 6, "8088a0")
    s.p(16, 6, "f2c83f")
    return s


def cigs():
    """Tobacco gantry on the back wall."""
    s = S("cigs", 60, 8, 26)
    s.box(0, 0, 60, 8, 26, "46333a", "1c1620")
    s.r(1, -18, 58, -16, "b03a44")
    s.r(20, -18, 39, -16, "f0e6d0")
    for row in range(4):
        y = -14 + row * 5
        for k in range(18):
            x = 2 + k * 3 + (k // 6)
            col = ["c8443e", "e8e2d2", "3f78b0", "d8a83c", "3d8a62", "e8e2d2"][(k // 3 + row) % 6]
            s.r(x, y, x + 1, y + 3, col)
            s.r(x, y, x + 1, y, tone(col, 2.0))
        s.r(1, y + 4, 58, y + 4, "8a6a5a")
    return s


def coffee():
    s = S("coffee", 48, 15, 12)
    top, _ = s.box(0, 0, 48, 15, 12, "b9bfc8", "5c4a44")
    for x in range(1, 46, 12):
        s.r(x, 4, x, 12, "43342f")
    # Espresso machine.
    s.box(3, 1, 18, 8, 9, "c23c3c", "7c2430", z=10)
    s.r(6, -9, 10, -6, "1b1620")
    s.r(13, -9, 17, -6, "1b1620")
    s.p(8, -7, "e8c08a")
    s.p(15, -7, "e8c08a")
    s.glow(5, -11, 7, -11, "ffb040")
    s.glow(16, -11, 17, -11, "60ff90")
    # Cup towers, sugar, a spill nobody wiped.
    for k, (x, y) in enumerate([(26, -9), (31, -10), (36, -8)]):
        s.r(x, y, x + 3, y + 7, OUT)
        s.r(x + 1, y + 1, x + 2, y + 6, "f4efe2")
        for j in range(1, 6, 2):
            s.p(x + 2, y + j, "c8bfae")
    s.el(41, -8, 45, -4, "7a4a34", OUT)
    s.p(43, -6, "c88a5c")
    s.r(24, 0, 26, 0, "8a6a50")
    s.p(27, 1, "8a6a50")
    return s


def microwave(open_=False):
    s = S("microwave_x" if open_ else "microwave", 20, 10, 10, shadow=False)
    s.box(0, 0, 20, 10, 10, "c9ced8" if not open_ else "4a4450", "8a919e" if not open_ else "2a2530")
    s.r(2, 2, 12, 7, "171a26")
    if open_:
        s.r(3, 3, 11, 6, "4a1c14")
        s.p(5, 5, "f08030"); s.p(9, 4, "f0b040")
    else:
        s.r(3, 3, 11, 3, "3a4560")
        s.glow(14, 2, 17, 3, "7fffb0", .8)
        for k in range(4):
            s.p(14 + (k % 2) * 2, 5 + (k // 2) * 2, "454c5c")
    return s


def slush():
    s = S("slush", 24, 15, 24)
    s.box(0, 0, 24, 15, 10, "d8dce6", "7d8698")
    for k, col in enumerate(["ff5a8c", "48c8ff"]):
        x = 2 + k * 10
        s.r(x, -22, x + 9, -2, OUT)
        s.glow(x + 1, -21, x + 8, -5, col, .55)
        s.r(x + 1, -21, x + 8, -20, tone(col, 2.5))
        s.r(x + 2, -18, x + 2, -8, tone(col, 2.2))
        for j in range(4):
            s.r(x + 3 + j % 2, -17 + j * 3, x + 6 + j % 2, -17 + j * 3, tone(col, 1.5))
        s.r(x + 1, -4, x + 8, -3, "3b4254")
        s.r(x + 4, 0, x + 5, 3, "2a2e3c")
    return s


def hotdogs():
    s = S("hotdogs", 30, 15, 10)
    s.box(0, 0, 30, 15, 10, "aab2c0", "5b4a50")
    s.frame(2, -8, 27, 2, "2a2c38")
    for y in range(-7, 2, 3):
        s.r(3, y, 26, y, "d8dde6")
        s.r(3, y + 1, 26, y + 1, "777f90")
    for x, y in [(4, -6), (12, -6), (20, -6), (8, -3), (16, -3), (5, 0), (19, 0)]:
        s.r(x, y, x + 5, y + 1, "a8452e")
        s.r(x, y, x + 4, y, "d87048")
    s.soft(2, -8, 27, -7, (255, 210, 120, 90))
    s.glow(10, 8, 19, 10, "ff8a3c", .7)
    return s


def atm(open_=False):
    s = S("atm_x" if open_ else "atm", 21, 15, 22)
    s.box(0, 0, 21, 15, 22, "3c6f9c", "24486c")
    s.r(1, -6, 19, -4, "f2c83f")
    s.text(5, -6 + 0, "", "24486c")
    if open_:
        s.r(3, -2, 17, 12, "0e0d16")
        s.ln(3, -2, 8, 3, "6f8aa8"); s.ln(17, 12, 12, 8, "6f8aa8")
        s.r(5, 8, 10, 11, "6fae5c"); s.r(8, 6, 12, 8, "8fca78")
        s.glow(14, 0, 14, 0, "ffd060")
    else:
        s.glow(3, -2, 13, 4, "9fe8ff", .8)
        s.r(4, 0, 9, 0, "2a6a9a"); s.r(4, 2, 11, 2, "2a6a9a")
        s.frame(3, 6, 11, 11, "c8ced8")
        for k in range(6):
            s.p(5 + (k % 3) * 2, 8 + (k // 3) * 2, "343848")
        s.r(14, 0, 17, 1, "141824"); s.r(14, 5, 17, 6, "141824")
        s.glow(14, 3, 17, 3, "60ff90")
    return s


def mags():
    s = S("mags", 36, 10, 20)
    s.box(0, 0, 36, 10, 20, "5a4452", "2a2230")
    for row in range(3):
        for k in range(5):
            x, y = 2 + k * 7 - (k > 3), -9 + row * 6
            col = GOODS[(k * 3 + row * 4) % len(GOODS)]
            s.r(x, y, x + 5, y + 5, "efe6d2" if (k + row) % 3 == 0 else col)
            s.r(x, y, x + 5, y + 1, tone(col, -0.6))
            s.r(x + 1, y + 3, x + 2, y + 5, "d8a080")
            s.p(x + 4, y + 3, "2a2230")
        s.r(1, -4 + row * 6, 34, -4 + row * 6, "8a6a78")
    return s


def spinner():
    s = S("spinner", 20, 14, 24)
    s.el(1, 2, 18, 13, "2a2c38", OUT)
    s.frame(0, -22, 19, 8, "454a5a")
    s.frame(2, -25, 17, -18, "e84a5a"); s.r(3, -24, 16, -24, "ff8a90"); s.text(4, -23, "POP", "fff0d8")
    for row in range(3):
        y = -16 + row * 8
        s.r(1, y - 1, 18, y + 6, "2b2e3c")
        for k in range(4):
            packet(s, 2 + k * 4, y, 4, 6, 0, GOODS[(k + row * 3) % len(GOODS)])
        s.r(1, y + 6, 18, y + 6, "c8ced8")
    return s


def wet_sign():
    s = S("wet_sign", 12, 9, 10)
    s.poly([(2, 8), (4, -9), (8, -9), (10, 8)], "f2c020", OUT)
    s.ln(3, 7, 5, -8, "ffe474")
    s.r(5, -5, 7, -3, "2a2230"); s.r(4, -1, 8, -1, "2a2230"); s.r(5, 1, 7, 1, "2a2230")
    s.r(5, 4, 5, 5, "2a2230"); s.r(7, 4, 7, 5, "2a2230")
    return s


def mop():
    s = S("mop", 17, 14, 8)
    s.box(0, 0, 17, 13, 8, "f0b828", "b57a18")
    s.el(3, -6, 13, 1, "5a7480", OUT)
    s.el(5, -5, 11, -1, "8fb0b8")
    s.ln(13, -5, 16, -12, OUT, 3)
    s.ln(13, -5, 16, -12, "c89a5c")
    s.r(6, -5, 10, -3, "e8e2d2")
    return s


def icechest():
    s = S("icechest", 34, 17, 12)
    s.box(0, 0, 34, 17, 12, "dfe9f0", "6f9cc0")
    for k in range(2):
        s.frame(2 + k * 15, -10, 16 + k * 15, 1, "7fc4dc")
        for j in range(5):
            x, y = 4 + k * 15 + (j * 5) % 11, -8 + (j * 4) % 8
            s.r(x, y, x + 2, y + 2, ["f6fbff", "f28ab0", "8fd8f0", "f6d878"][(j + k) % 4])
        for j in range(5):
            s.soft(4 + k * 15 + j, -4 - j, 6 + k * 15 + j, -4 - j, (255, 255, 255, 120))
    s.r(1, 5, 32, 9, "3f78a8")
    s.text(9, 5 - 0, "ICE", "e8fbff")
    return s


def bin_():
    s = S("bin", 14, 12, 10)
    s.box(0, 0, 14, 12, 10, "4f5a50", "2f3832")
    s.el(2, -8, 11, -1, "15161e")
    s.r(4, -6, 6, -4, "d8483f"); s.r(7, -5, 9, -3, "e8e2d2")
    s.r(2, 5, 11, 5, "6f7c70")
    return s


def baskets():
    s = S("baskets", 18, 13, 8)
    for k in range(3):
        s.box(0, 0, 18, 13, 3, "d8483f", "8a2430", z=k * 3)
    s.r(3, -7, 14, -1, "3a1420")
    for x in range(4, 14, 3):
        s.r(x, -7, x, -1, "e87060")
    s.r(2, -4, 15, -4, "f6d8d0")
    return s


def crates(i):
    s = S(f"crates{i}", 27, 22, 22 if i != 1 else 12)
    rng = s.rng

    def carton(x, y, w, d, h, z, col="c08a52"):
        (x0, y0, x1, y1), (fx0, fy0, fx1, fy1) = s.box(x, y, w, d, h, col, tone(col, -1.5), z=z)
        mid = (x0 + x1) // 2
        s.r(mid - 1, y0, mid + 1, y1, tone(col, 1.4))
        s.r(mid - 1, fy0, mid + 1, fy0 + 2, tone(col, 0.4))
        s.r(fx0 + 1, fy1 - 2, fx0 + 3, fy1 - 2, "4a3428")
        s.speckle((x0, y0, x1, y1), col, 5, (-0.8, 0.7))
    if i == 0:
        carton(0, 2, 15, 20, 11, 0)
        carton(14, 4, 13, 18, 9, 0, "b57c48")
        carton(3, 4, 17, 14, 9, 11, "cb9860")
    elif i == 1:
        carton(0, 2, 14, 19, 10, 0, "b57c48")
        carton(13, 6, 14, 15, 7, 0)
        s.r(17, 0, 22, 1, "e8e2d2")
    else:
        for k, c in enumerate(["3f7fb0", "d8483f", "3f7fb0"]):
            s.box(0, 3, 26, 18, 6, c, tone(c, -1.4), z=k * 6)
            s.r(8, 15 - k * 6 + 2, 17, 16 - k * 6 + 2, tone(c, -3))
        for y in (-13, -8, -3):
            for x in range(3, 22, 5):
                s.el(x, y, x + 3, y + 3, "5a3a2a", OUT)
                s.p(x + 1, y + 1, "e8c060")
    return s


def rack(i, wreck=False):
    """Steel stockroom shelving, open front."""
    s = S(f"rack{i}" + ("_x" if wreck else ""), 48, 13, 26)
    s.box(0, 0, 48, 13, 26, "6f7888", "1b1e2a")
    rng = s.rng
    for k in range(5):
        if not wreck or k % 2:
            col = ["c08a52", "b57c48", "3f7fb0", "cb9860", "8f9aa8"][(k + i) % 5]
            s.box(2 + k * 9, 1, 8, 8, 5, col, tone(col, -1.4), z=24)
    for row in range(2):
        y = -11 + row * 12
        for k in range(6):
            if wreck and rng.random() < 0.6:
                continue
            x = 3 + k * 7
            c = ["e8e2d2", "c08a52", "d8483f", "3f9fd6", "c08a52", "7fbf4c"][(k + row * 2 + i) % 6]
            hh = [8, 6, 7][(k + row) % 3]
            s.r(x, y + 10 - hh, x + 5, y + 9, tone(c, -1.2))
            s.r(x, y + 10 - hh, x + 5, y + 10 - hh + 1, tone(c, 1.0))
            s.r(x + 1, y + 10 - hh + 3, x + 3, y + 10 - hh + 4, tone(c, 1.6))
        s.r(1, y + 10, 46, y + 10, "a8b2c2")
        s.r(1, y + 11, 46, y + 11, "4d5566")
    for x in (1, 46):
        s.r(x, -13, x, 11, "98a2b2")
    return s


def desk():
    s = S("desk", 40, 19, 11)
    top, _ = s.box(0, 0, 40, 19, 11, "9a6a44", "5c3a2a")
    s.grain(top, "9a6a44", 3)
    for k in range(2):
        s.frame(25, 9 + k * 4, 37, 13 + k * 4 - (k == 1), "7a5034")
        s.r(30, 11 + k * 4, 32, 11 + k * 4, "d8b878")
    s.r(4, 8, 20, 16, "1c1420")
    # CRT, keyboard, ledger, mug, desk lamp.
    s.box(5, -1, 15, 8, 9, "c8c2b0", "948e80", z=9)
    s.glow(7, -10 + 0, 17, -5, "7fe0c0", .75)
    s.r(8, -9, 13, -9, "1c6a58"); s.r(8, -7, 15, -7, "1c6a58")
    s.frame(6, 1, 19, 4, "dcd6c4")
    s.r(7, 2, 18, 2, "a8a294")
    s.poly([(24, -5), (31, -7), (33, 1), (26, 3)], "f2ead6", OUT)
    s.ln(27, -3, 30, -4, "8a8a96"); s.ln(27, -1, 31, -2, "8a8a96")
    s.el(34, 1, 38, 5, "d8483f", OUT)
    s.p(36, 3, "3a2018")
    return s


def chair():
    s = S("chair", 15, 14, 8)
    s.el(1, 3, 13, 13, "171520")
    s.box(1, 1, 13, 11, 5, "3f5a80", "263850")
    s.box(1, 0, 13, 4, 9, "4a6a94", "2c4260")
    return s


def safe(state):
    """Standing safe: shut or open."""
    s = S({"shut": "safe", "open": "safe_open"}[state], 22, 18, 14)
    s.box(0, 0, 22, 18, 14, "5d6b7c", "3a4656")
    s.r(3, -10, 18, -3, "687788")
    s.r(3, -10, 18, -10, "8494a6")
    if state == "shut":
        s.frame(3, 5, 18, 15, "46535f")
        s.el(5, 7, 11, 13, "c8d0d8", OUT)
        s.p(8, 8, "d8483f"); s.p(8, 10, OUT); s.p(6, 10, "6a7480"); s.p(10, 10, "6a7480")
        s.r(14, 8, 15, 12, "d8b060")
        s.p(14, 8, "fff0b0")
    else:
        s.r(3, 4, 18, 16, "0c0b14")
        s.r(4, 10, 17, 10, "59677a")
        s.box(20, 6, 4, 12, 12, "7a899a", "4a5868")
    return s


def monitor_desk():
    """CCTV station: four feeds and a recorder."""
    s = S("cctv", 36, 14, 18)
    s.box(0, 0, 36, 14, 10, "4b4a5c", "2c2b3a")
    for k in range(3):
        x = 2 + k * 11
        s.frame(x, -16, x + 10, -5, "20222e")
        s.glow(x + 1, -15, x + 9, -7, ["5fa8b0", "78b8a8", "5f90b0"][k], .7)
        s.r(x + 2, -10, x + 8, -8, "2f5a66")
        s.r(x + 3 + k * 2, -13, x + 4 + k * 2, -10, "1c3440")
        s.p(x + 8, -14, "ff5a50")
    s.frame(5, 5, 20, 9, "1b1c28")
    s.glow(7, 7, 8, 7, "ff4a40")
    s.r(11, 7, 17, 7, "59607a")
    s.frame(25, -3, 31, 2, "d8d2c0")
    return s


def lockers(open_=False):
    s = S("lockers_open" if open_ else "lockers", 36, 11, 24)
    s.box(0, 0, 36, 11, 24, "5f8a84", "3c625e")
    for k in range(3):
        x = 1 + k * 11 + (k > 1)
        s.frame(x, -13, x + 10, 8, "4a7670" if not (open_ and k == 1) else "12131c")
        if open_ and k == 1:
            s.r(x + 2, -12, x + 8, -11, "8a92a0")
            s.r(x + 3, -10, x + 4, 0, "3f9f8a")
            continue
        for j in range(3):
            s.r(x + 3, -11 + j * 2, x + 7, -11 + j * 2, "2c4c48")
        s.r(x + 8, -2, x + 8, 1, "d8d2c0")
    s.r(15, -5, 17, -3, "f2c83f")
    return s


def toilet():
    s = S("toilet", 14, 18, 8)
    s.box(1, 0, 12, 6, 10, "eef2f4", "b8c4cc")
    s.el(1, -1, 12, 14, "eef2f4", OUT)
    s.el(3, 2, 10, 11, "a8c8d4", "c8d4da")
    s.p(9, -8, "8a98a4")
    return s


def sink():
    s = S("sink", 18, 12, 10)
    s.box(0, 0, 18, 12, 6, "eef2f4", "aebbc4", z=4)
    s.el(3, -8, 14, -1, "9fbcc8", "c8d4da")
    s.r(8, -10, 9, -6, "7a8894")
    return s


def wall_item(name, w, h, m=4):
    """Something hung on a north wall's face. Footprint has no depth; the base is the wall foot."""
    return S(name, w, 1, h, m, shadow=False)


def breaker(on=True):
    s = wall_item("breaker" if on else "breaker_off", 15, 20)
    s.frame(0, -19, 14, -4, "77808e")
    s.r(1, -18, 13, -17, "a4adba")
    s.r(2, -15, 7, -6, "2a2e3a")
    for k in range(4):
        s.r(3 if on else 5, -14 + k * 2, 4 if on else 6, -14 + k * 2, "e8e2d2")
    s.poly([(11, -15), (8, -10), (12, -10)], "f2c83f", OUT)
    if on:
        s.glow(10, -7, 11, -6, "60ff80")
    else:
        s.glow(10, -7, 11, -6, "ff4040")
    s.r(4, -3, 5, 0, "565e6c"); s.r(9, -3, 10, 0, "565e6c")
    return s


def vent():
    s = S("vent", 18, 14, 0, shadow=False)
    s.bevel(0, 0, 17, 13, "6a7484")
    for y in range(3, 12, 2):
        s.r(2, y, 15, y, "1b1d28")
    for x, y in [(1, 1), (16, 1), (1, 12), (16, 12)]:
        s.p(x, y, "c8d0dc")
    return s


def register_all():
    for i in range(5):
        cooler(i); cooler(i, True)
    for i in range(3):
        gondola_v(i); gondola_v(i, True)
    for i in range(2):
        gondola_h(i); gondola_h(i, True)
    counter_h(); counter_v(); register(); register(True); cigs(); coffee()
    microwave(); microwave(True); slush(); hotdogs(); atm(); atm(True); mags(); spinner()
    wet_sign(); mop(); icechest(); bin_(); baskets()
    for i in range(3):
        crates(i)
    for i in range(2):
        rack(i); rack(i, True)
    desk(); chair(); safe("shut"); safe("open"); monitor_desk(); lockers(); lockers(True)
    toilet(); sink(); breaker(); breaker(False); vent()


if __name__ == "__main__":
    register_all()
    sheet().save("sheet.png")

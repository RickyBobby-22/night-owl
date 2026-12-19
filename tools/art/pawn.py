"""Crown Pawn & Jewels: walnut, brass, velvet, and other people's bad luck."""
from kit import *

WALNUT = "7c4a30"
BRASS = "e0a840"
VELVET = "8c2338"


def gem(s, x, y, kind):
    """A 9x7 px showpiece."""
    if kind == "ring":
        s.el(x + 1, y + 2, x + 6, y + 7, None, "f4cc58")
        s.r(x + 3, y, x + 4, y + 2, "9ff4ff"); s.p(x + 3, y, "ffffff")
    elif kind == "neck":
        for dx, dy in [(0, 0), (0, 1), (1, 3), (2, 4), (4, 5), (6, 4), (7, 3), (8, 1), (8, 0), (3, 5), (5, 5)]:
            s.p(x + dx, y + dy, "f4cc58")
        s.r(x + 3, y + 5, x + 5, y + 7, "ff4a6a"); s.p(x + 3, y + 5, "ffd0d8")
    elif kind == "watch":
        s.r(x + 2, y, x + 5, y + 7, "8a5a34")
        s.el(x + 1, y + 1, x + 6, y + 6, "f4ecd0", "e8b040")
        s.p(x + 3, y + 3, OUT); s.p(x + 4, y + 4, OUT)
    elif kind == "gold":
        for k in range(3):
            s.r(x + k * 3, y + 2 + (k % 2), x + 1 + k * 3, y + 4 + (k % 2), "ffd257")
            s.p(x + k * 3, y + 2 + (k % 2), "fff4c0")
    elif kind == "gems":
        for k, c in enumerate(["62e8c8", "ff5a7c", "8fb4ff", "ffd257"]):
            s.r(x + (k % 2) * 5, y + (k // 2) * 4, x + 2 + (k % 2) * 5, y + 1 + (k // 2) * 4, c)
            s.p(x + (k % 2) * 5, y + (k // 2) * 4, "ffffff")


def case(kind, state="full"):
    """Locked glass display, 1.75 x 0.8 m. full / open (picked) / broken."""
    s = S(f"case_{kind}" + {"full": "", "open": "_open", "broken": "_x"}[state], 42, 19, 10)
    s.box(0, 0, 42, 19, 10, WALNUT, "4c2c22")
    s.r(1, 10, 40, 10, BRASS)
    for x in (1, 40):
        s.r(x, 10, x, 17, "a87830")
    s.r(5, 13, 36, 15, "5d3729")
    s.frame(2, -8, 39, 7, VELVET if kind != "watch" else "23406a", BRASS)
    s.r(3, -7, 38, -6, "5f1628" if kind != "watch" else "162a48")
    if state == "full":
        for k in range(3):
            x = 5 + k * 12
            s.el(x - 1, -5, x + 9, 5, tone(VELVET if kind != "watch" else "23406a", 1.3))
            gem(s, x, -4, kind)
            s.r(x + 1, 5, x + 7, 5, "f2ead6")
        for k in range(12):
            s.soft(8 + k, 5 - k, 10 + k, 5 - k, (255, 255, 255, 60))
            s.soft(26 + k, 5 - k, 27 + k, 5 - k, (255, 255, 255, 44))
        s.glow(19, 13, 21, 14, "ff5040", .8)
    else:
        for k in range(3):
            x = 5 + k * 12
            s.el(x - 1, -5, x + 9, 5, tone(VELVET if kind != "watch" else "23406a", 1.3))
            s.r(x + 1, 5, x + 7, 5, "f2ead6")
        if state == "broken":
            rng = s.rng
            for _ in range(9):
                x, y = rng.randint(4, 36), rng.randint(-6, 5)
                s.ln(x, y, x + rng.randint(-3, 3), y + rng.randint(-2, 2), "d8f6ff")
            for a, b in [((3, -7), (8, -3)), ((38, -7), (32, -4)), ((38, 6), (33, 2)), ((3, 6), (6, 2))]:
                s.ln(*a, *b, "a8dcec")
        else:
            s.r(2, -11, 39, -9, OUT); s.r(3, -10, 38, -10, "a8dcec")
    return s


def crown(state="full"):
    """The centrepiece. One pedestal, one bell jar, one very good reason to come here."""
    s = S("crown" + ("" if state == "full" else "_x"), 28, 24, 14)
    s.box(0, 0, 28, 24, 12, "efe6d4", "a99c8c")
    s.r(1, 13, 26, 13, BRASS); s.r(1, 20, 26, 20, BRASS)
    s.r(9, 15, 18, 18, BRASS); s.r(10, 16, 17, 17, "5a3a20")
    s.el(3, -10, 24, 9, VELVET, BRASS)
    if state == "full":
        rows = [".....rr.....", ".c...gg...c.", ".g..gggg..g.", "gg..gGGg..gg", "ggg.gGGg.ggg", "gGgggGGgggGg", "gGGGGGGGGGGg", "oooooooooooo", "ocorrocorroc"[:12], "oooooooooooo"]
        pal = {"g": "ffd65c", "G": "fff0a8", "o": "c88a28", "r": "ff5a7c", "c": "9ff4ff"}
        for y, row in enumerate(rows):
            for x, v in enumerate(row):
                if v != ".":
                    s.p(8 + x, -6 + y, pal[v])
        for k in range(8):
            s.soft(6 + k, 2 - k, 7 + k, 2 - k, (255, 255, 255, 110))
        s.el(3, -10, 24, 9, None, "c8f0ff")
    else:
        for a, b in [((4, 0), (8, 2)), ((23, 0), (19, -2)), ((13, 9), (14, 5)), ((12, -10), (14, -6))]:
            s.ln(*a, *b, "d8f6ff")
    return s


def counter_jw(w=96):
    s = S("pawn_counter", w, 19, 11)
    top, _ = s.box(0, 0, w, 19, 11, "8a5436", "55301f")
    s.grain(top, "8a5436", 3)
    s.r(1, 8, w - 2, 8, BRASS)
    for x in range(3, w - 8, 18):
        s.frame(x, 11, x + 14, 16, "6a3d28", "3c2218")
        s.p(x + 7, 13, BRASS)
    s.frame(8, -7, 22, 3, "2a4a3c")       # appraisal pad
    s.p(12, -3, "ffd257"); s.p(16, -2, "9ff4ff"); s.p(14, 0, "ff5a7c")
    s.ln(26, -6, 30, 0, "c8d0dc"); s.el(29, -1, 33, 3, "9fd8e8", OUT)
    s.frame(66, -6, 80, 4, "f2ead6")      # ledger
    s.r(73, -5, 73, 3, "b8a888")
    for y in range(-3, 3, 2):
        s.r(68, y, 71, y, "8a8a96"); s.r(75, y, 78, y, "8a8a96")
    s.el(44, -6, 50, 0, BRASS, OUT); s.p(47, -4, "fff0b0")   # bell
    return s


def counter_jv():
    s = S("pawn_counter_v", 19, 62, 11)
    top, _ = s.box(0, 0, 19, 62, 11, "8a5436", "55301f")
    s.grain(top, "8a5436", 3, vertical=True)
    s.r(1, -10, 1, 49, BRASS)
    return s


def guitars():
    s = wall("guitars", 70, 28)
    s.r(0, -23, 69, -22, "3c2218"); s.r(0, -22, 69, -22, "8a5436")
    for k, (a, b) in enumerate([("c8843c", "f0c878"), ("b8303c", "f0d8c0"), ("2c2c3c", "e0e0e8"), ("3c7fa8", "f0f0f0"), ("d8a83c", "6a3820")]):
        x = 3 + k * 14
        s.r(x + 3, -24, x + 5, -22, OUT); s.r(x + 4, -24, x + 4, -12, "d8b078")
        s.r(x + 3, -20, x + 3, -12, OUT); s.r(x + 5, -20, x + 5, -12, OUT)
        s.el(x, -14, x + 8, -7, a, OUT)
        s.el(x - 1, -9, x + 9, 0, a, OUT)
        s.r(x + 1, -11, x + 7, -7, a)
        s.r(x + 3, -9, x + 5, -5, b); s.p(x + 4, -7, OUT)
        s.r(x + 2, -2, x + 6, -2, "e8e8f0")
        s.r(x, -12, x, -11, tone(a, 1.8)); s.r(x - 0, -7, x, -4, tone(a, 1.8))
    return s


def wall(name, w, h, m=4):
    return S(name, w, 1, h, m, shadow=False)


def amp(i):
    s = S(f"amp{i}", 26, 14, 16)
    c = ["343244", "7a3a34", "3c5a4c"][i]
    s.box(0, 0, 26, 14, 16, tone(c, 1.0), c)
    s.r(2, -1, 23, 1, BRASS if i != 1 else "e8e0d0")
    for k in range(5):
        s.p(5 + k * 4, 0, OUT)
    s.frame(2, 3, 23, 12, "8f8a80")
    for y in range(4, 12):
        for x in range(3, 23):
            if (x + y) % 2:
                s.p(x, y, "6a665e")
    s.glow(21, -1, 22, -1, "ff5040")
    return s


def tvs():
    s = S("tvs", 44, 14, 24)
    s.box(0, 0, 44, 14, 8, "5c4638", "382a24")
    for k, (x, z, w) in enumerate([(1, 8, 22), (22, 8, 21), (10, 20, 22)]):
        if z == 20:
            continue
        s.box(x, 1, w, 10, 13, "4c4858", "2a2834", z=z)
        c = ["6aa8e8", "e87aa8"][k % 2]
        s.glow(x + 2, -9, x + w - 6, -1, c, .6)
        for y in range(-8, 0, 2):
            s.r(x + 2, y, x + w - 6, y, tone(c, -0.8))
        s.p(x + w - 4, -7, "e8e0d0"); s.p(x + w - 4, -4, "e8e0d0")
    s.r(4, 8, 38, 9, "6a5244")
    s.text(6, 8 - 0, "", "fff")
    return s


def oddshelf(wreck=False):
    """Pawned oddments: cameras, trumpets, a bowling trophy."""
    s = S("oddshelf" + ("_x" if wreck else ""), 60, 12, 26)
    s.box(0, 0, 60, 12, 26, WALNUT, "2a1820")
    for row in range(2):
        y = -12 + row * 12
        for k in range(6):
            if wreck and s.rng.random() < .6:
                continue
            x = 3 + k * 9 + (row * 2)
            t = (k * 2 + row * 3) % 6
            if t == 0:      # camera
                s.r(x, y + 4, x + 6, y + 9, "2c2c3a"); s.el(x + 1, y + 4, x + 5, y + 8, "5a6478", "c8d0dc")
            elif t == 1:    # trophy
                s.r(x + 1, y + 1, x + 5, y + 4, "ffd257"); s.r(x + 2, y + 5, x + 4, y + 7, "d09830"); s.r(x + 1, y + 8, x + 5, y + 9, "3a2a20")
            elif t == 2:    # vase
                s.el(x, y + 3, x + 6, y + 9, "4a90b8", OUT); s.r(x + 2, y + 1, x + 4, y + 3, "4a90b8"); s.r(x + 1, y + 5, x + 5, y + 5, "e8f0f4")
            elif t == 3:    # radio
                s.r(x, y + 3, x + 7, y + 9, "b8503c"); s.r(x + 1, y + 5, x + 3, y + 8, "3a2a30"); s.glow(x + 5, y + 5, x + 6, y + 5, "ffd080")
            elif t == 4:    # books
                for j, c in enumerate(["3f7fb0", "d8a83c", "8a4a5a"]):
                    s.r(x + j * 2, y + 2 + j % 2, x + 1 + j * 2, y + 9, c)
            else:           # clock
                s.el(x, y + 2, x + 7, y + 9, "f2ead6", "8a5436"); s.p(x + 3, y + 5, OUT); s.p(x + 4, y + 4, OUT)
        s.r(1, y + 10, 58, y + 10, "a8693e"); s.r(1, y + 11, 58, y + 11, "4c2c22")
    return s


def drumkit():
    s = S("drumkit", 40, 30, 10)
    s.el(10, -2, 30, 18, "d83c4c", OUT); s.el(13, 0, 27, 14, "f2ead6", "a8303c")
    for x, y, r_, c in [(0, 4, 7, "d83c4c"), (26, 2, 6, "d83c4c"), (2, 18, 8, "d83c4c")]:
        s.el(x, y, x + r_ * 2, y + r_ * 2 - 2, c, OUT); s.el(x + 2, y + 1, x + r_ * 2 - 2, y + r_ * 2 - 5, "f6f0e2")
    for x, y in [(4, -8), (27, -9)]:
        s.el(x, y, x + 12, y + 9, "e8b840", OUT); s.el(x + 4, y + 3, x + 8, y + 6, "fff0a8"); s.p(x + 6, y + 4, OUT)
    return s


def bench():
    """Goldsmith's bench."""
    s = S("gembench", 48, 19, 11)
    top, _ = s.box(0, 0, 48, 19, 11, "a87448", "63402c")
    s.grain(top, "a87448", 3)
    s.el(16, -3, 32, 8, "4a2a20"); s.r(17, -10, 31, 2, "a87448")
    s.frame(4, -8, 13, -1, "23406a")
    for k, c in enumerate(["62e8c8", "ff5a7c", "ffd257", "9ff4ff"]):
        s.p(6 + (k % 2) * 4, -6 + (k // 2) * 3, c); s.p(7 + (k % 2) * 4, -6 + (k // 2) * 3, "ffffff")
    s.ln(36, 0, 41, -8, "8a93a4", 2); s.el(37, -10, 46, -4, "e8b040", OUT); s.glow(40, -6, 43, -5, "fff0b0")
    s.r(20, -6, 25, -5, "c8d0dc"); s.r(22, -8, 23, -3, "8a5436")
    return s


def exec_desk():
    s = S("exec_desk", 58, 22, 11)
    top, _ = s.box(0, 0, 58, 22, 11, "6e3a28", "40201a")
    s.grain(top, "6e3a28", 3)
    s.r(1, 11, 56, 11, BRASS)
    s.frame(20, -8, 38, 4, "2c5a48"); s.r(21, -7, 37, -7, "4a8a70")
    s.poly([(24, -5), (32, -6), (33, 1), (25, 2)], "f2ead6", OUT)
    s.ln(26, -3, 31, -4, "8a8a96"); s.ln(26, -1, 31, -2, "8a8a96")
    s.box(42, -1, 13, 6, 9, "c8c2b0", "948e80", z=9)
    s.glow(44, -11, 52, -5, "ffc060", .75); s.r(45, -9, 50, -9, "7a4a18"); s.r(45, -7, 48, -7, "7a4a18")
    s.el(5, -7, 13, -1, "2c8a5c", OUT); s.r(8, -3, 10, 2, BRASS); s.glow(6, -2, 12, -1, "fff0b8")
    s.r(46, 13, 48, 13, BRASS); s.r(9, 13, 11, 13, BRASS)
    return s


def throne():
    s = S("throne", 19, 16, 10)
    s.box(1, 2, 17, 12, 6, "7a2c38", "48161f"); s.box(1, 0, 17, 5, 12, "943846", "5c1d2a")
    for x in (4, 9, 14):
        s.p(x, -9, BRASS)
    return s


def sofa(col="3c6a5c", name="sofa"):
    s = S(name, 50, 21, 10)
    s.box(0, 0, 50, 21, 8, col, tone(col, -2))
    s.box(0, 0, 50, 7, 11, tone(col, .6), tone(col, -1))
    s.box(0, 2, 7, 19, 10, tone(col, .6), tone(col, -1.4)); s.box(43, 2, 7, 19, 10, tone(col, .6), tone(col, -1.4))
    s.r(24, 1, 24, 10, tone(col, -2))
    for x in (9, 26):
        s.r(x, 1, x + 13, 1, tone(col, 1.8))
    return s


def palm():
    s = S("palm", 17, 16, 18)
    s.box(3, 4, 11, 10, 8, "a85a3c", "6e3628")
    s.el(4, -4, 12, 1, "3a2418")
    for a in range(9):
        t = a * math.tau / 9 + .3
        for k in range(2, 10):
            x, y = 8 + math.cos(t) * k, -6 + math.sin(t) * k * .75 - (3 if k < 6 else 0)
            s.r(round(x), round(y), round(x) + 1, round(y) + 1, "2f7a50" if k % 3 else "58ac6c")
    s.el(6, -8, 10, -5, "2f7a50")
    return s


def security_desk():
    s = S("security", 60, 18, 20)
    s.box(0, 0, 60, 18, 11, "4c5468", "2c3242")
    for k in range(5):
        x = 2 + (k % 5) * 11 + k // 3
        s.frame(x, -19, x + 10, -8, "1c1e2a")
        c = ["5fa8b0", "c89058", "78b8a8", "a86878", "5f90b0"][k]
        s.glow(x + 1, -18, x + 9, -10, c, .7)
        s.r(x + 2, -13, x + 8, -11, tone(c, -2.5)); s.r(x + 3 + k % 3, -16, x + 4 + k % 3, -13, tone(c, -3.5))
    s.frame(18, -5, 40, 3, "343a4c")
    for k in range(14):
        s.p(20 + (k % 7) * 3, -3 + (k // 7) * 3, "c8d0dc")
    s.glow(44, -4, 46, -3, "ff5040"); s.glow(49, -4, 51, -3, "60ff80")
    s.el(6, -5, 11, 0, "f2ead6", OUT); s.p(8, -3, "3a2018")
    return s


def vaultdoor(open_=False):
    """Round steel door set in a wall. 2 m wide, drawn on the wall face."""
    s = wall("vaultdoor" + ("_open" if open_ else ""), 48, 34)
    s.r(0, -31, 47, 0, OUT); s.r(1, -30, 46, -1, "525c6e")
    s.r(1, -30, 46, -29, "7c889c")
    if open_:
        s.el(7, -30, 40, 0, "0b0a12", "98a4b8")
        s.r(12, -8, 35, 0, "14131e")
    else:
        s.el(6, -31, 41, 1, "8a95a8", OUT); s.el(9, -28, 38, -2, "a9b4c6", "6c7688")
        s.el(17, -21, 30, -9, "707b8e", OUT)
        for a in range(5):
            t = a * math.tau / 5 - math.pi / 2
            s.ln(23, -15, round(23 + math.cos(t) * 8), round(-15 + math.sin(t) * 8), "e8c060", 1)
        s.el(21, -17, 26, -13, "e8c060", OUT)
        for a in range(10):
            t = a * math.tau / 10
            s.p(round(23.5 + math.cos(t) * 13), round(-15 + math.sin(t) * 12), "e4ecf6")
        s.frame(42, -19, 46, -12, "232838"); s.glow(43, -18, 45, -17, "ff5040")
    return s


def deposit(wreck=False):
    s = S("deposit" + ("_x" if wreck else ""), 48, 12, 26)
    s.box(0, 0, 48, 12, 26, "98a0b0", "5c6474")
    for row in range(4):
        for k in range(7):
            x, y = 2 + k * 6 + k // 3, -13 + row * 6
            out_ = wreck and s.rng.random() < .55
            s.frame(x, y, x + 5, y + 5, "12121b" if out_ else "8f9aac", "3c4454")
            if not out_:
                s.p(x + 1, y + 1, "c8d2e0"); s.p(x + 3, y + 3, BRASS)
    return s


def goldstack(n):
    s = S(f"gold{n}", 30, 18, 12)
    s.box(0, 2, 30, 15, 4, "8a6a4c", "54402f")
    for k in range(n):
        row, i = [(0, 0), (0, 1), (0, 2), (1, 0), (1, 1), (2, 0)][k]
        x, y, z = 2 + i * 9 + row * 4, 4, 4 + row * 4
        s.box(x, y, 9, 9, 4, "ffcf4a", "c8862a", z=z); s.r(x + 2, y - z - 2, x + 5, y - z - 2, "fff6c4")
    return s


def cashpile(n):
    s = S(f"cash{n}", 30, 18, 12)
    s.box(0, 2, 30, 15, 4, "8a6a4c", "54402f")
    for k in range(n):
        row, i = [(0, 0), (0, 1), (0, 2), (1, 0), (1, 1), (2, 0)][k]
        x, z = 2 + i * 9 + row * 4, 4 + row * 4
        s.box(x, 4, 9, 9, 4, "7fc07a", "3f7c50", z=z); s.r(x + 3, 4 - z - 3, x + 5, 4 - z + 3, "f2ead6")
    return s


def painting(i):
    s = wall(f"painting{i}", 22, 24)
    s.frame(0, -22, 21, -5, BRASS); s.r(2, -20, 19, -7, OUT)
    if i == 0:
        s.r(3, -19, 18, -8, "e88a5c"); s.r(3, -19, 18, -16, "6a5aa8"); s.el(9, -17, 14, -12, "ffd870"); s.r(3, -11, 18, -8, "2c4a70")
    elif i == 1:
        s.r(3, -19, 18, -8, "2c5a50"); s.el(8, -18, 14, -11, "e8b898"); s.r(6, -11, 16, -8, "8c2338"); s.r(8, -19, 14, -17, "3a2018")
    else:
        s.r(3, -19, 18, -8, "f2ead6"); s.r(4, -18, 9, -12, "d8483f"); s.r(11, -15, 17, -9, "3f7fb0"); s.ln(4, -9, 17, -18, OUT)
    return s


def rope():
    s = S("rope", 40, 8, 14)
    for x in (0, 35):
        s.el(x, 2, x + 5, 7, "b8862c", OUT); s.r(x + 2, -12, x + 3, 4, BRASS); s.el(x + 1, -14, x + 4, -11, "ffe08a", OUT)
    for k in range(31):
        y = -8 + round(5 * math.sin(math.pi * k / 30))
        s.r(4 + k, y, 4 + k, y + 1, "b8283c")
    return s


def register_all():
    for k in ["ring", "neck", "watch", "gold", "gems"]:
        case(k); case(k, "open"); case(k, "broken")
    crown(); crown("x"); counter_jw(); counter_jv(); guitars()
    for i in range(3):
        amp(i); painting(i)
    tvs(); oddshelf(); oddshelf(True); drumkit(); bench(); exec_desk(); throne(); sofa(); palm()
    security_desk(); vaultdoor(); vaultdoor(True); deposit(); deposit(True); rope()
    for n in range(0, 7):
        goldstack(n); cashpile(n)


if __name__ == "__main__":
    register_all()
    sheet().save("sheet.png")

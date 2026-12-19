"""The hideout: a lock-up under the tracks, furnished from jobs."""
from kit import *
from pawn import wall, sofa


def tv(on=True):
    s = S("tv" if on else "tv_off", 38, 14, 14)
    s.box(0, 2, 38, 12, 6, "6b4632", "402820")
    s.box(8, 2, 22, 9, 13, "3c3848", "22202c", z=5)
    if on:
        s.glow(10, -5, 24, 3, "58b8f0", .85)
        s.r(10, 1, 24, 3, "2f6a4a"); s.r(12, -2, 14, 1, "f0e0c0"); s.r(19, -1, 21, 1, "d8483f")
        s.r(10, -5, 24, -5, "c8f0ff")
    else:
        s.r(10, -5, 24, 3, "14131e"); s.ln(12, 0, 16, -4, "343448")
    s.p(27, -4, "e8e0d0"); s.p(27, -1, "e8e0d0")
    s.ln(17, -12, 12, -17, "9aa0b0"); s.ln(20, -12, 25, -17, "9aa0b0")
    return s


def table():
    s = S("lowtable", 34, 18, 7)
    top, _ = s.box(0, 0, 34, 18, 7, "8f5c3a", "57351f")
    s.grain(top, "8f5c3a", 3)
    s.poly([(4, -4), (17, -5), (18, 6), (5, 7)], "e8dcc0", OUT)
    s.poly([(6, -2), (16, -3), (6, 5)], "f0b040"); s.p(8, 0, "d8483f"); s.p(11, -1, "d8483f"); s.p(8, 3, "d8483f")
    for x, y, c in [(22, -4, "3f9f6a"), (27, 2, "8a4a2a"), (23, 4, "d8483f")]:
        s.el(x, y, x + 3, y + 3, c, OUT); s.p(x + 1, y + 1, "f6f0e2")
    return s


def planning():
    """The job wall: map of the city, photographs, string."""
    s = wall("planning", 84, 34)
    s.frame(0, -32, 83, -2, "a8794c", "4a2e20")
    s.r(1, -31, 82, -31, "c89a64")
    s.speckle((2, -30, 81, -4), "a8794c", 60, (-1, 1))
    s.frame(22, -30, 61, -5, "d8ceb0", "6a5a44")
    for x in range(26, 61, 7):
        s.r(x, -29, x, -6, "b4a888")
    for y in range(-26, -6, 5):
        s.r(23, y, 60, y, "b4a888")
    s.r(23, -13, 60, -11, "8fb4c0"); s.r(44, -29, 46, -6, "c8b890")
    s.r(30, -24, 34, -21, "88a868")
    for x, y, c in [(33, -18, "ff4c8c"), (51, -22, "ffc040"), (40, -9, "8a8a96"), (56, -9, "8a8a96")]:
        s.el(x - 1, y - 1, x + 2, y + 2, c, OUT)
    for i, (x, y) in enumerate([(4, -29), (4, -16), (66, -30), (67, -17)]):
        s.frame(x, y, x + 12, y + 10, "f4efe0", "5a4a40")
        c = ["5a3a70", "3a6a60", "8a5a30", "4a5a80"][i]
        s.r(x + 2, y + 2, x + 10, y + 7, c); s.r(x + 4, y + 4, x + 7, y + 7, tone(c, 3))
        s.p(x + 6, y, "d8283c")
    for a, b in [((10, -25), (33, -18)), ((10, -12), (33, -18)), ((72, -26), (51, -22)), ((72, -12), (51, -22))]:
        s.ln(*a, *b, "d8283c")
    return s


def gunrack():
    s = wall("gunrack", 60, 30)
    s.frame(0, -28, 59, -3, "39404e"); s.r(1, -27, 58, -27, "566072")
    for y in range(-25, -4, 4):
        for x in range(3, 58, 4):
            s.p(x, y, "242935")
    s.r(6, -24, 32, -22, "23242e"); s.r(6, -24, 14, -20, "8a5436"); s.r(18, -21, 22, -20, "8a5436")
    s.r(6, -16, 24, -14, "15161e"); s.r(12, -14, 14, -9, "15161e"); s.r(6, -16, 9, -12, "15161e"); s.r(19, -14, 20, -11, "15161e")
    s.r(38, -24, 48, -22, "9aa4b4"); s.r(38, -22, 40, -18, "6a4430")
    s.r(38, -15, 46, -13, "15161e"); s.r(38, -13, 40, -9, "15161e")
    s.ln(51, -24, 54, -7, "b07a48", 2)
    s.r(6, -24, 32, -24, "6a7080"); s.r(6, -16, 24, -16, "5a6070")
    return s


def ammobox():
    s = S("ammobox", 22, 13, 8)
    s.box(0, 0, 22, 13, 8, "5f7048", "3c4a30")
    s.r(8, -6, 13, -5, "c8d0a0"); s.r(2, 5, 19, 10, "2c3826"); s.text(3, 5, "AMMO", "e8d070")
    return s


def workbench():
    s = S("workbench", 60, 19, 12)
    top, _ = s.box(0, 0, 60, 19, 12, "a8804c", "4a3a3c")
    s.grain(top, "a8804c", 3)
    s.r(3, 9, 26, 16, "2c2630")
    s.r(33, 8, 57, 17, "b8383c"); s.r(36, 10, 54, 10, "e8a0a0"); s.r(36, 13, 54, 13, "e8a0a0")
    s.box(4, -2, 9, 7, 5, "4a6a94", "2c4260", z=9); s.r(7, -12, 9, -10, "c8d0dc")
    s.frame(18, -8, 30, 1, "2f6a50"); s.p(21, -5, "ffd257"); s.p(25, -3, "ff5040"); s.r(20, -2, 27, -2, "c8e0a0"); s.p(23, -6, "c8d0dc")
    s.ln(35, -7, 42, 0, "c8d0dc", 2); s.ln(45, -8, 45, 1, "d8483f", 2); s.r(44, -9, 46, -8, "c8d0dc")
    s.frame(49, -7, 57, 1, "e0a838"); s.r(50, -5, 56, -5, "8a5a18"); s.r(50, -3, 56, -3, "8a5a18")
    return s


def toolwall():
    s = wall("toolwall", 48, 26)
    s.frame(0, -25, 47, -4, "c8a470", "5a3c28")
    for y in range(-22, -5, 4):
        for x in range(3, 46, 4):
            s.p(x, y, "98744a")
    s.ln(5, -22, 5, -9, "d8483f", 2); s.r(4, -23, 7, -21, "9aa4b4")
    s.r(12, -22, 19, -20, "9aa4b4"); s.r(15, -20, 16, -9, "8a5436")
    s.el(24, -22, 33, -13, None, "3f4658"); s.r(28, -13, 29, -8, "3f4658")
    s.ln(38, -22, 43, -9, "3f7fb0", 2)
    return s


def wardrobe():
    s = S("wardrobe", 44, 13, 26)
    s.r(1, -24, 42, -21, OUT); s.r(1, -23, 42, -22, "9aa4b4")
    for x in (1, 41):
        s.r(x - 1, -24, x + 2, 11, OUT); s.r(x, -23, x + 1, 10, "7a8494")
    s.r(0, 10, 43, 12, OUT); s.r(1, 11, 42, 11, "59617a")
    for k, c in enumerate(["e8542e", "2fb0a0", "e0b02c", "4a54a0", "d04888", "e8e2d2"]):
        x = 4 + k * 6
        b = -(k % 2) * 3
        s.r(x, -20, x + 6, 2 + b, OUT); s.r(x + 1, -19, x + 5, 1 + b, c)
        s.r(x + 1, -19, x + 1, b, tone(c, 1.6)); s.r(x + 5, -18, x + 5, 1 + b, tone(c, -1.4))
        s.p(x + 3, -21, "c8d0dc")
    for x, c, t in [(6, "e8e2d2", "2a2230"), (15, "c83c48", "f0ece0"), (26, "59617a", "e0a838")]:
        s.r(x, 5, x + 6, 9, OUT); s.r(x + 1, 6, x + 5, 8, c); s.r(x + 1, 8, x + 5, 8, t)
    return s


def maskshelf():
    s = wall("maskshelf", 48, 24)
    s.r(0, -9, 47, -6, OUT); s.r(1, -8, 46, -7, "9a6a44")
    for k, (c, t) in enumerate([("f0ece0", "owl"), ("e88a3c", "fox"), ("8fa0b8", "cat"), ("d8586c", "pig")]):
        x = 3 + k * 11
        s.el(x, -20, x + 8, -9, c, OUT)
        if t != "pig":
            s.r(x, -22, x + 2, -19, OUT); s.r(x + 6, -22, x + 8, -19, OUT); s.p(x + 1, -20, c); s.p(x + 7, -20, c)
        s.r(x + 2, -16, x + 3, -15, OUT); s.r(x + 5, -16, x + 6, -15, OUT)
        s.r(x + 3, -13, x + 5, -12, "e8a030" if t == "owl" else tone(c, -2))
    return s


def fridge():
    s = S("fridge", 20, 17, 24)
    s.box(0, 0, 20, 17, 24, "7fb8a8", "5a9486")
    s.r(1, 2, 18, 2, "39685e"); s.r(15, -5, 16, 0, "e0ecea"); s.r(15, 5, 16, 10, "e0ecea")
    s.r(4, -5, 7, -2, "f2c83f"); s.r(9, -4, 11, -2, "d8483f"); s.r(5, 6, 9, 11, "f4efe0"); s.r(6, 8, 8, 8, "8a8a96")
    s.r(3, -20, 9, -13, "c08a52"); s.r(3, -20, 9, -20, "e0b078")
    return s


def kitchen():
    s = S("kitchen", 46, 16, 12)
    s.box(0, 0, 46, 16, 12, "d0c4ac", "7a6a5c")
    s.frame(3, -9, 17, 1, "3c3f4e")
    for x, y in [(4, -8), (11, -8), (4, -3)]:
        s.el(x, y, x + 5, y + 4, "1b1c28", "6a7080")
    s.glow(13, -2, 15, -2, "ff5a30")
    s.frame(24, -8, 37, -1, "98a4b4"); s.r(26, -6, 35, -3, "5a6474"); s.r(30, -10, 31, -6, "d8e0ea")
    s.r(40, -8, 43, -4, "d8483f"); s.r(39, -1, 43, 1, "f4efe0")
    for x in (15, 30):
        s.r(x, 5, x, 14, "57483e")
    for x in (13, 17, 32):
        s.p(x, 8, "d8c8a8")
    return s


def arcade():
    s = S("arcade", 22, 19, 26)
    s.box(0, 0, 22, 19, 26, "4a3a8c", "2c2258")
    s.glow(2, -8, 19, -5, "ffd040", .9); s.r(5, -7, 16, -7, "b03050")
    s.r(2, -3, 19, 6, OUT); s.glow(3, -2, 18, 5, "30206a", .9)
    for x, y, c in [(5, 0, "ff5aa0"), (9, 0, "ff5aa0"), (13, 0, "ff5aa0"), (7, 2, "60f0c0"), (11, 2, "60f0c0"), (10, 4, "ffffff")]:
        s.glow(x, y, x + 1, y, c)
    s.r(2, 8, 19, 11, "6a56b8"); s.r(5, 8, 6, 9, "d8483f"); s.p(12, 9, "f2c83f"); s.p(14, 9, "60ff90"); s.p(16, 9, "3f9fd6")
    s.r(8, 14, 13, 16, "14121e"); s.p(10, 15, "ffb040")
    return s


def jukebox():
    s = S("jukebox", 24, 15, 22)
    s.box(0, 0, 24, 15, 22, "8a3c2c", "5c241c")
    s.glow(2, -6, 4, 11, "ff9040", .8); s.glow(19, -6, 21, 11, "ff9040", .8); s.glow(4, -7, 19, -5, "ffd070", .8)
    s.frame(6, -3, 17, 4, "2a3a5a"); s.el(7, -2, 13, 3, "15161e"); s.p(10, 0, "d8483f"); s.r(14, -1, 16, 2, "f2ead6")
    s.r(6, 6, 17, 11, "c88a3c")
    for x in range(7, 17, 2):
        s.r(x, 7, x, 10, "5c3a1c")
    return s


def bag():
    s = S("punchbag", 15, 12, 30)
    s.r(7, -30, 7, -18, "9aa4b4")
    s.el(0, -19, 14, 5, "a8343c", OUT)
    s.r(0, -12, 14, -3, OUT); s.r(1, -12, 13, -3, "a8343c")
    s.r(3, -14, 4, -2, "d86068"); s.r(1, -9, 13, -8, "e8e2d2"); s.r(11, -12, 13, -1, "7c2430")
    return s


def target(hit=False):
    s = S("target_x" if hit else "target", 17, 10, 24)
    s.r(7, 0, 9, 7, "6a4430"); s.r(3, 6, 13, 8, "4a3024")
    if hit:
        s.box(0, 2, 17, 6, 2, "d8c8a0", "a89060")
        return s
    s.poly([(3, 2), (3, -8), (5, -11), (5, -19), (11, -19), (11, -11), (13, -8), (13, 2)], "e8dcc0", OUT)
    s.el(5, -20, 11, -12, "e8dcc0", OUT)
    s.el(5, -8, 11, -2, "d8483f"); s.el(7, -6, 9, -4, "f4efe0")
    return s


def bed():
    s = S("bed", 28, 50, 8)
    s.box(0, 0, 28, 50, 6, "8c8474", "57504a")
    s.r(2, 10, 25, 41, "4a6a8c"); s.r(2, 10, 25, 12, "e8e2d2")
    for y in range(16, 41, 6):
        s.r(2, y, 25, y, "5f82a6")
    s.frame(5, -4, 22, 7, "f0ece0"); s.r(8, 1, 17, 2, "cfc8b8")
    s.poly([(18, 14), (26, 16), (25, 28), (20, 24)], "3a5674")
    return s


def toolchest():
    s = S("toolchest", 26, 16, 16)
    s.box(0, 0, 26, 16, 16, "c83c3c", "8e2630")
    for k in range(3):
        s.r(2, 1 + k * 4, 23, 3 + k * 4, "b03038"); s.r(9, 2 + k * 4, 16, 2 + k * 4, "e0e6ee")
    s.r(4, -12, 10, -6, "3a3f50"); s.ln(14, -11, 20, -6, "c8d0dc", 2)
    return s


def tyres():
    s = S("tyres", 24, 22, 12)
    for x, y in [(0, 4), (2, -2), (1, -8)]:
        s.el(x, y - 4, x + 20, y + 14, "23232e", OUT); s.el(x + 2, y - 3, x + 18, y + 10, "32323f")
        s.el(x + 6, y, x + 14, y + 7, "0f0e16", "8a94a4")
    return s


def drum(c, n):
    s = S(f"drum{n}", 17, 14, 16)
    s.el(0, 2, 16, 13, c, OUT)
    s.r(0, -8, 16, 7, OUT); s.r(1, -8, 15, 8, c); s.r(1, -8, 3, 8, tone(c, 1.2)); s.r(12, -8, 15, 8, tone(c, -1.4))
    s.r(1, -1, 15, -1, tone(c, -1.8)); s.r(1, 5, 15, 5, tone(c, -1.8))
    s.el(0, -14, 16, -3, tone(c, .8), OUT); s.el(10, -11, 13, -8, OUT)
    return s


def tarp():
    s = S("tarp", 46, 28, 12)
    s.poly([(2, 26), (0, 8), (6, -8), (20, -12), (36, -9), (45, 2), (44, 25), (24, 27)], "4f6a78", OUT)
    s.poly([(7, -6), (20, -10), (34, -7), (40, 3), (24, 7), (8, 4)], "688594")
    for a, b in [((8, 4), (3, 24)), ((24, 7), (24, 25)), ((40, 3), (42, 23)), ((20, -10), (24, 7))]:
        s.ln(*a, *b, "3a4f5c")
    s.ln(1, 16, 44, 15, "d8a83c"); s.ln(14, -10, 13, 25, "d8a83c")
    return s


def planks():
    """Boarded doorway: space to grow into."""
    s = wall("planks", 44, 32)
    s.r(0, -30, 43, 0, "0f0d17")
    for k, (y, dx) in enumerate([(-28, 0), (-21, 1), (-14, -1), (-7, 1)]):
        c = ["9a6a44", "8a5c3a", "a87448", "8f6040"][k]
        s.poly([(0, y + dx), (43, y - dx), (43, y - dx + 5), (0, y + dx + 5)], c, OUT)
        s.p(3, y + 2, "c8d0dc"); s.p(40, y + 2, "c8d0dc"); s.r(8 + k * 5, y + 2, 18 + k * 5, y + 2, tone(c, -1))
    s.poly([(7, -22), (36, -20), (35, -10), (6, -12)], "f2c83f", OUT)
    s.text(14, -18, "SOON", "2a2230")
    return s


def lamp_floor():
    s = S("floorlamp", 13, 11, 26)
    s.el(2, 5, 10, 10, "3a3848", OUT); s.r(6, -18, 6, 7, "8a94a4")
    s.poly([(2, -16), (4, -25), (9, -25), (11, -16)], "f0c070", OUT); s.glow(3, -16, 10, -15, "fff0b8"); s.r(5, -23, 6, -18, "ffe0a0")
    return s


def radio():
    s = S("radio", 22, 8, 12)
    s.box(0, 0, 22, 8, 10, "3c3f50", "262836")
    s.el(1, 0, 7, 6, "15161e", "8a94a4"); s.el(14, 0, 20, 6, "15161e", "8a94a4"); s.glow(9, 1, 12, 2, "60f0c0")
    s.r(8, 4, 13, 5, "8a94a4"); s.r(3, -10, 18, -10, "8a94a4")
    return s


def whiteboard():
    s = wall("records", 40, 26)
    s.frame(0, -25, 39, -4, "eef2f2", "8a94a4")
    s.text(6, -22, "RECORDS", "c83c48")
    for y in (-14, -10):
        s.r(4, y, 22, y, "8a94a4"); s.r(28, y, 35, y, "3f9f6a")
    return s


def register_all():
    tv(); tv(False); table(); planning(); gunrack(); ammobox(); workbench(); toolwall(); wardrobe(); maskshelf(); fridge()
    kitchen(); arcade(); jukebox(); bag(); target(); target(True); bed(); toolchest(); tyres()
    drum("3f7fb0", 0); drum("d8783c", 1); tarp(); planks(); lamp_floor(); radio(); whiteboard(); sofa("b05a3c", "couch")


if __name__ == "__main__":
    import sys
    import street
    if sys.argv[1] == "den":
        register_all()
    else:
        street.register_all()
    sheet().save(sys.argv[2])

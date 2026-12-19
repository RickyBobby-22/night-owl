"""Things you hold, throw, drop or pick up, plus the larger icons the weapon wheel uses."""
from kit import OUT, S, tone


def pix(name, rows, pal, grip=None, m=1, glow=None, outline=True):
    """A sprite from character rows. '.' is empty. grip moves the origin so a hand can hold it."""
    w, h = max(len(r) for r in rows), len(rows)
    s = S(name, w, h, 0, m=m, shadow=False)
    if outline:
        for y, row in enumerate(rows):
            for x, c in enumerate(row):
                if c in ". ":
                    continue
                for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    X, Y = x + a, y + b
                    if not (0 <= Y < h and 0 <= X < len(rows[Y]) and rows[Y][X] not in ". "):
                        s.r(X, Y, X, Y, OUT)
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c not in ". ":
                s.r(x, y, x, y, pal[c])
                if glow and c in glow:
                    s.r(x, y, x, y, pal[c], e=True)
    if grip:
        s.ox += grip[0]; s.oy += grip[1]
    return s


STEEL = {"k": "23232d", "d": "363643", "m": "565b6b", "l": "8a93a6", "w": "c6d0de", "b": "7a4a2a", "B": "a8693a", "c": "c9974a",
         "r": "c8423a", "y": "f2c14e", "o": "e8843a", "g": "5f8a4e", "G": "8fbf6a", "p": "e86aa0", "s": "39404f", "e": "e8ecf2", "t": "3fb8b0", "n": "1a1a22"}


def held():
    """In the hand, pointing east. Grip is where the near hand closes."""
    P = STEEL
    pix("h_pistol", ["lmmmmmk", "ddddddk", "bd.....", "bb....."], P, (1, 2))
    pix("h_silent", ["lmmmmkkkkkk", "dddddknnnnn", "kd.........", "kk........."], P, (1, 2))
    pix("h_revolver", [".wllllllw", "Bmwmdddd.", "BBmm.....", "bB......."], P, (1, 2))
    pix("h_smg", ["..kmmmmmk....", "kkddddddkkkk.", "k..dk.dd.....", "...kk.dd.....", "......kk....."], P, (4, 2))
    pix("h_shotgun", ["....lmmmmmmmmmmw", "BBbmddBBBBdddddd", "BBb..b.bbbb.....", "bb.............."], P, (5, 1))
    pix("h_bat", ["........bBBBBBB.", "kkbbbbBBBBBBccBB", "kkbbbbbBBBBBBBBB", "........bbbbbbb."], P, (1, 1))
    pix("h_crowbar", ["rr............r.", "r..............r", "rrrrrrrrrrrrrrrr"], P, (4, 2))
    pix("h_guitar", ["....ooo.oo......", "...oyyyoyyo....k", "...oynnyykbbbbbk", "...oyyyoyyo....k", "....ooo.oo......"], P, (12, 2))
    pix("h_smoke", [".kl.", "gGGg", "gGGg", "gggg"], P, (1, 2))
    pix("h_coin", ["yc", "cy"], P, (1, 1))
    pix("h_c4", ["ooooo", "oknko", "ooroo", "ccccc"], P, (2, 2))
    pix("h_lever", ["kkmmmmmmmmkw", "kddddddddd..", "..b..k......", "..b..k......"], P, (3, 2))


def icons():
    P = STEEL
    pix("i_hands", ["...ee.ee......", "..eeeeeeee....", ".eeeeeeeeee...", ".eeeeeeeeeee..", ".eeeeeeeeeee..", "..eeeeeeeee...", "...eeeeeee....", "...mmmmmmm....", "...dddddddd..."], P)
    pix("i_bat", ["......................BBBBBB..", "................BBBBBBBcccccBB", "kkk.......bBBBBBBccccBBBBBBBBB", "kkkbbbbbbbBBBBBBBBBBBBBBBBBBBB", "kkk.......bbbbbbbbbbbbbbbbbbBb", "................bbbbbbbbbbbbb.", "......................bbbbbb.."], P)
    pix("i_crowbar", [".rrr..........................", "rr.rr.........................", "r...rr....................rr..", ".....rrrrrrrrrrrrrrrrrrrrrrrrr", ".....rrrrrrrrrrrrrrrrrrrrr..rr", "..............................."], P)
    pix("i_pistol", ["lllllllllllllllllm..", "mmmmmmmmmmmmmmmmmmk.", "mkmkmmmdddddddmmmmk.", "dddddddddddddddddd..", ".bBBddkkkddd........", ".bBBd.k..k..........", ".bBBd..kk...........", "bBBBk...............", "bBBB................", "kkkk................"], P)
    pix("i_silent", ["llllllllllllkkkkkkkkkkkkkk", "mmmmmmmmmmmmknnnnnnnnnnnnk", "mkmkmmddddmmksssssssssssk.", "ddddddddddddkkkkkkkkkkkkk.", ".kdddkkkdd................", ".kddd.k.k.................", ".kdd..kk..................", "kddd......................", "kddd......................", "kkkk......................"], P)
    pix("i_revolver", ["..w.llllllllllllllllw..", "..mllllllllllllllllllw.", ".mmmwlwlwmmmmmmmmmmmm..", "BBmmlwlwlmddddddddd....", "BBBmwlwlwm.............", "BBBBdkkkd..............", ".bBBd.k.k..............", ".bBBB.kk...............", "..bBBB.................", "..bbBB................."], P)
    pix("i_smg", ["......kmmmmmmmmmmk........", "......mllllllllllmmk......", "kkkkkkddddddddddddddkkkkk.", "k....kddkdkdkdkdddddk.....", "k....kdddddddddddkk.......", "kkkkk..kdd...dddd.........", ".......kdd...dmmd.........", ".......kkk...dmmd.........", ".............dmmd.........", ".............dmmd.........", ".............kkkk........."], P)
    pix("i_shotgun", ["..........lllllllllllllllllllllw", ".....bmmmmmmmmmmmmmmmmmmmmmmmmmk", "BBBBBbmmwwwmddbBBBBBBBbdddddddd.", "BBBBBBbdddddd.bBcBcBcBb.........", "BBBBBb..kk.k..bbbbbbbbb.........", "bbbb.....kk.....................", "bb.............................."], P)
    pix("i_guitar", ["......oooo...ooo..........", ".....oyyyyoooyyyo.........", "....oyyyyyyyyyyyyo.....kkk", "....oyynnnyywwwbbbbbbbbbbk", "....oyynnnyywwwbbbbbbbbbbk", "....oyyyyyyyyyyyyo.....kkk", ".....oyyyyoooyyyo.........", "......oooo...ooo.........."], P)
    pix("i_smoke", ["...kll....", "..kkkkll..", "..mmmmkl..", ".gGGGGgl..", ".gGGGGg...", ".geeeeg...", ".gGGGGg...", ".gGGGGg...", ".gggggg...", "..gggg...."], P)
    pix("i_coin", ["..yyyy..", ".yeyyyc.", "yeycyyyc", "yyccyyyc", "yyyccyyc", "yyycyycc", ".yyyycc.", "..cccc.."], P)
    pix("i_c4", ["oooooooooooo", "occcccccccco", "ockkkkkkcooo", "ockrrrkkcooo", "ockkkkkkcooo", "occcccccccco", "oooooooooooo", "kkkkkkkkkkkk"], P)
    pix("i_lever", ["....................lllllllllw..", "BBBBb.mmmmmmmmmmmmmmmmmmmmmmmk..", "BBBBBbddddddddddddbbbbbbbb......", "BBBb...kk..k....................", "bb......kkk....................."], P)
    pix("i_vest", ["ss....ss", "sss..sss", "ssssssss", "smsmmsms", "ssssssss", "smsmmsms", "ssssssss"], P)


def loose():
    P = STEEL
    for i, rows in enumerate((["GGGGGGG", "GgeeegG", "GGGGGGG", "ggggggg"], [".GGGGG.", "GGeeGGG", "GgGGGgG", ".ggggg."])):
        pix(f"p_cash{i}", rows, P)
    pix("p_coin", ["yy", "yc"], P); pix("p_ring", [".e.", "y.y", ".y."], P, glow="e"); pix("p_watch", ["cec", "ece", "cec"], P)
    pix("p_neck", ["y...y", ".y.y.", "..p.."], P, glow="p"); pix("p_gold", [".yyyy.", "yyeeyy", "cccccc"], P); pix("p_gem", [".t.", "tet", ".t."], P, glow="e")
    pix("p_smokes", ["eee", "rrr", "rrr"], P); pix("p_snack", ["opo", "oyo", "opo"], P); pix("p_key", ["yy.....", "y.yyyyy", "yy..y.y"], P)
    pix("p_note", ["eeeee", "emmme", "eeeee", "emmee"], P); pix("p_crown", ["y..y..y", "yy.y.yy", "yryryry", "ccccccc"], P, glow="r")
    pix("p_odd", [".ee.", "erre", ".ee.", "cccc"], P); pix("p_ammo", ["yyy", "ccc", "ggg"], P); pix("p_vest", ["ss.ss", "sssss", "smsms", "sssss"], P)
    pix("p_bar", [".yyyyyyyyyy.", "yeeeeeeeeeey", "yyyyyyyyyyyy", "cccccccccccc", "cccccccccccc"], P)
    # things big enough to need both arms
    s = S("bottle", 12, 10, 12, m=4)
    s.r(1, -11, 10, 9, OUT); s.r(2, -10, 9, 8, "d9dee6"); s.r(2, -10, 3, 8, "f4f7fa"); s.r(8, -10, 9, 8, "98a2b2"); s.r(2, -3, 9, 1, "d8483f"); s.r(4, -14, 7, -11, OUT); s.r(5, -13, 6, -11, "8a93a6")
    s = S("lootsafe", 22, 18, 14)
    s.box(0, 0, 22, 18, 14, "717b92", "4a5268"); s.r(5, 7, 10, 12, OUT); s.r(6, 8, 9, 11, "c6d0de"); s.r(14, 7, 16, 12, "c9974a")
    s = S("duffel", 20, 10, 7, m=3)
    s.r(1, -4, 18, 8, OUT); s.r(2, -3, 17, 7, "2f3446"); s.r(2, -3, 17, -2, "4a5270"); s.r(6, -5, 7, 7, "8a93a6"); s.r(12, -5, 13, 7, "8a93a6")
    for k, c in (("o_smash", "f2c14e"), ("o_dot", "ffffff")):
        pix(k, ["..w..", ".www.", "wwwww", ".www.", "..w.."], {"w": c}, outline=False)
    pix("car_hole", ["kkk", "knk", "kkk"], P, outline=False)


def register_all():
    held(); icons(); loose()

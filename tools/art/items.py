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
    # a straight tube, a vented barrel shroud and the magazine in front of the grip
    pix("h_smg", [".lmmmmmkkkkkk", ".dddddknknknk", "sd.dk........", "ss.dk........", "...kdk.......", "....kk......."], P, (1, 2))
    pix("h_carbine", ["..kmmmmmk....", "kkddddddkkkk.", "k..dk.dd.....", "...kk.dd.....", "......kk....."], P, (4, 2))
    pix("h_flash", [".kk.", "wlmk", "lnlk", "wlmk"], P, (1, 2))
    pix("h_jam", ["k..k", "k..k", "dddd", "dGrd", "dddd"], P, (2, 3))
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
    pix("i_smg", ["...k.....................k", "..lllllllllllllmkkkkkkkkkk", ".kmmmmmmmmmmmmmmknnknnknnk", ".kmmmkkkkkkmmmmmmkkkkkkkkk", ".kddddddddddddddd.........", "..sssskkk.dmmmd...........", "..ssss..k.dmmmd...........", "..ssssskk.dmmmd...........", ".ssss......dmmmd..........", ".ssss......dmmmd..........", ".kkkk......dmmmd..........", "............dmmmd.........", "............kkkkk........."], P)
    pix("i_flash", ["...lkk....", "..lllkkk..", "..kkkk.k..", ".wlllmk.k.", ".wnlnmk...", ".wlllmk...", ".wnlnmk...", ".wlllmk...", ".wnlnmk...", "..kkkk...."], P)
    pix("i_jam", ["k.....k.....k.", "m.....m.....m.", "m.....m.....m.", "m.....m.....m.", "kkkkkkkkkkkkkk", "kssssssssssssk", "ksGGssmmmmmssk", "ksGGssnnnnnssk", "kssssssssssssk", "ksrrssmmmmmssk", "kkkkkkkkkkkkkk"], P)
    # tools you own for good: they ride in your pockets and change what E offers
    pix("i_picks", ["l..........m....", "ll.........mm...", ".l..........m...", ".l..l.......m...", ".l..l.......m...", ".l..l......mm...", "BBB.BB....BBB...", "bBb.bB....bBb...", "bBb.bB....bBb..."], P)
    pix("i_propicks", ["kkkkkkkkkkkkkkkkkk", "kl.l.ll.l..l.ww..k", "kl.l..l.ll.l..w..k", "kl.l..l..l.ll.w..k", "kcccccccccccccccck", "kBbBbBbBbBbBbBbBbk", "kBbBbBbBbBbBbBbBbk", "kkkkkkkkkkkkkkkkkk"], P)
    pix("i_cutter", ["..........ww..", ".........wllw.", "........rrww..", ".......rrr....", "......rrr.....", ".....rrr......", "..kkkkr.......", ".kmmmkk.......", "kmlllmk.......", "kmlllmk.......", ".kmmmk........", "..kkk........."], P)
    pix("i_stetho", ["kk......kk..", "k........k..", "k........k..", "k........k..", ".k......k...", "..k....k....", "...kkkk.....", "....k.......", "....k...www.", "....kk.wlllw", "......kwlllw", "........www."], P)
    pix("i_grinder", ["...kkk..............", "..kwwwk.............", ".kwlllwkkkkkkkkkkk..", ".wllmllwyyyyyyyyyyk.", ".wlmkmlwyyyyyyyyyyyk", ".wllmllwooooooooooyk", ".kwlllwkkkkkkkkkkkk.", "..kwwwk.....kk......", "...kkk......kk......"], P)
    pix("i_drill", ["......yyyyyyyyyy....", "llllkkyyyyyyyyyyk...", "wwwwwkkyyyyykkkyk...", "llllkkooooooooook...", "......kkkkkkyyyk....", "...........kyyyk....", "...........kyyyk....", "..........kyyyk.....", ".........kkkkkkk....", ".........kssssskk...", ".........kkkkkkkk..."], P)
    pix("i_bag", ["......kkkkkk......", ".....k......k.....", "..kkkkkkkkkkkkkk..", ".kssssssssssssssk.", "kssmmssssssssmmssk", "ksssmsssccsssmsssk", "ksssmsssccsssmsssk", "kssssssssssssssssk", ".kkkkkkkkkkkkkkkk."], P)
    pix("i_shoes", ["..kkkk..........", "..ksssk.........", "..kssssk........", "..ksssskkkk.....", ".kssswswsssskk..", ".kssssssssssssk.", "keeeeeeeeeeeeeek", ".kkkkkkkkkkkkkk."], P)
    pix("i_scanner", ["k.........", "k.........", "k.........", "kkkkkkkkk.", "kmmmmmmmk.", "kmGGGGGmk.", "kmGGGGGmk.", "kmmmmmmmk.", "kmkmkmkmk.", "kmmmmmmmk.", "kmkmkmkmk.", "kmmmmmmmk.", "kkkkkkkkk."], P)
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


def buttons():
    """Xbox prompts: the four face buttons in their own colours, then shoulders, sticks, pad and the two small ones."""
    dark, line, lit = "16161e", "8a93a6", "f2f4f8"
    for k, c in (("a", "6fd04a"), ("b", "f0584a"), ("x", "4a9cf2"), ("y", "f8c832")):
        s = S("b_" + k, 11, 11, 0, m=1, shadow=False)
        s.el(0, 0, 10, 10, dark, c); s.text(4, 3, k.upper(), c)
    for k in ("lb", "rb"):
        s = S("b_" + k, 15, 11, 0, m=1, shadow=False)
        s.r(1, 1, 13, 9, line); s.r(2, 2, 12, 8, dark); s.p(1 if k == "lb" else 13, 1, "00000000"); s.text(4, 3, k.upper(), lit)
    for k in ("lt", "rt"):
        s = S("b_" + k, 15, 11, 0, m=1, shadow=False)
        s.poly([(4, 0), (10, 0), (13, 4), (13, 10), (1, 10), (1, 4)], dark, line); s.text(4, 4, k.upper(), lit)
    for k in ("l", "r"):
        s = S(f"b_{k}s", 11, 11, 0, m=1, shadow=False)
        s.el(0, 0, 10, 10, dark, line); s.el(2, 2, 8, 8, "3a3e4c"); s.text(4, 3, k.upper(), lit)
    for k, d in (("up", 0), ("right", 1), ("down", 2), ("left", 3)):
        s = S("b_d" + k, 11, 11, 0, m=1, shadow=False)
        s.r(3, 0, 7, 10, line); s.r(0, 3, 10, 7, line); s.r(4, 1, 6, 9, dark); s.r(1, 4, 9, 6, dark)
        x, y = ((4, 1), (7, 4), (4, 7), (1, 4))[d]
        s.r(x, y, x + 2, y + 2, lit)
    s = S("b_view", 11, 11, 0, m=1, shadow=False)
    s.el(0, 0, 10, 10, dark, line); s.r(3, 3, 6, 6, lit); s.r(4, 4, 5, 5, dark); s.r(5, 5, 8, 8, lit); s.r(6, 6, 7, 7, dark)
    s = S("b_menu", 11, 11, 0, m=1, shadow=False)
    s.el(0, 0, 10, 10, dark, line)
    for y in (3, 5, 7):
        s.r(3, y, 7, y, lit)


def register_all():
    held(); icons(); loose(); buttons()

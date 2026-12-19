"""Layouts. This file is the only place a map is described: the floor painter, the wall painter and
the game all read what it produces. Units are metres. Walls are half a metre thick."""
from kit import PX, REGISTRY

SEG = 1.5


class Map:
    def __init__(self, name, title, w, h, seed, outdoor):
        self.name, self.w, self.h, self.seed = name, w, h, seed
        self.d = {"name": name, "title": title, "w": w, "h": h, "walls": [], "doors": [], "windows": [], "objs": [], "lights": [],
                  "rooms": [], "marks": {}, "people": [], "ambient": outdoor}
        self.paint = []

    def floor(self, kind, x0, y0, x1, y1):
        self.paint.append(("fill", kind, x0, y0, x1, y1))

    def do(self, fn, *a, **k):
        self.paint.append((fn, a, k))

    def room(self, name, x0, y0, x1, y1, power="", lit=(0, 0, 0), staff=False, indoor=True):
        self.d["rooms"].append({"name": name, "rect": [x0, y0, x1 - x0, y1 - y0], "power": power, "lit": list(lit), "staff": staff, "indoor": indoor})

    def wh(self, x0, x1, y, style, r=8, t=7, strong=False, caps="", seg=SEG):
        """Horizontal wall: footprint y..y+.5, face looking south."""
        n = max(1, round((x1 - x0) / seg))
        for i in range(n):
            a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
            a, b = round(a * 4) / 4, round(b * 4) / 4
            self.d["walls"].append({"o": "h", "x": a, "y": y, "w": b - a, "h": .5, "r": r, "t": t, "style": style, "strong": strong,
                                    "cap_w": i == 0 and "w" in caps, "cap_e": i == n - 1 and "e" in caps})

    def wv(self, x, y0, y1, style="brick", strong=False, caps="", seg=SEG):
        n = max(1, round((y1 - y0) / seg))
        for i in range(n):
            a, b = round((y0 + (y1 - y0) * i / n) * 4) / 4, round((y0 + (y1 - y0) * (i + 1) / n) * 4) / 4
            self.d["walls"].append({"o": "v", "x": x, "y": a, "w": .5, "h": b - a, "r": 0, "t": 12, "style": style, "strong": strong,
                                    "cap_n": i == 0 and "n" in caps, "cap_s": i == n - 1 and "s" in caps})

    def door(self, o, x, y, size, hinge, name, **k):
        """o: h/v wall it sits in. x, y: start of the gap. hinge: 0 at the start, 1 at the end."""
        d = {"o": o, "x": x, "y": y, "size": size, "hinge": hinge, "name": name, "lock": "", "key": "", "mat": "wood"}
        d.update(k)
        self.d["doors"].append(d)

    def window(self, o, x, y, size, hp=1, name="window"):
        self.d["windows"].append({"o": o, "x": x, "y": y, "size": size, "hp": hp, "name": name})

    def obj(self, kind, x, y, **k):
        assert kind in REGISTRY, kind
        o = {"k": kind, "x": x, "y": y}
        o.update(k)
        self.d["objs"].append(o)

    def light(self, x, y, r, col, e=1.0, **k):
        """power: which breaker feeds it. low: cast shadows from furniture too. flick: a tired tube."""
        o = {"x": x, "y": y, "r": r, "col": col, "e": e, "power": "", "low": False}
        o.update(k)
        self.d["lights"].append(o)

    def mark(self, name, *pts):
        self.d["marks"][name] = [list(p) for p in pts]

    def person(self, kind, x, y, **k):
        o = {"kind": kind, "x": x, "y": y}
        o.update(k)
        self.d["people"].append(o)


def nite():
    m = Map("nite", "NITE OWL", 35, 25, 11, [.35, .36, .56])
    # ---- ground
    m.floor("roof", 0, 0, 35, 4.5)
    m.floor("asphalt", 0, 4.5, 7, 18.5)
    m.floor("alley", 28, 4.5, 35, 18.5)
    m.floor("pavement", 0, 18.5, 35, 20.75)
    m.floor("road", 0, 20.75, 35, 25)
    m.floor("mint", 7, 5, 21, 18.5)
    m.floor("lino", 21, 5, 28, 14.75)
    m.floor("restroom", 21, 14.75, 28, 18.25)
    m.do("bay", .75, 10.25, 5.75, 2.75); m.do("bay", .75, 13, 5.75, 2.75)
    m.do("oil", 2.5, 11.8, 18); m.do("oil", 3.4, 14.5, 13); m.do("oil", 12, 22.2, 16)
    m.do("mat", 15.6, 17.1, 1.8, .9)
    m.do("manhole", 10.2, 23.6); m.do("drain", 6.5, 20.85); m.do("drain", 25.5, 20.85)
    m.do("puddles", [(0, 5, 6.9, 18.4), (28.2, 6, 34.4, 18.4), (0, 18.6, 35, 20.4), (0, 20.9, 35, 25)], 44)
    # ---- shell
    m.wh(7, 28, 5, "mint", r=20, t=12)
    m.wv(7, 5.5, 18); m.wv(27.5, 5.5, 7); m.wv(27.5, 8.5, 12); m.wv(27.5, 13, 18)
    m.wh(7, 8.5, 18, "brick", r=10, t=6, caps="w"); m.wh(14.5, 15.5, 18, "brick", r=10, t=6); m.wh(17.5, 18.5, 18, "brick", r=10, t=6); m.wh(20.25, 28, 18, "brick", r=10, t=6, caps="e")
    for x in (8.5, 10.5, 12.5):
        m.window("h", x, 18, 2)
    m.window("h", 18.5, 18, 1.75)
    m.window("v", 27.5, 7, 1.5, name="office window")
    # ---- back of house
    m.wv(20.5, 5.5, 11.5, caps=""); m.wv(20.5, 12.5, 16, caps=""); m.wv(20.5, 17, 18)
    m.wh(21, 22.25, 9.5, "plaster"); m.wh(23.25, 27.5, 9.5, "plaster")
    m.wh(21, 27.5, 14.25, "white", r=12, t=7)
    # ---- neighbours
    m.wh(0, 7, 4.5, "stone", r=20, t=12); m.wh(28, 35, 5.5, "stone", r=20, t=12); m.wv(34.5, 6, 18.5, "stone")
    # ---- doors
    m.door("h", 15.5, 18, 1, 0, "front door", mat="glass", swing=1); m.door("h", 16.5, 18, 1, 1, "front door", mat="glass", swing=1)
    m.door("v", 20.5, 11.5, 1, 0, "stockroom", staff=True)
    m.door("h", 22.25, 9.5, 1, 0, "office", lock="key", key="store keys", staff=True)
    m.door("v", 20.5, 16, 1, 1, "restroom")
    m.door("v", 27.5, 12, 1, 0, "back door", lock="key", key="store keys", mat="steel", latch="in")
    # ---- rooms
    m.room("SHOP", 7.5, 5.5, 20.5, 18, "main", (.34, .42, .40))
    m.room("OFFICE", 21, 5.5, 27.5, 9.5, "main", (.30, .26, .20), staff=True)
    m.room("STOCK", 21, 10, 27.5, 14.25, "main", (.26, .28, .26), staff=True)
    m.room("WC", 21, 14.75, 27.5, 18, "main", (.28, .32, .36))
    # ---- shop floor
    for i in range(5):
        m.obj(f"cooler{i}", 8 + i, 5.5)
    m.obj("coffee", 13.25, 5.5); m.obj("microwave", 15.35, 5.5, z=0)
    m.obj("gondola_v0", 9.75, 8.4); m.obj("gondola_v1", 12.5, 8.4)
    m.obj("gondola_h0", 8.75, 14); m.obj("gondola_h1", 12.4, 14)
    m.obj("counter_v", 16.25, 6.4); m.obj("counter_h", 16.25, 8.3); m.obj("till", 17.4, 8.35, z=10)
    m.obj("cigs", 17.75, 5.5)
    m.obj("slush", 7.55, 8.2); m.obj("hotdogs", 7.55, 9.6); m.obj("atm", 19.6, 13.3)
    m.obj("mags", 8.6, 17.1); m.obj("icechest", 10.6, 16.9); m.obj("spinner", 14.75, 11.4); m.obj("baskets", 14.6, 16.9); m.obj("bin", 18.8, 17.2)
    m.obj("wet_sign", 11.35, 12.7); m.obj("mop", 10.95, 7.2)
    m.obj("clock", 16.6, 5.5); m.obj("camera", 7.8, 5.5, dir=.75, power="main"); m.obj("camera", 20.0, 5.5, dir=2.35, power="main")
    m.obj("extinguisher", 16.05, 5.5); m.obj("alarm_box", 22.5, 14.75)
    # ---- office: the reason to go further than the till
    m.obj("safe", 26.2, 5.55); m.obj("desk", 23.6, 5.55); m.obj("chair", 24.2, 6.75); m.obj("cctv", 21.25, 5.5, power="main")
    m.obj("vent", 26.4, 8.35, to=1); m.obj("bin", 22.95, 5.6); m.obj("poster2", 25.45, 5.5)
    # ---- stock
    m.obj("crates0", 21.0, 10.05); m.obj("rack0", 23.35, 10.0); m.obj("rack1", 25.4, 10.0); m.obj("crates1", 21.2, 13.1); m.obj("crates2", 24.9, 13.2)
    m.obj("lockers", 22.8, 13.45 - .2)
    # ---- restroom
    m.obj("toilet", 23.2, 14.75); m.obj("sink", 24.6, 14.75); m.obj("vent", 26.5, 15.0, to=0); m.obj("bin", 25.7, 14.8); m.obj("poster1", 21.5, 14.75)
    # ---- outside
    m.obj("sign_owl", 21.1, 18.5, power="main"); m.obj("sign_open", 14.55, 18.5, power="main")
    m.obj("propane", 5.35, 16.2); m.obj("payphone", 4.4, 18.65); m.obj("newsbox0", 7.85, 18.65); m.obj("hydrant", 24.4, 19.7)
    m.obj("lamp", 3.2, 19.8); m.obj("lamp", 20.2, 19.8); m.obj("bench", 29.4, 18.75)
    m.obj("walllamp", 7.15, 18.5); m.obj("walllamp", 17.85, 18.5); m.obj("walllamp", 20.55, 18.5); m.obj("walllamp", 27.4, 18.5)
    m.obj("bollard", 13.4, 20.0); m.obj("bollard", 26.2, 20.0)
    m.obj("dumpster", 31.9, 6.15); m.obj("trash0", 31, 7.6); m.obj("trash1", 33.5, 8.2); m.obj("ac", 28.15, 9.6); m.obj("pallets", 32.9, 11.5); m.obj("crates1", 28.2, 14.6)
    m.obj("breaker", 29.2, 6.0, circuit="main"); m.obj("walllamp", 30.4, 6.0); m.obj("drum0", 33.6, 14.2); m.obj("drum1", 33.6, 15.0)
    # ---- vehicles
    m.obj("pickup", 1.0, 10.65, car=True, ram=True); m.obj("sedan2", 1.2, 13.5, car=True); m.obj("getaway", 18.5, 21.5, car=True, getaway=True)
    # ---- light
    for x, y in [(9.5, 8), (14, 8), (9.5, 12.6), (14, 12.6), (18.4, 12.4), (11, 16.2), (18, 16)]:
        m.light(x, y, 5.6, "e2fff0", .55, power="main", strip=True)
    m.light(18.4, 7.2, 4.4, "ffe9c4", .7, power="main", strip=True)
    m.light(24.4, 7.4, 4.6, "ffd9a0", .85, power="main"); m.light(24.2, 12, 4.8, "e0f0e0", .72, power="main", strip=True, flick=True); m.light(24, 16.4, 4.2, "d8ecff", .85, power="main")
    m.light(22.6, 19.0, 4.6, "ff4fa4", 1.1, power="main"); m.light(25.6, 19.0, 4.4, "52c8ff", 1.0, power="main"); m.light(11.5, 19.0, 4.6, "b8ffe4", .55, power="main"); m.light(16.4, 19.2, 3.4, "a8ffe0", .7, power="main")
    m.light(3.9, 20.2, 6.2, "ffb45c", 1.15, low=True); m.light(20.9, 20.2, 6.2, "ffb45c", 1.15, low=True)
    m.light(30.5, 6.8, 5.0, "ffb868", .95, low=True); m.light(4.8, 18.9, 2.4, "a8d8ff", .7); m.light(7.6, 18.9, 2.2, "ffc070", .6); m.light(30.6, 13.4, 5.4, "a8b0e0", .5)
    m.light(1.2, 8.2, 6, "7088ff", .35)
    m.light(23.3, 21.9, 5.5, "fff0c0", .8, cone=.0)
    # ---- people and paths
    m.person("clerk", 18.4, 7.4, face=1.57, keys="store keys", armed="shotgun")
    m.person("customer", 11.75, 10.2); m.person("customer", 9.0, 12.8); m.person("customer", 15.6, 13.6); m.person("stocker", 24.4, 12)
    m.mark("spawn", (19.6, 20.1), (21, 20.1), (18.2, 20.1), (22.2, 20.1)); m.mark("exit", (18.2, 20.0), (23.6, 24.4))
    m.mark("browse", (9.25, 11.2), (11.7, 9.2), (11.7, 11.4), (14.2, 10), (10, 7.3), (14.2, 7.1), (9.8, 13), (13.6, 13), (10, 15.8), (13.6, 15.8), (19.6, 14.6), (17.6, 10.4))
    m.mark("till", (17.8, 10.1)); m.mark("post", (18.4, 7.4)); m.mark("phone", (24.6, 7.2)); m.mark("leave", (0.5, 19.6), (34, 19.6))
    m.mark("staff", (24.4, 12), (22.1, 11.6), (25.6, 11.8), (14.2, 10.6), (11.7, 9.4)); m.mark("cops", (-3, 22, 0), (38, 23.2, 3.14)); m.mark("copstop", (9.5, 22), (27.5, 23.2))
    m.d["tagline"] = "Corner shop. One clerk, one safe, a lot of glass."
    m.d["police"] = 34
    return m


def pawn():
    m = Map("pawn", "CROWN PAWN", 40, 27.5, 23, [.34, .34, .54])
    m.floor("roof", 0, 0, 40, 3.5)
    m.floor("alley", 0, 3.5, 5, 20.5); m.floor("asphalt", 33, 3.5, 40, 20.5)
    m.floor("pavement", 0, 20.5, 40, 22.75); m.floor("road", 0, 22.75, 40, 27.5)
    m.floor("marble", 5, 11.5, 25, 20.5)
    m.floor("carpet", 7.5, 14.25, 16.75, 19.5)
    m.floor("parquet", 5, 4, 12.5, 12); m.floor("lino", 12.5, 4, 18, 12); m.floor("steel", 18, 4, 25, 12)
    m.floor("lino", 25, 4, 33, 11.75); m.floor("concrete", 25, 11.75, 33, 20.25)
    m.floor("rug", 6.6, 7.6, 11, 10.4)
    m.do("mat", 11.1, 19.55, 1.8, .4); m.do("oil", 28, 17, 16); m.do("oil", 36, 16, 18); m.do("bay", 33.6, 8.5, 5.2, 2.75)
    m.do("manhole", 30, 25.6); m.do("drain", 8, 22.85); m.do("drain", 27, 22.85)
    m.do("puddles", [(0, 5, 4.9, 20.4), (33.1, 5, 38.4, 20.4), (0, 20.6, 39, 22.4), (0, 22.9, 39, 27.5)], 46)
    # ---- shell. The vault is the only room a truck will not open.
    m.wh(5, 18, 4, "wood", r=20, t=12); m.wh(18, 25, 4, "steel", r=20, t=12, strong=True); m.wh(25, 33, 4, "plaster", r=20, t=12)
    m.wv(5, 4.5, 7); m.wv(5, 8.5, 20); m.wv(32.5, 4.5, 7); m.wv(32.5, 8, 15); m.wv(32.5, 17.5, 20)
    m.wh(5, 6.5, 20, "stone", r=10, t=6, caps="w"); m.wh(10, 11, 20, "stone", r=10, t=6); m.wh(13, 14, 20, "stone", r=10, t=6); m.wh(17.5, 19, 20, "stone", r=10, t=6); m.wh(22.5, 33, 20, "stone", r=10, t=6, caps="e")
    for x, w in ((6.5, 1.75), (8.25, 1.75), (14, 1.75), (15.75, 1.75), (19, 1.75), (20.75, 1.75)):
        m.window("h", x, 20, w, hp=3, name="security glass")
    m.window("v", 5, 7, 1.5, name="office window")
    # ---- partitions
    m.wh(5.5, 9, 11.5, "burgundy", r=20, t=10); m.wh(10, 14, 11.5, "burgundy", r=20, t=10); m.wh(15, 18, 11.5, "burgundy", r=20, t=10)
    m.wh(18, 20, 11.5, "steel", r=20, t=10, strong=True); m.wh(22, 25, 11.5, "steel", r=20, t=10, strong=True); m.wh(25, 28, 11.5, "plaster", r=12, t=8); m.wh(29, 32.5, 11.5, "plaster", r=12, t=8)
    m.wv(12.5, 4.5, 11.5); m.wv(17.5, 4.5, 11.5, strong=True); m.wv(24.5, 4.5, 11.5, strong=True)
    m.wv(24.5, 12, 12.75, caps="s"); m.wv(24.5, 13.75, 20, caps="n")
    # ---- neighbours
    m.wh(0, 5, 4.5, "brick", r=20, t=12); m.wh(33, 40, 4.5, "brick", r=20, t=12); m.wv(0, 5, 20.5); m.wv(39.5, 5, 20.5)
    # ---- doors
    m.door("h", 11, 20, 1, 0, "front door", mat="glass", lock="mag", power="main", hp=3); m.door("h", 12, 20, 1, 1, "front door", mat="glass", lock="mag", power="main", hp=3)
    m.door("h", 9, 11.5, 1, 0, "manager", lock="key", key="pawn keys", staff=True)
    m.door("h", 14, 11.5, 1, 1, "security", lock="key", key="pawn keys", mat="steel", staff=True)
    m.door("h", 20, 11.5, 2, 0, "vault", lock="vault", mat="vault", staff=True)
    m.door("v", 24.5, 12.75, 1, 0, "workshop", staff=True)
    m.door("h", 28, 11.5, 1, 0, "break room", staff=True)
    m.door("v", 32.5, 7, 1, 1, "staff door", lock="key", key="pawn keys", mat="steel", latch="in")
    m.door("v", 32.5, 15, 2.5, 0, "loading door", lock="roller", mat="roller", power="main")
    # ---- rooms
    m.room("SHOWROOM", 5.5, 12, 24.5, 20, "main", (.38, .27, .19)); m.room("OFFICE", 5.5, 4.5, 12.5, 11.5, "main", (.32, .22, .14), staff=True)
    m.room("SECURITY", 13, 4.5, 17.5, 11.5, "main", (.18, .24, .32), staff=True); m.room("VAULT", 18, 4.5, 24.5, 11.5, "main", (.30, .32, .38), staff=True)
    m.room("BREAK ROOM", 25, 4.5, 32.5, 11.5, "main", (.30, .30, .24), staff=True); m.room("WORKSHOP", 25, 12, 32.5, 20, "main", (.26, .24, .22), staff=True)
    # ---- showroom
    m.obj("guitars", 15.05, 12); m.obj("oddshelf", 5.6, 12); m.obj("painting1", 8.05, 12); m.obj("painting0", 10.4, 12); m.obj("tvs", 11.7, 12.05)
    m.obj("case_ring", 7.9, 14.9); m.obj("case_watch", 14.6, 14.9); m.obj("case_gold", 7.9, 17.8); m.obj("case_neck", 14.6, 17.8)
    m.obj("crown", 11.55, 15.3); m.obj("rope", 11.3, 16.75)
    m.obj("pawn_counter_v", 18, 13.2); m.obj("pawn_counter", 18, 15.05); m.obj("till", 20.9, 15.1, z=11); m.obj("case_gems", 22.3, 15.05)
    m.obj("amp0", 5.6, 15.2); m.obj("amp1", 5.6, 16.0); m.obj("drumkit", 5.7, 18.3); m.obj("palm", 10.1, 19.0); m.obj("palm", 13.3, 19.0); m.obj("sofa", 19.3, 18.3); m.obj("palm", 23.5, 18.9); m.obj("amp2", 22.5, 17.6)
    m.obj("camera", 5.75, 12, dir=.9, power="main"); m.obj("camera", 23.6, 12, dir=2.3, power="main")
    # ---- manager
    m.obj("exec_desk", 7.5, 5.9); m.obj("throne", 8.3, 4.95); m.obj("safe", 11.3, 4.55); m.obj("painting2", 6.1, 4.5);
    m.obj("palm", 11.5, 10.3); m.obj("floorlamp", 5.65, 9.1)
    # ---- security
    m.obj("security", 13.3, 4.55, power="main"); m.obj("chair", 14.3, 5.6); m.obj("lockers", 15.9, 4.5); m.obj("ammobox", 13.15, 10.6); m.obj("alarm_box", 13.65, 12); m.obj("extinguisher", 23.0, 12)
    # ---- vault
    m.obj("deposit", 18.15, 4.5); m.obj("deposit", 20.3, 4.5); m.obj("deposit", 22.4, 4.5); m.obj("gold6", 19, 7.2); m.obj("cash6", 21.6, 7.2); m.obj("gold4", 19, 9.1); m.obj("cash5", 21.6, 9.1)
    # ---- break room
    m.obj("kitchen", 25.2, 4.5); m.obj("microwave", 27.5, 4.5); m.obj("fridge", 28.5, 4.5); m.obj("lockers", 30.7, 4.5); m.obj("couch", 25.3, 8.8); m.obj("lowtable", 25.7, 10.2); m.obj("bin", 29.5, 4.6)
    # ---- workshop
    m.obj("gembench", 25.3, 12.0); m.obj("rack0", 30.3, 12.0); m.obj("crates0", 29.6, 18.9); m.obj("crates1", 25.2, 17.8); m.obj("toolchest", 31.2, 18.8); m.obj("pallets", 27.2, 18.4); m.obj("tv_off", 25.2, 15.4)
    m.obj("vent", 31.6, 13.9, to=1); m.obj("roller_switch", 29.4, 12.0)
    # ---- outside
    m.obj("sign_pawn", 23.4, 20.5, power="main"); m.obj("sign_open", 10.05, 20.5, power="main")
    for x in (5.6, 13.35, 18.1, 22.8, 31.6):
        m.obj("walllamp", x, 20.5)
    m.obj("lamp", 2.2, 21.8); m.obj("lamp", 31.0, 21.8); m.obj("planter", 14.8, 21.6); m.obj("newsbox1", 22.75, 20.65); m.obj("payphone", 34.4, 20.65); m.obj("hydrant", 32.2, 21.6); m.obj("bench", 26.6, 20.7)
    m.obj("dumpster", 2.3, 8.9); m.obj("trash0", 1, 8.2); m.obj("trash1", .7, 12.4); m.obj("ac", .6, 14.2); m.obj("breaker", 1.4, 5.0, circuit="main"); m.obj("walllamp", 2.6, 5.0); m.obj("drum1", 3.9, 17.6); m.obj("crates1", .8, 16.8)
    m.obj("vent", 33.2, 18.9, to=0); m.obj("walllamp", 35, 5.0); m.obj("propane", 36.7, 5.1); m.obj("tyres", 33.8, 5.2); m.obj("drum0", 37.6, 7.1); m.obj("pallets", 36.9, 18.8)
    m.obj("tow", 33.6, 15.2, car=True, ram=True, flip=True); m.obj("sedan1", 33.9, 9, car=True); m.obj("getaway", 21, 23.6, car=True, getaway=True); m.obj("sedan0", 4, 23.6, car=True)
    # ---- light
    for x, y in [(8.8, 15.4), (15.5, 15.4), (8.8, 18.3), (15.5, 18.3)]:
        m.light(x, y, 3.6, "ffdca0", .85, power="main")
    m.light(12.1, 15.6, 3.6, "fff0d0", 1.25, power="main"); m.light(12, 18.6, 3.2, "ffdca0", .75, power="main"); m.light(21, 14, 4.8, "ffcf90", .95, power="main"); m.light(21, 18, 4.6, "ffcf90", .6, power="main"); m.light(10, 13, 4.6, "ffc080", .5, power="main"); m.light(16.5, 13, 4.2, "ffc080", .5, power="main")
    m.light(9, 7.5, 5.2, "ffc078", 1.0, power="main"); m.light(6, 9.4, 3, "ffd890", .9, power="main"); m.light(15, 7.5, 5, "8fc8ff", .8, power="main")
    m.light(21.2, 7.8, 5.4, "e0ecff", 1.0, power="main", strip=True); m.light(28.7, 8, 5.6, "fff0c8", .95, power="main", strip=True); m.light(28.6, 14.6, 5, "ffe0b0", .85, power="main"); m.light(28.6, 18, 4.6, "ffe0b0", .6, power="main", flick=True)
    m.light(25.2, 21.0, 4.8, "ffc24a", 1.1, power="main"); m.light(29, 21.0, 4.8, "ffc24a", 1.0, power="main"); m.light(12, 21.1, 4.0, "ffe2b4", 1.0, power="main"); m.light(8.5, 21.2, 4.2, "ffcf90", .5, power="main"); m.light(16, 21.2, 4.2, "ffcf90", .5, power="main"); m.light(20.6, 21.2, 4, "ffcf90", .5, power="main")
    m.light(2.9, 22.2, 6.2, "ffb45c", 1.1, low=True); m.light(31.7, 22.2, 6.2, "ffb45c", 1.1, low=True); m.light(2.8, 5.8, 5, "ffb868", .95, low=True); m.light(35.2, 5.8, 5.4, "ffb868", .95, low=True)
    m.light(34.8, 21, 2.4, "a8d8ff", .7); m.light(25.8, 24.0, 5.5, "fff0c0", .8, cone=.0); m.light(36, 13, 6, "8c98e8", .45); m.light(2.6, 12.6, 5.6, "a8b0e0", .6); m.light(2.8, 17, 4.6, "c0a890", .45)
    # ---- people
    m.person("broker", 20.6, 14.2, face=1.57, keys="pawn keys", armed="revolver")
    m.person("guard", 12.2, 13.6, keys="pawn keys", armed="pistol"); m.person("watchman", 14.6, 6.3, face=-1.57, keys="pawn keys", armed="pistol"); m.person("jeweller", 26.6, 13.3, face=-1.57)
    m.person("customer", 9.2, 16.6); m.person("customer", 16.9, 17)
    m.mark("spawn", (22.5, 22.2), (23.8, 22.2), (21.2, 22.2), (25, 22.2)); m.mark("exit", (20.7, 22.1), (26, 26.8))
    m.mark("browse", (8.8, 16.6), (15.5, 16.6), (12.4, 14.2), (9, 13.4), (16.2, 13.2), (21.6, 17), (9, 19.4), (15.4, 19.4), (7, 17))
    m.mark("beat", (12.2, 13.8), (17, 13.6), (17.4, 16.8), (17, 19.4), (12.3, 18.9), (7.9, 19.35), (7.2, 14.2)); m.mark("post", (20.6, 14.2)); m.mark("till", (21.2, 16.8)); m.mark("phone", (9.4, 7.6)); m.mark("leave", (.8, 21.6), (38, 21.6))
    m.mark("staff", (26.6, 13.3), (29.8, 13.3), (28.4, 9), (29, 6.2)); m.mark("cops", (-3, 24, 0), (42, 25.6, 3.14)); m.mark("copstop", (10, 25.5), (30.5, 25.5))
    m.d["tagline"] = "Armed guard, buzzer door, and a vault behind the counter."
    m.d["police"] = 28
    return m


def den():
    m = Map("den", "THE LOCK-UP", 29, 18.5, 37, [.17, .14, .22])
    m.floor("roof", 0, 0, 29, 18.5)
    m.floor("concrete", 1, 2, 28, 17.5)
    m.floor("epoxy", 1.5, 5.5, 8.75, 10.5)
    m.floor("parquet", 10.5, 2, 19.75, 11.75)
    m.floor("lino", 19.75, 2, 28, 11.75)
    m.floor("rug", 12.25, 6.3, 17.75, 10.6)
    m.do("oil", 3.4, 12.4, 20); m.do("oil", 7, 13.6, 12); m.do("oil", 5.2, 8.2, 14)
    for x in (15, 18, 21, 24):
        m.do("stripe", x, 13.1)
    m.wh(.5, 28.5, 1.5, "denbrick", r=32, t=12, strong=True)
    m.wv(.5, 2, 6, strong=True); m.wv(.5, 10, 17.5, strong=True); m.wv(28, 2, 17.5, strong=True); m.wh(.5, 28.5, 17.5, "denbrick", r=6, t=12, strong=True)
    m.door("v", .5, 6, 4, 0, "garage door", lock="never", mat="roller")
    m.wv(10, 2, 5.5, caps="s", strong=True); m.wv(19.5, 2, 5, caps="s", strong=True); m.wv(19.5, 8.5, 12, caps="n", strong=True); m.wh(12.5, 28, 12, "denbrick", r=14, t=8, strong=True, caps="w")
    m.room("THE LOCK-UP", 1, 2, 28, 17.5, "", (.30, .23, .21))
    # garage
    m.obj("getaway", 2.6, 7.05, car=True, flip=True); m.obj("toolwall", 2.2, 2); m.obj("workbench", 1.95, 2.1); m.obj("toolchest", 4.6, 2.1); m.obj("tyres", 8.3, 3.5); m.obj("tyres", 8.75, 2.4); m.obj("drum0", 5.7, 2.2); m.obj("drum1", 6.45, 2.2); m.obj("planks", 7.35, 2)
    m.obj("tarp", 1.5, 14.2); m.obj("crates0", 4.1, 15.2); m.obj("crates1", 5.4, 15.9); m.obj("pallets", 7.8, 15.4); m.obj("crates2", 9.4, 15.3); m.obj("poster3", 5.9, 2); m.obj("ac", 1.4, 11.2)
    # planning and lounge
    m.obj("fridge", 10.6, 2.1); m.obj("planning", 12.7, 2); m.obj("records", 16.5, 2); m.obj("jukebox", 18.35, 2.05)
    m.obj("couch", 13.9, 9.3); m.obj("lowtable", 14.25, 7.75); m.obj("tv", 14.15, 5.7); m.obj("floorlamp", 12.5, 9.3); m.obj("arcade", 10.6, 4.0 - .75); m.obj("palm", 18.6, 10.8); m.obj("palm", 10.7, 10.8); m.obj("poster1", 11.75, 2); m.obj("crates1", 17.1, 9.8); m.obj("radio", 16.9, 6.2)
    # armoury and bunk
    m.obj("gunrack", 20.3, 2); m.obj("ammobox", 20.4, 2.15); m.obj("ammobox", 21.5, 2.15); m.obj("maskshelf", 23.25, 2); m.obj("wardrobe", 26, 2.1)
    m.obj("bed", 26.5, 5.4); m.obj("stash", 21.6, 5.9); m.obj("punchbag", 20.7, 9.2); m.obj("kitchen", 22.4, 10.4); m.obj("poster2", 25.4, 2); m.obj("rack1", 24.6, 10.55); m.obj("bin", 21.5, 10.6); m.obj("planks", 25.2, 12.5)
    # range: a long lane, real targets, free ammunition
    m.obj("ammobox", 13.2, 16.4); m.obj("poster1", 13.3, 12.5); m.obj("extinguisher", 14.2, 12.5); m.obj("roller_switch", 15.9, 12.5); m.obj("pallets", 11.2, 16)
    for x, y in [(20.5, 14), (22.5, 16.2), (24.6, 13.8), (26.4, 15.4), (26.6, 13.6)]:
        m.obj("target", x, y)
    m.obj("crates1", 18.2, 15.9); m.obj("drum0", 23.4, 14.9)
    # light
    m.light(4.8, 7.8, 7.0, "ffe2b8", 1.35, strip=True); m.light(3.4, 3.4, 4.6, "ffc080", 1.2); m.light(7.8, 4.0, 4.0, "ffc890", .8); m.light(4.4, 14, 4.6, "ffb070", .7); m.light(14.4, 3.6, 5.0, "ffcf90", 1.2); m.light(15, 8, 4.8, "ffb878", .8); m.light(12.8, 9.4, 3.2, "ffd080", 1.1)
    m.light(14.9, 6.9, 2.8, "58b8f0", .9, flick=True); m.light(18.8, 3.1, 3.2, "ff8a50", 1.0); m.light(11.1, 4.6, 2.4, "8a6aff", .9); m.light(23.6, 4.2, 5.4, "ffe2b0", 1.15); m.light(22.6, 7.4, 4.4, "ffc890", .8); m.light(27, 7.5, 3.4, "ffc080", .6); m.light(23.6, 11, 3.2, "fff0d0", .8)
    for x in (15, 20, 25):
        m.light(x, 14.8, 4.8, "e8f4ff", .9, strip=True)
    m.mark("spawn", (9.4, 8.4), (9.4, 9.6), (9.4, 7.2), (9.4, 11)); m.mark("exit", (1.5, 6), (8.4, 10))
    m.d["tagline"] = ""
    m.d["police"] = 0
    return m


ALL = [nite, pawn, den]

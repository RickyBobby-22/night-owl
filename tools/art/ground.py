"""Floors, walls and the wet mask, painted from the same layout the game loads."""
import math
import random

from PIL import Image, ImageDraw

from kit import C, OUT, PX, mix, tone

WALL_TOP = "2b2442"


class Floor:
    def __init__(self, w, h, seed):
        self.W, self.H = round(w * PX), round(h * PX)
        self.img = Image.new("RGBA", (self.W, self.H), C("14111f"))
        self.d = ImageDraw.Draw(self.img)
        self.wet = Image.new("L", (self.W, self.H), 0)
        self.dw = ImageDraw.Draw(self.wet)
        self.rng = random.Random(seed)

    def r(self, x0, y0, x1, y1, col):
        if x1 >= x0 and y1 >= y0:
            self.d.rectangle([x0, y0, x1, y1], fill=C(col))

    def soft(self, x0, y0, x1, y1, col, a):
        x0, y0, x1, y1 = max(0, x0), max(0, y0), min(self.W - 1, x1), min(self.H - 1, y1)
        if x1 < x0 or y1 < y0:
            return
        lay = Image.new("RGBA", (x1 - x0 + 1, y1 - y0 + 1), C(col, a))
        self.img.alpha_composite(lay, (x0, y0))

    def softpoly(self, pts, col, a):
        lay = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        ImageDraw.Draw(lay).polygon(pts, fill=C(col, a))
        self.img.alpha_composite(lay)

    def blob(self, cx, cy, rx, ry, col, a):
        """Irregular stain: a few overlapping discs resolved as one shape."""
        m = Image.new("L", self.img.size, 0)
        dm = ImageDraw.Draw(m)
        for _ in range(5):
            x, y = cx + self.rng.uniform(-rx, rx) * .6, cy + self.rng.uniform(-ry, ry) * .6
            q = self.rng.uniform(.4, .8)
            dm.ellipse([x - rx * q, y - ry * q, x + rx * q, y + ry * q], fill=a)
        self.img.paste(Image.composite(Image.new("RGBA", self.img.size, C(col)), self.img, m), (0, 0))

    # ---------------------------------------------------------------- materials
    def fill(self, kind, x0, y0, x1, y1):
        a, b, c, d = round(x0 * PX), round(y0 * PX), round(x1 * PX) - 1, round(y1 * PX) - 1
        getattr(self, "m_" + kind)(a, b, c, d)

    def tiles(self, x0, y0, x1, y1, cols, size, grout, hi=0.5, stagger=False):
        self.r(x0, y0, x1, y1, grout)
        j = 0
        for y in range(y0, y1 + 1, size):
            off = (size // 2) if stagger and j % 2 else 0
            i = 0
            for x in range(x0 - off, x1 + 1, size):
                col = cols[(i + j) % len(cols)]
                k = self.rng.random()
                col = tone(col, 0.22 if k > .86 else (-0.18 if k < .16 else 0))
                a, b = max(x0, x + 1), max(y0, y + 1)
                c, d = min(x1, x + size - 1), min(y1, y + size - 1)
                self.r(a, b, c, d, col)
                if hi:
                    self.r(a, b, c, b, tone(col, hi))
                i += 1
            j += 1

    def wear(self, x0, y0, x1, y1, col, n, big=3):
        for _ in range(n):
            x, y = self.rng.randint(x0, x1), self.rng.randint(y0, y1)
            w = self.rng.randint(1, big)
            self.r(x, y, min(x1, x + w), y, tone(col, self.rng.choice([-.5, -.9, .5])))

    def m_mint(self, x0, y0, x1, y1):
        self.tiles(x0, y0, x1, y1, ["a9dcc6", "9fd3bd"], 12, "8ac0aa", .35)
        self.wear(x0, y0, x1, y1, "9fd3bd", (x1 - x0) * (y1 - y0) // 700, 4)

    def m_lino(self, x0, y0, x1, y1):
        self.tiles(x0, y0, x1, y1, ["8d9a94", "86938e"], 24, "77847f", .3)
        self.wear(x0, y0, x1, y1, "86938e", (x1 - x0) * (y1 - y0) // 260, 5)

    def m_restroom(self, x0, y0, x1, y1):
        self.tiles(x0, y0, x1, y1, ["d8dee2", "7f93a8"], 8, "64748a", 0)

    def m_marble(self, x0, y0, x1, y1):
        self.tiles(x0, y0, x1, y1, ["c9ac86", "8f6d55"], 24, "76573f", .6)
        for _ in range((x1 - x0) * (y1 - y0) // 900):      # veins
            x, y = self.rng.randint(x0, x1 - 6), self.rng.randint(y0, y1 - 6)
            p = self.img.getpixel((x, y))
            for k in range(self.rng.randint(3, 7)):
                self.r(x + k, y + k // 2, x + k, y + k // 2, tone(p, .8))

    def m_parquet(self, x0, y0, x1, y1):
        base = ["96633f", "8a5a39", "a06c46"]
        self.r(x0, y0, x1, y1, "5e3a26")
        for j, y in enumerate(range(y0, y1 + 1, 6)):
            x = x0 - (j * 17) % 40
            while x <= x1:
                n = self.rng.randint(28, 46)
                col = tone(self.rng.choice(base), self.rng.uniform(-.3, .3))
                a, c = max(x0, x), min(x1, x + n - 1)
                if c > a:
                    self.r(a, y, c, min(y1, y + 4), col)
                    self.r(a, y, c, y, tone(col, .5))
                    if n > 34:
                        self.r(min(c, a + 6), min(y1, y + 2), min(c, a + 14), min(y1, y + 2), tone(col, -.6))
                x += n + 1

    def m_carpet(self, x0, y0, x1, y1):
        self.r(x0, y0, x1, y1, "6e2233")
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if (x * 3 + y * 5) % 7 == 0:
                    self.r(x, y, x, y, "782a3b")
        for y in range(y0 + 14, y1 - 10, 20):
            for i, x in enumerate(range(x0 + 14, x1 - 10, 20)):
                xx = x + (10 if ((y - y0) // 20) % 2 else 0)
                if xx < x1 - 10:
                    self.r(xx, y - 1, xx, y + 1, "a85a48"); self.r(xx - 1, y, xx + 1, y, "a85a48"); self.r(xx, y, xx, y, "e0a850")
        for i, c in [(0, "4c1522"), (2, "d09a44"), (3, "d09a44"), (6, "9a4a3c")]:
            self.d.rectangle([x0 + i, y0 + i, x1 - i, y1 - i], outline=C(c))

    def m_steel(self, x0, y0, x1, y1):
        self.tiles(x0, y0, x1, y1, ["5d6677", "566070"], 24, "3c4453", .8)
        for y in range(y0 + 6, y1, 12):
            for x in range(x0 + 6 + (y // 12 % 2) * 6, x1, 12):
                self.r(x, y, x + 2, y, "7a8598")

    def m_concrete(self, x0, y0, x1, y1):
        self.r(x0, y0, x1, y1, "6f6a78")
        self.wear(x0, y0, x1, y1, "6f6a78", (x1 - x0) * (y1 - y0) // 46, 3)
        for x in range(x0 + 72, x1, 72):
            self.r(x, y0, x, y1, "565262"); self.r(x + 1, y0, x + 1, y1, "7d7888")
        for y in range(y0 + 72, y1, 72):
            self.r(x0, y, x1, y, "565262"); self.r(x0, y + 1, x1, y + 1, "7d7888")
        for _ in range(max(1, (x1 - x0) * (y1 - y0) // 22000)):
            x, y = self.rng.randint(x0 + 10, x1 - 30), self.rng.randint(y0 + 10, y1 - 20)
            for k in range(self.rng.randint(10, 26)):
                x += self.rng.choice([0, 1, 1]); y += self.rng.choice([-1, 0, 1])
                if x0 <= x <= x1 and y0 <= y <= y1:
                    self.r(x, y, x, y, "504c5c")

    def m_epoxy(self, x0, y0, x1, y1):
        self.r(x0, y0, x1, y1, "4c5a6e")
        self.wear(x0, y0, x1, y1, "4c5a6e", (x1 - x0) * (y1 - y0) // 60, 3)
        for x in range(x0, x1 + 1):
            for k in range(6):
                for y in (y0 + k, y1 - k):
                    if ((x + k) // 6) % 2:
                        self.r(x, y, x, y, "d8a830")
                    else:
                        self.r(x, y, x, y, "2a2836")
        for a, b in ((y0 + 42, "3f4b5e"), (y1 - 42, "3f4b5e")):
            self.r(x0 + 8, a, x1 - 8, a + 8, b)

    def m_rug(self, x0, y0, x1, y1):
        self.soft(x0 + 2, y0 + 2, x1 + 3, y1 + 3, "08050f", 90)
        self.r(x0, y0, x1, y1, OUT); self.r(x0 + 1, y0 + 1, x1 - 1, y1 - 1, "a03c48")
        for i, c in [(4, "e8b860"), (6, "3c5a78"), (7, "3c5a78"), (8, "3c5a78"), (10, "e8b860")]:
            self.d.rectangle([x0 + i, y0 + i, x1 - i, y1 - i], outline=C(c))
        cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
        for q, c in [(16, "e8b860"), (13, "3c5a78"), (8, "e8dcc0"), (4, "a03c48")]:
            self.d.polygon([(cx - q * 2, cy), (cx, cy - q), (cx + q * 2, cy), (cx, cy + q)], fill=C(c))
        for x in range(x0 + 1, x1, 3):
            self.r(x, y0 - 2, x, y0 - 1, "e8dcc0"); self.r(x, y1 + 1, x, y1 + 2, "e8dcc0")

    def m_pavement(self, x0, y0, x1, y1):
        self.tiles(x0, y0, x1, y1, ["6a6078", "635a71", "675d75"], 36, "4a4258", .7)
        self.wear(x0, y0, x1, y1, "635a71", (x1 - x0) * (y1 - y0) // 120, 2)
        for _ in range((x1 - x0) // 40):
            x, y = self.rng.randint(x0, x1), self.rng.randint(y0, y1)
            self.r(x, y, x + 1, y, self.rng.choice(["8a7f98", "b06a3c", "4a4258", "c8a050"]))
        # Kerb.
        self.r(x0, y1 - 5, x1, y1 - 1, "857a92"); self.r(x0, y1 - 5, x1, y1 - 5, "a59ab0"); self.r(x0, y1, x1, y1, OUT)
        for x in range(x0 + 48, x1, 48):
            self.r(x, y1 - 5, x, y1 - 1, "5c5268")
        self.dw.rectangle([x0, y0, x1, y1], fill=110)

    def m_asphalt(self, x0, y0, x1, y1):
        self.r(x0, y0, x1, y1, "37334a")
        for _ in range((x1 - x0) * (y1 - y0) // 14):
            x, y = self.rng.randint(x0, x1), self.rng.randint(y0, y1)
            self.r(x, y, x, y, self.rng.choice(["3e3a53", "302c41", "423e58", "2c283c"]))
        for _ in range((x1 - x0) * (y1 - y0) // 9000):     # patches and sealed cracks
            x, y = self.rng.randint(x0, x1 - 20), self.rng.randint(y0, y1 - 10)
            w, h = self.rng.randint(18, 60), self.rng.randint(8, 22)
            self.soft(x, y, min(x1, x + w), min(y1, y + h), "211d30", 90)
        self.dw.rectangle([x0, y0, x1, y1], fill=120)

    def m_road(self, x0, y0, x1, y1):
        self.m_asphalt(x0, y0, x1, y1)
        self.soft(x0, y0 + 20, x1, y0 + 34, "1a1728", 60); self.soft(x0, y0 + 62, x1, y0 + 76, "1a1728", 60)
        self.r(x0, y0, x1, y0 + 1, "211d30")
        mid = (y0 + y1) // 2 + 4
        for x in range(x0 + 12, x1, 84):
            self.r(x, mid, min(x1, x + 43), mid + 3, "c8b868"); self.r(x, mid, min(x1, x + 43), mid, "e6d88a")
            for _ in range(5):
                q = self.rng.randint(x, x + 40)
                self.r(q, mid + self.rng.randint(0, 3), q + 2, mid + 3, "4a4658")

    def m_alley(self, x0, y0, x1, y1):
        self.r(x0, y0, x1, y1, "332e42")
        for j, y in enumerate(range(y0, y1 + 1, 8)):
            for x in range(x0 - (6 if j % 2 else 0), x1 + 1, 12):
                col = tone("413b52", self.rng.uniform(-.6, .5))
                self.r(max(x0, x), y, min(x1, x + 10), min(y1, y + 6), col)
                self.r(max(x0, x), y, min(x1, x + 10), y, tone(col, .6))
        self.dw.rectangle([x0, y0, x1, y1], fill=130)

    def m_roof(self, x0, y0, x1, y1):
        self.r(x0, y0, x1, y1, "1e1a2e")
        for _ in range((x1 - x0) * (y1 - y0) // 30):
            x, y = self.rng.randint(x0, x1), self.rng.randint(y0, y1)
            self.r(x, y, x, y, self.rng.choice(["242036", "191526"]))
        self.d.rectangle([x0, y0, x1, y1], outline=C("2e2845")); self.d.rectangle([x0 + 3, y0 + 3, x1 - 3, y1 - 3], outline=C("151122"))
        for y in range(y0 + 40, y1 - 4, 46):
            self.r(x0 + 4, y, x1 - 4, y, "171326")

    # ---------------------------------------------------------------- details
    def mat(self, x, y, w, h, text=""):
        a, b, c, d = round(x * PX), round(y * PX), round((x + w) * PX) - 1, round((y + h) * PX) - 1
        self.r(a, b, c, d, OUT); self.r(a + 1, b + 1, c - 1, d - 1, "3c4450")
        for yy in range(b + 3, d - 1, 3):
            self.r(a + 3, yy, c - 3, yy, "4b5562")
        self.d.rectangle([a + 1, b + 1, c - 1, d - 1], outline=C("59657a"))

    def bay(self, x, y, w, h):
        a, b, c, d = round(x * PX), round(y * PX), round((x + w) * PX), round((y + h) * PX)
        for box in [(a, b, c, b + 2), (a, d - 2, c, d), (a, b, a + 2, d)]:
            self.r(*box, "b9b2c8"); self.r(box[0], box[1], box[2], box[1], "dcd6e6")
        for _ in range(30):
            q, w2 = self.rng.randint(a, c - 4), self.rng.choice([b, d - 2])
            self.r(q, w2, q + self.rng.randint(1, 4), w2 + self.rng.randint(0, 2), "423d56")

    def manhole(self, x, y):
        x, y = round(x * PX), round(y * PX)
        self.d.ellipse([x - 10, y - 8, x + 10, y + 8], fill=C("211d30"), outline=C(OUT))
        self.d.ellipse([x - 8, y - 6, x + 8, y + 6], fill=C("4a465a"), outline=C("5e5a70"))
        for k in range(-5, 6, 3):
            self.r(x + k, y - 3, x + k, y + 3, "2c283c")

    def drain(self, x, y):
        x, y = round(x * PX), round(y * PX)
        self.r(x, y, x + 26, y + 8, OUT); self.r(x + 1, y + 1, x + 25, y + 7, "59546a")
        for k in range(3, 24, 4):
            self.r(x + k, y + 2, x + k + 1, y + 6, "14111e")

    def oil(self, x, y, q=12):
        self.blob(x * PX, y * PX, q, q * .6, "1a1626", 110)

    def puddles(self, zones, n):
        """One wetness field, thresholded, so neighbours pool together."""
        field = {}
        for _ in range(n):
            zx0, zy0, zx1, zy1 = self.rng.choice(zones)
            cx, cy = self.rng.uniform(zx0, zx1) * PX, self.rng.uniform(zy0, zy1) * PX
            rx, ry = self.rng.uniform(14, 46), self.rng.uniform(6, 14)
            for _ in range(3):
                bx, by = cx + self.rng.uniform(-rx, rx) * .7, cy + self.rng.uniform(-ry, ry) * .5
                qx, qy = rx * self.rng.uniform(.5, 1), ry * self.rng.uniform(.6, 1)
                for y in range(int(by - qy), int(by + qy) + 1):
                    for x in range(int(bx - qx), int(bx + qx) + 1):
                        v = 1 - ((x - bx) / qx) ** 2 - ((y - by) / qy) ** 2
                        if v > 0:
                            field[(x, y)] = field.get((x, y), 0) + v * v
        inside = lambda x, y: any(a * PX <= x < c * PX and b * PX <= y < d * PX for a, b, c, d in zones)
        for (x, y), v in field.items():
            if not (0 <= x < self.W and 0 <= y < self.H) or not inside(x, y):
                continue
            v += .05 * math.sin(x * .21 + y * .13) + .04 * math.sin(x * .09 - y * .47)
            if v < .18:
                continue
            base = self.img.getpixel((x, y))
            if v < .28:
                self.img.putpixel((x, y), tone(base, -.5))
                self.wet.putpixel((x, y), max(self.wet.getpixel((x, y)), 180))
                continue
            col = mix("4a5580", "343a60", min(1, (v - .28) * 1.3))
            if v > .4 and (y * 7 + x // 11) % 29 == 0 and (x + y * 5) % 23 < 9:
                col = C("8a9ac8")
            self.img.putpixel((x, y), mix(base, col, .6)[:3] + (255,))
            self.wet.putpixel((x, y), 255)


# -------------------------------------------------------------------- walls
FACES = {
    "brick": ("6e3f4a", "brick"), "mint": ("a8cfc0", "tiled"), "plaster": ("9a94a6", "plain"), "white": ("cfd8de", "tiled"),
    "wood": ("7a4632", "panel"), "burgundy": ("7c2f3e", "panel"), "steel": ("7c8798", "rivet"), "denbrick": ("8a4d42", "brick"),
    "stone": ("6f6a82", "brick"),
}


def paint_face(d, rng, x0, y0, x1, y1, style):
    base, kind = FACES[style]
    d.rectangle([x0, y0, x1, y1], fill=C(base))
    h = y1 - y0 + 1
    if kind == "brick":
        for j, y in enumerate(range(y0, y1 + 1, 4)):
            for x in range(x0 - (x0 % 8) - (4 if j % 2 else 0), x1 + 1, 8):
                a, c = max(x0, x), min(x1, x + 6)
                if c >= a:
                    col = tone(base, rng.uniform(-.8, .7))
                    d.rectangle([a, y, c, min(y1, y + 2)], fill=col)
                    d.rectangle([a, y, c, y], fill=tone(col, .6))
            d.rectangle([x0, min(y1, y + 3), x1, min(y1, y + 3)], fill=tone(base, -2.2))
    elif kind == "tiled":
        split = y0 + h * 5 // 9
        d.rectangle([x0, split, x1, y1], fill=tone(base, -.7))
        d.rectangle([x0, split, x1, split], fill=tone(base, -2)); d.rectangle([x0, split + 1, x1, split + 1], fill=tone(base, 1.4))
        for x in range(x0 - x0 % 6, x1 + 1, 6):
            if x >= x0:
                d.rectangle([x, split + 2, x, y1], fill=tone(base, -1.3))
    elif kind == "panel":
        split = y0 + h // 2
        d.rectangle([x0, split, x1, y1], fill=tone("7a4632", -.6)); d.rectangle([x0, split, x1, split], fill=C("c08850"))
        for x in range(x0 - x0 % 12, x1 + 1, 12):
            if x >= x0:
                d.rectangle([x, split + 2, x, y1 - 2], fill=tone("7a4632", -2.4))
                d.rectangle([min(x1, x + 1), split + 2, min(x1, x + 1), y1 - 2], fill=tone("7a4632", .6))
        for x in range(x0 - x0 % 8, x1 + 1, 8):
            if x >= x0 and h > 12:
                d.rectangle([x, y0 + 3, x, split - 3], fill=tone(base, .5))
    elif kind == "rivet":
        for x in range(x0 - x0 % 24, x1 + 1, 24):
            if x >= x0:
                d.rectangle([x, y0, x, y1], fill=tone(base, -2))
        for x in range(x0 - x0 % 8 + 4, x1 + 1, 8):
            for y in (y0 + 2, y1 - 3):
                d.point((x, y), fill=tone(base, 1.8)); d.point((x, y + 1), fill=tone(base, -1.8))
    else:
        for _ in range((x1 - x0) // 6):
            x = rng.randint(x0, x1)
            d.point((x, rng.randint(y0, y1)), fill=tone(base, rng.choice([-.8, .6])))
    d.rectangle([x0, y0, x1, y0], fill=tone(base, -2.6))        # shade under the cap
    d.rectangle([x0, y1 - 2, x1, y1 - 1], fill=tone(base, -1.9))     # skirting
    d.rectangle([x0, y1, x1, y1], fill=C(OUT))


def paint_walls(size, walls, seed):
    """Verticals are pure top faces; horizontals show the face below them and draw on top."""
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(seed)
    top, hi, lo = C(WALL_TOP), tone(WALL_TOP, 1.0), tone(WALL_TOP, -1.4)
    for w in sorted(walls, key=lambda w: (w["o"] == "h", w["y"])):
        x0, y0, x1, y1 = [round(v * PX) for v in (w["x"], w["y"], w["x"] + w["w"], w["y"] + w["h"])]
        x1, y1 = x1 - 1, y1 - 1
        if w["o"] == "v":
            d.rectangle([x0, y0, x1, y1], fill=top)
            d.rectangle([x0, y0, x0, y1], fill=C(OUT)); d.rectangle([x1, y0, x1, y1], fill=C(OUT))
            d.rectangle([x0 + 1, y0, x0 + 1, y1], fill=hi); d.rectangle([x1 - 1, y0, x1 - 1, y1], fill=lo)
            if w.get("cap_s"):
                paint_face(d, rng, x0 + 1, y1 - 9, x1 - 1, y1, w["style"])
                d.rectangle([x0, y1 - 10, x1, y1 - 10], fill=C(OUT)); d.rectangle([x0, y1 - 10, x0, y1], fill=C(OUT)); d.rectangle([x1, y1 - 10, x1, y1], fill=C(OUT))
            if w.get("cap_n"):
                d.rectangle([x0, y0, x1, y0], fill=C(OUT))
        else:
            r, t = w["r"], w["t"]
            ty = y0 - r
            d.rectangle([x0, ty, x1, ty + t - 1], fill=top)
            d.rectangle([x0, ty, x1, ty], fill=C(OUT)); d.rectangle([x0, ty + 1, x1, ty + 1], fill=hi)
            d.rectangle([x0, ty + t - 1, x1, ty + t - 1], fill=C(OUT))
            paint_face(d, rng, x0, ty + t, x1, y1, w["style"])
            if w.get("cap_w"):
                d.rectangle([x0, ty, x0, y1], fill=C(OUT))
            if w.get("cap_e"):
                d.rectangle([x1, ty, x1, y1], fill=C(OUT))
    return img


def ambient_occlusion(fl, walls):
    """Soft dark where floor meets wall. This is most of what makes a room feel like a room."""
    for w in walls:
        x0, y0, x1, y1 = [round(v * PX) for v in (w["x"], w["y"], w["x"] + w["w"], w["y"] + w["h"])]
        steps = [(2, 62), (4, 40), (7, 26), (11, 16)]
        if w["o"] == "h":
            for n, a in steps:
                fl.soft(x0, y1, x1 - 1, y1 + n, "0a0716", a)
        else:
            for n, a in steps[:3]:
                fl.soft(x1, y0, x1 + n - 1, y1 - 1, "0a0716", a); fl.soft(x0 - n + 1, y0, x0 - 1, y1 - 1, "0a0716", a // 2)

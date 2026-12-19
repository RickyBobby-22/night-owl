"""Drawing kit for Night Owl 2. One world metre is 24 pixels.

Every object is its own sprite with an albedo layer and an emission layer. Coordinates are pixels
from the top-left of the object's footprint on the ground. Anything with height `h` is drawn `h`
pixels up the screen, so a box shows its top face and the face that looks at the camera.
"""
import colorsys
import math
import random
import zlib

from PIL import Image, ImageDraw

PX = 24
OUT = (17, 12, 25, 255)
CLEAR = (0, 0, 0, 0)


def C(h, a=255):
    if isinstance(h, tuple):
        return h if len(h) == 4 else (*h, a)
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def tone(col, k):
    """Step a colour up or down a hue-shifted ramp: shadows lean blue-violet, lights lean warm."""
    r, g, b, a = C(col)
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    target = 0.70 if k < 0 else 0.12
    dh = ((target - h + 0.5) % 1.0) - 0.5
    h = (h + dh * min(0.22, abs(k) * 0.055)) % 1.0
    l = max(0.0, min(1.0, l * (1 + 0.17 * k) if k < 0 else l + (1 - l) * 0.135 * k))
    s = max(0.0, min(1.0, s * (1 + (0.04 * -k if k < 0 else -0.05 * k))))
    r, g, b = colorsys.hls_to_rgb(h, l, s)
    return (round(r * 255), round(g * 255), round(b * 255), a)


def mix(a, b, t):
    a, b = C(a), C(b)
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(4))


REGISTRY = {}


class S:
    """A sprite in progress. w, d: footprint in pixels. h: tallest point. m: margin all round."""

    def __init__(self, name, w, d, h=0, m=5, shadow=True):
        self.name, self.w, self.d, self.h, self.m = name, round(w), round(d), h, m
        self.ox, self.oy = m, m + h
        size = (self.w + 2 * m, self.d + h + 2 * m)
        self.img = Image.new("RGBA", size, CLEAR)
        self.emi = Image.new("RGBA", size, CLEAR)
        self.dr = ImageDraw.Draw(self.img)
        self.de = ImageDraw.Draw(self.emi)
        self.rng = random.Random(zlib.crc32(name.encode()))
        REGISTRY[name] = self
        if shadow:
            self.ground_shadow()

    def ground_shadow(self, dx=3, dy=2, a=95):
        self.soft(0 + 1, 2, self.w + dx - 1, self.d + dy, (8, 5, 16, a))

    # -- primitives (inclusive pixel rectangles)
    def soft(self, x0, y0, x1, y1, col):
        lay = Image.new("RGBA", self.img.size, CLEAR)
        ImageDraw.Draw(lay).rectangle([x0 + self.ox, y0 + self.oy, x1 + self.ox, y1 + self.oy], fill=C(col))
        self.img.alpha_composite(lay)

    def r(self, x0, y0, x1, y1, col, e=False):
        if x1 < x0 or y1 < y0:
            return
        col = C(col)
        box = [x0 + self.ox, y0 + self.oy, x1 + self.ox, y1 + self.oy]
        if e:
            self.de.rectangle(box, fill=col)
        else:
            if col[3] < 255:
                self.soft(x0, y0, x1, y1, col)
            else:
                self.dr.rectangle(box, fill=col)
                self.de.rectangle(box, fill=CLEAR)

    def glow(self, x0, y0, x1, y1, col, k=1.0):
        """Draw it and light it."""
        c = C(col)
        self.r(x0, y0, x1, y1, c)
        self.r(x0, y0, x1, y1, (round(c[0] * k), round(c[1] * k), round(c[2] * k), 255), e=True)

    def p(self, x, y, col, e=False):
        self.r(x, y, x, y, col, e)

    def ln(self, x0, y0, x1, y1, col, w=1):
        self.dr.line([x0 + self.ox, y0 + self.oy, x1 + self.ox, y1 + self.oy], fill=C(col), width=w)

    def el(self, x0, y0, x1, y1, col, line=None, e=False):
        box = [x0 + self.ox, y0 + self.oy, x1 + self.ox, y1 + self.oy]
        (self.de if e else self.dr).ellipse(box, fill=C(col) if col else None, outline=C(line) if line else None)
        if not e and col:
            self.de.ellipse(box, fill=CLEAR)

    def poly(self, pts, col, line=None):
        pts = [(x + self.ox, y + self.oy) for x, y in pts]
        self.dr.polygon(pts, fill=C(col), outline=C(line) if line else None)

    # -- composed forms
    def frame(self, x0, y0, x1, y1, fill, line=OUT):
        self.r(x0, y0, x1, y1, line)
        self.r(x0 + 1, y0 + 1, x1 - 1, y1 - 1, fill)

    def bevel(self, x0, y0, x1, y1, col, line=OUT, k=1):
        self.frame(x0, y0, x1, y1, col, line)
        self.r(x0 + 1, y0 + 1, x1 - 1, y0 + 1, tone(col, 1.6 * k))
        self.r(x0 + 1, y0 + 1, x0 + 1, y1 - 1, tone(col, 0.9 * k))
        self.r(x0 + 2, y1 - 1, x1 - 1, y1 - 1, tone(col, -1.2 * k))
        self.r(x1 - 1, y0 + 2, x1 - 1, y1 - 1, tone(col, -0.8 * k))

    def box(self, x, y, w, d, h, top, front=None, z=0):
        """A solid box. Footprint x,y,w,d; its base floats z pixels above the ground."""
        front = front if front else tone(top, -1.6)
        x0, x1 = round(x), round(x + w) - 1
        y0, y1 = round(y - h - z), round(y + d) - 1 - z
        ys = y1 - h + 1
        self.r(x0, y0, x1, y1, OUT)
        self.r(x0 + 1, y0 + 1, x1 - 1, ys - 1, top)
        self.r(x0 + 1, y0 + 1, x1 - 1, y0 + 1, tone(top, 1.7))
        self.r(x0 + 1, y0 + 1, x0 + 1, ys - 1, tone(top, 0.9))
        self.r(x1 - 1, y0 + 2, x1 - 1, ys - 1, tone(top, -0.7))
        if h > 1:
            self.r(x0 + 1, ys, x1 - 1, y1 - 1, front)
            self.r(x0 + 1, ys, x1 - 1, ys, tone(front, 1.4))
            self.r(x0 + 1, y1 - 1, x1 - 1, y1 - 1, tone(front, -1.5))
            self.r(x1 - 1, ys + 1, x1 - 1, y1 - 1, tone(front, -0.9))
        return (x0 + 1, y0 + 1, x1 - 1, ys - 1), (x0 + 1, ys, x1 - 1, y1 - 1)

    def grain(self, box, col, step=4, amt=1.0, vertical=False):
        """Wood: long broken streaks and the odd knot."""
        x0, y0, x1, y1 = box
        rng = self.rng
        if vertical:
            for x in range(x0 + 1, x1, step):
                y = y0 + rng.randrange(0, 4)
                while y < y1:
                    n = rng.randrange(4, 14)
                    self.r(x, y, x, min(y1 - 1, y + n), tone(col, rng.choice([-0.5, -0.9, 0.6]) * amt))
                    y += n + rng.randrange(3, 9)
            return
        for y in range(y0 + 1, y1, step):
            x = x0 + rng.randrange(0, 5)
            while x < x1:
                n = rng.randrange(5, 18)
                self.r(x, y, min(x1 - 1, x + n), y, tone(col, rng.choice([-0.5, -0.9, 0.6]) * amt))
                x += n + rng.randrange(3, 10)

    def speckle(self, box, col, n, ks=(-1, 1)):
        x0, y0, x1, y1 = box
        for _ in range(n):
            self.p(self.rng.randint(x0, x1), self.rng.randint(y0, y1), tone(col, self.rng.choice(ks)))

    def dither(self, x0, y0, x1, y1, col, density=0.5, e=False):
        bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if (bayer[y % 4][x % 4] + 0.5) / 16 < density:
                    self.p(x, y, col, e)

    def text(self, x, y, s, col, e=False):
        for i, ch in enumerate(s):
            g = GLYPHS.get(ch, "")
            for k, v in enumerate(g.ljust(15, ".")):
                if v == "#":
                    if e:
                        self.glow(x + i * 4 + k % 3, y + k // 3, x + i * 4 + k % 3, y + k // 3, col)
                    else:
                        self.p(x + i * 4 + k % 3, y + k // 3, col)

    def copy(self, name):
        n = S(name, self.w, self.d, self.h, self.m, shadow=False)
        n.img.paste(self.img)
        n.emi.paste(self.emi)
        return n


GLYPHS = {
    "A": ".#.#.#####.##.#", "B": "##.#.###.#.###.", "C": ".###..#..#...##", "D": "##.#.##.##.###.",
    "E": "####..##.#..###", "F": "####..##.#..#..", "G": ".###..#.##.#.##", "H": "#.##.#####.##.#",
    "I": "###.#..#..#.###", "J": "..#..#..##.#.#.", "K": "#.##.###.#.##.#", "L": "#..#..#..#..###",
    "M": "#.########.##.#", "N": "##.#.##.##.##.#", "O": ".#.#.##.##.#.#.", "P": "##.#.###.#..#..",
    "Q": ".#.#.##.###..##", "R": "##.#.###.#.##.#", "S": ".###...#...###.", "T": "###.#..#..#..#.",
    "U": "#.##.##.##.####", "V": "#.##.##.##.#.#.", "W": "#.##.########.#", "X": "#.##.#.#.#.##.#",
    "Y": "#.##.#.#..#..#.", "Z": "###..#.#.#..###", "0": "####.##.##.####", "1": ".#.##..#..#.###",
    "2": "##...#.#.#..###", "3": "##...#.#...###.", "4": "#.##.####..#..#", "5": "####..##...###.",
    "6": ".###..####.####", "7": "###..#.#..#..#.", "8": "####.#####.####", "9": "####.####..###.",
    "$": ".####..#..####.", "%": "#.#..#.#.#..#.#", "!": ".#..#..#.....#.", "-": "......###......",
    "&": ".#.#.#.#.#.#.##", "'": ".#..#..........", ".": ".............#.", "?": "##...#.#.....#.",
}

# Product colours, chosen to sit together under mint light.
GOODS = ["d8483f", "ee8a36", "f2c83f", "7fbf4c", "3f9fd6", "8a5fc6", "e0629a", "ece4d2", "45b8a0", "b5482e"]


def sheet(names=None, cols=8, zoom=3, bg="4d5a5c"):
    """Contact sheet of sprites for review: albedo with emission added."""
    items = [REGISTRY[n] for n in (names or REGISTRY)]
    cells = []
    for s in items:
        im = Image.new("RGBA", s.img.size, C(bg))
        im.alpha_composite(s.img)
        cells.append((s.name, im))
    rows, x, y, rowh, width = [], 4, 4, 0, 440
    pos = []
    for n, im in cells:
        if x + im.width + 4 > width:
            x, y, rowh = 4, y + rowh + 10, 0
        pos.append((x, y))
        x += im.width + 6
        rowh = max(rowh, im.height)
    out = Image.new("RGBA", (width, y + rowh + 10), C(bg))
    for (n, im), (px_, py_) in zip(cells, pos):
        out.paste(im, (px_, py_))
    return out.resize((out.width * zoom, out.height * zoom), 0)

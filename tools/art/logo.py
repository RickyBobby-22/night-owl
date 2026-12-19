"""The title as a neon sign: bent tube lettering with an owl between the words. Writes logo.png and logo_off.png."""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ASSETS = Path(__file__).resolve().parents[2] / "assets"
H = 40


def arc(cx, cy, rx, ry, a0, a1, n=28):
    return [(cx + math.cos(math.radians(a0 + (a1 - a0) * i / n)) * rx, cy + math.sin(math.radians(a0 + (a1 - a0) * i / n)) * ry) for i in range(n + 1)]


# strokes per letter in a box 26 wide and 40 tall
LET = {
    "N": (25, [[(0, 40), (0, 0), (25, 40), (25, 0)]]),
    "I": (0, [[(0, 0), (0, 40)]]),
    "G": (27, [arc(14, 14, 14, 14, -35, -180) + arc(14, 26, 14, 14, 180, 0) + [(28, 21), (15, 21)]]),
    "H": (24, [[(0, 0), (0, 40)], [(24, 0), (24, 40)], [(0, 20), (24, 20)]]),
    "T": (26, [[(0, 0), (26, 0)], [(13, 0), (13, 40)]]),
    "O": (28, [arc(14, 14, 14, 14, 180, 360) + arc(14, 26, 14, 14, 0, 180) + [(0, 14)]]),
    "W": (38, [[(0, 0), (9, 40), (19, 12), (29, 40), (38, 0)]]),
    "L": (20, [[(0, 0), (0, 40), (20, 40)]]),
}


def main():
    W, HH, pad = 340, 86, 22
    strokes = []
    x = pad
    for ch in "NIGHT":
        w, ss = LET[ch]
        strokes += [([(px + x, py + pad) for px, py in s], "ff3f9e") for s in ss]
        x += w + 11
    ox, oy = x + 27, pad + 19
    owl = [
        arc(-12, 0, 10, 10, 0, 360), arc(12, 0, 10, 10, 0, 360),
        [(-27, -21), (-20, -14), (-8, -13), (0, -8), (8, -13), (20, -14), (27, -21)],
        [(-27, -21)] + arc(0, 4, 27, 22, 190, 90), [(27, -21)] + arc(0, 4, 27, 22, -10, 90),
        [(-4, 9), (0, 16), (4, 9), (-4, 9)],
    ]
    strokes += [([(px + ox, py + oy) for px, py in s], "ffb42e") for s in owl]
    x = ox + 27 + 12
    for ch in "OWL":
        w, ss = LET[ch]
        strokes += [([(px + x, py + pad) for px, py in s], "38dcf4") for s in ss]
        x += w + 11
    W = round(x - 11 + pad)
    for on in (True, False):
        rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
        out = Image.new("RGBA", (W, HH), (0, 0, 0, 0))

        def lay(width, f):
            im = Image.new("RGBA", (W, HH), (0, 0, 0, 0))
            d = ImageDraw.Draw(im)
            for pts, col in strokes:
                c = f(rgb(col))
                r = width / 2
                for (ax, ay), (bx, by) in zip(pts, pts[1:]):
                    n = max(1, int(math.hypot(bx - ax, by - ay) * 2))
                    for i in range(n + 1):
                        px, py = round(ax + (bx - ax) * i / n), round(ay + (by - ay) * i / n)
                        d.ellipse([px - r + .5, py - r + .5, px + r - .5, py + r - .5], fill=c)
            return im

        if on:
            for blur, width, a in ((9, 10, 150), (4, 7, 150)):
                im = lay(width, lambda c: (*c, 255))
                al = im.getchannel("A").filter(ImageFilter.GaussianBlur(blur)).point(lambda v, a=a: (v * a // 255) // 14 * 14)
                big = im.filter(ImageFilter.GaussianBlur(blur))
                px, pb = im.load(), big.load()
                for yy in range(HH):
                    for xx in range(W):
                        r, g, b, q = pb[xx, yy]
                        px[xx, yy] = (r * 255 // max(q, 1), g * 255 // max(q, 1), b * 255 // max(q, 1), al.getpixel((xx, yy))) if q else (0, 0, 0, 0)
                out.alpha_composite(im)
        sh = lay(6, lambda c: (13, 9, 21, 255))
        out.alpha_composite(sh)
        out.alpha_composite(lay(4, (lambda c: (*c, 255)) if on else (lambda c: (*(int(v * .30) + 14 for v in c), 255))))
        out.alpha_composite(lay(2, (lambda c: (*(int(v + (255 - v) * .72) for v in c), 255)) if on else (lambda c: (*(int(v * .42) + 24 for v in c), 255))))
        out.save(ASSETS / ("logo.png" if on else "logo_off.png"))
    print("logo", W, HH)


if __name__ == "__main__":
    main()

"""Bake crisp 2.5D pixel-art world layers for Pixel Heist at 24 px/m (1440x912).

Matches the steep 3/4 overhead style, palette, and lighting mood of art-direction/overhead/pixel.png:
- Every wall, shelf, counter, cooler, crate, dumpster, and lamp has both a top face and a visible front face.
- Outputs:
    assets/ground.png      - wet asphalt, puddles, beveled sidewalks, glossy mint tiles, parking bays
    assets/wet_mask.png    - puddle & dampness gloss mask for the wet-reflection shader
    assets/fixtures.png    - 2.5D walls, coolers, gondolas, counter, crates, kiosk props, dumpsters, lamps
    assets/roofs.png       - surrounding 2.5D roofs, parapets, trees, awning base, billboard, fire escapes
    assets/emit_nite.png   - Nite Owl emission (coolers, magenta neon bar, owl sign, register) toggled by power
    assets/emit_world.png  - world emission (kiosk worklamp/screens, skylights, string lights, vending, billboard)
"""
from pathlib import Path
import math
import random
from PIL import Image, ImageDraw

PX = 24
OX, OY = -14.0, -6.0
W_M, H_M = 60, 38
W, H = W_M * PX, H_M * PX  # 1440 x 912

OUT = Path(__file__).resolve().parents[1] / "assets"
OUT.mkdir(parents=True, exist_ok=True)

OUTLINE = (16, 13, 24, 255)


def C(hex_str, a=255):
    s = hex_str.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def shade(col, f):
    return (
        max(0, min(255, int(col[0] * f))),
        max(0, min(255, int(col[1] * f))),
        max(0, min(255, int(col[2] * f))),
        col[3] if len(col) > 3 else 255,
    )


def mix(a, b, t):
    return (
        int(a[0] + (b[0] - a[0]) * t),
        int(a[1] + (b[1] - a[1]) * t),
        int(a[2] + (b[2] - a[2]) * t),
        int((a[3] if len(a) > 3 else 255) + ((b[3] if len(b) > 3 else 255) - (a[3] if len(a) > 3 else 255)) * t),
    )


def px(x):
    return int(round((x - OX) * PX))


def py(y):
    return int(round((y - OY) * PX))


def rect_m(x0, y0, x1, y1):
    return [px(x0), py(y0), px(x1) - 1, py(y1) - 1]


def fill_m(draw, x0, y0, x1, y1, col):
    x0i, y0i, x1i, y1i = px(x0), py(y0), px(x1) - 1, py(y1) - 1
    if x1i >= x0i and y1i >= y0i:
        draw.rectangle([x0i, y0i, x1i, y1i], fill=col)


def box_px(draw, x0, y0, x1, y1, fill, edge=OUTLINE):
    if x1 <= x0 or y1 <= y0:
        return
    draw.rectangle([x0, y0, x1, y1], fill=edge)
    if x1 - x0 >= 2 and y1 - y0 >= 2:
        draw.rectangle([x0 + 1, y0 + 1, x1 - 1, y1 - 1], fill=fill)


def block_25d(draw, x0, y0, x1, y1, top_col, front_col, front_h=7, shadow_a=90, highlight=True):
    """Draw a 2.5D block with a soft drop shadow, visible front face, beveled top face, and 1px outline."""
    ix0, iy0, ix1, iy1 = px(x0), py(y0), px(x1) - 1, py(y1) - 1
    if shadow_a > 0:
        draw.rectangle([ix0 + 2, iy0 + 3, ix1 + 3, iy1 + 4], fill=(10, 8, 18, shadow_a))
    fh = min(front_h, max(2, (iy1 - iy0) // 2))
    split = iy1 - fh
    # Outer outline
    draw.rectangle([ix0, iy0, ix1, iy1], fill=OUTLINE)
    # Top face
    if split - 1 >= iy0 + 1:
        draw.rectangle([ix0 + 1, iy0 + 1, ix1 - 1, split - 1], fill=top_col)
        if highlight:
            draw.line([ix0 + 1, iy0 + 1, ix1 - 1, iy0 + 1], fill=shade(top_col, 1.22))
            draw.line([ix0 + 1, iy0 + 1, ix0 + 1, split - 1], fill=shade(top_col, 1.12))
            draw.line([ix0 + 1, split - 1, ix1 - 1, split - 1], fill=shade(top_col, 0.85))
    # Front vertical face
    draw.line([ix0 + 1, split, ix1 - 1, split], fill=OUTLINE)
    if iy1 - 1 >= split + 1:
        draw.rectangle([ix0 + 1, split + 1, ix1 - 1, iy1 - 1], fill=front_col)
        draw.line([ix0 + 1, split + 1, ix1 - 1, split + 1], fill=shade(front_col, 1.15))
        draw.line([ix0 + 1, iy1 - 1, ix1 - 1, iy1 - 1], fill=shade(front_col, 0.78))


# World geometry matching layout.gd
# Surrounding roofs (west & east street blocks are now enterable interiors!)
ROOFS = [
    (-14.0, -6.0, -4.0, -1.0, "342e48", "gravel"),
    (-4.0, -6.0, 3.0, -1.0, "2c2840", "tar"),
    (3.0, -6.0, 12.0, -1.0, "3d3650", "metal"),
    (12.0, -6.0, 21.0, -1.0, "302b44", "tar"),
    (21.0, -6.0, 33.0, -1.0, "38334c", "gravel"),
    (33.0, -6.0, 46.0, -1.0, "2b273e", "tar"),
    (-14.0, 25.0, -2.0, 32.0, "302b44", "gravel"),
    (-2.0, 25.0, 5.5, 32.0, "3a3246", "deck"),
    (5.5, 30.0, 12.0, 32.0, "2c2840", "tar"),
    (12.0, 25.0, 24.0, 32.0, "342e48", "tar"),
    (24.0, 25.0, 36.0, 32.0, "2b273e", "gravel"),
    (36.0, 25.0, 46.0, 32.0, "39334d", "metal"),
]

WALLS = [
    # Crew Safehouse Garage (-13..-7, 2..14)
    (-13.5, 2.0, -10.4, 2.5), (-9.5, 2.0, -6.5, 2.5),
    (-13.5, 2.0, -13.0, 14.0), (-7.0, 2.0, -6.5, 14.0),
    (-13.5, 13.5, -11.6, 14.0), (-8.2, 13.5, -6.5, 14.0),
    # Apt 2B Residential (-6.5..-0.5, 2..14)
    (-6.5, 2.0, -4.2, 2.5), (-3.3, 2.0, 0.0, 2.5),
    (-0.5, 2.0, 0.0, 14.0),
    (-6.5, 7.25, -4.5, 7.6), (-3.3, 7.25, -0.5, 7.6),
    (-6.5, 13.5, -5.8, 14.0), (-3.0, 13.5, -2.2, 14.0), (-1.3, 13.5, 0.0, 14.0),
    # Repair Kiosk & Yard
    (0, 7, 2, 7.5), (2.75, 7, 3, 7.5), (0, 7.5, 0.25, 14),
    (0, 13.5, 0.25, 14), (1.75, 13.5, 2, 14), (0, 0.1, 0.25, 7),
    # Nite Owl
    (3, 2, 19, 2.5), (3, 2, 3.5, 3.6), (3, 4.5, 3.5, 14), (18.5, 2, 19, 14),
    (3, 13.5, 4.75, 14), (12.5, 13.5, 13, 14), (14.75, 13.5, 19, 14),
    (6.5, 2.5, 6.75, 6), (3.5, 5.75, 4.5, 6), (5.25, 5.75, 6.75, 6),
    # Crown Pawn & Jewels (32..45, 2..14)
    (32.0, 2.0, 35.5, 2.5), (36.5, 2.0, 45.0, 2.5),
    (32.0, 2.0, 32.5, 14.0), (44.5, 2.0, 45.0, 14.0),
    (32.0, 13.5, 33.8, 14.0), (35.6, 13.5, 36.2, 14.0), (43.8, 13.5, 45.0, 14.0),
    (39.25, 2.5, 39.75, 4.1), (39.25, 5.1, 39.75, 6.2), (39.25, 5.85, 44.5, 6.2),
]

LAMPS = [
    ((2.1, 15.6), (2.1, 16.3)), ((16.85, 15.6), (16.85, 16.3)),
    ((-8.0, 15.6), (-8.0, 16.3)), ((38.0, 15.6), (38.0, 16.3)),
    ((-5.0, 22.4), (-5.0, 21.7)), ((9.0, 22.4), (9.0, 21.7)),
    ((21.0, 22.4), (21.0, 21.7)), ((35.0, 22.4), (35.0, 21.7)),
    ((30.6, 3.1), (30.05, 3.55)), ((24.6, 10.6), (24.6, 10.0)),
]

TREES = [(-10.0, 22.75), (3.0, 22.75), (15.0, 22.75), (31.0, 22.75), (41.0, 22.75), (7.2, 27.4), (10.6, 28.5)]
BAYS = [23.125, 26.125, 29.125]
ZEBRA_X = -3.0

PRODUCTS = ["d94b48", "e88334", "f0c244", "7ec24a", "4aa0d8", "8e62c8", "dc609c", "e8e2d0", "4ac0a0"]


def bake_ground_and_wet():
    rng = random.Random(2026)
    img = Image.new("RGBA", (W, H), C("262235"))
    d = ImageDraw.Draw(img, "RGBA")
    wet = Image.new("L", (W, H), 30)
    dw = ImageDraw.Draw(wet)

    # Alley (-14..46, -1..1.75)
    fill_m(d, -14, -1.0, 46, 1.75, C("221e30"))
    fill_m(dw, -14, -1.0, 46, 1.75, 95)
    for _ in range(280):
        x = rng.uniform(-14, 45)
        y = rng.uniform(-0.9, 1.6)
        w = rng.uniform(0.4, 2.2)
        h = rng.uniform(0.15, 0.5)
        fill_m(d, x, y, x + w, y + h, C("272238") if rng.random() < 0.5 else C("1d192a"))
    # Alley drainage gutter
    fill_m(d, -14, 0.25, 46, 0.42, C("171422"))
    for gx in range(-13, 46, 6):
        box_px(d, px(gx), py(0.18), px(gx + 0.55), py(0.48), C("2a263a"))
        for k in range(4):
            d.line([px(gx) + 3 + k * 3, py(0.22), px(gx) + 3 + k * 3, py(0.44)], fill=OUTLINE)

    # Service yard (0.25..3.0, 0.1..7.0)
    fill_m(d, 0.25, 0.1, 3.0, 7.0, C("3a3548"))
    fill_m(dw, 0.25, 0.1, 3.0, 7.0, 65)
    for gy in range(14):
        y = 0.1 + gy * 0.5
        d.line([px(0.25), py(y), px(3.0), py(y)], fill=C("2c2738"))
    for gx in [1.15, 2.1]:
        d.line([px(gx), py(0.1), px(gx), py(7.0)], fill=C("2c2738"))

    # Parking lot (19..32, 1.75..13.75)
    fill_m(d, 19.0, 1.75, 32.0, 13.75, C("252134"))
    fill_m(dw, 19.0, 1.75, 32.0, 13.75, 110)
    for _ in range(240):
        x = rng.uniform(19.2, 31.4)
        y = rng.uniform(2.0, 13.2)
        w = rng.uniform(0.5, 2.0)
        h = rng.uniform(0.25, 0.8)
        fill_m(d, x, y, x + w, y + h, C("2a263b") if rng.random() < 0.5 else C("201c2d"))
    # Crisp painted stall lines
    for lx in [21.6, 24.6, 27.6, 30.6]:
        fill_m(d, lx, 3.9, lx + 0.14, 9.3, C("8f86a4"))
        fill_m(d, lx, 3.9, lx + 0.06, 9.3, C("aba2bf"))
    fill_m(d, 21.6, 3.85, 30.74, 4.0, C("9c93b0"))
    # Oil stains in bays
    for bx in BAYS:
        d.ellipse([px(bx - 0.55), py(6.1), px(bx + 0.45), py(7.0)], fill=C("1a1626", 180))
        d.ellipse([px(bx - 0.3), py(7.1), px(bx + 0.4), py(7.7)], fill=C("1c1828", 140))
    # Lot apron strip
    fill_m(d, 19.0, 13.75, 32.0, 14.0, C("3d364d"))

    # Road (y=16.75..21.75)
    fill_m(d, -14.0, 16.75, 46.0, 21.75, C("221e30"))
    fill_m(dw, -14.0, 16.75, 46.0, 21.75, 135)
    # Subtle tyre tracks & damp texture on road
    fill_m(d, -14.0, 17.5, 46.0, 18.6, C("1e1a2b", 120))
    fill_m(d, -14.0, 20.1, 46.0, 21.2, C("1e1a2b", 120))
    for _ in range(420):
        x = rng.uniform(-14, 45)
        y = rng.uniform(16.85, 21.55)
        w = rng.uniform(0.8, 3.8)
        h = rng.uniform(0.15, 0.55)
        fill_m(d, x, y, x + w, y + h, C("272338") if rng.random() < 0.5 else C("1d1929"))
    # Dashed centre road line
    x = -14.0
    while x < 46.0:
        if abs(x + 0.9 - ZEBRA_X) > 2.6:
            fill_m(d, x, 19.28, x + 1.85, 19.44, C("8f85a0"))
            fill_m(d, x + 0.1, 19.28, x + 1.75, 19.34, C("aba2bc"))
        x += 3.5
    # Zebra crossing
    for i in range(8):
        zy = 17.02 + i * 0.59
        fill_m(d, ZEBRA_X - 1.5, zy, ZEBRA_X + 1.5, zy + 0.36, C("a59ab5"))
        fill_m(d, ZEBRA_X - 1.45, zy, ZEBRA_X + 1.45, zy + 0.08, C("bfb5cf"))
        # Worn gap
        wx = ZEBRA_X - 1.1 + rng.uniform(0, 1.8)
        fill_m(d, wx, zy + 0.08, wx + 0.35, zy + 0.24, C("7a708a"))
    # Manhole covers
    for mx, my in [(6.5, 19.9), (27.0, 18.3), (40.0, 20.4)]:
        d.ellipse([px(mx - 0.42), py(my - 0.42), px(mx + 0.42), py(my + 0.42)], fill=OUTLINE)
        d.ellipse([px(mx - 0.36), py(my - 0.36), px(mx + 0.36), py(my + 0.36)], fill=C("383248"))
        d.ellipse([px(mx - 0.26), py(my - 0.26), px(mx + 0.26), py(my + 0.26)], outline=C("282336"))

    # Sidewalks with beveled slabs and dark vertical curb drop (matching pixel.png!)
    def draw_sidewalk(x0, y0, x1, y1, curb_bottom=True):
        fill_m(d, x0, y0, x1, y1, C("534a62"))
        fill_m(dw, x0, y0, x1, y1, 68)
        sx = x0
        idx = 0
        mid_y = (y0 + y1) / 2.0
        while sx < x1:
            nx = min(x1, sx + 1.5)
            for ry0, ry1 in [(y0, mid_y), (mid_y, y1)]:
                tint = C("584f68") if (idx + int(ry0)) % 3 == 0 else (C("4d445c") if (idx + int(ry0)) % 3 == 1 else C("534a62"))
                fill_m(d, sx + 0.04, ry0 + 0.04, nx - 0.04, ry1 - 0.04, tint)
                # Top-left slab bevel highlight
                d.line([px(sx) + 1, py(ry0) + 1, px(nx) - 2, py(ry0) + 1], fill=shade(tint, 1.16))
                d.line([px(sx) + 1, py(ry0) + 1, px(sx) + 1, py(ry1) - 2], fill=shade(tint, 1.08))
                # Grout lines
                d.line([px(sx), py(ry0), px(sx), py(ry1)], fill=C("332c40"))
                d.line([px(sx), py(ry0), px(nx), py(ry0)], fill=C("332c40"))
            sx = nx
            idx += 1
        if curb_bottom:
            # Bright concrete curb lip + vertical dark curb drop into road
            fill_m(d, x0, y1, x1, y1 + 0.14, C("7a6f8c"))
            fill_m(d, x0, y1 + 0.14, x1, y1 + 0.28, C("2a2438"))
            d.line([px(x0), py(y1 + 0.28), px(x1), py(y1 + 0.28)], fill=OUTLINE)
        else:
            fill_m(d, x0, y0 - 0.25, x1, y0 - 0.12, C("2a2438"))
            fill_m(d, x0, y0 - 0.12, x1, y0, C("746986"))

    draw_sidewalk(-14.0, 14.0, 46.0, 16.47, curb_bottom=True)
    # Dropped kerb driveway for parking lot
    fill_m(d, 19.4, 16.32, 32.0, 16.65, C("5d536d"))
    fill_m(d, 19.4, 16.65, 32.0, 16.75, C("2c2638"))
    # Storm drain grates along curb (just like pixel.png!) + wet leaves & yellow hydrant curb paint
    fill_m(d, 17.8, 16.47, 19.3, 16.61, C("c89c2e"))
    fill_m(d, 17.8, 16.61, 19.3, 16.72, C("7a5a18"))
    for gx in [7.25, 23.5, 39.0]:
        box_px(d, px(gx), py(16.18), px(gx + 0.85), py(16.56), C("322c40"))
        for k in range(5):
            bx = px(gx) + 3 + k * 3
            d.rectangle([bx, py(16.24), bx + 1, py(16.50)], fill=OUTLINE)
    for _ in range(55):
        lx = rng.uniform(-10, 42)
        ly = rng.uniform(14.2, 16.4)
        lcol = C("6e4a2e") if rng.random() < 0.6 else C("8a6a38")
        d.rectangle([px(lx), py(ly), px(lx) + 2, py(ly) + 1], fill=lcol)

    draw_sidewalk(-14.0, 22.0, 46.0, 25.0, curb_bottom=False)
    # Plaza south of road
    fill_m(d, 5.5, 25.0, 12.0, 30.0, C("4c445c"))
    for i in range(6):
        d.line([px(5.5), py(25.0 + i), px(12.0), py(25.0 + i)], fill=C("383148"))
    for i in range(7):
        d.line([px(5.5 + i), py(25.0), px(5.5 + i), py(30.0)], fill=C("383148"))
    for tx, ty in TREES:
        if ty < 24.0:
            box_px(d, px(tx - 0.55), py(ty - 0.55), px(tx + 0.55), py(ty + 0.55), C("25202d"))

    # Organic glossy puddles (pixel.png style: darker mirror pools with crisp organic shapes!)
    puddle_zones = [
        ((-13, 17.0, 44, 21.4), 34),
        ((19.5, 9.2, 31.4, 13.5), 10),
        ((19.5, 2.2, 21.6, 8.8), 3),
        ((24.6, 8.8, 27.6, 11.4), 2),  # right in front of blue coupe headlights!
        ((-13, -0.8, 44, 1.5), 16),
        ((-13, 14.3, 44, 16.2), 12),
        ((-13, 22.3, 44, 24.6), 10),
    ]
    for (zx0, zy0, zx1, zy1), count in puddle_zones:
        for _ in range(count):
            cx = rng.uniform(zx0, zx1)
            cy = rng.uniform(zy0, zy1)
            rw = rng.uniform(0.55, 1.9)
            rh = rng.uniform(0.28, 0.65)
            # Multi-lobe organic puddle shape
            blobs = [(cx, cy, rw, rh)]
            for _ in range(rng.randint(1, 3)):
                blobs.append((cx + rng.uniform(-rw * 0.7, rw * 0.7), cy + rng.uniform(-rh * 0.4, rh * 0.4), rw * rng.uniform(0.4, 0.8), rh * rng.uniform(0.5, 0.85)))
            for bx, by, brw, brh in blobs:
                d.ellipse([px(bx - brw), py(by - brh) - 1, px(bx + brw), py(by + brh) - 1], fill=C("3d3756", 110))
            for bx, by, brw, brh in blobs:
                d.ellipse([px(bx - brw), py(by - brh), px(bx + brw), py(by + brh)], fill=C("171426", 195))
                dw.ellipse([px(bx - brw), py(by - brh), px(bx + brw), py(by + brh)], fill=255)

    # Nite Owl glossy mint tiled floor (3.5..18.5, 2.5..13.5)
    fill_m(d, 3.5, 2.5, 18.5, 13.5, C("a0e8d0"))
    fill_m(dw, 3.5, 2.5, 18.5, 13.5, 28)
    # Subtle cooler floor gloss near north coolers
    fill_m(dw, 7.2, 3.2, 14.3, 5.8, 62)
    for tx in range(15):
        for ty in range(11):
            x0 = 3.5 + tx
            y0 = 2.5 + ty
            col = C("a3ebd3") if (tx + ty) % 2 == 0 else C("99e3ca")
            if rng.random() < 0.14:
                col = shade(col, 0.96)
            fill_m(d, x0, y0, x0 + 1.0, y0 + 1.0, col)
            d.line([px(x0), py(y0), px(x0 + 1.0) - 1, py(y0)], fill=C("7cc8b0"))
            d.line([px(x0), py(y0), px(x0), py(y0 + 1.0) - 1], fill=C("7cc8b0"))
            # Subtle tile specular pixel
            if rng.random() < 0.25:
                d.rectangle([px(x0) + 2, py(y0) + 2, px(x0) + 4, py(y0) + 2], fill=C("c2f8e6"))
    # Subtle scuffs & worn floor details by entrance & aisles
    for _ in range(42):
        sx = rng.uniform(4.2, 17.8)
        sy = rng.uniform(4.0, 13.0)
        d.rectangle([px(sx), py(sy), px(sx) + rng.randint(1, 3), py(sy) + 1], fill=C("73b59f", 140))

    # Backroom floor (3.5..6.5, 2.5..5.75) - dimmer institutional tile
    fill_m(d, 3.5, 2.5, 6.5, 5.75, C("749086"))
    fill_m(dw, 3.5, 2.5, 6.5, 5.75, 10)
    for tx in range(3):
        for ty in range(4):
            x0 = 3.5 + tx
            y0 = 2.5 + ty
            d.line([px(x0), py(y0), px(min(6.5, x0 + 1.0)), py(y0)], fill=C("5c756c"))
            d.line([px(x0), py(y0), px(x0), py(min(5.75, y0 + 1.0))], fill=C("5c756c"))

    # Entrance doormat
    box_px(d, px(13.15), py(12.55), px(14.6), py(13.38), C("36424c"))
    for k in range(3):
        d.line([px(13.28), py(12.7 + k * 0.22), px(14.48), py(12.7 + k * 0.22)], fill=C("28323a"))

    # Repair Kiosk linoleum floor (0.25..3.0, 7.5..13.5)
    fill_m(d, 0.25, 7.5, 3.0, 13.5, C("484456"))
    fill_m(dw, 0.25, 7.5, 3.0, 13.5, 18)
    for ty in range(6):
        d.line([px(0.25), py(7.5 + ty), px(3.0), py(7.5 + ty)], fill=C("3a3646"))
    for tx in range(3):
        d.line([px(0.25 + tx), py(7.5), px(0.25 + tx), py(13.5)], fill=C("3a3646"))
    d.ellipse([px(0.8), py(9.8), px(2.0), py(11.1)], fill=C("322e3e", 160))

    # --- Crew Safehouse Garage floor (-13..-7, 2.5..13.5) ---
    fill_m(d, -13.0, 2.5, -7.0, 13.5, C("42404e"))
    fill_m(dw, -13.0, 2.5, -7.0, 13.5, 22)
    for gx in range(6):
        d.line([px(-13.0 + gx), py(2.5), px(-13.0 + gx), py(13.5)], fill=C("363442"))
    for gy in range(11):
        d.line([px(-13.0), py(2.5 + gy), px(-7.0), py(2.5 + gy)], fill=C("363442"))
    # Yellow/black hazard bay stripes at open garage entrance
    for k in range(8):
        sx0 = -11.6 + k * 0.42
        fill_m(d, sx0, 13.32, min(-8.2, sx0 + 0.22), 13.52, C("d8b030"))
    d.ellipse([px(-10.8), py(8.0), px(-8.8), py(10.0)], fill=C("2c2a36", 150))

    # --- Apt 2B Residential hardwood floor (-6.5..-0.5, 2.5..13.5) ---
    fill_m(d, -6.5, 2.5, -0.5, 13.5, C("7a5a42"))
    fill_m(dw, -6.5, 2.5, -0.5, 13.5, 10)
    for py_i in range(44):
        y = 2.5 + py_i * 0.25
        d.line([px(-6.5), py(y), px(-0.5), py(y)], fill=C("624632"))
    # Cozy woven rug in living room + tiled kitchen corner
    box_px(d, px(-5.9), py(10.1), px(-3.0), py(12.2), C("3e5266"))
    d.rectangle([px(-5.7), py(10.3), px(-3.2), py(12.0)], outline=C("7894ad"))
    fill_m(d, -2.5, 7.6, -0.5, 11.2, C("9c968c"))
    for ty in range(8):
        d.line([px(-2.5), py(7.6 + ty * 0.45), px(-0.5), py(7.6 + ty * 0.45)], fill=C("7e786e"))

    # --- Crown Pawn & Jewels mahogany parquet floor (32.5..44.5, 2.5..13.5) ---
    fill_m(d, 32.5, 2.5, 44.5, 13.5, C("8c6848"))
    fill_m(dw, 32.5, 2.5, 44.5, 13.5, 26)
    for tx in range(12):
        for ty in range(11):
            x0 = 32.5 + tx
            y0 = 2.5 + ty
            col = C("916d4c") if (tx + ty) % 2 == 0 else C("836042")
            fill_m(d, x0, y0, x0 + 1.0, y0 + 1.0, col)
            d.line([px(x0), py(y0), px(x0 + 1.0), py(y0)], fill=C("6e4f36"))
            d.line([px(x0), py(y0), px(x0), py(y0 + 1.0)], fill=C("6e4f36"))
    # Burgundy showroom carpet runner & plush dark-green back office carpet
    box_px(d, px(34.0), py(6.6), px(40.9), py(12.4), C("682632"))
    d.rectangle([px(34.2), py(6.8), px(40.7), py(12.2)], outline=C("c89c44"))
    fill_m(d, 39.5, 2.5, 44.5, 5.85, C("324d42"))
    box_px(d, px(34.0), py(12.65), px(35.5), py(13.4), C("462028"))

    # Ambient occlusion shadows from walls and surrounding roofs
    for x0, y0, x1, y1, _, _ in ROOFS:
        fill_m(d, x0 + 0.35, y0 + 0.45, x1 + 0.35, y1 + 0.45, (10, 8, 20, 105))
    fill_m(d, -13.5, 14.0, 45.2, 14.36, (10, 8, 20, 100))
    fill_m(d, 3.5, 2.5, 18.5, 2.95, (14, 24, 24, 52))
    fill_m(d, 3.5, 2.5, 3.78, 13.5, (14, 24, 24, 42))
    fill_m(d, 3.5, 2.5, 6.5, 2.92, (10, 16, 18, 55))
    fill_m(d, 0.25, 7.5, 3.0, 7.92, (10, 10, 18, 60))
    fill_m(d, 32.5, 2.5, 44.5, 2.95, (14, 10, 14, 55))
    fill_m(d, -6.5, 2.5, -0.5, 2.92, (14, 10, 14, 55))
    fill_m(d, -13.0, 2.5, -7.0, 2.92, (10, 10, 18, 55))
    # Anti-fatigue clerk mat behind Nite Owl counter
    box_px(d, px(14.65), py(6.35), px(16.1), py(7.25), C("3a424c"))
    for tx, ty in TREES:
        d.ellipse([px(tx - 1.1), py(ty - 0.9), px(tx + 1.9), py(ty + 2.0)], fill=(10, 8, 20, 85))

    img.save(OUT / "ground.png")
    wet.save(OUT / "wet_mask.png")


def bake_fixtures_and_emit():
    rng = random.Random(77)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img, "RGBA")
    en = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    den = ImageDraw.Draw(en, "RGBA")
    ew = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dew = ImageDraw.Draw(ew, "RGBA")

    # 1. Back walls first (north walls have a visible inner face going down into the room!)
    # Nite Owl north interior wall face
    fill_m(d, 3.5, 2.5, 18.5, 2.88, C("58746c"))
    d.line([px(3.5), py(2.88), px(18.5), py(2.88)], fill=C("3c524c"))
    fill_m(d, 3.5, 2.88, 18.5, 3.02, (12, 18, 20, 65))  # wall base AO

    # 2. 2.5D Drinks Coolers (5 glass bays along north wall: x=7.5..14.0, y=2.36..3.45)
    cx0, cy0, cx1, cy1 = px(7.5), py(2.36), px(14.0) - 1, py(3.46) - 1
    d.rectangle([cx0 + 2, cy1 + 1, cx1 + 2, cy1 + 6], fill=(10, 20, 24, 95))
    d.rectangle([cx0, cy0, cx1, cy1], fill=OUTLINE)
    d.rectangle([cx0 + 1, cy0 + 1, cx1 - 1, cy0 + 5], fill=C("3b4252"))
    d.line([cx0 + 1, cy0 + 1, cx1 - 1, cy0 + 1], fill=C("6a758c"))
    bay_cols = [
        (C("68e4f4"), C("a8f8ff")),
        (C("6ee898"), C("b0ffc8")),
        (C("68e4c8"), C("a8ffea")),
        (C("f6a868"), C("ffd49e")),
        (C("72c8f8"), C("b0e8ff")),
    ]
    for i in range(5):
        bx0 = cx0 + 3 + i * 30
        bx1 = bx0 + 27
        by0 = cy0 + 6
        by1 = cy1 - 2
        d.rectangle([bx0, by0, bx1, by1], fill=C("1a2e36"))
        d.rectangle([bx0 + 1, by0 + 1, bx1 - 1, by0 + 3], fill=C("e0fff8"))
        den.rectangle([bx0 + 1, by0 + 1, bx1 - 1, by0 + 3], fill=C("98ffee"))
        bcol, bhi = bay_cols[i]
        for row in range(2):
            ry = by0 + 6 + row * 6
            d.line([bx0 + 1, ry + 4, bx1 - 1, ry + 4], fill=C("284852"))
            for k in range(7):
                kx = bx0 + 2 + k * 3 + (k // 3)
                if kx + 2 <= bx1 - 1:
                    d.rectangle([kx, ry, kx + 1, ry + 3], fill=bcol)
                    d.point((kx, ry), fill=bhi)
                    den.rectangle([kx, ry, kx + 1, ry + 3], fill=shade(bcol, 0.9))

    # 3. 2.5D Gondola shelves (x=7.25..8.25 and 10.25..11.25, y=6..9.5)
    def draw_gondola(x0, y0, x1, y1, seed_off=0):
        ix0, iy0, ix1, iy1 = px(x0), py(y0), px(x1) - 1, py(y1) - 1
        d.rectangle([ix0 + 3, iy0 + 4, ix1 + 4, iy1 + 6], fill=(12, 16, 22, 95))
        d.rectangle([ix0, iy0, ix1, iy1], fill=OUTLINE)
        d.rectangle([ix0 + 1, iy0 + 1, ix1 - 1, iy1 - 1], fill=C("444456"))
        # Metallic endcaps & center divider
        mid = (ix0 + ix1) // 2
        d.rectangle([ix0 + 1, iy0 + 1, ix1 - 1, iy0 + 3], fill=C("6a6a80"))
        d.rectangle([ix0 + 1, iy1 - 5, ix1 - 1, iy1 - 1], fill=C("323242"))
        d.line([ix0 + 1, iy1 - 5, ix1 - 1, iy1 - 5], fill=OUTLINE)
        d.rectangle([mid - 1, iy0 + 4, mid + 1, iy1 - 6], fill=C("262634"))
        # Stacked 2.5D product boxes along both sides
        sy = iy0 + 5
        idx = seed_off
        while sy + 10 <= iy1 - 6:
            for sx0, sx1, p_i in [(ix0 + 2, mid - 2, idx), (mid + 2, ix1 - 2, idx + 4)]:
                col = C(PRODUCTS[p_i % len(PRODUCTS)])
                d.rectangle([sx0, sy, sx1, sy + 8], fill=OUTLINE)
                d.rectangle([sx0 + 1, sy + 1, sx1 - 1, sy + 4], fill=shade(col, 1.15))
                d.rectangle([sx0 + 1, sy + 5, sx1 - 1, sy + 7], fill=shade(col, 0.78))
                d.point((sx0 + 1, sy + 1), fill=shade(col, 1.35))
            sy += 11
            idx += 1

    draw_gondola(7.25, 6.0, 8.25, 9.5, 0)
    draw_gondola(10.25, 6.0, 11.25, 9.5, 3)

    # Wall racks (west shop wall & north-east wall)
    block_25d(d, 3.5, 6.5, 4.0, 10.5, C("5a5a70"), C("3a3a4c"), front_h=6)
    for k in range(8):
        col = C(PRODUCTS[(k + 2) % len(PRODUCTS)])
        fill_m(d, 3.56, 6.6 + k * 0.46, 3.92, 6.95 + k * 0.46, col)
    for rx0, rx1 in [(14.25, 15.5), (16.75, 18.5)]:
        block_25d(d, rx0, 2.5, rx1, 3.05, C("5a5a70"), C("38384a"), front_h=6)
        sx = rx0 + 0.1
        k = int(rx0)
        while sx + 0.25 <= rx1 - 0.1:
            col = C(PRODUCTS[k % len(PRODUCTS)])
            fill_m(d, sx, 2.58, sx + 0.24, 2.82, shade(col, 1.1))
            fill_m(d, sx, 2.82, sx + 0.24, 2.96, shade(col, 0.75))
            sx += 0.3
            k += 1

    # 4. 2.5D Honey-Oak L-Counter with recessed front snack case & wood panel trim (pixel.png style!)
    fill_m(d, 14.08, 7.65, 17.65, 8.32, (14, 14, 22, 95))
    fill_m(d, 14.08, 8.05, 14.68, 10.78, (14, 14, 22, 95))
    block_25d(d, 14.0, 7.46, 17.5, 8.16, C("e8a84c"), C("a46424"), front_h=8, shadow_a=0)
    block_25d(d, 14.0, 7.9, 14.54, 10.56, C("e8a84c"), C("a46424"), front_h=8, shadow_a=0)
    fill_m(d, 14.05, 7.52, 14.48, 7.98, C("e8a84c"))
    # Recessed wooden front panel moldings & front impulse snack shelf
    for px_i in range(3):
        fx = 14.7 + px_i * 0.92
        d.rectangle([px(fx), py(7.92), px(fx + 0.72), py(8.10)], outline=C("784618"))
    # Cash register (2.5D dark grey box with glowing green LCD)
    block_25d(d, 14.92, 7.42, 15.58, 7.92, C("3d404e"), C("252732"), front_h=5, shadow_a=60)
    fill_m(d, 15.05, 7.52, 15.38, 7.66, C("34845a"))
    fill_m(den, 15.05, 7.52, 15.38, 7.66, C("48e884"))
    # Candy rack & card terminal on counter
    block_25d(d, 16.15, 7.48, 16.82, 7.90, C("4e3e60"), C("322640"), front_h=4, shadow_a=40)
    for k in range(4):
        fill_m(d, 16.22 + k * 0.14, 7.54, 16.32 + k * 0.14, 7.72, C(PRODUCTS[k * 2]))
    block_25d(d, 17.0, 7.55, 17.34, 7.88, C("383a48"), C("222430"), front_h=3, shadow_a=30)
    fill_m(den, 17.08, 7.62, 17.24, 7.72, C("38a0ff"))

    # 5. Backroom: 2.5D wooden crates, recorder desk, mop bucket
    def draw_crate(x0, y0, x1, y1):
        block_25d(d, x0, y0, x1, y1, C("b88048"), C("7d5128"), front_h=7)
        ix0, iy0, ix1, iy1 = px(x0) + 2, py(y0) + 2, px(x1) - 3, py(y1) - 9
        if iy1 > iy0 + 2:
            d.line([ix0, iy0, ix1, iy1], fill=C("8a5a2e"))
            d.line([ix1, iy0, ix0, iy1], fill=C("8a5a2e"))
        # Front plank lines
        fy = py(y1) - 5
        d.line([ix0, fy, ix1, fy], fill=C("5c391a"))

    draw_crate(3.75, 2.75, 5.0, 3.55)
    draw_crate(5.2, 2.7, 6.3, 3.6)
    # Recorder desk (2.5D desk; recorder prop sits on top)
    block_25d(d, 5.3, 3.9, 6.4, 4.55, C("7a563a"), C("4e3422"), front_h=6)
    # Mop bucket
    d.ellipse([px(5.8), py(5.05), px(6.22), py(5.48)], fill=OUTLINE)
    d.ellipse([px(5.84), py(5.08), px(6.18), py(5.42)], fill=C("e0b22e"))
    d.ellipse([px(5.9), py(5.14), px(6.12), py(5.32)], fill=C("609098"))

    # Lived-in Nite Owl clutter (B.png inspired):
    # Yellow wet floor A-frame sign near entrance aisle
    wx, wy = px(6.1), py(11.6)
    d.rectangle([wx + 1, wy + 2, wx + 12, wy + 13], fill=(10, 14, 18, 80))
    d.polygon([(wx + 6, wy), (wx + 12, wy + 11), (wx, wy + 11)], fill=OUTLINE)
    d.polygon([(wx + 6, wy + 2), (wx + 10, wy + 10), (wx + 2, wy + 10)], fill=C("f0c430"))
    d.rectangle([wx + 5, wy + 5, wx + 7, wy + 8], fill=OUTLINE)
    # Magazine/newspaper spinner rack near west wall
    block_25d(d, 4.35, 11.4, 5.15, 12.2, C("586074"), C("383e4e"), front_h=6)
    for k, mcol in enumerate(["e05048", "48a0e0", "f0c040", "70c860"]):
        fill_m(d, 4.42 + (k % 2) * 0.34, 11.46 + (k // 2) * 0.22, 4.70 + (k % 2) * 0.34, 11.64 + (k // 2) * 0.22, C(mcol))
    # Coffee pot + trash bin + wall clock behind counter
    block_25d(d, 17.65, 5.2, 18.4, 5.9, C("3a3c48"), C("22242e"), front_h=5)
    fill_m(d, 17.85, 5.32, 18.2, 5.58, C("6a3a22"))
    fill_m(den, 17.75, 5.45, 17.84, 5.54, C("ff4838"))  # coffee power LED
    d.ellipse([px(17.7), py(8.35), px(18.3), py(8.95)], fill=OUTLINE)
    d.ellipse([px(17.76), py(8.41), px(18.24), py(8.89)], fill=C("444a58"))
    d.ellipse([px(17.84), py(8.49), px(18.16), py(8.81)], fill=C("222630"))
    # Stacked restock box by backroom doorway
    block_25d(d, 6.9, 3.65, 7.45, 4.25, C("b88248"), C("7c5228"), front_h=5)
    # Overhead fluorescent tube strips along ceiling shadows (subtle mint bar accents)
    for fx0, fx1 in [(8.0, 10.6), (11.6, 14.2)]:
        fill_m(den, fx0, 2.48, fx1, 2.55, C("b4fff0"))

    # 6. Repair Kiosk fixtures (2.5D tool chest, bench, counter, oil drum, warm worklamp)
    block_25d(d, 0.25, 7.5, 1.75, 8.05, C("586074"), C("383e4e"), front_h=6)
    block_25d(d, 0.25, 9.0, 2.0, 9.55, C("a8743c"), C("6e4820"), front_h=6)
    fill_m(d, 0.5, 9.08, 1.65, 9.3, C("7cb0c4"))
    # Repair bench with glowing phone screens
    block_25d(d, 2.2, 10.3, 2.95, 12.4, C("504c62"), C("322e40"), front_h=6)
    for k in range(4):
        sy = 10.52 + k * 0.45
        box_px(d, px(2.34), py(sy), px(2.64), py(sy + 0.3), C("1d202a"))
        if k != 2:
            fill_m(dew, 2.39, sy + 0.05, 2.58, sy + 0.24, C("4898d8"))
    # Red rolling tool chest (pixel.png style!)
    block_25d(d, 0.4, 11.6, 1.3, 12.55, C("cc3c34"), C("8e221e"), front_h=9)
    for k in range(3):
        dy = py(12.55) - 8 + k * 3
        d.line([px(0.5), dy, px(1.2), dy], fill=C("5a1412"))
        d.line([px(0.72), dy - 1, px(0.98), dy - 1], fill=C("d8d0c8"))  # drawer handle
    # Blue stool
    d.ellipse([px(1.42), py(10.12), px(1.98), py(10.68)], fill=OUTLINE)
    d.ellipse([px(1.47), py(10.17), px(1.93), py(10.63)], fill=C("3860b4"))
    d.ellipse([px(1.54), py(10.22), px(1.78), py(10.42)], fill=C("5a84d8"))
    # Warm worklamp bar on kiosk north wall
    fill_m(dew, 0.7, 7.45, 1.55, 7.58, C("ffd880"))

    # --- 6b. Crew Safehouse Garage fixtures (-13..-7, 2.5..13.5) ---
    # Steel stash locker
    block_25d(d, -12.9, 3.4, -12.0, 5.0, C("4e5e6e"), C("303c48"), front_h=7)
    fill_m(dew, -12.5, 3.55, -12.3, 3.65, C("58f088"))
    # Wardrobe rack with colourful hanging jackets
    block_25d(d, -12.9, 6.0, -12.0, 7.6, C("5a4a42"), C("3a2e28"), front_h=6)
    for k, wc in enumerate(["d8392b", "3a5e46", "767e92", "2d5fa8", "f2b630"]):
        fill_m(d, -12.78, 6.15 + k * 0.26, -12.14, 6.36 + k * 0.26, C(wc))
    # Stacked spare tyres in SW corner & red mechanic toolbox on east wall
    for ty_i in range(2):
        tx_c, ty_c = -12.35, 11.2 + ty_i * 0.78
        d.ellipse([px(tx_c - 0.34), py(ty_c - 0.34), px(tx_c + 0.34), py(ty_c + 0.34)], fill=OUTLINE)
        d.ellipse([px(tx_c - 0.28), py(ty_c - 0.28), px(tx_c + 0.28), py(ty_c + 0.28)], fill=C("22202a"))
        d.ellipse([px(tx_c - 0.14), py(ty_c - 0.14), px(tx_c + 0.14), py(ty_c + 0.14)], fill=C("4a4658"))
    block_25d(d, -7.85, 5.4, -7.15, 6.55, C("b83430"), C("761e1c"), front_h=7)
    d.line([px(-7.8), py(6.38), px(-7.2), py(6.38)], fill=C("e2b8b4"))
    # Gear workbench with warm desk lamp
    block_25d(d, -8.9, 3.2, -7.2, 4.5, C("8c623a"), C("5a3c22"), front_h=7)
    fill_m(d, -8.6, 3.45, -7.6, 4.0, C("3a4250"))
    fill_m(dew, -8.75, 3.32, -8.45, 3.48, C("ffd068"))
    # Overhead garage shop light
    fill_m(dew, -11.2, 2.52, -8.8, 2.66, C("d8f0ff"))

    # --- 6c. Apt 2B Residential fixtures (-6.5..-0.5, 2.5..13.5) ---
    # Bed with teal duvet & pillows
    block_25d(d, -6.2, 2.9, -4.6, 5.0, C("3d5e78"), C("263d50"), front_h=6)
    fill_m(d, -6.08, 3.05, -5.42, 3.55, C("e8e2d6"))
    fill_m(d, -5.32, 3.05, -4.72, 3.55, C("e8e2d6"))
    # Bedroom dresser
    block_25d(d, -2.2, 2.8, -0.8, 3.7, C("8c5e3a"), C("5a3a22"), front_h=7)
    # Living room sofa & TV console (glowing flickering blue TV!)
    block_25d(d, -5.8, 9.2, -3.8, 10.2, C("34545c"), C("20363c"), front_h=7)
    block_25d(d, -5.4, 12.1, -3.6, 12.9, C("4e3828"), C("322218"), front_h=6)
    box_px(d, px(-5.1), py(12.22), px(-3.9), py(12.66), C("1c2432"))
    fill_m(dew, -5.0, 12.28, -4.0, 12.60, C("4898d8"))
    # Kitchen counter & stove
    block_25d(d, -1.8, 8.2, -0.7, 10.8, C("9c968e"), C("68625c"), front_h=6)
    box_px(d, px(-1.62), py(9.4), px(-0.88), py(10.1), C("262830"))
    # Warm Apt 2B front window lamp glow
    fill_m(dew, -5.6, 13.72, -3.2, 13.86, C("ffba60"))

    # --- 6d. Crown Pawn & Jewels fixtures (32.5..44.5, 2.5..13.5) ---
    # Vintage curio display shelves & framed art along north showroom wall
    block_25d(d, 33.1, 2.75, 38.4, 3.55, C("6a442c"), C("422818"), front_h=7)
    for gi, gcol in enumerate(["d88838", "c84848", "48a898", "e8c448", "8868c8", "d8d4c8"]):
        gx = 33.35 + gi * 0.82
        box_px(d, px(gx), py(2.92), px(gx + 0.52), py(3.38), C(gcol))
    # Potted showroom plants flanking the carpet entrance
    for plx, ply in [(33.25, 12.65), (41.0, 12.65)]:
        d.ellipse([px(plx - 0.32), py(ply - 0.32), px(plx + 0.32), py(ply + 0.32)], fill=OUTLINE)
        d.ellipse([px(plx - 0.26), py(ply - 0.26), px(plx + 0.26), py(ply + 0.26)], fill=C("7a4834"))
        d.ellipse([px(plx - 0.20), py(ply - 0.20), px(plx + 0.20), py(ply + 0.20)], fill=C("346a42"))
    # Armored mahogany pawn counter
    block_25d(d, 41.5, 8.0, 42.25, 12.05, C("9a5c34"), C("5c321a"), front_h=7)
    block_25d(d, 41.5, 8.0, 44.5, 8.65, C("9a5c34"), C("5c321a"), front_h=7)
    fill_m(d, 41.55, 8.06, 42.2, 8.6, C("9a5c34"))
    # Gold register on pawn counter
    block_25d(d, 41.62, 9.45, 42.18, 10.12, C("484654"), C("282632"), front_h=4)
    fill_m(dew, 41.72, 9.56, 41.98, 9.72, C("f0c848"))
    # Back office desks (security monitor & blueprints desk)
    block_25d(d, 41.8, 2.8, 43.8, 3.65, C("6a442c"), C("422818"), front_h=6)
    block_25d(d, 39.9, 2.8, 41.2, 3.65, C("6a442c"), C("422818"), front_h=6)
    # 4 Display case bases (glass tops & jewels drawn dynamically by props.gd!)
    for dx0, dy0 in [(35.3, 8.0), (38.3, 8.0), (35.3, 10.5), (38.3, 10.5)]:
        block_25d(d, dx0, dy0, dx0 + 1.8, dy0 + 0.85, C("582430"), C("34141c"), front_h=6)
        d.rectangle([px(dx0 + 0.08), py(dy0 + 0.08), px(dx0 + 1.72), py(dy0 + 0.56)], fill=C("782c3c"))
    # Crown Pawn warm golden neon storefront bar & iconic glowing CROWN sign!
    fill_m(d, 36.25, 13.78, 43.75, 13.92, C("f8c448"))
    fill_m(dew, 36.25, 13.74, 43.75, 13.94, C("ffb830"))
    # Pixel neon CROWN plaque at x=39.95, y=13.85 (mirroring Nite Owl's neon owl!)
    cr_x, cr_y = px(39.95), py(13.82)
    box_px(d, cr_x - 16, cr_y - 10, cr_x + 16, cr_y + 8, C("1b1420"))
    crown_pts = [
        (cr_x - 11, cr_y + 4), (cr_x - 11, cr_y - 5), (cr_x - 6, cr_y),
        (cr_x, cr_y - 7), (cr_x + 6, cr_y), (cr_x + 11, cr_y - 5), (cr_x + 11, cr_y + 4),
    ]
    d.polygon(crown_pts, fill=C("ffca44"))
    dew.polygon(crown_pts, fill=C("ffbe28"))
    for jx in [-11, 0, 11]:
        dew.rectangle([cr_x + jx - 1, cr_y - 7 if jx == 0 else cr_y - 6, cr_x + jx + 1, cr_y - 5 if jx == 0 else cr_y - 4], fill=C("fff6c0"))
    # Glowing "GARAGE" subtle green header light on safehouse
    fill_m(dew, -11.4, 13.74, -8.4, 13.86, C("48d888"))

    # 7. Yard pallets, wheelie bin, trash bags
    block_25d(d, 0.5, 3.5, 1.5, 4.5, C("9c7444"), C("624624"), front_h=4)
    for i in range(4):
        fill_m(d, 0.55, 3.56 + i * 0.22, 1.45, 3.68 + i * 0.22, C("b89058"))
    block_25d(d, 2.2, 1.8, 2.9, 2.65, C("3a624e"), C("223d30"), front_h=7)
    for bx, by in [(2.35, 0.65), (2.7, 0.95), (1.1, 6.4)]:
        d.ellipse([px(bx - 0.28), py(by - 0.24), px(bx + 0.28), py(by + 0.28)], fill=OUTLINE)
        d.ellipse([px(bx - 0.23), py(by - 0.2), px(bx + 0.23), py(by + 0.22)], fill=C("262432"))
        d.ellipse([px(bx - 0.14), py(by - 0.14), px(bx - 0.02), py(by - 0.04)], fill=C("4a465c"))

    # 8. 2.5D Ribbed Dumpsters in alley & parking lot (pixel.png style!)
    def draw_dumpster(x0, y0, x1, y1, top_hex, front_hex):
        block_25d(d, x0, y0, x1, y1, C(top_hex), C(front_hex), front_h=9)
        ix0, iy0, ix1, iy1 = px(x0), py(y0), px(x1) - 1, py(y1) - 1
        mid = (ix0 + ix1) // 2
        d.line([mid, iy0 + 1, mid, iy1 - 10], fill=OUTLINE)
        # Ribbed front panels
        for rx in range(ix0 + 4, ix1 - 3, 5):
            d.line([rx, iy1 - 8, rx, iy1 - 2], fill=shade(C(front_hex), 0.72))

    draw_dumpster(8.0, -0.95, 9.75, -0.15, "346c50", "1e4432")
    draw_dumpster(20.0, 2.45, 21.75, 3.5, "2e6268", "1b3c42")
    # Cardboard & barrel in alley
    block_25d(d, 11.0, -0.85, 12.2, -0.3, C("967248"), C("644a2c"), front_h=5)
    d.ellipse([px(16.5), py(-0.85), px(17.1), py(-0.25)], fill=OUTLINE)
    d.ellipse([px(16.56), py(-0.79), px(17.04), py(-0.31)], fill=C("544668"))
    d.ellipse([px(16.66), py(-0.69), px(16.94), py(-0.41)], fill=C("362c44"))

    # 9. 2.5D Walls (with crisp top caps + darker vertical front wall faces + brick texture on storefront!)
    for x0, y0, x1, y1 in WALLS:
        fh = 7 if (y1 - y0) <= 0.6 else 5
        block_25d(d, x0, y0, x1, y1, C("4d4362"), C("312942"), front_h=fh, shadow_a=75)
    # Warm textured brick front face on Nite Owl exterior south pillars (B.png flavour!)
    for bx0, bx1 in [(3.05, 4.7), (14.8, 18.95)]:
        ix0, iy0, ix1, iy1 = px(bx0), py(13.72), px(bx1) - 1, py(14.04) - 1
        d.rectangle([ix0, iy0, ix1, iy1], fill=C("5a3838"))
        for row_i, ry in enumerate(range(iy0, iy1, 3)):
            d.line([ix0, ry, ix1, ry], fill=C("382224"))
            for rx in range(ix0 + (row_i % 2) * 4, ix1, 8):
                d.line([rx, ry, rx, min(iy1, ry + 2)], fill=C("382224"))
    # Warm storefront wall sconces flanking Nite Owl
    for sx in [3.9, 15.8, 18.2]:
        box_px(d, px(sx) - 3, py(13.94), px(sx) + 3, py(14.12), C("322a3a"))
        den.rectangle([px(sx) - 2, py(13.98), px(sx) + 2, py(14.08)], fill=C("ffb854"))
    # Glowing "OPEN 24" red/cyan sign in Nite Owl east storefront window (B.png iconic touch!)
    box_px(d, px(15.2), py(13.68), px(16.5), py(13.98), C("1c202e"))
    fill_m(den, 15.28, 13.73, 16.42, 13.84, C("ff3c54"))
    fill_m(den, 15.28, 13.86, 16.42, 13.94, C("4ce4ff"))
    # Repair Kiosk warm amber window sign
    fill_m(dew, 0.45, 13.74, 1.55, 13.88, C("ffb448"))
    # Chain-link fence along north edge of parking lot (B.png detail!)
    for fx in range(px(19.2), px(31.8), 10):
        d.line([fx, py(1.75), fx, py(2.05)], fill=C("5a566e"), width=2)
    d.line([px(19.2), py(1.85), px(31.8), py(1.85)], fill=C("78748e"), width=1)
    d.line([px(19.2), py(1.98), px(31.8), py(1.98)], fill=C("444056"), width=1)
    # Tiny "PARKING" metal sign on north fence
    box_px(d, px(28.0), py(1.72), px(29.2), py(2.12), C("d8d4c8"))
    d.line([px(28.2), py(1.86), px(29.0), py(1.86)], fill=C("282430"))
    d.line([px(28.2), py(1.98), px(28.9), py(1.98)], fill=C("282430"))

    # Nite Owl storefront window sill & propped-open entrance door frame
    block_25d(d, 4.75, 13.75, 12.5, 14.08, C("443c54"), C("2c253a"), front_h=5, shadow_a=65)
    # Bright glowing magenta neon tube running along storefront sill (signature pixel.png detail!)
    fill_m(d, 4.82, 13.78, 12.42, 13.90, C("ff4ca8"))
    fill_m(den, 4.82, 13.75, 12.42, 13.94, C("ff2e93"))
    # Propped-open glass entry door
    box_px(d, px(12.88), py(11.95), px(13.08), py(13.52), C("96ccd8"))
    fill_m(d, 13.0, 13.5, 14.75, 14.0, C("7ebea8", 160))  # threshold
    # Backroom propped wood door
    box_px(d, px(4.5), py(5.0), px(4.64), py(5.75), C("a87640"))
    # Yard lamp bulb
    fill_m(den, 2.3, 6.82, 2.52, 6.96, C("ffc868"))

    # 10. Parking lot bollards, trolley, street furniture
    for bx in [21.625, 24.625, 27.625, 30.625]:
        d.ellipse([px(bx - 0.15), py(13.75), px(bx + 0.15), py(14.05)], fill=OUTLINE)
        d.ellipse([px(bx - 0.11), py(13.79), px(bx + 0.11), py(13.99)], fill=C("8f88a0"))
        d.point((px(bx) - 1, py(13.86)), fill=C("d8d0e8"))
    # Fire hydrant (2.5D red)
    d.ellipse([px(18.42), py(15.48), px(18.82), py(15.88)], fill=OUTLINE)
    d.ellipse([px(18.46), py(15.52), px(18.78), py(15.84)], fill=C("cc342e"))
    d.ellipse([px(18.50), py(15.54), px(18.66), py(15.68)], fill=C("f47264"))
    # Trash bins
    for bx, by in [(-1.5, 15.6), (33.2, 15.6), (13.2, 24.5)]:
        d.ellipse([px(bx - 0.32), py(by - 0.28), px(bx + 0.32), py(by + 0.34)], fill=OUTLINE)
        d.ellipse([px(bx - 0.27), py(by - 0.24), px(bx + 0.27), py(by + 0.26)], fill=C("2c4e40"))
        d.ellipse([px(bx - 0.15), py(by - 0.14), px(bx + 0.15), py(by + 0.14)], fill=C("172822"))
    # Blue newspaper box
    block_25d(d, 3.65, 14.15, 4.3, 14.58, C("3466b4"), C("20427a"), front_h=6)
    # Benches
    for bx0, by0, bx1, by1 in [(17, 24.45, 19, 24.9), (24.4, 22.55, 26.6, 22.95), (7.5, 29.2, 10.0, 29.65)]:
        block_25d(d, bx0, by0, bx1, by1, C("9c7448"), C("624628"), front_h=4)
    # Plaza planters & glowing vending machine
    for px0, py0 in [(6.2, 25.6), (11.3, 25.6)]:
        block_25d(d, px0 - 0.4, py0 - 0.3, px0 + 0.4, py0 + 0.35, C("6a5a4a"), C("44382c"), front_h=5)
        fill_m(d, px0 - 0.3, py0 - 0.22, px0 + 0.3, py0 + 0.08, C("2e5238"))
    block_25d(d, 11.2, 26.4, 11.9, 27.05, C("2c3e62"), C("1b2740"), front_h=8)
    fill_m(dew, 11.3, 26.65, 11.8, 26.95, C("58b4e8"))

    # Streetlamp bases
    for (p0x, p0y), _ in LAMPS:
        d.ellipse([px(p0x - 0.16), py(p0y - 0.14), px(p0x + 0.16), py(p0y + 0.18)], fill=OUTLINE)
        d.ellipse([px(p0x - 0.11), py(p0y - 0.1), px(p0x + 0.11), py(p0y + 0.12)], fill=C("4c465e"))

    img.save(OUT / "fixtures.png")
    en.save(OUT / "emit_nite.png")
    ew.save(OUT / "emit_world.png")


def bake_roofs():
    rng = random.Random(55)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img, "RGBA")

    for x0, y0, x1, y1, hex_col, kind in ROOFS:
        col = C(hex_col)
        # 2.5D Roof block with parapet walls & front building facade edge!
        block_25d(d, x0, y0, x1, y1, shade(col, 1.15), shade(col, 0.7), front_h=10, shadow_a=0)
        ix0, iy0, ix1, iy1 = px(x0 + 0.42), py(y0 + 0.42), px(x1 - 0.42), py(y1 - 0.55)
        if ix1 > ix0 and iy1 > iy0:
            d.rectangle([ix0 - 1, iy0 - 1, ix1 + 1, iy1 + 1], fill=shade(col, 0.72))
            d.rectangle([ix0, iy0, ix1, iy1], fill=col)
            if kind == "tar":
                for _ in range(max(2, int((x1 - x0) * (y1 - y0) / 14))):
                    rw = rng.randint(14, 48)
                    rh = rng.randint(10, 28)
                    rx = rng.randint(ix0, max(ix0, ix1 - rw))
                    ry = rng.randint(iy0, max(iy0, iy1 - rh))
                    d.rectangle([rx, ry, rx + rw, ry + rh], fill=shade(col, 0.92 if rng.random() < 0.5 else 1.07))
            elif kind == "metal":
                for sx in range(ix0, ix1, 4):
                    d.line([sx, iy0, sx, iy1], fill=shade(col, 1.12))
                    d.line([sx + 2, iy0, sx + 2, iy1], fill=shade(col, 0.85))
            elif kind == "gravel":
                for sy in range(iy0 + 2, iy1 - 1, 4):
                    for sx in range(ix0 + 2 + (sy % 6), ix1 - 1, 7):
                        d.point((sx, sy), fill=shade(col, 1.18 if (sx + sy) % 3 else 0.84))
            elif kind == "deck":
                dx0, dy0, dx1, dy1 = ix0 + 8, iy0 + 8, ix1 - 8, min(iy1 - 8, iy0 + 86)
                d.rectangle([dx0, dy0, dx1, dy1], fill=C("5a3e2c"))
                for sy in range(dy0, dy1, 5):
                    d.line([dx0, sy, dx1, sy], fill=C("3e2a1e"))

    # Water tower on north-east roof
    tcx, tcy = px(27.6), py(-3.2)
    tr = int(1.6 * PX)
    d.ellipse([tcx - tr + 6, tcy - tr + 8, tcx + tr + 6, tcy + tr + 8], fill=(10, 8, 20, 100))
    d.ellipse([tcx - tr - 1, tcy - tr - 1, tcx + tr + 1, tcy + tr + 1], fill=OUTLINE)
    d.ellipse([tcx - tr, tcy - tr, tcx + tr, tcy + tr], fill=C("6a4c36"))
    d.ellipse([tcx - tr + 5, tcy - tr + 5, tcx + tr - 5, tcy + tr - 5], fill=C("5a3e2c"))
    for k in range(12):
        a = k * math.tau / 12.0
        d.line([tcx + int(math.cos(a) * 5), tcy + int(math.sin(a) * 5), tcx + int(math.cos(a) * (tr - 4)), tcy + int(math.sin(a) * (tr - 4))], fill=C("442e20"))
    d.ellipse([tcx - 6, tcy - 6, tcx + 6, tcy + 6], fill=C("3d384c"))

    # Roof AC units on north & south roofs
    for ax, ay, aw, ah in [(14.5, -4.5, 1.6, 1.3), (37.0, -4.5, 1.6, 1.3), (-9.5, -4.2, 1.6, 1.3)]:
        block_25d(d, ax, ay, ax + aw, ay + ah, C("6a657e"), C("464258"), front_h=6)
        fcx, fcy = px(ax + aw * 0.65), py(ay + ah * 0.42)
        fr = int(min(aw, ah) * 0.28 * PX)
        d.ellipse([fcx - fr - 1, fcy - fr - 1, fcx + fr + 1, fcy + fr + 1], fill=OUTLINE)
        d.ellipse([fcx - fr, fcy - fr, fcx + fr, fcy + fr], fill=C("221e2e"))

    # Skylights on south roofs
    for sx in [-12.0, -9.8, 16.0, 24.0]:
        block_25d(d, sx, 26.5, sx + 1.4, 27.4, C("2d3b54"), C("1d2638"), front_h=4)

    # Fire escapes along north alley
    for fx in [-9.5, 13.5, 35.0]:
        box_px(d, px(fx), py(-1.0), px(fx + 3.0), py(0.1), C("221e2e"))
        for x in range(px(fx) + 3, px(fx + 3.0) - 2, 4):
            d.line([x, py(-0.92), x, py(0.02)], fill=C("5c5670"))
        d.line([px(fx) + 1, py(0.02), px(fx + 3.0) - 1, py(0.02)], fill=C("7c7694"))

    # Billboard on north-west roof
    block_25d(d, -11.5, -1.6, -3.5, -1.12, C("3c384c"), C("242030"), front_h=4)

    # Lush layered pixel trees
    for tx, ty in TREES:
        cx, cy = px(tx), py(ty)
        r0 = int(1.52 * PX)
        d.ellipse([cx - r0 - 1, cy - r0 - 1, cx + r0 + 1, cy + r0 + 1], fill=OUTLINE)
        d.ellipse([cx - r0, cy - r0, cx + r0, cy + r0], fill=C("1d3427"))
        for _ in range(9):
            ox = rng.randint(-r0 // 2, r0 // 2)
            oy = rng.randint(-r0 // 2, r0 // 2)
            rr = rng.randint(r0 // 3, r0 // 2)
            d.ellipse([cx + ox - rr, cy + oy - rr, cx + ox + rr, cy + oy + rr], fill=C("284734"))
        for _ in range(6):
            ox = rng.randint(-r0 // 2, r0 // 5)
            oy = rng.randint(-r0 // 2, r0 // 5)
            rr = rng.randint(r0 // 5, r0 // 3)
            d.ellipse([cx + ox - rr, cy + oy - rr, cx + ox + rr, cy + oy + rr], fill=C("3a6246"))
        d.ellipse([cx - r0 // 2, cy - r0 // 2, cx - r0 // 6, cy - r0 // 6], fill=C("548658"))

    # Bus shelter smoked glass roof
    box_px(d, px(24.0), py(22.35), px(27.5), py(23.25), (110, 145, 175, 115))
    d.line([px(24.0) + 2, py(22.35) + 2, px(27.5) - 2, py(22.35) + 2], fill=(200, 225, 255, 135))

    # 2.5D Upright Streetlamp posts + curved arms + lamp hoods (pixel.png style!)
    for (p0x, p0y), (p1x, p1y) in LAMPS:
        ax, ay = px(p0x), py(p0y)
        # Grounded base collar + tall upright pole rising 24px north-upward + horizontal arm!
        box_px(d, ax - 3, ay - 2, ax + 3, ay + 2, C("3c364c"))
        top_y = ay - 22
        arm_dir = 1 if p0y < 19.0 else -1
        arm_x = ax + arm_dir * 12
        d.line([(ax, ay - 2), (ax, top_y)], fill=OUTLINE, width=5)
        d.line([(ax, ay - 2), (ax, top_y)], fill=C("4e4860"), width=3)
        d.line([(ax - 1, ay - 2), (ax - 1, top_y)], fill=C("6a6380"), width=1)
        d.line([(ax, top_y), (arm_x, top_y)], fill=OUTLINE, width=4)
        d.line([(ax, top_y), (arm_x, top_y)], fill=C("5a546e"), width=2)
        box_px(d, arm_x - 5, top_y - 2, arm_x + 5, top_y + 4, C("443e54"))

    # Overhead power cables across street
    for (x0, y0), (x1, y1) in [((-0.6, 14.0), (-4.5, 25.0)), ((20.5, 14.0), (17.2, 25.0)), ((32.4, 13.0), (37.5, 25.0))]:
        d.line([px(x0), py(y0), px(x1), py(y1)], fill=(22, 18, 32, 210), width=1)

    img.save(OUT / "roofs.png")


if __name__ == "__main__":
    bake_ground_and_wet()
    bake_fixtures_and_emit()
    bake_roofs()
    print(f"Baked 2.5D pixel-art world layers ({W}x{H}) into {OUT}")

"""Bake every sprite and map. Run: python tools/art/bake.py [preview_dir]

Writes assets/atlas.png (albedo), assets/atlas_e.png (emission), assets/atlas.json and, per map,
assets/<map>_ground.png, <map>_wet.png, <map>_walls.png and <map>.json.
"""
import json
import sys
from pathlib import Path

from PIL import Image

import den
import ground
import items as loose_items
import maps
import pawn
import store
import street
from kit import OUT, PX, REGISTRY, S, C

ASSETS = Path(__file__).resolve().parents[2] / "assets"


def extras():
    """Rubble, shards and small things that only exist once something has gone wrong."""
    for i in range(3):
        s = S(f"rubble{i}", 34, 14, 6, shadow=False)
        for _ in range(26):
            x, y = s.rng.randint(0, 30), s.rng.randint(-2, 12)
            q = s.rng.randint(2, 6)
            col = s.rng.choice(["6e3f4a", "8a5560", "9a94a6", "564c66", "6e3f4a"])
            s.r(x, y, x + q, y + q // 2 + 1, OUT); s.r(x, y, x + q - 1, y + q // 2, col)
    s = pawn.wall("roller_switch", 12, 18)
    s.frame(0, -16, 11, -3, "8a94a4"); s.r(3, -13, 8, -10, "60c878"); s.r(3, -8, 8, -5, "d8483f")
    for n in range(0, 7):
        s = S(f"stash{n}", 48, 22, 14)
        s.box(0, 2, 48, 20, 8, "59617a", "363c50"); s.r(2, -4, 45, 11, "2c3244")
        for k in range(n * 3):
            x, y, z = 4 + (k % 6) * 7, -2 + (k // 6) * 5, 3
            c = "7fc07a" if k % 4 else "ffcf4a"
            s.box(x, y + 2, 7, 5, z, c, "3f7c50" if k % 4 else "c8862a", z=1)
        s.r(1, 13, 46, 13, "8a94a8")


def stripe(self, x, y):
    x, y = round(x * PX), round(y * PX)
    for k in range(0, 96, 12):
        self.r(x, y + k, x + 1, y + k + 6, "c8b868")


ground.Floor.stripe = stripe


def main():
    store.register_all(); pawn.register_all(); den.register_all(); street.register_all(); loose_items.register_all(); extras()
    REGISTRY["stash"] = REGISTRY["stash0"]
    ASSETS.mkdir(exist_ok=True)
    # ---- atlas: shelves by height
    items = sorted(((n, s) for n, s in REGISTRY.items() if n != "stash"), key=lambda t: -t[1].img.height)
    AW, x, y, row = 1024, 0, 0, 0
    place = {}
    for n, s in items:
        w, h = s.img.size
        if x + w + 1 > AW:
            x, y, row = 0, y + row + 1, 0
        place[n] = (x, y)
        x += w + 1
        row = max(row, h)
    AH = y + row + 1
    atlas, emi = Image.new("RGBA", (AW, AH), (0, 0, 0, 0)), Image.new("RGBA", (AW, AH), (0, 0, 0, 0))
    meta = {}
    for n, s in items:
        atlas.paste(s.img, place[n]); emi.paste(s.emi, place[n])
        meta[n] = [*place[n], *s.img.size, s.ox, s.oy, s.w, s.d, s.h]
    atlas.save(ASSETS / "atlas.png"); emi.save(ASSETS / "atlas_e.png")
    (ASSETS / "atlas.json").write_text(json.dumps(meta))
    # ---- maps
    preview = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    for make in maps.ALL:
        m = make()
        for o in m.d["objs"]:
            if o["k"] == "stash":
                o["k"] = "stash0"
        fl = ground.Floor(m.w, m.h, m.seed)
        for p in m.paint:
            if p[0] == "fill":
                fl.fill(*p[1:])
            else:
                getattr(fl, p[0])(*p[1], **p[2])
        ground.ambient_occlusion(fl, m.d["walls"])
        walls = ground.paint_walls(fl.img.size, m.d["walls"], m.seed)
        fl.img.save(ASSETS / f"{m.name}_ground.png"); fl.wet.save(ASSETS / f"{m.name}_wet.png"); walls.save(ASSETS / f"{m.name}_walls.png")
        (ASSETS / f"{m.name}.json").write_text(json.dumps(m.d))
        if True:
            im = fl.img.copy()
            draw = [(w["y"] + w["h"], "w", w) for w in m.d["walls"]] + [(o["y"] + REGISTRY[o["k"]].d / PX, "o", o) for o in m.d["objs"]]
            for _, kind, o in sorted(draw, key=lambda t: t[0]):
                if kind == "w":
                    x0, y0 = round(o["x"] * PX), round(o["y"] * PX) - o["r"]
                    box = (x0, y0, round((o["x"] + o["w"]) * PX), round((o["y"] + o["h"]) * PX))
                    im.alpha_composite(walls.crop(box), (max(0, box[0]), max(0, box[1])))
                else:
                    s = REGISTRY[o["k"]]
                    spr = s.img.transpose(Image.FLIP_LEFT_RIGHT) if o.get("flip") else s.img
                    at = (round(o["x"] * PX) - s.ox, round(o["y"] * PX) - s.oy - o.get("z", 0))
                    im.alpha_composite(spr, (max(0, at[0]), max(0, at[1])))
            top = round(3 * PX)
            im.crop((0, top, im.width, im.height)).resize((160, round(160 * (im.height - top) / im.width)), Image.LANCZOS).convert("RGB").save(ASSETS / f"{m.name}_thumb.png")
            if preview:
                im.resize((im.width * 2, im.height * 2), 0).save(preview / f"map_{m.name}.png")
    print("sprites", len(meta), "atlas", AW, AH)


if __name__ == "__main__":
    main()

"""Every sound and the music, synthesised. Run: python tools/sound/make.py -> assets/sfx/*.wav"""
from pathlib import Path
import wave

import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

R = 44100
OUTD = Path(__file__).resolve().parents[2] / "assets" / "sfx"
rng = np.random.default_rng(7)


def t(s): return np.arange(int(s * R)) / R
def noise(s): return rng.uniform(-1, 1, int(s * R))
def filt(x, kind, f, order=2):
    return sosfilt(butter(order, np.clip(np.atleast_1d(f) / (R / 2), 1e-4, .99) if kind == "band" else min(f / (R / 2), .99), kind, output="sos"), x)
def lp(x, f, o=2): return filt(x, "low", f, o)
def hp(x, f, o=2): return filt(x, "high", f, o)
def bp(x, a, b, o=2): return filt(x, "band", np.array([a, b]), o)
def dec(s, k, a=.001):
    x = t(s); return np.minimum(1, x / a) * np.exp(-x * k)
def sweep(s, f0, f1, k): return np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t(s) * k)) / R)
def mix(*xs):
    n = max(len(x) for x in xs); o = np.zeros(n)
    for x in xs: o[:len(x)] += x
    return o
def at(x, d): return np.concatenate([np.zeros(int(d * R)), x])
def sat(x, g=1.5): return np.tanh(x * g) / np.tanh(g)
def room(x, s=.35, k=14, wet=.25, f=3800):
    ir = lp(noise(s) * np.exp(-t(s) * k), f); ir[0] = 0; ir /= np.sqrt((ir ** 2).sum())
    w = fftconvolve(x, ir); o = np.zeros(len(w)); o[:len(x)] = x
    return o + w * wet
def save(name, x, peak=.9, fade=True):
    x = np.asarray(x, float)
    if fade:
        n = min(len(x), int(.012 * R)); x[-n:] *= np.linspace(1, 0, n)
    x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(str(OUTD / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype("<i2").tobytes())


def gun(body, bodyk, crack, crackk, f_lo, f_hi, tail=.5, tk=9, sub=1., metal=0., s=.6):
    x = sweep(s, body, body * .28, bodyk) * dec(s, bodyk * .55) * sub
    x = mix(x, bp(noise(s), f_lo, f_hi) * dec(s, crackk, .0004) * crack, hp(noise(.02), 5000) * dec(.02, 300, .0002) * .7)
    if metal: x = mix(x, at(sum(np.sin(2 * np.pi * f * t(.06)) for f in (2300, 3710, 5230)) * dec(.06, 70) * metal, .035))
    return room(sat(x, 2.6), tail, tk, .5)


def click(f, s=.04, k=110, n=.5): return mix(np.sin(2 * np.pi * f * t(s)) * dec(s, k), hp(noise(s), 2500) * dec(s, k * 1.6) * n)
def ring(fs, s, k, a=.001): return sum(np.sin(2 * np.pi * f * t(s) + i) * dec(s, k * (1 + i * .18), a) / (1 + i * .3) for i, f in enumerate(fs))


def effects():
    save("pistol", gun(210, 26, 1.3, 34, 500, 6500, .45, 11, 1., .12, .45))
    save("revolver", gun(140, 15, 1.7, 20, 250, 5200, .9, 5.5, 1.5, .0, .75), .98)
    save("smg", gun(250, 34, 1.2, 46, 800, 7500, .3, 15, .8, .22, .3), .78)
    save("shotgun", gun(95, 11, 2.0, 15, 140, 4200, 1.0, 5, 1.8, .0, .85), 1.)
    save("silent", mix(bp(noise(.16), 500, 2600) * dec(.16, 42, .002), sweep(.1, 190, 70, 40) * dec(.1, 45) * .6, at(click(2900, .05, 80, .4) * .5, .03)), .5)
    save("rifle", gun(170, 18, 1.7, 24, 400, 7000, 1.0, 5, 1.2, .0, .7), .95)
    pump = mix(bp(noise(.09), 900, 4200) * dec(.09, 36, .004), at(click(1400, .05, 70) * .9, .07), at(bp(noise(.09), 700, 3600) * dec(.09, 34, .004), .17), at(click(1050, .07, 55) * 1.2, .235))
    save("pump", room(pump, .15, 30, .2), .65)
    save("empty", click(2600, .04, 130), .4); save("magout", mix(click(900, .07, 60), at(bp(noise(.08), 900, 3000) * dec(.08, 40, .01), .03)), .5)
    save("magin", mix(bp(noise(.06), 700, 2600) * dec(.06, 50, .006), at(click(700, .09, 45) * 1.4, .06), at(click(1900, .05, 80), .16)), .6)
    save("shellin", mix(click(1200, .05, 80), at(click(800, .06, 60), .045)), .5)
    save("cock", mix(click(1700, .04, 90), at(click(1150, .07, 50) * 1.2, .09)), .55)
    for i, f in enumerate((4300, 5100)): save(f"casing{i}", mix(ring((f, f * 1.47), .16, 38), at(ring((f * 1.07, f * 1.5), .12, 46) * .5, .09), at(ring((f * 1.1,), .1, 60) * .25, .15)), .22)
    save("shell", mix(click(620, .07, 60, .3), at(click(700, .05, 80, .2) * .5, .1)), .3)
    for i in range(3): save(f"hit{i}", sat(mix(sweep(.2, 150 - i * 15, 45, 30) * dec(.2, 22), lp(noise(.12), 1500 + i * 400) * dec(.12, 45) * .9, at(bp(noise(.1), 400, 1600) * dec(.1, 40, .004) * .35, .02)), 2), .85)
    save("crunch", sat(mix(sweep(.25, 170, 42, 26) * dec(.25, 18), *[at(bp(noise(.03), 900, 4000) * dec(.03, 120), d) for d in (0, .018, .035, .06)]), 2.4), .95)
    save("swing", bp(noise(.2), 350, 1700) * np.sin(np.pi * t(.2) / .2) ** 3, .35); save("punch", sat(mix(sweep(.14, 190, 60, 40) * dec(.14, 30), lp(noise(.08), 2200) * dec(.08, 70)), 2), .7)
    for i in range(3):
        k = [at(ring((rng.uniform(2200, 7800), rng.uniform(3000, 9000)), .22, rng.uniform(20, 50)) * rng.uniform(.2, .7), rng.uniform(0, .3)) for _ in range(26)]
        save(f"glass{i}", room(mix(hp(noise(.3), 2500) * dec(.3, 22, .0005) * 1.6, click(1500, .05, 60) * 1.2, *k), .3, 14, .15), .75)
    save("crash", room(sat(mix(sweep(.7, 110, 32, 9) * dec(.7, 6) * 1.5, bp(noise(.8), 120, 2400) * dec(.8, 7), *[at(bp(noise(.06), 300, 2600) * dec(.06, 60), rng.uniform(0, .5)) * rng.uniform(.3, .8) for _ in range(20)]), 2.2), .6, 8, .3), 1.)
    save("boom", room(sat(mix(sweep(1.5, 95, 24, 6) * dec(1.5, 2.8) * 2, lp(noise(1.5), 1100) * dec(1.5, 4.2) * 1.8, hp(noise(.1), 1500) * dec(.1, 45)), 3), 1.4, 3.2, .5, 1400), 1.)
    save("thud", mix(sweep(.22, 120, 48, 24) * dec(.22, 18), lp(noise(.1), 700) * dec(.1, 50) * .6), .55); save("bodyfall", mix(sweep(.3, 95, 40, 16) * dec(.3, 14), at(lp(noise(.14), 500) * dec(.14, 30) * .8, .05), at(sweep(.15, 80, 40, 20) * dec(.15, 24) * .6, .11)), .6)
    save("door", mix(lp(noise(.2), 1500) * dec(.2, 22, .03) * .6, click(420, .08, 45, .2), at(sweep(.1, 160, 90, 20) * dec(.1, 30) * .5, .04)), .35); save("slam", sat(mix(sweep(.4, 130, 38, 18) * dec(.4, 12), lp(noise(.2), 1900) * dec(.2, 32), at(click(900, .06, 60) * .5, .01)), 2), .9)
    save("locked", mix(click(760, .05, 70), at(click(690, .05, 70), .07), at(click(740, .05, 70) * .7, .15)), .5); save("unlock", mix(click(1500, .04, 90), at(click(980, .08, 50) * 1.2, .08)), .5)
    save("pick", mix(*[at(click(rng.uniform(2600, 4200), .03, 150, .2) * rng.uniform(.3, .9), d) for d in (0, .05, .13, .17, .26)]), .25); save("buzz", lp(np.sign(np.sin(2 * np.pi * 118 * t(.5))) * .6 + np.sin(2 * np.pi * 236 * t(.5)) * .3, 1800) * np.minimum(1, t(.5) * 80), .4)
    save("power", mix(sweep(.9, 240, 28, 4) * dec(.9, 3.5), at(click(300, .12, 30) * 2, 0), lp(np.sign(np.sin(2 * np.pi * 60 * t(.4))), 600) * dec(.4, 8) * .4), .8)
    for i, f in enumerate((1320, 1580, 1870)): save(f"cash{i}", mix(ring((f, f * 1.5, f * 2.01), .22, 18), at(ring((f * 1.335, f * 2), .3, 14), .055)), .3)
    save("till", mix(click(800, .06, 60), at(ring((2093, 2637, 4186), .7, 7) * .8, .06), at(lp(noise(.12), 2500) * dec(.12, 30, .02) * .5, .1)), .5); save("bag", lp(hp(noise(.18), 500), 2600) * np.sin(np.pi * t(.18) / .18) ** 2, .25)
    for i in range(4): save(f"step{i}", mix(lp(noise(.07), 900 + i * 180) * dec(.07, 60, .002), sweep(.06, 120 + i * 8, 70, 40) * dec(.06, 60) * .5), .3)
    for i in range(2): save(f"wetstep{i}", mix(bp(noise(.1), 700, 3600) * dec(.1, 45, .006), lp(noise(.06), 700) * dec(.06, 60) * .7), .25)
    save("dive", mix(bp(noise(.3), 250, 1300) * np.sin(np.pi * t(.3) / .3) ** 2, at(sweep(.15, 110, 55, 25) * dec(.15, 22), .24)), .45); save("roll", lp(noise(.25), 800) * np.sin(np.pi * t(.25) / .25) ** 2, .3)
    save("alarm", np.sign(np.sin(2 * np.pi * np.where((t(.5) % .25) < .125, 1180, 930) * t(.5))) * .25 + .4 * np.sin(2 * np.pi * np.where((t(.5) % .25) < .125, 1180, 930) * t(.5)), .4)
    bell = sum(at(ring((2240, 3330, 4470), .12, 20), k * .0625) for k in range(1)) if False else mix(*[at(ring((2240, 3330, 4470), .12, 22), k * .0625) for k in range(8)]); save("firebell", bell[:int(.5 * R)], .45)
    save("phone", mix(*[at(ring((1900, 2380), .07, 18), k * .05) for k in range(14)]), .3); save("beep", np.sin(2 * np.pi * 1760 * t(.07)) * np.minimum(1, t(.07) * 400), .25); save("beephi", np.sin(2 * np.pi * 2349 * t(.12)) * dec(.12, 14), .3)
    save("ui", click(1650, .035, 120, .15), .25); save("uiok", mix(click(1250, .05, 60, .1), at(click(1875, .09, 40, .05), .05)), .35); save("uino", mix(click(330, .09, 30, .1), at(click(262, .12, 26, .1), .08)), .4); save("wheel", click(2300, .02, 200, .1), .16)
    save("smoke", bp(noise(1.6), 900, 6500) * dec(1.6, 2.2, .04), .5); save("pin", ring((5200, 6900), .14, 40), .25); save("spray", hp(noise(.9), 1800) * dec(.9, 3.5, .01), .55); save("drill", sat(lp(np.sign(np.sin(2 * np.pi * 93 * t(.5))) + noise(.5) * .5, 2400), 1.2), .3)
    save("micro", mix(np.sin(2 * np.pi * 120 * t(1.0)) * .6, lp(noise(1.0), 500) * .3), .2); save("ding", ring((2637, 5274, 7900), 1.0, 5), .4); save("spark", hp(noise(.25), 2500) * (rng.random(int(.25 * R)) > .7) * dec(.25, 12), .45)
    save("drum", mix(sweep(.3, 180, 60, 22) * dec(.3, 12), at(hp(noise(.7), 4500) * dec(.7, 6) * .7, .05), at(sweep(.3, 120, 50, 20) * dec(.3, 12), .13), at(ring((420, 633, 871), .5, 9) * .4, .2)), .7); fb = sweep(1.8, 300, 1240, 3) * np.minimum(1, t(1.8) * 2) * dec(1.8, 1.1); save("feedback", sat(fb + .4 * np.sin(2 * np.pi * 2480 * t(1.8)) * np.minimum(1, t(1.8)) * dec(1.8, 1.2), 2.5), .5)
    save("twang", mix(*[at(ring((f, f * 2, f * 3.01, f * 4.02), 1.1, 4), i * .012) for i, f in enumerate((82, 123, 165, 208, 247))]), .5); save("bark", mix(bp(np.sign(np.sin(2 * np.pi * 140 * t(.16) * (1 + .5 * np.exp(-t(.16) * 20)))), 350, 1500) * dec(.16, 14, .01)), .3)
    for nm, f0, d, seed in (("gasp", 520, .22, 1), ("scream", 900, .6, 2), ("grunt", 150, .18, 3), ("shout", 240, .3, 4)):
        x = t(d); f = f0 * (1 + .12 * np.sin(2 * np.pi * 6 * x) - .25 * x / d); ph = 2 * np.pi * np.cumsum(f) / R; src = sum(np.sin(ph * k) / k for k in range(1, 12)) + noise(d) * .25
        save(nm, (bp(src, 500, 1100) + bp(src, 1300, 2600) * .7) * np.sin(np.pi * np.minimum(1, x / d * 1.0)) ** .6, .33)
    save("engine", sat(sum(np.sin(2 * np.pi * 55 * k * t(1.0)) / k ** 1.1 for k in range(1, 9)), 1.6) * (1 + .15 * np.sin(2 * np.pi * 27 * t(1.0))), .4, False); save("start", mix(*[at(bp(noise(.09), 150, 900) * dec(.09, 25, .01), k * .11) for k in range(4)], at(sat(sum(np.sin(2 * np.pi * np.cumsum(50 + 60 * np.exp(-t(.9) * 3)) / R * k) / k for k in range(1, 8)), 2) * dec(.9, 2.6, .05), .45)), .7); save("skid", bp(noise(.7), 900, 1500, 3) * dec(.7, 3.5, .05) + .3 * np.sin(2 * np.pi * 1130 * t(.7)) * dec(.7, 4, .05), .5)
    s = t(2.0); f = 700 + 260 * np.sin(2 * np.pi * s / 2.0); save("siren", lp(np.tanh(2 * np.sin(2 * np.pi * np.cumsum(f) / R)), 2600), .4, False)
    n = noise(4.4); rain = lp(hp(n, 400), 5200) * .5
    for _ in range(420): k = rng.integers(0, int(4.2 * R)); d = ring((rng.uniform(1800, 5200),), .012, 260) * rng.uniform(.1, .5); rain[k:k + len(d)] += d
    L = int(4 * R); c = int(.4 * R); loop = rain[:L].copy(); w = np.linspace(0, 1, c); loop[:c] = loop[:c] * np.sqrt(w) + rain[L:L + c] * np.sqrt(1 - w); save("rain", loop, .35, False)
    save("hum", lp(sum(np.sin(2 * np.pi * 60 * k * t(1.0)) / k for k in (1, 2, 3, 5)), 400), .2, False)
    save("win", mix(*[at(ring((f, f * 2, f * 3), .9, 4) * .6, i * .09) for i, f in enumerate((392, 494, 587, 784, 988))]), .45); save("lose", mix(*[at(ring((f, f * 1.5), 1.0, 3.5, .02), i * .2) for i, f in enumerate((294, 277, 220, 147))]), .45); save("stinger", sat(mix(sweep(1.1, 70, 38, 4) * dec(1.1, 3), *[ring((f,), 1.1, 2.5, .01) * .35 for f in (147, 155.6, 220, 311)]), 1.8), .7)


def second_pass():
    """After the first co-op night: rain that doesn't boil, an alarm you can stand next to, and a sound for every tool."""
    global rng
    rng = np.random.default_rng(21)
    # rain is soft broadband hiss with slow breathing. No single drops: indoors they sounded like a boiling pan.
    n = noise(6.5); body = lp(hp(n, 260, 1), 2600, 1) + .35 * lp(hp(noise(6.5), 900, 1), 6000, 1)
    L = int(6 * R); c = int(.5 * R); loop = body[:L].copy(); w = np.linspace(0, 1, c); loop[:c] = loop[:c] * np.sqrt(w) + body[L:L + c] * np.sqrt(1 - w)
    save("rain", loop * (1 + .12 * np.sin(2 * np.pi * t(6.0) / 3.0)), .3, False)
    # shop alarm: two round tones that meet at zero, so nothing clicks or buzzes
    out = []
    for f in (760, 620) * 3:
        x = t(.4); k = round(f * .4) / .4
        out.append((np.sin(2 * np.pi * k * x) + .18 * np.sin(4 * np.pi * k * x)) * np.minimum(1, np.minimum(x, .4 - x) * 60))
    save("alarm", lp(np.concatenate(out), 2200), .3, False)
    b = np.zeros(int(1.5 * R))
    for k in range(18): put(b, ring((1480, 2210, 2960), .3, 15) * .5, k / 18, 1.5)
    save("firebell", lp(b, 4200), .3, False)
    # tools
    x = t(.5); save("drill", lp(sat(np.sin(2 * np.pi * 96 * x) + .5 * np.sin(2 * np.pi * 192 * x + 1) + .35 * lp(noise(.5), 1800), 1.4), 2200) * (1 + .18 * np.sin(2 * np.pi * 24 * x)), .3)
    save("grind", (bp(noise(.5), 1600, 5200) * .8 + .25 * np.sin(2 * np.pi * 410 * x + 2 * np.sin(2 * np.pi * 34 * x))) * np.minimum(1, np.minimum(x, .5 - x) * 40), .28)
    save("scrape", bp(noise(.22), 2600, 6000) * np.sin(np.pi * t(.22) / .22) ** 2, .2)
    save("tick", click(2100, .025, 190, .25), .22)
    save("set", mix(click(1350, .05, 70, .3), at(ring((1760, 2640), .18, 22) * .5, .03)), .4)
    save("jam", mix(click(240, .12, 30, .6), at(click(190, .14, 26, .6), .07), bp(noise(.2), 500, 1800) * dec(.2, 18) * .5), .5)
    save("zap", hp(noise(.12), 2200) * (rng.random(int(.12 * R)) > .6) * dec(.12, 16), .35)
    save("flash", room(sat(mix(sweep(.5, 260, 60, 22) * dec(.5, 10), hp(noise(.3), 900) * dec(.3, 22, .0004) * 1.6, at(np.sin(2 * np.pi * 3100 * t(1.1)) * dec(1.1, 3.2, .01) * .12, .05)), 2.4), .6, 8, .25), .9)
    for i, f0 in enumerate((210, 260)):
        y = np.zeros(int(.5 * R))
        for d in (0, .21): k = bp(noise(.14), 350, 1900) * dec(.14, 22, .006) + .5 * np.sin(2 * np.pi * np.cumsum(f0 * (1 - .4 * t(.14) / .14)) / R) * dec(.14, 26, .006); q = int(d * R); y[q:q + len(k)] += k
        save(f"cough{i}", lp(y, 2600), .35)
    save("ping", mix(ring((1320, 2640), .25, 16), at(ring((1760, 3520), .3, 14), .07)), .3)
    save("jamon", mix(*[at(np.sin(2 * np.pi * f * t(.09)) * dec(.09, 25, .004), i * .06) for i, f in enumerate((520, 700, 940, 700, 1180))]), .3)


# ---- music. 104 bpm, 8 bars, two stems that stay in step so a job can turn loud mid-phrase.
NOTE = {n: 440 * 2 ** ((i - 9) / 12) for i, n in enumerate("C C# D D# E F F# G G# A A# B".split())}
def hz(n, o): return NOTE[n] * 2 ** (o - 4)
def saw(f, s, det=.004): return sum(2 * ((t(s) * f * (1 + d) + p) % 1) - 1 for d, p in ((-det, 0), (0, .33), (det, .71))) / 3
def put(buf, x, beat, spb, g=1.):
    i = int(beat * spb * R) % len(buf); n = len(x); k = np.arange(i, i + n) % len(buf); np.add.at(buf, k, x * g)
def kick(): return sat(sweep(.32, 170, 43, 32) * dec(.32, 11), 2)
def snare(): return mix(bp(noise(.22), 900, 7000) * dec(.22, 20), sweep(.12, 250, 160, 30) * dec(.12, 28) * .7)
def hat(k=70): return hp(noise(.12), 7500) * dec(.12, k)
def env_lp(x, f0, f1, k):
    a, b = lp(x, f0, 2), lp(x, f1, 2); e = np.exp(-t(len(x) / R + .01)[:len(x)] * k); return a * e + b * (1 - e)


def track(name, bpm, roots, calm_fn, loud_fn=None, bars=8):
    spb = 60 / bpm; n = int(bars * 4 * spb * R)
    out = []
    for fn, tag in ((calm_fn, ""), (loud_fn, "_loud")):
        if fn is None: continue
        b = np.zeros(n); fn(b, spb, roots, bars); out.append((name + tag, b))
    for nm, b in out:
        w = fftconvolve(np.concatenate([b, b]), lp(noise(.9) * np.exp(-t(.9) * 5), 3500) * .012)[n:2 * n]
        save("music_" + nm, sat((b + w) / np.abs(b).max(), 1.3), .8, False)


def job_calm(b, spb, roots, bars):
    for bar in range(bars):
        r, o = roots[bar % len(roots)]
        for i, st in enumerate((0, .75, 1.5, 2.5, 3.25)):
            put(b, env_lp(saw(hz(r, 1 + o), spb * .6), 900, 160, 9) * dec(spb * .6, 5, .004), bar * 4 + st, spb, .55)
        for i in range(16): put(b, hat(110 if i % 4 else 60), bar * 4 + i * .25, spb, (.05, .02, .04, .025)[i % 4])
        put(b, kick(), bar * 4, spb, .45); put(b, kick(), bar * 4 + 2.5, spb, .3); put(b, bp(noise(.05), 1500, 4000) * dec(.05, 80), bar * 4 + 1, spb, .22); put(b, bp(noise(.05), 1500, 4000) * dec(.05, 80), bar * 4 + 3, spb, .22)
        for k, semi in enumerate((0, 3, 7, 10)): put(b, lp(saw(hz(r, 3 + o) * 2 ** (semi / 12), spb * 4), 650) * np.sin(np.pi * np.minimum(1, t(spb * 4) / (spb * 4))) , bar * 4, spb, .07)
        for st, semi in ((1.5, 12), (1.75, 15), (3.5, 10)) if bar % 2 else ((.5, 7), (2.75, 12)): put(b, ring((hz(r, 4 + o) * 2 ** (semi / 12),), .5, 7), bar * 4 + st, spb, .09); put(b, ring((hz(r, 4 + o) * 2 ** (semi / 12),), .5, 7), bar * 4 + st + .75, spb, .04)


def job_loud(b, spb, roots, bars):
    for bar in range(bars):
        r, o = roots[bar % len(roots)]
        for i in range(16):
            oct = 1 if i % 4 == 2 or i % 16 == 11 else 0; put(b, sat(env_lp(saw(hz(r, 1 + o + oct), spb * .24), 2600, 300, 18) * dec(spb * .24, 7, .002), 2.2), bar * 4 + i * .25, spb, .5)
            put(b, hat(90), bar * 4 + i * .25, spb, .08 if i % 2 else .05)
        for q in range(4): put(b, kick(), bar * 4 + q, spb, .9); put(b, hat(22), bar * 4 + q + .5, spb, .16)
        for q in (1, 3): put(b, snare(), bar * 4 + q, spb, .6)
        if bar % 4 == 3:
            for q in (3.25, 3.5, 3.75): put(b, snare(), bar * 4 + q, spb, .4)
        arp = (0, 7, 12, 15, 12, 7, 10, 7, 0, 7, 12, 17, 15, 12, 10, 7)
        for i, semi in enumerate(arp): put(b, env_lp(saw(hz(r, 3 + o) * 2 ** (semi / 12), spb * .3, .009), 5200, 900, 14) * dec(spb * .3, 8, .003), bar * 4 + i * .25, spb, .2)
        if bar >= bars // 2:
            for st, semi, ln in ((0, 12, 1.4), (1.5, 15, .9), (2.5, 14, .4), (3, 10, .9)): put(b, lp(np.sign(np.sin(2 * np.pi * hz(r, 4 + o) * 2 ** (semi / 12) * t(spb * ln) + .25 * np.sin(2 * np.pi * 5.5 * t(spb * ln)))), 2800) * np.minimum(1, t(spb * ln) * 90) * np.exp(-t(spb * ln) * 1.6), bar * 4 + st, spb, .13)


def den_calm(b, spb, roots, bars):
    for bar in range(bars):
        r, o = roots[bar % len(roots)]
        for st in (0, 1.5, 2.25) if bar % 2 == 0 else (0, 1.5, 3.25): put(b, lp(saw(hz(r, 2 + o), spb * .9), 420) * dec(spb * .9, 4, .006), bar * 4 + st, spb, .5)
        for st in (0, 2.33): put(b, kick(), bar * 4 + st, spb, .6)
        for st in (1, 3): put(b, lp(snare(), 4200), bar * 4 + st, spb, .33)
        for i in range(8): put(b, hat(80), bar * 4 + i * .5 + (.08 if i % 2 else 0), spb, .06)
        for st, inv in ((.5, 0), (2.5, 1)):
            for semi in (0, 3, 7, 10, 14): put(b, sum(np.sin(2 * np.pi * hz(r, 3 + o + (inv if semi < 5 else 0)) * 2 ** (semi / 12) * t(1.4) * k) / k ** 2.2 for k in (1, 2, 3)) * dec(1.4, 2.6, .006) * (1 + .25 * np.sin(2 * np.pi * 5 * t(1.4))), bar * 4 + st, spb, .085)
        for st, semi in ((2, 19), (2.5, 17), (3.5, 14)) if bar % 4 == 1 else ((0, 15), (1.5, 12), (2, 14)) if bar % 4 == 3 else (): put(b, lp(np.sign(np.sin(2 * np.pi * hz(r, 3 + o) * 2 ** (semi / 12) * t(.55))), 1500) * dec(.55, 5, .01), bar * 4 + st, spb, .09)


if __name__ == "__main__":
    OUTD.mkdir(parents=True, exist_ok=True)
    effects()
    second_pass()
    track("job", 108, [("E", 1), ("E", 1), ("G", 1), ("D", 1), ("E", 1), ("E", 1), ("C", 1), ("B", 0)], job_calm, job_loud)
    track("job2", 116, [("A", 0), ("A", 0), ("F", 0), ("G", 0), ("A", 0), ("A", 0), ("D", 1), ("E", 1)], job_calm, job_loud)
    track("den", 84, [("D", 1), ("A#", 0), ("G", 0), ("A", 0)], den_calm)
    fs = sorted(OUTD.glob("*.wav")); print(len(fs), "files", sum(f.stat().st_size for f in fs) // 1024, "KB")

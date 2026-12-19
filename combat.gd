extends RefCounted
# Guns, swings, throws, explosions and everything a hit does to glass, doors, walls and shelves.
# The shooter sees their own flash and tracer at once; the host decides what was actually hit.
const D = preload("res://defs.gd")
const UP := Vector2(0, -.42)      # guns are held this far up the screen from the feet

var g
var bullets: Array = []           # enemy rounds, dodgeable
var throws: Array = []
var charges: Array = []
var booms: Array = []             # queued explosions, so propane chains
var racket := 0.                  # how much the street has had to listen to
var racket_warn := false
var dry := {}

func _init(game) -> void:
	g = game

func reset() -> void:
	bullets.clear()
	throws.clear()
	charges.clear()
	booms.clear()
	racket = 0.
	racket_warn = false

# ---------------------------------------------------------------- holding things
func has(p: Dictionary, w: String) -> bool:
	if w == "hands":
		return true
	if D.WEAPONS[w].get("gadget", false):
		return int(p.gad.get(w, 0)) > 0
	return w in p.own

func equip(p: Dictionary, w: String) -> void:
	if w == p.w or p.heavy != "":
		return
	if not has(p, w):
		g.snd("uino", p.pos, .5, true)
		return
	if p.w != "hands":
		p.last_w = p.w
	p.w = w
	p.cd = maxf(p.cd, .12)
	p.reload = 0.
	p.pump = 0.
	p.use_t = 0.
	p.raise = .25 if w != "hands" else 0.
	g.snd("cock" if D.WEAPONS[w].has("mag") else "bag", p.pos, .45, true)

func armed(p: Dictionary) -> bool:
	return p.w != "hands" and p.w != "coin" and p.heavy == ""

# ---------------------------------------------------------------- the local player's trigger
func drive(p: Dictionary, inp: Dictionary, dt: float) -> void:
	var d: Dictionary = D.WEAPONS[p.w]
	p.bloom = maxf(0., p.bloom - dt * (9. + p.bloom * 2.4))
	if p.pump > 0.:
		p.pump -= dt
		if p.pump <= 0.:
			g.snd("pump", p.pos, .75, true)
			g.view_call("fx", ["shell", p.pos + UP, -p.aim.orthogonal(), 1, null])
			p.recoil = 3.
	if p.reload > 0.:
		p.reload -= dt
		if p.reload <= 0.:
			finish_reload(p, d)
	if p.dive > 0. or not p.vault.is_empty():
		return
	if p.heavy != "":
		if inp.get("fire_p", false):
			hurl_heavy(p)
		return
	if inp.get("throw", false) and not d.get("gadget", false):
		throw_held(p, inp.aim)
		return
	if inp.get("reload", false):
		start_reload(p)
	p.buffer = .16 if inp.get("fire_p", false) or (d.get("gadget", false) and inp.get("throw", false)) else maxf(0., p.get("buffer", 0.) - dt)
	if p.use_t > 0. or p.drag >= 0:
		return
	var want: bool = p.buffer > 0. or (d.get("auto", false) and inp.get("fire", false))
	if not want or p.cd > 0.:
		return
	p.buffer = 0.
	if d.get("gadget", false):
		if g.scene == "den" and p.w in ["c4", "flash", "jam"]:
			g.toast("NOT IN HERE.", "ffb08a")
			return
		p.cd = .35
		p.gad[p.w] -= 1
		p.swing = .2
		var kind: String = p.w
		send_throw(p, kind, inp.aim, {"c4": 1.6, "jam": 1.6, "coin": 9.}.get(kind, 8.))
		if p.gad[kind] <= 0:
			equip(p, p.last_w if has(p, p.last_w) else "hands")
	elif d.get("melee", false):
		swing(p)
	else:
		if p.ammo[p.w][0] <= 0:
			if p.reload <= 0.:
				g.snd("empty", p.pos, .7, true)
				start_reload(p)
			p.cd = .18
			return
		if p.reload > 0. and not d.get("shells", false):
			return
		p.reload = 0.
		fire(p, d, inp.aim)

func start_reload(p: Dictionary) -> void:
	var d: Dictionary = D.WEAPONS[p.w]
	if not d.has("mag") or p.reload > 0. or p.ammo[p.w][0] >= d.mag:
		return
	if p.ammo[p.w][1] <= 0:
		g.toast("NO ROUNDS LEFT. THROW IT (G) OR TAKE SOMEBODY ELSE'S.", "ffb08a")
		return
	p.reload = d.reload
	p.reload_w = p.w
	if not d.get("shells", false):
		g.snd("magout", p.pos, .7, true)

func finish_reload(p: Dictionary, d: Dictionary) -> void:
	p.reload = 0.
	if p.reload_w != p.w or not d.has("mag"):
		return
	var a: Array = p.ammo[p.w]
	var n := 1 if d.get("shells", false) else mini(d.mag - a[0], a[1])
	a[0] += n
	if g.scene != "den":
		a[1] -= n
	g.snd("shellin" if d.get("shells", false) else "magin", p.pos, .75, true)
	if d.get("shells", false) and a[0] < d.mag and a[1] > 0:
		p.reload = d.reload

func spread_of(p: Dictionary, d: Dictionary) -> float:
	var s: float = d.spread + p.bloom
	if p.ads:
		s *= .55
	elif p.speed_now > 4.:
		s *= 1.5
	return s * (.8 if p.crouch else 1.)

func muzzle(p: Dictionary) -> Vector2:
	return p.pos + p.aim * .6

func fire(p: Dictionary, d: Dictionary, tgt: Vector2) -> void:
	p.ammo[p.w][0] -= 1
	var ang: float = p.aim.angle() + deg_to_rad(spread_of(p, d)) * g.rng.randf_range(-1., 1.) * (.35 if d.pellets > 1 else 1.)
	var sd: int = g.rng.randi() & 0xffff
	p.cd = d.cd
	p.bloom = minf(p.bloom + d.bloom, d.bloom_max)
	p.raise = .55
	p.recoil = d.recoil
	g.kick -= p.aim * d.kick
	g.shake = maxf(g.shake, d.shake)
	g.pad.rumble(d.kick * .05, d.kick * .075, .07 + d.kick * .008)
	p.vel -= p.aim * d.kick * .12
	if d.has("pump"):
		p.pump = d.pump
	elif p.w != "revolver":
		g.view_call("fx", ["casing", p.pos + UP + p.aim * .3, p.aim.orthogonal(), 1, null])
	if g.scene == "job":
		p.crime = 1.2
	if g.net.is_client():
		g.view_call("fx", ["muzzle", muzzle(p), Vector2.from_angle(ang), 1, d.flash])
		g.snd(d.snd, p.pos, 1., true)
		g.net.act("fire", [p.w, p.pos, ang, sd, tgt])
		return
	shoot(p, d, p.pos, ang, sd, tgt)

func remote_fire(p: Dictionary, a: Array) -> void:
	if D.WEAPONS.has(a[0]) and D.WEAPONS[a[0]].has("mag") and p.net_pos.distance_to(a[1]) < 3.:
		shoot(p, D.WEAPONS[a[0]], a[1], a[2], a[3], a[4])

# Host only. The ray runs along the floor; people are tall, so aiming at a head or a shoe both count.
func shoot(p: Dictionary, d: Dictionary, from: Vector2, ang: float, sd: int, tgt: Vector2) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	g.fx("muzzle", from + Vector2.from_angle(ang) * .6, Vector2.from_angle(ang), 1, d.flash)
	g.sound(d.snd, from, 1. if d.snd != "silent" else .6)
	if g.scene == "job":
		g.tally.shots += 1
		p.crime = 1.2
	g.noise(from, d.noise, "shot" if d.noise > 12. else "thud", p.slot)
	if d.noise > 12.:
		disturb(d.noise * .04)
	var big := false
	for k in d.pellets:
		var a: float = ang
		if d.pellets > 1:
			a += deg_to_rad(d.spread) * ((float(k) / (d.pellets - 1)) * 2. - 1.) + deg_to_rad(r.randf_range(-1.2, 1.2))
		big = bullet(p, d, from, Vector2.from_angle(a), tgt, r, k) or big
	if big and p.slot == g.me:
		g.stop(.032 if d.kick < 10. else .05)

# Everything on the line, nearest first. Returns true if it found a person.
func bullet(p: Dictionary, d: Dictionary, from: Vector2, dir: Vector2, tgt: Vector2, r: RandomNumberGenerator, k: int) -> bool:
	var w = g.world
	var reach: float = w.ray(from, dir, d.range)
	var hits := []
	for i in w.windows.size():
		if not w.windows[i].broken:
			var t := cross(w.windows[i].rect.grow(-.1), from, dir, reach)
			if t >= 0.:
				hits.append([t, "win", i])
	for i in w.doors.size():
		var dr: Dictionary = w.doors[i]
		if dr.mat == "glass" and w.shut(dr):
			var t := cross(w.gate(dr), from, dir, reach)
			if t >= 0.:
				hits.append([t, "door", i])
	for n in g.npcs.list:
		if n.state in ["gone", "dead"] or (n.state in ["out", "tied"] and n.pos.distance_to(tgt) > .9):
			continue
		var t := body_hit(n.pos, from, dir, reach)
		if t >= 0.:
			hits.append([t, "npc", n])
	for i in w.objs.size():
		var o: Dictionary = w.objs[i]
		if o.gone or not o.def.has("hp") or o.st == "x":
			continue
		var c: Vector2 = w.ocentre(o)
		if absf(c.x - from.x) > d.range + 2. or absf(c.y - from.y) > d.range + 2.:
			continue
		var aimed: bool = Rect2(o.pos.x, o.pos.y - (o.h + o.z) / 24., o.w, o.d + o.h / 24.).grow(.06).has_point(tgt)
		var rc := Rect2(o.pos, Vector2(o.w, maxf(o.d, .1)))
		var t := cross(rc, from, dir, reach + .4)
		if aimed and k % 3 == 0 and from.distance_to(c) < d.range and (w.ray(from, from.direction_to(c), 30.) > from.distance_to(c) - 1.5 if o.wall else w.los(from, c + from.direction_to(c) * -(maxf(o.w, o.d) * .5 + .15), false, true)):
			# a camera or a sign hangs above whatever is standing under it, so aiming at it clears the shelf below
			hits.append([maxf(.1, (t if t >= 0. else from.distance_to(c)) - (1.3 if o.wall else 0.)), "obj", i])
		elif t >= 0. and o.tall:
			hits.append([t, "obj", i])
		elif t >= 0. and not o.wall and t > 1. and r.randf() < (.4 if o.h >= 12 else .2):
			hits.append([t, "graze", i])
	hits.sort_custom(func(a, b): return a[0] < b[0])
	var left: int = d.get("pierce", 1)
	var end := reach
	var flesh := false
	for h in hits:
		var at: Vector2 = from + dir * h[0]
		match h[1]:
			"win":
				window_hit(h[2], d.dmg * 1.2, at)
				if not w.windows[h[2]].broken and d.dmg < 2.:
					end = h[0]
					left = 0
			"door":
				door_hit(h[2], d.dmg * 1.2, at, dir)
			"graze":
				obj_hit(h[2], .5, at, dir, p)
			"obj":
				obj_hit(h[2], d.dmg * (1. if d.pellets == 1 else .6), at, dir, p)
				left -= 2
				end = h[0]
			"npc":
				var dmg: float = d.dmg
				if d.has("fall"):
					dmg *= clampf(1.25 - h[0] / d.fall * .55, .25, 1.)
				if d.get("head", 0.) > 0. and not g.npcs.awake_to(h[2]):
					dmg *= 4.
				var push: float = d.push * (1. if not d.has("fall") else clampf(1.5 - h[0] / 6., .3, 1.4))
				g.npcs.hurt(h[2], dmg, dir, push, p, "bullet")
				flesh = true
				left -= 1
				end = h[0]
		if left <= 0:
			break
	if left > 0:
		end = reach
		if reach < d.range - .1:
			strike_wall(from + dir * reach, dir, d, p)
	g.fx("tracer", from + dir * .6, dir, 1, [end, p.slot])
	return flesh

func strike_wall(at: Vector2, dir: Vector2, d: Dictionary, _p: Dictionary) -> void:
	var w = g.world
	for i in w.doors.size():
		var dr: Dictionary = w.doors[i]
		if not dr.broken and dr.rect.grow(.2).has_point(at + dir * .12):
			door_hit(i, d.dmg * (1. if d.pellets == 1 else .55), at, dir)
			return
	g.fx("spark", at, -dir, 3)

static func cross(rc: Rect2, a: Vector2, dir: Vector2, max_d: float) -> float:
	var lo := 0.
	var hi := max_d
	for k in 2:
		if absf(dir[k]) < 1e-6:
			if a[k] < rc.position[k] or a[k] > rc.end[k]:
				return -1.
			continue
		var t0: float = (rc.position[k] - a[k]) / dir[k]
		var t1: float = (rc.end[k] - a[k]) / dir[k]
		lo = maxf(lo, minf(t0, t1))
		hi = minf(hi, maxf(t0, t1))
	return lo if lo <= hi else -1.

static func body_hit(pos: Vector2, from: Vector2, dir: Vector2, max_d: float, r := .31) -> float:
	var pts := Geometry2D.get_closest_points_between_segments(from, from + dir * max_d, pos + Vector2(0, -.48), pos + Vector2(0, .22))
	return from.distance_to(pts[0]) if pts[0].distance_to(pts[1]) < r else -1.

# ---------------------------------------------------------------- swinging
func swing(p: Dictionary) -> void:
	var d: Dictionary = D.WEAPONS[p.w]
	p.cd = d.cd
	p.swing = .22
	p.swing_side = -int(p.get("swing_side", 1))
	p.vel += p.aim * 1.6
	g.snd("swing", p.pos, .8, true)
	if g.net.is_client():
		g.net.act("swing", [p.w, p.pos, p.aim.angle()])
	else:
		do_swing(p, p.w, p.pos, p.aim)

func remote_swing(p: Dictionary, a: Array) -> void:
	if D.WEAPONS.has(a[0]) and D.WEAPONS[a[0]].get("melee", false) and p.net_pos.distance_to(a[1]) < 3.:
		p.swing = .22
		do_swing(p, a[0], a[1], Vector2.from_angle(a[2]))

func do_swing(p: Dictionary, w: String, from: Vector2, aim: Vector2) -> void:
	var d: Dictionary = D.WEAPONS[w]
	var best = null
	var bd := INF
	for n in g.npcs.list:
		if not g.npcs.upright(n):
			continue
		var to: Vector2 = n.pos - from
		if to.length() > d.reach + .42 or absf(aim.angle_to(to)) > d.arc or not g.world.los(from, n.pos, false, true):
			continue
		if to.length() < bd:
			bd = to.length()
			best = n
	if best != null:
		g.npcs.hurt(best, d.dmg, aim, d.push, p, "shove" if w == "hands" else "bat")
		g.noise(from, d.noise, "thud", p.slot)
		if p.slot == g.me:
			g.kick += aim * d.kick
			g.shake = maxf(g.shake, .24 if w != "hands" else .14)
			g.stop(.045 if w != "hands" else .025)
		wear(p, w)
		return
	var at: Vector2 = from + aim * d.reach * .8
	for i in g.world.windows.size():
		var wi: Dictionary = g.world.windows[i]
		if not wi.broken and cross(wi.rect, from, aim, d.reach + .3) >= 0.:
			window_hit(i, d.dmg * 1.5, at)
			return
	for i in g.world.doors.size():
		var dr: Dictionary = g.world.doors[i]
		if not dr.broken and g.world.shut(dr) and cross(g.world.gate(dr), from, aim, d.reach + .3) >= 0.:
			door_hit(i, .8 if w != "hands" else .25, at, aim)
			if not dr.locked and not dr.slide:
				dr.av += (1. if Vector2.from_angle(dr.base).cross(aim) > 0. else -1.) * 9.
				dr.by = -1 - p.slot
			return
	var bi := -1
	bd = INF
	for i in g.world.objs.size():
		var o: Dictionary = g.world.objs[i]
		if o.gone or o.st == "x" or o.car:
			continue
		var q: Vector2 = from.clamp(o.pos, o.pos + Vector2(o.w, o.d))
		var to: Vector2 = q - from
		if to.length() > d.reach + .25 or (to.length() > .05 and absf(aim.angle_to(to)) > .9):
			continue
		var score: float = to.length() - o.z * .02
		if score < bd:
			bd = score
			bi = i
	if bi >= 0:
		if w == "hands" and not (g.world.objs[bi].base in ["punchbag", "target"]):
			return
		obj_hit(bi, 1., at, aim, p)
		if p.slot == g.me:
			g.kick += aim * 2.5
			g.shake = maxf(g.shake, .14)
		wear(p, w)

func wear(p: Dictionary, w: String) -> void:
	if w != "guitar":
		return
	g.sound("twang", p.pos, 1.)
	g.noise(p.pos, 11., "thud", p.slot)
	if p.slot == g.me:
		p.gunuses -= 1
		if p.gunuses <= 0:
			p.own.erase("guitar")
			p.w = "hands"
			g.view_call("fx", ["wood", p.pos + p.aim * .6, p.aim, 14, null])

# ---------------------------------------------------------------- glass and doors
func break_windows(pos: Vector2, d: Vector2, body := false) -> void:
	var w = g.world
	for i in w.windows.size():
		if not w.windows[i].broken and cross(w.windows[i].rect.grow(.12), pos, d.normalized(), d.length()) >= 0.:
			if g.net.is_client():
				g.net.act("win", [i, pos])
				w.windows[i].broken = true
				w.refresh()
			else:
				window_hit(i, 1.5, pos, body)
	for i in w.doors.size():
		var dr: Dictionary = w.doors[i]
		if body and not dr.broken and not dr.locked and not dr.slide and w.shut(dr) and cross(w.gate(dr).grow(.15), pos, d.normalized(), d.length()) >= 0.:
			dr.av = (1. if Vector2.from_angle(dr.base).cross(d) > 0. else -1.) * 11.
			dr.by = -1

func window_hit(i: int, dmg: float, pos: Vector2, body := false) -> void:
	var w: Dictionary = g.world.windows[i]
	if w.broken:
		return
	w.hp -= dmg
	var c: Vector2 = pos.clamp(w.rect.position, w.rect.end)
	if w.hp <= 0.:
		g.ev("win", [i])
		g.sound("glass%d" % g.rng.randi_range(0, 2), c, 1.)
		g.noise(c, 13., "glass", -1)
		disturb(.35)
		if body:
			g.way("window")
		if g.world.name == "pawn" and g.world.power and g.scene == "job":
			g.call_police("ALARMED GLASS BROKEN", -1., "loud")
	else:
		g.fx("crack", c, Vector2.ZERO, 5, i)
		g.sound("glass1", c, .4)

func door_hit(i: int, dmg: float, pos: Vector2, dir: Vector2) -> void:
	var d: Dictionary = g.world.doors[i]
	if d.broken or d.lock in ["vault", "roller", "never"]:
		g.fx("spark", pos, -dir, 4)
		return
	if d.mat == "steel":
		dmg *= .34
	d.hp -= dmg
	g.fx("spark" if d.mat == "steel" else ("glass" if d.mat == "glass" else "wood"), pos, -dir, 5)
	if d.mat == "glass":
		if d.hp <= 0.:
			g.set_door(i, false, true)
			g.sound("glass0", pos, 1.)
			g.noise(pos, 13., "glass", -1)
			if d.lock == "mag" and g.world.power:
				g.call_police("ALARMED DOOR FORCED", -1., "loud")
		return
	if d.locked and d.hp <= 0.:
		g.set_door(i, false)
		g.sound("slam", pos, .8)
		d.av = (1. if Vector2.from_angle(d.base).cross(dir) > 0. else -1.) * 8.

# ---------------------------------------------------------------- things
func contents(o: Dictionary) -> Array:
	var all: Dictionary = D.CONTENTS.get(g.world.name, {})
	for k in all:
		if String(o.base).begins_with(k):
			return all[k]
	return []

func spill(i: int, dir := Vector2.ZERO) -> void:
	var o: Dictionary = g.world.objs[i]
	if o.get("spilled", false):
		return
	o.spilled = true
	var c: Vector2 = g.world.ocentre(o) + Vector2(0, o.d * .5 + .1)
	for e in contents(o):
		for k in e[1]:
			g.add_item(e[0], c, e[2], Vector2(g.rng.randf_range(-2.2, 2.2), g.rng.randf_range(.8, 2.8)) + dir * .6)

func obj_hit(i: int, dmg: float, pos: Vector2, dir: Vector2, p: Dictionary) -> void:
	var o: Dictionary = g.world.objs[i]
	var def: Dictionary = o.def
	if o.gone or o.st == "x":
		return
	if g.scene == "den" and o.base != "target":
		g.sound("punch" if o.base == "punchbag" else "thud", pos, .6)
		g.fx("knock", g.world.ocentre(o), dir, i)
		return
	if not def.has("hp"):
		return
	o.hp -= dmg
	if def.has("burst"):
		g.fx(def.burst, pos, dir, 5)
	else:
		g.fx("spark", pos, -dir, 3)
	if o.hp > 0.:
		g.fx("knock", g.world.ocentre(o), dir, i)
		g.sound("thud", pos, .5)
		g.noise(pos, def.get("loud", 4.) * .5, "thud", p.get("slot", -1))
		return
	wreck(i, dir, p)

# Something gives way. Each of these is a small system rather than a prop.
func wreck(i: int, dir: Vector2, p: Dictionary) -> void:
	var o: Dictionary = g.world.objs[i]
	var def: Dictionary = o.def
	var b: String = o.base
	var c: Vector2 = g.world.ocentre(o)
	g.sound(("glass%d" % g.rng.randi_range(0, 2)) if def.get("snd", "") == "glass" else def.get("snd", "thud"), c, .95)
	g.noise(c, def.get("loud", 4.), "glass" if def.get("snd", "") == "glass" else "thud", p.get("slot", -1))
	if def.get("snd", "") == "glass":
		g.fx("glass", c, dir, 14)
	if def.has("burst"):
		g.fx(def.burst, c, dir, 16)
	var k: String = o.base + "_x" if g.world.meta.has(o.base + "_x") else o.k
	if b == "till":
		g.way("till_smash")
		k = "till_open"
		spill(i, dir)
	elif b.begins_with("case_") or b == "crown":
		spill(i, dir)
		g.way("smash")
		if g.world.power and g.scene == "job":
			g.call_police("ALARMED CASE SMASHED", -1., "loud")
	elif b in ["atm", "cigs", "oddshelf"]:
		spill(i, dir)
		if b == "atm":
			g.way("atm")
	elif b == "propane" or b == "bottle":
		booms.append([c, def.blast, .02 if b == "propane" else .0])
		set_gone(i, b == "bottle", k)
		return
	elif b == "extinguisher":
		g.ev("smoke", [c + Vector2(0, .5), 2.2, 16.])
	elif b == "breaker":
		cut_power()
		return
	elif b == "cctv" or b == "security":
		g.tally.tape = true
		g.way("tape")
	elif b == "microwave" and o.st == "cook":
		booms.append([c, 1.8, 0.])
	elif b in ["lamp", "walllamp", "floorlamp"]:
		for li in g.world.lights.size():
			if Vector2(g.world.lights[li].x, g.world.lights[li].y).distance_to(c) < 1.5:
				g.ev("lightoff", [li])
	set_gone(i, b in ["wet_sign", "rope", "bottle"], k)

func set_gone(i: int, gone: bool, k: String) -> void:
	var o: Dictionary = g.world.objs[i]
	g.ev("obj", [i, k, 0., gone, o.n, "x"])

func cut_power() -> void:
	if not g.world.power:
		return
	for i in g.world.objs.size():
		var o: Dictionary = g.world.objs[i]
		if o.base == "breaker":
			g.fx("spark", g.world.ocentre(o), Vector2(0, 1), 12)
			g.ev("obj", [i, "breaker_off", 0., false, 0, "x"])
	g.ev("power", [false])
	g.way("power")
	for i in g.world.doors.size():
		if g.world.doors[i].lock == "mag":
			g.set_door(i, false)
	g.npcs.lights_went_out()

# Loud gunfire and blasts add up: warn once so players know the street is listening.
func disturb(n: float) -> void:
	if g.scene != "job" or g.police_t >= 0. or g.wave > 0:
		return
	racket += n
	if racket > 3.5 and not racket_warn:
		racket_warn = true
		g.ev("toast", ["TOO LOUD! NEIGHBORS ARE HEARING THIS.", "ffd88a"])
	if racket > 6.5:
		g.call_police("NEIGHBORS CALLED 911 (NOISE)", float(g.world.data.police) + 6., "call")

# ---------------------------------------------------------------- explosions
func explode(pos: Vector2, r: float) -> void:
	var w = g.world
	g.ev("boom", [pos, r])
	g.noise(pos, 36., "blast", -1)
	disturb(2.5)
	for i in w.walls.size():
		var wl: Dictionary = w.walls[i]
		if not wl.broken and not wl.strong and pos.distance_to(pos.clamp(wl.rect.position, wl.rect.end)) < r * .42:
			g.ev("wall", [i])
			if r > 4.:
				g.way("propane")
	for i in w.windows.size():
		if not w.windows[i].broken and pos.distance_to(w.windows[i].rect.get_center()) < r * 1.4:
			window_hit(i, 9., w.windows[i].rect.get_center())
	for i in w.doors.size():
		var d: Dictionary = w.doors[i]
		if d.broken or d.lock == "never" or pos.distance_to(d.rect.get_center()) > r * (.5 if d.slide else .8):
			continue
		if d.lock == "vault":
			g.way("vault_blast")
			g.set_door(i, false, false, 1.)
		else:
			g.set_door(i, false, true)
		g.fx("wood" if d.mat == "wood" else "spark", d.rect.get_center(), pos.direction_to(d.rect.get_center()), 12)
	for i in w.objs.size():
		var o: Dictionary = w.objs[i]
		if o.gone or o.st == "x":
			continue
		var q := pos.clamp(o.pos, o.pos + Vector2(o.w, o.d))
		var dd := pos.distance_to(q)
		if dd > r * .7:
			continue
		if o.base == "safe" and dd < 1.7 and o.st == "":
			g.way("blast")
			g.uses.open_safe(i)
		elif o.base == "deposit" and dd < 2.2 and o.st == "":
			g.uses.open_deposit(i)
		elif o.def.has("hp") and o.hp < 90.:
			o.hp = 0.
			wreck(i, pos.direction_to(q), {})
	for n in g.npcs.list.duplicate():
		var dd: float = n.pos.distance_to(pos)
		if dd < r and n.state not in ["dead", "gone"]:
			g.npcs.hurt(n, 4. if dd < r * .62 else 0., pos.direction_to(n.pos), 10. * (1.2 - dd / r), {}, "blast")
	for p in g.players:
		var dd: float = p.pos.distance_to(pos)
		if not p.dead and dd < r * .72:
			g.ev("hit", [p.slot, 2 if dd < r * .4 else 1, pos.direction_to(p.pos)])

# Nobody in sight of it can see, aim or dial for a few seconds. That includes you.
func flashbang(pos: Vector2) -> void:
	g.ev("flash", [pos])
	g.noise(pos, 24., "blast", -1)
	disturb(1.2)
	for n in g.npcs.list:
		var d: float = n.pos.distance_to(pos)
		if g.npcs.upright(n) and d < 7.5 and g.world.los(pos, n.pos, false, true):
			g.npcs.dazzle(n, 4.2 if d < 5. else 2.6)

func flash_fx(pos: Vector2) -> void:
	g.snd("flash", pos, 1.)
	g.view_call("fx", ["flash", pos, Vector2.ZERO, 1, null])
	var p: Dictionary = g.local()
	var d: float = p.pos.distance_to(pos)
	if not p.dead and d < 7. and g.world.los(pos, p.pos, false, true):
		# looking away helps, the way it does for everyone who has ever thrown one
		var facing: float = p.aim.dot(p.pos.direction_to(pos))
		g.view_call("dazzle", [clampf(1.5 - d / 7., .3, 1.) * (1. if facing > .1 else .35)])
	g.shake = maxf(g.shake, .4 if d < 8. else .1)
	g.pad.rumble(.8, .8, .2)

func boom_fx(pos: Vector2, r: float) -> void:
	g.snd("boom", pos, 1., true)
	g.view_call("fx", ["boom", pos, Vector2.ZERO, 1, r])
	var d: float = g.local().pos.distance_to(pos)
	g.shake = maxf(g.shake, clampf(1.5 - d / 14., .3, 1.2))
	g.kick += pos.direction_to(g.local().pos) * clampf(22. - d * 2., 4., 22.)
	g.stop(.07)

# ---------------------------------------------------------------- throwing
func throw_held(p: Dictionary, aim: Vector2) -> void:
	if p.w == "hands":
		if p.gad.get("coin", 0) > 0:
			p.gad.coin -= 1
			p.swing = .2
			send_throw(p, "coin", aim, 9.)
		return
	if D.WEAPONS[p.w].get("gadget", false):
		return
	var w: String = p.w
	p.own.erase(w)
	p.swing = .22
	p.cd = .3
	p.w = "hands"
	p.last_w = "hands"
	send_throw(p, "w:%s:%d" % [w, p.ammo[w][0] if p.ammo.has(w) else 0], aim, 6.5)

func hurl_heavy(p: Dictionary) -> void:
	var k: String = p.heavy
	p.heavy = ""
	p.cd = .3
	p.swing = .22
	send_throw(p, "h:%s:%d" % [k, int(p.heavy_v)], p.pos + p.aim * 4., 3.6 if k == "bottle" else 1.2)
	p.heavy_v = 0.

func send_throw(p: Dictionary, k: String, aim: Vector2, reach: float) -> void:
	g.snd("swing", p.pos, .6, true)
	if g.net.is_client():
		g.net.act("throw", [k, aim, reach])
	else:
		host_throw(p, k, aim, reach)

func host_throw(p: Dictionary, k: String, aim: Vector2, reach: float) -> void:
	var from: Vector2 = p.pos
	var to: Vector2 = aim - from
	if to.length() < .1:
		to = p.aim
	var dir := to.normalized()
	var dist := minf(to.length(), reach)
	if k != "coin":
		for i in g.world.windows.size():
			var t: float = cross(g.world.windows[i].rect, from, dir, dist)
			if t >= 0. and not g.world.windows[i].broken:
				window_hit(i, 1.5, from + dir * t)
				if not g.world.windows[i].broken:
					dist = maxf(.2, t - .25)
	var free: float = g.world.ray(from, dir, dist)
	if k in ["coin", "smoke", "flash", "jam"]:
		for i in g.world.windows.size():
			if not g.world.windows[i].broken:
				var t: float = cross(g.world.windows[i].rect, from, dir, dist)
				if t >= 0.:
					free = minf(free, maxf(.1, t - .2))
	var b: Vector2 = from + dir * maxf(.1, minf(dist, free - .12))
	g.ev("throw", [k, from, b, .16 + from.distance_to(b) / 13.])

func land(t: Dictionary) -> void:
	if g.net.is_client():
		return
	var k: String = t.k
	if k == "coin":
		g.sound("casing0", t.b, 1.)
		g.noise(t.b, 8., "coin", -1)
		g.fx("coin", t.b)
	elif k == "smoke":
		g.ev("smoke", [t.b, 11., 14.])
		g.noise(t.b, 7., "thud", -1)
	elif k == "flash":
		booms.append([t.b, 0., .35])
		g.sound("casing1", t.b, 1.)
	elif k == "jam":
		g.ev("jam", [t.b, 25.])
	elif k == "c4":
		g.ev("charge", [t.b, 2.8])
		g.sound("unlock", t.b, .6)
	elif k.begins_with("w:"):
		var a := k.split(":")
		g.sound("thud", t.b, .5)
		g.noise(t.b, 5., "thud", -1)
		g.drop_weapon(a[1], t.b, int(a[2]))
	elif k.begins_with("h:"):
		var a := k.split(":")
		g.sound("slam" if a[1] == "lootsafe" else "thud", t.b, .7)
		g.noise(t.b, 9., "thud", -1)
		put_down(a[1], t.b, int(a[2]))

func put_down(k: String, at: Vector2, v: int) -> void:
	var m: Array = g.world.meta[k]
	g.ev("addobj", [k, at - Vector2(m[6], m[7]) / 48., v])

# ---------------------------------------------------------------- enemy rounds
func enemy_shot(from: Vector2, vel: Vector2, snd: String) -> void:
	bullets.append({"pos": from, "vel": vel, "t": 0., "low": Vector2(-99, -99)})
	if snd != "":
		g.snd(snd, from, .85)
		g.view_call("fx", ["muzzle", from + vel.normalized() * .55, vel.normalized(), 1, .9])

func step(dt: float) -> void:
	var w = g.world
	for b in bullets:
		b.t += dt
		var d: Vector2 = b.vel * dt
		var n := ceili(d.length() / .14)
		for s in n:
			b.pos += d / n
			var c: int = w.cell_block(b.pos)
			if c == 2:
				b.low = b.pos
			if c == 1 or b.t > 2.:
				b.dead = true
				g.view_call("fx", ["spark", b.pos, -b.vel.normalized(), 3, null])
				break
			if not g.net.is_client():
				for i in w.windows.size():
					if not w.windows[i].broken and w.windows[i].rect.grow(-.12).has_point(b.pos):
						window_hit(i, .7, b.pos)
						if not w.windows[i].broken:
							b.dead = true
				for i in w.doors.size():
					if w.doors[i].mat == "glass" and w.shut(w.doors[i]) and w.gate(w.doors[i]).has_point(b.pos):
						door_hit(i, 1., b.pos, b.vel.normalized())
			var p: Dictionary = g.local()
			if not p.dead and p.vent <= 0. and p.pos.distance_to(b.pos) < .3:
				if p.dive > .12 or not p.vault.is_empty():
					continue
				if p.crouch and b.low.distance_to(p.pos) < 1.5:
					b.dead = true
					g.view_call("fx", ["spark", b.low, -b.vel.normalized(), 4, null])
					g.snd("thud", b.low, .5)
					break
				b.dead = true
				g.hurt_me(1, b.vel.normalized())
				break
			if b.get("dead", false):
				break
	bullets = bullets.filter(func(b): return not b.get("dead", false))
	for t in throws:
		t.t += dt
		var pos: Vector2 = t.a.lerp(t.b, minf(1., t.t / t.T))
		if not g.net.is_client() and (t.k.begins_with("w:") or t.k.begins_with("h:")):
			for n in g.npcs.list:
				if g.npcs.upright(n) and n.pos.distance_to(pos) < .55 and t.t > .03:
					g.npcs.hurt(n, 0., t.a.direction_to(t.b), 6., {}, "thrown")
					t.b = pos
					t.t = t.T
					break
		if t.t >= t.T:
			t.done = true
			land(t)
	throws = throws.filter(func(t): return not t.get("done", false))
	for c in charges:
		c.t -= dt
		c.beep -= dt
		if c.beep <= 0. and c.t > 0.:
			c.beep = clampf(c.t * .22, .06, .5)
			g.snd("beep", c.pos, .8)
		if c.t <= 0. and not g.net.is_client():
			booms.append([c.pos, 3.4, 0.])
	charges = charges.filter(func(c): return c.t > 0.)
	for b in booms.duplicate():
		b[2] -= dt
		if b[2] <= 0.:
			booms.erase(b)
			if b[1] > 0.:
				explode(b[0], b[1])
			else:
				flashbang(b[0])

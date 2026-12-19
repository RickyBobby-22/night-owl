extends RefCounted
# One location: walls, glass, doors, objects, what blocks sight, where people can walk, smoke, power.
const D = preload("res://defs.gd")
const PX := 24.
const SC := 4.          # sight cells per metre
const NC := 2.          # nav cells per metre
const R := .28          # a person's radius

static var meta := {}

var g
var name := ""
var data := {}
var size := Vector2.ZERO
var walls: Array = []
var windows: Array = []
var doors: Array = []
var objs: Array = []
var rooms: Array = []
var lights: Array = []
var marks := {}
var power := true
var fire := false       # fire alarm ringing: mag locks release
var solid_version := 0  # bumps when lights and shadows need another look
var buckets := {}
var sw := 0
var sh := 0
var block := PackedByteArray()   # 1 tall, 2 waist high
var nw := 0
var nh := 0
var nav := AStarGrid2D.new()
var nav_pub := AStarGrid2D.new() # the same without staff or locked doors
var door_cells := {}

static func load_meta() -> void:
	if meta.is_empty():
		meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/atlas.json"))

static func rr(a: Array) -> Rect2:
	return Rect2(a[0], a[1], a[2], a[3])

func _init(game, map: String) -> void:
	g = game
	name = map
	load_meta()
	data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/%s.json" % map))
	size = Vector2(data.w, data.h)
	marks = data.marks
	for w in data.walls:
		walls.append({"rect": Rect2(w.x, w.y, w.w, w.h), "o": w.o, "r": w.r, "t": w.t, "strong": w.strong, "broken": false, "hp": 1.})
	for w in data.windows:
		windows.append({"rect": Rect2(w.x, w.y, w.size, .5) if w.o == "h" else Rect2(w.x, w.y, .5, w.size), "o": w.o, "hp": w.hp, "broken": false, "name": w.name})
	for d in data.doors:
		doors.append(_door(d))
	for o in data.objs:
		objs.append(_obj(o))
	for r in data.rooms:
		rooms.append({"name": r.name, "rect": rr(r.rect), "power": r.power, "lit": Color(r.lit[0], r.lit[1], r.lit[2]), "staff": r.staff})
	lights = data.lights
	_grids()

func _door(d: Dictionary) -> Dictionary:
	var h: bool = d.o == "h"
	var c0 := Vector2(d.x, d.y + .25) if h else Vector2(d.x + .25, d.y)
	var c1 := c0 + (Vector2(d.size, 0) if h else Vector2(0, d.size))
	var flip: bool = int(d.hinge) == 1
	var out := {"o": d.o, "rect": Rect2(d.x, d.y, d.size, .5) if h else Rect2(d.x, d.y, .5, d.size), "pivot": c1 if flip else c0, "base": (c0 - c1).angle() if flip else (c1 - c0).angle(),
		"size": float(d.size), "ang": 0., "av": 0., "lock": d.lock, "locked": d.lock in ["key", "mag", "vault", "roller", "never"], "key": d.key, "mat": d.mat, "name": d.name, "staff": d.get("staff", false),
		"latch": d.get("latch", ""), "hp": float(d.get("hp", 3 if d.mat != "glass" else 1)), "broken": false, "slide": d.mat in ["vault", "roller"], "open": 0., "want": 0., "shut": true, "kick": 0, "power": d.get("power", "")}
	return out

func _obj(o: Dictionary) -> Dictionary:
	var m: Array = meta[o.k]
	var def := D.odef(o.k)
	var car: bool = o.get("car", false)
	var out := {"k": o.k, "base": o.k, "pos": Vector2(o.x, o.y), "w": m[6] / PX, "d": m[7] / PX, "h": m[8], "z": float(o.get("z", 0)), "hp": float(def.get("hp", 99)), "car": car, "flip": o.get("flip", false), "st": "", "gone": false,
		"src": o, "n": 0, "def": def, "power": o.get("power", ""), "dir": float(o.get("dir", 0.)), "vel": 0.}
	out.wall = m[7] <= 1
	out.solid = not out.wall and out.z == 0. and not def.get("nosolid", false)
	out.tall = out.solid and def.get("tall", false)
	if o.k.begins_with("gold") or o.k.begins_with("cash"):
		out.n = int(String(o.k).right(1))
	return out

func orect(o: Dictionary) -> Rect2:
	var rc := Rect2(o.pos, Vector2(o.w, o.d))
	return rc.grow(-.06) if o.car else rc

func ocentre(o: Dictionary) -> Vector2:
	return o.pos + Vector2(o.w, o.d) / 2.

func add_obj(k: String, pos: Vector2, n := 0) -> int:
	objs.append(_obj({"k": k, "x": pos.x, "y": pos.y, "car": k == "cruiser"}))
	objs[-1].loose = true
	if k == "cruiser" and n == 1:
		objs[-1].k = "cruiser_l"      # facing left is its own picture, so the lettering still reads
	refresh()
	return objs.size() - 1

# ---------------------------------------------------------------- grids
func _grids() -> void:
	sw = int(size.x * SC)
	sh = int(size.y * SC)
	nw = int(size.x * NC)
	nh = int(size.y * NC)
	for n in [nav, nav_pub]:
		n.region = Rect2i(0, 0, nw, nh)
		n.cell_size = Vector2.ONE
		n.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		n.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		n.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		n.update()
	refresh()

# Rebuild everything that depends on what is standing. A few milliseconds, only when something changes.
func refresh() -> void:
	solid_version += 1
	buckets.clear()
	block.resize(sw * sh)
	block.fill(0)
	for n in [nav, nav_pub]:
		n.fill_solid_region(n.region, false)
	var lim := 4.5
	for rc: Rect2 in [Rect2(-2, -2, size.x + 4, 2.1), Rect2(-2, size.y - .6, size.x + 4, 3), Rect2(-3, -2, 3.3, size.y + 4), Rect2(size.x - .3, -2, 3, size.y + 4)]:
		_solid(rc, 0)
	for w in walls:
		if not w.broken:
			_solid(w.rect, 1)
	for w in windows:
		if not w.broken:
			_solid(w.rect, 0)
	for o in objs:
		if o.gone or not o.solid:
			continue
		_solid(orect(o), 1 if o.tall else 2)
	# the roof line behind the buildings
	for r in roofs():
		_solid(r, 1)
	for i in doors.size():
		_door_marks(i)

func roofs() -> Array:
	match name:
		"nite": return [Rect2(0, 0, 35, 4.5), Rect2(28, 4.5, 7, 1.5)]
		"pawn": return [Rect2(0, 0, 40, 4)]
	return [Rect2(0, 0, 29, 1.6), Rect2(0, 0, .6, 18), Rect2(28.4, 0, .6, 18)]

func _solid(rc: Rect2, sight: int) -> void:
	var a := rc.position.floor()
	var b := rc.end.ceil()
	for y in range(int(a.y), int(b.y)):
		for x in range(int(a.x), int(b.x)):
			var k := Vector2i(x, y)
			if not buckets.has(k):
				buckets[k] = []
			buckets[k].append(rc)
	if sight > 0:
		_mark(rc, sight)
	_nav(nav, rc)
	_nav(nav_pub, rc)

func _mark(rc: Rect2, v: int) -> void:
	var a := (rc.position * SC).round()
	var b := (rc.end * SC).round()
	for y in range(maxi(0, int(a.y)), mini(sh, int(b.y))):
		for x in range(maxi(0, int(a.x)), mini(sw, int(b.x))):
			if v == 0 or block[y * sw + x] != 1:
				block[y * sw + x] = v

func _nav(n: AStarGrid2D, rc: Rect2) -> void:
	var grown := rc.grow(.22)
	var a := cell(grown.position)
	var b := cell(grown.end)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			if grown.has_point(centre(Vector2i(x, y))):
				n.set_point_solid(Vector2i(x, y), true)

func _door_marks(i: int) -> void:
	var d: Dictionary = doors[i]
	if d.broken:
		return
	if d.mat != "glass":
		_mark(d.rect, 1 if shut(d) else 0)
	if d.staff or (d.locked and d.lock != "mag"):
		_nav(nav_pub, d.rect)
	if d.lock == "never" or (d.lock in ["vault", "roller"] and d.locked):
		_nav(nav, d.rect)

func shut(d: Dictionary) -> bool:
	return not d.broken and (d.open < .5 if d.slide else absf(d.ang) < .35)

# ---------------------------------------------------------------- collision
func push_out(p: Vector2, r := R) -> Vector2:
	var seen := {}
	for y in range(floori(p.y - r), floori(p.y + r) + 1):
		for x in range(floori(p.x - r), floori(p.x + r) + 1):
			for rc: Rect2 in buckets.get(Vector2i(x, y), []):
				if seen.has(rc):
					continue
				seen[rc] = true
				p = push_rect(p, r, rc)
	for d in doors:
		if not d.broken and (d.locked or (d.slide and d.open < .9)) and d.rect.grow(r).has_point(p):
			p = push_rect(p, r, gate(d))
	return p

func gate(d: Dictionary) -> Rect2:
	return Rect2(d.rect.position.x, d.rect.position.y + .17, d.size, .16) if d.o == "h" else Rect2(d.rect.position.x + .17, d.rect.position.y, .16, d.size)

static func push_rect(p: Vector2, r: float, rc: Rect2) -> Vector2:
	var q := p.clamp(rc.position, rc.end)
	var d := p - q
	var l := d.length_squared()
	if l >= r * r:
		return p
	if l > 1e-8:
		return q + d / sqrt(l) * r
	var o := [p.x - rc.position.x, rc.end.x - p.x, p.y - rc.position.y, rc.end.y - p.y]
	var k := 0
	for i in 4:
		if o[i] < o[k]:
			k = i
	match k:
		0: p.x = rc.position.x - r
		1: p.x = rc.end.x + r
		2: p.y = rc.position.y - r
		_: p.y = rc.end.y + r
	return p

# Moves in short steps so nobody sprints through a wall.
func slide(p: Vector2, d: Vector2, r := R) -> Vector2:
	var n := ceili(d.length() / .2)
	for i in n:
		p = push_out(p + d / n, r)
	return p

func free_spot(p: Vector2, r := R) -> bool:
	return push_out(p, r).distance_squared_to(p) < .0004 and Rect2(Vector2.ZERO, size).grow(-.3).has_point(p)

# ---------------------------------------------------------------- doors
# Everyone who touches a leaf shoves it. Moving bodies come in as [pos, speed, is_player, id].
func move_doors(dt: float, bodies: Array) -> Array:
	var hits := []
	for i in doors.size():
		var d: Dictionary = doors[i]
		if d.broken:
			continue
		var was := shut(d)
		if d.slide:
			d.open = move_toward(d.open, d.want, dt * (1.1 if d.mat == "vault" else .9))
		elif not d.locked:
			d.av *= exp(-dt * 4.5)
			if d.mat in ["glass", "steel"]:
				d.av -= d.ang * dt * 14.
			if d.get("closing", 0.) > 0.:
				d.closing -= dt
				d.av = 0.
				d.ang = move_toward(d.ang, 0., dt * 6.)
				if absf(d.ang) < .01:
					d.closing = 0.
			d.ang = clampf(d.ang + d.av * dt, -1.95, 1.95)
			if absf(d.ang) >= 1.94:
				d.av *= -.25
			if d.get("closing", 0.) <= 0.:
				for b in bodies:
					var rel: Vector2 = b.pos - d.pivot
					var far := rel.length()
					if far > d.size + R + .04:
						continue
					var dir := Vector2.from_angle(d.base + d.ang)
					var along := rel.dot(dir)
					var side := dir.cross(rel)
					if along < .02 or absf(side) >= R + .05 or far < .12:
						continue
					var s := signf(side) if side != 0. else 1.
					if not b.player and d.get("by", 0) < 0 and absf(d.av) * along > 3.1 and signf(d.av) == s and b.id != d.get("by", -2):
						hits.append([b.id, dir.orthogonal() * -s * 0. + Vector2(-dir.y, dir.x) * signf(d.av), i])
					var need := asin(minf(1., (R + .06) / maxf(far, .3)))
					var want := angle_difference(d.base, rel.angle()) - s * need
					if absf(want) > 1.95 or (far < .34 and absf(d.ang) > 1.2):
						continue
					var push := clampf((want - d.ang) / dt, -14., 14.)
					if push * -s > 0.:
						d.ang = want
						d.av = clampf(push * .8, -11., 11.)
						d.by = b.id
		else:
			d.ang = move_toward(d.ang, 0., dt * 8.)
			d.av = 0.
		if shut(d) != was:
			if d.mat != "glass":
				_mark(d.rect, 1 if shut(d) else 0)
				solid_version += 1
			hits.append([-9, i, shut(d)])
	return hits

func door_tip(d: Dictionary) -> Vector2:
	return d.pivot + Vector2.from_angle(d.base + d.ang) * d.size

func inside_of(d: Dictionary, p: Vector2) -> bool:
	# for exit latches: which side of the door is the building?
	var c: Vector2 = d.rect.get_center()
	var off := (p - c)
	return room_at(c + (Vector2(signf(off.x), 0) if d.o == "v" else Vector2(0, signf(off.y))) * .8).size() > 0

# ---------------------------------------------------------------- rooms and light
func room_at(p: Vector2) -> Dictionary:
	for r in rooms:
		if r.rect.grow(.25).has_point(p):
			return r
	return {}

func indoors(p: Vector2) -> bool:
	return not room_at(p).is_empty()

func light_at(p: Vector2) -> float:
	var r := room_at(p)
	var v := .25
	if not r.is_empty():
		v = .9 if power or r.power == "" else .12
	for l in lights:
		if l.power != "" and not power:
			continue
		var dd := p.distance_squared_to(Vector2(l.x, l.y))
		if dd < l.r * l.r:
			v += (1. - sqrt(dd) / l.r) * l.e * .7
	return minf(v, 1.)

# ---------------------------------------------------------------- sight
func cell_block(p: Vector2) -> int:
	var x := int(p.x * SC)
	var y := int(p.y * SC)
	return 1 if x < 0 or y < 0 or x >= sw or y >= sh else block[y * sw + x]

func los(a: Vector2, b: Vector2, low := false, through_smoke := false) -> bool:
	var d := b - a
	var n := int(d.length() / .16) + 1
	var st := d / n
	var p := a
	var fog := 0.
	for i in range(1, n):
		p += st
		var v := block[clampi(int(p.y * SC), 0, sh - 1) * sw + clampi(int(p.x * SC), 0, sw - 1)]
		if v == 1 or (v == 2 and low):
			return false
		if not through_smoke and smoke_on:
			fog += smoke_at(p) * .16
			if fog > .55:
				return false
	return true

# How far a bullet gets before a wall stops it.
func ray(a: Vector2, dir: Vector2, max_d: float) -> float:
	var d := 0.
	while d < max_d:
		d += .08
		var p := a + dir * d
		if cell_block(p) == 1 and not _tall_object(p):
			return d - .08
	return max_d

func _tall_object(_p: Vector2) -> bool:
	return false

# ---------------------------------------------------------------- paths
func cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(p.x * NC), 0, nw - 1), clampi(int(p.y * NC), 0, nh - 1))

func centre(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(.5, .5)) / NC

func open_cell(n: AStarGrid2D, p: Vector2) -> Vector2i:
	var c := cell(p)
	if not n.is_point_solid(c):
		return c
	var best := c
	var bd := INF
	for y in range(-4, 5):
		for x in range(-4, 5):
			var q := c + Vector2i(x, y)
			if n.is_in_boundsv(q) and not n.is_point_solid(q):
				var dd := centre(q).distance_squared_to(p) + (0. if los(p, centre(q), false, true) else 4.)
				if dd < bd:
					bd = dd
					best = q
	return best

func path(a: Vector2, b: Vector2, staff := true, partial := true) -> PackedVector2Array:
	var n := nav if staff else nav_pub
	var ids := n.get_id_path(open_cell(n, a), open_cell(n, b), partial)
	var out := PackedVector2Array()
	var from := a
	var i := 1
	while i < ids.size():
		var far := i
		for j in range(i, mini(ids.size(), i + 9)):
			if clear_walk(n, from, centre(ids[j])):
				far = j
			else:
				break
		out.append(centre(ids[far]))
		from = out[-1]
		i = far + 1
	return out

func clear_walk(n: AStarGrid2D, a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var k := int(d.length() / .2) + 1
	for i in range(1, k + 1):
		if n.is_point_solid(cell(a + d * (float(i) / k))):
			return false
	return true

# ---------------------------------------------------------------- smoke, on the nav grid
var smoke := PackedFloat32Array()
var smoke_on := false
var sources: Array = []
var smoke_t := 0.

func smoke_at(p: Vector2) -> float:
	if not smoke_on:
		return 0.
	return smoke[clampi(int(p.y * NC), 0, nh - 1) * nw + clampi(int(p.x * NC), 0, nw - 1)]

func emit_smoke(pos: Vector2, secs := 9., rate := 10.) -> void:
	if smoke.size() != nw * nh:
		smoke.resize(nw * nh)
	smoke_on = true
	sources.append({"pos": pos, "t": secs, "rate": rate, "age": 0.})

func move_smoke(dt: float) -> void:
	smoke_t += dt
	if not smoke_on or smoke_t < .1:
		return
	var st := smoke_t
	smoke_t = 0.
	for s in sources:
		s.t -= st
		s.age += st
		# it goes off with a thump: a ball of it at once, then a steady feed
		var c := cell(s.pos)
		var r := mini(4, 1 + int(s.age * 7.)) if s.age < 1.2 else 1
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if Vector2(x, y).length() > r + .3 or q.x < 1 or q.y < 1 or q.x >= nw - 1 or q.y >= nh - 1:
					continue
				var i := q.y * nw + q.x
				if smoke[i] < 1.6 and los(s.pos, centre(q), false, true):
					smoke[i] = minf(smoke[i] + s.rate * st * .55, 1.6)
	sources = sources.filter(func(s): return s.t > 0.)
	var open := PackedByteArray()
	open.resize(nw * nh)
	for y in nh:
		for x in nw:
			open[y * nw + x] = 0 if block[mini(y * 2 + 1, sh - 1) * sw + mini(x * 2 + 1, sw - 1)] == 1 else 1
	var nd := smoke.duplicate()
	var total := 0.
	for y in range(1, nh - 1):
		for x in range(1, nw - 1):
			var i := y * nw + x
			var v := smoke[i]
			var sum := 0.
			var k := 0
			if open[i] == 0:
				nd[i] = 0.
				continue
			for j in [i - 1, i + 1, i - nw, i + nw]:
				if open[j] == 1:
					sum += smoke[j]
					k += 1
			if v == 0. and sum == 0.:
				continue
			if k > 0:
				v += (sum / k - v) * minf(.9, 3.4 * st) * (k / 4.)
			v -= (v * (.07 if indoors(centre(Vector2i(x, y))) else .16) + .012) * st
			nd[i] = maxf(v, 0.)
			total += nd[i]
	smoke = nd
	if total < .05 and sources.is_empty():
		smoke_on = false
		smoke.fill(0.)

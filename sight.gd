extends RefCounted
# Shared spatial queries: what blocks sight, where people can walk, and how bright a spot is.
# Sight uses a 25 cm grid; navigation a 50 cm AStarGrid2D. Doors, glass and the safe change both at runtime.
const L = preload("res://layout.gd")
const ORIGIN := Vector2(-14., -6.)
const SC := 4.0                 # sight cells per metre
const SW := 240
const SH := 152
const NC := 2.0                 # nav cells per metre
const NW := 120
const NH := 76

var g
var block := PackedByteArray()  # 1 where sight is blocked
var nav := AStarGrid2D.new()
var statics: Array = []

# Tall things you can't see over. Counters, cars and dumpsters don't block sight.
const TALL := [
	Rect2(7.25, 6, 1, 3.5), Rect2(10.25, 6, 1, 3.5), Rect2(3.5, 6.5, .5, 4), Rect2(14.25, 2.5, 1.25, .5),
	Rect2(16.75, 2.5, 1.75, .5), Rect2(7.5, 2.5, 6.5, .75), Rect2(3.75, 2.75, 1.25, .75), Rect2(5.2, 2.7, 1.1, .9),
	Rect2(.25, 7.5, 1.5, .5),
]

func _init(game) -> void:
	g = game
	block.resize(SW * SH)
	for w in L.walls():
		mark(w, 1)
	for r in L.ROOFS:
		mark(L.rr(r[0], r[1], r[2], r[3]), 1)
	for t in TALL:
		mark(t, 1)
	nav.region = Rect2i(0, 0, NW, NH)
	nav.cell_size = Vector2.ONE
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.update()
	statics = L.solids()
	for rc in statics:
		nav_rect(rc, true)
	for rc in L.bounds():
		nav_rect(rc, true)

# ---------------------------------------------------------------- sight
func mark(rc: Rect2, v: int) -> void:
	var a := ((rc.position - ORIGIN) * SC).floor()
	var b := ((rc.end - ORIGIN) * SC).ceil()
	for y in range(maxi(0, int(a.y)), mini(SH, int(b.y))):
		for x in range(maxi(0, int(a.x)), mini(SW, int(b.x))):
			block[y * SW + x] = v

func blocked(p: Vector2) -> bool:
	var c := ((p - ORIGIN) * SC).floor()
	if c.x < 0 or c.y < 0 or c.x >= SW or c.y >= SH:
		return true
	return block[int(c.y) * SW + int(c.x)] != 0

# Clear line between two points, through smoke too unless it's thick enough to hide behind.
func los(a: Vector2, b: Vector2, through_smoke := false) -> bool:
	var d := b - a
	var n := int(d.length() / .2) + 1
	var fog := 0.
	for i in range(1, n):
		var p := a + d * (float(i) / n)
		if blocked(p):
			return false
		if not through_smoke:
			fog += g.smoke.at(p) * .2
			if fog > .9:
				return false
	return true

# How far a line goes before it hits something (for the sight line and bullets).
func ray(a: Vector2, dir: Vector2, max_d: float) -> float:
	var d := 0.
	while d < max_d:
		d += .1
		if blocked(a + dir * d):
			return d - .1
	return max_d

# ---------------------------------------------------------------- navigation
func cell(p: Vector2) -> Vector2i:
	var c := ((p - ORIGIN) * NC).floor()
	return Vector2i(clampi(int(c.x), 0, NW - 1), clampi(int(c.y), 0, NH - 1))

func centre(c: Vector2i) -> Vector2:
	return ORIGIN + (Vector2(c) + Vector2(.5, .5)) / NC

func nav_rect(rc: Rect2, solid: bool) -> void:
	# A cell is solid when a person (25 cm radius) standing at its centre would overlap the rect.
	var grown := rc.grow(.2)
	var a := cell(grown.position)
	var b := cell(grown.end)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var c := Vector2i(x, y)
			if grown.has_point(centre(c)):
				if solid:
					nav.set_point_solid(c, true)
				elif not static_solid(centre(c)):
					nav.set_point_solid(c, false)

func static_solid(p: Vector2) -> bool:
	for rc in statics:
		if rc.grow(.2).has_point(p):
			return true
	return false

func open_cell_near(p: Vector2) -> Vector2i:
	var c := cell(p)
	if not nav.is_point_solid(c):
		return c
	for r in range(1, 6):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if nav.is_in_boundsv(q) and not nav.is_point_solid(q):
					return q
	return c

func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var ca := open_cell_near(a)
	var cb := open_cell_near(b)
	var ids := nav.get_id_path(ca, cb, true)
	var out := PackedVector2Array()
	for i in ids.size():
		if i == 0:
			continue
		out.append(centre(ids[i]))
	# Smooth: skip points that can be reached in a straight, clear line.
	var smooth := PackedVector2Array()
	var from := a
	var i := 0
	while i < out.size():
		var far := i
		for j in range(i, mini(out.size(), i + 8)):
			if walk_clear(from, out[j]):
				far = j
		smooth.append(out[far])
		from = out[far]
		i = far + 1
	if not smooth.is_empty() and not nav.is_point_solid(cell(b)):
		smooth[smooth.size() - 1] = b
	return smooth

func walk_clear(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var n := int(d.length() / .25) + 1
	for i in range(1, n + 1):
		if nav.is_point_solid(cell(a + d * (float(i) / n))):
			return false
	return true

func random_open_near(p: Vector2, radius: float, rng: RandomNumberGenerator) -> Vector2:
	for k in 20:
		var q := p + Vector2(rng.randf_range(-radius, radius), rng.randf_range(-radius, radius))
		if L.WORLD.has_point(q) and not nav.is_point_solid(cell(q)) and not blocked(q):
			return centre(cell(q))
	return p

# ---------------------------------------------------------------- light
# 0 (pitch dark) to 1 (fully lit). Drives how far people can see you.
func light_at(p: Vector2) -> float:
	if L.SHOP.has_point(p):
		return 1. if g.power else .22
	if L.PAWN.has_point(p):
		return .95 if g.pawn_power else .2
	if L.GARAGE.has_point(p):
		return .85
	if L.APT.has_point(p):
		return .55
	if L.KIOSK.has_point(p):
		return .8
	var l := .3
	for i in L.LAMPS.size():
		if not g.lamp_alive[i]:
			continue
		var d: float = p.distance_to(L.LAMPS[i][1])
		if d < 4.5:
			l += (1. - d / 4.5) * .8
	if L.YARD.has_point(p) and g.power:
		l += .35
	if p.y > 13.75 and p.y < 16.5 and p.x > 4. and p.x < 15. and g.power:
		l += .3
	return minf(l, 1.)

extends RefCounted
# Smoke on a 50 cm grid. It spreads through open cells, pools indoors, drifts east outdoors, escapes
# through open doors and broken windows, blocks sight and sets off the shop's detector.
const L = preload("res://layout.gd")
const ORIGIN := Vector2(-14., -6.)
const C := 2.0
const W := 120
const H := 76
const DETECTOR := Vector2(11., 7.5)

var g
var d := PackedFloat32Array()
var open := PackedByteArray()
var indoor := PackedByteArray()
var sources: Array = []
var tick := 0.
var total := 0.

func _init(game) -> void:
	g = game
	d.resize(W * H)
	open.resize(W * H)
	indoor.resize(W * H)
	refresh_open()

func refresh_open() -> void:
	for y in H:
		for x in W:
			var p := ORIGIN + (Vector2(x, y) + Vector2(.5, .5)) / C
			var i := y * W + x
			open[i] = 0 if g.sight.blocked(p) or g.props.seals(p) else 1
			indoor[i] = 1 if L.indoors(p) or L.BACKROOM.has_point(p) else 0

func at(p: Vector2) -> float:
	var c := ((p - ORIGIN) * C).floor()
	if c.x < 0 or c.y < 0 or c.x >= W or c.y >= H:
		return 0.
	return d[int(c.y) * W + int(c.x)]

func emit(pos: Vector2, secs := 11.) -> void:
	sources.append({"pos": pos, "t": secs})

func update(dt: float) -> void:
	tick += dt
	if tick < .1:
		return
	var step := tick
	tick = 0.
	if sources.is_empty() and total < .01:
		return
	for s in sources:
		s.t -= step
		var c: Vector2 = ((s.pos - ORIGIN) * C).floor()
		if c.x >= 0 and c.y >= 0 and c.x < W and c.y < H:
			var i := int(c.y) * W + int(c.x)
			d[i] = minf(d[i] + 9. * step, 6.)
	sources = sources.filter(func(s): return s.t > 0.)
	var nd := d.duplicate()
	total = 0.
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var i := y * W + x
			if open[i] == 0:
				nd[i] = 0.
				continue
			var v := d[i]
			var sum := 0.
			var n := 0
			for j in [i - 1, i + 1, i - W, i + W]:
				if open[j] == 1:
					sum += d[j]
					n += 1
			if n > 0:
				v += (sum / n - v) * minf(1., 2.2 * step) * (n / 4.)
			# Outdoors the wind carries it east and thins it; indoors it hangs.
			if indoor[i] == 0:
				if open[i - 1] == 1:
					v += (d[i - 1] - d[i]) * .5 * step
				v -= v * .28 * step + .015 * step
			else:
				v -= v * .02 * step
			nd[i] = maxf(v, 0.)
			total += nd[i]
	d = nd

func detector_tripped() -> bool:
	return at(DETECTOR) > .5 or at(DETECTOR + Vector2(-4, 1)) > .5 or at(DETECTOR + Vector2(4, 0)) > .5

# Layered pixel smoke clouds drawn over actors. Dense smoke hides sight and dims lights.
func draw(c: CanvasItem, vis: Rect2, time: float) -> void:
	if total < .01:
		return
	var a := ((vis.position - ORIGIN) * C).floor()
	var b := ((vis.end - ORIGIN) * C).ceil()
	for y in range(maxi(0, int(a.y)), mini(H, int(b.y))):
		for x in range(maxi(0, int(a.x)), mini(W, int(b.x))):
			var v := d[y * W + x]
			if v < .05:
				continue
			var p := ORIGIN + (Vector2(x, y) + Vector2(.5, .5)) / C
			var wob := Vector2(sin(time * .9 + x * 1.7 + y), cos(time * .7 + y * 1.3 + x)) * .12
			var r := clampf(.32 + v * .16, .32, .58)
			var shade := .56 + .08 * sin(x * 2.1 + y * 3.7)
			var ctr := ((p + wob) * 24.).round()
			var alpha := clampf(v * .58, 0., .9)
			c.draw_circle(ctr + Vector2(0, 2), r * 24., Color(shade * .72, shade * .74, shade * .84, alpha * .85))
			c.draw_circle(ctr - Vector2(1, 1), r * 20., Color(shade + .14, shade + .16, shade + .22, alpha))

# Dims emission (neon, screens) behind thick smoke.
func draw_dim(c: CanvasItem, vis: Rect2) -> void:
	if total < .01:
		return
	var a := ((vis.position - ORIGIN) * C).floor()
	var b := ((vis.end - ORIGIN) * C).ceil()
	for y in range(maxi(0, int(a.y)), mini(H, int(b.y))):
		for x in range(maxi(0, int(a.x)), mini(W, int(b.x))):
			var v := d[y * W + x]
			if v < .1:
				continue
			var p := ORIGIN + Vector2(x, y) / C
			c.draw_rect(Rect2(p * 24., Vector2(12, 12)), Color(0, 0, 0, clampf(v * .55, 0., .88)))

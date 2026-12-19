extends RefCounted
# Top-down vehicles, drawn in pixels facing +x. Each vehicle draws in three passes:
# colour (body), light (headlight cones and glows) and emission (lamps, light bars).
const PX := 24.0
const OUTLINE := Color("100c16")
const GLASS := Color("1a2234")
const GLASS_HI := Color("6a8eae")
# cab: roof span as fractions of the half length (rear, front); ws/rw: windscreen and rear window lengths.
const MODELS := {
	"coupe": {"len": 4.6, "wid": 1.85, "cab": Vector2(-.5, .0), "ws": .17, "rw": .13},
	"sedan": {"len": 4.5, "wid": 1.8, "cab": Vector2(-.45, .1), "ws": .15, "rw": .13},
	"hatch": {"len": 3.9, "wid": 1.75, "cab": Vector2(-.75, .15), "ws": .17, "rw": .06},
	"van": {"len": 5.0, "wid": 2.0, "cab": Vector2(-.96, .45), "ws": .12, "rw": 0.},
	"police": {"len": 4.8, "wid": 1.9, "cab": Vector2(-.45, .1), "ws": .15, "rw": .13},
	"bus": {"len": 11.5, "wid": 2.5, "cab": Vector2(-.98, .9), "ws": .04, "rw": 0.},
}

static var next_id := 1

static func make(model: String, pos: Vector2, ang: float, body: Color) -> Dictionary:
	var m: Dictionary = MODELS[model]
	var cid := next_id
	next_id += 1
	return {"id": cid, "model": model, "pos": pos, "ang": ang, "speed": 0.0, "steer": 0.0, "len": m.len, "wid": m.wid,
		"body": body, "ai": "parked", "dir": 0, "lane": 0.0, "cruise": 8.0, "brake": false, "reverse": false,
		"lights": false, "siren": false, "gone": false, "yoff": 0.0, "swerve_t": 0.0, "dwell": 0.0,
		"served": false, "phase": "", "t": 0.0}

static func shade(c: Color, f: float) -> Color:
	return Color(c.r * f, c.g * f, c.b * f, c.a)

static func chamfer(hl: float, hw: float, ch: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-hl + ch * .6, -hw), Vector2(hl - ch, -hw), Vector2(hl, -hw + ch), Vector2(hl, hw - ch),
		Vector2(hl - ch, hw), Vector2(-hl + ch * .6, hw), Vector2(-hl, hw - ch * .6), Vector2(-hl, -hw + ch * .6)])

static func xform(c: CanvasItem, car: Dictionary, offset := Vector2.ZERO) -> void:
	c.draw_set_transform((car.pos * PX).round() + offset, snappedf(car.ang, PI / 32.))

static func circles(car: Dictionary) -> Array:
	var h := Vector2.from_angle(car.ang)
	var r: float = car.wid / 2.
	var n := maxi(2, roundi(car.len / car.wid) + 1)
	var out := []
	for i in n:
		var k: float = -car.len / 2. + r + (car.len - 2. * r) * i / float(n - 1)
		out.append([car.pos + h * k, r])
	return out

static func draw_shadow(c: CanvasItem, car: Dictionary) -> void:
	xform(c, car, Vector2(3, 5))
	c.draw_colored_polygon(chamfer(car.len * PX / 2. + 2, car.wid * PX / 2. + 2, 5), Color(0, 0, 0, .52))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

static func draw(c: CanvasItem, car: Dictionary) -> void:
	var m: Dictionary = MODELS[car.model]
	var hl: float = car.len * PX / 2.
	var hw: float = car.wid * PX / 2.
	var body: Color = car.body
	var dark := shade(body, .62)
	var light := body.lightened(.28)
	xform(c, car)
	var axles := [hl - .85 * PX, -hl + .9 * PX]
	if car.model == "bus":
		axles = [hl - 2.4 * PX, -hl + 2.8 * PX]
	var turn: float = car.steer * 3.
	for i in 2:
		var x: float = axles[i] + (turn if i == 0 else 0.)
		c.draw_rect(Rect2(x - 5, -hw - 1, 10, 3), OUTLINE)
		c.draw_rect(Rect2(x - 5, hw - 2, 10, 3), OUTLINE)
	c.draw_colored_polygon(chamfer(hl + 1, hw + 1, 4), OUTLINE)
	c.draw_colored_polygon(chamfer(hl, hw, 3), body)
	c.draw_rect(Rect2(-hl + 2, hw - 3, 2 * hl - 5, 2), dark)
	c.draw_rect(Rect2(-hl + 3, -hw + 1, 2 * hl - 7, 1), light)
	if car.model == "bus":
		draw_bus(c, hl, hw, body)
	else:
		var rx0: float = hl * m.cab.x
		var rx1: float = hl * m.cab.y
		var wsl: float = car.len * PX * m.ws
		var rwl: float = car.len * PX * m.rw
		if car.model == "police":
			c.draw_rect(Rect2(rx1 + wsl, -hw + 1, hl - rx1 - wsl - 1, 2 * hw - 2), Color("1e1e28"))
			c.draw_rect(Rect2(-hl + 1, -hw + 1, rx0 - rwl + hl - 1, 2 * hw - 2), Color("1e1e28"))
		# Bonnet creases, hood sheen & door seam lines.
		c.draw_rect(Rect2(rx1 + wsl + 3, -hw * .55, hl - rx1 - wsl - 7, 2), body.lightened(.16))
		c.draw_rect(Rect2(rx1 + wsl + 3, hw * .42, hl - rx1 - wsl - 7, 1), shade(body, .78))
		c.draw_rect(Rect2(rx0 + 2, -hw + 2, 1, 2 * hw - 4), shade(body, .68))
		c.draw_rect(Rect2(rx1 - 2, -hw + 2, 1, 2 * hw - 4), shade(body, .68))
		c.draw_colored_polygon(PackedVector2Array([Vector2(rx1, -hw + 2), Vector2(rx1 + wsl, -hw + 4), Vector2(rx1 + wsl, hw - 4), Vector2(rx1, hw - 2)]), GLASS)
		# Crisp twin diagonal windshield specular streaks (pixel.png style!).
		c.draw_line(Vector2(rx1 + 3, -hw + 5), Vector2(rx1 + wsl - 2, -hw + 9), GLASS_HI, 1.5)
		c.draw_line(Vector2(rx1 + 4, -hw + 12), Vector2(rx1 + wsl - 1, -hw + 16), GLASS_HI.darkened(.2), 1.)
		if rwl > 0.:
			c.draw_colored_polygon(PackedVector2Array([Vector2(rx0 - rwl, -hw + 4), Vector2(rx0, -hw + 2), Vector2(rx0, hw - 2), Vector2(rx0 - rwl, hw - 4)]), GLASS)
			c.draw_line(Vector2(rx0 - rwl + 2, -hw + 6), Vector2(rx0 - 2, -hw + 9), GLASS_HI.darkened(.25), 1.)
		c.draw_rect(Rect2(rx0, -hw + 1, rx1 - rx0, 3), GLASS)
		c.draw_rect(Rect2(rx0, hw - 4, rx1 - rx0, 3), GLASS)
		var roof := body.lightened(.12)
		if car.model == "police":
			roof = Color("f0f2f8")
		c.draw_rect(Rect2(rx0, -hw + 4, rx1 - rx0, 2 * hw - 8), roof)
		c.draw_rect(Rect2(rx0, hw - 6, rx1 - rx0, 2), shade(roof, .72))
		c.draw_rect(Rect2(rx0 + 2, -hw + 4, rx1 - rx0 - 4, 2), roof.lightened(.28))
		# Rear trunk crease & licence plate pixel accent.
		c.draw_rect(Rect2(-hl + 2, -4, 2, 8), Color("d8d4c4"))
		if car.model == "van":
			for k in 3:
				c.draw_rect(Rect2(rx0 + 8 + k * 24, -hw + 5, 2, 2 * hw - 10), shade(roof, .78))
		if car.model == "police":
			c.draw_rect(Rect2(-5, -hw + 4, 9, 2 * hw - 8), OUTLINE)
			c.draw_rect(Rect2(-4, -hw + 5, 7, hw - 6), Color("8a1e28"))
			c.draw_rect(Rect2(-4, -1, 7, 2), Color("c8ccd8"))
			c.draw_rect(Rect2(-4, 1, 7, hw - 6), Color("1e368a"))
		c.draw_rect(Rect2(rx1 + wsl * .2, -hw - 3, 4, 3), dark)
		c.draw_rect(Rect2(rx1 + wsl * .2, hw, 4, 3), dark)
	# Lamps (colour only; their glow is in the emission pass).
	c.draw_rect(Rect2(hl - 3, -hw + 3, 3, 6), Color("f5e2a8"))
	c.draw_rect(Rect2(hl - 3, hw - 9, 3, 6), Color("f5e2a8"))
	c.draw_rect(Rect2(-hl, -hw + 3, 3, 6), Color("a81e28"))
	c.draw_rect(Rect2(-hl, hw - 9, 3, 6), Color("a81e28"))
	# Grille & chrome bumper strip on front/back.
	c.draw_rect(Rect2(hl - 2, -hw + 10, 2, 2 * hw - 20), Color("20202a"))
	c.draw_rect(Rect2(hl - 1, -hw + 2, 1, 2 * hw - 4), Color("b8c0cc"))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

static func draw_bus(c: CanvasItem, hl: float, hw: float, body: Color) -> void:
	c.draw_rect(Rect2(hl - 6, -hw + 2, 4, 2 * hw - 4), GLASS)
	c.draw_rect(Rect2(-hl + 3, -hw + 1, 2 * hl - 10, 2), GLASS)
	c.draw_rect(Rect2(-hl + 3, hw - 3, 2 * hl - 10, 2), GLASS)
	var roof := Color("d4d0c2")
	c.draw_rect(Rect2(-hl + 3, -hw + 3, 2 * hl - 10, 2 * hw - 6), roof)
	c.draw_rect(Rect2(-hl + 3, hw - 4, 2 * hl - 10, 1), shade(roof, .8))
	for x in [-hl + 18, -hl + 70]:
		c.draw_rect(Rect2(x, -hw + 6, 26, 2 * hw - 12), OUTLINE)
		c.draw_rect(Rect2(x + 1, -hw + 7, 24, 2 * hw - 14), Color("8a8a96"))
		for k in 5:
			c.draw_rect(Rect2(x + 3 + k * 5, -hw + 9, 2, 2 * hw - 18), Color("5a5a66"))
	for x in [hl - 40, -hl + 50, -hl + 105]:
		c.draw_rect(Rect2(x, -5, 10, 10), shade(roof, .8))
	c.draw_rect(Rect2(hl - 14, -hw + 1, 8, 2 * hw - 2), body)

static func draw_occluder(c: CanvasItem, car: Dictionary) -> void:
	xform(c, car)
	c.draw_colored_polygon(chamfer(car.len * PX / 2. + 1, car.wid * PX / 2. + 1, 4), Color.BLACK)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

static func draw_emit(c: CanvasItem, car: Dictionary, t: float) -> void:
	var hl: float = car.len * PX / 2.
	var hw: float = car.wid * PX / 2.
	xform(c, car)
	if car.lights:
		c.draw_rect(Rect2(hl - 2, -hw + 3, 5, 6), Color(1., .86, .48))
		c.draw_rect(Rect2(hl - 2, hw - 9, 5, 6), Color(1., .86, .48))
		var tail := Color(1., .16, .22) if car.brake else Color(.82, .08, .14)
		c.draw_rect(Rect2(-hl - 2, -hw + 3, 4, 6), tail)
		c.draw_rect(Rect2(-hl - 2, hw - 9, 4, 6), tail)
		if car.reverse:
			c.draw_rect(Rect2(-hl - 2, -3, 3, 6), Color(.95, .95, 1.))
	if car.siren:
		var on := fmod(t * 5.5, 2.) < 1.
		c.draw_rect(Rect2(-4, -hw + 4, 7, hw - 4), Color(1., .15, .22) if on else Color(.2, 0, 0))
		c.draw_rect(Rect2(-4, 0, 7, hw - 4), Color(.22, .48, 1.) if not on else Color(0, 0, .2))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

static func draw_light(c: CanvasItem, car: Dictionary, t: float) -> void:
	var hl: float = car.len * PX / 2.
	var hw: float = car.wid * PX / 2.
	xform(c, car)
	if car.lights:
		for i in 5:
			var f := 1. - float(i) / 5.
			var d := (6.5 * f + 1.2) * PX
			var w := (2.6 * f + .5) * PX
			c.draw_colored_polygon(PackedVector2Array([Vector2(hl, -hw + 3), Vector2(hl, hw - 3), Vector2(hl + d, w), Vector2(hl + d * .92, 0), Vector2(hl + d, -w)]), Color(.075, .058, .032))
		var tail := .11 if car.brake else .055
		for i in 4:
			c.draw_circle(Vector2(-hl - 4, 0), (1.7 - i * .35) * PX, Color(tail, .008, .016))
	if car.siren:
		var on := fmod(t * 5.5, 2.) < 1.
		var pulse := absf(sin(t * 17.))
		for i in 8:
			var r := (6.8 - i * .8) * PX
			var col := Color(.11, .008, .018) if on else Color(.008, .032, .14)
			c.draw_circle(Vector2(0, -8 if on else 8), r, col * (.55 + pulse * .45))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

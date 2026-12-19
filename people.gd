extends RefCounted
# People, drawn the way the study draws them: the world is seen from straight above, but figures
# are cheated into a steep three-quarter view (head on top, shoulders and arms, legs and shoes
# below) so they read as people. Four facings; left is the mirrored right.
const PX := 24.0
const OUTLINE := Color("120e18")
const PANTS := Color("2b2d40")
const EYE := Color("1e1418")
const METAL := Color("2a2a32")
const BAT := Color("9a6a3a")
const BANDANA := Color("2c2c3a")
const SAFE := Color("5b6170")

static func make(look: Dictionary, pos: Vector2) -> Dictionary:
	return {"pos": pos, "face": 0.0, "phase": randf() * TAU, "speed_now": 0.0, "spd": 1.3, "look": look,
		"plan": [], "act": "", "act_t": 0.0, "hidden": false, "kind": "walker", "loot": false, "dead": false,
		"state": "", "riding": null, "paying": false, "serving": false, "sweep": false, "dir": 1,
		"mask": false, "crouch": false, "weapon": ""}

static func shade(c: Color, f: float) -> Color:
	return Color(c.r * f, c.g * f, c.b * f, c.a)

static func look(coat: String, hair: String, skin: String, extra := {}) -> Dictionary:
	var co := Color(coat)
	var d := {"coat": co, "dark": shade(co, .66), "light": co.lightened(.22), "hair": Color(hair), "skin": Color(skin),
		"shoe": Color("1c1a22"), "pants": PANTS, "hood": false, "cap": null, "umbrella": null, "strap": false,
		"sleeve": null}
	d.merge(extra, true)
	d.id = next_id
	next_id += 1
	return d

# ---------------------------------------------------------------- sprites
# Sprites are painted pixel by pixel in code and cached. Coordinates are in pixels from the point
# between the feet (y up is negative); a 1px outline is added afterwards.
const W := 33
const H := 43
const FX := 16          # feet centre column
const FY := 40          # ground row
const LIFT := 6         # a figure's position sits this many pixels above its feet
static var cache := {}
static var next_id := 0

class Pen:
	var img: Image
	func _init(i: Image) -> void:
		img = i
	func dot(x: int, y: int, col: Color) -> void:
		var i := x + 16
		var j := y + 40
		if i >= 0 and j >= 0 and i < img.get_width() and j < img.get_height():
			img.set_pixel(i, j, col)
	func clear(x: int, y: int) -> void:
		dot(x, y, Color(0, 0, 0, 0))
	func rect(x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				dot(x, y, col)
	func line(a: Vector2, b: Vector2, col: Color) -> void:
		# Two pixels thick, for arms and legs.
		var n := maxi(1, ceili(a.distance_to(b) * 2.))
		for k in n + 1:
			var q := a.lerp(b, float(k) / n).round()
			rect(int(q.x), int(q.y), int(q.x) + 1, int(q.y), col)
	func inside(x: int, y: int, cx: float, cy: float, rx: float, ry: float) -> bool:
		var dx := (x - cx) / rx
		var dy := (y - cy) / ry
		return dx * dx + dy * dy <= 1.
	func ell(cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
		for y in range(floori(cy - ry), ceili(cy + ry) + 1):
			for x in range(floori(cx - rx), ceili(cx + rx) + 1):
				if inside(x, y, cx, cy, rx, ry):
					dot(x, y, col)

static func sleeve_of(L: Dictionary) -> Color:
	return L.sleeve if L.sleeve != null else shade(L.coat, .86)

# dir: 0 right, 1 down (towards the camera, face visible), 3 up (back view). Left mirrors right.
static func paint(pen: Pen, L: Dictionary, act: String, dir: int, frame: int, flags: int) -> void:
	if act == "down":
		paint_down(pen, L, flags)
		return
	var loot := flags & 1 != 0
	var step: int = [0, 1, 0, -1][frame]
	var b := 1 if step != 0 else 0      # the body dips a pixel mid-stride
	var gesture := false
	if act == "talk":
		gesture = frame % 2 == 1
		step = 0
		b = 0
	var top := -15 + b
	var bot := -7 + b
	var sl := sleeve_of(L)
	var skin: Color = L.skin
	var coat: Color = L.coat
	var pants: Color = L.pants
	if dir == 0:
		paint_side(pen, L, act, step, b, top, bot, sl, skin, coat, pants, loot, gesture)
		extras_side(pen, L, act, step, b, top, flags)
		if L.umbrella != null:
			umbrella(pen, L.umbrella, 1., -21. + b)
		return
	var front := dir == 1
	# Legs, with a floor gap between them that the outline pass darkens.
	for s: int in [-1, 1]:
		var lifted: bool = (s == -1 and step == 1) or (s == 1 and step == -1)
		var x0 := 1 if s == 1 else -4
		var foot := -1 - (1 if lifted else 0)
		pen.rect(x0, bot, x0 + 3, foot - 1, pants if not lifted else shade(pants, .85))
		pen.rect(x0, foot, x0 + 3, foot + 1, L.shoe)
	pen.rect(-1, bot, 1, bot + 1, pants)
	# Arms that sit behind the head (reaching away from the camera) go first.
	if not front and act in ["aim", "torch", "phone", "reach"]:
		pen.line(Vector2(-6, top + 1), Vector2(-3, -22 + b), sl)
		if act != "reach":
			pen.line(Vector2(6, top + 1), Vector2(3, -22 + b), sl)
		if act == "torch":
			pen.rect(2, -28 + b, 3, -24 + b, Color("4a4a56"))
	# Torso, lit from the upper left.
	pen.rect(-5, top, 5, bot, coat)
	pen.rect(4, top + 1, 5, bot, L.dark)
	pen.rect(-4, top + 1, -4, bot - 2, L.light)
	pen.rect(-5, bot, 5, bot, L.dark)
	pen.clear(-5, top)
	pen.clear(5, top)
	if L.hood:
		pen.rect(-4, bot - 1, 3, bot - 1, L.light)
		if front:
			pen.rect(0, top + 3, 0, bot - 1, L.dark)
			for x in [-2, 2]:
				pen.rect(x, top + 2, x, top + 4, Color("ffe4bc"))
		else:
			pen.rect(-3, top + 3, 2, top + 4, Color("ffe4bc"))
			pen.rect(-2, top + 5, 1, top + 5, Color("ffb268"))
	if L.strap:
		if front:
			pen.line(Vector2(-4, top + 1), Vector2(3, bot - 1), OUTLINE)
		else:
			pen.line(Vector2(3, top + 1), Vector2(-4, bot - 1), OUTLINE)
	# Arms.
	match act:
		"hands_up":
			for s: int in [-1, 1]:
				var x0 := 6 if s == 1 else -7
				pen.rect(x0, -26 + b, x0 + 1, top + 2, sl)
				pen.rect(x0, -28 + b, x0 + 1, -27 + b, skin)
		"aim", "phone", "reach", "torch":
			if front:
				var hy := -10 + b if act == "phone" else -9 + b
				var both := act in ["aim", "phone"]
				if both:
					pen.line(Vector2(-6, top + 1), Vector2(-2, hy), sl)
				else:
					arm_down(pen, -1, step, b, top, sl, skin)
				pen.line(Vector2(6, top + 1), Vector2(1 if both else 2, hy), sl)
				if act == "aim":
					pen.rect(-1, hy, 1, hy + 1, skin)
				elif act == "phone":
					pen.rect(-2, hy, 2, hy + 1, skin)
					pen.rect(-1, hy - 1, 1, hy, Color("22222a"))
				else:
					pen.rect(2, hy, 3, hy + 1, skin)
					if act == "torch":
						pen.rect(2, hy + 2, 3, hy + 4, Color("4a4a56"))
						pen.rect(2, hy + 4, 3, hy + 4, Color("e8e4c8"))
			elif act == "reach":
				arm_down(pen, 1, step, b, top, sl, skin)
		"carry":
			if front:
				pen.line(Vector2(-6, top + 1), Vector2(-5, -11 + b), sl)
				pen.line(Vector2(6, top + 1), Vector2(5, -11 + b), sl)
			else:
				pen.line(Vector2(-6, top + 1), Vector2(-4, top - 3), sl)
				pen.line(Vector2(6, top + 1), Vector2(4, top - 3), sl)
		"swing":
			pen.line(Vector2(-6, top + 1), Vector2(-1, -12 + b), sl)
			pen.line(Vector2(6, top + 1), Vector2(1, -12 + b), sl)
		"smoke", "talk":
			arm_down(pen, -1, 0, b, top, sl, skin)
			if act == "talk" and not gesture:
				arm_down(pen, 1, 0, b, top, sl, skin)
			elif front:
				var hy := -16 + b if act == "smoke" else -12 + b
				pen.line(Vector2(6, top + 1), Vector2(3, hy + 1), sl)
				pen.rect(2, hy, 3, hy + 1, skin)
		_:
			arm_down(pen, -1, step, b, top, sl, skin)
			arm_down(pen, 1, -step, b, top, sl, skin)
	if loot and act != "hands_up":
		var bx := 6 if front else -9
		pen.rect(bx, -8 + b, bx + 3, -3, Color("2a2a34"))
		pen.rect(bx, -8 + b, bx + 3, -8 + b, Color("888c94"))
		pen.rect(bx + 1, -6 + b, bx + 2, -6 + b, Color("ffd172"))
	# Head.
	var hy0 := -19.5 + b
	if L.hood:
		pen.ell(0, hy0, 5., 4.9, coat)
		pen.rect(-3, top, 3, top + 1, coat)
		if front:
			pen.ell(0, hy0 + 1.2, 3.3, 3.2, shade(coat, .34))
			pen.ell(0, hy0 + 1.6, 2.5, 2.4, skin)
			pen.dot(-1, -18 + b, EYE)
			pen.dot(1, -18 + b, EYE)
		else:
			pen.rect(0, -23 + b, 0, -16 + b, L.dark)
		pen.dot(-2, -23 + b, L.light)
		pen.dot(-3, -22 + b, L.light)
	else:
		pen.ell(0, hy0, 4.5, 4.6, L.hair)
		if front:
			for y in range(-19 + b, -14 + b):
				for x in range(-3, 4):
					if pen.inside(x, y, 0, hy0, 4.5, 4.6):
						pen.dot(x, y, skin)
			pen.dot(-2, -18 + b, EYE)
			pen.dot(2, -18 + b, EYE)
		else:
			pen.rect(-2, -15 + b, 2, -15 + b, shade(L.hair, .78))
		pen.dot(-2, -23 + b, L.hair.lightened(.3))
		pen.dot(-1, -23 + b, L.hair.lightened(.3))
		if L.cap != null:
			var cc: Color = L.cap
			for y in range(-25 + b, -20 + b):
				for x in range(-5, 6):
					if pen.inside(x, y, 0, hy0, 4.6, 4.7):
						pen.dot(x, y, cc)
			pen.dot(-2, -23 + b, cc.lightened(.3))
			if front:
				pen.rect(-4, -20 + b, 4, -20 + b, shade(cc, .7))
	extras_front(pen, L, act, front, step, b, top, flags)
	if L.umbrella != null:
		umbrella(pen, L.umbrella, 0., -21. + b)

static func arm_down(pen: Pen, s: int, swing: int, b: int, top: int, sl: Color, skin: Color) -> void:
	# A hanging arm; the swing raises or lowers the hand a pixel as it moves fore and aft.
	var x0 := 6 if s == 1 else -7
	var hand := -8 + b - swing
	pen.rect(x0, top + 1, x0 + 1, hand - 1, sl)
	pen.rect(x0, hand, x0 + 1, hand + 1, skin)

static func paint_side(pen: Pen, L: Dictionary, act: String, step: int, b: int, top: int, bot: int,
		sl: Color, skin: Color, coat: Color, pants: Color, loot: bool, gesture := false) -> void:
	var far_pants := shade(pants, .72)
	var far_sleeve := shade(sl, .72)
	# Legs: together when standing, scissored mid-stride. The far leg is darker.
	if step == 0:
		pen.rect(-2, bot, 1, -2, pants)
		pen.rect(-2, -1, 3, 0, L.shoe)
	else:
		var near := 2 * step
		pen.line(Vector2(-1, bot), Vector2(-near - 1, -2), far_pants)
		pen.rect(-near - 2, -1, -near + 1, 0, shade(L.shoe, .8))
		pen.line(Vector2(-1, bot), Vector2(near - 1, -2), pants)
		pen.rect(near - 1, -1, near + 2, 0, L.shoe)
	# Far arm, mostly hidden behind the body.
	match act:
		"hands_up":
			pen.line(Vector2(-2, top), Vector2(-2, -25 + b), far_sleeve)
			pen.rect(-2, -27 + b, -1, -26 + b, shade(skin, .8))
		"aim":
			pen.line(Vector2(-1, top + 1), Vector2(4, top + 2), far_sleeve)
	# Torso.
	pen.rect(-3, top, 2, bot, coat)
	pen.rect(-3, top + 1, -3, bot, L.dark)
	pen.rect(2, top + 1, 2, bot - 1, L.light)
	pen.rect(-3, bot, 2, bot, L.dark)
	pen.clear(-3, top)
	pen.clear(2, top)
	if L.strap:
		pen.line(Vector2(1, top), Vector2(-3, bot - 1), OUTLINE)
	# Head.
	var hy0 := -19.5 + b
	if L.hood:
		pen.ell(0, hy0, 4.8, 4.9, coat)
		pen.rect(-4, top, -1, top + 1, coat)
		pen.rect(-3, -22 + b, -3, -19 + b, L.light)
		pen.rect(-2, bot - 1, 1, bot - 1, L.light)
		for y in range(-22 + b, -14 + b):
			for x in range(1, 6):
				if pen.inside(x, y, 0, hy0, 4.8, 4.9):
					pen.dot(x, y, shade(coat, .34) if x < 3 or y < -21 + b or y > -16 + b else skin)
		pen.dot(4, -19 + b, EYE)
		pen.dot(-2, -23 + b, L.light)
	else:
		pen.ell(.5, hy0, 4.3, 4.6, L.hair)
		for y in range(-20 + b, -14 + b):
			for x in range(1, 6):
				if pen.inside(x, y, .5, hy0, 4.3, 4.6):
					pen.dot(x, y, skin)
		pen.dot(5, -18 + b, skin)
		pen.dot(3, -19 + b, EYE)
		pen.dot(-1, -19 + b, shade(skin, .85))
		pen.dot(-1, -23 + b, L.hair.lightened(.3))
		if L.cap != null:
			var cc: Color = L.cap
			for y in range(-25 + b, -20 + b):
				for x in range(-4, 6):
					if pen.inside(x, y, .5, hy0, 4.4, 4.7):
						pen.dot(x, y, cc)
			pen.rect(3, -21 + b, 6, -21 + b, shade(cc, .7))
			pen.dot(-1, -23 + b, cc.lightened(.3))
	# Near arm and whatever it holds.
	match act:
		"hands_up":
			pen.line(Vector2(-1, top + 1), Vector2(-1, -25 + b), sl)
			pen.rect(-1, -27 + b, 0, -26 + b, skin)
		"aim", "reach", "torch":
			pen.line(Vector2(-1, top + 1), Vector2(5, top + 2), sl)
			pen.rect(6, top + 1, 7, top + 2, skin)
			if act == "torch":
				pen.rect(8, top + 1, 10, top + 2, Color("4a4a56"))
				pen.rect(11, top + 1, 11, top + 2, Color("e8e4c8"))
		"phone":
			pen.line(Vector2(-1, top + 1), Vector2(1, -9 + b), sl)
			pen.line(Vector2(1, -9 + b), Vector2(3, -12 + b), sl)
			pen.rect(4, -13 + b, 4, -11 + b, skin)
			pen.rect(5, -14 + b, 5, -11 + b, Color("22222a"))
		"smoke":
			pen.line(Vector2(-1, top + 1), Vector2(1, -10 + b), sl)
			pen.line(Vector2(1, -10 + b), Vector2(3, -15 + b), sl)
			pen.rect(4, -17 + b, 4, -16 + b, skin)
		"talk":
			if gesture:
				pen.line(Vector2(-1, top + 1), Vector2(1, -9 + b), sl)
				pen.line(Vector2(1, -9 + b), Vector2(4, -11 + b), sl)
				pen.rect(5, -12 + b, 6, -11 + b, skin)
			else:
				pen.line(Vector2(-1, top + 1), Vector2(-.5, -9 + b), sl)
				pen.rect(-1, -8 + b, 0, -7 + b, skin)
		"carry":
			pen.line(Vector2(-1, top + 1), Vector2(2, -11 + b), sl)
			pen.rect(2, -12 + b, 3, -11 + b, skin)
		"swing":
			pen.line(Vector2(-1, top + 1), Vector2(5, top + 1), sl)
			pen.rect(6, top, 7, top + 1, skin)
		_:
			var hx := -2 * step
			pen.line(Vector2(-1, top + 1), Vector2(hx - .5, -9 + b), sl)
			pen.rect(hx - 1, -8 + b, hx, -7 + b, skin)
			if loot:
				pen.rect(hx - 2, -6 + b, hx + 1, -2, Color("2a2a34"))
				pen.rect(hx - 2, -6 + b, hx + 1, -6 + b, Color("3a3a46"))
	if L.umbrella != null:
		umbrella(pen, L.umbrella, 1., -21. + b)

static func extras_front(pen: Pen, L: Dictionary, act: String, front: bool, step: int, b: int, top: int, flags: int) -> void:
	if flags & 2 != 0:
		mask_front(pen, L, front, b)
	if flags & 8 != 0:
		if act == "swing":
			if front:
				pen.rect(-10, -13 + b, 9, -12 + b, BAT)
				pen.rect(-10, -13 + b, -8, -12 + b, BAT.lightened(.15))
				pen.rect(-1, -13 + b, 1, -12 + b, L.skin)
			else:
				pen.rect(-9, -27 + b, 10, -26 + b, BAT)
		elif act in ["", "walk"]:
			var hand := -8 + b + step
			var x := 7 if front else -8
			pen.rect(x, hand + 2, x + 1, -1, BAT)
			pen.rect(x, -2, x + 1, -1, BAT.lightened(.15))

static func mask_front(pen: Pen, L: Dictionary, front: bool, b: int) -> void:
	var m: Color = L.get("maskc", BANDANA)
	if not front:
		if not L.hood:
			pen.rect(0, -17 + b, 1, -16 + b, m)
		return
	if L.get("full", false):
		pen.rect(-2, -21 + b, 2, -15 + b, m)
		pen.rect(-3, -20 + b, 3, -16 + b, m)
		pen.rect(-3, -16 + b, 3, -16 + b, shade(m, .8))
		pen.rect(-2, -19 + b, -1, -18 + b, EYE)
		pen.rect(1, -19 + b, 2, -18 + b, EYE)
		pen.dot(-2, -19 + b, Color("fff2c8"))
		pen.dot(2, -19 + b, Color("fff2c8"))
		pen.dot(0, -17 + b, shade(m, .55))
	else:
		pen.rect(-3, -17 + b, 3, -15 + b, m)
		pen.dot(-1, -16 + b, m.lightened(.2))
		pen.dot(2, -15 + b, m.lightened(.2))

static func mask_side(pen: Pen, L: Dictionary, b: int) -> void:
	var m: Color = L.get("maskc", BANDANA)
	if L.get("full", false):
		pen.rect(2, -21 + b, 4, -15 + b, m)
		pen.rect(5, -19 + b, 5, -17 + b, m)
		pen.rect(3, -19 + b, 4, -18 + b, EYE)
		pen.dot(4, -19 + b, Color("fff2c8"))
	else:
		pen.rect(2, -18 + b, 5, -15 + b, m)
		pen.dot(5, -18 + b, m)

static func extras_side(pen: Pen, L: Dictionary, act: String, step: int, b: int, top: int, flags: int) -> void:
	if flags & 2 != 0:
		mask_side(pen, L, b)
	if flags & 8 != 0:
		if act == "swing":
			pen.line(Vector2(8, top), Vector2(13, top - 4), BAT)
		elif act in ["", "walk"]:
			var hx := -2 * step
			pen.line(Vector2(hx - 1, -9 + b), Vector2(hx - 5, -19 + b), BAT)

# Someone lying on the floor, head to the right.
static func paint_down(pen: Pen, L: Dictionary, flags: int) -> void:
	pen.rect(-12, -5, -5, -4, L.pants)
	pen.rect(-12, -2, -5, -1, shade(L.pants, .8))
	pen.rect(-14, -5, -13, -4, L.shoe)
	pen.rect(-14, -2, -13, -1, L.shoe)
	pen.rect(-5, -7, 3, 0, L.coat)
	pen.rect(-5, 0, 3, 0, L.dark)
	pen.rect(-4, -9, 2, -8, sleeve_of(L))
	pen.rect(3, -9, 4, -8, L.skin)
	pen.rect(-3, 1, 2, 2, shade(sleeve_of(L), .8))
	pen.rect(3, 1, 4, 2, shade(L.skin, .85))
	if L.hood:
		pen.ell(7.5, -3.5, 3.8, 3.8, L.coat)
		pen.ell(8., -3.5, 2.2, 2.4, L.skin)
	else:
		pen.ell(7.5, -3.5, 3.6, 3.6, L.hair)
		pen.ell(8.2, -3.5, 2.4, 2.5, L.skin)
	pen.dot(8, -5, EYE)
	pen.dot(8, -2, EYE)
	if flags & 2 != 0:
		pen.rect(9, -5, 10, -2, BANDANA)

static func umbrella(pen: Pen, col: Color, cx: float, cy: float) -> void:
	# The canopy seen from above: eight panels, darker on alternate ones.
	for y in range(floori(cy - 7.5), ceili(cy + 7.5) + 1):
		for x in range(floori(cx - 10.5), ceili(cx + 10.5) + 1):
			if not pen.inside(x, y, cx, cy, 10.5, 7.5):
				continue
			var f := Vector2((x - cx) / 10.5, (y - cy) / 7.5)
			var a := fposmod(f.angle() + PI / 8., TAU)
			var c := col if int(a / (TAU / 8.)) % 2 == 0 else shade(col, .74)
			if f.length() > .86:
				c = shade(c, .8)
			pen.dot(x, y, c)
	pen.dot(int(cx), int(cy), col.lightened(.5))

static func sprite(L: Dictionary, act: String, dir: int, frame: int, flags: int) -> ImageTexture:
	var key := "%d|%s|%d|%d|%d" % [L.id, act, dir, frame, flags]
	if cache.has(key):
		return cache[key]
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var d := dir
	if act == "down":
		d = 0 if dir != 2 else 2
	paint(Pen.new(img), L, act, 0 if d == 2 else d, frame, flags)
	if d == 2:
		img.flip_x()
	if flags & 4 != 0 and act != "down":
		# Crouched: the body drops three pixels over bent legs; the shoes stay put.
		var sq := Image.create(W, H, false, Image.FORMAT_RGBA8)
		for j in H:
			for i in W:
				var src := j - 3 if j <= FY - 2 else j
				if src >= 0:
					sq.set_pixel(i, j, img.get_pixel(i, src))
		img = sq
	var out := img.duplicate()
	for j in H:
		for i in W:
			if img.get_pixel(i, j).a > 0.:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(i, j) + o
				if q.x >= 0 and q.y >= 0 and q.x < W and q.y < H and img.get_pixelv(q).a > 0.:
					out.set_pixel(i, j, OUTLINE)
					break
	var tex := ImageTexture.create_from_image(out)
	cache[key] = tex
	# A white silhouette of the same frame, so fill light lands on the figure and not around it.
	var m := out.duplicate()
	for j in H:
		for i in W:
			if m.get_pixel(i, j).a > 0.:
				m.set_pixel(i, j, Color.WHITE)
	cache[key + "|m"] = ImageTexture.create_from_image(m)
	return tex

static func flags_of(p: Dictionary) -> int:
	var f := 1 if p.loot else 0
	if p.get("mask", false):
		f |= 2
	if p.get("crouch", false):
		f |= 4
	if p.get("weapon", "") == "bat":
		f |= 8
	return f

# Picks one of four facings, holding the current one until the heading is well past the diagonal.
static func facing(p: Dictionary) -> int:
	var cur: int = p.get("dir", 1)
	if absf(angle_difference(p.face, cur * PI / 2.)) < deg_to_rad(52.):
		return cur
	var d := posmod(roundi(p.face / (PI / 2.)), 4)
	p.dir = d
	return d

static func frame_of(p: Dictionary) -> int:
	if p.act == "talk":
		return int(p.act_t * 2.5) % 4
	if p.speed_now > .15:
		return int(fposmod(p.phase, TAU) / (TAU / 4.)) % 4
	return 0

static func origin(p: Dictionary) -> Vector2:
	return (p.pos * PX).round() - Vector2(FX, FY - LIFT)

static func texture(p: Dictionary) -> ImageTexture:
	return sprite(p.look, p.act, facing(p), frame_of(p), flags_of(p))

static func draw(c: CanvasItem, p: Dictionary, t: float) -> void:
	var o := origin(p)
	if p.act == "hands_up":
		o.x += roundf(sin(t * 36.) * .6)
	elif p.speed_now < .15 and p.act != "down":
		# Subtle alive breathing micro-bob on idle figures.
		if sin(t * 2.4 + float(p.look.id) * 1.7) > .65:
			o.y += 1.0
	c.draw_texture(texture(p), o)

static func draw_fill(c: CanvasItem, p: Dictionary, col: Color) -> void:
	var tex := texture(p)
	var key := "%d|%s|%d|%d|%d|m" % [p.look.id, p.act, facing(p), frame_of(p), flags_of(p)]
	c.draw_texture(cache.get(key, tex), origin(p), col)

static func draw_occluder(c: CanvasItem, p: Dictionary) -> void:
	c.draw_texture(texture(p), origin(p), Color.BLACK)

static func draw_shadow(c: CanvasItem, p: Dictionary) -> void:
	var feet: Vector2 = (p.pos * PX).round() + Vector2(0, LIFT - 1)
	var big: bool = p.look.umbrella != null or p.act == "down"
	c.draw_set_transform(feet + Vector2(1, -2 if p.act == "down" else 0), 0.0, Vector2(1.0, .42))
	c.draw_circle(Vector2.ZERO, 12. if big else 7., Color(0, 0, 0, .42))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

static func draw_shadow_at(c: CanvasItem, p: Dictionary, base: Vector2) -> void:
	var feet: Vector2 = base + (p.pos * PX).round() + Vector2(0, LIFT - 1)
	c.draw_set_transform(feet + Vector2(1, -2 if p.act == "down" else 0), 0.0, Vector2(1.0, .42))
	c.draw_circle(Vector2.ZERO, 12. if p.act == "down" else 7., Color(0, 0, 0, .42))
	c.draw_set_transform(base)

# Where a held phone or torch sits, in world pixels, for lights drawn in other passes.
static func item_point(p: Dictionary, item: String) -> Vector2:
	var d := facing(p)
	var b := 1 if frame_of(p) % 2 == 1 else 0
	var o: Vector2
	match d:
		1:
			o = {"phone": Vector2(0, -11 + b), "torch": Vector2(2.5, -5 + b), "smoke": Vector2(3, -16)}[item]
		3:
			o = {"phone": Vector2(0, -24 + b), "torch": Vector2(2.5, -28 + b), "smoke": Vector2(1, -24)}[item]
		_:
			o = {"phone": Vector2(5, -12 + b), "torch": Vector2(11, -13 + b), "smoke": Vector2(6, -17)}[item]
			if d == 2:
				o.x = -o.x
	if p.get("crouch", false):
		o.y += 3
	return (p.pos * PX).round() + o + Vector2(0, LIFT)

static func draw_cat(c: CanvasItem, p: Dictionary, t: float) -> void:
	var pos: Vector2 = (p.pos * PX).round()
	c.draw_set_transform(pos, snappedf(p.face, PI / 8.))
	var col: Color = p.look.coat
	var sway := sin(t * (9. if p.speed_now > .1 else 2.)) * 2.
	c.draw_line(Vector2(-4, 0), Vector2(-7, sway), OUTLINE, 3.)
	c.draw_line(Vector2(-4, 0), Vector2(-7, sway), col, 1.)
	c.draw_rect(Rect2(-5, -2.5, 8, 5), OUTLINE)
	c.draw_rect(Rect2(-4, -1.5, 6, 3), col)
	c.draw_circle(Vector2(3.5, 0), 2.6, OUTLINE)
	c.draw_circle(Vector2(3.5, 0), 1.8, col)
	c.draw_rect(Rect2(3, -3, 1, 1), col)
	c.draw_rect(Rect2(3, 2, 1, 1), col)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

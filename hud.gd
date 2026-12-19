extends CanvasLayer
# Everything flat: prompts, the weapon wheel, the job board, gear, payout. Drawn at the world's pixel
# size. Buttons are rebuilt every frame while drawing; a click looks for the one under the mouse.
const D = preload("res://defs.gd")
const F = preload("res://font.gd")
const PX := 24.
const INK := Color("0d0915")
const PLATE := Color("1b1630")
const EDGE := Color("4a3f6e")
const TEXT := Color("e8e2f4")
const DIM := Color("8f86ac")
const GOLD := Color("f2c14e")
const PINK := Color("ff5aa8")
const CYAN := Color("6fe0ea")
const GREEN := Color("8fe08a")
const RED := Color("ff6a6a")

var g
var c: Node2D
var red := 0.
var way_pop: Array = []      # [text, age, have, of]
var pops: Array = []
var buttons: Array = []
var m := Vector2.ZERO        # mouse in HUD pixels
var W := 640.
var H := 288.
var t := 0.
var bag_show := 0.
var sel := 0
var typed := ""
var thumbs := {}
var logo := []
var atlas: Texture2D
var count := 0.
var page := ""

class Canvas extends Node2D:
	var h
	func _draw() -> void:
		h.paint()

func _ready() -> void:
	layer = 5
	c = Canvas.new()
	c.h = self
	add_child(c)
	atlas = load("res://assets/atlas.png")
	logo = [load("res://assets/logo.png"), load("res://assets/logo_off.png")]
	for k in D.JOBS:
		thumbs[k] = load("res://assets/%s_thumb.png" % k)

func _process(dt: float) -> void:
	t += dt
	red = maxf(0., red - dt * 2.2)
	for p in pops:
		p.age += dt
	pops = pops.filter(func(p): return p.age < 1.1)
	if not way_pop.is_empty():
		way_pop[1] += dt
		if way_pop[1] > 3.6:
			way_pop = []
	var s: float = g.view.scale_px
	c.scale = Vector2(s, s)
	W = ceilf(get_window().size.x / s)
	H = ceilf(get_window().size.y / s)
	m = get_window().get_mouse_position() / s
	bag_show = lerpf(bag_show, g.local().bag, minf(1., dt * 12.))
	var want := Input.MOUSE_MODE_HIDDEN
	if get_window().has_focus() and g.save.get("grab", true) and g.menu == "" and g.over == "":
		want = Input.MOUSE_MODE_CONFINED_HIDDEN
	if Input.mouse_mode != want:
		Input.mouse_mode = want
	if g.over == "paid":
		count = minf(1., count + dt * .55)
	else:
		count = 0.
	c.queue_redraw()

func fresh() -> void:
	way_pop = []
	pops.clear()
	bag_show = 0.
	red = 0.

# Text on its own strip, for anything that has to be read over a busy shop floor.
func strip(centre: Vector2, txt: String, col := TEXT, a := 1.) -> void:
	var w := F.width(txt) + 10.
	c.draw_rect(Rect2((centre - Vector2(w / 2., 5.)).round(), Vector2(w, 11)), Color(INK, .8 * a))
	F.centred(c, centre.round() + Vector2(0, .5), txt, Color(col, col.a * a), 1, false)

func tag(at: Vector2, txt: String, col: Color) -> void:
	var w := F.width(txt) + 8.
	c.draw_rect(Rect2(at + Vector2(4 - w, -3), Vector2(w, 11)), Color(INK, .7))
	right(at, txt, col)

func tell(o: Vector2, ch: String, col: Color) -> void:
	var w := F.width(ch, 2) + 6.
	c.draw_rect(Rect2((o - Vector2(w / 2., 8)).round(), Vector2(w, 16)), INK)
	F.draw(c, (o - Vector2(w / 2. - 3., 5)).round(), ch, col, 2, false)

func gain(v: float, pos: Vector2) -> void:
	for p in pops:
		if p.age < .25:
			p.v += v
			return
	pops.append({"v": v, "pos": pos, "age": 0.})

# ---------------------------------------------------------------- small parts
func at(world: Vector2) -> Vector2:
	var v = g.view
	return ((world * PX - v.origin) * v.scale_px + v.scr_off) / v.scale_px

func plate(r: Rect2, col := PLATE, edge := EDGE) -> void:
	r = Rect2(r.position.round(), r.size.round())
	c.draw_rect(Rect2(r.position + Vector2(2, 2), r.size), Color(0, 0, 0, .45))
	c.draw_rect(r, INK)
	c.draw_rect(r.grow(-1), edge)
	c.draw_rect(r.grow(-2), col)

func icon(k: String, pos: Vector2, mod := Color.WHITE, s := 1.) -> void:
	var q: Array = g.world.meta[k]
	c.draw_texture_rect_region(atlas, Rect2((pos - Vector2(q[2], q[3]) * s * .5).round(), Vector2(q[2], q[3]) * s), Rect2(q[0], q[1], q[2], q[3]), mod)

func button(r: Rect2, label: String, fn: Callable, on := true, sub := "", col := TEXT) -> bool:
	var hot: bool = on and r.has_point(m)
	plate(r, Color("33285a") if hot else PLATE, PINK if hot else EDGE)
	F.draw(c, r.position + (Vector2((r.size.x - F.width(label)) / 2., r.size.y / 2. - 2.5) if sub == "" else Vector2(7, 6)), label, (Color.WHITE if hot else col) if on else Color("5c5478"))
	if sub != "":
		F.draw(c, r.position + Vector2(7, 15), sub, DIM if on else Color("4a4262"))
	if on:
		buttons.append([r, fn])
	return hot

func right(pos: Vector2, txt: String, col := TEXT, s := 1) -> void:
	F.draw(c, pos - Vector2(F.width(txt, s), 0), txt, col, s)

func clock(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]

# ---------------------------------------------------------------- input
func click(b: int) -> bool:
	if b != MOUSE_BUTTON_LEFT:
		return g.menu != "" or g.over != ""
	for k in range(buttons.size() - 1, -1, -1):
		if buttons[k][0].has_point(m):
			g.snd("ui", Vector2.ZERO, .7, true)
			buttons[k][1].call()
			return true
	return g.menu != "" or g.over != ""

func key(k: int) -> bool:
	if g.menu == "title":
		if k == KEY_ESCAPE:
			get_tree().quit()
		else:
			g.menu = ""
			g.snd("uiok", Vector2.ZERO, .8, true)
		return true
	if g.menu == "radio" and page == "join":
		if k == KEY_BACKSPACE:
			typed = typed.left(-1)
		elif k == KEY_PERIOD or k == KEY_KP_PERIOD:
			typed += "."
		elif k >= KEY_0 and k <= KEY_9:
			typed += str(k - KEY_0)
		elif k >= KEY_KP_0 and k <= KEY_KP_9:
			typed += str(k - KEY_KP_0)
		elif k == KEY_V and Input.is_key_pressed(KEY_CTRL):
			typed = DisplayServer.clipboard_get().strip_edges().left(40)
		elif k == KEY_ENTER:
			join_typed()
		elif k == KEY_ESCAPE:
			page = ""
		return true
	if k == KEY_ESCAPE:
		if g.over != "":
			return false
		g.menu = "pause" if g.menu == "" else ""
		page = ""
		g.store()
		g.snd("ui", Vector2.ZERO, .6, true)
		return true
	if g.menu != "":
		if k == KEY_E and g.menu != "pause":
			g.menu = ""
		return true
	return false

func join_typed() -> void:
	var s := typed.strip_edges()
	if s.length() > 12 and s.is_valid_int():
		g.net.join_steam(int(s))
	elif s != "":
		g.net.join_enet(s)
	page = ""

# ---------------------------------------------------------------- painting
func paint() -> void:
	buttons.clear()
	if g.world == null:
		return
	if g.menu == "title":
		title()
	elif g.over != "":
		ending()
	else:
		if g.menu == "":
			play()
		else:
			c.draw_rect(Rect2(0, 0, W, H), Color(.03, .02, .06, .55))
			match g.menu:
				"board": board()
				"rack": rack()
				"coat": swatches("CHANGE COAT", D.COATS, "coat")
				"masks": swatches("PICK A MASK", D.MASKS, "mask")
				"records": records()
				"radio": radio()
				"pause": pause()
	if not (g.menu == "" and g.over == "" and g.scene == "job" and Input.is_physical_key_pressed(KEY_TAB)):
		toasts()
	if g.fade > 0.:
		c.draw_rect(Rect2(0, 0, W, H), Color(.03, .02, .06, g.fade))
	cursor()

func toasts() -> void:
	var y := H - 62.
	for k in range(g.toast_list.size() - 1, -1, -1):
		var x: Dictionary = g.toast_list[k]
		var a := clampf(4.5 - x.age, 0., 1.) * clampf(x.age * 8., 0., 1.)
		var w := F.width(x.t) + 10.
		c.draw_rect(Rect2(roundf(W / 2. - w / 2.), y - 3, w, 11), Color(INK, .72 * a))
		F.centred(c, Vector2(W / 2., y + 2.5), x.t, Color(x.col, a))
		y -= 13.

func cursor() -> void:
	var p: Dictionary = g.local()
	if g.menu != "" or g.over != "" or g.wheel or p.dead:
		if not g.wheel:
			for k in [[0, 0, 1, 7], [1, 1, 1, 5], [2, 2, 1, 4], [3, 3, 1, 2]]:
				c.draw_rect(Rect2(m.round() + Vector2(k[0] + 1, k[1] + 1), Vector2(k[2], k[3])), INK)
				c.draw_rect(Rect2(m.round() + Vector2(k[0], k[1]), Vector2(k[2], k[3])), Color.WHITE)
		return
	var d: Dictionary = D.WEAPONS[p.w]
	var q := m.round()
	var gun: bool = d.has("mag")
	var s := 3.
	if gun:
		var dist: float = p.pos.distance_to(g.mouse) * PX
		s = clampf(dist * tan(deg_to_rad(g.combat.spread_of(p, d))), 3., 60.)
	var col := Color.WHITE if not gun or p.ammo[p.w][0] > 0 else RED
	for k in 4:
		var dir := Vector2.from_angle(k * PI / 2.)
		var a := (q + dir * s).round()
		var b := (q + dir * (s + (3. if gun else 1.))).round()
		c.draw_line(a + Vector2(1, 1), b + Vector2(1, 1), Color(INK, .8), 1.)
		c.draw_line(a, b, col, 1.)
	c.draw_rect(Rect2(q, Vector2.ONE), col)
	if p.reload > 0.:
		var u: float = 1. - p.reload / d.reload
		c.draw_rect(Rect2(q + Vector2(-9, 9), Vector2(19, 4)), INK)
		c.draw_rect(Rect2(q + Vector2(-8, 10), Vector2(17. * u, 2)), GOLD)

func play() -> void:
	var p: Dictionary = g.local()
	if Input.is_physical_key_pressed(KEY_TAB) and g.scene == "job" and not g.wheel:
		c.draw_rect(Rect2(0, 0, W, H), Color(.03, .02, .06, .35))
		card()
		return
	people_marks()
	for q in g.npcs.talk:
		var n: Dictionary = g.npcs.by_id(q)
		if n.is_empty() or n.get("vis", 0.) < .3:
			continue
		var s: Dictionary = g.npcs.talk[q]
		var o := at(n.rpos) + Vector2(0, -50)
		var w := F.width(s.txt) + 8.
		c.draw_rect(Rect2((o - Vector2(w / 2., 5)).round(), Vector2(w, 11)), Color(INK, .82 * minf(1., s.t * 3.)))
		F.centred(c, o + Vector2(0, .5), s.txt, Color(s.col, minf(1., s.t * 3.)), 1, false)
	if g.scene == "job":
		job_hud(p)
	else:
		den_hud()
	for q in pops:
		var o := at(q.pos) + Vector2(0, -20 - q.age * 22.)
		F.centred(c, o, "+" + D.money(q.v), Color(GREEN, clampf((1.1 - q.age) * 3., 0., 1.)))
	if not way_pop.is_empty() and not g.wheel:
		var a: float = clampf(way_pop[1] * 6., 0., 1.) * clampf((3.6 - way_pop[1]) * 3., 0., 1.)
		var head := "NEW WAY  %d/%d" % [way_pop[2], way_pop[3]]
		var w := F.width(head) + F.width(way_pop[0]) + 24.
		var r := Rect2(roundf(W / 2. - w / 2.), 38. - roundf((1. - a) * 10.), w, 15)
		c.draw_rect(r, Color(INK, .92 * a))
		c.draw_rect(Rect2(r.position, Vector2(F.width(head) + 10., 15)), Color(GOLD, a))
		F.draw(c, r.position + Vector2(5, 5), head, Color(INK, a), 1, false)
		F.draw(c, r.position + Vector2(F.width(head) + 17., 5), way_pop[0], Color(TEXT, a), 1, false)
	prompt(p)
	if g.wheel:
		wheel(p)
	for q in g.players:
		if q.slot != p.slot:
			var o := at(q.rpos if q.has("rpos") else q.pos) + Vector2(0, -42)
			F.centred(c, o, q.name if not q.dead else q.name + " IS DOWN", CYAN if not q.dead else RED)

func people_marks() -> void:
	for n in g.npcs.list:
		if n.get("vis", 0.) < .4 or not n.has("rpos"):
			continue
		var o := at(n.rpos) + Vector2(0, -40)
		if g.npcs.talk.has(n.id):
			continue
		if n.state in ["fight", "startle"]:
			tell(o, "!", RED)
		elif n.state == "look":
			tell(o, "?", GOLD)
		elif n.state == "call":
			tell(o, "911", RED if fmod(t, .4) < .2 else Color.WHITE)
		elif n.alert > .08 and n.state == "calm":
			c.draw_rect(Rect2((o + Vector2(-6, 2)).round(), Vector2(13, 3)), INK)
			c.draw_rect(Rect2((o + Vector2(-5, 3)).round(), Vector2(11. * minf(1., n.alert), 1)), GOLD.lerp(RED, n.alert))

func job_hud(p: Dictionary) -> void:
	# health and what is in your hands
	var y := H - 26.
	plate(Rect2(8, y - 6, 92, 24))
	var d: Dictionary = D.WEAPONS[p.w]
	icon(d.icon if p.heavy == "" else "p_bar", Vector2(30, y + 6))
	if p.heavy != "":
		F.draw(c, Vector2(52, y + 3), "HANDS FULL", GOLD)
	elif d.has("mag"):
		var a: Array = p.ammo[p.w]
		F.draw(c, Vector2(52, y), str(a[0]), RED if a[0] == 0 else TEXT, 2)
		F.draw(c, Vector2(52 + F.width(str(a[0]), 2) + 4, y + 5), "/" + str(a[1]), DIM)
	elif d.get("gadget", false):
		F.draw(c, Vector2(52, y), "X" + str(p.gad[p.w]), TEXT, 2)
	else:
		F.draw(c, Vector2(52, y + 3), "INNOCENT" if p.w == "hands" and not p.mask else d.name.split(" ")[-1], DIM)
	for k in p.max_hp:
		var q := Vector2(10 + k * 11, y - 17)
		var col: Color = (RED if k < 3 else CYAN) if k < p.hp else Color("3a3050")
		for r in [[1, 0, 2, 1], [5, 0, 2, 1], [0, 1, 8, 2], [1, 3, 6, 1], [2, 4, 4, 1], [3, 5, 2, 1]]:
			c.draw_rect(Rect2(q + Vector2(r[0], r[1]) + Vector2(1, 1), Vector2(r[2], r[3])), INK)
		for r in [[1, 0, 2, 1], [5, 0, 2, 1], [0, 1, 8, 2], [1, 3, 6, 1], [2, 4, 4, 1], [3, 5, 2, 1]]:
			c.draw_rect(Rect2(q + Vector2(r[0], r[1]), Vector2(r[2], r[3])), col)
	var tags := []
	if p.mask: tags.append(["MASK", PINK])
	if p.uniform: tags.append(["UNIFORM", GREEN])
	if p.crouch: tags.append(["LOW", CYAN])
	if not p.keys.is_empty(): tags.append(["KEYS", GOLD])
	if g.known.has("code"): tags.append(["CODE", GOLD])
	var x := 106.
	for q in tags:
		var w := F.width(q[0]) + 6.
		c.draw_rect(Rect2(x, y + 7, w, 9), Color(INK, .8))
		F.draw(c, Vector2(x + 3, y + 9), q[0], q[1])
		x += w + 3.
	# money
	var bw := maxf(F.width(D.money(bag_show), 2) + 18., 70.)
	plate(Rect2(W - bw - 8, y - 6, bw, 24))
	right(Vector2(W - 16, y), D.money(bag_show), GREEN if p.bag > 0. else DIM, 2)
	tag(Vector2(W - 10, y - 15), "ON YOU" + ("" if g.stash <= 0. else "   IN THE CAR " + D.money(g.stash)), DIM)
	if p.bag_w > 14.:
		right(Vector2(W - 10, y - 23), "HEAVY BAG, SLOWER", GOLD)
	# clock and trouble
	right(Vector2(W - 10, 10), clock(g.job_t), TEXT)
	if g.police_t >= 0. and g.wave == 0:
		var s := ceili(g.police_t)
		var beat: bool = fmod(g.police_t, 1.) > .75 and g.police_t < 10.
		plate(Rect2(W / 2. - 52, 8, 104, 25), Color("4a1428") if beat else Color("2a1020"), RED)
		F.centred(c, Vector2(W / 2., 15), "POLICE IN" if not g.world.fire else "SIRENS IN", Color("ffb0a8"))
		F.centred(c, Vector2(W / 2., 25), clock(s), Color.WHITE, 2)
	elif g.wave > 0:
		var a := fmod(t * 3., 1.) < .5
		c.draw_rect(Rect2(W / 2. - 46, 9, 92, 12), Color("8a1830") if a else Color("183a8a"))
		F.centred(c, Vector2(W / 2., 15), "GET TO THE CAR", Color.WHITE)
	elif g.heat == 1:
		strip(Vector2(W / 2., 14), "THEY'VE SEEN YOU. NO CALL YET.", GOLD)
	if g.heat > 0 or g.stash + p.bag > 0.:
		arrow(g.exit_rect().get_center(), GOLD)
	if g.job_t < 7. and g.over == "":
		var a := clampf(minf(g.job_t * 3., (7. - g.job_t)), 0., 1.)
		F.centred(c, Vector2(W / 2., H * .22), D.JOBS[g.world.name].name, Color(1, 1, 1, a), 4)
		strip(Vector2(W / 2., H * .22 + 20), D.JOBS[g.world.name].kind, Color(GOLD), a)
	if int(g.save.runs) < 4 and g.job_t < 20. and not g.wheel:
		var a := clampf(20. - g.job_t, 0., 1.)
		var y0 := 8.
		for q in [["Q", "WHEEL"], ["V", "MASK"], ["C", "GET LOW"], ["SPACE", "DIVE, VAULT"], ["RMB", "AIM"], ["TAB", "THE PLAN"]]:
			var kw := F.width(q[0]) + 6.
			c.draw_rect(Rect2(8, y0, kw + F.width(q[1]) + 9., 11), Color(INK, .8 * a))
			c.draw_rect(Rect2(9, y0 + 1, kw, 9), Color(GOLD, a))
			F.draw(c, Vector2(12, y0 + 3), q[0], Color(INK, a), 1, false)
			F.draw(c, Vector2(9 + kw + 4., y0 + 3), q[1], Color(TEXT, a), 1, false)
			y0 += 13.

func arrow(pos: Vector2, col: Color) -> void:
	var o := at(pos)
	var pad := 22.
	if Rect2(pad, pad, W - pad * 2., H - pad * 2.).has_point(o):
		return
	var ctr := Vector2(W, H) / 2.
	var d := (o - ctr).normalized()
	var k := minf(absf((W / 2. - pad) / d.x) if d.x != 0. else INF, absf((H / 2. - pad) / d.y) if d.y != 0. else INF)
	var q := ctr + d * k
	# stay clear of the weapon and money boxes in the bottom corners
	if q.y > H - 46. and absf(q.x - W / 2.) > W / 2. - 112.:
		q.y = H - 58.
	var s := d.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([q + d * 8., q - d * 4. + s * 7., q - d * 4. - s * 7.]), INK)
	c.draw_colored_polygon(PackedVector2Array([q + d * 6., q - d * 3. + s * 5., q - d * 3. - s * 5.]), col)
	strip(q - d * 15., "CAR", col)

func prompt(p: Dictionary) -> void:
	var tg: Dictionary = g.uses.target
	if tg.is_empty() or p.dead or g.wheel:
		return
	var o := at(tg.pos) + Vector2(0, 12)
	# never sit on top of the person you are steering
	var mine := at(p.rpos if p.has("rpos") else p.pos)
	var widest := 0.
	for op in tg.opts:
		widest = maxf(widest, F.width(op[1]) + 19.)
	var box := Rect2(o.x - widest / 2., o.y, widest, 13. * mini(2, tg.opts.size()))
	if box.intersects(Rect2(mine + Vector2(-9, -28), Vector2(18, 32))):
		o.y = mine.y + 8. if tg.pos.y >= p.pos.y - .3 or at(tg.pos).y > mine.y - 50. else mine.y - 44.
	var y := o.y
	for k in mini(2, tg.opts.size()):
		var op: Array = tg.opts[k]
		var w := F.width(op[1]) + (19. if op[0] != "" else 8.)
		var r := Rect2(roundf(clampf(o.x - w / 2., 4., W - w - 4.)), roundf(y), w, 11)
		c.draw_rect(r, Color(INK, .88))
		if op[0] != "":
			var busy: bool = p.use_t > 0. and p.use_txt == op[1]
			if busy:
				c.draw_rect(Rect2(r.position + Vector2(0, 0), Vector2(w * clampf(p.use_t / maxf(.01, p.use_need), 0., 1.), 11)), Color("6a2f78"))
			c.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(8, 7)), GOLD)
			F.draw(c, r.position + Vector2(4, 3), "E" if k == 0 else "F", INK, 1, false)
			F.draw(c, r.position + Vector2(14, 3), op[1], Color.WHITE if not op[3] or g.scene == "den" else Color("ffd0c0"))
		else:
			F.draw(c, r.position + Vector2(4, 3), op[1], DIM)
		y += 13.

func wheel(p: Dictionary) -> void:
	var ctr := Vector2(W, H) / 2.
	var n := D.WHEEL.size()
	var pick: int = g.wheel_pick()
	var r0 := 29.
	var r1 := minf(96., H * .345)
	ctr.y -= 12.
	c.draw_circle(ctr, r1 + 3., Color(INK, .82))
	for k in n:
		var w: String = D.WHEEL[k]
		var a0 := -PI / 2. + (k - .5) * TAU / n + .025
		var a1 := a0 + TAU / n - .05
		var have: bool = g.combat.has(p, w)
		var hot := k == pick
		var pts := PackedVector2Array()
		var out := r1 + (5. if hot else 0.)
		for q in 9:
			pts.append(ctr + Vector2.from_angle(lerpf(a0, a1, q / 8.)) * out)
		for q in 9:
			pts.append(ctr + Vector2.from_angle(lerpf(a1, a0, q / 8.)) * r0)
		var col := Color("2a2148") if have else Color("171226")
		if hot:
			col = Color("a03a80") if have else Color("3a2438")
		elif w == p.w:
			col = Color("3d3a72")
		c.draw_colored_polygon(pts, col)
		var mid := ctr + Vector2.from_angle((a0 + a1) / 2.) * (r0 + r1) * .56
		icon(D.WEAPONS[w].icon, mid, Color.WHITE if have else Color(.62, .56, .80))
		if have and p.ammo.has(w):
			F.centred(c, mid + Vector2(0, 13), "%d/%d" % p.ammo[w], Color.WHITE if hot else TEXT)
		elif have and D.WEAPONS[w].get("gadget", false):
			F.centred(c, mid + Vector2(0, 13), "X%d" % p.gad[w], Color.WHITE if hot else TEXT)
	c.draw_circle(ctr, r0 - 3., Color("3a2f66") if pick < 0 else Color("1b1630"))
	icon("i_hands", ctr + Vector2(0, -3), Color.WHITE if pick < 0 else Color(.5, .5, .6))
	F.centred(c, ctr + Vector2(0, 10), "HANDS", TEXT if pick < 0 else DIM)
	if pick >= 0:
		c.draw_line(ctr + g.wheel_v.normalized() * (r0 - 3.), ctr + g.wheel_v.normalized() * (r0 + 4.), GOLD, 2.)
	var w: String = D.WHEEL[pick] if pick >= 0 else "hands"
	var ow: bool = g.combat.has(p, w)
	var nm: String = D.WEAPONS[w].name if ow else D.WEAPONS[w].name + (" - NOT ON YOU" if D.WEAPONS[w].get("gadget", false) else " - NOT YOURS YET")
	var pw := maxf(F.width(nm, 2), F.width(D.WEAPONS[w].about)) + 20.
	c.draw_rect(Rect2(roundf(ctr.x - pw / 2.), roundf(ctr.y + r1 + 8), roundf(pw), 27), Color(INK, .88))
	F.centred(c, ctr + Vector2(0, r1 + 16), nm, TEXT if ow else DIM, 2)
	F.centred(c, ctr + Vector2(0, r1 + 28), D.WEAPONS[w].about, DIM if ow else Color("6a6286"))

func card() -> void:
	var j: Dictionary = D.JOBS[g.world.name]
	var found: Array = g.save.ways.get(g.world.name, [])
	var r := Rect2(W / 2. - 190, 14, 380, H - 34)
	plate(r)
	F.draw(c, r.position + Vector2(12, 10), j.name, GOLD, 2)
	right(Vector2(r.end.x - 12, r.position.y + 12), j.kind, DIM)
	var th: Texture2D = thumbs[g.world.name]
	var ts := Vector2(th.get_size())
	var o := r.position + Vector2(12, 28)
	c.draw_rect(Rect2(o - Vector2.ONE, ts + Vector2(2, 2)), INK)
	c.draw_texture(th, o)
	var sc: float = ts.x / g.world.size.x
	var top := 3.
	var mark := func(w: Vector2, col: Color) -> void:
		c.draw_rect(Rect2((o + (w - Vector2(0, top)) * sc - Vector2(2, 2)).round(), Vector2(4, 4)), INK)
		c.draw_rect(Rect2((o + (w - Vector2(0, top)) * sc - Vector2(1, 1)).round(), Vector2(2, 2)), col)
	mark.call(g.exit_rect().get_center(), GOLD)
	for q in g.players:
		mark.call(q.pos, CYAN)
	var y := o.y + ts.y + 10.
	for l in j.brief:
		for s in F.wrap(l, int(ts.x) + 4):
			F.draw(c, Vector2(o.x, y), s, TEXT)
			y += 8.
		y += 3.
	var x := o.x + ts.x + 14.
	y = o.y
	F.draw(c, Vector2(x, y), "WAYS FOUND  %d OF %d" % [found.size(), j.ways.size()], GOLD)
	y += 10.
	var bx := x
	for k in j.ways:
		c.draw_rect(Rect2(bx, y, 7, 4), GREEN if g.ways.has(k) else (GOLD if k in found else Color("3a3056")))
		bx += 9.
	y += 11.
	for k in j.ways:
		if k in found:
			F.draw(c, Vector2(x, y), j.ways[k], GREEN if g.ways.has(k) else TEXT)
			y += 9.
	if found.size() < j.ways.size():
		F.draw(c, Vector2(x, y + 2), "%d MORE. TRY THINGS." % (j.ways.size() - found.size()), DIM)
	F.draw(c, Vector2(x, r.end.y - 34), "OUT INSIDE %s PAYS 15%% MORE." % clock(j.par), DIM)
	F.draw(c, Vector2(x, r.end.y - 25), "NOBODY NOTICING PAYS 25%.", DIM)
	F.draw(c, Vector2(x, r.end.y - 16), "DYING LOSES THE BAG AND THE GEAR.", DIM)

func den_hud() -> void:
	right(Vector2(W - 12, 12), D.money(g.save.bank), GREEN, 2)
	tag(Vector2(W - 12, 27), "IN THE BANK", DIM)
	if int(g.save.runs) < 3:
		strip(Vector2(W / 2., 14), "PICK A JOB AT THE MAP. THE RANGE IS OUT BACK.", TEXT)
	var p: Dictionary = g.local()
	var d: Dictionary = D.WEAPONS[p.w]
	plate(Rect2(8, H - 32, 92, 24))
	icon(d.icon, Vector2(30, H - 20))
	if d.has("mag"):
		F.draw(c, Vector2(52, H - 25), str(p.ammo[p.w][0]), TEXT, 2)
		F.draw(c, Vector2(76, H - 20), "FREE", DIM)
	else:
		F.draw(c, Vector2(52, H - 23), d.name.split(" ")[-1], DIM)
	if int(g.save.runs) < 3:
		strip(Vector2(172, H - 16), "HOLD Q, FLICK, LET GO", DIM)
	if g.net.is_coop():
		F.draw(c, Vector2(12, 38), g.net.status, CYAN)

# ---------------------------------------------------------------- menus
func title() -> void:
	c.draw_rect(Rect2(0, 0, W, H), Color(.03, .02, .06, .55))
	var on := sin(t * 13.) * sin(t * 3.1) < .90
	var sz := Vector2(logo[0].get_size())
	c.draw_texture(logo[0 if on else 1], (Vector2(W / 2., H * .36) - sz / 2.).round())
	if fmod(t, 1.2) < .85:
		F.centred(c, Vector2(W / 2., H * .66), "PRESS ANY KEY", TEXT, 2)
	F.centred(c, Vector2(W / 2., H - 12), "ESC QUIT    F11 WINDOW    %s" % g.net.VERSION, DIM)
	buttons.append([Rect2(0, 0, W, H), func(): key(KEY_SPACE)])

func close_button(r: Rect2) -> void:
	button(Rect2(r.end.x - 48, r.end.y - 21, 40, 14), "CLOSE", func(): g.menu = "")

func board() -> void:
	var cw := 176.
	var r := Rect2(roundf(W / 2. - 236), maxf(4., H / 2. - 132), 472, 264)
	plate(r)
	F.draw(c, r.position + Vector2(12, 10), "PICK A JOB", GOLD, 2)
	right(Vector2(r.end.x - 12, r.position.y + 12), D.money(g.save.bank), GREEN)
	var x := r.position.x + 10.
	for k in D.JOBS:
		var j: Dictionary = D.JOBS[k]
		var q := Rect2(x, r.position.y + 28, cw, 206)
		var host: bool = not g.net.is_client()
		var hot := host and q.has_point(m)
		plate(q, Color("2c2350") if hot else Color("221b3c"), PINK if hot else EDGE)
		var th: Texture2D = thumbs[k]
		c.draw_texture_rect_region(th, Rect2(q.position + Vector2(roundf((cw - th.get_width()) / 2.), 6), Vector2(th.get_width(), 92)), Rect2(0, th.get_height() - 94, th.get_width(), 92))
		var y := q.position.y + 104.
		F.draw(c, Vector2(x + 7, y), j.name, Color.WHITE, 2)
		for s in 3:
			c.draw_rect(Rect2(x + cw - 12 - s * 7, y + 2, 5, 5), PINK if 2 - s < j.stars else Color("3a3056"))
		y += 14.
		F.draw(c, Vector2(x + 7, y), j.kind, DIM)
		right(Vector2(x + cw - 7, y), j.guess, GREEN)
		y += 11.
		for l in j.brief:
			for s in F.wrap(l, int(cw) - 14):
				F.draw(c, Vector2(x + 7, y), s, TEXT)
				y += 7.
			y += 2.
		var b: Dictionary = g.save.best.get(k, {})
		var have: int = g.save.ways.get(k, []).size()
		F.draw(c, Vector2(x + 7, q.end.y - 19), "WAYS %d/%d" % [have, j.ways.size()], GOLD if have > 0 else DIM)
		if not b.is_empty() and b.cash > 0.:
			F.draw(c, Vector2(x + 7, q.end.y - 10), "BEST %s  %s" % [D.money(b.cash), clock(b.time)], DIM)
		else:
			F.draw(c, Vector2(x + 7, q.end.y - 10), "NEVER DONE", DIM)
		if host:
			buttons.append([q, func(): g.goto_map(k)])
			right(Vector2(q.end.x - 7, q.end.y - 10), "GO", PINK if hot else TEXT)
		x += cw + 8.
	var w := r.end.x - 10. - x
	for i in D.LATER.size():
		var q := Rect2(x, r.position.y + 28 + i * 69, w, 64)
		plate(q, Color("16111f"), Color("2c2542"))
		var yy := q.position.y + 18.
		for s in F.wrap(D.LATER[i], int(w) - 12):
			F.centred(c, Vector2(q.get_center().x, yy), s, DIM)
			yy += 9.
		F.centred(c, Vector2(q.get_center().x, q.end.y - 12), "LATER", Color("5c5478"))
	F.draw(c, Vector2(r.position.x + 12, r.end.y - 16), "WAITING FOR THE HOST TO PICK" if g.net.is_client() else "NOTHING IS LOST BY LOOKING. DYING COSTS THE TAKE AND THE GEAR.", DIM)
	close_button(r)

func buy(w: String) -> void:
	var p: Dictionary = g.local()
	var price := float(D.VEST if w == "vest" else D.WEAPONS[w].price)
	if g.save.bank < price:
		g.snd("uino", Vector2.ZERO, .8, true)
		g.toast("NOT ENOUGH IN THE BANK.", "ffb08a")
		return
	if w == "vest":
		if g.save.vest:
			return
		g.save.vest = true
	elif D.WEAPONS[w].get("gadget", false):
		if g.save.stock[w] >= D.WEAPONS[w].max:
			g.toast("YOUR POCKETS ARE FULL.", "ffb08a")
			return
		g.save.stock[w] = int(g.save.stock[w]) + 1
		p.gad[w] = int(g.save.stock[w])
	else:
		if w in g.save.own:
			return
		g.save.own.append(w)
		p.own.append(w)
		g.combat.equip(p, w)
	g.save.bank -= price
	g.snd("till", Vector2.ZERO, .7, true)
	g.set_pile()
	g.store()

func rack() -> void:
	var r := Rect2(roundf(W / 2. - 234), maxf(4., H / 2. - 118), 468, 236)
	plate(r)
	F.draw(c, r.position + Vector2(12, 10), "GUNS AND GEAR", GOLD, 2)
	right(Vector2(r.end.x - 12, r.position.y + 11), D.money(g.save.bank), GREEN, 2)
	var y := r.position.y + 30.
	F.draw(c, Vector2(r.position.x + 12, y), "YOURS FOR GOOD", DIM)
	F.draw(c, Vector2(r.position.x + 290, y), "FOR THE NEXT JOB", DIM)
	y += 10.
	for w in ["pistol", "bat"] + D.SHOP:
		var q := Rect2(r.position.x + 10, y, 272, 23)
		var own: bool = w in g.save.own
		var hot: bool = not own and q.has_point(m)
		plate(q, Color("33285a") if hot else Color("221b3c"), PINK if hot else EDGE)
		icon(D.WEAPONS[w].icon, q.position + Vector2(24, 12), Color.WHITE if own or g.save.bank >= D.WEAPONS[w].get("price", 0) else Color(.55, .52, .66))
		F.draw(c, q.position + Vector2(48, 5), D.WEAPONS[w].name, Color.WHITE)
		F.draw(c, q.position + Vector2(48, 14), D.WEAPONS[w].about.left(48), DIM)
		right(q.position + Vector2(266, 5), "YOURS" if own else D.money(D.WEAPONS[w].price), GREEN if own else (GOLD if g.save.bank >= D.WEAPONS[w].price else RED))
		if not own:
			buttons.append([q, buy.bind(w)])
		y += 25.
	y = r.position.y + 40.
	for w in D.SUPPLIES + ["vest"]:
		var q := Rect2(r.position.x + 288, y, 170, 36)
		var hot := q.has_point(m)
		plate(q, Color("33285a") if hot else Color("221b3c"), PINK if hot else EDGE)
		var vest: bool = w == "vest"
		icon("i_vest" if vest else D.WEAPONS[w].icon, q.position + Vector2(16, 18))
		F.draw(c, q.position + Vector2(32, 6), "VEST" if vest else D.WEAPONS[w].name, Color.WHITE)
		var yy := 15.
		for s in F.wrap("TAKES ONE BULLET FOR YOU." if vest else D.WEAPONS[w].about, 128):
			F.draw(c, q.position + Vector2(32, yy), s, DIM)
			yy += 7.
		right(q.position + Vector2(164, 6), ("ON" if g.save.vest else D.money(D.VEST)) if vest else D.money(D.WEAPONS[w].price), GOLD)
		if not vest:
			right(q.position + Vector2(164, 26), "HAVE %d" % g.save.stock[w], GREEN if g.save.stock[w] > 0 else DIM)
		buttons.append([q, buy.bind(w)])
		y += 40.
	F.draw(c, Vector2(r.position.x + 290, y + 4), "ONE SMOKE AND FIVE COINS", DIM)
	F.draw(c, Vector2(r.position.x + 290, y + 12), "COME FREE WITH EVERY JOB.", DIM)
	close_button(r)

func swatches(head: String, arr: Array, k: String) -> void:
	var r := Rect2(roundf(W / 2. - 130), H / 2. - 60, 260, 120)
	plate(r)
	F.draw(c, r.position + Vector2(12, 10), head, GOLD, 2)
	var w := (r.size.x - 20.) / arr.size()
	for i in arr.size():
		var q := Rect2(r.position.x + 10 + i * w, r.position.y + 32, w - 4, 52)
		var hot := q.has_point(m)
		var on := int(g.save[k]) == i
		plate(q, Color("33285a") if hot else Color("221b3c"), GOLD if on else (PINK if hot else EDGE))
		c.draw_rect(Rect2(q.get_center() + Vector2(-8, -16), Vector2(16, 16)), INK)
		c.draw_rect(Rect2(q.get_center() + Vector2(-7, -15), Vector2(14, 14)), Color(arr[i][1]))
		var yy := q.get_center().y + 7.
		for s in F.wrap(arr[i][0], 40):
			F.centred(c, Vector2(q.get_center().x, yy), s, TEXT if on else DIM)
			yy += 8.
		buttons.append([q, func():
			g.save[k] = i
			g.local().look = g.coat_look(int(g.save.coat), int(g.save.mask))
			if k == "mask":
				g.local().mask = true
			g.store()])
	close_button(r)

func records() -> void:
	var r := Rect2(roundf(W / 2. - 150), H / 2. - 70, 300, 140)
	plate(r)
	F.draw(c, r.position + Vector2(12, 10), "THE RECORD SO FAR", GOLD, 2)
	var y := r.position.y + 32.
	for k in D.JOBS:
		var b: Dictionary = g.save.best.get(k, {})
		F.draw(c, Vector2(r.position.x + 14, y), D.JOBS[k].name, TEXT)
		F.draw(c, Vector2(r.position.x + 100, y), "%d DONE" % int(g.save.done.get(k, 0)), DIM)
		right(Vector2(r.end.x - 70, y), D.money(b.get("cash", 0.)), GREEN)
		right(Vector2(r.end.x - 14, y), clock(b.time) if b.get("time", 9999.) < 9000. else "-:--", TEXT)
		F.draw(c, Vector2(r.position.x + 14, y + 9), "WAYS FOUND %d OF %d" % [g.save.ways.get(k, []).size(), D.JOBS[k].ways.size()], GOLD)
		y += 26.
	F.draw(c, Vector2(r.position.x + 14, y + 4), "TIMES OUT THE DOOR: %d" % int(g.save.runs), DIM)
	close_button(r)

func radio() -> void:
	var r := Rect2(roundf(W / 2. - 150), H / 2. - 86, 300, 172)
	plate(r)
	F.draw(c, r.position + Vector2(12, 10), "CALL THE CREW", GOLD, 2)
	F.draw(c, r.position + Vector2(12, 26), g.net.status, CYAN)
	var x := r.position.x + 12.
	var y := r.position.y + 38.
	if page == "join":
		F.draw(c, Vector2(x, y), "TYPE AN ADDRESS OR PASTE A LOBBY CODE (CTRL+V)", TEXT)
		plate(Rect2(x, y + 10, 276, 18), INK)
		F.draw(c, Vector2(x + 7, y + 16), typed + ("_" if fmod(t, .8) < .4 else ""), Color.WHITE)
		button(Rect2(x, y + 36, 130, 18), "JOIN", join_typed)
		button(Rect2(x + 146, y + 36, 130, 18), "BACK", func(): page = "")
		return
	if g.net.is_coop():
		for q in g.players:
			F.draw(c, Vector2(x, y), "%d  %s" % [q.slot + 1, q.name], TEXT)
			y += 10.
		y += 4.
		if g.net.mode == "steam_host":
			button(Rect2(x, y, 276, 18), "INVITE A FRIEND ON STEAM", func(): g.net.open_steam_invite())
			y += 22.
		button(Rect2(x, y, 276, 18), "LEAVE THE CREW", func():
			g.menu = ""
			g.net.disconnect_all())
	else:
		button(Rect2(x, y, 276, 24), "HOST ON STEAM", func(): g.net.host_steam(true), g.net.steam_ready, "LOBBY CODE GOES ON YOUR CLIPBOARD" if g.net.steam_ready else "STEAM ISN'T RUNNING, OR THIS ISN'T THE EXPORTED BUILD")
		button(Rect2(x, y + 28, 276, 24), "HOST ON THIS NETWORK", func(): g.net.host_enet(), true, "PORT %d" % g.net.DEFAULT_PORT)
		button(Rect2(x, y + 56, 276, 24), "JOIN SOMEBODY", func(): page = "join", true, "BY ADDRESS OR STEAM LOBBY CODE")
		if not g.net.steam_lobbies.is_empty():
			var l: Dictionary = g.net.steam_lobbies[0]
			button(Rect2(x, y + 84, 200, 14), "JOIN " + l.name, func(): g.net.join_steam(l.id))
		elif g.net.steam_ready:
			button(Rect2(x, y + 84, 200, 14), "LOOK FOR OPEN LOBBIES", func(): g.net.refresh_steam_lobbies())
	close_button(r)

func slider(r: Rect2, label: String, k: String, top := 1.) -> void:
	F.draw(c, r.position + Vector2(0, 3), label, TEXT)
	var b := Rect2(r.position.x + 86, r.position.y + 1, r.size.x - 86, 9)
	plate(b, INK)
	c.draw_rect(Rect2(b.position + Vector2(2, 2), Vector2((b.size.x - 4) * float(g.save[k]) / top, 5)), PINK)
	if b.grow(3).has_point(m) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		g.save[k] = clampf(snappedf((m.x - b.position.x) / b.size.x * top, .05), 0., top)

func pause() -> void:
	var r := Rect2(roundf(W / 2. - 190), maxf(4., H / 2. - 112), 380, 224)
	plate(r)
	F.draw(c, r.position + Vector2(12, 10), "NIGHT OWL" if g.scene == "den" else "ON A JOB", GOLD, 2)
	var x := r.position.x + 12.
	var y := r.position.y + 32.
	button(Rect2(x, y, 130, 18), "CARRY ON", func(): g.menu = "")
	y += 22.
	if g.scene == "job" and not g.net.is_client():
		button(Rect2(x, y, 130, 18), "START THIS JOB OVER", func(): g.goto_map(g.world.name))
		y += 22.
		button(Rect2(x, y, 130, 18), "WALK AWAY", func(): g.goto_map("den"))
		y += 22.
	button(Rect2(x, y, 130, 18), "WINDOW / FULL SCREEN", func(): g.toggle_full())
	y += 22.
	button(Rect2(x, y, 130, 18), "QUIT TO DESKTOP", func():
		g.store()
		get_tree().quit())
	y += 28.
	slider(Rect2(x, y, 150, 12), "SOUND", "vol")
	slider(Rect2(x, y + 14, 150, 12), "MUSIC", "music")
	slider(Rect2(x, y + 28, 150, 12), "SCREEN SHAKE", "shake")
	x = r.position.x + 190.
	y = r.position.y + 32.
	for l in [["WASD", "MOVE"], ["SHIFT", "RUN. DOORS HIT HARDER"], ["C", "GET LOW"], ["SPACE", "DIVE, VAULT, GO THROUGH GLASS"], ["MOUSE", "AIM, SHOOT, SWING"], ["RMB", "STEADY AIM, HANDS UP"], ["Q", "HOLD AND FLICK: WHEEL"], ["Q TAP", "LAST WEAPON"], ["R", "RELOAD"], ["E / F", "USE / THE OTHER THING"], ["G", "THROW WHAT YOU'RE HOLDING"], ["X", "PUT DOWN"], ["V", "MASK"], ["TAB", "THE PLAN"], ["F11", "WINDOW"]]:
		F.draw(c, Vector2(x, y), l[0], GOLD)
		F.draw(c, Vector2(x + 52, y), l[1], TEXT)
		y += 11.

func ending() -> void:
	var a := clampf(g.over_t * 2.2 - .4, 0., 1.)
	if g.over == "dead":
		c.draw_rect(Rect2(0, 0, W, H), Color(.10, .0, .04, .35 * a))
		c.draw_rect(Rect2(0, roundf(H * .34 - 22), W, 58), Color(INK, .86 * a))
		c.draw_rect(Rect2(0, roundf(H * .60 - 14), W, 40), Color(INK, .86 * a))
		F.centred(c, Vector2(W / 2., H * .34), "THAT DIDN'T WORK", Color(RED, a), 4)
		F.centred(c, Vector2(W / 2., H * .34 + 26), "%s IN   %s LEFT BEHIND" % [clock(g.result.t), D.money(g.result.take)], Color(TEXT, a))
		if not g.net.is_client():
			F.centred(c, Vector2(W / 2., H * .60), "R  GO AGAIN", Color(Color.WHITE, a), 2)
			F.centred(c, Vector2(W / 2., H * .60 + 18), "E  BACK TO THE HIDEOUT", Color(DIM, a))
		else:
			F.centred(c, Vector2(W / 2., H * .60), "WAITING FOR THE HOST", Color(DIM, a))
		return
	c.draw_rect(Rect2(0, 0, W, H), Color(.03, .02, .06, .6 * a))
	if a < .5:
		return
	var res: Dictionary = g.result
	var tall: float = 150. + res.lines.size() * 11.
	var r := Rect2(roundf(W / 2. - 160), maxf(6., roundf(H / 2. - tall / 2.)), 320, tall)
	plate(r)
	F.centred(c, Vector2(W / 2., r.position.y + 18), "CLEAN AWAY" if res.take > 0. else "EMPTY HANDED", GOLD, 4)
	var y := r.position.y + 38.
	var shown := int(count * (res.lines.size() + 1.6))
	for k in res.lines.size():
		if k > shown:
			break
		var l: Array = res.lines[k]
		F.draw(c, Vector2(r.position.x + 18, y), l[0], TEXT if k == 0 else (RED if l[1] < 0. else CYAN))
		right(Vector2(r.end.x - 18, y), ("+" if k > 0 and l[1] >= 0. else "") + D.money(l[1]), TEXT if k == 0 else (RED if l[1] < 0. else CYAN))
		y += 11.
	c.draw_rect(Rect2(r.position.x + 16, y, r.size.x - 32, 1), EDGE)
	y += 7.
	if shown >= res.lines.size():
		F.draw(c, Vector2(r.position.x + 18, y + 3), "TO THE BANK", DIM)
		right(Vector2(r.end.x - 18, y), D.money(res.total), GREEN, 3)
		y += 24.
		F.draw(c, Vector2(r.position.x + 18, y), "TIME " + clock(res.t), TEXT)
		if res.get("new_time", false):
			F.draw(c, Vector2(r.position.x + 70, y), "FASTEST YET", GOLD)
		if res.get("new_cash", false):
			right(Vector2(r.end.x - 18, y), "BIGGEST YET", GOLD)
		y += 12.
		var nm: String = res.map
		F.draw(c, Vector2(r.position.x + 18, y), "WAYS THIS TIME", DIM)
		y += 9.
		var line := ""
		var n := 0
		for k in g.ways:
			line += ("" if line == "" else ", ") + D.JOBS[nm].ways[k]
		for s in F.wrap(line if line != "" else "NONE. JUST WALKED IN.", 284):
			if n < 4:
				F.draw(c, Vector2(r.position.x + 18, y), s, TEXT)
				y += 8.
				n += 1
	if not g.net.is_client():
		F.draw(c, Vector2(r.position.x + 18, r.end.y - 14), "R  SAME JOB AGAIN", TEXT)
		right(Vector2(r.end.x - 18, r.end.y - 14), "E  BACK TO THE HIDEOUT", Color.WHITE)

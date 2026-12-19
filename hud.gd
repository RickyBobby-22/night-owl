extends CanvasLayer
# Everything flat: prompts, minigames, the weapon wheel, the job board, gear, payout, controller UI.
# Drawn at the world's pixel size. Buttons are rebuilt every frame while drawing; a click or pad press
# triggers the active one.
const D = preload("res://defs.gd")
const F = preload("res://font.gd")
const Games = preload("res://games.gd")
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
var buttons: Array = []      # [Rect2, Callable]
var sliders: Array = []      # [button_index, key, top]
var m := Vector2.ZERO        # mouse in HUD pixels
var W := 640.
var H := 288.
var t := 0.
var bag_show := 0.
var sel := 0
var nav_cd := 0.
var last_menu := ""
var rack_tab := 0            # 0 guns & gear, 1 tools, 2 gun finishes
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
	nav_cd = maxf(0., nav_cd - dt)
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
	if g.menu != last_menu:
		last_menu = g.menu
		sel = 0
		page = ""
	if g.pad.on and g.menu != "" and g.menu != "title" and nav_cd <= 0.:
		g.pad.sample()
		if g.pad.ls.length() > .55:
			nav_cd = .18
			if absf(g.pad.ls.x) > absf(g.pad.ls.y):
				pad_nav(Vector2(signf(g.pad.ls.x), 0))
			else:
				pad_nav(Vector2(0, signf(g.pad.ls.y)))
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

# Where the wheel sits on screen, in window pixels, so the pointer can start in its centre.
func wheel_mid() -> Vector2:
	return (Vector2(W, H) / 2. - Vector2(0, 12.)) * g.view.scale_px

# Where the active minigame sits, in HUD pixels.
func game_mid() -> Vector2:
	return Vector2(roundf(W / 2.), roundf(H * .64))

func dial_dir() -> Vector2:
	if g.uses.game == null:
		return Vector2.ZERO
	return ((m - game_mid()) / 18.).limit_length(1.)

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
		if not p.has("txt") and p.age < .25:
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

func badge_w(act: String) -> float:
	if g.pad.on:
		return float(g.world.meta[g.pad.KEYS[act][1]][2])
	return maxf(8., F.width(g.pad.KEYS[act][0]) + 4.)

# Draws either an Xbox button icon or a gold keycap, centred vertically around y + 4.5.
func badge(pos: Vector2, act: String, a := 1.) -> float:
	var w := badge_w(act)
	if g.pad.on:
		icon(g.pad.KEYS[act][1], pos + Vector2(w * .5, 4.5), Color(1, 1, 1, a))
	else:
		var txt: String = g.pad.KEYS[act][0]
		c.draw_rect(Rect2(pos.round(), Vector2(w, 9)), Color(GOLD, a))
		F.draw(c, (pos + Vector2(floorf((w - F.width(txt)) / 2.), 2)).round(), txt, Color(INK, a), 1, false)
	return w

func is_hot(r: Rect2, on: bool, idx: int) -> bool:
	if not on:
		return false
	return idx == sel if g.pad.on else r.has_point(m)

func button(r: Rect2, label: String, fn: Callable, on := true, sub := "", col := TEXT) -> bool:
	var idx := buttons.size()
	var hot := is_hot(r, on, idx)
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

func pad_nav(dir: Vector2) -> void:
	if buttons.is_empty():
		return
	sel = clampi(sel, 0, buttons.size() - 1)
	# left/right on a slider adjusts it instead of jumping away
	if dir.x != 0.:
		for sl in sliders:
			if sl[0] == sel:
				g.save[sl[1]] = clampf(snappedf(float(g.save[sl[1]]) + dir.x * .1 * float(sl[2]), .05), 0., float(sl[2]))
				g.snd("tick", Vector2.ZERO, .5, true)
				return
	var cur: Vector2 = buttons[sel][0].get_center()
	var best := -1
	var bs := INF
	for i in buttons.size():
		if i == sel:
			continue
		var d: Vector2 = buttons[i][0].get_center() - cur
		var along := d.dot(dir)
		if along <= 4.:
			continue
		var perp := absf(d.cross(dir))
		var sc := along + perp * 2.4
		if sc < bs:
			bs = sc
			best = i
	if best >= 0:
		sel = best
	else:
		sel = posmod(sel + (1 if dir.x + dir.y > 0. else -1), buttons.size())
	g.snd("tick", Vector2.ZERO, .35, true)

func pad_key(k: String) -> bool:
	if g.menu == "title":
		g.menu = ""
		g.snd("uiok", Vector2.ZERO, .8, true)
		return true
	if k == "jMENU":
		if g.over != "":
			return false
		g.menu = "pause" if g.menu == "" else ""
		page = ""
		g.store()
		g.snd("ui", Vector2.ZERO, .6, true)
		return true
	if g.menu == "":
		return false
	match k:
		"jB":
			if page != "":
				page = ""
			else:
				g.menu = ""
				g.store()
			g.snd("ui", Vector2.ZERO, .6, true)
		"jLB", "jRB":
			if g.menu == "rack":
				rack_tab = posmod(rack_tab + (-1 if k == "jLB" else 1), 3)
				sel = 0
				g.snd("ui", Vector2.ZERO, .6, true)
		"jUP": pad_nav(Vector2(0, -1))
		"jDOWN": pad_nav(Vector2(0, 1))
		"jLEFT": pad_nav(Vector2(-1, 0))
		"jRIGHT": pad_nav(Vector2(1, 0))
		"jA":
			if sel >= 0 and sel < buttons.size():
				g.snd("ui", Vector2.ZERO, .7, true)
				buttons[sel][1].call()
	return true

func key(k: int) -> bool:
	if g.menu == "title":
		if k == KEY_ESCAPE:
			get_tree().quit()
		else:
			g.menu = ""
			g.snd("uiok", Vector2.ZERO, .8, true)
		return true
	if g.menu == "radio" and page in ["join", "name"]:
		if k == KEY_BACKSPACE:
			typed = typed.left(-1)
		elif k == KEY_ENTER:
			if page == "join":
				join_typed()
			else:
				save_name()
		elif k == KEY_ESCAPE:
			page = ""
		elif page == "join":
			if k == KEY_PERIOD or k == KEY_KP_PERIOD:
				typed += "."
			elif k >= KEY_0 and k <= KEY_9:
				typed += str(k - KEY_0)
			elif k >= KEY_KP_0 and k <= KEY_KP_9:
				typed += str(k - KEY_KP_0)
			elif k == KEY_V and Input.is_key_pressed(KEY_CTRL):
				typed = DisplayServer.clipboard_get().strip_edges().left(40)
		else:
			if k == KEY_SPACE and typed.length() < 12:
				typed += " "
			elif k >= KEY_A and k <= KEY_Z and typed.length() < 12:
				typed += char(k)
			elif k >= KEY_0 and k <= KEY_9 and typed.length() < 12:
				typed += str(k - KEY_0)
			elif k >= KEY_KP_0 and k <= KEY_KP_9 and typed.length() < 12:
				typed += str(k - KEY_KP_0)
			elif k == KEY_MINUS and typed.length() < 12:
				typed += "-"
		return true
	if k == KEY_ESCAPE:
		if g.over != "":
			return false
		if g.uses.game != null and g.menu == "":
			g.uses.stop_game(g.local())
			return true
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

func save_name() -> void:
	var nm: String = g.Net.clean(typed)
	if nm != "" and nm != "YOU":
		g.save.name = nm
		g.local().name = g.net.my_name()
		g.store()
	page = ""

# ---------------------------------------------------------------- painting
func show_plan() -> bool:
	if g.menu != "" or g.over != "" or g.scene != "job" or g.wheel or g.uses.game != null:
		return false
	return Input.is_physical_key_pressed(KEY_TAB) or (g.pad.on and g.pad.held(JOY_BUTTON_BACK))

func paint() -> void:
	buttons.clear()
	sliders.clear()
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
				"coat": swatches("CHANGE CLOTHES", D.COATS, "coat", "coats")
				"masks": swatches("PICK A MASK", D.MASKS, "mask", "masks")
				"paint": swatches("PAINT SHOP", D.PAINT, "paint", "paints")
				"records": records()
				"radio": radio()
				"pause": pause()
			if not buttons.is_empty():
				sel = clampi(sel, 0, buttons.size() - 1)
	if not show_plan():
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
		if not g.wheel and not g.pad.on:
			for k in [[0, 0, 1, 7], [1, 1, 1, 5], [2, 2, 1, 4], [3, 3, 1, 2]]:
				c.draw_rect(Rect2(m.round() + Vector2(k[0] + 1, k[1] + 1), Vector2(k[2], k[3])), INK)
				c.draw_rect(Rect2(m.round() + Vector2(k[0], k[1]), Vector2(k[2], k[3])), Color.WHITE)
		return
	if g.uses.game != null:
		if g.uses.game.kind == "cut" and not g.pad.on:
			var q := m.round()
			c.draw_rect(Rect2(q - Vector2(2, 2), Vector2(5, 5)), INK)
			c.draw_rect(Rect2(q - Vector2(1, 1), Vector2(3, 3)), CYAN)
		return
	var d: Dictionary = D.WEAPONS[p.w]
	var q := (at(g.mouse) if g.pad.on else m).round()
	var gun: bool = d.has("mag")
	var s := 3.
	if gun:
		var dist: float = p.pos.distance_to(g.mouse) * PX
		s = clampf(dist * tan(deg_to_rad(g.combat.spread_of(p, d))), 3., 60.)
	var col := Color.WHITE if not gun or p.ammo[p.w][0] > 0 else RED
	if g.pad.on and not g.pad.locked.is_empty():
		col = GOLD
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
	if show_plan():
		c.draw_rect(Rect2(0, 0, W, H), Color(.03, .02, .06, .35))
		card()
		return
	scanner_marks(p)
	ping_marks()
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
		var o := at(q.pos) + Vector2(0, -20 - maxf(0., q.age) * 22.)
		var a := clampf((1.1 - q.age) * 3., 0., 1.)
		if q.has("txt"):
			strip(o, q.txt, RED, a)
		else:
			F.centred(c, o, "+" + D.money(q.v), Color(GREEN, a))
	if not way_pop.is_empty() and not g.wheel:
		var a: float = clampf(way_pop[1] * 6., 0., 1.) * clampf((3.6 - way_pop[1]) * 3., 0., 1.)
		var head := "NEW WAY  %d/%d" % [way_pop[2], way_pop[3]]
		var w := F.width(head) + F.width(way_pop[0]) + 24.
		var r := Rect2(roundf(W / 2. - w / 2.), (50. if g.police_t >= 0. and g.wave == 0 else 38.) - roundf((1. - a) * 10.), w, 15)
		c.draw_rect(r, Color(INK, .92 * a))
		c.draw_rect(Rect2(r.position, Vector2(F.width(head) + 10., 15)), Color(GOLD, a))
		F.draw(c, r.position + Vector2(5, 5), head, Color(INK, a), 1, false)
		F.draw(c, r.position + Vector2(F.width(head) + 17., 5), way_pop[0], Color(TEXT, a), 1, false)
	if g.uses.game != null and not g.wheel:
		minigame(p)
	else:
		prompt(p)
	if g.wheel:
		wheel(p)
	crew_marks(p)

# Crew names, down state, and live task progress bars over every teammate.
func crew_marks(p: Dictionary) -> void:
	for q in g.players:
		if q.slot == p.slot:
			continue
		var o := at(q.rpos if q.has("rpos") else q.pos) + Vector2(0, -40)
		var col := RED if q.dead else Color(D.CREW[q.slot % 4])
		strip(o, q.name if not q.dead else q.name + " IS DOWN", col)
		if not q.dead and q.use_t > .005:
			var u := clampf(q.use_t / maxf(.01, q.use_need), 0., 1.)
			var lbl: String = q.use_txt if q.use_txt != "" else "WORKING"
			var bw := maxf(54., F.width(lbl) + 8.)
			var r := Rect2(roundf(o.x - bw / 2.), roundf(o.y - 18.), bw, 11)
			c.draw_rect(r, Color(INK, .86))
			c.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((bw - 2.) * u, 9)), col.darkened(.42))
			c.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((bw - 2.) * u, 2)), col)
			F.centred(c, r.get_center() + Vector2(0, .5), lbl, Color.WHITE, 1, false)

# Police scanner: tracks every officer through walls.
func scanner_marks(p: Dictionary) -> void:
	if g.scene != "job" or g.over != "" or not ("scanner" in p.kit):
		return
	var alt := fmod(t * 4., 1.) < .5
	var col := Color("ff4a5a") if alt else Color("4a90ff")
	for n in g.npcs.list:
		if not (n.kind in ["cop", "swat"]) or not g.npcs.upright(n):
			continue
		var o := at(n.rpos if n.has("rpos") else n.pos) + Vector2(0, -12)
		var a := .95 if n.get("vis", 0.) < .5 else .55
		var pts := PackedVector2Array([o + Vector2(0, -6), o + Vector2(6, 0), o + Vector2(0, 6), o + Vector2(-6, 0)])
		c.draw_colored_polygon(pts, Color(INK, .75 * a))
		for k in 4:
			c.draw_line(pts[k], pts[(k + 1) % 4], Color(col, a), 1.)
		var fd := Vector2.from_angle(n.face)
		c.draw_line(o + fd * 4., o + fd * 9., Color(col, a), 1.)

# Shared crew tags: tagged people stay marked through walls; spot pings pulse on the floor.
func ping_marks() -> void:
	for q in g.pings:
		var a := clampf((q.T - q.t) * 2., 0., 1.)
		var col := Color(D.CREW[int(q.slot) % 4])
		var wp: Vector2 = q.pos
		var lbl: String = q.label
		if q.id >= 0:
			var n: Dictionary = g.npcs.by_id(int(q.id))
			if n.is_empty() or n.state == "gone":
				continue
			wp = n.rpos if n.has("rpos") else n.pos
			lbl = g.WHO.get(n.kind, "MARKED")
		var o := at(wp) + (Vector2(0, -14) if q.id >= 0 else Vector2.ZERO)
		if not Rect2(14, 14, W - 28, H - 28).has_point(o):
			var ctr := Vector2(W, H) / 2.
			var d := (o - ctr).normalized()
			var k := minf(absf((W / 2. - 14.) / d.x) if d.x != 0. else INF, absf((H / 2. - 14.) / d.y) if d.y != 0. else INF)
			var e := ctr + d * k
			var s := d.orthogonal()
			c.draw_colored_polygon(PackedVector2Array([e + d * 5., e - d * 3. + s * 4., e - d * 3. - s * 4.]), Color(col, a))
			continue
		var pulse := 1. + .22 * sin(t * 7.)
		var r := (7. if q.id >= 0 else 5.) * pulse
		var pts := PackedVector2Array([o + Vector2(0, -r), o + Vector2(r, 0), o + Vector2(0, r), o + Vector2(-r, 0)])
		for k in 4:
			c.draw_line(pts[k] + Vector2(1, 1), pts[(k + 1) % 4] + Vector2(1, 1), Color(INK, .8 * a), 1.)
			c.draw_line(pts[k], pts[(k + 1) % 4], Color(col, a), 1.)
		if q.t < .6:
			c.draw_arc(o, 6. + q.t * 28., 0., TAU, 18, Color(col, (1. - q.t / .6) * .7), 1.)
		if lbl != "":
			strip(o + Vector2(0, -14 if q.id >= 0 else -11), lbl, col, a)

func people_marks() -> void:
	for n in g.npcs.list:
		if n.get("vis", 0.) < .4 or not n.has("rpos"):
			continue
		var o := at(n.rpos) + Vector2(0, -40)
		var calling: String = n.get("calling", "")
		if calling != "":
			var oy := o + (Vector2(0, -22) if g.npcs.talk.has(n.id) else Vector2.ZERO)
			var lbl: String = {"phone": "911", "radio": "RADIO", "button": "PANIC"}.get(calling, "911")
			var col := (PINK if calling == "button" else RED) if fmod(t, .36) < .18 else Color.WHITE
			tell(oy, lbl, col)
			var cp: float = float(n.get("call_p", 0.))
			if cp > .01:
				c.draw_rect(Rect2((oy + Vector2(-14, 10)).round(), Vector2(28, 4)), INK)
				c.draw_rect(Rect2((oy + Vector2(-13, 11)).round(), Vector2(26. * clampf(cp, 0., 1.), 2)), PINK if calling == "button" else RED)
			continue
		if g.npcs.talk.has(n.id):
			continue
		if n.state == "flee":
			strip(o, "WITNESS", GOLD if fmod(t, .5) < .25 else Color.WHITE)
		elif n.state in ["fight", "startle"]:
			tell(o, "!", RED)
		elif n.state == "look":
			tell(o, "?", GOLD)
		elif n.alert > .08 and n.state == "calm":
			c.draw_rect(Rect2((o + Vector2(-6, 2)).round(), Vector2(13, 3)), INK)
			c.draw_rect(Rect2((o + Vector2(-5, 3)).round(), Vector2(11. * minf(1., n.alert), 1)), GOLD.lerp(RED, n.alert))

func job_hud(p: Dictionary) -> void:
	# health and what is in your hands
	var y := H - 26.
	plate(Rect2(8, y - 6, 92, 24))
	var d: Dictionary = D.WEAPONS[p.w]
	var fin := Color(D.FINISH[clampi(int(p.get("finish", 0)), 0, D.FINISH.size() - 1)][1]) if d.has("mag") else Color.WHITE
	icon(d.icon if p.heavy == "" else "p_bar", Vector2(30, y + 6), fin)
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
	if g.jam_t > 0.: tags.append(["JAM %dS" % ceili(g.jam_t), CYAN])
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
		var silent: bool = g.alarm_kind == "silent"
		var head: String = {"loud": "LOUD ALARM  -  POLICE IN", "silent": "SILENT ALARM  -  POLICE IN", "fire": "FIRE ALARM  -  SIRENS IN", "call": "911 CALL  -  POLICE IN"}.get(g.alarm_kind, "POLICE IN")
		var pw := maxf(138., F.width(head) + 18.)
		plate(Rect2(roundf(W / 2. - pw / 2.), 6, pw, 26), Color("4a1428") if beat else (Color("2c1230") if silent else Color("2a1020")), PINK if silent else RED)
		F.centred(c, Vector2(W / 2., 13), head, Color("ffb8e0") if silent else Color("ffb0a8"))
		F.centred(c, Vector2(W / 2., 24), clock(s), Color.WHITE, 2)
		if g.alarm_by != "":
			strip(Vector2(W / 2., 39), g.alarm_by, PINK if silent else GOLD)
	elif g.wave > 0:
		var a := fmod(t * 3., 1.) < .5
		c.draw_rect(Rect2(W / 2. - 46, 9, 92, 12), Color("8a1830") if a else Color("183a8a"))
		F.centred(c, Vector2(W / 2., 15), "GET TO THE CAR", Color.WHITE)
		if g.alarm_by != "":
			strip(Vector2(W / 2., 28), g.alarm_by, DIM)
	elif g.heat == 1:
		strip(Vector2(W / 2., 14), "THEY'VE SEEN YOU. NO CALL YET.", GOLD)
	if g.heat > 0 or g.stash + p.bag > 0.:
		arrow(g.exit_rect().get_center(), GOLD)
	if g.job_t < 7. and g.over == "":
		var a := clampf(minf(g.job_t * 3., (7. - g.job_t)), 0., 1.)
		F.centred(c, Vector2(W / 2., H * .22), D.JOBS[g.world.name].name, Color(1, 1, 1, a), 4)
		strip(Vector2(W / 2., H * .22 + 20), D.JOBS[g.world.name].kind, Color(GOLD), a)
	if int(g.save.runs) < 4 and g.job_t < 20. and not g.wheel and g.uses.game == null:
		var a := clampf(20. - g.job_t, 0., 1.)
		var y0 := 8.
		var row_h := 15. if g.pad.on else 13.
		for q in [["wheel", "WHEEL"], ["mask", "MASK"], ["crouch", "GET LOW"], ["dive", "DIVE, VAULT"], ["ads", "AIM"], ["ping", "TAG"], ["plan", "THE PLAN"]]:
			var kw := badge_w(q[0])
			c.draw_rect(Rect2(8, y0, kw + F.width(q[1]) + 10., row_h - 2.), Color(INK, .8 * a))
			badge(Vector2(10, y0 + (2. if g.pad.on else 1.)), q[0], a)
			F.draw(c, Vector2(10 + kw + 4., y0 + (4. if g.pad.on else 3.)), q[1], Color(TEXT, a), 1, false)
			y0 += row_h

func arrow(pos: Vector2, col: Color) -> void:
	var o := at(pos)
	var pad := 22.
	if Rect2(pad, pad, W - pad * 2., H - pad * 2.).has_point(o):
		return
	var ctr := Vector2(W, H) / 2.
	var d := (o - ctr).normalized()
	var k := minf(absf((W / 2. - pad) / d.x) if d.x != 0. else INF, absf((H / 2. - pad) / d.y) if d.y != 0. else INF)
	var q := ctr + d * k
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
	var mine := at(p.rpos if p.has("rpos") else p.pos)
	var rh := 15. if g.pad.on else 11.
	var widest := 0.
	for k in mini(2, tg.opts.size()):
		var op: Array = tg.opts[k]
		widest = maxf(widest, F.width(op[1]) + (badge_w("use" if k == 0 else "alt") + 10. if op[0] != "" else 8.))
	var box := Rect2(o.x - widest / 2., o.y, widest, (rh + 2.) * mini(2, tg.opts.size()))
	if box.intersects(Rect2(mine + Vector2(-9, -28), Vector2(18, 32))):
		o.y = mine.y + 8. if tg.pos.y >= p.pos.y - .3 or at(tg.pos).y > mine.y - 50. else mine.y - 46.
	var y := o.y
	for k in mini(2, tg.opts.size()):
		var op: Array = tg.opts[k]
		var act := "use" if k == 0 else "alt"
		var bw := badge_w(act) if op[0] != "" else 0.
		var w := F.width(op[1]) + (bw + 10. if op[0] != "" else 8.)
		var r := Rect2(roundf(clampf(o.x - w / 2., 4., W - w - 4.)), roundf(y), w, rh)
		c.draw_rect(r, Color(INK, .88))
		if op[0] != "":
			var busy: bool = p.use_t > 0. and p.use_txt == op[1]
			if busy:
				c.draw_rect(Rect2(r.position, Vector2(w * clampf(p.use_t / maxf(.01, p.use_need), 0., 1.), rh)), Color("6a2f78"))
			badge(r.position + Vector2(2, 3. if g.pad.on else 1.), act)
			F.draw(c, r.position + Vector2(bw + 6., 5. if g.pad.on else 3.), op[1], Color.WHITE if not op[3] or g.scene == "den" else Color("ffd0c0"))
		else:
			F.draw(c, r.position + Vector2(4, 5. if g.pad.on else 3.), op[1], DIM)
		y += rh + 2.

# ---------------------------------------------------------------- hands-on minigames
func minigame(_p: Dictionary) -> void:
	var mg: Games = g.uses.game
	var ctr := game_mid()
	var tall := 92. if mg.kind in ["dial", "cut"] else 68.
	var wide := 188.
	var r := Rect2(roundf(ctr.x - wide / 2.), roundf(ctr.y - tall / 2.), wide, tall)
	var edge := GREEN if mg.good > .1 else (RED if mg.bad > .1 else EDGE)
	plate(r, Color(PLATE, .94), edge)
	F.centred(c, Vector2(ctr.x, r.position.y + 9), Games.NAMES.get(mg.kind, "WORK"), GOLD)
	var hint := ""
	match mg.kind:
		"pick":
			var gap := 24.
			var x0 := ctr.x - (mg.n - 1) * gap / 2.
			var top := r.position.y + 17.
			var sh := 32.
			for k in mg.n:
				var bx := roundf(x0 + k * gap - 6.)
				c.draw_rect(Rect2(bx, top, 12, sh), INK)
				c.draw_rect(Rect2(bx + 1, top + 1, 10, sh - 2), Color("251e3e"))
				if k < mg.at:
					c.draw_rect(Rect2(bx + 2, top + 2, 8, 8), GREEN)
				elif k == mg.at:
					var zy0 := top + 1. + (1. - minf(1., mg.zone + mg.half)) * (sh - 2.)
					var zy1 := top + 1. + (1. - maxf(0., mg.zone - mg.half)) * (sh - 2.)
					c.draw_rect(Rect2(bx + 1, zy0, 10, maxf(2., zy1 - zy0)), Color(GREEN, .45))
					var py := top + 1. + (1. - mg.pos) * (sh - 6.)
					c.draw_rect(Rect2(bx + 2, roundf(py), 8, 5), GOLD)
				else:
					c.draw_rect(Rect2(bx + 2, top + sh - 7, 8, 5), DIM)
			hint = "PRESS TO SET"
		"dial":
			var dc := Vector2(ctr.x - 24., ctr.y + 2.)
			var rad := 24.
			c.draw_circle(dc, rad + 2., INK)
			c.draw_circle(dc, rad, Color("262040"))
			if mg.near > .35:
				c.draw_arc(dc, rad + 3. + mg.near * 3., 0., TAU, 24, Color(GREEN if mg.near > .85 else GOLD, mg.near * .75), 1.)
			for k in 20:
				var a := -PI / 2. + k * TAU / 20.
				c.draw_line(dc + Vector2.from_angle(a) * (rad - 4.), dc + Vector2.from_angle(a) * (rad - 1.), DIM, 1.)
			var na := -PI / 2. + mg.val / 100. * TAU
			c.draw_line(dc, dc + Vector2.from_angle(na) * (rad - 5.), GOLD, 2.)
			c.draw_circle(dc, 8., INK)
			F.centred(c, dc + Vector2(0, .5), "%02d" % int(mg.val), TEXT, 1, false)
			var sx := ctr.x + 22.
			F.draw(c, Vector2(sx, r.position.y + 22), "SOUND", DIM)
			var bar := Rect2(sx, r.position.y + 31, 52, 8)
			c.draw_rect(bar, INK)
			c.draw_rect(Rect2(bar.position + Vector2(1, 1), Vector2(50. * mg.near, 6)), GREEN if mg.near > .86 else GOLD)
			F.draw(c, Vector2(sx, r.position.y + 46), "TUMBLERS", DIM)
			for k in mg.n:
				c.draw_rect(Rect2(sx + k * 14., r.position.y + 56, 10, 8), GREEN if k < mg.at else Color("342b52"))
			hint = "TURN, THEN PRESS ON THE CLICK"
		"drill":
			var bx := r.position.x + 14.
			var bw := wide - 28.
			F.draw(c, Vector2(bx, r.position.y + 18), "PROGRESS", DIM)
			c.draw_rect(Rect2(bx, r.position.y + 26, bw, 8), INK)
			c.draw_rect(Rect2(bx + 1, r.position.y + 27, (bw - 2.) * mg.prog, 6), CYAN)
			F.draw(c, Vector2(bx, r.position.y + 38), "JAMMED!" if mg.lock > 0. else "SPEED", RED if mg.lock > 0. else DIM)
			var hy := r.position.y + 46.
			c.draw_rect(Rect2(bx, hy, bw, 8), INK)
			c.draw_rect(Rect2(bx + 1 + (bw - 2.) * .45, hy + 1, (bw - 2.) * .40, 6), Color(GREEN, .38))
			c.draw_rect(Rect2(bx + 1 + (bw - 2.) * .85, hy + 1, (bw - 2.) * .15, 6), Color(RED, .42))
			c.draw_rect(Rect2(bx + 1 + roundf((bw - 5.) * clampf(mg.heat, 0., 1.)), hy, 4, 8), RED if mg.heat > .85 else (GREEN if mg.heat > .45 else GOLD))
			hint = "HOLD TO DRILL, FEATHER THE HEAT"
		"grind":
			var bx := r.position.x + 14.
			var bw := wide - 28.
			var ty := r.position.y + 22.
			c.draw_rect(Rect2(bx, ty, bw, 12), INK)
			var zw := (bw - 2.) * .36
			c.draw_rect(Rect2(ctr.x - zw, ty + 1, zw * 2., 10), Color(GREEN, .38))
			var cx := ctr.x + clampf(mg.x, -1., 1.) * (bw * .5 - 3.)
			c.draw_rect(Rect2(roundf(cx - 2.), ty + 1, 5, 10), GREEN if absf(mg.x) < .36 else RED)
			var py := r.position.y + 41.
			c.draw_rect(Rect2(bx, py, bw, 8), INK)
			c.draw_rect(Rect2(bx + 1, py + 1, (bw - 2.) * mg.prog, 6), GOLD)
			hint = "HOLD AND STEER LEFT / RIGHT"
		"cut":
			var rad := 23.
			c.draw_circle(ctr, rad + 3., Color("223544"))
			c.draw_arc(ctr, rad, 0., TAU, 32, Color("6aa8b8", .5), 1.)
			if mg.a > .02:
				c.draw_arc(ctr, rad, -PI / 2., -PI / 2. + mg.a, maxi(6, int(mg.a * 12.)), CYAN, 2.)
			var tip := ctr + Vector2.from_angle(-PI / 2. + mg.a) * rad
			c.draw_circle(tip, 3., Color.WHITE)
			var dir: Vector2 = g.pad.ls if g.pad.on else dial_dir()
			if dir.length() > .35:
				c.draw_circle(ctr + dir.normalized() * rad, 2., Color(GOLD, .8))
			# strain and cracks on the right
			var sx := ctr.x + 36.
			F.draw(c, Vector2(sx, r.position.y + 20), "STRAIN", DIM)
			c.draw_rect(Rect2(sx, r.position.y + 29, 44, 7), INK)
			c.draw_rect(Rect2(sx + 1, r.position.y + 30, 42. * clampf(mg.strain, 0., 1.), 5), RED if mg.strain > .65 else GOLD)
			F.draw(c, Vector2(sx, r.position.y + 43), "GLASS", DIM)
			for k in 3:
				c.draw_rect(Rect2(sx + k * 14., r.position.y + 52, 10, 8), RED if k < mg.cracks else CYAN)
			hint = "TRACE CLOCKWISE"
		"wires":
			var gap := 28.
			var x0 := ctr.x - (mg.n - 1) * gap / 2.
			var cy := ctr.y + 1.
			for k in mg.n:
				var q := Vector2(roundf(x0 + k * gap), roundf(cy))
				var done: bool = k < mg.at
				var cur: bool = k == mg.at
				plate(Rect2(q - Vector2(10, 10), Vector2(20, 20)), Color("224432") if done else (Color("3a2b62") if cur else Color("1d1730")), GREEN if done else (GOLD if cur else EDGE))
				var ang: float = int(mg.seq[k]) * PI / 2.
				var d := Vector2.from_angle(ang)
				var s := d.orthogonal()
				var col := GREEN if done else (Color.WHITE if cur else DIM)
				c.draw_colored_polygon(PackedVector2Array([q + d * 6., q - d * 2. + s * 5., q - d * 2. - s * 5.]), col)
				c.draw_line(q - d * 5., q, col, 2.)
			hint = "MATCH EACH DIRECTION"
		"prise":
			var bx := r.position.x + 14.
			var bw := wide - 28.
			var by := r.position.y + 24.
			c.draw_rect(Rect2(bx, by, bw, 12), INK)
			var x0 := bx + 1. + (bw - 2.) * maxf(0., mg.zone - mg.half)
			var x1 := bx + 1. + (bw - 2.) * minf(1., mg.zone + mg.half)
			c.draw_rect(Rect2(x0, by + 1, x1 - x0, 10), Color(GREEN, .45))
			c.draw_rect(Rect2(bx + 1, by + 2, (bw - 2.) * clampf(mg.pos, 0., 1.), 8), GOLD)
			for k in mg.n:
				c.draw_rect(Rect2(bx + k * 14., by + 17, 10, 5), GREEN if k < mg.at else Color("342b52"))
			hint = "HOLD, LET GO IN THE GREEN"
	F.centred(c, Vector2(ctr.x, r.end.y - 8), hint, DIM)

# ---------------------------------------------------------------- weapon wheel
func wheel(p: Dictionary) -> void:
	var ctr := Vector2(W, H) / 2. - Vector2(0, 12.)
	var n := D.WHEEL.size()
	var pick: int = g.wheel_pick()
	var r0 := 29.
	var r1 := minf(98., H * .35)
	c.draw_circle(ctr, r1 + 3., Color(INK, .82))
	for k in n:
		var w: String = D.WHEEL[k]
		var a0 := -PI / 2. + (k - .5) * TAU / n + .022
		var a1 := a0 + TAU / n - .044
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
		var mid := ctr + Vector2.from_angle((a0 + a1) / 2.) * (r0 + r1) * .58
		var mod := Color.WHITE if have else Color(.62, .56, .80)
		if have and D.WEAPONS[w].has("mag"):
			mod = Color(D.FINISH[clampi(int(p.get("finish", 0)), 0, D.FINISH.size() - 1)][1])
		icon(D.WEAPONS[w].icon, mid, mod, .85)
		if have and p.ammo.has(w):
			F.centred(c, mid + Vector2(0, 12), "%d/%d" % p.ammo[w], Color.WHITE if hot else TEXT)
		elif have and D.WEAPONS[w].get("gadget", false):
			F.centred(c, mid + Vector2(0, 12), "X%d" % p.gad[w], Color.WHITE if hot else TEXT)
	c.draw_circle(ctr, r0 - 3., Color("3a2f66") if pick < 0 else Color("1b1630"))
	icon("i_hands", ctr + Vector2(0, -3), Color.WHITE if pick < 0 else Color(.5, .5, .6))
	F.centred(c, ctr + Vector2(0, 10), "HANDS", TEXT if pick < 0 else DIM)
	if pick >= 0:
		c.draw_line(ctr + g.wheel_v.normalized() * (r0 - 3.), ctr + g.wheel_v.normalized() * (r0 + 4.), GOLD, 2.)
	if g.wheel_v.length() > 3.:
		var dot: Vector2 = (ctr + g.wheel_v.limit_length(r1 - 10.)).round()
		c.draw_rect(Rect2(dot - Vector2(2, 2), Vector2(5, 5)), INK)
		c.draw_rect(Rect2(dot - Vector2(1, 1), Vector2(3, 3)), GOLD)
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
		mark.call(q.pos, Color(D.CREW[q.slot % 4]))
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
		c.draw_rect(Rect2(bx, y, 6, 4), GREEN if g.ways.has(k) else (GOLD if k in found else Color("3a3056")))
		bx += 8.
	y += 11.
	for k in j.ways:
		if k in found and y < r.end.y - 44.:
			F.draw(c, Vector2(x, y), j.ways[k], GREEN if g.ways.has(k) else TEXT)
			y += 8.
	if found.size() < j.ways.size():
		F.draw(c, Vector2(x, y + 2), "%d MORE. TRY THINGS." % (j.ways.size() - found.size()), DIM)
	F.draw(c, Vector2(x, r.end.y - 34), "UNSEEN X1.5  NO CALL X1.25  FAST X1.15", DIM)
	F.draw(c, Vector2(x, r.end.y - 25), "NO HARM X1.2  NO SHOTS X1.15 (MULTIPLY)", DIM)
	F.draw(c, Vector2(x, r.end.y - 16), "DYING LOSES THE BAG AND THE GEAR.", DIM)

func den_hud() -> void:
	right(Vector2(W - 12, 12), D.money(g.save.bank), GREEN, 2)
	tag(Vector2(W - 12, 27), "IN THE BANK", DIM)
	if int(g.save.runs) < 3:
		strip(Vector2(W / 2., 14), "PICK A JOB AT THE MAP. THE RANGE IS OUT BACK.", TEXT)
	var p: Dictionary = g.local()
	var d: Dictionary = D.WEAPONS[p.w]
	plate(Rect2(8, H - 32, 92, 24))
	var fin := Color(D.FINISH[clampi(int(p.get("finish", 0)), 0, D.FINISH.size() - 1)][1]) if d.has("mag") else Color.WHITE
	icon(d.icon, Vector2(30, H - 20), fin)
	if d.has("mag"):
		F.draw(c, Vector2(52, H - 25), str(p.ammo[p.w][0]), TEXT, 2)
		F.draw(c, Vector2(76, H - 20), "FREE", DIM)
	else:
		F.draw(c, Vector2(52, H - 23), d.name.split(" ")[-1], DIM)
	if int(g.save.runs) < 3:
		var bw := badge_w("wheel")
		var tw := F.width("HOLD  ") + bw + F.width("  FLICK, LET GO") + 10.
		var rx := 108.
		c.draw_rect(Rect2(rx, H - 22, tw, 13), Color(INK, .8))
		F.draw(c, Vector2(rx + 4, H - 18), "HOLD", DIM)
		badge(Vector2(rx + 30, H - 20), "wheel")
		F.draw(c, Vector2(rx + 34 + bw, H - 18), "FLICK, LET GO", DIM)
	if g.net.is_coop():
		F.draw(c, Vector2(12, 38), g.net.status, CYAN)

# ---------------------------------------------------------------- menus
func title() -> void:
	c.draw_rect(Rect2(0, 0, W, H), Color(.03, .02, .06, .55))
	var on := sin(t * 13.) * sin(t * 3.1) < .90
	var sz := Vector2(logo[0].get_size())
	c.draw_texture(logo[0 if on else 1], (Vector2(W / 2., H * .36) - sz / 2.).round())
	if fmod(t, 1.2) < .85:
		F.centred(c, Vector2(W / 2., H * .66), "PRESS ANY BUTTON" if g.pad.on else "PRESS ANY KEY", TEXT, 2)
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
		var hot := is_hot(q, host, buttons.size())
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

func buy_kit(k: String) -> void:
	if k in g.save.kit:
		return
	var price := float(D.KIT[k].price)
	if g.save.bank < price:
		g.snd("uino", Vector2.ZERO, .8, true)
		g.toast("NOT ENOUGH IN THE BANK.", "ffb08a")
		return
	g.save.bank -= price
	g.save.kit.append(k)
	g.local().kit = g.save.kit.duplicate()
	g.snd("till", Vector2.ZERO, .7, true)
	g.set_pile()
	g.store()

func pick_cosmetic(k: String, owned_k: String, arr: Array, i: int) -> void:
	var owned: Array = g.save[owned_k]
	if not (i in owned):
		var price := float(arr[i][2])
		if g.save.bank < price:
			g.snd("uino", Vector2.ZERO, .8, true)
			g.toast("NOT ENOUGH IN THE BANK.", "ffb08a")
			return
		g.save.bank -= price
		owned.append(i)
		g.snd("till", Vector2.ZERO, .7, true)
		g.set_pile()
	g.save[k] = i
	if k == "coat" or k == "mask":
		g.local().look = g.coat_look(int(g.save.coat), int(g.save.mask))
		if k == "mask":
			g.local().mask = true
	elif k == "finish":
		g.local().finish = i
	elif k == "paint":
		if not g.net.is_client():
			g.ev("paint", [i])
		else:
			g.toast("ONLY THE HOST CAN PAINT THE GETAWAY.", "ffd88a")
	g.store()

func rack() -> void:
	var r := Rect2(roundf(W / 2. - 242), maxf(4., H / 2. - 124), 484, 248)
	plate(r)
	F.draw(c, r.position + Vector2(12, 10), "GUNS AND GEAR", GOLD, 2)
	var tabs := ["GUNS & SUPPLIES", "TOOLS", "FINISHES"]
	var tx := r.position.x + 162.
	if g.pad.on:
		badge(Vector2(tx - 20., r.position.y + 10), "wheel")
	for ti in tabs.size():
		var tw := F.width(tabs[ti]) + 14.
		var tr := Rect2(tx, r.position.y + 8, tw, 15)
		var on := rack_tab == ti
		var hot := is_hot(tr, true, buttons.size())
		plate(tr, Color("3c2f6a") if on else (Color("2c2350") if hot else Color("1c1630")), GOLD if on else (PINK if hot else EDGE))
		F.centred(c, tr.get_center() + Vector2(0, .5), tabs[ti], Color.WHITE if on or hot else DIM, 1, false)
		buttons.append([tr, func(): rack_tab = ti; sel = 0])
		tx += tw + 4.
	if g.pad.on:
		badge(Vector2(tx + 2., r.position.y + 10), "dive")
	right(Vector2(r.end.x - 12, r.position.y + 11), D.money(g.save.bank), GREEN, 2)
	if rack_tab == 0:
		rack_guns(r)
	elif rack_tab == 1:
		rack_tools(r)
	else:
		rack_finishes(r)
	close_button(r)

func rack_guns(r: Rect2) -> void:
	var y := r.position.y + 30.
	F.draw(c, Vector2(r.position.x + 12, y), "YOURS FOR GOOD", DIM)
	F.draw(c, Vector2(r.position.x + 294, y), "FOR THE NEXT JOB", DIM)
	y += 10.
	for w in ["pistol", "bat"] + D.SHOP:
		var q := Rect2(r.position.x + 10, y, 278, 25)
		var own: bool = w in g.save.own
		var hot := is_hot(q, not own, buttons.size())
		plate(q, Color("33285a") if hot else Color("221b3c"), PINK if hot else EDGE)
		icon(D.WEAPONS[w].icon, q.position + Vector2(24, 13), Color.WHITE if own or g.save.bank >= D.WEAPONS[w].get("price", 0) else Color(.55, .52, .66))
		F.draw(c, q.position + Vector2(48, 5), D.WEAPONS[w].name, Color.WHITE)
		F.draw(c, q.position + Vector2(48, 15), D.WEAPONS[w].about.left(48), DIM)
		right(q.position + Vector2(272, 5), "YOURS" if own else D.money(D.WEAPONS[w].price), GREEN if own else (GOLD if g.save.bank >= D.WEAPONS[w].price else RED))
		if not own:
			buttons.append([q, buy.bind(w)])
		y += 27.
	y = r.position.y + 40.
	for w in D.SUPPLIES + ["vest"]:
		var q := Rect2(r.position.x + 294, y, 180, 32)
		var hot := is_hot(q, true, buttons.size())
		plate(q, Color("33285a") if hot else Color("221b3c"), PINK if hot else EDGE)
		var vest: bool = w == "vest"
		icon("i_vest" if vest else D.WEAPONS[w].icon, q.position + Vector2(15, 16))
		F.draw(c, q.position + Vector2(30, 5), "VEST" if vest else D.WEAPONS[w].name, Color.WHITE)
		var yy := 14.
		for s in F.wrap("TAKES ONE BULLET FOR YOU." if vest else D.WEAPONS[w].about, 118):
			if yy < 28.:
				F.draw(c, q.position + Vector2(30, yy), s, DIM)
				yy += 7.
		right(q.position + Vector2(174, 5), ("ON" if g.save.vest else D.money(D.VEST)) if vest else D.money(D.WEAPONS[w].price), GOLD)
		if not vest:
			right(q.position + Vector2(174, 22), "HAVE %d" % g.save.stock[w], GREEN if g.save.stock[w] > 0 else DIM)
		buttons.append([q, buy.bind(w)])
		y += 35.
	F.draw(c, Vector2(r.position.x + 12, r.end.y - 14), "ONE SMOKE AND FIVE COINS COME FREE WITH EVERY JOB.", DIM)

func rack_tools(r: Rect2) -> void:
	F.draw(c, Vector2(r.position.x + 12, r.position.y + 30), "BOUGHT ONCE. THEY CHANGE WHAT YOU CAN OPEN ON A JOB.", DIM)
	var keys := D.KIT.keys()
	for i in keys.size():
		var k: String = keys[i]
		var d: Dictionary = D.KIT[k]
		var col := i % 2
		var row := i / 2
		var q := Rect2(r.position.x + 10 + col * 234, r.position.y + 42 + row * 36, 228, 33)
		var own: bool = k in g.save.kit
		var hot := is_hot(q, not own, buttons.size())
		plate(q, Color("33285a") if hot else Color("221b3c"), GOLD if own else (PINK if hot else EDGE))
		icon("i_" + k, q.position + Vector2(18, 16), Color.WHITE if own or g.save.bank >= d.price else Color(.55, .52, .66))
		F.draw(c, q.position + Vector2(36, 5), d.name, Color.WHITE)
		var yy := 14.
		for s in F.wrap(d.about, 184):
			if yy < 29.:
				F.draw(c, q.position + Vector2(36, yy), s, DIM)
				yy += 7.
		right(q.position + Vector2(222, 5), "YOURS" if own else D.money(d.price), GREEN if own else (GOLD if g.save.bank >= d.price else RED))
		if not own:
			buttons.append([q, buy_kit.bind(k)])

func rack_finishes(r: Rect2) -> void:
	F.draw(c, Vector2(r.position.x + 12, r.position.y + 30), "GUN FINISH. APPLIES TO EVERY FIREARM YOU CARRY.", DIM)
	var p: Dictionary = g.local()
	var preview: String = p.w if D.WEAPONS[p.w].has("mag") else "pistol"
	for i in D.FINISH.size():
		var col := i % 3
		var row := i / 3
		var q := Rect2(r.position.x + 12 + col * 155, r.position.y + 46 + row * 82, 148, 74)
		var owned: bool = i in g.save.finishes
		var on: bool = int(g.save.finish) == i
		var hot := is_hot(q, true, buttons.size())
		plate(q, Color("33285a") if hot else Color("221b3c"), GOLD if on else (PINK if hot else EDGE))
		icon(D.WEAPONS[preview].icon, q.position + Vector2(74, 28), Color(D.FINISH[i][1]), 1.6)
		F.centred(c, Vector2(q.get_center().x, q.end.y - 22), D.FINISH[i][0], Color.WHITE if on or hot else TEXT)
		var st := "ON" if on else ("YOURS" if owned else D.money(D.FINISH[i][2]))
		var sc := GOLD if on else (GREEN if owned else (GOLD if g.save.bank >= D.FINISH[i][2] else RED))
		F.centred(c, Vector2(q.get_center().x, q.end.y - 11), st, sc)
		buttons.append([q, pick_cosmetic.bind("finish", "finishes", D.FINISH, i)])

func swatches(head: String, arr: Array, k: String, owned_k: String) -> void:
	var cols := mini(arr.size(), 7)
	var rows := ceili(float(arr.size()) / cols)
	var tw := 58.
	var th := 66.
	var rw := maxf(260., cols * (tw + 4.) + 20.)
	var rh := 58. + rows * (th + 4.)
	var r := Rect2(roundf(W / 2. - rw / 2.), maxf(4., roundf(H / 2. - rh / 2.)), rw, rh)
	plate(r)
	F.draw(c, r.position + Vector2(12, 10), head, GOLD, 2)
	right(Vector2(r.end.x - 12, r.position.y + 11), D.money(g.save.bank), GREEN, 2)
	for i in arr.size():
		var cx := i % cols
		var cy := i / cols
		var q := Rect2(r.position.x + 12 + cx * (tw + 4.), r.position.y + 30 + cy * (th + 4.), tw, th)
		var on := int(g.save[k]) == i
		var owned: bool = i in g.save[owned_k]
		var hot := is_hot(q, true, buttons.size())
		plate(q, Color("33285a") if hot else Color("221b3c"), GOLD if on else (PINK if hot else EDGE))
		var sc := q.get_center() + Vector2(-9, -22)
		c.draw_rect(Rect2(sc, Vector2(18, 18)), INK)
		c.draw_rect(Rect2(sc + Vector2(1, 1), Vector2(16, 16)), Color(arr[i][1]))
		if arr[i].size() > 3 and arr[i][3] is Dictionary:
			var ex: Dictionary = arr[i][3]
			if ex.has("patc"):
				c.draw_rect(Rect2(sc + Vector2(4, 4), Vector2(10, 3)), Color(ex.patc))
				c.draw_rect(Rect2(sc + Vector2(4, 11), Vector2(10, 3)), Color(ex.patc))
			elif ex.has("eyes"):
				c.draw_rect(Rect2(sc + Vector2(4, 6), Vector2(3, 3)), Color(ex.eyes))
				c.draw_rect(Rect2(sc + Vector2(11, 6), Vector2(3, 3)), Color(ex.eyes))
			elif ex.has("nose"):
				c.draw_rect(Rect2(sc + Vector2(7, 8), Vector2(4, 4)), Color(ex.nose))
		var yy := q.position.y + 35.
		for s in F.wrap(arr[i][0], int(tw) - 6):
			if yy < q.end.y - 16.:
				F.centred(c, Vector2(q.get_center().x, yy), s, Color.WHITE if on or hot else TEXT)
				yy += 7.
		var lbl := "ON" if on else ("YOURS" if owned else D.money(arr[i][2]))
		var lcol := GOLD if on else (GREEN if owned else (GOLD if g.save.bank >= arr[i][2] else RED))
		F.centred(c, Vector2(q.get_center().x, q.end.y - 8), lbl, lcol)
		buttons.append([q, pick_cosmetic.bind(k, owned_k, arr, i)])
	close_button(r)

func records() -> void:
	var r := Rect2(roundf(W / 2. - 150), H / 2. - 78, 300, 156)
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
	if float(g.save.get("range", 0.)) > 0.:
		F.draw(c, Vector2(r.position.x + 14, y + 15), "SHOOTING RANGE BEST: %.2fS" % float(g.save.range), CYAN)
	close_button(r)

func radio() -> void:
	var r := Rect2(roundf(W / 2. - 150), H / 2. - 96, 300, 192)
	plate(r)
	F.draw(c, r.position + Vector2(12, 10), "CALL THE CREW", GOLD, 2)
	right(Vector2(r.end.x - 12, r.position.y + 12), g.net.my_name(), GOLD)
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
	if page == "name":
		F.draw(c, Vector2(x, y), "TYPE YOUR NAME (UP TO 12 LETTERS)", TEXT)
		plate(Rect2(x, y + 10, 276, 18), INK)
		F.draw(c, Vector2(x + 7, y + 16), typed + ("_" if fmod(t, .8) < .4 else ""), Color.WHITE)
		button(Rect2(x, y + 36, 130, 18), "SAVE", save_name)
		button(Rect2(x + 146, y + 36, 130, 18), "BACK", func(): page = "")
		return
	if g.net.is_coop():
		for q in g.players:
			F.draw(c, Vector2(x, y), "%d  %s" % [q.slot + 1, q.name], Color(D.CREW[q.slot % 4]))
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
		button(Rect2(x, y + 56, 276, 24), "JOIN SOMEBODY", func(): page = "join"; typed = "", true, "BY ADDRESS OR STEAM LOBBY CODE")
		button(Rect2(x, y + 84, 134, 16), "CHANGE NAME", func(): page = "name"; typed = g.net.my_name())
		if not g.net.steam_lobbies.is_empty():
			var l: Dictionary = g.net.steam_lobbies[0]
			button(Rect2(x, y + 104, 210, 14), "JOIN " + l.name, func(): g.net.join_steam(l.id))
		elif g.net.steam_ready:
			button(Rect2(x, y + 104, 210, 14), "LOOK FOR OPEN LOBBIES", func(): g.net.refresh_steam_lobbies())
	close_button(r)

func slider(r: Rect2, label: String, k: String, top := 1.) -> void:
	var idx := buttons.size()
	var hot := is_hot(r, true, idx)
	F.draw(c, r.position + Vector2(0, 3), label, Color.WHITE if hot else TEXT)
	var b := Rect2(r.position.x + 86, r.position.y + 1, r.size.x - 86, 9)
	plate(b, INK, PINK if hot else EDGE)
	c.draw_rect(Rect2(b.position + Vector2(2, 2), Vector2((b.size.x - 4) * float(g.save[k]) / top, 5)), PINK)
	if not g.pad.on and b.grow(3).has_point(m) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		g.save[k] = clampf(snappedf((m.x - b.position.x) / b.size.x * top, .05), 0., top)
	buttons.append([r, func(): pass])
	sliders.append([idx, k, top])

func pause() -> void:
	var r := Rect2(roundf(W / 2. - 200), maxf(4., H / 2. - 120), 400, 240)
	plate(r)
	F.draw(c, r.position + Vector2(12, 10), "NIGHT OWL" if g.scene == "den" else "ON A JOB", GOLD, 2)
	var x := r.position.x + 12.
	var y := r.position.y + 32.
	button(Rect2(x, y, 134, 18), "CARRY ON", func(): g.menu = "")
	y += 22.
	if g.scene == "job" and not g.net.is_client():
		button(Rect2(x, y, 134, 18), "START THIS JOB OVER", func(): g.goto_map(g.world.name))
		y += 22.
		button(Rect2(x, y, 134, 18), "WALK AWAY", func(): g.goto_map("den"))
		y += 22.
	button(Rect2(x, y, 134, 18), "WINDOW / FULL SCREEN", func(): g.toggle_full())
	y += 22.
	button(Rect2(x, y, 134, 18), "QUIT TO DESKTOP", func():
		g.store()
		get_tree().quit())
	y += 26.
	slider(Rect2(x, y, 154, 12), "SOUND", "vol")
	slider(Rect2(x, y + 14, 154, 12), "MUSIC", "music")
	slider(Rect2(x, y + 28, 154, 12), "SCREEN SHAKE", "shake")
	slider(Rect2(x, y + 42, 154, 12), "RUMBLE", "rumble")
	x = r.position.x + 188.
	y = r.position.y + 30.
	if g.pad.on:
		for l in [["move", "MOVE / CLICK TO RUN"], ["aim", "AIM"], ["fire", "SHOOT / SWING"], ["ads", "STEADY AIM, HANDS UP"], ["wheel", "HOLD: WHEEL / TAP: LAST"], ["use", "USE"], ["alt", "THE OTHER THING"], ["reload", "RELOAD"], ["crouch", "GET LOW"], ["dive", "DIVE, VAULT"], ["throw", "THROW"], ["drop", "PUT DOWN"], ["mask", "MASK"], ["ping", "TAG FOR CREW"], ["plan", "THE PLAN"]]:
			badge(Vector2(x, y - 1.), l[0])
			F.draw(c, Vector2(x + 24, y + 1.), l[1], TEXT)
			y += 13.
	else:
		for l in [["WASD", "MOVE"], ["SHIFT", "RUN. DOORS HIT HARDER"], ["C", "GET LOW"], ["SPACE", "DIVE, VAULT, GLASS"], ["MOUSE", "AIM, SHOOT, SWING"], ["RMB", "STEADY AIM, HANDS UP"], ["Q", "HOLD: WHEEL / TAP: LAST"], ["R", "RELOAD"], ["E / F", "USE / THE OTHER THING"], ["G", "THROW WHAT YOU HOLD"], ["X", "PUT DOWN"], ["V", "MASK"], ["T / MMB", "TAG FOR CREW"], ["TAB", "THE PLAN"], ["F11", "WINDOW"]]:
			F.draw(c, Vector2(x, y), l[0], GOLD)
			F.draw(c, Vector2(x + 54, y), l[1], TEXT)
			y += 12.

func ending() -> void:
	var a := clampf(g.over_t * 2.2 - .4, 0., 1.)
	if g.over == "dead":
		c.draw_rect(Rect2(0, 0, W, H), Color(.10, .0, .04, .35 * a))
		c.draw_rect(Rect2(0, roundf(H * .34 - 22), W, 58), Color(INK, .86 * a))
		c.draw_rect(Rect2(0, roundf(H * .60 - 14), W, 44), Color(INK, .86 * a))
		F.centred(c, Vector2(W / 2., H * .34), "THAT DIDN'T WORK", Color(RED, a), 4)
		F.centred(c, Vector2(W / 2., H * .34 + 26), "%s IN   %s LEFT BEHIND" % [clock(g.result.t), D.money(g.result.take)], Color(TEXT, a))
		if not g.net.is_client():
			var bw1 := badge_w("again")
			var w1 := bw1 + 8. + F.width("GO AGAIN", 2)
			badge(Vector2(W / 2. - w1 / 2., H * .60 - 4.), "again", a)
			F.draw(c, Vector2(W / 2. - w1 / 2. + bw1 + 8., H * .60 - 5.), "GO AGAIN", Color(Color.WHITE, a), 2)
			var bw2 := badge_w("ok")
			var w2 := bw2 + 6. + F.width("BACK TO THE HIDEOUT")
			badge(Vector2(W / 2. - w2 / 2., H * .60 + 14.), "ok", a)
			F.draw(c, Vector2(W / 2. - w2 / 2. + bw2 + 6., H * .60 + 16.), "BACK TO THE HIDEOUT", Color(DIM, a))
		else:
			F.centred(c, Vector2(W / 2., H * .60), "WAITING FOR THE HOST", Color(DIM, a))
		return
	c.draw_rect(Rect2(0, 0, W, H), Color(.03, .02, .06, .6 * a))
	if a < .5:
		return
	var res: Dictionary = g.result
	var step_y := 10. if res.lines.size() > 6 else 11.
	var tall: float = minf(H - 12., 152. + res.lines.size() * step_y)
	var r := Rect2(roundf(W / 2. - 165), maxf(6., roundf(H / 2. - tall / 2.)), 330, tall)
	plate(r)
	F.centred(c, Vector2(W / 2., r.position.y + 18), "CLEAN AWAY" if res.take > 0. else "EMPTY HANDED", GOLD, 4)
	var y := r.position.y + 38.
	var shown := int(count * (res.lines.size() + 1.6))
	for k in res.lines.size():
		if k > shown:
			break
		var l: Array = res.lines[k]
		var col := TEXT if k == 0 else (RED if l[1] < 0. else CYAN)
		F.draw(c, Vector2(r.position.x + 16, y), l[0], col)
		if l.size() >= 3:
			right(Vector2(r.end.x - 68, y), "X%.2f" % float(l[2]), GOLD)
		right(Vector2(r.end.x - 16, y), ("+" if k > 0 and l[1] >= 0. else "") + D.money(l[1]), col)
		y += step_y
	c.draw_rect(Rect2(r.position.x + 16, y, r.size.x - 32, 1), EDGE)
	y += 6.
	if shown >= res.lines.size():
		F.draw(c, Vector2(r.position.x + 16, y + 3), "TO THE BANK", DIM)
		if float(res.get("mult", 1.)) > 1.01:
			F.draw(c, Vector2(r.position.x + 88, y + 3), "X%.2f" % float(res.mult), GOLD)
		right(Vector2(r.end.x - 16, y), D.money(res.total), GREEN if res.total >= 0. else RED, 3)
		y += 22.
		F.draw(c, Vector2(r.position.x + 16, y), "TIME " + clock(res.t), TEXT)
		if res.get("new_time", false):
			F.draw(c, Vector2(r.position.x + 70, y), "FASTEST YET", GOLD)
		if res.get("new_cash", false):
			right(Vector2(r.end.x - 16, y), "BIGGEST YET", GOLD)
		y += 11.
		var nm: String = res.map
		F.draw(c, Vector2(r.position.x + 16, y), "WAYS THIS TIME", DIM)
		y += 8.
		var line := ""
		var n := 0
		for k in g.ways:
			line += ("" if line == "" else ", ") + D.JOBS[nm].ways[k]
		for s in F.wrap(line if line != "" else "NONE. JUST WALKED IN.", 296):
			if n < 3 and y < r.end.y - 24.:
				F.draw(c, Vector2(r.position.x + 16, y), s, TEXT)
				y += 8.
				n += 1
	if not g.net.is_client():
		var bw1 := badge_w("again")
		badge(Vector2(r.position.x + 16, r.end.y - 16), "again")
		F.draw(c, Vector2(r.position.x + 20 + bw1, r.end.y - 14), "SAME JOB AGAIN", TEXT)
		var bw2 := badge_w("ok")
		var rw := F.width("BACK TO THE HIDEOUT")
		badge(Vector2(r.end.x - 20 - rw - bw2, r.end.y - 16), "ok")
		right(Vector2(r.end.x - 16, r.end.y - 14), "BACK TO THE HIDEOUT", Color.WHITE)

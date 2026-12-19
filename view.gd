extends Node
# Draws the location. World, light and sight are separate low-resolution passes that the composite
# shader joins; the result is blown up by a whole number so every pixel stays square.
const D = preload("res://defs.gd")
const People = preload("res://people.gd")
const F = preload("res://font.gd")
const PX := 24.
const INK := Color("110c19")

var g
var vw: SubViewport            # albedo, with emission stored above 2.0
var vl: SubViewport            # light, half size
var vv: SubViewport            # what the player can see
var vd: SubViewport            # marks that stay on the floor
var vc: SubViewport            # final image at pixel size
var screen: TextureRect
var comp: ShaderMaterial
var mat_on: ShaderMaterial
var mat_off: ShaderMaterial
var mat_light: ShaderMaterial
var mat_decal: ShaderMaterial
var atlas: Texture2D
var root: Node2D
var ys: Node2D
var ground: Sprite2D
var decal: Sprite2D
var under: Node2D
var over: Node2D
var lroot: Node2D
var lamb: Node2D
var lpoly: Node2D
var ldyn: Node2D
var shade: Node2D
var stamp: Node2D
var glowtex: GradientTexture2D
var wall_nodes := {}
var obj_nodes := {}
var win_nodes := {}
var figs := {}
var lnodes: Array = []
var ldead := {}
var lqueue: Array = []
var scale_px := 4
var size := Vector2i(640, 288)
var origin := Vector2.ZERO
var scr_off := Vector2.ZERO
var occ: Array = []
var occ_v := -1
var parts: Array = []
var stamps: Array = []
var flashes: Array = []
var tracers: Array = []
var puffs: Array = []
var knocks := {}
var prev_cam := Vector2.ZERO
var last_cam := Vector2.ZERO
var rng := RandomNumberGenerator.new()
var white := 0.
var blind := 0.
var t := 0.
var eye := Vector2.ZERO

class Fig extends Node2D:
	var v
	var fn: String
	var d
	var i := 0
	func _draw() -> void:
		v.call(fn, self)

func _ready() -> void:
	atlas = load("res://assets/atlas.png")
	mat_on = ShaderMaterial.new()
	mat_on.shader = load("res://shaders/sprite.gdshader")
	mat_on.set_shader_parameter("emi", load("res://assets/atlas_e.png"))
	mat_off = mat_on.duplicate()
	mat_off.set_shader_parameter("glow", 0.)
	mat_light = ShaderMaterial.new()
	mat_light.shader = load("res://shaders/light.gdshader")
	mat_decal = ShaderMaterial.new()
	mat_decal.shader = load("res://shaders/decal.gdshader")
	comp = ShaderMaterial.new()
	comp.shader = load("res://shaders/composite.gdshader")
	var gr := Gradient.new()
	gr.set_color(0, Color.WHITE)
	gr.set_color(1, Color(1, 1, 1, 0))
	gr.add_point(.45, Color(1, 1, 1, .36))
	glowtex = GradientTexture2D.new()
	glowtex.gradient = gr
	glowtex.fill = GradientTexture2D.FILL_RADIAL
	glowtex.fill_from = Vector2(.5, .5)
	glowtex.fill_to = Vector2(1., .5)
	glowtex.width = 128
	glowtex.height = 128
	vc = port(false)
	add_child(vc)
	vw = port(true)
	vl = port(true)
	vv = port(false)
	vd = port(false)
	vd.transparent_bg = true
	for p in [vd, vw, vl, vv]:
		vc.add_child(p)
	var cr := ColorRect.new()
	cr.material = comp
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	vc.add_child(cr)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color("07050c")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	screen = TextureRect.new()
	screen.texture = vc.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.add_child(screen)
	stamp = fig("draw_stamps", null)
	vd.add_child(stamp)
	lroot = Node2D.new()
	vl.add_child(lroot)
	shade = fig("draw_shade", null)
	vv.add_child(shade)
	get_window().size_changed.connect(resize)
	resize()

func port(hdr: bool) -> SubViewport:
	var p := SubViewport.new()
	p.use_hdr_2d = hdr
	p.disable_3d = true
	p.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	p.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	p.msaa_2d = Viewport.MSAA_DISABLED
	p.gui_disable_input = true
	return p

func fig(fn: String, d, i := 0) -> Fig:
	var f := Fig.new()
	f.v = self
	f.fn = fn
	f.d = d
	f.i = i
	return f

func resize() -> void:
	var win := Vector2(get_window().size)
	scale_px = maxi(1, roundi(win.y / 276.))
	var h := ceili(win.y / scale_px)
	var w := mini(ceili(win.x / scale_px), int(h * 2.42))
	size = Vector2i(w + 2, h + 2)
	if size.x % 2 == 1:
		size.x += 1
	if size.y % 2 == 1:
		size.y += 1
	for p in [vc, vw, vv]:
		p.size = size
	vl.size = size / 2
	screen.size = Vector2(size) * scale_px
	comp.set_shader_parameter("size", Vector2(size))

# ---------------------------------------------------------------- building a location
func build() -> void:
	var w = g.world
	for n in [root, lamb, lpoly, ldyn]:
		if n != null:
			n.queue_free()
	for d in [wall_nodes, obj_nodes, win_nodes, figs, knocks, ldead]:
		d.clear()
	for a in [parts, stamps, flashes, tracers, puffs, lnodes, lqueue]:
		a.clear()
	white = 0.
	blind = 0.
	root = Node2D.new()
	vw.add_child(root)
	ground = Sprite2D.new()
	ground.texture = load("res://assets/%s_ground.png" % w.name)
	ground.centered = false
	root.add_child(ground)
	var px := Vector2i(w.size * PX)
	vd.size = px
	vd.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	vd.render_target_update_mode = SubViewport.UPDATE_ONCE
	stamp.queue_redraw()
	decal = Sprite2D.new()
	decal.texture = vd.get_texture()
	decal.centered = false
	decal.material = mat_decal
	root.add_child(decal)
	under = fig("draw_under", null)
	root.add_child(under)
	ys = Node2D.new()
	ys.y_sort_enabled = true
	root.add_child(ys)
	over = fig("draw_over", null)
	root.add_child(over)
	var wt: Texture2D = load("res://assets/%s_walls.png" % w.name)
	for i in w.walls.size():
		var wl: Dictionary = w.walls[i]
		var s := Sprite2D.new()
		var x0 := roundf(wl.rect.position.x * PX)
		var y0 := roundf(wl.rect.position.y * PX)
		var x1 := roundf(wl.rect.end.x * PX)
		var y1 := roundf(wl.rect.end.y * PX)
		s.texture = wt
		s.centered = false
		s.region_enabled = true
		s.region_rect = Rect2(x0, y0 - wl.r, x1 - x0, y1 - y0 + wl.r)
		s.position = Vector2(x0, y1)
		s.offset = Vector2(0, -s.region_rect.size.y)
		ys.add_child(s)
		wall_nodes[i] = s
	for i in w.objs.size():
		obj_added(i)
	for i in w.windows.size():
		var wi: Dictionary = w.windows[i]
		var f := fig("draw_window", wi, i)
		f.position = Vector2(wi.rect.position.x, wi.rect.end.y) * PX
		ys.add_child(f)
		win_nodes[i] = f
	for i in w.doors.size():
		var f := fig("draw_door", w.doors[i], i)
		ys.add_child(f)
		figs["d%d" % i] = f
	comp.set_shader_parameter("wet_t", load("res://assets/%s_wet.png" % w.name))
	comp.set_shader_parameter("map_px", w.size * PX)
	comp.set_shader_parameter("rain", 1. if g.scene == "job" else 0.)
	var rs := PackedVector4Array()
	for r in w.rooms:
		var b := room_px(r)
		rs.append(Vector4(b.position.x, b.position.y, b.end.x, b.end.y))
	comp.set_shader_parameter("room_n", rs.size())
	rs.resize(10)
	comp.set_shader_parameter("rooms", rs)
	lamb = fig("draw_ambient", null)
	lroot.add_child(lamb)
	lpoly = Node2D.new()
	lroot.add_child(lpoly)
	ldyn = fig("draw_dyn", null)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ldyn.material = add
	lroot.add_child(ldyn)
	occluders()
	for i in w.lights.size():
		var l: Dictionary = w.lights[i]
		var m := MeshInstance2D.new()
		m.material = mat_light
		m.position = Vector2(l.x, l.y) * PX
		m.modulate = Color.WHITE
		lpoly.add_child(m)
		lnodes.append(m)
		light_mesh(i)
	occ_v = w.solid_version
	prev_cam = g.cam
	last_cam = g.cam
	if g.scene == "den":
		dirt()

func dirt() -> void:
	rng.seed = 4
	for k in 50:
		stamps.append(["dot", Vector2(rng.randf_range(1.2, 27.5), rng.randf_range(2.5, 17.2)), Color(0, 0, 0, .10), rng.randi_range(1, 3)])

func room_px(r: Dictionary) -> Rect2:
	var up := 12.
	for wl in g.world.walls:
		if wl.o == "h" and absf(wl.rect.position.y + .5 - r.rect.position.y) < .05 and wl.rect.position.x < r.rect.end.x and wl.rect.end.x > r.rect.position.x:
			up = 12. + wl.r
			break
	return Rect2(r.rect.position.x * PX - 12., r.rect.position.y * PX - up, r.rect.size.x * PX + 24., r.rect.size.y * PX + up + 12.)

func obj_added(i: int) -> void:
	var s := Sprite2D.new()
	s.texture = atlas
	s.centered = false
	s.region_enabled = true
	s.material = mat_on
	ys.add_child(s)
	obj_nodes[i] = s
	obj_changed(i)

func sprite_for(o: Dictionary) -> String:
	var k: String = o.k
	if not g.world.power and String(o.base).begins_with("sign_"):
		k = o.base + "_off"
	return k if g.world.meta.has(k) else o.base

func obj_changed(i: int) -> void:
	var o: Dictionary = g.world.objs[i]
	var s: Sprite2D = obj_nodes.get(i)
	if s == null:
		return
	var m: Array = g.world.meta[sprite_for(o)]
	s.visible = not o.gone
	s.region_rect = Rect2(m[0], m[1], m[2], m[3])
	s.flip_h = o.flip
	var at: Vector2 = (o.pos * PX).round()
	var base: float = at.y + m[7]
	if o.z > 0.:
		for q in g.world.objs:
			if q.z == 0. and q.solid and Rect2(q.pos, Vector2(q.w, q.d)).grow(.05).has_point(g.world.ocentre(o)):
				base = maxf(base, roundf(q.pos.y * PX) + q.d * PX + 1.)
	elif o.wall:
		base += 1.
	elif o.base in ["vent", "bench"] or o.base.begins_with("trash"):
		base = at.y + 2.
	s.position = Vector2(at.x, base)
	s.offset = Vector2(-m[4], -m[5] + at.y - base - o.z)
	if o.flip:
		s.offset.x = -(m[2] - m[4] - m[6])
	s.material = mat_off if not g.world.power and needs_power(o) else mat_on
	if o.st == "x" and o.k == o.base and o.def.has("hp"):
		s.modulate = Color(.62, .6, .68)

func needs_power(o: Dictionary) -> bool:
	if o.car or o.base in ["payphone", "lamp", "radio", "bottle"] or String(o.base).begins_with("newsbox"):
		return false
	return not (o.base == "walllamp" and not g.world.indoors(o.pos + Vector2(0, -1)))

func power_changed() -> void:
	for i in obj_nodes:
		obj_changed(i)
	for i in lnodes.size():
		light_mesh(i)

func light_off(i: int) -> void:
	ldead[i] = true
	lnodes[i].visible = false

func wall_gone(i: int) -> void:
	var wl: Dictionary = g.world.walls[i]
	wall_nodes[i].visible = false
	var rc: Rect2 = wl.rect
	for k in int(rc.get_area() * 26.) + 6:
		stamps.append(["dot", rc.position + Vector2(rng.randf_range(-.25, rc.size.x + .25), rng.randf_range(-.25, rc.size.y + .3)), Color(["564c66", "6e3f4a", "8a5560", "3a3048", "9a94a6"][rng.randi() % 5]), rng.randi_range(1, 4)])
	for k in maxi(1, int(maxf(rc.size.x, rc.size.y))):
		var s := Sprite2D.new()
		var m: Array = g.world.meta["rubble%d" % rng.randi_range(0, 2)]
		s.texture = atlas
		s.material = mat_on
		s.centered = false
		s.region_enabled = true
		s.region_rect = Rect2(m[0], m[1], m[2], m[3])
		var at := (rc.position + Vector2(rng.randf_range(-.4, rc.size.x - .4), rng.randf_range(0., rc.size.y))) * PX
		s.position = at.round() + Vector2(0, -4)
		s.offset = Vector2(-m[4], -m[5])
		s.flip_h = rng.randf() < .5
		ys.add_child(s)
	burst("brick", rc.get_center(), Vector2.ZERO, 18)

func window_gone(i: int) -> void:
	var w: Dictionary = g.world.windows[i]
	if win_nodes.has(i):
		win_nodes[i].queue_redraw()
	var c: Vector2 = w.rect.get_center()
	for k in 26:
		var p := Vector2(rng.randf_range(w.rect.position.x, w.rect.end.x), rng.randf_range(w.rect.position.y, w.rect.end.y))
		spawn(p, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(.5, 3.4), rng.randf_range(4, 16), Color(["bff4f0", "e8ffff", "7fc8d0"][k % 3]), 1 + k % 2, true)
	flashes.append({"pos": c, "r": 1.2, "col": Color("bfeaff"), "e": .25, "t": .08, "T": .08})

func dazzle(k: float) -> void:
	blind = maxf(blind, clampf(k, 0., 1.1))

# ---------------------------------------------------------------- light
func occluders() -> void:
	# neighbouring wall segments merge into long boxes, so a light only has a handful to think about
	occ.clear()
	var w = g.world
	var raw := []
	for wl in w.walls:
		if wl.broken:
			continue
		var rc: Rect2 = wl.rect
		if wl.o == "h":
			raw.append([rc.position.x, rc.position.y - wl.r / PX, rc.size.x, wl.t / PX, "h"])
		else:
			raw.append([rc.position.x, rc.position.y, rc.size.x, rc.size.y, "v"])
	for d in w.doors:
		if d.mat == "glass" or not w.shut(d):
			continue
		var rc: Rect2 = d.rect
		if d.o == "h":
			var r := .42
			var th := .25
			for wl in w.walls:
				if wl.o == "h" and not wl.broken and absf(wl.rect.position.y - rc.position.y) < .3 and (absf(wl.rect.end.x - rc.position.x) < .1 or absf(wl.rect.position.x - rc.end.x) < .1):
					r = rc.position.y - wl.rect.position.y + wl.r / PX
					th = wl.t / PX
			raw.append([rc.position.x, rc.position.y - r, rc.size.x, th, "h"])
		else:
			raw.append([rc.get_center().x - .25, rc.position.y, .5, rc.size.y, "v"])
	raw.sort_custom(func(a, b): return [a[4], a[1], a[0]] < [b[4], b[1], b[0]] if a[4] == "h" else [a[4], a[0], a[1]] < [b[4], b[0], b[1]])
	for a in raw:
		if not occ.is_empty():
			var l: Array = occ[-1]
			if a[4] == "h" and l[4] == "h" and absf(l[1] - a[1]) < .01 and absf(l[3] - a[3]) < .01 and absf(l[0] + l[2] - a[0]) < .02:
				l[2] += a[2]
				continue
			if a[4] == "v" and l[4] == "v" and absf(l[0] - a[0]) < .01 and absf(l[2] - a[2]) < .01 and absf(l[1] + l[3] - a[1]) < .02:
				l[3] += a[3]
				continue
		occ.append(a.duplicate())
	occ = occ.map(func(a): return Rect2(a[0], a[1], a[2], a[3]))

func light_mesh(i: int) -> void:
	var l: Dictionary = g.world.lights[i]
	var node: MeshInstance2D = lnodes[i]
	node.visible = not ldead.has(i) and (l.power == "" or g.world.power)
	if not node.visible:
		return
	var c := Vector2(l.x, l.y)
	var pts := fan(c, l.r)
	var v := PackedVector2Array([Vector2.ZERO])
	var uv := PackedVector2Array([Vector2.ZERO])
	var col := PackedColorArray()
	for p in pts:
		v.append((p - c) * PX)
		uv.append((p - c) / l.r)
	var lc := Color(l.col) * float(l.e) * 1.5
	lc.a = 1.
	col.resize(v.size())
	col.fill(lc)
	var idx := PackedInt32Array()
	for k in pts.size():
		idx.append_array([0, k + 1, (k + 1) % pts.size() + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	node.mesh = m

# The lit shape around a point: rays to every nearby corner, stopped by the first wall.
func fan(c: Vector2, r: float) -> PackedVector2Array:
	var near := []
	for rc: Rect2 in occ:
		if c.distance_squared_to(c.clamp(rc.position, rc.end)) < r * r and not rc.has_point(c):
			near.append(rc)
	var angs := PackedFloat32Array()
	for k in 28:
		angs.append(-PI + TAU * k / 28.)
	for rc: Rect2 in near:
		for q in [rc.position, Vector2(rc.end.x, rc.position.y), rc.end, Vector2(rc.position.x, rc.end.y)]:
			if q.distance_squared_to(c) < r * r * 1.3:
				var a: float = (q - c).angle()
				angs.append(a - .0012)
				angs.append(a + .0012)
	angs.sort()
	var out := PackedVector2Array()
	for a in angs:
		var dir := Vector2.from_angle(a)
		var best := r
		for rc: Rect2 in near:
			var h: float = g.combat.cross(rc, c, dir, best)
			if h >= 0.:
				best = minf(best, h + .10)
		out.append(c + dir * best)
	return out

func draw_ambient(c: Node2D) -> void:
	var w = g.world
	var a: Array = w.data.ambient
	var sky := Color(a[0], a[1], a[2])
	c.draw_rect(Rect2(Vector2(-400, -400), w.size * PX + Vector2(800, 800)), sky)
	var rs: Array = w.rooms.duplicate()
	rs.sort_custom(func(x, y): return x.rect.position.y < y.rect.position.y)
	for r in rs:
		var col: Color = r.lit
		if r.power != "" and not w.power:
			col = Color(.20, .22, .36)
		c.draw_rect(room_px(r), Color(col.r, col.g, col.b))

func pool_of(c: Node2D, pos: Vector2, r: float, col: Color) -> void:
	c.draw_texture_rect(glowtex, Rect2((pos + Vector2(0, -.4)) * PX - Vector2(r, r) * PX, Vector2(r, r) * 2. * PX), false, col)

func draw_dyn(c: Node2D) -> void:
	# a little light goes with everybody, so nobody is ever just a black shape on a black road
	for p in g.players:
		if p.vent <= 0.:
			pool_of(c, rp(p), 3.2 if p.slot == g.me else 2., Color(.48, .49, .58) if p.slot == g.me else Color(.22, .26, .32))
	for n in g.npcs.list:
		if n.get("vis", 0.) > .05:
			var k: float = n.vis * (.34 if n.kind in ["cop", "swat"] else .20)
			pool_of(c, rp(n), 1.5, Color(k, k, k * 1.1))
	for f in flashes:
		var k: float = clampf(f.t / f.T, 0., 1.)
		var r: float = f.r * PX
		var col: Color = f.col * float(f.e) * k * 1.4
		col.a = 1.
		c.draw_texture_rect(glowtex, Rect2(f.pos * PX - Vector2(r, r), Vector2(r, r) * 2.), false, col)
	for n in g.npcs.list:
		if n.kind in ["cop", "swat"] and g.npcs.upright(n) or (n.kind in ["guard", "watchman"] and not g.world.power and g.npcs.upright(n)):
			torch(c, rp(n), n.face)
	for o in g.world.objs:
		if o.base == "cruiser" and not o.gone:
			beacon(c, o.pos)
	for q in g.npcs.cruisers:
		if not q.done:
			beacon(c, q.pos)
	for ch in g.combat.charges:
		if ch.beep > .1:
			c.draw_texture_rect(glowtex, Rect2(ch.pos * PX - Vector2(26, 26), Vector2(52, 52)), false, Color(.9, .1, .1))
	if g.jam_t > 0. and fmod(t * 2.4, 1.) < .5:
		c.draw_texture_rect(glowtex, Rect2(g.jam_at * PX - Vector2(28, 28), Vector2(56, 56)), false, Color(.25, .85, .95))

func beacon(c: Node2D, pos: Vector2) -> void:
	var at := (pos + Vector2(2.3, .95)) * PX
	var a := fmod(t * 3.2, 1.) < .5
	var r := 150.
	c.draw_texture_rect(glowtex, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.), false, Color(.95, .12, .18) if a else Color(.15, .3, 1.))

func torch(c: Node2D, pos: Vector2, face: float) -> void:
	var from := pos + Vector2(0, -.25)
	var pts := PackedVector2Array([from * PX])
	var cols := PackedColorArray([Color(.75, .72, .6)])
	for k in 15:
		var a := face + (k / 14. - .5) * .95
		var d: float = g.world.ray(pos, Vector2.from_angle(a), 8.)
		pts.append((from + Vector2.from_angle(a) * d) * PX)
		cols.append(Color(.75, .72, .6) * maxf(0., 1. - d / 8.) * .8)
	for k in 14:
		c.draw_primitive(PackedVector2Array([pts[0], pts[k + 1], pts[k + 2]]), PackedColorArray([cols[0], cols[k + 1], cols[k + 2]]), PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]))

# ---------------------------------------------------------------- sight
func draw_shade(c: Node2D) -> void:
	c.draw_rect(Rect2(origin - Vector2(8, 8), Vector2(size) + Vector2(16, 16)), Color.WHITE)
	if g.local().dead or g.scene == "den":
		return
	var e := eye
	var pts := PackedVector2Array()
	for rc: Rect2 in occ:
		if rc.grow(.02).has_point(e) or e.distance_squared_to(e.clamp(rc.position, rc.end)) > 700.:
			continue
		var a := rc.position
		var b := rc.end
		var q := [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
		# only the sides facing away from you throw a shadow, so you still see the wall itself
		if e.y > a.y: quad(pts, q[0], q[1], e)
		if e.x < b.x: quad(pts, q[1], q[2], e)
		if e.y < b.y: quad(pts, q[2], q[3], e)
		if e.x > a.x: quad(pts, q[3], q[0], e)
	for d in g.world.doors:
		if d.broken or d.mat == "glass" or d.slide or g.world.shut(d):
			continue
		var up := Vector2(0, -.25)
		quad(pts, d.pivot + up, g.world.door_tip(d) + up, e)
	if pts.size() > 0:
		var cols := PackedColorArray()
		cols.resize(pts.size())
		cols.fill(Color.BLACK)
		var idx := PackedInt32Array(range(pts.size()))
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), idx, pts, cols)

func quad(out: PackedVector2Array, a: Vector2, b: Vector2, e: Vector2) -> void:
	var a2 := a + (a - e).normalized() * 60.
	var b2 := b + (b - e).normalized() * 60.
	for p in [a, b, b2, a, b2, a2]:
		out.append(p * PX)

# ---------------------------------------------------------------- frame
func rp(p: Dictionary) -> Vector2:
	return p.prev.lerp(p.pos, Engine.get_physics_interpolation_fraction()) if p.prev.distance_squared_to(p.pos) < 1. else p.pos

func _physics_process(_dt: float) -> void:
	prev_cam = last_cam
	last_cam = g.cam

func _process(dt: float) -> void:
	if g.world == null or root == null:
		return
	t += dt
	var sdt: float = dt * g.tscale * (0. if g.stop_t > 0. or (g.menu == "pause" and not g.net.is_coop()) else 1.)
	var fr := Engine.get_physics_interpolation_fraction()
	var me: Dictionary = g.local()
	eye = rp(me) + Vector2(0, -.58)
	# camera
	var cam: Vector2 = prev_cam.lerp(last_cam, fr) if prev_cam.distance_to(last_cam) < 3. else last_cam
	var sh: Vector2 = Vector2(sin(t * 71.), cos(t * 83.)) * g.shake * g.shake * 11. * float(g.save.shake)
	var c: Vector2 = cam * PX + g.kick * float(g.save.shake) + sh
	var half := Vector2(size) * .5
	var lim: Vector2 = g.world.size * PX
	for k in 2:
		c[k] = clampf(c[k], half[k] - 4., lim[k] - half[k] + 4.) if lim[k] > size[k] else lim[k] * .5
	var tl := c - half
	origin = tl.floor()
	var frac := tl - origin
	var win := Vector2(get_window().size)
	scr_off = ((win - Vector2(size - Vector2i(2, 2)) * scale_px) * .5 - (frac + Vector2(0, 0)) * scale_px).round()
	screen.position = scr_off
	var tr := Transform2D(0., -origin)
	vw.canvas_transform = tr
	vv.canvas_transform = tr
	vl.canvas_transform = Transform2D(0., Vector2(.5, .5), 0., -origin * .5)
	if not g.pad.on:
		g.mouse = (get_window().get_mouse_position() - scr_off) / scale_px / PX + origin / PX
	# doors and walls changed
	if occ_v != g.world.solid_version:
		occ_v = g.world.solid_version
		var old := occ.duplicate()
		occluders()
		var moved := []
		for rc in old:
			if not occ.has(rc):
				moved.append(rc)
		for rc in occ:
			if not old.has(rc):
				moved.append(rc)
		for i in lnodes.size():
			var l: Dictionary = g.world.lights[i]
			var lp := Vector2(l.x, l.y)
			if moved.any(func(rc): return lp.distance_to(lp.clamp(rc.position, rc.end)) < l.r) and not lqueue.has(i):
				lqueue.append(i)
		lqueue.sort_custom(func(a, b): return Vector2(g.world.lights[a].x, g.world.lights[a].y).distance_squared_to(cam) < Vector2(g.world.lights[b].x, g.world.lights[b].y).distance_squared_to(cam))
		lamb.queue_redraw()
	for k in mini(2, lqueue.size()):
		light_mesh(lqueue.pop_front())
	for i in lnodes.size():
		if g.world.lights[i].get("flick", false):
			lnodes[i].modulate = Color.WHITE * (.35 if sin(t * 31.) * sin(t * 7.3 + i) > .62 else 1.)
	step_parts(sdt)
	sync_people(dt)
	for i in g.world.doors.size():
		var d: Dictionary = g.world.doors[i]
		var f: Fig = figs["d%d" % i]
		var y: float = maxf(d.pivot.y, g.world.door_tip(d).y) if not d.slide else d.rect.end.y - .02
		f.position = Vector2(0, roundf(y * PX) + 1.)
		f.queue_redraw()
	for i in knocks.keys():
		knocks[i][1] -= sdt
		var s: Sprite2D = obj_nodes[i]
		if knocks[i][1] <= 0.:
			knocks.erase(i)
			obj_changed(i)
		else:
			obj_changed(i)
			s.offset += (knocks[i][0] * sin(knocks[i][1] * 60.) * 1.6).round()
	fade_tall(me)
	for f in flashes:
		f.t -= sdt
	flashes = flashes.filter(func(f): return f.t > 0.)
	for q in tracers:
		q.t -= sdt
	tracers = tracers.filter(func(q): return q.t > 0.)
	under.queue_redraw()
	over.queue_redraw()
	ldyn.queue_redraw()
	shade.queue_redraw()
	if not stamps.is_empty():
		stamp.queue_redraw()
		vd.render_target_update_mode = SubViewport.UPDATE_ONCE
	white = maxf(0., white - dt * 5.)
	blind = maxf(0., blind - dt * .48)
	var red: float = g.hud.red if g.hud != null else 0.
	comp.set_shader_parameter("world_t", vw.get_texture())
	comp.set_shader_parameter("light_t", vl.get_texture())
	comp.set_shader_parameter("vision_t", vv.get_texture())
	comp.set_shader_parameter("origin", origin)
	comp.set_shader_parameter("t", t)
	comp.set_shader_parameter("hurt", red * .7 + (.22 if me.hp == 1 and g.scene == "job" and not me.dead else 0.) * (.7 + .3 * sin(t * 5.)))
	comp.set_shader_parameter("grey", 1. if g.over == "dead" else (.55 if g.wheel else 0.))
	comp.set_shader_parameter("flash", maxf(white, clampf(blind, 0., 1.)))
	comp.set_shader_parameter("alarm", maxf(0., sin(t * 6.)) * .5 if g.heat >= 2 and g.over == "" and g.scene == "job" and g.wave == 0 and g.alarm_kind in ["loud", "fire"] else 0.)

# Anything tall you are standing behind goes glassy, so you never lose yourself.
func fade_tall(me: Dictionary) -> void:
	var p := rp(me) * PX
	for i in obj_nodes:
		var o: Dictionary = g.world.objs[i]
		if o.h < 18 or o.wall or o.gone:
			continue
		var s: Sprite2D = obj_nodes[i]
		var hide: bool = p.y + 4. < s.position.y and p.y > s.position.y - o.h - o.d * PX - 4. and p.x > s.position.x - 6. and p.x < s.position.x + o.w * PX + 6.
		s.modulate.a = move_toward(s.modulate.a, .42 if hide else 1., .08)

func sync_people(dt: float) -> void:
	var live := {}
	for p in g.players:
		live["p%d" % p.slot] = p
	for n in g.npcs.list:
		if n.state != "gone":
			live["n%d" % n.id] = n
	for k in figs.keys():
		if not live.has(k) and not k.begins_with("d"):
			figs[k].queue_free()
			figs.erase(k)
	var me: Dictionary = g.local()
	for k in live:
		var p: Dictionary = live[k]
		if not figs.has(k):
			var f := fig("draw_person", p)
			ys.add_child(f)
			figs[k] = f
			p.vis = 1. if k.begins_with("p") else 0.
		var f: Fig = figs[k]
		f.d = p
		p.rpos = rp(p)
		if k.begins_with("n"):
			var see: bool = me.dead or g.world.los(eye + Vector2(0, .58), p.pos, false, false)
			p.vis = move_toward(p.get("vis", 0.), 1. if see else 0., dt * (9. if see else 4.))
		f.visible = p.vis > .02 and p.get("vent", 0.) <= 0.
		f.modulate = Color(1, 1, 1, p.vis)
		f.position = Vector2(0, roundf(p.rpos.y * PX) + (6. if p.act != "down" else -8.))
		if f.visible:
			f.queue_redraw()

# ---------------------------------------------------------------- people
func spr(c: Node2D, k: String, at: Vector2, ang := 0., flip := false, mod := Color.WHITE) -> void:
	var m: Array = g.world.meta[k]
	c.draw_set_transform(at.round(), ang, Vector2(1, -1) if flip else Vector2.ONE)
	c.draw_texture_rect_region(atlas, Rect2(-m[4], -m[5], m[2], m[3]), Rect2(m[0], m[1], m[2], m[3]), mod)

func draw_person(c: Fig) -> void:
	var p: Dictionary = c.d
	var base := Vector2(0, -c.position.y)
	var keep: Vector2 = p.pos
	p.pos = p.rpos
	c.draw_set_transform(base)
	var hop := 0.
	if p.has("vault") and not p.vault.is_empty():
		hop = sin(minf(1., p.vault[2]) * PI) * 12.
	c.draw_set_transform(base + Vector2(0, 0))
	People.draw_shadow_at(c, p, base)
	var at: Vector2 = base + (p.pos * PX).round() - Vector2(0, hop)
	var gun := held(p)
	var ang: float = p.face
	var dir := Vector2.from_angle(ang)
	var back := dir.y < -.38
	var dive: bool = p.get("dive", 0.) > 0.
	if back and gun != "":
		draw_gun(c, p, gun, at, ang)
	if back and p.get("heavy", "") != "":
		spr(c, p.heavy, at + Vector2(-6 if p.heavy == "bottle" else -11, -24))
	if dive:
		var d2: Vector2 = p.dive_v.normalized()
		c.draw_set_transform(at + Vector2(0, -8 - sin(clampf(p.dive / .36, 0., 1.) * PI) * 5.), d2.angle() + PI / 2. if absf(d2.x) > .3 else 0.)
		var tex := People.sprite(p.look, "walk", 1 if d2.y > -.4 else 3, 1, People.flags_of(p))
		c.draw_texture(tex, -Vector2(People.FX, 22))
	else:
		c.draw_set_transform(base - Vector2(0, hop))
		People.draw(c, p, t)
	if not back and p.get("heavy", "") != "":
		spr(c, p.heavy, at + Vector2(-6 if p.heavy == "bottle" else -11, -2) + dir * 4.)
	if not back and gun != "":
		draw_gun(c, p, gun, at, ang)
	c.draw_set_transform(Vector2.ZERO)
	p.pos = keep

func held(p: Dictionary) -> String:
	if p.act in ["down", "carry", "hands_up", "phone"]:
		return ""
	if p.has("slot"):
		return D.WEAPONS[p.w].held
	if p.gun != "" and (p.state == "fight" or p.act == "aim"):
		return D.NPC_GUNS[p.gun].held
	return ""

func draw_gun(c: Node2D, p: Dictionary, k: String, at: Vector2, ang: float) -> void:
	var melee := k in ["h_bat", "h_crowbar", "h_guitar"]
	var dir := Vector2.from_angle(ang)
	var up: bool = p.act == "aim" or (p.has("raise") and (p.raise > 0. or p.ads))
	var hand := at + Vector2(0, -6)
	if p.get("crouch", false):
		hand.y += 3.
	if melee:
		if p.get("swing", 0.) > 0.:
			var u: float = 1. - p.swing / .22
			var s := float(p.get("swing_side", 1))
			var a := ang + s * lerpf(1.7, -1.5, ease(u, .35))
			spr(c, k, hand + Vector2.from_angle(a) * 6., a, false)
			for q in 3:
				var b := a + s * .22 * (q + 1)
				spr(c, k, hand + Vector2.from_angle(b) * 6., b, false, Color(1, 1, 1, .22 - q * .06))
			return
		var rest := ang + (1.25 if absf(ang) < PI / 2. else -1.25)
		spr(c, k, hand + Vector2(dir.x * 3., 2) + dir.orthogonal() * 4., rest - PI * .5 * signf(cos(ang)) if absf(dir.x) > .3 else -PI * .3, false)
		return
	var a := ang
	var reach := 7.
	if not up:
		a = lerp_angle(ang, PI / 2., .45) if dir.y > -.3 else ang
		reach = 5.
		hand.y += 2.
	var rl: float = p.get("reload", 0.)
	if rl > 0.:
		a += .5 * signf(cos(ang))
		hand.y += 1. + sin(t * 22.) * .8
	if p.get("pump", 0.) > 0.:
		reach -= 1.5
	reach -= p.get("recoil", 0.)
	var tint := Color.WHITE
	if p.has("slot") and D.WEAPONS[p.w].has("mag"):
		tint = Color(D.FINISH[clampi(int(p.get("finish", 0)), 0, D.FINISH.size() - 1)][1])
	spr(c, k, hand + Vector2(cos(a) * reach, sin(a) * reach * .8), snappedf(a, PI / 24.), cos(a) < 0., tint)

# ---------------------------------------------------------------- doors and glass
func draw_door(c: Fig) -> void:
	var d: Dictionary = c.d
	if d.broken:
		return
	c.draw_set_transform(Vector2(0, -c.position.y))
	if d.slide:
		slide_door(c, d)
		return
	var a: Vector2 = (d.pivot * PX).round()
	var b: Vector2 = (g.world.door_tip(d) * PX).round()
	var flat := absf(b.x - a.x) / maxf(1., a.distance_to(b))
	var h := 5. + 15. * flat
	var up := Vector2(0, -h)
	var glass: bool = d.mat == "glass"
	var col := Color({"wood": "a06a3e", "steel": "76829a", "glass": "8fe0dc"}.get(d.mat, "a06a3e"))
	var dark := col.darkened(.35)
	var n := (b - a).normalized()
	var side := Vector2(-n.y, n.x) * 1.5
	if flat > .12:
		var f := col.darkened(.18)
		if glass:
			f = Color(.62, .95, .95, .30)
		c.draw_colored_polygon(PackedVector2Array([a, b, b + up, a + up]), f)
		if not glass:
			var ins := (b - a) * .14
			for q in [[.16, .46], [.56, .88]]:
				c.draw_colored_polygon(PackedVector2Array([a + ins + up * q[0], b - ins + up * q[0], b - ins + up * q[1], a + ins + up * q[1]]), dark)
		c.draw_line(a, b, INK, 1.)
		c.draw_line(b, b + up, INK, 1.)
		c.draw_line(a, a + up, INK, 1.)
		c.draw_line(b - n * 4. + up * .5, b - n * 2. + up * .5, Color("f2d27a"), 2.)
	c.draw_line(a + up - side * 0., b + up, INK, 6.)
	c.draw_line(a + up, b + up, Color("d8fbf8") if glass else col.lightened(.12), 4.)
	c.draw_line(a + up + side, b + up + side, (Color("7fc8c8") if glass else dark), 1.)
	if d.locked and flat <= .12:
		c.draw_rect(Rect2(b + up + Vector2(-1, -5 * signf(n.y)), Vector2(2, 2)), Color("ff5a5a"))

func slide_door(c: Node2D, d: Dictionary) -> void:
	var rc := Rect2((d.rect.position * PX).round(), (d.rect.size * PX).round())
	if d.mat == "vault":
		spr(c, "vaultdoor_open" if d.open > .5 else "vaultdoor", Vector2(rc.position.x, rc.end.y - 1. - c.position.y))
		c.draw_set_transform(Vector2(0, -c.position.y))
		if d.open < .5:
			c.draw_rect(Rect2(rc.position.x + 5, rc.end.y - 24, 4, 3), Color("ff5a5a") if d.locked else Color("7af08a"))
		return
	# a roller seen from above: slats across the gap that shrink into the jamb
	var ln: float = rc.size.y * (1. - d.open * .88)
	c.draw_rect(Rect2(rc.position, Vector2(rc.size.x, ln)), INK)
	var y := 1.
	while y < ln - 1.:
		c.draw_rect(Rect2(rc.position + Vector2(1, y), Vector2(rc.size.x - 2, minf(3., ln - 1. - y))), Color("8f98ac"))
		c.draw_rect(Rect2(rc.position + Vector2(1, y), Vector2(rc.size.x - 2, 1)), Color("c2cad8"))
		y += 4.

func draw_window(c: Fig) -> void:
	var w: Dictionary = c.d
	var sz: Vector2 = (w.rect.size * PX).round()
	if w.o == "h":
		# the pane stands on the pavement side; you look over its top edge into the shop
		var h := 22.
		var o := Vector2(0, -sz.y - 10.)
		if w.broken:
			c.draw_rect(Rect2(0, -2, sz.x, 2), INK)
			for k in int(sz.x / 5.):
				var x := k * 5. + 1.
				var s := fmod(k * 7.3 + c.i * 3., 6.)
				c.draw_colored_polygon(PackedVector2Array([Vector2(x, -2), Vector2(x + 4, -2), Vector2(x + 1 + fmod(s, 3.), -4 - s)]), Color(.7, .97, .97, .55))
			c.draw_rect(Rect2(o, Vector2(sz.x, 3)), INK)
			c.draw_rect(Rect2(o + Vector2(0, 1), Vector2(sz.x, 1)), Color("6f6a86"))
			return
		c.draw_rect(Rect2(o, Vector2(sz.x, h)), Color(.55, .92, .95, .13))
		for k in 2:
			var x := sz.x * (.22 + k * .38)
			c.draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 4 + k * 3, 0), Vector2(x + 12 + k * 3, -h), Vector2(x + 8, -h)]), Color(1, 1, 1, .15))
		c.draw_rect(Rect2(o, Vector2(sz.x, 4)), INK)
		c.draw_rect(Rect2(o + Vector2(0, 1), Vector2(sz.x, 2)), Color("8d88a6"))
		c.draw_rect(Rect2(0, -3, sz.x, 3), INK)
		c.draw_rect(Rect2(0, -2, sz.x, 1), Color("a9a4c0"))
		for x in [0., sz.x - 2.]:
			c.draw_rect(Rect2(x, -h, 2, h), INK)
		for q in w.get("cracks", []):
			for k in 5:
				var a: float = k * 1.31 + q.x
				c.draw_line(q, q + Vector2(cos(a), sin(a) * .8) * (4. + fmod(a * 5., 5.)), Color(1, 1, 1, .7), 1.)
	else:
		if w.broken:
			c.draw_rect(Rect2(3, -sz.y, 6, 2), INK)
			c.draw_rect(Rect2(3, -2, 6, 2), INK)
			c.draw_colored_polygon(PackedVector2Array([Vector2(4, -sz.y + 2), Vector2(8, -sz.y + 2), Vector2(6, -sz.y + 7)]), Color(.7, .97, .97, .55))
			c.draw_colored_polygon(PackedVector2Array([Vector2(4, -2), Vector2(8, -2), Vector2(5, -7)]), Color(.7, .97, .97, .55))
			return
		c.draw_rect(Rect2(2, -sz.y, 8, sz.y), INK)
		c.draw_rect(Rect2(3, -sz.y + 1, 6, sz.y - 2), Color("6fb8c4"))
		c.draw_rect(Rect2(4, -sz.y + 1, 2, sz.y - 2), Color("c8f4f4"))

# ---------------------------------------------------------------- floor layer
func draw_under(c: Node2D) -> void:
	var w = g.world
	if g.scene == "job":
		var ex: Rect2 = g.exit_rect()
		var any: bool = g.local().bag > 0. or g.stash > 0. or g.heat > 0
		if any and g.over == "":
			var a := .35 + .25 * sin(t * 4.)
			dashed(c, Rect2(ex.position * PX, ex.size * PX).grow(2), Color(1., .86, .35, a))
		if w.power and g.jam_t <= 0.:
			for i in g.npcs.cams:
				var o: Dictionary = w.objs[i]
				if o.st == "x":
					continue
				cone(c, o.pos + Vector2(.27, .3), g.npcs.cam_angle(o))
	if g.jam_t > 0.:
		var jp: Vector2 = (g.jam_at * PX).round()
		spr(c, "h_jam", jp)
		c.draw_set_transform(Vector2.ZERO)
		for k in 2:
			var u := fmod(t * .9 + k * .5, 1.)
			c.draw_arc(jp, 6. + u * 34., 0., TAU, 24, Color(.45, .92, 1., (1. - u) * .45), 1.)
	for id in g.items:
		var it: Dictionary = g.items[id]
		c.draw_rect(Rect2((it.pos * PX).round() + Vector2(-3, 1), Vector2(6, 2)), Color(0, 0, 0, .35))
	for id in g.weaps:
		var q: Dictionary = g.weaps[id]
		var at: Vector2 = q.pos * PX
		spr(c, D.WEAPONS[q.w].held, at + Vector2(1, 2), q.ang, false, Color(0, 0, 0, .4))
		spr(c, D.WEAPONS[q.w].held, at, q.ang)
		c.draw_set_transform(Vector2.ZERO)
	for ch in g.combat.charges:
		spr(c, "h_c4", ch.pos * PX)
		c.draw_set_transform(Vector2.ZERO)

func cone(c: Node2D, at: Vector2, a0: float) -> void:
	var pts := PackedVector2Array([at * PX])
	for k in 11:
		var a := a0 + (k / 10. - .5) * .9
		pts.append((at + Vector2.from_angle(a) * maxf(.1, g.world.ray(at, Vector2.from_angle(a), 8.))) * PX)
	var hot: bool = g.npcs.cam_alert > .05 or g.tally.get("seen", false) and fmod(t, 1.) < .5
	for k in 10:
		c.draw_primitive(PackedVector2Array([pts[0], pts[k + 1], pts[k + 2]]), PackedColorArray([Color(1, .25, .25, .30 if hot else .17), Color(1, .25, .25, 0.03), Color(1, .25, .25, 0.03)]), PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]))

func dashed(c: Node2D, rc: Rect2, col: Color) -> void:
	var off := fmod(t * 10., 10.)
	var x := rc.position.x - 10. + off
	while x < rc.end.x:
		var x0 := maxf(x, rc.position.x)
		var x1 := minf(x + 5., rc.end.x)
		if x1 > x0:
			c.draw_rect(Rect2(x0, rc.position.y, x1 - x0, 1), col)
			c.draw_rect(Rect2(x0, rc.end.y, x1 - x0, 1), col)
		x += 10.
	var y := rc.position.y - 10. + off
	while y < rc.end.y:
		var y0 := maxf(y, rc.position.y)
		var y1 := minf(y + 5., rc.end.y)
		if y1 > y0:
			c.draw_rect(Rect2(rc.position.x, y0, 1, y1 - y0), col)
			c.draw_rect(Rect2(rc.end.x, y0, 1, y1 - y0), col)
		y += 10.

# Colour the composite will treat as a light source.
static func em(col: Color, k := 1.) -> Color:
	var l := col.srgb_to_linear()
	var o := Color(2. + l.r * k, 2. + l.g * k, 2. + l.b * k).linear_to_srgb()
	o.a = col.a
	return o

func draw_over(c: Node2D) -> void:
	for id in g.items:
		var it: Dictionary = g.items[id]
		var hop: float = absf(sin(minf(it.t, .5) / .5 * PI)) * 9. if it.t < .5 else (1. if fmod(it.t + id * .13, 1.2) < .6 else 0.)
		if eye.distance_squared_to(it.pos) < 500.:
			spr(c, D.ITEM[it.k][0], it.pos * PX + Vector2(-3, -3 - hop))
			c.draw_set_transform(Vector2.ZERO)
			if fmod(t * .7 + id * .37, 1.6) < .10 and it.v > 0.:
				var q: Vector2 = (it.pos * PX).round() + Vector2(1, -4 - hop)
				c.draw_rect(Rect2(q + Vector2(-2, 0), Vector2(5, 1)), em(Color.WHITE))
				c.draw_rect(Rect2(q + Vector2(0, -2), Vector2(1, 5)), em(Color.WHITE))
	for q in g.combat.throws:
		var u: float = minf(1., q.t / q.T)
		var at: Vector2 = q.a.lerp(q.b, u) * PX + Vector2(0, -8 - sin(u * PI) * 16.)
		var k: String = {"coin": "h_coin", "smoke": "h_smoke", "flash": "h_flash", "jam": "h_jam", "c4": "h_c4"}.get(q.k, "")
		if k == "":
			var a: PackedStringArray = q.k.split(":")
			k = D.WEAPONS[a[1]].held if a[0] == "w" else a[1]
		spr(c, k, at, 0. if q.k.begins_with("h:") else t * 22.)
		c.draw_set_transform(Vector2.ZERO)
	for q in parts:
		c.draw_rect(Rect2((q.pos * PX).round() - Vector2(0, roundf(q.z)), Vector2(q.s, q.s)), em(q.col) if q.hot else q.col)
	for n in g.npcs.list:
		if n.state == "fight" and n.aim_t > .05 and n.act == "aim" and n.get("vis", 0.) > .5:
			var p: Dictionary = g.local()
			var a: Vector2 = n.rpos * PX + Vector2(0, -8) + Vector2.from_angle(n.face) * 14.
			var b: Vector2 = rp(p) * PX + Vector2(0, -9)
			var k := clampf(n.aim_t / .62, 0., 1.)
			var ln := a.distance_to(b)
			var dir := Vector2.from_angle(n.face)
			var s := 0.
			while s < ln * k:
				c.draw_rect(Rect2((a + dir * s).round(), Vector2(1, 1)), em(Color(1, .25, .25, .2 + k * .5)))
				s += 5.
	for q in tracers:
		var k: float = q.t / q.T
		var a: Vector2 = q.a.lerp(q.b, 1. - k * .9) * PX
		var b: Vector2 = q.b * PX
		c.draw_line(a.round(), b.round(), em(Color(1., .86, .5, k * .9)), 1.)
	for b in g.combat.bullets:
		var at: Vector2 = (b.pos * PX + Vector2(0, -9)).round()
		var dir: Vector2 = b.vel.normalized()
		c.draw_line(at - dir * 9., at, em(Color(1., .45, .2, .7)), 2.)
		c.draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), em(Color("fff0c0")))
	for q in g.npcs.cruisers:
		if not q.done:
			var m: Array = g.world.meta["cruiser_l" if q.flip else "cruiser"]
			c.draw_set_transform((q.pos * PX).round())
			c.draw_texture_rect_region(atlas, Rect2(-m[4], -m[5], m[2], m[3]), Rect2(m[0], m[1], m[2], m[3]))
			c.draw_set_transform(Vector2.ZERO)
	for o in g.world.objs:
		if o.base == "cruiser" and not o.gone:
			lightbar(c, o.pos)
	if g.scene == "job" and g.world.power and g.jam_t <= 0.:
		var led := fmod(t * 1.8, 1.) < .55
		var col := em(Color("ff3248")) if led else Color("5a1420")
		for o in g.world.objs:
			if not o.gone and o.st == "" and (String(o.base).begins_with("case_") or o.base == "crown"):
				c.draw_rect(Rect2((o.pos * PX).round() + Vector2(2, -o.h + 2), Vector2(2, 2)), col)
		if g.world.name == "pawn":
			for wi in g.world.windows:
				if not wi.broken:
					c.draw_rect(Rect2((wi.rect.position * PX).round() + Vector2(3, -8), Vector2(2, 2)), col)
			for dr in g.world.doors:
				if not dr.broken and dr.lock == "mag":
					c.draw_rect(Rect2((dr.rect.position * PX).round() + Vector2(2, -16), Vector2(2, 2)), col)
	for q in g.npcs.cruisers:
		if not q.done:
			lightbar(c, q.pos)
	for f in flashes:
		if f.get("star", 0.) > 0.:
			star(c, f)
	draw_smoke(c)
	for q in puffs:
		var k: float = q.t / q.T
		var r: float = lerpf(q.r * 1.5, q.r * .4, k) * PX
		if q.hot and k > .45:
			c.draw_circle(q.pos * PX, r, em(Color(1., .9 * k, .35 * k, .9)), true)
		else:
			c.draw_circle((q.pos * PX).round(), r, Color(.30, .27, .33, k * .8), true)

func lightbar(c: Node2D, pos: Vector2) -> void:
	var at := ((pos + Vector2(2.25, .95)) * PX).round()
	var a := fmod(t * 3.2, 1.) < .5
	c.draw_rect(Rect2(at + Vector2(-2, -11), Vector2(5, 9)), em(Color("ff2a3a")) if a else Color("5a1a24"))
	c.draw_rect(Rect2(at + Vector2(-2, 2), Vector2(5, 9)), em(Color("2a5aff")) if not a else Color("16245a"))

func star(c: Node2D, f: Dictionary) -> void:
	var at: Vector2 = (f.pos * PX + Vector2(0, -9)).round()
	var r: float = 5. + f.star * 7.
	var dir: Vector2 = f.dir
	var s := dir.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([at - dir * 2., at + s * r * .34, at + dir * r * 1.5, at - s * r * .34]), em(Color("ffd060")))
	c.draw_colored_polygon(PackedVector2Array([at - dir, at + s * r * .16, at + dir * r * .95, at - s * r * .16]), em(Color("fffbe8"), 1.4))
	if f.star > .9:
		for k in [-1, 1]:
			var q := dir.rotated(k * .75)
			c.draw_line(at, at + q * r * .58, em(Color("ffb040")), 2.)

func draw_smoke(c: Node2D) -> void:
	var w = g.world
	if not w.smoke_on:
		return
	var a := Vector2i((origin / PX * 2.).floor())
	var b := Vector2i(((origin + Vector2(size)) / PX * 2.).ceil())
	for y in range(maxi(0, a.y), mini(w.nh, b.y)):
		for x in range(maxi(0, a.x), mini(w.nw, b.x)):
			var v: float = w.smoke[y * w.nw + x]
			if v < .05:
				continue
			var wob := Vector2(sin(t * .9 + x * 1.7 + y), cos(t * .7 + y * 1.3 + x)) * 3.
			var ctr := (Vector2(x * 12 + 6, y * 12 + 2) + wob).round()
			var r := clampf(8. + v * 4., 8., 14.)
			var s := .62 + .08 * sin(x * 2.1 + y * 3.7)
			var al := clampf(v * .6, 0., .93)
			c.draw_circle(ctr + Vector2(0, 2), r, Color(s * .72, s * .74, s * .84, al * .8))
			c.draw_circle(ctr - Vector2(1, 2), r * .78, Color(s + .16, s + .18, s + .24, al))

# ---------------------------------------------------------------- marks that stay
func draw_stamps(c: Node2D) -> void:
	for s in stamps:
		var at: Vector2 = (s[1] * PX).round()
		match s[0]:
			"dot":
				c.draw_rect(Rect2(at, Vector2(s[3], maxi(1, s[3] - 1))), s[2])
			"blob":
				for y in range(-s[3], s[3] + 1):
					var half := int(sqrt(maxf(0., float(s[3] * s[3] - y * y))) * 1.35 + rng.randf_range(-1., 1.))
					c.draw_rect(Rect2(at + Vector2(-half, y * .8), Vector2(half * 2 + 1, 1)), s[2])
			"scorch":
				for k in 130:
					var q := Vector2.from_angle(rng.randf() * TAU) * absf(rng.randfn(0., s[3] * .42)) * PX
					c.draw_rect(Rect2((at + q).round(), Vector2(3, 2)), Color(.06, .04, .08, .5))
	stamps.clear()

func spawn(pos: Vector2, vel: Vector2, vz: float, col: Color, s: int, stay: bool, hot := false, life := 1.2, z := 10.) -> void:
	if parts.size() < 900:
		parts.append({"pos": pos, "vel": vel, "z": z, "vz": vz * 4., "col": col, "s": s, "stay": stay, "hot": hot, "t": life * rng.randf_range(.7, 1.2)})

func step_parts(dt: float) -> void:
	for q in parts:
		q.t -= dt
		q.vz -= 260. * dt
		q.z += q.vz * dt
		var to: Vector2 = q.pos + q.vel * dt
		if q.z < 14. and g.world.cell_block(to) == 1 and g.world.cell_block(q.pos) != 1:
			q.vel = -q.vel * .3
		else:
			q.pos = to
		if q.z <= 0.:
			q.z = 0.
			if absf(q.vz) > 30.:
				q.vz = -q.vz * .35
				q.vel *= .5
			else:
				q.vz = 0.
				q.vel *= exp(-dt * 9.)
				if q.stay and q.vel.length() < .5:
					stamps.append(["dot", q.pos, q.col.darkened(.12), q.s])
					q.t = -1.
	parts = parts.filter(func(q): return q.t > 0.)
	for q in puffs:
		q.t -= dt
		q.pos += q.vel * dt
	puffs = puffs.filter(func(q): return q.t > 0.)

const BURST := {"snack": ["f05a5a", "ffd45a", "5ac8f0", "8ae06a", "f08ad0", "ffffff"], "smokes": ["f4f0e8", "d83a3a", "e8c860", "4a7ad8"], "paper": ["f4f0e8", "d8d0c0", "f4f0e8", "9ab0d0"], "box": ["c89058", "a87040", "e0b078"], "odd": ["e8c860", "8ab0d8", "c8584a", "d8d0c0"],
	"slush": ["5ad8ff", "ff6ab8", "c8f4ff"], "leaf": ["4a8a4c", "6ab05a", "8a5a38"], "wood": ["a06a3e", "c89058", "6a4228"], "brick": ["8a5560", "6e3f4a", "9a94a6", "564c66"], "glass": ["bff4f0", "e8ffff", "7fc8d0"], "water": ["8ac8ff", "c8e8ff"]}

func burst(k: String, pos: Vector2, dir: Vector2, n: int) -> void:
	var cols: Array = BURST.get(k, BURST.wood)
	for i in n:
		spawn(pos + Vector2(rng.randf_range(-.3, .3), rng.randf_range(-.2, .2)), dir * rng.randf_range(0., 2.6) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(.4, 2.6), rng.randf_range(8, 30), Color(cols[rng.randi() % cols.size()]), rng.randi_range(1, 3 if k != "glass" else 2), rng.randf() < .7, false, 1.3, rng.randf_range(6, 16))

func fx(kind: String, pos: Vector2, dir: Vector2, n: int, extra = null) -> void:
	match kind:
		"muzzle":
			var k := float(extra)
			flashes.append({"pos": pos, "r": 2.2 + k * 1.1, "col": Color("ffc078"), "e": .32 + k * .26, "t": .06, "T": .06, "star": k, "dir": dir})
			for i in int(k * 3.):
				spawn(pos, dir.rotated(rng.randf_range(-.4, .4)) * rng.randf_range(3., 8.), 4., Color("ffd070"), 1, false, true, .14)
			if k > 1.2:
				puffs.append({"pos": pos + dir * .3 + Vector2(0, -.35), "vel": dir * 1.1, "r": .26, "t": .4, "T": .4, "hot": false})
		"tracer":
			if g.net.is_client() and extra[1] == g.me or extra[0] < .7:
				pass
			var up := Vector2(0, -.40)
			tracers.append({"a": pos + up, "b": pos + up + dir * (extra[0] - .6), "t": .09, "T": .09})
		"casing", "shell":
			var away := dir * rng.randf_range(1.2, 2.4) + Vector2(rng.randf_range(-.4, .4), rng.randf_range(-.2, .5))
			spawn(pos, away, 13., Color("e8b84a") if kind == "casing" else Color("c83a3a"), 1 if kind == "casing" else 2, true, false, 2.)
			g.snd("shell" if kind == "shell" else "casing%d" % rng.randi_range(0, 1), pos, .35)
		"spark":
			for i in n + 2:
				spawn(pos, dir.rotated(rng.randf_range(-1., 1.)) * rng.randf_range(1.5, 5.), rng.randf_range(2, 16), Color("ffd890"), 1, false, true, .22)
			stamps.append(["dot", pos + Vector2(0, -.3), Color(.08, .05, .1, .7), 2])
			puffs.append({"pos": pos + Vector2(0, -.35), "vel": dir * .5, "r": .12, "t": .25, "T": .25, "hot": false})
		"blood":
			for i in n * 3:
				spawn(pos, dir.rotated(rng.randf_range(-.6, .6)) * rng.randf_range(1., 6.5), rng.randf_range(3, 18), Color(["b01c34", "8a1028", "d03048"][i % 3]), rng.randi_range(1, 3), true, false, 1.5, 12.)
			stamps.append(["blob", pos + dir * .3, Color(.52, .06, .14, .85), rng.randi_range(2, 4)])
		"smear":
			stamps.append(["blob", pos + Vector2(rng.randf_range(-.1, .1), .1), Color(.50, .05, .13, .7), 3])
		"pool":
			for k in 5:
				get_tree().create_timer(.25 + k * .35).timeout.connect(pool.bind(pos, g.world, 4 + k * 2))
		"crack":
			var w: Dictionary = g.world.windows[int(extra)]
			if not w.has("cracks"):
				w.cracks = []
			w.cracks.append(Vector2((pos.x - w.rect.position.x) * PX, -10.))
			win_nodes[int(extra)].queue_redraw()
			burst("glass", pos, Vector2.ZERO, 4)
		"flash":
			flashes.append({"pos": pos, "r": 8., "col": Color("eef8ff"), "e": 2.4, "t": .26, "T": .26})
			puffs.append({"pos": pos + Vector2(0, -.3), "vel": Vector2(0, -.3), "r": .45, "t": .35, "T": .35, "hot": true})
			for k in 20:
				spawn(pos, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2., 9.), rng.randf_range(8, 30), Color("ffffff"), 1, false, true, .25)
		"boom":
			var r := float(extra)
			white = .34
			flashes.append({"pos": pos, "r": r * 2.6, "col": Color("ffb050"), "e": 2.2, "t": .34, "T": .34})
			for k in 22:
				var a := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0., r * .45)
				puffs.append({"pos": pos + a * .5, "vel": a * 1.5 + Vector2(0, -.5), "r": rng.randf_range(.35, .8), "t": rng.randf_range(.35, .95), "T": .95, "hot": true})
			for k in 46:
				spawn(pos, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2., 11.), rng.randf_range(10, 46), Color(["ffb040", "ff7030", "ffe090"][k % 3]), 2, false, true, .7)
			stamps.append(["scorch", pos, Color.BLACK, r * .5])
		"knock":
			if extra != null:
				knocks[int(extra)] = [dir if dir != Vector2.ZERO else Vector2.RIGHT, .16]
		"coin":
			spawn(pos, Vector2(rng.randf_range(-1., 1.), .3), 14., Color("f2c14e"), 2, true)
		_:
			burst(kind, pos, dir, n)

func pool(pos: Vector2, w, r: int) -> void:
	if is_instance_valid(self) and g.world == w:
		stamps.append(["blob", pos + Vector2(.05, .05), Color(.46, .04, .12, .62), r])

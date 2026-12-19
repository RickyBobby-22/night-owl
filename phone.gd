extends RefCounted
# Sleek bottom-right smartphone (P or click) and shared co-op Tactical Map (Tab).
# Neither pauses play. Discoveries, color-coded freehand drawings, and pings sync across all crewmates.
const L = preload("res://layout.gd")
const F = preload("res://font.gd")

const VIEW_W := 640
const VIEW_H := 360
const PHONE_W := 142
const PHONE_H := 206
const PHONE_X := VIEW_W - PHONE_W - 10
const PHONE_Y := VIEW_H - PHONE_H - 10

const MINI_RECT := Rect2(VIEW_W - 42, VIEW_H - 64, 32, 54)
const MAP_RECT := Rect2(18, 26, 446, 292)
const DOSSIER_RECT := Rect2(474, 26, 148, 292)

const CREW_COLS := [Color("ff4c40"), Color("f2b630"), Color("48d8f0"), Color("c470ff")]

var g
var phone_open := false
var slide := 0.0
var map_open := false
var tab := "crew"          # crew · msg · intel · fixer
var fixer_page := "gear"   # supplies · gear
var messages: Array = []
var unread := 0
var banner := {}

var seen_zones := {
	"street": true, "lot": true, "garage": true,
	"shop": false, "backroom": false, "yard": false, "kiosk": false,
	"alley": false, "apt": false, "pawn": false, "pawn_office": false,
}
var seen_objs := {}
var seen_people := {}

# Shared tactical map strokes [{pts: PackedVector2Array, col: Color}] and pings [{pos, col, t}]
var strokes: Array = []
var drawing := false
var cur_stroke := PackedVector2Array()
var pings: Array = []
var project_plan := true
var map_buttons: Array = []
var phone_buttons: Array = []

func _init(game) -> void:
	g = game

func add_message(from: String, text: String) -> void:
	messages.append({"from": from, "text": text, "t": g.time, "read": phone_open and tab == "msg"})
	if messages.size() > 28:
		messages.pop_front()
	if not (phone_open and tab == "msg"):
		unread += 1
	banner = {"from": from, "text": text, "t": 4.2}
	g.sfx.play_ui("phone", .48)

func toggle_phone() -> void:
	if map_open:
		map_open = false
	phone_open = not phone_open
	if phone_open and tab == "msg":
		mark_read()

func toggle_map() -> void:
	map_open = not map_open
	drawing = false
	if map_open:
		phone_open = false

func mark_read() -> void:
	unread = 0
	for m in messages:
		m.read = true

func update(dt: float) -> void:
	slide = move_toward(slide, 1.0 if phone_open else 0.0, dt * 8.0)
	if not banner.is_empty():
		banner.t -= dt
		if banner.t <= 0.:
			banner = {}
	for p in pings:
		p.t -= dt
	pings = pings.filter(func(p): return p.t > 0.)
	update_intel()

func update_intel() -> void:
	var observers: Array = g.crew_players().duplicate()
	if g.dee != null and not g.dee.hidden and not g.net.is_coop():
		observers.append(g.dee)
	for obs in observers:
		if obs.hidden:
			continue
		var p: Vector2 = obs.pos
		if L.SHOP.has_point(p):
			seen_zones.shop = true
		if L.BACKROOM.has_point(p):
			seen_zones.backroom = true
		if L.YARD.has_point(p):
			seen_zones.yard = true
		if L.KIOSK.has_point(p):
			seen_zones.kiosk = true
		if L.APT.has_point(p):
			seen_zones.apt = true
		if L.PAWN.has_point(p):
			seen_zones.pawn = true
		if L.PAWN_OFFICE.has_point(p):
			seen_zones.pawn_office = true
		if p.y < 1.9:
			seen_zones.alley = true
		for o in g.props.objs:
			var op: Vector2 = o.rect.get_center() if o.has("rect") else o.pos
			if p.distance_to(op) < 12. and g.sight.los(p, op):
				if o.kind == "camera":
					o.seen = true
				seen_objs[o.id] = {"kind": o.kind, "name": o.name, "pos": op, "time": g.time, "obj": o}
		for npc in g.people:
			if npc.dead or npc.hidden or npc.kind == "crew":
				continue
			if npc.kind not in ["clerk", "tech", "officer", "driver", "broker", "guard", "resident"]:
				continue
			var key := str(npc.look.id)
			if p.distance_to(npc.pos) < 14. and g.sight.los(p, npc.pos):
				var col := Color("ece4d0")
				var lbl: String = String(npc.kind).to_upper()
				if npc.kind == "officer":
					col = Color("4a78ff")
					lbl = "COP"
				elif npc.kind == "guard":
					col = Color("ff8844")
				elif npc.kind == "broker":
					col = Color("f0c860")
				elif npc.kind == "tech":
					col = Color("5aa0b8")
				seen_people[key] = {"label": lbl, "pos": npc.pos, "col": col, "time": g.time, "live": true, "kind": npc.kind}
			elif seen_people.has(key):
				seen_people[key].live = false

func reveal_block_intel() -> void:
	for k in seen_zones.keys():
		seen_zones[k] = true
	g.known_cams = true
	for o in g.props.objs:
		if o.kind == "camera":
			o.seen = true
		var op: Vector2 = o.rect.get_center() if o.has("rect") else o.pos
		seen_objs[o.id] = {"kind": o.kind, "name": o.name, "pos": op, "time": g.time, "obj": o}

func add_remote_stroke(pts_raw: Array, slot: int) -> void:
	var pa := PackedVector2Array()
	for pt in pts_raw:
		pa.append(Vector2(pt[0], pt[1]))
	if pa.size() >= 2:
		strokes.append({"pts": pa, "col": CREW_COLS[slot % CREW_COLS.size()]})
		if strokes.size() > 40:
			strokes.pop_front()

func add_remote_ping(pos: Vector2, slot: int) -> void:
	pings.append({"pos": pos, "col": CREW_COLS[slot % CREW_COLS.size()], "t": 12.})
	g.sfx.play_ui("ping", .6)

func export_map() -> Dictionary:
	var st_out := []
	for st in strokes:
		var pts := []
		for p in st.pts:
			pts.append([p.x, p.y])
		st_out.append({"pts": pts, "col": st.col.to_html(false)})
	return {"zones": seen_zones.duplicate(), "strokes": st_out, "known_cams": g.known_cams}

func apply_map(d: Dictionary) -> void:
	if d.has("zones"):
		for k in d.zones.keys():
			if d.zones[k]:
				seen_zones[k] = true
	if d.get("known_cams", false):
		g.known_cams = true
	if d.has("strokes"):
		strokes.clear()
		for st in d.strokes:
			var pa := PackedVector2Array()
			for p in st.pts:
				pa.append(Vector2(p[0], p[1]))
			strokes.append({"pts": pa, "col": Color(st.col)})

func world_to_map(w: Vector2) -> Vector2:
	var u := (w.x - L.WORLD.position.x) / L.WORLD.size.x
	var v := (w.y - L.WORLD.position.y) / L.WORLD.size.y
	return MAP_RECT.position + Vector2(u * MAP_RECT.size.x, v * MAP_RECT.size.y)

func map_to_world(m: Vector2) -> Vector2:
	var u := (m.x - MAP_RECT.position.x) / MAP_RECT.size.x
	var v := (m.y - MAP_RECT.position.y) / MAP_RECT.size.y
	return L.WORLD.position + Vector2(u * L.WORLD.size.x, v * L.WORLD.size.y)

func wants_mouse(pos: Vector2) -> bool:
	if map_open:
		return true
	if slide > .5 and Rect2(PHONE_X, PHONE_Y, PHONE_W, PHONE_H).has_point(pos):
		return true
	if slide < .1 and MINI_RECT.grow(2).has_point(pos):
		return true
	return false

func handle_key(keycode: Key) -> bool:
	if map_open:
		match keycode:
			KEY_Z:
				if not strokes.is_empty():
					strokes.pop_back()
				return true
			KEY_C:
				strokes.clear()
				pings.clear()
				return true
			KEY_G:
				project_plan = not project_plan
				g.toast("Plan overlay: " + ("ON" if project_plan else "OFF"))
				return true
			KEY_ESCAPE:
				map_open = false
				return true
	elif phone_open and keycode == KEY_ESCAPE:
		phone_open = false
		return true
	return false

func handle_mouse_button(pos: Vector2, button: MouseButton, pressed: bool) -> bool:
	if map_open:
		if button == MOUSE_BUTTON_LEFT:
			if pressed:
				for b in map_buttons:
					if b.rect.has_point(pos):
						b.run.call()
						return true
				if MAP_RECT.has_point(pos):
					drawing = true
					cur_stroke = PackedVector2Array([map_to_world(pos)])
					return true
			else:
				if drawing:
					drawing = false
					if cur_stroke.size() >= 2:
						var col: Color = CREW_COLS[g.net.local_slot % CREW_COLS.size()]
						strokes.append({"pts": cur_stroke, "col": col})
						var pts_raw := []
						for pt in cur_stroke:
							pts_raw.append([pt.x, pt.y])
						if g.net.is_client():
							g.net.send_action("stroke", pts_raw)
						else:
							g.net.send_fx("stroke", {"pts": pts_raw, "slot": 0})
					cur_stroke = PackedVector2Array()
					return true
		elif button == MOUSE_BUTTON_RIGHT and pressed and MAP_RECT.has_point(pos):
			var wp := map_to_world(pos)
			var col: Color = CREW_COLS[g.net.local_slot % CREW_COLS.size()]
			pings.append({"pos": wp, "col": col, "t": 12.})
			g.sfx.play_ui("ping", .65)
			if g.net.is_client():
				g.net.send_action("ping", [wp.x, wp.y])
			else:
				g.net.send_fx("ping", {"pos": [wp.x, wp.y], "slot": 0})
			return true
		return true
	if slide < .1 and pressed and button == MOUSE_BUTTON_LEFT and MINI_RECT.grow(2).has_point(pos):
		toggle_phone()
		return true
	if slide > .6 and pressed and button == MOUSE_BUTTON_LEFT:
		var pr := Rect2(PHONE_X, PHONE_Y, PHONE_W, PHONE_H)
		if pr.has_point(pos):
			for b in phone_buttons:
				if b.rect.has_point(pos):
					b.run.call()
					return true
			return true
	return false

func handle_mouse_motion(pos: Vector2) -> void:
	if map_open and drawing and MAP_RECT.has_point(pos):
		var w := map_to_world(pos)
		if cur_stroke.is_empty() or cur_stroke[cur_stroke.size() - 1].distance_to(w) > .35:
			cur_stroke.append(w)

func draw_world_plan(c: CanvasItem) -> void:
	if project_plan:
		for st in strokes:
			var col: Color = st.col
			col.a = .40
			for i in st.pts.size() - 1:
				c.draw_line((st.pts[i] * L.PX).round(), (st.pts[i + 1] * L.PX).round(), col, 1.5)
	for p in pings:
		var rad := (1. - fmod(p.t, 1.5) / 1.5) * 20. + 3.
		var w: Vector2 = (p.pos * L.PX).round()
		var col: Color = p.get("col", Color(1., .84, .28))
		col.a = minf(1., p.t * .5) * .9
		c.draw_arc(w, rad, 0., TAU, 18, col, 1.5)
		c.draw_rect(Rect2(w - Vector2(2, 2), Vector2(4, 4)), col)

func draw(c: CanvasItem, mouse: Vector2) -> void:
	if map_open:
		draw_map(c, mouse)
		return
	if slide > .01:
		draw_phone(c, mouse)
	else:
		draw_mini_phone(c, mouse)
		if not banner.is_empty():
			draw_banner(c)

func draw_mini_phone(c: CanvasItem, mouse: Vector2) -> void:
	var r := MINI_RECT
	var hov := r.grow(2).has_point(mouse)
	c.draw_rect(r.grow(2), Color("0a0812"))
	c.draw_rect(r.grow(1), Color("4c5268") if hov else Color("2c3042"))
	c.draw_rect(r, Color("141826"))
	c.draw_rect(Rect2(r.position.x + 11, r.position.y + 2, 10, 2), Color("282e40"))
	F.centred(c, Vector2(r.get_center().x, r.position.y + 9), "12:07", Color("dce2f0"))
	var tiles := [Color("58c868"), Color("8e58d8"), Color("e88a38"), Color("4898e8"), Color("e8c448"), Color("6c7690")]
	for i in 6:
		var tx := r.position.x + 5 + (i % 2) * 12
		var ty := r.position.y + 15 + int(i / 2) * 10
		c.draw_rect(Rect2(tx, ty, 9, 7), tiles[i])
		c.draw_rect(Rect2(tx + 1, ty + 1, 3, 2), tiles[i].lightened(.35))
	F.centred(c, Vector2(r.get_center().x, r.end.y - 5), "[P]", Color("98a4be"))
	if unread > 0:
		c.draw_circle(Vector2(r.end.x + 1, r.position.y), 5., Color("0a0812"))
		c.draw_circle(Vector2(r.end.x + 1, r.position.y), 4., Color("f04444"))
		F.centred(c, Vector2(r.end.x + 1, r.position.y + 1), str(mini(unread, 9)), Color.WHITE, 1, false)

func draw_banner(c: CanvasItem) -> void:
	var lines := F.wrap(banner.from + ": " + banner.text, 196)
	var h := lines.size() * 8 + 10
	var r := Rect2(MINI_RECT.position.x - 214, VIEW_H - h - 12, 206, h)
	c.draw_rect(r.grow(1), Color("0a0812"))
	c.draw_rect(r, Color(.08, .1, .15, .92))
	c.draw_rect(Rect2(r.position, Vector2(3, r.size.y)), Color("f2b630"))
	for i in lines.size():
		F.draw(c, r.position + Vector2(7, 5 + i * 8), lines[i], Color("f8eed8") if i == 0 else Color("c8cedc"))

func draw_phone(c: CanvasItem, mouse: Vector2) -> void:
	phone_buttons.clear()
	var y_off := (1. - slide) * (PHONE_H + 18)
	var x := PHONE_X
	var y := roundf(PHONE_Y + y_off)
	var r := Rect2(x, y, PHONE_W, PHONE_H)
	c.draw_rect(r.grow(3), Color("08060e"))
	c.draw_rect(r.grow(1), Color("3c4258"))
	c.draw_rect(r, Color("131624"))
	c.draw_rect(Rect2(x, y, PHONE_W, 14), Color("1d2236"))
	F.draw(c, Vector2(x + 6, y + 4), "NIGHT OWL", Color("7fcfd8"))
	F.draw(c, Vector2(x + PHONE_W - 42, y + 4), "$%d" % g.cash, Color("7ee080"))
	var tabs := [["crew", "CREW"], ["msg", "MSG"], ["intel", "INFO"], ["fixer", "SHOP"]]
	var tw := int(PHONE_W / 4)
	for i in tabs.size():
		var tid: String = tabs[i][0]
		var lbl: String = tabs[i][1]
		var tr := Rect2(x + i * tw, y + 14, tw, 14)
		var active := tab == tid
		var hov := tr.has_point(mouse)
		c.draw_rect(tr, Color("2e3c58") if active else (Color("232a3e") if hov else Color("181c2c")))
		if active:
			c.draw_rect(Rect2(tr.position.x, tr.end.y - 2, tr.size.x, 2), Color("7fcfd8"))
		F.centred(c, tr.get_center(), lbl, Color.WHITE if active else Color("98a0b8"))
		if tid == "msg" and unread > 0:
			c.draw_rect(Rect2(tr.end.x - 5, tr.position.y + 3, 3, 3), Color("f04848"))
		phone_buttons.append({"rect": tr, "run": func():
			tab = tid
			if tid == "msg":
				mark_read()})
	var cy := y + 34
	match tab:
		"crew":
			var hdr: String = ("CO-OP (%d/4)" % g.crew_players().size()) if g.net.is_coop() else ("DEE: " + String(g.crew.mode).to_upper())
			F.draw(c, Vector2(x + 7, cy), hdr, Color("f2b630"))
			cy += 11
			var opts := []
			if g.net.is_coop():
				opts = [
					["INVITE FRIENDS", "STEAM OVERLAY / CODE", func():
						if g.net.steam_lobby_id != 0:
							DisplayServer.clipboard_set(str(g.net.steam_lobby_id))
							g.net.open_steam_invite()
							g.toast("Lobby code copied!")
						else:
							g.toast("LAN Host running on port 7777")],
					["TACTICAL MAP [TAB]", "SHARED PLAN & PINGS", func(): toggle_map()],
					["CO-OP MENU [ESC]", "LOBBY & SETTINGS", func():
						phone_open = false
						g.menu_open = true],
				]
			else:
				opts = [
					["DISTRACT CLERK", "KEEP HIM TALKING", func(): g.crew.order("distract")],
					["CALL PICKUP", "BRING CAR ROUND", func(): g.crew.order("pickup")],
					["WAIT BY CAR", "KEEP WATCH", func(): g.crew.order("wait")],
					["TACTICAL MAP [TAB]", "PLAN & PINGS", func(): toggle_map()],
					["MULTIPLAYER [ESC]", "HOST / JOIN CO-OP", func():
						phone_open = false
						g.menu_open = true],
				]
			for o in opts:
				var br := Rect2(x + 6, cy, PHONE_W - 12, 26)
				var hov := br.has_point(mouse)
				c.draw_rect(br, Color("283650") if hov else Color("1c2234"))
				c.draw_rect(Rect2(br.position, Vector2(3, br.size.y)), Color("f2b630") if hov else Color("4a5a78"))
				F.draw(c, br.position + Vector2(7, 5), o[0], Color.WHITE)
				F.draw(c, br.position + Vector2(7, 15), o[1], Color("8c98b4"))
				phone_buttons.append({"rect": br, "run": o[2]})
				cy += 29
		"msg":
			var shown := messages.slice(maxi(0, messages.size() - 6))
			if shown.is_empty():
				F.draw(c, Vector2(x + 7, cy + 4), "NO MESSAGES YET.", Color("788098"))
			for m in shown:
				var lines := F.wrap(m.from + ": " + m.text, PHONE_W - 18)
				var bh := lines.size() * 8 + 6
				if cy + bh > y + PHONE_H - 16:
					break
				c.draw_rect(Rect2(x + 6, cy, PHONE_W - 12, bh), Color("1b2132"))
				for li in lines.size():
					F.draw(c, Vector2(x + 9, cy + 3 + li * 8), lines[li], Color("f2b630") if li == 0 and m.from in ["DEE", "NEWS"] else Color("d8dce8"))
				cy += bh + 4
		"intel":
			var lv: int = g.police.level()
			var pcols := [Color("70c880"), Color("f0c848"), Color("f08030"), Color("f04040")]
			var plbls := ["CALM", "POLICE CALLED", "WANTED", "PURSUIT!"]
			F.draw(c, Vector2(x + 7, cy), "SCANNER: " + plbls[lv], pcols[lv])
			cy += 11
			var desc: String = g.police.describe_known()
			for ln in F.wrap("KNOWN: " + ("NONE" if desc == "" else desc), PHONE_W - 14):
				F.draw(c, Vector2(x + 7, cy), ln, Color("b8c0d4"))
				cy += 8
			cy += 6
			var cams_seen: int = g.props.of("camera").filter(func(cm): return cm.seen).size()
			var facts := [
				"NITE OWL: " + ("POWER ON" if g.power else "BLACKOUT"),
				"CROWN PAWN: " + ("POWER ON" if g.pawn_power else "BLACKOUT"),
				"CAMS MAPPED: %d/4" % cams_seen,
				"APT 2B: " + ("EXPLORED" if seen_zones.apt else "UNEXPLORED"),
				"SAFEHOUSE: WEST GARAGE",
			]
			for ft in facts:
				F.draw(c, Vector2(x + 7, cy), ft, Color("c8d0e0"))
				cy += 11
		"fixer":
			var sp_r := Rect2(x + 6, cy - 2, (PHONE_W - 14) / 2, 13)
			var up_r := Rect2(sp_r.end.x + 2, cy - 2, (PHONE_W - 14) / 2, 13)
			c.draw_rect(sp_r, Color("2a3c58") if fixer_page == "supplies" else Color("1a2030"))
			c.draw_rect(up_r, Color("2a3c58") if fixer_page == "gear" else Color("1a2030"))
			F.centred(c, sp_r.get_center(), "SUPPLIES", Color.WHITE if fixer_page == "supplies" else Color("8a94ae"))
			F.centred(c, up_r.get_center(), "UPGRADES", Color.WHITE if fixer_page == "gear" else Color("8a94ae"))
			phone_buttons.append({"rect": sp_r, "run": func(): fixer_page = "supplies"})
			phone_buttons.append({"rect": up_r, "run": func(): fixer_page = "gear"})
			cy += 14
			var items := []
			if fixer_page == "supplies":
				items = [
					["SMOKE CAN ($60)", "BLIND & EVAC", 60, false, func(): g.request_buy("smoke", 60)],
					["JAMMER ($180)", "BLOCK 911 & CAMS", 180, false, func(): g.request_buy("jammer", 180)],
					["12X AMMO ($80)", "GUN RESERVE", 80, false, func(): g.request_buy("ammo", 80)],
					["BLOCK INTEL ($120)", "REVEAL ALL CAMS", 120, false, func(): g.request_buy("intel", 120)],
					["COOL HEAT ($350)", "SCRUB POLICE DESC", 350, false, func(): g.request_buy("heat", 350)],
				]
			else:
				items = [
					["CROWBAR ($160)", "QUIET FAST PRY", 160, g.upgrades.crowbar, func(): g.request_upgrade("crowbar", 160)],
					["PRO LOCKPICK ($200)", "2X FASTER CRACK", 200, g.upgrades.lockpick, func(): g.request_upgrade("lockpick", 200)],
					["BIG DUFFEL ($250)", "NO LOOT SLOWDOWN", 250, g.upgrades.duffel, func(): g.request_upgrade("duffel", 250)],
					["SILENCER ($300)", "QUIET PISTOL", 300, g.upgrades.silencer, func(): g.request_upgrade("silencer", 300)],
					["SHOTGUN ($450)", "SLOT 6 BREACHER", 450, g.upgrades.shotgun, func(): g.request_upgrade("shotgun", 450)],
				]
			for it in items:
				var br := Rect2(x + 6, cy, PHONE_W - 12, 25)
				var owned: bool = it[3]
				var afford: bool = g.cash >= it[2] and not owned
				var hov := br.has_point(mouse)
				c.draw_rect(br, Color("203628") if owned else (Color("26382e") if hov and afford else Color("1c2234")))
				c.draw_rect(Rect2(br.position, Vector2(3, br.size.y)), Color("50c878") if owned else (Color("7ee080") if afford else Color("5a4048")))
				F.draw(c, br.position + Vector2(6, 4), "OWNED: " + it[0].split(" (")[0] if owned else it[0], Color("80e898") if owned else (Color.WHITE if afford else Color("6a7080")))
				F.draw(c, br.position + Vector2(6, 14), it[1], Color("8c98b4"))
				if not owned:
					phone_buttons.append({"rect": br, "run": it[4]})
				cy += 28
	F.centred(c, Vector2(x + PHONE_W / 2., y + PHONE_H - 7), "[P] CLOSE   [TAB] MAP", Color("6a7490"))

func draw_map(c: CanvasItem, mouse: Vector2) -> void:
	map_buttons.clear()
	c.draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(.04, .05, .08, .94))
	F.draw(c, Vector2(18, 10), "NIGHT OWL - SHARED CREW TACTICAL MAP", Color("7fcfd8"))
	F.draw(c, Vector2(544, 10), "[TAB] CLOSE", Color("98a0b8"))
	c.draw_rect(MAP_RECT.grow(1), Color("3e4c68"))
	c.draw_rect(MAP_RECT, Color("131724"))
	var gx := MAP_RECT.position.x + 24.
	while gx < MAP_RECT.end.x:
		c.draw_line(Vector2(gx, MAP_RECT.position.y), Vector2(gx, MAP_RECT.end.y), Color(1, 1, 1, .03))
		gx += 24.
	var gy := MAP_RECT.position.y + 24.
	while gy < MAP_RECT.end.y:
		c.draw_line(Vector2(MAP_RECT.position.x, gy), Vector2(MAP_RECT.end.x, gy), Color(1, 1, 1, .03))
		gy += 24.
	_map_rect(c, Rect2(-14., 16.75, 60., 5.), Color("222736"))
	_map_rect(c, Rect2(-14., -1., 60., 2.75), Color("1e2332"))
	_map_rect(c, L.LOT, Color("252a3c"))
	for rf in L.ROOFS:
		_map_rect(c, L.rr(rf[0], rf[1], rf[2], rf[3]), Color("0f121c"))
	# All 5 street-front spaces!
	_map_rect(c, L.GARAGE, Color("243832"))
	_map_rect(c, L.APT, Color("3c3028") if seen_zones.apt else Color("1d1a22"))
	_map_rect(c, L.KIOSK, Color("303248") if seen_zones.kiosk else Color("181a24"))
	_map_rect(c, L.YARD, Color("282c3a") if seen_zones.yard else Color("161922"))
	_map_rect(c, L.SHOP, Color("224a40") if seen_zones.shop else Color("192428"))
	_map_rect(c, L.BACKROOM, Color("2e4440") if seen_zones.backroom else Color("161c22"))
	_map_rect(c, L.PAWN, Color("4a2832") if seen_zones.pawn else Color("241820"))
	_map_rect(c, L.PAWN_OFFICE, Color("2a3e36") if seen_zones.pawn_office else Color("181e20"))
	F.centred(c, world_to_map(L.GARAGE.get_center()), "GARAGE", Color("6ee098"))
	F.centred(c, world_to_map(Vector2(16.0, 0.5)), "NORTH SERVICE ALLEY", Color("505c78"))
	F.centred(c, world_to_map(Vector2(16.0, 19.3)), "WET AVENUE", Color("505c78"))
	F.centred(c, world_to_map(Vector2(25.5, 4.0)), "PARKING LOT", Color("505c78"))
	if not seen_zones.apt:
		F.centred(c, world_to_map(L.APT.get_center()), "APT 2B?", Color("a88870"))
	if not seen_zones.shop:
		F.centred(c, world_to_map(L.SHOP.get_center()), "NITE OWL?", Color("6aa094"))
	if not seen_zones.pawn:
		F.centred(c, world_to_map(L.PAWN.get_center()), "PAWN?", Color("e0a858"))
	for w in L.walls():
		_map_rect(c, w, Color("6e7ca0"))
	for cam in g.props.of("camera"):
		if not cam.seen and not g.known_cams:
			continue
		var cp := world_to_map(cam.pos)
		var pwr: bool = g.power if cam.site == "nite" else g.pawn_power
		if cam.alive and pwr and not g.props.is_jammed(cam.pos):
			var pts := PackedVector2Array([cp])
			for k in 9:
				var a: float = cam.ang - cam.fov / 2. + cam.fov * (float(k) / 8.)
				var dist: float = g.sight.ray(cam.pos, Vector2.from_angle(a), cam.range)
				pts.append(world_to_map(cam.pos + Vector2.from_angle(a) * dist))
			c.draw_colored_polygon(pts, Color(1., .25, .2, .2))
		c.draw_circle(cp, 3., Color("ff4444") if cam.alive and pwr else Color("606070"))
	for id in seen_objs.keys():
		var info: Dictionary = seen_objs[id]
		var o: Dictionary = info.obj
		var mp := world_to_map(info.pos)
		match o.kind:
			"breaker":
				var on: bool = g.power if o.site == "nite" else g.pawn_power
				c.draw_rect(Rect2(mp - Vector2(2.5, 2.5), Vector2(5, 5)), Color("f0d040") if on else Color("6a6a50"))
				F.draw(c, mp + Vector2(4, -3), "PWR", Color("f0d040"))
			"recorder":
				c.draw_rect(Rect2(mp - Vector2(2.5, 2.5), Vector2(5, 5)), Color("50e080") if o.tape else Color("804040"))
			"safe":
				if not o.carried and not o.cracked:
					c.draw_rect(Rect2(mp - Vector2(3, 3), Vector2(6, 6)), Color("90a8c8"))
					F.draw(c, mp + Vector2(5, -3), "SAFE", Color("a8c8f0"))
			"case":
				if not o.taken:
					c.draw_rect(Rect2(mp - Vector2(2, 2), Vector2(4, 4)), Color(o.col))
			"atm":
				if not o.taken:
					c.draw_rect(Rect2(mp - Vector2(2.5, 2.5), Vector2(5, 5)), Color("48c8ff"))
					F.draw(c, mp + Vector2(4, -3), "ATM", Color("68d8ff"))
			"till":
				if o.cash > 0:
					c.draw_rect(Rect2(mp - Vector2(2.5, 2.5), Vector2(5, 5)), Color("60d870"))
			"loot":
				if not o.taken:
					c.draw_rect(Rect2(mp - Vector2(2, 2), Vector2(4, 4)), Color("70d8a0"))
			"door":
				var col := Color("70e080") if o.open or not o.locked else Color("e08040")
				c.draw_rect(Rect2(mp - Vector2(2, 2), Vector2(4, 4)), col)
	# Vehicles (getaway coupe + garage van)
	for car in [g.getaway, g.crew_van]:
		if car != null and not car.is_empty() and not car.gone:
			var gp := world_to_map(car.pos)
			c.draw_rect(Rect2(gp - Vector2(5, 3), Vector2(10, 6)), Color("3898d0") if car == g.getaway else Color("d8c898"))
	# Last-seen people (faded if stale, bright if live)
	for key in seen_people.keys():
		var sp: Dictionary = seen_people[key]
		var age: float = g.time - sp.time
		if age > 90.:
			continue
		var a := 1.0 if sp.live else clampf(.65 - age / 140., .2, .65)
		var col: Color = sp.col
		col.a = a
		var mp := world_to_map(sp.pos)
		c.draw_circle(mp, 3. if sp.live else 2.5, col)
		if sp.live or age < 25.:
			F.draw(c, mp + Vector2(5, -3), sp.label + ("" if sp.live else "?"), col)
	# All Crew Players (always live in color-coded markers!)
	for pl in g.crew_players():
		if pl.hidden:
			continue
		var sl: int = int(pl.get("slot", 0))
		var col: Color = CREW_COLS[sl % CREW_COLS.size()]
		var pp := world_to_map(pl.pos)
		c.draw_circle(pp, 4., col)
		c.draw_line(pp, world_to_map(pl.pos + Vector2.from_angle(pl.face) * 2.8), col.lightened(.35), 1.5)
		F.draw(c, pp + Vector2(5, -3), "P%d" % (sl + 1), col)
	if not g.net.is_coop() and not g.dee.hidden:
		var dp := world_to_map(g.dee.pos)
		c.draw_circle(dp, 3.5, Color("f2b630"))
		F.draw(c, dp + Vector2(5, -3), "DEE", Color("f2b630"))
	# Freehand shared strokes & pings
	for st in strokes:
		for i in st.pts.size() - 1:
			c.draw_line(world_to_map(st.pts[i]), world_to_map(st.pts[i + 1]), st.col, 2.)
	if drawing and cur_stroke.size() >= 2:
		var col: Color = CREW_COLS[g.net.local_slot % CREW_COLS.size()]
		for i in cur_stroke.size() - 1:
			c.draw_line(world_to_map(cur_stroke[i]), world_to_map(cur_stroke[i + 1]), col.lightened(.2), 2.)
	for pg in pings:
		var mp := world_to_map(pg.pos)
		var rad := (1. - fmod(pg.t, 1.4) / 1.4) * 12. + 2.
		var pcol: Color = pg.get("col", Color(1., .85, .3))
		pcol.a = minf(1., pg.t * .5)
		c.draw_arc(mp, rad, 0., TAU, 16, pcol, 1.5)
	# Dossier side panel
	c.draw_rect(DOSSIER_RECT.grow(1), Color("3e4c68"))
	c.draw_rect(DOSSIER_RECT, Color("131724"))
	var dx := DOSSIER_RECT.position.x + 8
	var dy := DOSSIER_RECT.position.y + 8
	F.draw(c, Vector2(dx, dy), "BLOCK TARGETS", Color("7fcfd8"))
	dy += 13
	var targets := [
		["GARAGE (WEST)", "STASH / GEAR / VAN", Color("6ee098")],
		["APT 2B", "$1800 HOME BURGLARY", Color("d8a878")],
		["KIOSK", "$530 + SAFE CODE", Color("70b8d8")],
		["NITE OWL + ATM", "$2590 + 2 CAMS", Color("f268b0")],
		["CROWN PAWN", "$5740 + ARMED GUARD", Color("f8c448")],
	]
	for tg in targets:
		F.draw(c, Vector2(dx, dy), tg[0], tg[2])
		F.draw(c, Vector2(dx, dy + 8), tg[1], Color("98a4be"))
		dy += 22
	dy += 6
	F.draw(c, Vector2(dx, dy), "POLICE", Color("ff6655"))
	dy += 9
	var desc: String = g.police.describe_known()
	for ln in F.wrap("DESC: " + ("NONE" if desc == "" else desc), int(DOSSIER_RECT.size.x) - 16):
		F.draw(c, Vector2(dx, dy), ln, Color("d4c4c4"))
		dy += 8
	var btns := [
		["UNDO [Z]", func():
			if not strokes.is_empty():
				strokes.pop_back()],
		["CLEAR [C]", func():
			strokes.clear()
			pings.clear()],
		["GROUND: " + ("ON" if project_plan else "OFF"), func():
			project_plan = not project_plan],
	]
	var by := DOSSIER_RECT.end.y - 68
	for b in btns:
		var br := Rect2(dx, by, DOSSIER_RECT.size.x - 16, 18)
		var hov := br.has_point(mouse)
		c.draw_rect(br, Color("2a3854") if hov else Color("1d2436"))
		F.centred(c, br.get_center(), b[0], Color.WHITE)
		map_buttons.append({"rect": br, "run": b[1]})
		by += 21
	F.draw(c, Vector2(18, 328), "LMB: DRAW ROUTE   RMB: PING   Z: UNDO   C: CLEAR   G: GROUND OVERLAY", Color("8892aa"))
	F.draw(c, Vector2(18, 340), "BANK HAUL AT THE WEST GARAGE OR DRIVE OFF EITHER END OF THE STREET", Color("f2b630"))

func _map_rect(c: CanvasItem, wr: Rect2, col: Color) -> void:
	var a := world_to_map(wr.position)
	var b := world_to_map(wr.end)
	c.draw_rect(Rect2(a, b - a), col)

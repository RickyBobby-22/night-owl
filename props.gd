extends RefCounted
# Shared systemic world objects across all 4 addresses: doors, breakable glass, tills, safes,
# jewellery display cases, loose loot, cameras, recorders, breakers, street ATM, intel notes,
# safehouse stations, and deployed signal jammers.
const L = preload("res://layout.gd")
const PX := 24.0
const OUTLINE := Color("120e18")

var g
var objs: Array = []

func _init(game) -> void:
	g = game
	# --- Doors ---
	add({"kind": "door", "name": "back door", "rect": L.BACK_DOOR, "vertical": true, "open": false, "locked": true, "forced": false, "hp": 3, "key": "nite", "shut_t": 0.})
	add({"kind": "door", "name": "kiosk door", "rect": L.KIOSK_DOOR, "vertical": false, "open": false, "locked": true, "forced": false, "hp": 3, "key": "kiosk", "shut_t": 0.})
	add({"kind": "door", "name": "apt front door", "rect": L.APT_FRONT_DOOR, "vertical": false, "open": false, "locked": true, "forced": false, "hp": 3, "key": "apt", "shut_t": 0.})
	add({"kind": "door", "name": "apt alley door", "rect": L.APT_ALLEY_DOOR, "vertical": false, "open": false, "locked": true, "forced": false, "hp": 3, "key": "apt", "shut_t": 0.})
	add({"kind": "door", "name": "garage alley door", "rect": L.GARAGE_ALLEY_DOOR, "vertical": false, "open": false, "locked": false, "forced": false, "hp": 3, "key": "crew", "shut_t": 0.})
	add({"kind": "door", "name": "pawn alley door", "rect": L.PAWN_ALLEY_DOOR, "vertical": false, "open": false, "locked": true, "forced": false, "hp": 4, "key": "pawn", "shut_t": 0.})
	add({"kind": "door", "name": "pawn office door", "rect": L.PAWN_OFFICE_DOOR, "vertical": true, "open": false, "locked": true, "forced": false, "hp": 4, "key": "pawn", "shut_t": 0.})
	# --- Breakable Glass Windows ---
	for i in 3:
		var x0 := 4.75 + i * 2.5833
		add({"kind": "glass", "name": "shop window", "rect": Rect2(x0, 13.5, 2.5833, .5), "broken": false, "t": 0.})
	add({"kind": "glass", "name": "kiosk window", "rect": Rect2(.25, 13.5, 1.5, .5), "broken": false, "t": 0.})
	add({"kind": "glass", "name": "apt window", "rect": Rect2(-5.8, 13.5, 2.8, .5), "broken": false, "t": 0.})
	add({"kind": "glass", "name": "pawn window", "rect": Rect2(36.2, 13.5, 3.8, .5), "broken": false, "t": 0.})
	add({"kind": "glass", "name": "pawn window", "rect": Rect2(40.0, 13.5, 3.8, .5), "broken": false, "t": 0.})
	# --- Tills ---
	add({"kind": "till", "name": "nite owl till", "site": "nite", "pos": L.REGISTER, "pay": L.PAY_AT, "behind": Vector2(15.25, 6.9), "cash": 340, "open": false, "hp": 3})
	add({"kind": "till", "name": "pawn till", "site": "pawn", "pos": L.PAWN_REGISTER, "pay": L.PAWN_PAY_AT, "behind": L.PAWN_CLERK_AT, "cash": 520, "open": false, "hp": 3})
	# --- Heavy Safes ---
	add({"kind": "safe", "name": "nite owl safe", "site": "nite", "rect": L.SAFE, "value": 1800, "carried": false, "cracked": false})
	add({"kind": "safe", "name": "pawn vault safe", "site": "pawn", "rect": L.PAWN_SAFE, "value": 2600, "carried": false, "cracked": false})
	# --- Street ATM ---
	add({"kind": "atm", "name": "street atm", "rect": Rect2(18.95, 10.0, .45, .9), "cash": 450, "broken": false, "taken": false, "hp": 3})
	# --- Crown Pawn Display Cases (quiet pick = 100% value, smash = loud + 85% value) ---
	add({"kind": "case", "name": "diamond ring", "rect": Rect2(35.3, 8.0, 1.8, .85), "value": 650, "open": false, "broken": false, "taken": false, "col": "90e8ff"})
	add({"kind": "case", "name": "gold watch", "rect": Rect2(38.3, 8.0, 1.8, .85), "value": 520, "open": false, "broken": false, "taken": false, "col": "f8d048"})
	add({"kind": "case", "name": "ruby necklace", "rect": Rect2(35.3, 10.5, 1.8, .85), "value": 580, "open": false, "broken": false, "taken": false, "col": "ff5070"})
	add({"kind": "case", "name": "vintage guitar", "rect": Rect2(38.3, 10.5, 1.8, .85), "value": 420, "open": false, "broken": false, "taken": false, "col": "e08844"})
	# --- Intel Notes & Loose Valuables ---
	add({"kind": "note", "name": "safe receipt", "pos": Vector2(.95, 9.22), "from": Vector2(1.0, 9.8), "read": false, "grants": "safe_code"})
	add({"kind": "note", "name": "block blueprints", "pos": Vector2(40.5, 3.2), "from": Vector2(40.5, 4.0), "read": false, "grants": "blueprints"})
	# Kiosk loot
	add({"kind": "loot", "name": "cash box", "pos": Vector2(1.55, 9.25), "from": Vector2(1.5, 8.55), "value": 260, "weight": .2, "taken": false, "art": "cashbox"})
	for i in 3:
		add({"kind": "loot", "name": "phone", "pos": Vector2(2.47, 10.72 + i * .45), "from": Vector2(1.85, 10.72 + i * .45), "value": 90, "weight": .08, "taken": false, "art": "phone"})
	# Apt 2B Home Burglary loot
	add({"kind": "loot", "name": "jewellery box", "pos": Vector2(-1.5, 3.2), "from": Vector2(-1.5, 4.1), "value": 520, "weight": .15, "taken": false, "art": "jewels"})
	add({"kind": "loot", "name": "cash stash", "pos": Vector2(-5.4, 3.8), "from": Vector2(-4.1, 4.0), "value": 300, "weight": .08, "taken": false, "art": "cashbox"})
	add({"kind": "loot", "name": "laptop", "pos": Vector2(-4.8, 9.6), "from": Vector2(-4.8, 8.8), "value": 380, "weight": .18, "taken": false, "art": "phone"})
	add({"kind": "loot", "name": "framed painting", "pos": Vector2(-0.72, 12.1), "from": Vector2(-1.35, 12.1), "value": 600, "weight": .35, "taken": false, "art": "painting"})
	# --- CCTV Cameras & Recorders ---
	add({"kind": "camera", "name": "nite owl cam", "site": "nite", "pos": Vector2(18.25, 2.75), "ang": deg_to_rad(138.), "fov": deg_to_rad(74.), "range": 11., "alive": true, "seen": false})
	add({"kind": "camera", "name": "nite owl cam", "site": "nite", "pos": Vector2(3.75, 13.25), "ang": deg_to_rad(-38.), "fov": deg_to_rad(74.), "range": 11., "alive": true, "seen": false})
	add({"kind": "camera", "name": "pawn cam", "site": "pawn", "pos": Vector2(32.8, 13.1), "ang": deg_to_rad(-35.), "fov": deg_to_rad(76.), "range": 11.5, "alive": true, "seen": false})
	add({"kind": "camera", "name": "pawn cam", "site": "pawn", "pos": Vector2(44.1, 6.5), "ang": deg_to_rad(145.), "fov": deg_to_rad(76.), "range": 11.5, "alive": true, "seen": false})
	add({"kind": "recorder", "name": "nite owl recorder", "site": "nite", "pos": Vector2(5.85, 4.2), "tape": true, "evidence": []})
	add({"kind": "recorder", "name": "pawn recorder", "site": "pawn", "pos": Vector2(42.8, 3.2), "tape": true, "evidence": []})
	# --- Power Breakers ---
	add({"kind": "breaker", "name": "nite owl breaker", "site": "nite", "pos": Vector2(2.9, 5.3), "rect": L.BREAKER})
	add({"kind": "breaker", "name": "pawn breaker", "site": "pawn", "pos": Vector2(32.12, 5.3), "rect": L.PAWN_BREAKER})
	# --- Optional Safehouse Garage Stations ---
	add({"kind": "stash", "name": "stash locker", "pos": Vector2(-12.4, 4.2)})
	add({"kind": "wardrobe", "name": "wardrobe", "pos": Vector2(-12.4, 6.8)})
	add({"kind": "workbench", "name": "gear bench", "pos": Vector2(-8.0, 3.9)})
	for o in objs:
		apply(o)

func add(o: Dictionary) -> void:
	o.id = objs.size()
	objs.append(o)

func of(kind: String) -> Array:
	return objs.filter(func(o): return o.kind == kind)

func first(kind: String) -> Dictionary:
	for o in objs:
		if o.kind == kind:
			return o
	return {}

func by_site(kind: String, site: String) -> Dictionary:
	for o in objs:
		if o.kind == kind and o.get("site", "nite") == site:
			return o
	return first(kind)

func is_jammed(pos: Vector2) -> bool:
	for o in objs:
		if o.kind == "jammer" and o.t > 0. and o.pos.distance_to(pos) < 8.5:
			return true
	return false

func deploy_jammer(pos: Vector2) -> void:
	add({"kind": "jammer", "name": "signal jammer", "pos": pos, "t": 28.0})
	g.sfx.play("ping", pos, .75)
	g.popup(pos, "JAMMING 8.5M", Color("50f0d8"))

func solids() -> Array:
	var s := []
	for o in objs:
		match o.kind:
			"door":
				if not o.open:
					s.append(o.rect)
			"glass":
				if not o.broken:
					s.append(o.rect)
			"safe":
				if not o.carried:
					s.append(o.rect)
			"atm":
				if not o.broken:
					s.append(o.rect)
	return s

func seals(p: Vector2) -> bool:
	for o in objs:
		if (o.kind == "door" and not o.open) or (o.kind == "glass" and not o.broken):
			if o.rect.has_point(p):
				return true
	return false

func apply(o: Dictionary) -> void:
	match o.kind:
		"door":
			g.sight.mark(o.rect, 0 if o.open else 1)
			g.sight.nav_rect(o.rect, false)
		"glass":
			g.sight.nav_rect(o.rect, not o.broken)
		"safe":
			g.sight.nav_rect(o.rect, not o.carried)
		"atm":
			g.sight.nav_rect(o.rect, not o.broken)
	g.dyn_solids = solids()
	if g.smoke != null:
		g.smoke.refresh_open()

func set_door(o: Dictionary, open: bool) -> void:
	if o.open == open:
		return
	o.open = open
	o.shut_t = 0.
	g.sfx.play("door", o.rect.get_center(), .6)
	apply(o)

func door_at(p: Vector2, r := .6) -> Dictionary:
	for o in objs:
		if o.kind == "door" and o.rect.grow(r).has_point(p):
			return o
	return {}

func update(dt: float) -> void:
	for o in objs:
		if o.kind == "door" and o.open and not o.forced and o.get("auto", false):
			o.shut_t += dt
			var someone := false
			for p in g.people:
				if not p.hidden and o.rect.grow(.7).has_point(p.pos):
					someone = true
			if not someone and o.shut_t > 2.5:
				o.auto = false
				set_door(o, false)
		elif o.kind == "glass" and o.broken:
			o.t += dt
		elif o.kind == "jammer" and o.t > 0.:
			o.t = maxf(0., o.t - dt)

func pass_door(p: Dictionary, o: Dictionary) -> bool:
	if o.open:
		return true
	var has_key: bool = (
		(o.key == "nite" and p.kind in ["clerk", "driver"])
		or (o.key == "kiosk" and p.kind == "tech")
		or (o.key == "pawn" and p.kind in ["broker", "guard"])
		or (o.key == "apt" and p.kind == "resident")
		or p.kind == "officer"
	)
	if o.locked and not has_key:
		return false
	o.auto = true
	set_door(o, true)
	return true

# ---------------------------------------------------------------- damage
func break_glass(o: Dictionary, by_player: bool) -> void:
	if o.broken:
		return
	o.broken = true
	o.t = 0.
	apply(o)
	var c: Vector2 = o.rect.get_center()
	g.sfx.play("glass", c, 1.)
	g.debris(c, 16, Color(.75, .9, 1.))
	g.popup(c, "GLASS!", Color("8ce4ff"))
	g.noise(c, 16., "glass", by_player)
	if by_player:
		g.crime(c, 2, "broke a window")

func hit_door(o: Dictionary) -> void:
	if o.open:
		return
	o.hp -= 1
	var c: Vector2 = o.rect.get_center()
	g.sfx.play("thud", c, 1.)
	g.noise(c, 11., "bang", true)
	g.debris(c, 4, Color("8a6a48"))
	if o.hp <= 0:
		o.forced = true
		o.locked = false
		set_door(o, true)
		g.popup(c, "FORCED!", Color("f0a850"))
		g.crime(c, 2, "forced a door")

func hit_till(o: Dictionary) -> void:
	if o.open:
		return
	o.hp -= 1
	g.sfx.play("thud", o.pos, 1.)
	g.noise(o.pos, 10., "bang", true)
	g.debris(o.pos, 5, Color("50505e"))
	if o.hp <= 0:
		o.open = true
		g.crime(o.pos, 2, "smashed the till")

func hit_case(o: Dictionary) -> void:
	if o.broken or o.open:
		return
	o.broken = true
	o.open = true
	o.value = int(o.value * .85)  # smashing risks slight damage vs quiet pick
	var c: Vector2 = o.rect.get_center()
	g.sfx.play("glass", c, 1.)
	g.debris(c, 14, Color(.8, .92, 1.))
	g.popup(c, "SMASHED!", Color("ff9058"))
	g.noise(c, 16., "glass", true)
	g.crime(c, 2, "smashed a jewellery case")

func hit_atm(o: Dictionary, instant := false) -> void:
	if o.broken:
		return
	o.hp = 0 if instant else (o.hp - 1)
	var c: Vector2 = o.rect.get_center()
	g.sfx.play("thud", c, 1.)
	g.noise(c, 18. if instant else 13., "bang", true)
	g.debris(c, 16 if instant else 6, Color(.55, .85, 1.))
	if o.hp <= 0:
		o.broken = true
		apply(o)
		g.sfx.play("glass", c, .85)
		g.popup(c, "ATM CRACKED!", Color("68e8ff"))
		g.scatter_bills(c + Vector2(.5, 0), 8)
		g.crime(c, 2, "smashed the ATM")
		g.job_event("atm")
		g.toast("ATM cracked open! Grab the cash ($%d)." % o.cash)

func kill_camera(o: Dictionary, _by: String) -> void:
	if not o.alive:
		return
	o.alive = false
	g.sfx.play("glass", o.pos, .55)
	g.debris(o.pos, 7, Color(.6, .6, .7))
	g.popup(o.pos, "CAM OUT", Color("ffd058"))
	g.noise(o.pos, 8., "bang", true)
	g.crime(o.pos, 1, "wrecked a camera")

func strike(p: Vector2, radius: float, kind: String) -> bool:
	for o in objs:
		match o.kind:
			"glass":
				if not o.broken and o.rect.grow(radius).has_point(p):
					break_glass(o, true)
					return true
			"case":
				if not o.broken and not o.open and o.rect.grow(radius).has_point(p):
					hit_case(o)
					return true
			"camera":
				if o.alive and o.pos.distance_to(p) < radius + .28:
					kill_camera(o, kind)
					return true
			"door":
				if kind == "bat" and not o.open and o.rect.grow(radius).has_point(p):
					hit_door(o)
					return true
			"till":
				if kind == "bat" and not o.open and o.pos.distance_to(p) < radius + .35:
					hit_till(o)
					return true
			"atm":
				if kind == "bat" and not o.broken and o.rect.grow(radius).has_point(p):
					hit_atm(o, false)
					return true
	return false

# ---------------------------------------------------------------- interaction options
func options(pl: Dictionary) -> Array:
	var out := []
	var pos: Vector2 = pl.pos
	var heavy: bool = pl.get("carry", "") == "safe"
	var fast_tool: bool = g.upgrades.lockpick or g.upgrades.crowbar
	# Co-op revive downed teammate check first!
	for peer_p in g.crew_players():
		if peer_p != pl and peer_p.get("downed", false) and pos.distance_to(peer_p.pos) < 1.35 and not heavy:
			var target_p: Dictionary = peer_p
			out.append({"text": "revive " + String(target_p.get("name", "teammate")), "time": 2.2, "pos": target_p.pos, "oid": -1, "run": func():
				g.revive_player(target_p)})
	for o in objs:
		match o.kind:
			"door":
				var c: Vector2 = o.rect.get_center()
				if pos.distance_to(c) > 1.15 or heavy:
					continue
				if o.open and not o.forced:
					out.append({"text": "close " + o.name, "time": 0., "pos": c, "oid": o.id, "run": func(): set_door(o, false)})
				elif not o.open and not o.locked:
					out.append({"text": "open " + o.name, "time": 0., "pos": c, "oid": o.id, "run": func(): set_door(o, true)})
				elif not o.open:
					var pick_t := 1.6 if g.upgrades.crowbar else (2.1 if g.upgrades.lockpick else 3.8)
					var lbl := "pry quietly (crowbar)" if g.upgrades.crowbar else "pick lock"
					out.append({"text": lbl, "time": pick_t, "pos": c, "oid": o.id, "noise": 1.5, "run": func():
						o.locked = false
						set_door(o, true)
						g.toast("Unlocked " + o.name + ".")})
			"till":
				if heavy or o.cash <= 0:
					continue
				var keeper: Dictionary = g.clerk if o.site == "nite" else g.broker
				var complying: bool = not keeper.is_empty() and keeper.state == "comply" and keeper.pos.distance_to(o.behind) < 2.0
				var near_front: bool = pos.distance_to(o.pay) < 1.15
				var near_back: bool = pos.distance_to(o.behind) < 1.2
				if near_front or near_back:
					if o.open:
						out.append({"text": "grab cash ($%d)" % o.cash, "time": .5, "pos": o.pos, "oid": o.id, "run": func():
							g.take_cash(o.cash, o.name)
							o.cash = 0})
					elif complying:
						out.append({"text": "empty till ($%d)" % o.cash, "time": 1.2, "pos": o.pos, "oid": o.id, "run": func():
							g.take_cash(o.cash, o.name)
							o.cash = 0
							o.open = true
							g.crime(o.pos, 2, "robbed the till")})
					elif near_front and o.site == "nite" and keeper.serving and not g.npcs.alarmed(keeper):
						out.append({"text": "buy soda ($2)", "time": .9, "pos": o.pos, "oid": o.id, "run": func():
							g.buy()})
					else:
						var pry_t := 1.6 if fast_tool else 3.0
						out.append({"text": "pry till open", "time": pry_t, "pos": o.pos, "oid": o.id, "noise": 5., "run": func():
							o.open = true
							g.crime(o.pos, 2, "pried the till")})
			"safe":
				if not o.carried and not o.cracked and not heavy and pos.distance_to(o.rect.get_center()) < 1.2:
					var has_code: bool = o.site == "nite" and g.has_safe_code
					var crack_t := 1.8 if has_code else (2.8 if fast_tool else 5.2)
					var lbl := "crack safe (code!)" if has_code else "crack safe ($%d)" % o.value
					out.append({"text": lbl, "time": crack_t, "pos": o.rect.get_center(), "oid": o.id, "run": func():
						o.cracked = true
						g.take_cash(o.value, o.name)
						g.scatter_bills(o.rect.get_center() + Vector2(.4, .4), 10)
						g.crime(o.rect.get_center(), 1, "cracked a safe")})
					out.append({"text": "lift safe (carry)", "time": 0., "pos": o.rect.get_center(), "oid": o.id, "run": func():
						o.carried = true
						apply(o)
						pl.carry = "safe"
						pl.carry_val = o.value
						pl.carry_id = o.id
						pl.weapon = ""
						g.crime(o.rect.get_center(), 1, "carried off a safe")})
			"case":
				var cc: Vector2 = o.rect.get_center()
				if heavy or o.taken or pos.distance_to(cc) > 1.35:
					continue
				if o.open:
					out.append({"text": "grab " + o.name + " ($%d)" % o.value, "time": .55, "pos": cc, "oid": o.id, "run": func():
						o.taken = true
						g.take_item(o.name, o.value, .12)
						g.crime(cc, 2, "stole " + o.name)})
				else:
					var pick_t := 1.5 if fast_tool else 3.0
					out.append({"text": "pick case (" + o.name + ")", "time": pick_t, "pos": cc, "oid": o.id, "noise": 1.2, "run": func():
						o.open = true
						g.sfx.play("door", cc, .4)
						g.toast("Case unlocked quietly.")})
			"atm":
				var ac: Vector2 = o.rect.get_center()
				if heavy or pos.distance_to(ac + Vector2(.4, 0)) > 1.3:
					continue
				if not o.broken:
					var atm_t := 2.0 if fast_tool else 3.6
					out.append({"text": "pry atm ($450)", "time": atm_t, "pos": ac, "oid": o.id, "noise": 11., "run": func():
						hit_atm(o, true)})
				elif not o.taken:
					out.append({"text": "grab atm cash ($%d)" % o.cash, "time": .55, "pos": ac, "oid": o.id, "run": func():
						o.taken = true
						g.take_cash(o.cash, "atm")})
			"note":
				var nf: Vector2 = o.get("from", o.pos)
				if not o.read and not heavy and pos.distance_to(nf) < 1.15:
					out.append({"text": "read " + o.name, "time": 0., "pos": o.pos, "oid": o.id, "run": func():
						o.read = true
						g.sfx.play_ui("ping", .65)
						if o.grants == "safe_code":
							g.has_safe_code = true
							g.toast("Got Nite Owl safe code! Cracking takes 1.8s.")
						else:
							g.phone.reveal_block_intel()
							g.take_cash(450, "blueprints")
							g.toast("Block blueprints stolen! All cameras & layouts mapped.")})
			"loot":
				var from: Vector2 = o.get("from", o.pos)
				if not o.taken and not heavy and pos.distance_to(from) < 1.0:
					out.append({"text": "take " + o.name + " ($%d)" % o.value, "time": .6, "pos": o.pos, "oid": o.id, "run": func():
						o.taken = true
						g.take_item(o.name, o.value, o.weight)
						g.crime(o.pos, 1, "took " + o.name)})
			"recorder":
				if heavy or pos.distance_to(o.pos) > 1.2:
					continue
				if o.tape:
					out.append({"text": "steal cctv tape", "time": 1.1, "pos": o.pos, "oid": o.id, "run": func():
						o.tape = false
						o.evidence = []
						g.known_cams = true
						for cam in of("camera"):
							if cam.site == o.site:
								cam.seen = true
						g.toast("Tape stolen - cameras wiped & mapped.")})
			"breaker":
				if heavy or pos.distance_to(o.pos) > 1.15:
					continue
				var is_on: bool = g.power if o.site == "nite" else g.pawn_power
				out.append({"text": ("cut " if is_on else "restore ") + o.site + " power", "time": .65, "pos": o.pos, "oid": o.id, "run": func():
					if o.site == "nite":
						g.set_power(not g.power)
					else:
						g.set_pawn_power(not g.pawn_power)})
			"jammer":
				if heavy or pos.distance_to(o.pos) > 1.0:
					continue
				out.append({"text": "pick up jammer", "time": 0., "pos": o.pos, "oid": o.id, "run": func():
					o.t = 0.
					objs.erase(o)
					g.jammers += 1
					g.toast("Jammer retrieved.")})
			"stash":
				if pos.distance_to(o.pos) < 1.35:
					var bankable: int = g.hauled + g.trunk_value + (int(pl.get("carry_val", 1800)) if heavy else 0)
					if bankable > 0:
						out.append({"text": "bank haul ($%d)" % bankable, "time": 0., "pos": o.pos, "oid": o.id, "run": func():
							g.bank_at_safehouse()})
			"wardrobe":
				if not heavy and pos.distance_to(o.pos) < 1.25:
					var next_o: int = (int(pl.outfit) + 1) % g.OUTFITS.size()
					out.append({"text": "outfit: " + g.OUTFITS[next_o].name, "time": 0., "pos": o.pos, "oid": o.id, "run": func():
						g.change_outfit(pl, next_o)})
			"workbench":
				if not heavy and pos.distance_to(o.pos) < 1.35:
					out.append({"text": "open gear bench", "time": 0., "pos": o.pos, "oid": o.id, "run": func():
						g.phone.tab = "fixer"
						g.phone.fixer_page = "gear"
						g.phone.phone_open = true})
	g.car_options(pl, out)
	out.sort_custom(func(a, b): return pos.distance_to(a.pos) < pos.distance_to(b.pos))
	return out

# ---------------------------------------------------------------- network snapshot helpers
func export_state() -> Array:
	var arr := []
	for o in objs:
		var s := {"id": o.id, "kind": o.kind}
		for k in ["open", "locked", "forced", "broken", "carried", "cracked", "taken", "read", "alive", "tape", "cash", "t"]:
			if o.has(k):
				s[k] = o[k]
		if o.kind == "jammer":
			s["pos"] = [o.pos.x, o.pos.y]
		arr.append(s)
	return arr

func apply_state(arr: Array) -> void:
	var dirty := false
	for s in arr:
		var id: int = int(s.id)
		if id < objs.size():
			var o: Dictionary = objs[id]
			for k in ["open", "locked", "forced", "broken", "carried", "cracked", "taken", "read", "alive", "tape", "cash", "t"]:
				if s.has(k) and o.get(k) != s[k]:
					o[k] = s[k]
					if k in ["open", "broken", "carried"]:
						dirty = true
						apply(o)
		elif s.kind == "jammer" and float(s.get("t", 0.)) > 0.:
			var pos := Vector2(s.pos[0], s.pos[1])
			if not objs.any(func(x): return x.kind == "jammer" and x.id == id):
				objs.append({"id": id, "kind": "jammer", "name": "signal jammer", "pos": pos, "t": float(s.t)})
	if dirty:
		g.dyn_solids = solids()

# ---------------------------------------------------------------- drawing
func draw(c: CanvasItem, highlight_id := -1) -> void:
	for o in objs:
		var hi: bool = o.id == highlight_id
		match o.kind:
			"door":
				draw_door(c, o, hi)
			"glass":
				draw_glass(c, o)
			"till":
				if hi:
					L.R(c, o.pos.x - .35, o.pos.y - .25, o.pos.x + .35, o.pos.y + .35, Color(1., .88, .35, .38))
				if o.open:
					L.box(c, o.pos.x - .28, o.pos.y + .04, o.pos.x + .28, o.pos.y + .38, "3a3a46")
					if o.cash > 0:
						L.R(c, o.pos.x - .2, o.pos.y + .1, o.pos.x + .2, o.pos.y + .28, "62b462")
			"safe":
				if not o.carried:
					var r: Rect2 = o.rect
					L.R(c, r.position.x + .08, r.position.y + .14, r.end.x + .12, r.end.y + .18, Color(0, 0, 0, .35))
					if hi:
						L.R(c, r.position.x - .06, r.position.y - .06, r.end.x + .06, r.end.y + .06, Color(1., .88, .35, .85))
					L.box(c, r.position.x, r.position.y, r.end.x, r.end.y, "4e5466")
					L.R(c, r.position.x + .05, r.position.y + .05, r.end.x - .05, r.position.y + .36, "6c7488")
					L.R(c, r.position.x + .05, r.position.y + .05, r.end.x - .05, r.position.y + .1, "868fa4")
					L.R(c, r.position.x + .04, r.position.y + .36, r.end.x - .04, r.position.y + .40, OUTLINE)
					var dial := Vector2((r.position.x + r.end.x) * .5, r.position.y + .66)
					if o.cracked:
						L.R(c, r.position.x + .1, r.position.y + .42, r.end.x - .1, r.end.y - .08, "1a1e28")
					else:
						L.dot(c, dial, .14, "202430")
						L.dot(c, dial, .10, "9ca4b8")
						L.dot(c, dial, .04, "323846")
			"case":
				var r: Rect2 = o.rect
				if hi:
					L.R(c, r.position.x - .05, r.position.y - .05, r.end.x + .05, r.end.y + .05, Color(1., .88, .35, .7))
				if not o.taken:
					var mid := r.get_center() - Vector2(0, .06)
					L.dot(c, mid, .18, OUTLINE)
					L.dot(c, mid, .13, o.col)
					L.dot(c, mid - Vector2(.04, .04), .05, "ffffff")
				if not o.broken and not o.open:
					L.R(c, r.position.x + .06, r.position.y + .06, r.end.x - .06, r.position.y + .54, Color(.7, .92, 1., .26))
					c.draw_line((r.position + Vector2(.18, .12)) * PX, (r.position + Vector2(.55, .48)) * PX, Color(1, 1, 1, .45), 1.)
				elif o.broken:
					L.R(c, r.position.x + .1, r.position.y + .1, r.position.x + .3, r.position.y + .22, Color(.8, .95, 1., .55))
					L.R(c, r.end.x - .35, r.position.y + .3, r.end.x - .12, r.position.y + .42, Color(.8, .95, 1., .55))
			"atm":
				var ar: Rect2 = o.rect
				if hi:
					L.R(c, ar.position.x - .06, ar.position.y - .06, ar.end.x + .08, ar.end.y + .06, Color(1., .88, .35, .85))
				L.box(c, ar.position.x, ar.position.y, ar.end.x, ar.end.y, "384c68" if not o.broken else "282c38")
				if not o.broken:
					L.R(c, ar.position.x + .08, ar.position.y + .14, ar.end.x - .06, ar.position.y + .48, "4498c8")
					L.R(c, ar.position.x + .12, ar.position.y + .56, ar.end.x - .08, ar.position.y + .72, "202634")
				elif not o.taken:
					L.R(c, ar.end.x + .04, ar.position.y + .25, ar.end.x + .26, ar.position.y + .62, "62c468")
			"note":
				if not o.read:
					if hi:
						L.R(c, o.pos.x - .18, o.pos.y - .18, o.pos.x + .18, o.pos.y + .18, Color(1., .88, .35, .85))
					var col := "f2e8b8" if o.grants == "safe_code" else "5890c8"
					L.box(c, o.pos.x - .14, o.pos.y - .12, o.pos.x + .14, o.pos.y + .12, col)
					L.R(c, o.pos.x - .08, o.pos.y - .04, o.pos.x + .08, o.pos.y - .01, "2a3040")
			"loot":
				if o.taken:
					continue
				if hi:
					L.R(c, o.pos.x - .3, o.pos.y - .22, o.pos.x + .3, o.pos.y + .22, Color(1., .88, .35, .75))
				match o.art:
					"cashbox":
						L.box(c, o.pos.x - .24, o.pos.y - .16, o.pos.x + .24, o.pos.y + .18, "345c92")
						L.R(c, o.pos.x - .18, o.pos.y - .12, o.pos.x + .18, o.pos.y, "4e7eb8")
						L.R(c, o.pos.x - .06, o.pos.y + .03, o.pos.x + .06, o.pos.y + .10, "e0c860")
					"jewels":
						L.box(c, o.pos.x - .2, o.pos.y - .14, o.pos.x + .2, o.pos.y + .14, "78283a")
						L.R(c, o.pos.x - .1, o.pos.y - .05, o.pos.x + .1, o.pos.y + .04, "f0c848")
					"painting":
						L.box(c, o.pos.x - .12, o.pos.y - .42, o.pos.x + .12, o.pos.y + .42, "b88c38")
						L.R(c, o.pos.x - .06, o.pos.y - .34, o.pos.x + .06, o.pos.y + .34, "3a6882")
					_:
						L.box(c, o.pos.x - .12, o.pos.y - .17, o.pos.x + .12, o.pos.y + .17, "1c202c")
						L.R(c, o.pos.x - .07, o.pos.y - .13, o.pos.x + .07, o.pos.y + .09, "4a88b8")
			"camera":
				var p: Vector2 = (o.pos * PX).round()
				var h := Vector2.from_angle(o.ang)
				c.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), OUTLINE)
				c.draw_line(p, (p + h * 7.).round(), OUTLINE, 4.)
				c.draw_line(p, (p + h * 6.).round(), Color("d4d6e4") if o.alive else Color("4a4a54"), 2.)
			"recorder":
				if hi:
					L.R(c, o.pos.x - .46, o.pos.y - .34, o.pos.x + .46, o.pos.y + .26, Color(1., .88, .35, .75))
				L.box(c, o.pos.x - .4, o.pos.y - .18, o.pos.x + .4, o.pos.y + .18, "2a2d3a")
				L.box(c, o.pos.x - .3, o.pos.y - .32, o.pos.x + .3, o.pos.y - .16, "1c202c")
				if o.tape:
					L.R(c, o.pos.x - .24, o.pos.y - .02, o.pos.x + .04, o.pos.y + .08, "787c8e")
			"breaker":
				var br: Rect2 = o.rect
				if hi:
					L.R(c, br.position.x - .08, br.position.y - .08, br.end.x + .08, br.end.y + .08, Color(1., .88, .35, .85))
				L.box(c, br.position.x, br.position.y, br.end.x, br.end.y, "56685c")
				var on: bool = g.power if o.site == "nite" else g.pawn_power
				L.R(c, br.position.x + .03, br.position.y + (.14 if on else .40), br.end.x - .03, br.position.y + (.26 if on else .52), "f0d040")
			"jammer":
				var jp: Vector2 = (o.pos * PX).round()
				c.draw_circle(jp, 6., OUTLINE)
				c.draw_circle(jp, 4.5, Color("2e3c46"))
				if o.t > 0.:
					var pulse := fmod(g.time * 2.2, 1.0)
					c.draw_arc(jp, 10. + pulse * 180., 0., TAU, 28, Color(.3, .95, .85, (1. - pulse) * .28), 1.)

func draw_door(c: CanvasItem, o: Dictionary, hi := false) -> void:
	var r: Rect2 = o.rect
	if hi:
		L.R(c, r.position.x - .06, r.position.y - .06, r.end.x + .06, r.end.y + .06, Color(1., .88, .35, .75))
	if not o.open:
		L.box(c, r.position.x, r.position.y, r.end.x, r.end.y, "8c5c3a")
		L.R(c, r.position.x + .05, r.position.y + .05, r.end.x - .05, r.position.y + .14, "aa744a")
		var mid := r.get_center()
		L.R(c, mid.x - .06, mid.y - .06, mid.x + .06, mid.y + .06, "ebd064")
	else:
		var col := "725034" if not o.forced else "4e3624"
		if o.vertical:
			L.box(c, r.end.x, r.position.y, r.end.x + .85, r.position.y + .14, col)
		else:
			L.box(c, r.position.x, r.end.y, r.position.x + .14, r.end.y + .7, col)

func draw_glass(c: CanvasItem, o: Dictionary) -> void:
	var r: Rect2 = o.rect
	if not o.broken:
		L.box(c, r.position.x, r.position.y, r.end.x, r.position.y + .28, "5e8da4")
		var x := r.position.x + .25
		while x < r.end.x - .3:
			L.R(c, x, r.position.y + .06, x + .42, r.position.y + .14, "b8e4f4")
			x += 1.
	else:
		var x := r.position.x
		var k := 0
		while x < r.end.x:
			var h: float = [.06, .13, .04, .11][k % 4]
			L.R(c, x, r.position.y, minf(x + .19, r.end.x), r.position.y + h, "78acc4")
			x += .19
			k += 1
		var rng := RandomNumberGenerator.new()
		rng.seed = o.id * 31
		for i in 22:
			var p := Vector2(rng.randf_range(r.position.x, r.end.x), r.position.y + rng.randf_range(-1.2, 1.4))
			L.R(c, p.x, p.y, p.x + .06, p.y + .06, "b2e2f6" if i % 3 else "f0faff")

func draw_emit(c: CanvasItem, time: float) -> void:
	for o in objs:
		if o.kind == "camera" and o.alive:
			var pwr: bool = g.power if o.site == "nite" else g.pawn_power
			var jammed := is_jammed(o.pos)
			if pwr and not jammed and fmod(time, 1.4) < .7:
				var p: Vector2 = (o.pos * PX).round()
				c.draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(1., .16, .12))
		elif o.kind == "recorder":
			var pwr: bool = g.power if o.site == "nite" else g.pawn_power
			if pwr:
				L.R(c, o.pos.x - .27, o.pos.y - .30, o.pos.x + .27, o.pos.y - .18, Color(.28, .55, .72) * (.85 + .15 * sin(time * 9.)))
				L.R(c, o.pos.x + .21, o.pos.y - .10, o.pos.x + .29, o.pos.y - .02, Color(.25, 1., .38) if o.tape else Color(1., .28, .12))
		elif o.kind == "breaker":
			var br: Rect2 = o.rect
			var on: bool = g.power if o.site == "nite" else g.pawn_power
			L.R(c, br.position.x + .06, br.position.y + .06, br.end.x - .06, br.position.y + .12, Color(.25, 1., .38) if on else Color(1., .25, .15))
		elif o.kind == "atm" and not o.broken:
			L.R(c, o.rect.position.x + .08, o.rect.position.y + .14, o.rect.end.x - .06, o.rect.position.y + .48, Color(.28, .78, 1.))
		elif o.kind == "jammer" and o.t > 0. and fmod(time * 6., 2.) < 1.:
			c.draw_circle((o.pos * PX).round(), 3., Color(.3, 1., .88))

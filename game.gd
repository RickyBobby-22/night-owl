extends Node
# Scene flow, players, the shared event bus and saving. The host runs the simulation; everything that
# changes the world goes through ev(), so guests and late joiners replay the same events.
const D = preload("res://defs.gd")
const World = preload("res://world.gd")
const People = preload("res://people.gd")
const Combat = preload("res://combat.gd")
const Uses = preload("res://uses.gd")
const Npcs = preload("res://npcs.gd")
const View = preload("res://view.gd")
const Hud = preload("res://hud.gd")
const Sfx = preload("res://sfx.gd")
const Net = preload("res://net.gd")
const Pad = preload("res://pad.gd")
const PX := 24.
const WALK := 3.05
const SPRINT := 5.45
const CROUCH := 1.75
const CARRY := 1.9
const NAMED := {"safe": "SAFE", "till": "REGISTER", "atm": "CASH MACHINE", "crown": "THE CROWN", "breaker": "BREAKER", "camera": "CAMERA", "cctv": "TAPES", "security": "TAPES", "alarm_box": "FIRE ALARM", "vent": "VENT", "propane": "PROPANE", "pickup": "TRUCK", "tow": "TRUCK", "payphone": "PHONE", "lockers": "UNIFORMS", "deposit": "DEPOSIT BOXES", "exec_desk": "DESK", "desk": "DESK", "roller_switch": "DOOR SWITCH", "getaway": "THE CAR", "gembench": "STONES", "microwave": "MICROWAVE", "guitars": "GUITARS", "case_": "CASE", "gold": "GOLD", "cash": "CASH", "cooler": "DRINKS", "painting": "PAINTING"}
const WHO := {"clerk": "THE CLERK", "stocker": "STAFF", "broker": "THE MANAGER", "jeweller": "STAFF", "guard": "A GUARD", "watchman": "A GUARD", "cop": "AN OFFICER", "swat": "AN OFFICER", "customer": "A CUSTOMER"}
const PERSIST := ["wall", "win", "door", "obj", "addobj", "power", "firebell", "carpos", "itemadd", "itemdel", "weap", "weapdel", "lightoff", "know", "alarm"]

var world
var combat
var uses
var npcs
var view
var hud
var sfx
var net
var pad
var head := false            # headless: no drawing, no sound
var save_path := "user://night_owl_2.json"
var save := {}
var rng := RandomNumberGenerator.new()

var scene := "den"
var over := ""               # "", "dead", "paid"
var over_t := 0.
var menu := "title"
var time := 0.
var tick := 0
var job_t := 0.
var tscale := 1.
var stop_t := 0.             # hitstop
var fade := 1.
var fade_to := ""            # map to load once the screen is black
var players: Array = []
var me := 0                  # local slot
var items := {}              # loose things on the floor: id -> {k, pos, vel, v, t}
var weaps := {}              # dropped weapons: id -> {w, pos, mag, ang}
var next_id := 1
var log_ev: Array = []
var stash := 0.              # already in the car
var heat := 0                # 0 nobody knows, 1 somebody knows, 2 police called
var police_t := -1.
var wave := 0
var known := {}              # what the crew has learned: code
var ways := {}
var tally := {}
var result := {}
var cam := Vector2(14, 9)
var kick := Vector2.ZERO
var shake := 0.
var mouse := Vector2.ZERO    # world metres
var wheel := false
var wheel_v := Vector2.ZERO
var wheel_t := 0.
var pressed := {}
var bot := {}                # tests drive the local player through this
var toast_list: Array = []
var pings: Array = []         # things the crew pointed at: {slot, id, pos, label, t, T}
var jam_t := 0.              # seconds nothing can phone home
var jam_at := Vector2.ZERO
var paint := 0               # what colour the host painted the car
var mouse_was := Vector2.ZERO
var alarm_by := ""
var alarm_kind := ""         # "", "loud", "silent", "call", "fire"

func _ready() -> void:
	rng.randomize()
	head = DisplayServer.get_name() == "headless"
	var args := OS.get_cmdline_user_args()
	var tool := ""
	for a in args:
		if a in ["--test", "--shots", "--fps", "--host-test", "--join-test"]:
			tool = a
	if tool != "":
		save_path = "user://night_owl_2_test.json"
	load_save()
	pad = Pad.new(self)
	combat = Combat.new(self)
	uses = Uses.new(self)
	npcs = Npcs.new(self)
	sfx = Sfx.new(self)
	net = Net.new(self)
	if not head:
		view = View.new()
		view.g = self
		hud = Hud.new()
		hud.g = self
		add_child(view)
		add_child(hud)
		if save.full and tool == "":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	players = [new_player(0, net.my_name())]
	paint = int(save.paint)
	enter("den")
	if tool != "":
		menu = ""
		var t = load("res://shots.gd" if tool in ["--shots", "--fps"] else "res://tests.gd").new()
		t.g = self
		t.mode = tool
		add_child(t)

# ---------------------------------------------------------------- saving
func load_save() -> void:
	save = {"bank": 250., "own": ["pistol", "bat"], "stock": {"smoke": 1, "c4": 0}, "vest": false, "coat": 0, "mask": 0, "best": {}, "ways": {}, "done": {}, "runs": 0, "full": true, "vol": .8, "music": .6, "shake": 1., "name": "YOU", "rumble": 1., "kit": ["picks"], "coats": [0, 1, 2, 3, 4, 5], "masks": [0, 1, 2, 3, 4], "finish": 0, "finishes": [0], "paint": 0, "paints": [0], "range": 0.}
	save.stock = {"smoke": 1, "flash": 0, "c4": 0, "jam": 0}
	if save_path.ends_with("_test.json"):
		save.full = false
		return
	if FileAccess.file_exists(save_path):
		var got = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		if got is Dictionary:
			var stock: Dictionary = save.stock
			save.merge(got, true)
			stock.merge(save.stock, true)      # an older save knows fewer gadgets
			save.stock = stock
	for k in ["coats", "masks", "finishes", "paints"]:
		save[k] = save[k].map(func(v): return int(v))
	save.coat = clampi(int(save.coat), 0, D.COATS.size() - 1)
	save.mask = clampi(int(save.mask), 0, D.MASKS.size() - 1)
	save.finish = clampi(int(save.finish), 0, D.FINISH.size() - 1)
	save.paint = clampi(int(save.paint), 0, D.PAINT.size() - 1)

func store() -> void:
	if save_path.ends_with("_test.json"):
		return
	var f := FileAccess.open(save_path + ".new", FileAccess.WRITE)
	if f == null:
		toast("COULDN'T SAVE: " + error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(save))
	f.close()
	var err := DirAccess.rename_absolute(save_path + ".new", save_path)
	if err != OK:
		toast("COULDN'T SAVE: " + error_string(err))

# ---------------------------------------------------------------- players
func new_player(slot: int, nm: String) -> Dictionary:
	var mine := slot == me
	var p := People.make(coat_look(int(save.coat) if mine else slot + 1, int(save.mask) if mine else slot + 1), Vector2.ZERO)
	p.merge({"slot": slot, "name": nm, "vel": Vector2.ZERO, "hp": 3, "max_hp": 3, "aim": Vector2(1, 0), "w": "hands", "last_w": "pistol", "ammo": {}, "own": ["pistol", "bat"], "kit": [], "finish": int(save.finish) if mine else 0, "gad": {}, "bag": 0., "bag_w": 0., "keys": {}, "cd": 0.,
		"bloom": 0., "raise": 0., "swing": 0., "reload": 0., "reload_w": "", "pump": 0., "ads": false, "dive": 0., "dive_cd": 0., "dive_v": Vector2.ZERO, "vault": [], "hurt": 0., "step": 0., "heavy": "", "heavy_v": 0., "drag": -1, "uniform": false, "crime": 0.,
		"use_t": 0., "use_key": "", "use_txt": "", "use_need": 1., "vent": 0., "seen_bare": false, "gunuses": 3, "recoil": 0., "net_pos": Vector2.ZERO, "net_face": 0., "prev": Vector2.ZERO}, true)
	return p

func coat_look(c: int, m: int) -> Dictionary:
	c = posmod(c, D.COATS.size())
	m = posmod(m, D.MASKS.size())
	var ex: Dictionary = D.COATS[c][3].duplicate()
	for k in ["sleeve", "pants", "patc", "hat"]:
		if ex.has(k):
			ex[k] = Color(ex[k])
	var d := {"hood": true, "maskc": Color(D.MASKS[m][1]), "full": m > 0, "maskx": D.MASKS[m][3], "strap": true, "coat_i": c, "mask_i": m}
	d.merge(ex, true)
	return People.look(D.COATS[c][1], "2a1c18", "c98d68", d)

func local() -> Dictionary:
	for p in players:
		if p.slot == me:
			return p
	return players[0]

func by_slot(s: int) -> Dictionary:
	for p in players:
		if p.slot == s:
			return p
	return {}

func gear_up(p: Dictionary) -> void:
	p.hp = 3
	p.max_hp = 3
	p.w = "hands"
	p.last_w = "pistol"
	p.ammo = {}
	for w in D.WEAPONS:
		var d: Dictionary = D.WEAPONS[w]
		if d.has("mag"):
			p.ammo[w] = [d.mag, d.spare]
	p.gad = {"smoke": 1, "flash": 0, "c4": 0, "jam": 0, "coin": 5}
	if p.slot == me:
		p.own = save.own.duplicate()
		p.kit = save.kit.duplicate()
		p.finish = int(save.finish)
		for k in D.SUPPLIES:
			p.gad[k] = int(save.stock[k])
		if save.vest and scene == "job":
			p.hp = 4
			p.max_hp = 4
	p.merge({"bag": 0., "bag_w": 0., "keys": {}, "heavy": "", "heavy_v": 0., "drag": -1, "uniform": false, "mask": false, "crouch": false, "dead": false, "act": "", "reload": 0., "pump": 0., "cd": 0., "dive": 0., "dive_cd": 0.,
		"vault": [], "crime": 0., "use_t": 0., "use_key": "", "hurt": 0., "vel": Vector2.ZERO, "seen_bare": false, "vent": 0., "raise": 0., "swing": 0., "bloom": 0.}, true)
	p.look = coat_look(p.look.coat_i, p.look.mask_i)

# ---------------------------------------------------------------- scene flow
func goto_map(map: String) -> void:
	if fade_to == "":
		ev("goto", [map, int(save.paint)])

func enter(map: String) -> void:
	scene = "den" if map == "den" else "job"
	world = World.new(self, map)
	over = ""
	over_t = 0.
	job_t = 0.
	items.clear()
	weaps.clear()
	log_ev.clear()
	pings.clear()
	jam_t = 0.
	stash = 0.
	heat = 0
	police_t = -1.
	wave = 0
	alarm_by = ""
	alarm_kind = ""
	known = {}
	ways = {}
	toast_list.clear()
	if hud != null:
		hud.fresh()
	tally = {"kills": 0, "civ": 0, "down": 0, "hurt": 0, "shots": 0, "seen": false, "tape": false, "t_heat": 0., "bill": {"civ": 0, "armed": 0, "cop": 0}}
	result = {}
	stop_t = 0.
	tscale = 1.
	wheel = false
	combat.reset()
	npcs.reset()
	uses.reset()
	var sp: Array = world.marks.spawn
	for p in players:
		gear_up(p)
		var at: Array = sp[p.slot % sp.size()]
		p.pos = Vector2(at[0], at[1])
		p.net_pos = p.pos
		p.prev = p.pos
		p.face = -PI / 2. if scene == "job" else 0.
		p.aim = Vector2.from_angle(p.face)
	cam = local().pos
	for o in world.objs:
		if o.base == "getaway" and paint > 0:
			o.k = "getaway_%d" % paint
	if scene == "den":
		set_pile()
	if view != null:
		view.build()
	sfx.music("den" if scene == "den" else ("job" if map == "nite" else "job2"))

# The pile on the table grows with the bank. Cheapest possible reason to keep going.
func set_pile() -> void:
	var lv := 0
	for t in [400, 1500, 4000, 9000, 18000, 35000]:
		if save.bank >= t:
			lv += 1
	for i in world.objs.size():
		if world.objs[i].base == "stash0":
			world.objs[i].k = "stash%d" % lv
			view_call("obj_changed", [i])

func view_call(fn: String, a: Array) -> void:
	if view != null:
		view.callv(fn, a)

# ---------------------------------------------------------------- events. Host decides, everyone applies.
func ev(k: String, a: Array = []) -> void:
	if net.is_client():
		return
	if k in PERSIST:
		log_ev.append([k, a])
	net.send_ev(k, a)
	apply_ev(k, a)

func apply_ev(k: String, a: Array) -> void:
	match k:
		"goto":
			fade_to = a[0]
			paint = int(a[1])
			menu = ""
		"wall":
			world.walls[a[0]].broken = true
			world.refresh()
			view_call("wall_gone", [a[0]])
		"win":
			world.windows[a[0]].broken = true
			world.refresh()
			view_call("window_gone", [a[0]])
		"door":
			var d: Dictionary = world.doors[a[0]]
			d.locked = a[1]
			d.broken = a[2]
			d.want = a[3]
			world.refresh()
		"shutdoor":
			var d: Dictionary = world.doors[a[0]]
			d.closing = .7
			snd("door", d.rect.get_center(), .5)
		"paint":
			paint = int(a[0])
			for i in world.objs.size():
				if world.objs[i].base == "getaway":
					world.objs[i].k = "getaway_%d" % paint if paint > 0 else "getaway"
					view_call("obj_changed", [i])
		"obj":
			var o: Dictionary = world.objs[a[0]]
			o.k = a[1]
			o.hp = a[2]
			o.gone = a[3]
			o.n = a[4]
			o.st = a[5]
			world.refresh()
			view_call("obj_changed", [a[0]])
		"addobj":
			var i: int = world.add_obj(a[0], a[1], int(a[2]))
			world.objs[i].n = a[2]
			view_call("obj_added", [i])
		"carpos":
			world.objs[a[0]].pos = a[1]
			if a[2]:
				world.refresh()
			view_call("obj_changed", [a[0]])
		"power":
			world.power = a[0]
			world.solid_version += 1
			snd("power", world.size / 2., 1., true)
			view_call("power_changed", [])
		"lightoff":
			view_call("light_off", [a[0]])
		"firebell":
			world.fire = true
			for d in world.doors:
				if d.lock == "mag":
					d.locked = false
			world.refresh()
		"itemadd":
			items[int(a[0])] = {"id": int(a[0]), "k": a[1], "pos": a[2], "vel": a[3], "v": a[4], "t": 0., "x": a[5]}
		"itemdel":
			var it = items.get(int(a[0]))
			items.erase(int(a[0]))
			if it != null and a[1] == me:
				got_item(it)
		"weap":
			weaps[int(a[0])] = {"id": int(a[0]), "w": a[1], "pos": a[2], "mag": a[3], "ang": a[4]}
		"weapdel":
			weaps.erase(int(a[0]))
		"snd":
			snd(a[0], a[1], a[2])
		"sndx":
			if int(a[3]) != me:
				snd(a[0], a[1], a[2])
		"ping":
			add_ping(a)
		"bill":
			if hud != null:
				hud.pops.append({"v": 0., "txt": a[1], "pos": a[0], "age": -.25})
		"jam":
			jam_at = a[0]
			jam_t = a[1]
			snd("jamon", a[0], .9)
		"flash":
			combat.flash_fx(a[0])
		"fx":
			view_call("fx", a)
		"toast":
			toast(a[0], a[1])
		"say":
			npcs.say_local(a[0], a[1], a[2])
		"eshot":
			combat.enemy_shot(a[0], a[1], a[2])
		"cop":
			npcs.add_cop(a[0], a[1], a[2], a[3])
		"cruiser":
			npcs.add_cruiser(a[0], a[1], a[2], a[3])
		"heat":
			if a[0] > heat:
				heat = a[0]
				if heat == 2:
					snd("stinger", local().pos, .9, true)
		"alarm":
			alarm_by = a[0]
			alarm_kind = a[1]
		"hit":
			if a[0] == me:
				hurt_me(a[1], a[2])
		"way":
			found_way(a[0])
		"know":
			known[a[0]] = true
		"grant":
			if a[0] == me:
				uses.granted(local(), a[1], a[2])
		"boom":
			combat.boom_fx(a[0], a[1])
		"charge":
			combat.charges.append({"pos": a[0], "t": a[1], "beep": 0.})
		"throw":
			combat.throws.append({"k": a[0], "a": a[1], "b": a[2], "t": 0., "T": a[3]})
		"smoke":
			world.emit_smoke(a[0], a[1], a[2])
			snd("smoke", a[0], .9)
		"revive":
			var p := by_slot(a[0])
			if not p.is_empty():
				p.dead = false
				p.act = ""
				p.hp = 2
				p.hurt = 1.5
		"peer":
			if by_slot(a[0]).is_empty():
				peer_joined(a[0], a[1])
		"gone":
			peer_left(a[0])
		"over":
			finish(a[0], a[1])

func snd(k: String, pos: Vector2, vol := 1., flat := false) -> void:
	if sfx != null:
		sfx.play(k, pos, vol, flat)

func sound(k: String, pos: Vector2, vol := 1.) -> void:
	ev("snd", [k, pos, vol])

# A noise you make yourself: you hear it now, the others hear it from the host.
func loud(k: String, pos: Vector2, vol := 1.) -> void:
	snd(k, pos, vol, true)
	if net.is_client():
		net.act("snd", [k, pos, vol])
	elif net.is_coop():
		net.send_ev("sndx", [k, pos, vol, me])

func fx_all(kind: String, pos: Vector2, dir: Vector2, n: int) -> void:
	if net.is_client():
		view_call("fx", [kind, pos, dir, n, null])
	else:
		fx(kind, pos, dir, n)

# ---------------------------------------------------------------- pointing things out
func point_at(pos: Vector2) -> void:
	var best := -1
	var bd := 1.3
	for n in npcs.list:
		if n.state == "gone" or n.get("vis", 1.) < .3:
			continue
		var d: float = minf(n.pos.distance_to(pos), (n.pos - Vector2(0, .6)).distance_to(pos))
		if d < bd:
			bd = d
			best = n.id
	var label := ""
	if best < 0:
		for o in world.objs:
			if not o.gone and Rect2(o.pos.x, o.pos.y - (o.h + o.z) / PX, o.w, o.d + (o.h + o.z) / PX).has_point(pos):
				label = NAMED.get(o.base, "")
				for k in ["case_", "gold", "cash", "cooler", "painting"]:
					if label == "" and String(o.base).begins_with(k):
						label = NAMED[k]
				if label != "":
					break
	var a := [me, best, pos, label]
	if net.is_client():
		net.act("ping", a.slice(1))
	else:
		ev("ping", a)

func add_ping(a: Array) -> void:
	var slot := int(a[0])
	var id := int(a[1])
	for q in pings.duplicate():
		if (id >= 0 and q.id == id) or (id < 0 and q.id < 0 and q.slot == slot):
			pings.erase(q)
			if id >= 0 and q.slot == slot and q.t < 8. and q.T > 5.:
				return                 # pointing at them twice takes the mark off
	var secs := 25. if id >= 0 else 9.
	pings.append({"slot": slot, "id": id, "pos": a[2], "label": a[3], "t": 0., "T": secs})
	if pings.size() > 10:
		pings.pop_front()
	var p := by_slot(slot)
	if slot != me and not p.is_empty():
		var what: String = a[3]
		if id >= 0:
			var n: Dictionary = npcs.by_id(id)
			what = "" if n.is_empty() else WHO.get(n.kind, "SOMEBODY")
		toast("%s MARKED %s." % [p.name, what if what != "" else "A SPOT"], D.CREW[slot % 4])
	snd("ping", local().pos, .6, true)

func fx(kind: String, pos: Vector2, dir := Vector2.ZERO, n := 1, extra = null) -> void:
	ev("fx", [kind, pos, dir, n, extra])

func toast(t: String, col := "e8e2f4") -> void:
	for x in toast_list:
		if x.t == t:
			x.age = minf(x.age, .3)
			return
	toast_list.append({"t": t, "age": 0., "col": Color(col)})
	if toast_list.size() > 3:
		toast_list.pop_front()

func way(k: String) -> void:
	if scene == "job" and not ways.has(k) and D.JOBS[world.name].ways.has(k):
		ev("way", [k])

func found_way(k: String) -> void:
	ways[k] = true
	var nm: String = world.name
	if not save.ways.has(nm):
		save.ways[nm] = []
	if not save.ways[nm].has(k):
		save.ways[nm].append(k)
		if hud != null:
			hud.way_pop = [D.JOBS[nm].ways[k], 0., save.ways[nm].size(), D.JOBS[nm].ways.size()]
		snd("uiok", local().pos, .8, true)

func add_item(k: String, pos: Vector2, v: float, vel := Vector2.INF, x := "") -> void:
	next_id += 1
	if vel == Vector2.INF:
		vel = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.2, 3.2)
	ev("itemadd", [next_id, k, pos, vel, v, x])

func drop_weapon(w: String, pos: Vector2, mag: int) -> void:
	next_id += 1
	ev("weap", [next_id, w, pos, mag, rng.randf() * TAU])

func set_obj(i: int, k: String, st := "", gone := false) -> void:
	var o: Dictionary = world.objs[i]
	ev("obj", [i, k, o.hp, gone, o.n, st])

func set_door(i: int, locked: bool, broken := false, want := 0.) -> void:
	ev("door", [i, locked, broken, want])

func got_item(it: Dictionary) -> void:
	var p := local()
	match it.k:
		"key":
			p.keys[it.x] = true
			toast("GOT THE %s" % String(it.x).to_upper(), "f2c14e")
		"note":
			toast("SAFE CODE. EVERYBODY WRITES IT DOWN.", "f2c14e")
		"ammo":
			for w in p.ammo:
				p.ammo[w][1] = mini(p.ammo[w][1] + D.WEAPONS[w].mag, D.WEAPONS[w].spare * 2)
		"snack":
			if p.hp < p.max_hp:
				p.hp += 1
				toast("SNACK. FEELING BETTER.", "8fe08a")
		_:
			p.bag += it.v
			p.bag_w += D.ITEM[it.k][1]
			if hud != null:
				hud.gain(it.v, it.pos)
	snd("cash%d" % rng.randi_range(0, 2) if it.v > 0. else "bag", p.pos, .5, true)

# ---------------------------------------------------------------- noise and alarm
func noise(pos: Vector2, radius: float, kind := "thud", who := -1) -> void:
	if net.is_client():
		net.act("noise", [pos, radius, kind])
	elif radius > 0.:
		npcs.hear(pos, radius, kind, who)

func raise_heat(n: int) -> void:
	if n > heat and scene == "job":
		if heat == 0:
			tally.t_heat = job_t
		ev("heat", [n])

func call_police(why: String, secs := -1., kind := "call") -> void:
	if scene != "job" or net.is_client() or over != "":
		return
	if jam_t > 0. and wave == 0 and police_t < 0.:
		ev("toast", ["JAMMER BLOCKED IT: %s" % why, "8fe08a"])
		way("jam")
		return
	raise_heat(2)
	var t: float = secs if secs > 0. else float(world.data.police)
	if police_t < 0. and wave == 0:
		police_t = t
		ev("alarm", [why, kind])
		var tag: String = {"loud": "LOUD ALARM", "silent": "SILENT ALARM", "fire": "FIRE ALARM", "call": "911 CALL"}.get(kind, "ALERT")
		ev("toast", ["%s: %s - POLICE IN %dS." % [tag, why, int(t)], "ff7a7a" if kind != "silent" else "ff9ad0"])
	elif wave == 0:
		police_t = minf(police_t, t)
		if alarm_kind != "loud" and kind == "loud":
			ev("alarm", [why, kind])

# ---------------------------------------------------------------- finishing
func exit_rect() -> Rect2:
	var e: Array = world.marks.exit
	return Rect2(e[0][0], e[0][1], e[1][0] - e[0][0], e[1][1] - e[0][1])

func try_leave() -> bool:
	if over != "" or scene != "job" or net.is_client():
		return false
	var ex := exit_rect().grow(1.2)
	for p in players:
		if not p.dead and not ex.has_point(p.pos):
			ev("toast", ["WAIT FOR EVERYBODY.", "ffd88a"])
			return false
	var left := []
	for p in players:
		if not p.dead:
			stash += p.bag + p.heavy_v
			if p.heavy == "lootsafe":
				way("carry")
		elif not ex.has_point(p.pos):
			left.append(p.slot)          # dragged to the car counts as coming home
	ev("over", ["paid", tally_up(left)])
	return true

func tally_up(left: Array = []) -> Dictionary:
	var lines := [["THE TAKE", stash]]
	var mult := 1.
	var running := stash
	if stash > 0.:
		var mults := []
		if heat == 0:
			mults.append(["NOBODY NOTICED", 1.5])
		elif heat == 1:
			mults.append(["NO CALL WENT OUT", 1.25])
		if tally.down == 0 and tally.kills == 0:
			mults.append(["NOT A SCRATCH ON ANYONE", 1.2])
		if tally.shots == 0:
			mults.append(["NEVER FIRED", 1.15])
		if tally.hurt == 0 and heat == 2:
			mults.append(["COULDN'T HIT YOU", 1.15])
		if job_t <= D.JOBS[world.name].par:
			mults.append(["IN AND OUT", 1.15])
		for m in mults:
			var f: float = m[1]
			var gain := running * (f - 1.)
			running *= f
			mult *= f
			lines.append([m[0], gain, f])
	if tally.seen and not tally.tape and stash > 0.:
		lines.append(["FACE ON CAMERA. LAWYER, 15%", -stash * .15])
	var room := maxf(D.BILL_MAX * stash, 1200.)
	for k in [["civ", "BYSTANDERS KILLED"], ["armed", "GUARDS KILLED"], ["cop", "OFFICERS KILLED"]]:
		var n := int(tally.bill[k[0]])
		if n > 0:
			var c := minf(room, n * maxf(D.BILL[k[0]][0] * stash, D.BILL[k[0]][1]))
			room -= c
			if c > 0.:
				lines.append(["%s X%d" % [k[1], n], -c])
	for s in left:
		var q := by_slot(s)
		lines.append(["LEFT %s BEHIND. BAIL" % q.get("name", "A FRIEND"), -maxf(D.LEFT[0] * stash, D.LEFT[1])])
	var total := 0.
	for l in lines:
		total += l[1]
	return {"lines": lines, "total": total, "mult": mult, "left": left, "t": job_t, "map": world.name, "kills": tally.kills, "take": stash, "by": alarm_by, "kind": alarm_kind}

func finish(how: String, res: Dictionary) -> void:
	if over != "":
		return
	over = how
	over_t = 0.
	wheel = false
	menu = ""
	result = res.duplicate()
	save.runs += 1
	save.vest = false
	var p := local()
	if how == "paid":
		for k in D.SUPPLIES:
			save.stock[k] = int(p.gad[k])
		save.stock.smoke = maxi(1, int(save.stock.smoke))
		if me in result.get("left", []):
			# bail comes out of the crew's end, the half share out of yours
			result.lines.append(["YOU NEVER MADE THE CAR. HALF SHARE", -maxf(0., result.total) * .5])
			result.total -= maxf(0., result.total) * .5
		save.bank = maxf(0., save.bank + result.total)
		var b: Dictionary = save.best.get(res.map, {"cash": 0., "time": 9999.})
		result.new_cash = res.total > b.cash and res.total > 0.
		result.new_time = res.t < b.time and res.take > 0.
		b.cash = maxf(b.cash, res.total)
		if res.take > 0.:
			b.time = minf(b.time, res.t)
			save.done[res.map] = int(save.done.get(res.map, 0)) + 1
		save.best[res.map] = b
		snd("start", p.pos, .9, true)
		snd("win", p.pos, .8, true)
	else:
		save.stock = {"smoke": 1, "flash": 0, "c4": 0, "jam": 0}
		snd("lose", p.pos, .8, true)
	store()

func hurt_me(dmg: int, dir: Vector2) -> void:
	var p := local()
	if p.dead or p.hurt > 0. or p.dive > .12 or over != "" or scene == "den":
		return
	p.hp -= dmg
	p.hurt = .55
	p.vel += dir * 3.
	kick -= dir * 9.
	shake = maxf(shake, .55)
	stop(.05)
	p.use_t = 0.
	pad.rumble(.6, 1., .22)
	snd("grunt", p.pos, .9, true)
	if hud != null:
		hud.red = 1.
	if net.is_client():
		net.act("hurt", [p.hp])
	else:
		tally.hurt += 1
		fx("blood", p.pos, dir, 5)
	if p.hp <= 0:
		die_me()

func die_me() -> void:
	var p := local()
	p.dead = true
	p.act = "down"
	p.vel *= 1.6
	p.heavy = ""
	p.drag = -1
	if net.is_client():
		net.act("died", [p.bag])
		p.bag = 0.
		p.bag_w = 0.
	else:
		spill(p)
		crew_down()

func crew_down() -> void:
	if not any_alive():
		ev("over", ["dead", {"t": job_t, "map": world.name, "total": 0., "take": left_there(), "lines": [], "left": [], "by": alarm_by}])

# Everything you had your hands on: in the car, in bags, in arms and all over the floor.
func left_there() -> float:
	var v := stash
	for p in players:
		v += p.bag + p.heavy_v
	for id in items:
		v += items[id].v
	for o in world.objs:
		if o.base == "lootsafe" and not o.gone:
			v += o.n
	return v

func spill(p: Dictionary) -> void:
	var v: float = p.bag
	p.bag = 0.
	p.bag_w = 0.
	if v <= 0.:
		return
	var n := clampi(int(v / 120.), 1, 12)
	for i in n:
		add_item("cash1", p.pos, v / n)

func any_alive() -> bool:
	return players.any(func(p): return not p.dead)

func stop(t: float) -> void:
	if not net.is_coop():
		stop_t = maxf(stop_t, t)

# ---------------------------------------------------------------- frame
func _physics_process(dt: float) -> void:
	net.poll(dt)
	time += dt
	step(dt)
	pressed.clear()

func step(dt: float) -> void:
	fade_step(dt)
	for t in toast_list:
		t.age += dt
	toast_list = toast_list.filter(func(t): return t.age < 4.5)
	if over != "":
		over_t += dt
	for q in pings:
		q.t += dt
	pings = pings.filter(func(q): return q.t < q.T)
	if stop_t > 0.:
		stop_t -= dt
		return
	var want := 1.
	if not net.is_coop():
		if menu == "pause":
			if not head:
				sfx.step(dt)
			return
		if wheel:
			want = .12
		elif over == "dead":
			want = .35
	tscale = lerpf(tscale, want, minf(1., dt * 18.))
	var sdt := dt * tscale
	tick += 1
	if scene == "job" and over == "":
		job_t += sdt
	for p in players:
		p.prev = p.pos
	for n in npcs.list:
		n.prev = n.pos
	var mine := local()
	var inp := read_input(dt) if bot.is_empty() else bot
	if over == "paid" or fade_to != "":
		inp = {"mv": Vector2.ZERO, "aim": mine.pos + mine.aim}
	control(mine, inp, sdt)
	for p in players:
		if p.slot != me:
			remote_player(p, sdt)
	var bodies := []
	for p in players:
		if not p.dead and p.vent <= 0.:
			bodies.append({"pos": p.pos, "player": true, "id": -1 - p.slot})
	for n in npcs.list:
		if npcs.upright(n):
			bodies.append({"pos": n.pos, "player": false, "id": n.id})
	jam_t = maxf(0., jam_t - sdt)
	for h in world.move_doors(sdt, bodies):
		if h[0] == -9:
			snd("door", world.doors[h[1]].rect.get_center(), .5 if h[2] else .7)
		elif not net.is_client():
			npcs.door_slam(h[0], h[1])
	combat.step(sdt)
	uses.step(sdt)
	npcs.step(sdt)
	world.move_smoke(sdt)
	move_items(sdt)
	if not net.is_client() and scene == "job" and over == "" and police_t >= 0.:
		police_t -= sdt
		if police_t <= 0.:
			wave += 1
			npcs.send_wave(wave)
			police_t = maxf(13., 23. - wave * 2.)
	move_camera(dt, mine, inp)
	if not head:
		sfx.step(dt)

func fade_step(dt: float) -> void:
	if fade_to != "":
		fade = minf(1., fade + dt * 5.)
		if fade >= 1.:
			var m := fade_to
			fade_to = ""
			enter(m)
	else:
		fade = maxf(0., fade - dt * 3.2)

func move_items(dt: float) -> void:
	for id in items.keys():
		var it: Dictionary = items[id]
		it.t += dt
		if it.vel.length_squared() > .01:
			var q: Vector2 = it.pos + it.vel * dt
			if world.cell_block(q) == 0 or world.cell_block(it.pos) != 0:
				it.pos = q
			else:
				it.vel = -it.vel * .4
			it.vel *= exp(-dt * 5.)
		if it.t < .28:
			continue
		for p in players:
			if p.dead or (it.k == "snack" and p.hp >= p.max_hp):
				continue
			var d: float = it.pos.distance_to(p.pos)
			if d < 1.1 and d > .42 and world.los(it.pos, p.pos, false, true):
				it.pos = it.pos.move_toward(p.pos, dt * (9. - d * 4.))
			if d < .46 and not net.is_client():
				if it.k == "note":
					ev("know", ["code"])
				if items[id].k == "crown":
					way("crown")
				ev("itemdel", [id, p.slot])
				break

func move_camera(dt: float, p: Dictionary, inp: Dictionary) -> void:
	var m: Vector2 = (inp.aim - p.pos) if bot.is_empty() else Vector2.ZERO
	var ads: bool = inp.get("ads", false)
	var want: Vector2 = p.pos + (m * (.34 if ads else .13)).limit_length(5.5 if ads else 2.2)
	cam = cam.lerp(want, 1. - exp(-dt * 6.5))
	kick *= exp(-dt * 16.)
	shake = maxf(0., shake - dt * (1.6 + shake * 2.))

# ---------------------------------------------------------------- input
func _unhandled_input(e: InputEvent) -> void:
	if hud == null:
		return
	if e is InputEventMouseMotion:
		if e.relative.length() > 3. and time - wheel_t > .1:
			pad.on = false
		if wheel and not pad.on and view != null:
			wheel_v = (e.position - hud.wheel_mid()) / view.scale_px
		return
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		pad_event(pad.event(e))
		return
	if e is InputEventKey and e.pressed and not e.echo:
		pad.on = false
		var key: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		if key == KEY_F11 or (key == KEY_ENTER and e.alt_pressed):
			toggle_full()
			return
		if hud.key(key):
			return
		pressed[key] = true
		if over != "" and over_t > .35:
			if not net.is_client():
				if key == KEY_R:
					goto_map(world.name)
				elif key in [KEY_E, KEY_ENTER, KEY_ESCAPE]:
					goto_map("den")
			return
		if key == KEY_Q and menu == "" and over == "":
			open_wheel()
	elif e is InputEventKey and not e.pressed and (e.physical_keycode == KEY_Q or e.keycode == KEY_Q) and wheel:
		close_wheel()
	elif e is InputEventMouseButton and e.pressed:
		pad.on = false
		if hud.click(e.button_index):
			return
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			cycle(-1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cycle(1)
		else:
			pressed["m%d" % e.button_index] = true

func pad_event(k: String) -> void:
	if k == "":
		return
	if k == "-jLB" and wheel:
		close_wheel()
	if k.begins_with("-") or hud.pad_key(k):
		return
	pressed[k] = true
	if over != "" and over_t > .35:
		if not net.is_client():
			if k == "jX":
				goto_map(world.name)
			elif k in ["jA", "jB", "jMENU"]:
				goto_map("den")
		return
	if k == "jLB" and menu == "" and over == "":
		open_wheel()

func _exit_tree() -> void:
	# say goodbye, so the others are not left waiting for somebody who quit
	if net != null and net.is_coop():
		net.disconnect_all(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and wheel:
		wheel = false

func toggle_full() -> void:
	save.full = DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if save.full else DisplayServer.WINDOW_MODE_WINDOWED)
	store()

func open_wheel() -> void:
	if local().dead or local().heavy != "":
		return
	wheel = true
	wheel_v = Vector2.ZERO
	wheel_t = time
	# the pointer starts in the middle every time and goes back where it was afterwards
	if hud != null and not pad.on and bot.is_empty():
		mouse_was = get_window().get_mouse_position()
		get_window().warp_mouse(hud.wheel_mid())
	snd("wheel", Vector2.ZERO, .6, true)

func wheel_pick() -> int:
	if wheel_v.length() < 26.:
		return -1
	return posmod(roundi((wheel_v.angle() + PI / 2.) / (TAU / D.WHEEL.size())), D.WHEEL.size())

func close_wheel() -> void:
	wheel = false
	if hud != null and not pad.on and bot.is_empty():
		get_window().warp_mouse(mouse_was)
	var p := local()
	var k := wheel_pick()
	if k >= 0:
		combat.equip(p, D.WHEEL[k])
	elif time - wheel_t < .2:
		combat.equip(p, p.last_w if p.last_w != p.w else "hands")
	else:
		combat.equip(p, "hands")

func cycle(d: int) -> void:
	var p := local()
	if menu != "" or p.dead:
		return
	var have := ["hands"] + D.WHEEL.filter(func(w): return combat.has(p, w))
	combat.equip(p, have[posmod(maxi(0, have.find(p.w)) + d, have.size())])

func read_input(dt: float) -> Dictionary:
	if pad.on:
		pad.sample()
		mouse = local().pos + pad.aim * pad.dist
	var i := {"mv": Vector2.ZERO, "aim": mouse}
	if menu != "" or over != "" or hud == null or not get_window().has_focus():
		return i
	if pad.on:
		pad.read(i, local(), dt)
		if wheel and (pad.rs.length() > .3 or pad.ls.length() > .3):
			wheel_v = (pad.rs if pad.rs.length() > .3 else pad.ls).normalized() * 60.
		return i
	i.mv = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	i.sprint = Input.is_physical_key_pressed(KEY_SHIFT)
	i.crouch_p = pressed.has(KEY_C) or pressed.has(KEY_CTRL)
	i.dive = pressed.has(KEY_SPACE)
	if not wheel:
		i.fire = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		i.fire_p = pressed.has("m1")
		i.ads = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	i.use = Input.is_physical_key_pressed(KEY_E)
	i.use_p = pressed.has(KEY_E)
	i.alt = Input.is_physical_key_pressed(KEY_F)
	i.alt_p = pressed.has(KEY_F)
	i.reload = pressed.has(KEY_R)
	i.throw = pressed.has(KEY_G)
	i.drop = pressed.has(KEY_X)
	i.mask = pressed.has(KEY_V)
	i.ping = pressed.has(KEY_T) or pressed.has("m%d" % MOUSE_BUTTON_MIDDLE)
	i.hold = i.use or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	i.press = i.use_p or pressed.has("m1")
	i.cancel = i.dive
	i.dir = hud.dial_dir()
	var p := local()
	var have := D.WHEEL.filter(func(w): return combat.has(p, w))
	for k in mini(9, have.size()):
		if pressed.has(KEY_1 + k):
			combat.equip(p, have[k])
	return i

# ---------------------------------------------------------------- the player you control
func control(p: Dictionary, inp: Dictionary, dt: float) -> void:
	for k in ["cd", "raise", "swing", "dive_cd", "hurt", "crime"]:
		p[k] = maxf(0., p[k] - dt)
	p.recoil *= exp(-dt * 14.)
	if p.dead:
		p.vel *= exp(-dt * 6.)
		p.pos = world.slide(p.pos, p.vel * dt)
		p.speed_now = 0.
		return
	if p.vent > 0.:
		p.vent -= dt
		p.speed_now = 0.
		return
	var to: Vector2 = inp.aim - p.pos + Vector2(0, .35)
	if to.length() > .12:
		p.aim = to.normalized()
	p.ads = inp.get("ads", false) and p.heavy == ""
	if not p.vault.is_empty():
		p.vault[2] += dt / .34
		var u: float = minf(1., p.vault[2])
		p.pos = p.vault[0].lerp(p.vault[1], u)
		if u >= 1.:
			p.vault = []
			p.pos = world.push_out(p.pos)
			p.vel = Vector2.ZERO
			noise(p.pos, 4.)
			snd("thud", p.pos, .4)
		return
	if inp.get("crouch_p", false) and uses.game == null:
		p.crouch = not p.crouch
	if inp.get("ping", false):
		point_at(inp.aim)
	var mv: Vector2 = inp.mv.limit_length(1.) if uses.game == null else Vector2.ZERO
	var sprint: bool = inp.get("sprint", false) and mv != Vector2.ZERO and p.heavy == "" and p.drag < 0 and not p.ads
	if sprint:
		p.crouch = false
	if inp.get("dive", false) and uses.game == null and p.dive <= 0. and p.dive_cd <= 0. and p.heavy == "" and over == "":
		start_dive(p, mv if mv != Vector2.ZERO else p.aim)
	if p.dive > 0.:
		p.dive -= dt
		p.vel = p.dive_v * (.55 + .45 * clampf(p.dive / .3, 0., 1.))
		if p.dive <= 0.:
			p.dive_cd = .22
			p.crouch = false
	else:
		var sp := CROUCH if p.crouch else (SPRINT if sprint else WALK)
		if p.heavy != "":
			sp = CARRY if p.heavy == "lootsafe" else 2.5
		if p.drag >= 0:
			sp = 1.8 if p.drag < Uses.HAUL else 2.4
		if p.ads:
			sp = minf(sp, 2.2)
		if p.use_t > 0.:
			sp *= .25
		sp *= 1. - minf(.28, p.bag_w * .006) * (.5 if "bag" in p.kit else 1.)
		var want := mv * sp
		p.vel = p.vel.lerp(want, 1. - exp(-dt * (22. if want.length() >= p.vel.length() - .1 else 18.)))
	var before: Vector2 = p.pos
	if p.dive > 0.:
		combat.break_windows(p.pos, p.vel * dt * 2.5 + p.vel.normalized() * .4, true)
	p.pos = world.slide(p.pos, p.vel * dt).clamp(Vector2(.4, .4), world.size - Vector2(.4, .7))
	var moved: float = p.pos.distance_to(before)
	p.speed_now = moved / maxf(dt, .0001)
	p.phase += moved * 2.9
	p.step -= moved
	if p.step <= 0. and moved > .001 and p.dive <= 0.:
		p.step = .95 if sprint else .75
		if not p.crouch:
			snd(("step%d" % rng.randi_range(0, 3)) if world.indoors(p.pos) else ("wetstep%d" % rng.randi_range(0, 1)), p.pos, .5 if sprint else .28, true)
			noise(p.pos, (5.2 if sprint else 1.6) * (.4 if "shoes" in p.kit else 1.), "step", p.slot)
	var ang: float = p.aim.angle()
	if sprint and p.raise <= 0. and p.swing <= 0.:
		ang = p.vel.angle()
	p.face = lerp_angle(p.face, ang, 1. - exp(-dt * 26.))
	if over == "":
		if inp.get("mask", false):
			toggle_mask(p)
		combat.drive(p, inp, dt)
		uses.drive(p, inp, dt)
	set_act(p)

func toggle_mask(p: Dictionary) -> void:
	p.mask = not p.mask
	snd("bag", p.pos, .6, true)
	toast("MASK ON." if p.mask else "MASK OFF.", "ffd88a")

func start_dive(p: Dictionary, dir: Vector2) -> void:
	dir = dir.normalized()
	snd("dive", p.pos, .7, true)
	p.use_t = 0.
	p.drag = -1
	# Over a counter or a car bonnet if there is something waist high in the way.
	var blocked := false
	var d := .2
	while d < 2.9:
		var q: Vector2 = p.pos + dir * d
		var b: int = world.cell_block(q)
		if b == 1 or glass_at(q):
			break
		if b == 2:
			if not blocked and d > 1.1:
				break
			blocked = true
		elif blocked and world.free_spot(q):
			p.vault = [p.pos, q, 0.]
			p.dive_cd = .5
			return
		d += .1
	p.dive = .36
	p.dive_v = dir * 8.2
	p.reload = 0.

func glass_at(q: Vector2) -> bool:
	return world.windows.any(func(w): return not w.broken and w.rect.has_point(q))

func set_act(p: Dictionary) -> void:
	p.loot = p.bag > 0.
	if p.heavy != "":
		p.act = "carry"
	elif p.swing > 0.:
		p.act = "swing"
	elif p.use_t > 0. or p.drag >= 0:
		p.act = "reach"
	elif p.w != "hands" and not D.WEAPONS[p.w].get("melee", false) and (p.raise > 0. or p.ads):
		p.act = "aim"
	elif p.speed_now > .15:
		p.act = "walk"
	else:
		p.act = ""

func remote_player(p: Dictionary, dt: float) -> void:
	for k in ["raise", "swing", "hurt", "pump", "reload"]:
		p[k] = maxf(0., p[k] - dt)
	p.recoil *= exp(-dt * 14.)
	var before: Vector2 = p.pos
	var gap: float = p.pos.distance_to(p.net_pos)
	p.pos = p.net_pos if gap > 3. else p.pos.lerp(p.net_pos, 1. - exp(-dt * 16.))
	p.speed_now = lerpf(p.speed_now, p.pos.distance_to(before) / maxf(dt, .0001), .4)
	p.phase += p.pos.distance_to(before) * 2.9
	p.face = lerp_angle(p.face, p.net_face, 1. - exp(-dt * 20.))
	p.aim = Vector2.from_angle(p.net_face)
	p.loot = p.bag > 0.

# ---------------------------------------------------------------- co-op state
func pack_player(p: Dictionary) -> Array:
	var f := int(p.mask) | int(p.crouch) << 1 | int(p.dead) << 2 | int(p.uniform) << 3 | int(p.ads) << 4
	return [p.slot, p.pos if p.slot == me else p.net_pos, p.aim.angle(), p.act, p.w, f, p.hp, p.bag, p.heavy, p.drag, p.look.coat_i, p.look.mask_i, p.crime, clampf(p.use_t / maxf(.01, p.use_need), 0., 1.), p.keys.keys(), p.bag_w, p.heavy_v, p.use_txt if p.use_t > 0. else "", p.finish]

func put_state(a: Array) -> void:
	var p := by_slot(int(a[0]))
	if p.is_empty() or p.slot == me:
		return
	p.net_pos = a[1]
	p.net_face = a[2]
	p.act = a[3]
	p.w = a[4]
	p.mask = a[5] & 1 != 0
	p.crouch = a[5] & 2 != 0
	p.dead = a[5] & 4 != 0
	p.ads = a[5] & 16 != 0
	p.hp = a[6]
	p.bag = a[7]
	p.heavy = a[8]
	p.drag = a[9]
	var uni: bool = a[5] & 8 != 0
	if p.look.coat_i != a[10] or p.look.mask_i != a[11] or uni != p.uniform:
		p.look = coat_look(a[10], a[11])
		p.uniform = uni
		if uni:
			uses.dress(p)
	p.crime = a[12]
	p.use_t = a[13]
	p.use_need = 1.
	p.use_txt = a[17]
	p.finish = clampi(int(a[18]), 0, D.FINISH.size() - 1)
	p.keys = {}
	for k in a[14]:
		p.keys[k] = true
	p.bag_w = a[15]
	p.heavy_v = a[16]

func world_state() -> Dictionary:
	var ds := []
	for i in world.doors.size():
		var d: Dictionary = world.doors[i]
		if absf(d.ang) > .02 or absf(d.av) > .02 or d.get("sent", 0.) != 0.:
			d.sent = d.ang
			ds.append([i, snappedf(d.ang, .01), snappedf(d.av, .1)])
	return {"t": "state", "p": players.map(pack_player), "n": npcs.pack(), "d": ds, "s": [stash, police_t, heat, wave, job_t], "m": world.name}

func take_world_state(s: Dictionary) -> void:
	if s.m != world.name:
		return
	for a in s.p:
		put_state(a)
	npcs.unpack(s.n)
	for a in s.d:
		var d: Dictionary = world.doors[a[0]]
		if absf(d.ang - a[1]) > .12:
			d.ang = lerpf(d.ang, a[1], .5)
			d.av = a[2]
	stash = s.s[0]
	police_t = s.s[1]
	heat = maxi(heat, s.s[2])
	wave = s.s[3]
	job_t = s.s[4]

func welcome() -> Dictionary:
	return {"map": world.name, "paint": int(save.paint), "log": log_ev, "players": players.map(func(p): return [p.slot, p.name, p.look.coat_i, p.look.mask_i, p.pos]), "cops": npcs.cop_log}

func take_welcome(slot: int, w: Dictionary) -> void:
	var old: Dictionary = local().look
	me = slot
	players = []
	for a in w.players:
		var p := new_player(int(a[0]), a[1])
		p.look = coat_look(int(a[2]), int(a[3])) if p.slot != me else old
		players.append(p)
	menu = ""
	paint = int(w.paint)
	enter(w.map)
	for a in w.players:
		by_slot(int(a[0])).pos = a[4]
		by_slot(int(a[0])).net_pos = a[4]
	for e in w.log:
		apply_ev(e[0], e[1])
	for c in w.cops:
		npcs.add_cop(c[0], c[1], c[2], c[3])
	cam = local().pos

func peer_joined(slot: int, nm: String) -> void:
	var p := new_player(slot, nm)
	gear_up(p)
	var sp: Array = world.marks.spawn
	p.pos = Vector2(sp[slot % sp.size()][0], sp[slot % sp.size()][1])
	p.net_pos = p.pos
	p.prev = p.pos
	players.append(p)
	toast(nm + " IS IN.", "8fe0ff")

func peer_left(slot: int) -> void:
	for p in players:
		if p.slot == slot:
			toast(p.name + " LEFT.", "ffb08a")
	players = players.filter(func(p): return p.slot != slot)
	net.send_ev("gone", [slot])
	if scene == "job" and over == "" and not net.is_client():
		crew_down()

func go_solo() -> void:
	var p := local()
	me = 0
	p.slot = 0
	players = [p]
	paint = int(save.paint)
	fade_to = ""
	enter("den")

func peer_act(slot: int, k: String, a: Array) -> void:
	var p := by_slot(slot)
	if p.is_empty():
		return
	match k:
		"noise":
			noise(a[0], clampf(a[1], 0., 40.), a[2], slot)
		"fire":
			combat.remote_fire(p, a)
		"swing":
			combat.remote_swing(p, a)
		"throw":
			combat.host_throw(p, a[0], a[1], a[2])
		"use":
			uses.host_use(p, a[0], a[1], a[2])
		"win":
			combat.window_hit(int(a[0]), 9., a[1], true)
		"hurt":
			p.hp = a[0]
			tally.hurt += 1
		"died":
			p.dead = true
			p.act = "down"
			p.bag = a[0]
			spill(p)
			crew_down()
		"snd":
			ev("sndx", [a[0], a[1], clampf(a[2], 0., 1.), slot])
		"ping":
			ev("ping", [slot, a[0], a[1], a[2]])
		"dropw":
			drop_weapon(a[0], a[1], a[2])
		"stow":
			stash += a[0]

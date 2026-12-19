extends RefCounted
# Everything E and F can do. options() is pure, so a guest can show the prompt and fill the bar
# locally; host_use() is the only place the world changes.
const D = preload("res://defs.gd")
const REACH := 1.2

var g
var target := {}         # what the local player would use: {type, i, pos, opts}
var trucks: Array = []
var timers: Array = []   # [seconds left, object index, what happens]
var ring := {}           # a phone ringing: {pos, t}
var bell_t := 0.

func _init(game) -> void:
	g = game

func reset() -> void:
	target = {}
	trucks.clear()
	timers.clear()
	ring = {}
	bell_t = 0.

# ---------------------------------------------------------------- what is in reach
func find(p: Dictionary) -> Dictionary:
	var w = g.world
	var best := {}
	var bs := INF
	var tries := []
	for q in g.players:
		if q.dead and q.slot != p.slot and q.pos.distance_to(p.pos) < 1.3:
			return {"type": "crew", "i": q.slot, "pos": q.pos + Vector2(0, -.9), "opts": [["revive", "PATCH UP " + q.name, 2., false]]}
	for n in g.npcs.list:
		if n.state in ["hands", "tied", "out", "dead"] and n.pos.distance_to(p.pos) < 1.35:
			tries.append(["npc", n.id, n.pos, n.pos.distance_to(p.pos) + (0. if n.state == "hands" else .45)])
	for id in g.weaps:
		var d: float = g.weaps[id].pos.distance_to(p.pos)
		if d < 1.0:
			tries.append(["weap", id, g.weaps[id].pos, d + .1])
	for i in w.doors.size():
		var d: Dictionary = w.doors[i]
		if d.locked and not d.broken:
			var q: Vector2 = p.pos.clamp(d.rect.position, d.rect.end)
			if q.distance_to(p.pos) < 1.0:
				tries.append(["door", i, d.rect.get_center(), q.distance_to(p.pos) + .05])
	for i in w.objs.size():
		var o: Dictionary = w.objs[i]
		if o.gone or absf(o.pos.x - p.pos.x) > 8. or absf(o.pos.y - p.pos.y) > 4.:
			continue
		var q: Vector2 = p.pos.clamp(o.pos, o.pos + Vector2(o.w, o.d))
		var d: float = q.distance_to(p.pos)
		if d < REACH + (.35 if o.z > 0. else 0.) - (.2 if not o.solid and not o.wall else 0.):
			tries.append(["obj", i, w.ocentre(o), d + (-.25 if o.z > 0. else 0.)])
	for t in tries:
		var s: float = t[3] + minf(t[2].distance_to(g.mouse), 2.5) * .32 if p.slot == g.me and g.bot.is_empty() else t[3]
		var off: Vector2 = t[2] - p.pos
		if off.length() > .3:
			s += (1. - p.aim.dot(off.normalized())) * .22
		if s >= bs:
			continue
		var opts := options(p, t[0], t[1])
		if opts.is_empty():
			continue
		bs = s
		best = {"type": t[0], "i": t[1], "pos": t[2], "opts": opts}
	return best

func options(p: Dictionary, type: String, i: int) -> Array:
	match type:
		"npc":
			var n: Dictionary = g.npcs.by_id(i)
			return npc_options(p, n) if not n.is_empty() else []
		"weap":
			var w: String = g.weaps[i].w
			return [["take", "TAKE THE " + D.WEAPONS[w].name, .0, false]]
		"door":
			return door_options(p, g.world.doors[i])
		"obj":
			return den_options(p, g.world.objs[i]) if g.scene == "den" else obj_options(p, g.world.objs[i])
	return []

func demand(n: Dictionary) -> Array:
	# what a frightened member of staff can still do for you
	if n.kind in ["clerk", "broker"]:
		for i in g.world.objs.size():
			var o: Dictionary = g.world.objs[i]
			if o.base == "till" and o.st == "" and o.pos.distance_to(n.pos) < 9.:
				return ["till", "OPEN THE REGISTER", .7, true]
	if n.kind in ["clerk", "broker"] and not g.known.has("code"):
		return ["code", "WHAT'S THE CODE?", .9, true]
	if n.keys != "":
		return ["keys", "KEYS. NOW.", .5, true]
	return []

func npc_options(p: Dictionary, n: Dictionary) -> Array:
	if p.heavy != "":
		return []
	if n.state == "hands":
		var out := [["tie", "TIE UP", .9, true]]
		var d := demand(n)
		if not d.is_empty():
			out.append(d)
		return out
	return [["drag", "LET GO" if p.drag == n.id else "DRAG", .0, true]]

func door_options(p: Dictionary, d: Dictionary) -> Array:
	var bar: bool = p.w == "crowbar"
	if d.lock == "never":
		return []
	if d.lock == "vault":
		if g.known.has("code"):
			return [["code", "PUNCH IN THE CODE", 1.4, true]]
		return [["crack", "CRACK THE VAULT", 20., true]]
	if d.lock == "roller":
		return [["", "ROLLER DOOR. THE SWITCH IS INSIDE.", 0., false]]
	if d.lock == "mag":
		var out := [["buzz", "RING THE BUZZER", .5, false]]
		if bar:
			out.append(["prise", "PRY IT", 2.2, true])
		return out
	if p.keys.has(d.key):
		return [["key", "UNLOCK", .25, false]]
	if d.latch == "in" and g.world.inside_of(d, p.pos):
		return [["latch", "PUSH THE BAR", .15, false]]
	return [["prise", "PRY IT OPEN", 1.1, true] if bar else ["pick", "PICK THE LOCK", 3.0, true], ["kick", "KICK IT", .0, true]]

func obj_options(p: Dictionary, o: Dictionary) -> Array:
	var b: String = o.base
	var bar: bool = p.w == "crowbar"
	if p.heavy != "":
		return [["load", "LOAD IT", .4, false]] if b == "getaway" else []
	if o.st == "x" and not (b.begins_with("cooler") or b == "getaway"):
		return []
	match b:
		"getaway":
			var out := [["leave", "LEAVE", .7, false]]
			if p.bag > 0.:
				out.append(["stow", "STOW THE BAG, GO BACK", .4, false])
			return out
		"till": return [["till", "EMPTY THE REGISTER", .7 if bar else 1.6, true]] if o.st == "" else []
		"cigs": return [["spill", "GRAB THE SMOKES", 1.1, true]]
		"oddshelf": return [["spill", "RUMMAGE", 1.5, true]]
		"gembench": return [["spill", "POCKET THE STONES", 1.0, true]] if o.st == "" else []
		"icechest", "hotdogs", "slush": return [["snack", "HELP YOURSELF", .4, false]] if o.n < 2 else []
		"safe":
			if o.st != "":
				return []
			return [["code", "USE THE CODE", 1.1, true] if g.known.has("code") else ["crack", "CRACK IT BY EAR", 11., true], ["lift", "CARRY THE WHOLE THING", 1.4, true]]
		"atm": return [["prise", "PRY IT OPEN", 4.5, true]] if bar else [["", "SHOOT IT, BLOW IT OR FIND A CROWBAR", 0., false]]
		"microwave": return [["micro", "PUT A FORK IN IT", .5, false]] if o.st == "" else []
		"propane": return [["bottle", "TAKE A BOTTLE", .6, true]]
		"bottle", "lootsafe": return [["lift", "PICK IT UP", .3, true]]
		"extinguisher": return [["spray", "LET IT OFF", .3, true]]
		"alarm_box": return [["fire", "PULL THE FIRE ALARM", .4, false]] if not g.world.fire else []
		"breaker": return [["cut", "CUT THE POWER", 1.0, true]]
		"payphone": return [["ring", "CALL THE STORE" if g.world.name == "nite" else "CALL THE MANAGER", .7, false]] if ring.is_empty() else []
		"cctv", "security": return [["tape", "WIPE THE TAPE", 1.8, true]] if not g.tally.tape else []
		"lockers": return [["uniform", "PUT ON A UNIFORM", 1.1, false]] if not p.uniform else []
		"vent": return [["vent", "CRAWL THROUGH", .8, true]]
		"crown": return [["cut", "CUT THE GLASS", 4.5, true]]
		"guitars": return [["guitar", "TAKE ONE DOWN", .3, true]] if not ("guitar" in p.own) else []
		"drumkit": return [["drums", "HIT SOMETHING", .0, false]]
		"deposit": return [["drill", "DRILL THE BOXES", 2.4 if bar else 4.0, true]] if o.st == "" else []
		"exec_desk": return [["note", "SEARCH THE DESK", 1.3, true]] if o.st == "" else []
		"desk": return [["deskkeys", "SEARCH THE DESK", 1.2, true]] if o.st == "" else []
		"roller_switch": return [["roller", "OPEN THE LOADING DOOR", .3, true]] if o.st == "" else []
	if b.begins_with("case_"):
		return [["cut", "UNLOCK THE CASE", .7, true] if p.keys.has("pawn keys") else ["cut", "CUT THE GLASS", 2.8, true]]
	if b.begins_with("painting"):
		return [["art", "TAKE IT OFF THE WALL", .9, true]]
	if b.begins_with("amp"):
		return [["amp", "TURN IT UP", .4, false]] if o.st == "" else []
	if b.begins_with("cooler"):
		return [["snack", "TAKE A DRINK", .4, false]] if o.n < 2 else []
	if (b.begins_with("gold") or b.begins_with("cash")) and o.n > 0:
		return [["bar", "GRAB A BAR" if b.begins_with("gold") else "GRAB A BRICK OF CASH", .38, true]]
	if o.src.get("ram", false) and o.st == "":
		return [["ram", "HOT-WIRE IT", 1.5, true]]
	return []

func den_options(_p: Dictionary, o: Dictionary) -> Array:
	var b: String = o.base
	match b:
		"planning", "getaway": return [["board", "PICK A JOB", .0, false]]
		"gunrack", "workbench": return [["rack", "GUNS AND GEAR", .0, false]]
		"ammobox": return [["rack", "GUNS AND GEAR", .0, false]]
		"wardrobe": return [["coat", "CHANGE COAT", .0, false]]
		"maskshelf": return [["masks", "PICK A MASK", .0, false]]
		"records": return [["records", "THE RECORD SO FAR", .0, false]]
		"radio": return [["radio", "CALL THE CREW", .0, false]]
		"jukebox": return [["juke", "MUSIC " + ("OFF" if g.sfx.music_on else "ON"), .0, false]]
		"stash0": return [["count", "COUNT IT", .0, false]]
		"tv", "tv_off": return [["tv", "TV", .0, false]]
		"bed": return [["bed", "CALL IT A NIGHT", .0, false]]
		"fridge": return [["fridge", "SOMETHING COLD", .0, false]]
		"planks": return [["later", "BOARDED UP", .0, false]]
	return []

# ---------------------------------------------------------------- holding the key
func drive(p: Dictionary, inp: Dictionary, dt: float) -> void:
	if not p.vault.is_empty() or p.dive > 0. or g.menu != "":
		target = {}
		p.use_t = 0.
		return
	if p.drag >= 0 and (inp.get("use_p", false) or inp.get("drop", false)):
		p.drag = -1
		return
	if p.heavy != "" and inp.get("drop", false):
		var k: String = p.heavy
		p.heavy = ""
		g.combat.send_throw(p, "h:%s:%d" % [k, int(p.heavy_v)], p.pos + p.aim, .7)
		return
	target = find(p)
	if target.is_empty():
		p.use_t = 0.
		p.use_key = ""
		return
	var which := -1
	if inp.get("use", false):
		which = 0
	elif inp.get("alt", false) and target.opts.size() > 1:
		which = 1
	if which < 0:
		p.use_t = 0.
		p.use_key = ""
		return
	var op: Array = target.opts[which]
	var key := "%s%d%s" % [target.type, target.i, op[0]]
	var fresh: bool = inp.get("use_p" if which == 0 else "alt_p", false)
	if op[0] == "":
		if fresh:
			g.snd("uino", p.pos, .6, true)
		return
	if p.use_key != key:
		# a new press, or the next bar from the same pile
		if not fresh and not (p.get("chain", "") == key):
			p.use_t = 0.
			return
		p.use_key = key
		p.use_t = 0.
		p.use_tick = 0.
	if p.get("done_key", "") == key and not fresh:
		return
	p.done_key = ""
	p.use_t += dt
	p.use_need = op[2]
	p.use_txt = op[1]
	p.use_tick = p.get("use_tick", 0.) - dt
	if op[3] and g.scene == "job":
		p.crime = maxf(p.crime, .35)
	if p.use_tick <= 0. and op[2] > .6:
		p.use_tick = .42
		var loud := 4.5 if op[0] in ["drill", "prise"] else 2.2
		g.snd("drill" if op[0] == "drill" else ("thud" if op[0] == "prise" else "pick"), p.pos, .5, true)
		g.noise(p.pos, loud, "thud", p.slot)
	if p.use_t >= op[2]:
		p.use_t = 0.
		p.use_key = ""
		p.done_key = "" if op[0] in ["bar", "kick", "drums"] else key
		p.chain = key if op[0] == "bar" else ""
		if op[0] == "kick" or op[0] == "drums":
			p.done_key = key
		do_use(p, target.type, target.i, op[0])

func do_use(p: Dictionary, type: String, i: int, id: String) -> void:
	if g.scene == "den" and type == "obj":
		den_use(p, i, id)
		return
	if id == "vent":
		g.snd("crash", p.pos, .25, true)
	if g.net.is_client():
		if id == "drag":
			p.drag = i if p.drag != i else -1
			return
		if id == "stow":
			g.net.act("stow", [p.bag])
			emptied(p)
			return
		g.net.act("use", [type, i, id])
	else:
		host_use(p, type, i, id)

func emptied(p: Dictionary) -> void:
	p.bag = 0.
	p.bag_w = 0.
	g.snd("bag", p.pos, .9, true)

# ---------------------------------------------------------------- host side
func host_use(p: Dictionary, type: String, i: int, id: String) -> void:
	var pos: Vector2 = p.pos if p.slot == g.me else p.net_pos
	match type:
		"crew":
			g.ev("revive", [i])
		"weap":
			if g.weaps.has(i):
				var w: Dictionary = g.weaps[i]
				g.ev("weapdel", [i])
				g.ev("grant", [p.slot, "weapon", [w.w, w.mag]])
		"npc":
			var n: Dictionary = g.npcs.by_id(i)
			if not n.is_empty():
				use_npc(p, n, id)
		"door":
			use_door(p, i, id, pos)
		"obj":
			use_obj(p, i, id, pos)

func granted(p: Dictionary, what: String, v) -> void:
	match what:
		"weapon":
			if not (v[0] in p.own):
				p.own.append(v[0])
			if p.ammo.has(v[0]):
				p.ammo[v[0]] = [int(v[1]), int(D.WEAPONS[v[0]].mag)]
			if v[0] == "guitar":
				p.gunuses = 3
			p.heavy = ""
			g.combat.equip(p, v[0])
		"heavy":
			p.heavy = v[0]
			p.heavy_v = float(v[1])
			if p.w != "hands":
				p.last_w = p.w
			p.w = "hands"
			g.snd("thud", p.pos, .6, true)
			g.toast("CLICK TO THROW. X TO PUT DOWN.")
		"uniform":
			dress(p)
			g.toast("YOU WORK HERE NOW. KEEP THE MASK OFF AND YOUR HANDS EMPTY.", "8fe08a")
		"bag":
			p.bag += v[0]
			p.bag_w += v[1]
			if g.hud != null:
				g.hud.gain(v[0], p.pos)
			g.snd("cash1", p.pos, .6, true)
		"key":
			p.keys[v] = true
			g.snd("unlock", p.pos, .6, true)
			g.toast("GOT THE %s." % String(v).to_upper(), "f2c14e")
		"move":
			p.pos = v
			p.prev = v
			p.net_pos = v
			p.vent = .35
			p.vel = Vector2.ZERO
			p.crouch = true
		"stowed":
			emptied(p)
		"unloaded":
			p.heavy = ""
			p.heavy_v = 0.
			g.snd("slam", p.pos, .7, true)
		"drag":
			p.drag = v if p.drag != v else -1

func dress(p: Dictionary) -> void:
	p.uniform = true
	var c := "5fc8a8" if g.world.name == "nite" else "7c2c40"
	var old: Dictionary = p.look
	p.look = g.People.look(c, "2a1c18", "c98d68", {"cap": Color(c).darkened(.25), "maskc": old.maskc, "full": old.full, "coat_i": old.coat_i, "mask_i": old.mask_i})

func use_npc(p: Dictionary, n: Dictionary, id: String) -> void:
	match id:
		"tie":
			if n.state == "hands":
				g.npcs.set_state(n, "tied")
				g.sound("bag", n.pos, .9)
				g.npcs.drop_keys(n)
		"drag":
			g.ev("grant", [p.slot, "drag", n.id])
		"till":
			for i in g.world.objs.size():
				var o: Dictionary = g.world.objs[i]
				if o.base == "till" and o.st == "":
					g.npcs.order(n, "till", g.world.ocentre(o), i)
					g.ev("say", [n.id, "OKAY. OKAY!", "ffffff"])
					return
		"code":
			g.ev("know", ["code"])
			g.ev("say", [n.id, "FOUR, ONE, EIGHT, SEVEN!", "f2c14e"])
			g.ev("toast", ["NOW YOU HAVE THE SAFE CODE.", "f2c14e"])
			g.way("code")
		"keys":
			g.ev("grant", [p.slot, "key", n.keys])
			n.keys = ""
			g.way("keys")

func use_door(p: Dictionary, i: int, id: String, pos: Vector2) -> void:
	var d: Dictionary = g.world.doors[i]
	var c: Vector2 = d.rect.get_center()
	match id:
		"key", "latch", "pick":
			g.set_door(i, false)
			g.sound("unlock", c, .8)
			if id == "key":
				g.way("keys")
		"prise":
			g.set_door(i, false)
			g.sound("crunch", c, .7)
			g.noise(c, 8., "thud", p.slot)
			g.fx("wood" if d.mat == "wood" else "spark", c, Vector2.ZERO, 6)
		"kick":
			d.kick += 1
			g.sound("slam", c, .9)
			g.noise(c, 13., "thud", p.slot)
			g.fx("wood" if d.mat == "wood" else "spark", c, pos.direction_to(c), 6)
			if p.slot == g.me:
				g.kick += p.aim * 6.
				g.shake = maxf(g.shake, .25)
			if d.kick >= (2 if d.mat == "wood" else 5):
				g.set_door(i, false)
				d.av = (1. if Vector2.from_angle(d.base).cross(pos.direction_to(c)) > 0. else -1.) * 11.
				d.by = -1 - p.slot
		"buzz":
			g.sound("buzz", c, .7)
			var who: Dictionary = g.npcs.gatekeeper()
			if who.is_empty() or g.heat > 0:
				g.ev("toast", ["NOBODY IS COMING TO BUZZ YOU IN.", "ffb08a"])
			elif p.mask or g.combat.armed(p) or p.heavy != "":
				g.ev("say", [who.id, "NOT LIKE THAT, PAL.", "ffb08a"])
			else:
				for k in g.world.doors.size():
					if g.world.doors[k].lock == "mag":
						g.set_door(k, false)
				timers.append([7., -1, "relock"])
				g.ev("say", [who.id, "COME ON IN.", "ffffff"])
				g.way("buzz")
		"code", "crack":
			g.set_door(i, false, false, 1.)
			g.sound("slam", c, 1.)
			g.sound("unlock", c, 1.)
			g.way("vault_code" if id == "code" else "vault_drill")

func open_safe(i: int) -> void:
	var o: Dictionary = g.world.objs[i]
	g.combat.spill(i, Vector2(0, 1.5))
	o.n = 0
	g.set_obj(i, "safe_open", "open")
	g.sound("slam", g.world.ocentre(o), .7)

func open_deposit(i: int) -> void:
	g.combat.spill(i, Vector2(0, 1.5))
	g.set_obj(i, "deposit_x", "open")
	g.sound("crunch", g.world.ocentre(g.world.objs[i]), .8)

func worth(o: Dictionary) -> int:
	var v := 0.
	for e in g.combat.contents(o):
		v += e[1] * e[2]
	return int(v)

func use_obj(p: Dictionary, i: int, id: String, pos: Vector2) -> void:
	var w = g.world
	var o: Dictionary = w.objs[i]
	if o.gone:
		return
	var c: Vector2 = w.ocentre(o)
	match id:
		"leave":
			g.try_leave()
		"stow":
			g.stash += p.bag
			g.ev("grant", [p.slot, "stowed", 0])
		"load":
			if p.heavy_v > 0.:
				g.stash += p.heavy_v
				if p.heavy == "lootsafe":
					g.way("carry")
			g.ev("grant", [p.slot, "unloaded", 0])
		"till":
			g.combat.spill(i, Vector2(0, 1))
			g.set_obj(i, "till_open", "open")
			g.sound("till", c, 1.)
			g.way("till_smash")
		"spill":
			g.combat.spill(i, Vector2(0, 1))
			g.set_obj(i, "oddshelf_x" if o.base == "oddshelf" else o.k, "x")
			g.sound("thud", c, .6)
		"snack":
			o.n += 1
			g.set_obj(i, o.k, o.st)
			g.add_item("snack", c + Vector2(0, o.d * .5 + .25), 0., Vector2(0, .6))
			g.sound("thud", c, .4)
		"code", "crack":
			open_safe(i)
			if id == "crack":
				g.way("crack")
		"lift":
			var k := "lootsafe" if o.base in ["safe", "lootsafe"] else "bottle"
			var v: int = worth(o) if o.base == "safe" else int(o.n)
			g.ev("obj", [i, o.k, o.hp, true, 0, "x"])
			g.ev("grant", [p.slot, "heavy", [k, v]])
		"prise":
			o.hp = 0.
			g.combat.wreck(i, Vector2(0, 1), p)
		"micro":
			g.set_obj(i, "microwave", "cook")
			g.sound("micro", c, .8)
			timers.append([5., i, "micro"])
			g.ev("toast", ["FIVE SECONDS.", "ffd88a"])
			g.way("micro")
		"bottle":
			g.ev("grant", [p.slot, "heavy", ["bottle", 0]])
		"spray":
			o.hp = 0.
			g.combat.wreck(i, Vector2(0, 1), p)
		"fire":
			g.ev("firebell", [])
			g.way("fire")
			g.npcs.evacuate()
		"cut":
			if o.base == "breaker":
				g.combat.cut_power()
			else:
				g.combat.spill(i, Vector2(0, 1))
				g.set_obj(i, o.base + "_open" if w.meta.has(o.base + "_open") else o.base + "_x", "x")
				g.sound("unlock", c, .8)
				g.way("quiet_case")
		"ring":
			var ph: Array = w.marks.phone[0]
			ring = {"pos": Vector2(ph[0], ph[1]), "t": 14., "tick": 0.}
			g.way("phone")
			g.npcs.answer_phone(ring.pos)
		"tape":
			g.tally.tape = true
			g.set_obj(i, o.k, o.st)
			g.sound("unlock", c, .7)
			g.ev("toast", ["TAPE WIPED. YOU WERE NEVER HERE.", "8fe08a"])
			g.way("tape")
		"uniform":
			g.set_obj(i, "lockers_open", "")
			g.ev("grant", [p.slot, "uniform", 0])
			g.way("uniform")
		"vent":
			var to: int = int(o.src.get("to", 0))
			var vents: Array = w.objs.filter(func(q): return q.base == "vent")
			var v: Dictionary = vents[to]
			g.ev("grant", [p.slot, "move", w.ocentre(v) + Vector2(0, .1)])
			g.noise(w.ocentre(v), 3., "thud", p.slot)
			g.way("vent")
		"art":
			g.ev("obj", [i, o.k, 0., true, 0, "x"])
			g.ev("grant", [p.slot, "bag", [[420., 300., 550.][int(String(o.base).right(1))], 3.]])
			g.way("art")
		"guitar":
			g.ev("grant", [p.slot, "weapon", ["guitar", 0]])
			g.way("encore")
			g.sound("twang", c, .4)
		"amp":
			g.set_obj(i, o.k, "on")
			g.sound("feedback", c, 1.)
			timers.append([.6, i, "amp"])
			g.way("amp")
		"drums":
			g.sound("drum", c, 1.)
			g.noise(c, 12., "thud", -1)
		"drill":
			open_deposit(i)
		"note":
			g.set_obj(i, o.k, "x")
			g.add_item("note", c + Vector2(0, .8), 0., Vector2(0, .5))
		"deskkeys":
			g.set_obj(i, o.k, "x")
			g.add_item("key", c + Vector2(0, .7), 0., Vector2(0, .5), "store keys")
		"roller":
			g.set_obj(i, o.k, "x")
			open_roller()
			g.way("roller")
		"bar":
			if o.n > 0:
				o.n -= 1
				var gold: bool = o.base.begins_with("gold")
				g.set_obj(i, o.base.left(4) + str(o.n), "x" if o.n == 0 else "")
				g.ev("grant", [p.slot, "bag", [260., 3.] if gold else [190., 1.2]])
		"ram":
			g.set_obj(i, o.k, "go")
			g.sound("start", c, 1.)
			g.noise(c, 12., "thud", p.slot)
			trucks.append({"i": i, "v": 0., "gone": 0., "dir": -1. if o.flip else 1., "wait": .55, "hits": 0, "by": p.slot, "ran": {}})
			g.way("ram")
			g.ev("toast", ["STAND CLEAR.", "ffd88a"])

func open_roller() -> void:
	for k in g.world.doors.size():
		if g.world.doors[k].lock == "roller":
			g.set_door(k, false, false, 1.)
			g.sound("crash", g.world.doors[k].rect.get_center(), .4)

# ---------------------------------------------------------------- slow things that run on their own
func step(dt: float) -> void:
	for p in g.players:
		if p.drag >= 0:
			var n: Dictionary = g.npcs.by_id(p.drag)
			if n.is_empty() or g.npcs.upright(n):
				p.drag = -1
			elif n.pos.distance_to(p.pos) > .7:
				n.pos = n.pos.lerp(p.pos, minf(1., dt * 4.))
	if not ring.is_empty():
		ring.t -= dt
		ring.tick -= dt
		if ring.tick <= 0.:
			ring.tick = 2.
			g.sound("phone", ring.pos, .9)
		if ring.t <= 0.:
			ring = {}
	if g.world.fire:
		bell_t -= dt
		if bell_t <= 0. and g.job_t < 600.:
			bell_t = .5
			g.snd("firebell", g.world.rooms[0].rect.get_center(), .5)
	if g.net.is_client():
		return
	for t in timers.duplicate():
		t[0] -= dt
		if t[0] > 0.:
			continue
		match t[2]:
			"relock":
				if g.world.power and not g.world.fire:
					for k in g.world.doors.size():
						var d: Dictionary = g.world.doors[k]
						if d.lock == "mag" and not d.broken:
							g.set_door(k, true)
			"micro":
				if g.world.objs[t[1]].st == "cook":
					g.combat.booms.append([g.world.ocentre(g.world.objs[t[1]]), 1.7, 0.])
					g.ev("smoke", [g.world.ocentre(g.world.objs[t[1]]) + Vector2(0, .8), 3., 9.])
			"lock":
				var d: Dictionary = g.world.doors[t[1]]
				if not d.broken and g.world.shut(d) and g.heat == 0:
					g.set_door(t[1], true)
			"radio", "button":
				var n: Dictionary = g.npcs.by_id(t[1])
				if not n.is_empty() and g.npcs.upright(n) and n.state != "hands":
					g.call_police("THE GUARD RADIOED IT IN." if t[2] == "radio" else "PANIC BUTTON.")
			"amp":
				var c: Vector2 = g.world.ocentre(g.world.objs[t[1]])
				g.noise(c, 15., "coin", -1)
	timers = timers.filter(func(t): return t[0] > 0.)
	for t in trucks:
		move_truck(t, dt)
	trucks = trucks.filter(func(t): return not t.get("done", false))

func move_truck(t: Dictionary, dt: float) -> void:
	if t.wait > 0.:
		t.wait -= dt
		return
	var w = g.world
	var o: Dictionary = w.objs[t.i]
	t.v = minf(t.v + 22. * dt, 12.5) if t.gone < 6.4 else t.v - 30. * dt
	if t.v <= 0. or t.gone > 9.5:
		t.done = true
		g.ev("carpos", [t.i, o.pos, true])
		for p in g.players:
			if p.slot != g.me:
				continue
			p.pos = w.push_out(p.pos)
		g.sound("skid", w.ocentre(o), .7)
		return
	var d: float = t.v * dt * t.dir
	o.pos.x += d
	t.gone += absf(d)
	g.view_call("obj_changed", [t.i])
	g.net.send_ev("carpos", [t.i, o.pos, false])
	var nose := Rect2(o.pos.x + (o.w - .5 if t.dir > 0. else -.15), o.pos.y + .12, .65, o.d - .24)
	for k in w.walls.size():
		var wl: Dictionary = w.walls[k]
		if not wl.broken and wl.rect.intersects(nose):
			if wl.strong:
				t.gone = 99.
				return
			g.ev("wall", [k])
			t.hits += 1
			t.v *= .86
			g.sound("crash", nose.get_center(), 1.)
			g.noise(nose.get_center(), 32., "crash", -1)
			g.combat.disturb(1.6)
			g.fx("brick", nose.get_center(), Vector2(t.dir, 0), 26)
			g.shake = maxf(g.shake, .9)
	for k in w.windows.size():
		if not w.windows[k].broken and w.windows[k].rect.intersects(nose):
			g.combat.window_hit(k, 9., nose.get_center())
	for k in w.doors.size():
		var dr: Dictionary = w.doors[k]
		if not dr.broken and dr.rect.intersects(nose):
			g.set_door(k, false, true)
			g.sound("crash", nose.get_center(), 1.)
			g.noise(nose.get_center(), 32., "crash", -1)
			g.combat.disturb(1.6)
			g.fx("brick", nose.get_center(), Vector2(t.dir, 0), 12)
			g.shake = maxf(g.shake, .9)
	for k in w.objs.size():
		var q: Dictionary = w.objs[k]
		if k == t.i or q.gone or q.wall or t.ran.has(k) or q.car or not Rect2(q.pos, Vector2(q.w, q.d)).intersects(nose):
			continue
		t.ran[k] = true
		if q.def.get("hp", 99) < 90:
			q.hp = 0.
			if q.st != "x":
				g.combat.wreck(k, Vector2(t.dir, 0), {})
		g.fx("wood", w.ocentre(q), Vector2(t.dir, 0), 10)
		g.ev("obj", [k, q.k, 0., true, 0, "x"])
		t.v *= .97
	for n in g.npcs.list:
		if n.state != "gone" and nose.grow(.25).has_point(n.pos) and not t.ran.has("n%d" % n.id):
			t.ran["n%d" % n.id] = true
			g.npcs.hurt(n, 6., Vector2(t.dir, g.rng.randf_range(-.4, .4)), 13., {}, "car")
	for p in g.players:
		if not p.dead and nose.grow(.25).has_point(p.pos) and not t.ran.has("p%d" % p.slot):
			t.ran["p%d" % p.slot] = true
			g.ev("hit", [p.slot, 2, Vector2(t.dir, 0)])

# ---------------------------------------------------------------- the hideout
func den_use(p: Dictionary, i: int, id: String) -> void:
	match id:
		"board", "rack", "coat", "masks", "records", "radio":
			g.menu = id
			g.snd("ui", p.pos, .7, true)
		"juke":
			g.sfx.set_music(not g.sfx.music_on)
		"count":
			g.toast("%s IN THE BANK. %s." % [D.money(g.save.bank), "IT'S A START" if g.save.bank < 1500. else ("GETTING SERIOUS" if g.save.bank < 9000. else "BUY A BIGGER TABLE")], "8fe08a")
			g.snd("cash1", p.pos, .6, true)
		"tv":
			var o: Dictionary = g.world.objs[i]
			o.k = "tv_off" if o.k == "tv" else "tv"
			g.view_call("obj_changed", [i])
			g.snd("ui", p.pos, .7, true)
		"bed":
			g.menu = "pause"
		"fridge":
			g.toast(["COLD PIZZA. CLASSIC.", "ONE BEER LEFT. LEAVE IT.", "WHOSE YOGURT IS THIS?"][g.rng.randi() % 3])
			g.snd("door", p.pos, .5, true)
		"later":
			g.toast("SPACE BEHIND HERE. ONE DAY.", "ffd88a")

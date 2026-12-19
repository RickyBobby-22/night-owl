extends RefCounted
# Everyone who isn't the crew. The host thinks for them; guests only smooth what they are sent.
const D = preload("res://defs.gd")
const People = preload("res://people.gd")
const STAFF := ["clerk", "stocker", "broker", "jeweller", "guard", "watchman"]
const HARD := ["guard", "watchman", "cop", "swat"]
const SKIN := ["f0c8a0", "d8a070", "a86c48", "7c4a30", "e8b48c"]
const HAIR := ["2a1c18", "5a3420", "c89850", "1c1c24", "8a8a94", "7a2c20"]
const COAT := ["b8503c", "4a7a9c", "c8a040", "5c8a5a", "8a5a94", "d0c8b8", "3c5070", "b86a8a"]
const CRY := ["OH MY GOD!", "PLEASE!", "DON'T SHOOT!", "SOMEBODY HELP!", "TAKE IT, TAKE IT!"]

var g
var list: Array = []
var talk := {}             # id -> {t, txt, col}
var cruisers: Array = []
var cop_log: Array = []
var calls: Array = []      # people outside dialling
var intel := Vector2.ZERO  # where the police think you are
var cams: Array = []
var cam_alert := 0.
var look_t := 0.
var ids := 0

func _init(game) -> void:
	g = game

func reset() -> void:
	list.clear()
	talk.clear()
	cruisers.clear()
	cop_log.clear()
	calls.clear()
	cams.clear()
	cam_alert = 0.
	ids = 0
	for d in g.world.data.people:
		add(d.kind, Vector2(d.x, d.y), float(d.get("face", 1.57)), d.get("armed", ""), d.get("keys", ""))
	for i in g.world.objs.size():
		if g.world.objs[i].base == "camera":
			cams.append(i)
	if g.scene == "job":
		intel = g.exit_rect().get_center()

func look_for(kind: String, id: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = id * 7919 + hash(g.world.name)
	var skin: String = SKIN[r.randi() % SKIN.size()]
	var hair: String = HAIR[r.randi() % HAIR.size()]
	var coat: String = COAT[r.randi() % COAT.size()]
	match kind:
		"clerk": return People.look("5fc8a8", "5a3420", "e8b48c", {"cap": Color("3a8a74"), "pants": Color("33384c")})
		"stocker": return People.look("5fc8a8", hair, skin, {"pants": Color("4a4458")})
		"broker": return People.look("7c2c40", "c8c8d0", "e8b48c", {"sleeve": Color("e8e2d4"), "pants": Color("2a2430")})
		"jeweller": return People.look("d8d4c8", hair, skin, {"pants": Color("3a3448")})
		"guard", "watchman": return People.look("3c4660", hair, skin, {"cap": Color("272e44"), "strap": true, "pants": Color("252838")})
		"cop": return People.look("2c4a8c", hair, skin, {"cap": Color("1c2c58"), "strap": true, "pants": Color("1c2440")})
		"swat": return People.look("2a3040", "1c1c24", skin, {"cap": Color("1a1e2a"), "strap": true, "pants": Color("1c202c")})
	return People.look(coat, hair, skin, {"hood": r.randf() < .18, "pants": Color(["2b2d40", "4a3c34", "39465a"][r.randi() % 3])})

func add(kind: String, pos: Vector2, face: float, gun: String, keys: String) -> Dictionary:
	ids += 1
	var n := People.make(look_for(kind, ids), pos)
	n.merge({"id": ids, "kind": kind, "face": face, "home": pos, "home_face": face, "gun": gun, "keys": keys, "state": "calm", "t": 0., "hp": 1., "vel": Vector2.ZERO, "alert": 0., "warn": 0, "path": PackedVector2Array(), "pi": 0, "goal": pos, "repath": 0.,
		"wait": g.rng.randf_range(.5, 3.), "step_i": ids, "cover": 0., "threat": -1, "last": pos, "aim_t": 0., "cd": 0., "burst": 0, "seen_t": 9., "stuck": 0., "turn": 0., "prev": pos, "net_pos": pos, "net_face": face, "strafe": 1., "bleed": 0., "seed": ids * .37, "what": "", "oi": -1, "told": false, "blind": 0., "cough": 0., "calling": "", "call_t": 0., "call_need": 1., "call_p": 0.}, true)
	n.hp = {"guard": 2., "watchman": 2., "cop": 2., "swat": 3.6}.get(kind, 1.)
	list.append(n)
	return n

func by_id(id: int) -> Dictionary:
	for n in list:
		if n.id == id:
			return n
	return {}

func upright(n: Dictionary) -> bool:
	return n.state not in ["out", "dead", "tied", "stun", "gone"]

func awake_to(n: Dictionary) -> bool:
	return n.state not in ["calm", "look", "leave", "evac"]

func gatekeeper() -> Dictionary:
	for n in list:
		if n.kind == "broker" and n.state in ["calm", "look"]:
			return n
	return {}

func say(n: Dictionary, txt: String, col := "ffffff") -> void:
	g.ev("say", [n.id, txt, col])

func say_local(id: int, txt: String, col: String) -> void:
	talk[id] = {"t": 2.2, "txt": txt, "col": Color(col)}

func set_state(n: Dictionary, s: String) -> void:
	if (n.state == "call" and s != "call") or s in ["hands", "tied", "out", "dead", "stun", "gone"]:
		if n.calling in ["radio", "button"] and g.police_t < 0. and g.wave == 0:
			g.ev("toast", ["STOPPED THE GUARD'S RADIO." if n.calling == "radio" else "STOPPED THE PANIC BUTTON.", "8fe08a"])
		n.calling = ""
		n.call_t = 0.
		n.call_p = 0.
	n.state = s
	n.t = 0.
	n.path = PackedVector2Array()
	n.stuck = 0.
	n.aim_t = 0.

# ---------------------------------------------------------------- frame
func step(dt: float) -> void:
	for id in talk.keys():
		talk[id].t -= dt
		if talk[id].t <= 0.:
			talk.erase(id)
	for c in cruisers:
		move_cruiser(c, dt)
	if g.net.is_client():
		for n in list:
			smooth(n, dt)
		return
	look_t -= dt
	var looking := look_t <= 0.
	if looking:
		look_t = .1
		covering()
		watch_cameras(.1)
	for n in list:
		if n.state == "gone":
			continue
		n.t += dt
		n.cd = maxf(0., n.cd - dt)
		n.cover = maxf(0., n.cover - dt)
		n.seen_t += dt
		var before: Vector2 = n.pos
		n.blind = maxf(0., n.blind - dt)
		var choke: bool = g.world.smoke_on and upright(n) and g.world.smoke_at(n.pos) > .45
		if looking and upright(n) and g.over == "" and n.blind <= 0.:
			notice(n, .1)
		if n.blind > 0. and upright(n) and n.state != "hands":
			stagger(n, dt)
		elif choke and n.state in ["calm", "look", "fight", "startle"]:
			smoked(n, dt)
		else:
			think(n, dt)
		if n.calling in ["radio", "button"]:
			if not upright(n) or n.state == "hands" or n.blind > 0. or (n.calling == "button" and not g.world.power):
				var was: String = n.calling
				n.calling = ""
				n.call_t = 0.
				n.call_p = 0.
				if g.police_t < 0. and g.wave == 0:
					g.ev("toast", ["STOPPED THE GUARD'S RADIO." if was == "radio" else "STOPPED THE PANIC BUTTON.", "8fe08a"])
			else:
				n.call_t += dt
				n.call_p = clampf(n.call_t / maxf(.01, n.call_need), 0., 1.)
				if n.call_t >= n.call_need:
					var kind: String = n.calling
					n.calling = ""
					n.call_t = 0.
					n.call_p = 0.
					n.told = true
					if kind == "radio":
						g.call_police("GUARD RADIOED IT IN", -1., "call")
					else:
						g.call_police("PANIC BUTTON", -1., "silent")
		if n.vel.length_squared() > .02:
			n.pos = g.world.slide(n.pos, n.vel * dt)
			if n.vel.length() > 5.5:
				g.combat.break_windows(n.pos, n.vel * dt * 2. + n.vel.normalized() * .3, true)
			n.vel *= exp(-dt * (5. if not upright(n) else 9.))
			if n.state == "dead" and n.vel.length() > 1.2 and n.bleed > 0.:
				n.bleed -= dt
				if int(n.t * 24.) % 2 == 0:
					g.fx("smear", n.pos, n.vel.normalized())
		var moved: float = n.pos.distance_to(before)
		n.speed_now = lerpf(n.speed_now, moved / maxf(dt, .0001) if upright(n) else 0., .35)
		n.phase += moved * 2.9
		set_act(n)
	for i in calls.size():
		calls[i] -= dt
		if calls[i] <= 0.:
			g.call_police("WITNESS CALLED 911", -1., "call")
	calls = calls.filter(func(c): return c > 0.)

# White light, ringing ears: hands to the face, going nowhere.
func dazzle(n: Dictionary, secs: float) -> void:
	if n.state in ["calm", "look", "leave"]:
		g.raise_heat(1)
		set_state(n, "fight" if n.kind in HARD else "cower")
		n.last = n.pos
	n.blind = maxf(n.blind, secs)
	n.aim_t = 0.
	n.burst = 0
	n.seen_t = 9.
	say(n, ["MY EYES!", "I CAN'T SEE!", "AAGH!"][g.rng.randi() % 3], "ffffff")

func stagger(n: Dictionary, dt: float) -> void:
	n.aim_t = 0.
	n.face += sin(n.t * 5. + n.seed * 9.) * dt * 4.
	n.pos = g.world.slide(n.pos, Vector2.from_angle(n.face) * dt * .5)

# Inside smoke you cough and feel your way out of it. You do not aim.
func smoked(n: Dictionary, dt: float) -> void:
	n.aim_t = 0.
	n.burst = 0
	n.cough -= dt
	if n.cough <= 0.:
		n.cough = g.rng.randf_range(1.1, 2.2)
		g.sound("cough%d" % g.rng.randi_range(0, 1), n.pos, .7)
		if g.rng.randf() < .5:
			say(n, ["*COUGH*", "WHERE ARE THEY?", "I CAN'T SEE!"][g.rng.randi() % 3], "d8d4e4")
	var best := Vector2.ZERO
	var low: float = g.world.smoke_at(n.pos)
	for k in 8:
		var d := Vector2.from_angle(k * TAU / 8.)
		for far in [1.2, 2.4]:
			var v: float = g.world.smoke_at(n.pos + d * far) + far * .02
			if v < low - .05 and g.world.los(n.pos, n.pos + d * far, true, true):
				low = v
				best = d
	if best != Vector2.ZERO:
		n.face = lerp_angle(n.face, best.angle(), 1. - exp(-dt * 6.))
		n.pos = g.world.slide(n.pos, best * dt * 1.1)

func set_act(n: Dictionary) -> void:
	n.crouch = n.state in ["cower"] or (n.state == "fetch")
	if n.blind > 0. and upright(n):
		n.act = "hands_up"
		return
	match n.state:
		"hands", "cower": n.act = "hands_up"
		"out", "dead", "tied", "stun": n.act = "down"
		"fight": n.act = "aim" if n.seen_t < 1.2 else "walk"
		"call": n.act = "phone" if n.what == "talking" else "walk"
		"fetch", "order": n.act = "reach"
		"look": n.act = "phone" if n.what == "phone" and n.speed_now < .2 else ("walk" if n.speed_now > .15 else "")
		_: n.act = "walk" if n.speed_now > .15 else ""

func smooth(n: Dictionary, dt: float) -> void:
	var before: Vector2 = n.pos
	n.pos = n.net_pos if n.pos.distance_to(n.net_pos) > 3. else n.pos.lerp(n.net_pos, 1. - exp(-dt * 14.))
	n.face = lerp_angle(n.face, n.net_face, 1. - exp(-dt * 14.))
	n.phase += n.pos.distance_to(before) * 2.9
	n.speed_now = lerpf(n.speed_now, n.pos.distance_to(before) / maxf(dt, .0001), .3)

# ---------------------------------------------------------------- getting about
func go(n: Dictionary, to: Vector2, speed: float, dt: float) -> bool:
	if n.pos.distance_to(to) < .35:
		return true
	n.repath -= dt
	if n.path.is_empty() or n.goal.distance_to(to) > .6 or n.repath <= 0.:
		n.goal = to
		n.repath = 1.2 + n.seed * .05
		n.path = g.world.path(n.pos, to, n.kind != "customer")
		n.pi = 0
	if n.pi >= n.path.size():
		n.path = PackedVector2Array()
		n.stuck += dt
		return n.pos.distance_to(to) < 1.1
	var q: Vector2 = n.path[n.pi]
	if n.pos.distance_to(q) < .22:
		n.pi += 1
		return false
	var dir: Vector2 = n.pos.direction_to(q)
	for m in list:
		if m.id != n.id and upright(m) and m.pos.distance_squared_to(n.pos) < .36:
			dir += (n.pos - m.pos) * 1.4
	var before: Vector2 = n.pos
	open_up(n, dir, dt)
	n.pos = g.world.slide(n.pos, dir.limit_length(1.) * speed * dt)
	if n.pos.distance_to(before) < speed * dt * .25:
		n.stuck += dt
		if n.stuck > .5:
			n.repath = 0.
	else:
		n.stuck = maxf(0., n.stuck - dt * 2.)
	if n.state != "fight" or n.seen_t > .4:
		n.face = lerp_angle(n.face, dir.angle(), 1. - exp(-dt * 12.))
	return false

func open_up(n: Dictionary, dir: Vector2, dt: float) -> void:
	for i in g.world.doors.size():
		var d: Dictionary = g.world.doors[i]
		if not d.locked or d.broken or d.lock in ["never", "vault", "roller"]:
			continue
		var q: Vector2 = (n.pos + dir * .45).clamp(d.rect.position, d.rect.end)
		if q.distance_to(n.pos) > .55:
			continue
		if n.kind in ["cop", "swat"]:
			n.force = n.get("force", 0.) + dt
			if n.force > .55:
				n.force = 0.
				g.set_door(i, false)
				g.sound("slam", d.rect.get_center(), 1.)
				d.av = (1. if Vector2.from_angle(d.base).cross(dir) > 0. else -1.) * 11.
				d.by = n.id
		elif n.kind in STAFF or g.world.inside_of(d, n.pos):
			if d.lock == "mag":
				for k in g.world.doors.size():
					if g.world.doors[k].lock == "mag":
						g.set_door(k, false)
						if n.state in ["calm", "look"]:
							g.uses.timers.append([3.5, k, "lock"])
			else:
				g.set_door(i, false)
				if n.state in ["calm", "look"]:
					g.uses.timers.append([3.5, i, "lock"])
			g.sound("unlock", d.rect.get_center(), .5)

# ---------------------------------------------------------------- eyes
func sees(n: Dictionary, p: Dictionary) -> float:
	if p.dead or p.vent > 0. or n.blind > 0.:
		return 0.
	var to: Vector2 = p.pos - n.pos
	var d := to.length()
	var sharp: bool = awake_to(n)
	var reach: float = (16. if sharp else 11.) * lerpf(.42, 1., g.world.light_at(p.pos))
	if p.crouch:
		reach *= .72
	if d > reach or (d > 1.1 and absf(angle_difference(n.face, to.angle())) > (1.7 if sharp else 1.05)):
		return 0.
	if not g.world.los(n.pos, p.pos, p.crouch and d > 1.7):
		return 0.
	return clampf(1.25 - d / reach, .3, 1.)

# How wrong does this look? Per second, before distance.
func suspicion(n: Dictionary, p: Dictionary, d: float) -> Array:
	var v := 0.
	var why := ""
	if p.mask:
		v = 2.8
		why = "mask"
	if g.combat.armed(p):
		v = maxf(v, 3.4)
		why = "gun"
	if p.crime > 0.:
		v = maxf(v, 2.6)
		why = "crime"
	if p.heavy != "" or p.drag >= 0:
		v = maxf(v, 2.6)
		why = "heavy"
	if v == 0.:
		var r: Dictionary = g.world.room_at(p.pos)
		if not r.is_empty() and r.staff and n.kind in STAFF:
			if not p.uniform:
				v = .95
				why = "trespass"
			elif d < 1.5:
				v = .3
				why = "trespass"
		elif p.crouch and not r.is_empty():
			v = .1
			why = "odd"
	return [v, why]

func notice(n: Dictionary, dt: float) -> void:
	if n.state in ["hands", "cower", "flee", "call", "fetch", "order", "startle"]:
		return
	var top := 0.
	var why := ""
	var who: Dictionary = {}
	for p in g.players:
		var s := sees(n, p)
		if s <= 0.:
			continue
		var d: float = n.pos.distance_to(p.pos)
		if n.state == "fight":
			if who.is_empty() or d < n.pos.distance_to(who.pos):
				who = p
			continue
		var sp := suspicion(n, p, d)
		if sp[0] * s > top:
			top = sp[0] * s
			why = sp[1]
			who = p
	if n.state == "fight":
		if not who.is_empty():
			n.threat = who.slot
			n.last = who.pos
			n.seen_t = 0.
			intel = who.pos
		return
	if top > 0.:
		n.alert += top * dt
		n.threat = who.slot
		if n.alert > .35 and n.state == "calm":
			n.turn = .8
			n.turn_to = n.pos.angle_to_point(who.pos)
		if n.alert >= 1.:
			if why in ["trespass", "odd"]:
				n.warn += 1
				n.alert = .2
				if n.warn < 3:
					say(n, ["STAFF ONLY BACK HERE.", "I SAID OUT."][n.warn - 1] if why == "trespass" else "YOU ALL RIGHT DOWN THERE?", "ffd88a")
					n.turn = 1.6
				elif why == "trespass":
					spook(n, who)
			else:
				spook(n, who)
	else:
		n.alert = maxf(0., n.alert - dt * .16)
	if n.state in ["calm", "look"]:
		for m in list:
			if m.state in ["dead", "out", "tied", "hands"] and m.id != n.id and m.pos.distance_to(n.pos) < 8. and absf(angle_difference(n.face, n.pos.angle_to_point(m.pos))) < 1.05 and g.world.light_at(m.pos) > .25 and g.world.los(n.pos, m.pos):
				n.last = m.pos
				spook(n, {})
				return

func spook(n: Dictionary, p: Dictionary) -> void:
	if awake_to(n) or not upright(n):
		return
	if not p.is_empty():
		n.threat = p.slot
		n.last = p.pos
		if not p.mask:
			p.seen_bare = true
	g.raise_heat(1)
	set_state(n, "startle")
	n.alert = 1.
	say(n, "HEY!" if n.kind in HARD else CRY[g.rng.randi() % CRY.size()], "ffb0a0")
	g.sound("shout" if n.kind in HARD else ("scream" if g.rng.randf() < .5 else "gasp"), n.pos, .8)
	for m in list:
		if m.id != n.id and m.state in ["calm", "look"] and m.pos.distance_to(n.pos) < 6.5 and g.world.los(m.pos, n.pos):
			m.alert = maxf(m.alert, .8)
			m.last = n.last
			if g.rng.randf() < .75:
				m.threat = n.threat
				set_state(m, "startle")
				m.alert = 1.

func react(n: Dictionary) -> void:
	match n.kind:
		"guard", "watchman", "cop", "swat":
			set_state(n, "fight")
			if not n.told and n.calling == "" and n.kind in ["guard", "watchman"]:
				n.calling = "radio"
				n.call_t = 0.
				n.call_need = 3.2
				n.call_p = 0.
				say(n, "DISPATCH! ROBBERY IN PROGRESS!", "ffb0a0")
		"clerk":
			var near := INF
			for p in g.players:
				if not p.dead:
					near = minf(near, p.pos.distance_to(n.pos))
			if n.gun != "" and near > 2. and g.rng.randf() < .72:
				set_state(n, "fetch")
			elif g.rng.randf() < .6:
				set_state(n, "call")
				n.calling = "phone"
				n.call_t = 0.
				n.call_need = 3.0
				n.call_p = 0.
				say(n, "CALLING THE COPS!", "ffb0a0")
			else:
				set_state(n, "cower")
		"broker":
			set_state(n, "fetch")
			if g.world.power and not n.told and n.calling == "":
				n.calling = "button"
				n.call_t = 0.
				n.call_need = 2.0
				n.call_p = 0.
				say(n, "HITTING THE PANIC BUTTON!", "ff9ad0")
		_:
			set_state(n, "flee" if g.rng.randf() < .62 else "cower")

# ---------------------------------------------------------------- being pointed at
func covering() -> void:
	for p in g.players:
		if p.dead or p.heavy != "" or p.w == "hands" or D.WEAPONS[p.w].get("gadget", false):
			continue
		var gun: bool = D.WEAPONS[p.w].has("mag")
		if gun and not (p.ads or p.raise > 0. or p.act == "aim"):
			continue
		var reach := 7.5 if gun else 2.1
		for n in list:
			if not upright(n) or n.kind in ["cop", "swat"] or n.state in ["fight", "order"]:
				continue
			var to: Vector2 = n.pos - p.pos
			var d := to.length()
			if d > reach or absf(p.aim.angle_to(to)) > maxf(.2, atan(.55 / maxf(d, .1))) or not g.world.los(p.pos, n.pos):
				continue
			if n.kind in HARD and (awake_to(n) and n.state != "hands" or d > 3.6):
				continue
			if n.state != "hands":
				set_state(n, "hands")
				g.raise_heat(1)
				n.alert = 1.
				n.threat = p.slot
				say(n, "OKAY, OKAY!", "ffffff")
				g.sound("gasp", n.pos, .6)
			n.cover = 2.4
			n.face = lerp_angle(n.face, (-to).angle(), .4)

# ---------------------------------------------------------------- cameras
func cam_angle(o: Dictionary) -> float:
	return o.dir + sin(g.job_t * .55 + o.pos.x) * .55

func watch_cameras(dt: float) -> void:
	if not g.world.power or g.scene != "job" or g.over != "" or g.jam_t > 0.:
		cam_alert = 0.
		return
	var hot := false
	for i in cams:
		var o: Dictionary = g.world.objs[i]
		if o.st == "x":
			continue
		var at: Vector2 = o.pos + Vector2(.27, .3)
		for p in g.players:
			var to: Vector2 = p.pos - at
			if p.dead or to.length() > 8. or absf(angle_difference(cam_angle(o), to.angle())) > .45 or not g.world.los(at, p.pos):
				continue
			if p.mask or p.crime > 0. or g.combat.armed(p):
				hot = true
				if not p.mask and not g.tally.seen:
					g.tally.seen = true
					g.ev("toast", ["THAT CAMERA GOT YOUR FACE. WIPE THE TAPE OR PAY A LAWYER.", "ffb08a"])
	cam_alert = cam_alert + dt if hot else maxf(0., cam_alert - dt * .5)
	if cam_alert > .7:
		for n in list:
			if n.kind == "watchman" and n.state in ["calm"] and n.pos.distance_to(n.home) < 1.5:
				say(n, "I SEE YOU.", "ffb0a0")
				n.last = g.players[0].pos
				spook(n, {})

# ---------------------------------------------------------------- ears
func hear(pos: Vector2, radius: float, kind: String, who: int) -> void:
	for n in list:
		if not upright(n):
			continue
		var d: float = n.pos.distance_to(pos)
		if d > radius:
			continue
		if d > radius * .62 and not g.world.los(n.pos, pos, false, true):
			continue
		if n.state == "fight":
			if n.seen_t > 1. and kind != "step":
				n.last = pos
				intel = pos
			continue
		if n.state not in ["calm", "look"]:
			continue
		match kind:
			"shot", "blast", "crash":
				n.last = pos
				spook(n, {})
			"glass":
				n.last = pos
				if d < radius * .55:
					spook(n, {})
				else:
					curious(n, pos)
			"step":
				var seen := false
				if who >= 0:
					var p: Dictionary = g.by_slot(who)
					seen = not p.is_empty() and sees(n, p) > 0.
				if not seen and radius > 3. and (n.kind in STAFF):
					n.turn = 1.3
					n.turn_to = n.pos.angle_to_point(pos)
			_:
				var seen_him := false
				if who >= 0:
					var p: Dictionary = g.by_slot(who)
					seen_him = not p.is_empty() and sees(n, p) > 0.
				if not seen_him:
					curious(n, pos)

func curious(n: Dictionary, pos: Vector2) -> void:
	if n.kind == "customer":
		n.turn = 1.5
		n.turn_to = n.pos.angle_to_point(pos)
		return
	if n.kind == "watchman" and g.rng.randf() < .5:
		return
	if n.state != "look" or n.goal.distance_to(pos) > 1.5:
		if n.state == "calm":
			say(n, ["WHAT WAS THAT?", "HELLO?", "HUH?"][g.rng.randi() % 3], "ffe9a8")
		set_state(n, "look")
		n.what = ""
		n.look_at = pos
		n.wait = 3.

func answer_phone(pos: Vector2) -> void:
	var best := {}
	for n in list:
		if n.kind in ["clerk", "broker"] and n.state in ["calm", "look"]:
			best = n
	if not best.is_empty():
		set_state(best, "look")
		best.what = "phone"
		best.look_at = pos
		best.wait = 11.
		say(best, "PHONE. ONE SECOND.", "ffe9a8")

func lights_went_out() -> void:
	var sent := false
	for n in list:
		if n.state != "calm":
			continue
		if n.kind in ["guard", "stocker", "clerk"] and not sent:
			for o in g.world.objs:
				if o.base == "breaker":
					sent = true
					set_state(n, "look")
					n.what = "breaker"
					n.look_at = g.world.ocentre(o) + Vector2(0, .7)
					n.wait = 6.
					say(n, "NOT AGAIN. I'LL GET THE BREAKER.", "ffe9a8")
		elif n.kind == "customer":
			say(n, "WHO TURNED OUT THE LIGHTS?", "ffe9a8")

func evacuate() -> void:
	for n in list:
		if n.state in ["calm", "look", "leave"]:
			set_state(n, "evac")
			n.wait = g.rng.randf_range(.3, 2.)
	say(gatekeeper() if not gatekeeper().is_empty() else list[0], "EVERYBODY OUT!", "ffd88a")
	g.call_police("FIRE ALARM PULLED", 60., "fire")

func door_slam(id: int, dir: Vector2) -> void:
	var n := by_id(id)
	if not n.is_empty() and upright(n):
		g.sound("slam", n.pos, 1.)
		hurt(n, 0., dir, 6., {}, "door")

# ---------------------------------------------------------------- what they do
func think(n: Dictionary, dt: float) -> void:
	match n.state:
		"calm": routine(n, dt)
		"leave":
			if go(n, mark("leave", n.id), 1.5, dt) or n.stuck > 4.:
				set_state(n, "gone")
		"look":
			if n.stuck > 2. or go(n, n.look_at, 1.9, dt):
				n.wait -= dt
				if n.what != "phone":
					n.face += sin(n.t * 2.2) * dt * 1.8
				if n.wait <= 0.:
					if n.what == "breaker" and not g.world.power:
						say(n, "SOMEBODY'S CUT IT.", "ffb0a0")
						n.last = n.pos
						spook(n, {})
					else:
						set_state(n, "calm")
						n.alert = minf(n.alert, .4)
		"startle":
			if n.threat >= 0:
				n.face = lerp_angle(n.face, n.pos.angle_to_point(n.last), 1. - exp(-dt * 14.))
			if n.t > (.42 if n.kind in HARD else .6) + fmod(n.seed, .3):
				react(n)
		"hands":
			if n.cover <= 0.:
				react(n)
		"cower":
			if n.t > 10. + fmod(n.seed * 9., 5.):
				var near: bool = g.players.any(func(p): return not p.dead and p.pos.distance_to(n.pos) < 6.)
				if near:
					n.t = 6.
				else:
					set_state(n, "flee")
		"flee":
			if go(n, mark("leave", n.id), 4.3, dt) or not Rect2(Vector2(1, 1), g.world.size - Vector2(2, 2)).has_point(n.pos):
				set_state(n, "gone")
				calls.append(4.)
				g.raise_heat(1)
				if g.police_t < 0. and g.wave == 0:
					g.ev("toast", ["A WITNESS GOT OUT! CALLING 911...", "ffd88a"])
			elif n.stuck > 1.6:
				set_state(n, "cower")
		"evac":
			n.wait -= dt
			if n.wait <= 0. and (go(n, mark("leave", n.id), 2.7, dt) or n.stuck > 6.):
				set_state(n, "gone")
		"fetch":
			if n.t > 1.25:
				set_state(n, "fight")
				g.sound("cock", n.pos, 1.)
				say(n, "GET OUT OF MY STORE!", "ff9a8a")
		"call":
			var ph: Vector2 = mark("phone", 0)
			n.calling = "phone"
			if n.what == "talking":
				n.call_p = clampf(n.t / 3., 0., 1.)
				if n.t > 3.:
					n.what = ""
					n.calling = ""
					n.call_p = 0.
					g.call_police("CLERK CALLED 911", -1., "call")
					set_state(n, "cower")
			elif go(n, ph, 4., dt):
				set_state(n, "call")
				n.calling = "phone"
				n.what = "talking"
				n.call_p = 0.
				say(n, "POLICE? YES, RIGHT NOW!", "ffb0a0")
			elif n.stuck > 2.:
				set_state(n, "cower")
		"order":
			if go(n, n.look_at + Vector2(0, -.2), 2.6, dt) or n.pos.distance_to(n.look_at) < 1.3 or n.stuck > 1.2:
				n.wait -= dt
				if n.wait <= 0.:
					var o: Dictionary = g.world.objs[n.oi]
					if o.st == "":
						g.combat.spill(n.oi, Vector2(0, 2.))
						g.set_obj(n.oi, "till_open", "open")
						g.sound("till", g.world.ocentre(o), 1.)
						g.way("till_open")
					set_state(n, "hands")
					n.cover = 3.5
		"stun":
			if n.t > 2.6:
				set_state(n, "calm")
				spook(n, {})
		"fight": fight(n, dt)

func order(n: Dictionary, _what: String, pos: Vector2, i: int) -> void:
	set_state(n, "order")
	n.look_at = pos
	n.oi = i
	n.wait = .5

func mark(k: String, i: int) -> Vector2:
	var a: Array = g.world.marks.get(k, [[1, 1]])
	var m: Array = a[i % a.size()]
	return Vector2(m[0], m[1])

func routine(n: Dictionary, dt: float) -> void:
	if n.turn > 0.:
		n.turn -= dt
		n.face = lerp_angle(n.face, n.get("turn_to", n.face), 1. - exp(-dt * 7.))
		return
	match n.kind:
		"clerk", "broker", "watchman":
			if n.pos.distance_to(n.home) > .4:
				go(n, n.home, 1.5, dt)
			else:
				n.face = lerp_angle(n.face, n.home_face + sin(n.t * .5 + n.seed) * .5, 1. - exp(-dt * 4.))
		_:
			var key: String = {"guard": "beat", "stocker": "staff", "jeweller": "staff"}.get(n.kind, "browse")
			if go(n, mark(key, n.step_i), 1.25 if n.kind != "guard" else 1.45, dt) or n.stuck > 2.5:
				n.wait -= dt
				n.face += sin(n.t * 1.3 + n.seed * 5.) * dt * .8
				if n.wait <= 0.:
					n.stuck = 0.
					n.wait = g.rng.randf_range(1.8, 5.5) if n.kind != "guard" else g.rng.randf_range(.5, 1.6)
					n.step_i += 1 if n.kind in ["guard", "stocker", "jeweller"] else g.rng.randi_range(1, 5)
					n.path = PackedVector2Array()

func fight(n: Dictionary, dt: float) -> void:
	var p: Dictionary = g.by_slot(n.threat)
	var vis: bool = not p.is_empty() and not p.dead and n.seen_t < .25
	var gun: Dictionary = D.NPC_GUNS.get(n.gun, D.NPC_GUNS.pistol)
	if vis:
		var to: Vector2 = p.pos - n.pos
		var d := to.length()
		n.face = lerp_angle(n.face, to.angle(), 1. - exp(-dt * 11.))
		n.aim_t += dt
		if d > (5. if n.gun == "shotgun" else 7.5):
			go(n, p.pos, 2.5, dt)
		else:
			if fmod(n.t + n.seed, 1.7) < dt:
				n.strafe = -n.strafe
			var side: Vector2 = to.normalized().orthogonal() * n.strafe * (1.2 if n.kind != "clerk" else .3)
			if d < 2.6:
				side -= to.normalized() * 1.8
			n.pos = g.world.slide(n.pos, side * dt)
		var wind := .62 if n.kind != "swat" else .48
		if n.aim_t > wind and n.cd <= 0. and absf(angle_difference(n.face, to.angle())) < .25:
			if n.burst <= 0:
				n.burst = gun.burst
			var lead: Vector2 = p.pos + p.vel * clampf(d / gun.speed, 0., .4) * .55 if p.slot == g.me else p.pos
			for k in gun.pellets:
				var a: float = n.pos.angle_to_point(lead) + deg_to_rad(gun.spread) * g.rng.randf_range(-1., 1.) * (1. + minf(p.speed_now * .12, .6))
				g.ev("eshot", [n.pos, Vector2.from_angle(a) * gun.speed * g.rng.randf_range(.94, 1.04), gun.snd if k == 0 else ""])
			hear(n.pos, 24., "shot", -1)
			g.combat.disturb(.25)
			n.burst -= 1
			n.cd = gun.cd if n.burst > 0 else gun.rest + g.rng.randf_range(0., .4)
		return
	n.aim_t = maxf(0., n.aim_t - dt * 1.5)
	n.burst = 0
	if g.world.smoke_on and n.pos.distance_to(n.last) < 9. and not g.world.los(n.pos, n.last) and g.world.los(n.pos, n.last, false, true):
		# that is smoke between you, not a wall. Nobody walks into that: wait at the edge and shout.
		n.face = lerp_angle(n.face, n.pos.angle_to_point(n.last), 1. - exp(-dt * 8.))
		n.cough -= dt
		if n.cough <= 0.:
			n.cough = g.rng.randf_range(2.5, 4.5)
			say(n, ["LOST THEM!", "HOLD. HOLD!", "COME OUT OF THERE!"][g.rng.randi() % 3], "ffd88a")
		return
	if n.kind == "clerk" and n.home.distance_to(n.last) > 7.:
		go(n, n.home, 2., dt)
		return
	var to_pos: Vector2 = n.last if n.kind not in ["cop", "swat"] or n.seen_t < 6. else intel + Vector2.from_angle(n.seed * 5. + floorf(n.t / 5.)) * (1.2 + fmod(n.seed * 3., 2.2))
	if go(n, to_pos, 2.9 if n.seen_t < 9. else 2.1, dt) or n.stuck > 2.:
		n.face += sin(n.t * 2.4 + n.seed) * dt * 2.6
		n.stuck = 0.
		if n.kind in ["cop", "swat"] and n.t > 3. and n.seen_t > 5. and g.rng.randf() < dt * .5:
			# sweep the rooms rather than stand about
			var r: Dictionary = g.world.rooms[g.rng.randi() % g.world.rooms.size()]
			intel = r.rect.get_center() if g.rng.randf() < .6 else g.players[g.rng.randi() % g.players.size()].pos
			n.seen_t = 7.

# ---------------------------------------------------------------- getting hurt
func hurt(n: Dictionary, dmg: float, dir: Vector2, push: float, p: Dictionary, kind: String) -> void:
	if n.state == "gone":
		return
	n.vel = (n.vel + dir * push).limit_length(15.)
	if n.state == "dead":
		g.fx("blood", n.pos, dir, 2)
		return
	var unaware := not awake_to(n)
	var tough: bool = n.kind in ["cop", "swat"]
	if not p.is_empty():
		n.threat = p.slot
		n.last = p.pos
	match kind:
		"shove":
			g.sound("punch", n.pos, .8)
			if not upright(n):
				return
			if unaware and absf(angle_difference(n.face, dir.angle())) < 1.1:
				knock_out(n)
				g.sound("bodyfall", n.pos, .4)
				if n.kind in HARD or n.kind in ["clerk", "broker"]:
					g.ev("toast", ["OUT COLD. NOBODY HEARD.", "8fe08a"])
			else:
				stun(n)
		"bat":
			g.sound("crunch", n.pos, .9)
			g.fx("blood", n.pos, dir, 4)
			if tough and n.hp > 1.:
				n.hp -= 1.
				stun(n)
			else:
				knock_out(n)
		"thrown", "door":
			g.sound("hit1", n.pos, .9)
			stun(n)
		_:
			g.sound("hit%d" % g.rng.randi_range(0, 2), n.pos, .9)
			g.fx("blood", n.pos, dir, 4 + int(dmg * 3.))
			n.hp -= dmg
			if n.hp <= 0.:
				die(n, dir, kind)
			elif unaware or n.state == "startle":
				spook(n, p)
				if n.kind in HARD:
					set_state(n, "fight")
			elif not (n.kind in HARD) and n.state != "fight":
				set_state(n, "cower")

func stun(n: Dictionary) -> void:
	if n.state in ["out", "tied"]:
		return
	if n.state == "stun":
		knock_out(n)
		return
	disarm(n)
	set_state(n, "stun")
	g.sound("bodyfall", n.pos, .7)
	g.raise_heat(1)

func knock_out(n: Dictionary) -> void:
	if n.state in ["out", "tied"]:
		return
	g.tally.down += 1
	disarm(n)
	set_state(n, "out")
	drop_keys(n)

func die(n: Dictionary, dir: Vector2, kind: String) -> void:
	g.tally.kills += 1
	var bill := "cop" if n.kind in ["cop", "swat"] else ("armed" if n.kind in HARD or n.state == "fight" else "civ")
	g.tally.bill[bill] += 1
	if bill == "civ":
		g.tally.civ += 1
		if g.police_t > 6. and g.wave == 0:
			g.police_t = maxf(6., g.police_t - 8.)       # nobody takes their time over a murder
	g.ev("bill", [n.pos, "%s KILLED  -%d%%" % [{"cop": "OFFICER", "armed": "GUARD", "civ": "BYSTANDER"}[bill], int(D.BILL[bill][0] * 100.)]])
	disarm(n)
	set_state(n, "dead")
	n.bleed = .6
	drop_keys(n)
	g.sound("bodyfall", n.pos, .9)
	g.fx("pool", n.pos, dir, 1)
	if n.kind in ["cop", "swat"]:
		g.add_item("ammo", n.pos, 0.)
	if kind == "car":
		g.fx("blood", n.pos, dir, 14)

func disarm(n: Dictionary) -> void:
	if n.gun != "" and D.NPC_GUNS[n.gun].drop == "":
		n.gun = ""
	if n.gun != "" and (n.state == "fight" or n.kind in HARD):
		g.drop_weapon(D.NPC_GUNS[n.gun].drop, n.pos + Vector2(g.rng.randf_range(-.4, .4), .3), maxi(3, int(D.WEAPONS[D.NPC_GUNS[n.gun].drop].mag) / 2))
		if n.kind in HARD or n.kind in ["clerk", "broker"]:
			n.gun = ""

func drop_keys(n: Dictionary) -> void:
	if n.keys != "":
		g.add_item("key", n.pos, 0., Vector2(g.rng.randf_range(-1., 1.), 1.2), n.keys)
		n.keys = ""

# ---------------------------------------------------------------- police
func send_wave(w: int) -> void:
	var alive := list.filter(func(n): return n.kind in ["cop", "swat"] and upright(n)).size()
	var count := mini(2 + int(w / 2.) + mini(2, int(g.tally.civ)), 8 - alive)
	if g.net.is_coop():
		count += g.players.size() - 1
	if count <= 0:
		return
	var side := w % 2
	g.ev("cruiser", [w, side, w <= 2, count])
	g.ev("toast", ["POLICE. %s SIDE." % ["RIGHT", "LEFT"][side], "ff7a7a"])

func add_cruiser(w: int, side: int, parks: bool, count: int) -> void:
	var m: Array = g.world.marks.cops
	var s: Array = g.world.marks.copstop
	var left := side == 1
	var from: Array = m[0] if left else m[1]
	var to: Array = s[0] if left else s[1]
	if not parks:
		# the road is full by now: later waves come in on foot from the edge
		if not g.net.is_client():
			spawn_cops(Vector2(1.2 if left else g.world.size.x - 1.2, from[1] + .4), count, w)
		return
	cruisers.append({"pos": Vector2(from[0] - (3. if left else -2.), to[1]), "to": Vector2(to[0], to[1]), "flip": not left, "v": 13., "count": count, "wave": w, "done": false})

func move_cruiser(c: Dictionary, dt: float) -> void:
	if c.done:
		return
	var left: float = absf(c.to.x - c.pos.x)
	c.v = minf(c.v, maxf(1.5, sqrt(left * 2. * 13.)))
	var dx: float = minf(left, c.v * dt) * signf(c.to.x - c.pos.x)
	c.pos.x += dx
	var p: Dictionary = g.local()
	if c.v > 4. and Rect2(c.pos, Vector2(4.7, 1.9)).has_point(p.pos):
		g.hurt_me(2, Vector2(signf(dx), 0))
	if left < .05:
		c.done = true
		g.snd("skid", c.pos, .6)
		if not g.net.is_client():
			g.ev("addobj", ["cruiser", c.to, 1 if c.flip else 0])
			spawn_cops(c.to + Vector2(2.3, 0), c.count, c.wave)

func spawn_cops(at: Vector2, count: int, w: int) -> void:
	for k in count:
		var kind := "swat" if w >= 4 and k % 2 == 0 else "cop"
		var gun := "pistol"
		if kind == "swat":
			gun = "smg"
		elif w >= 2 and k == 0:
			gun = "shotgun"
		var pos: Vector2 = at + Vector2((k - (count - 1) * .5) * .9, -.55)
		ids += 1
		g.ev("cop", [ids, kind, g.world.push_out(pos), gun])
		ids -= 1 if by_id(ids).is_empty() else 0

func add_cop(id: int, kind: String, pos: Vector2, gun: String) -> void:
	cop_log.append([id, kind, pos, gun])
	ids = id - 1
	var n := add(kind, pos, -PI / 2., gun, "")
	set_state(n, "fight")
	n.last = intel
	n.seen_t = 1.

# ---------------------------------------------------------------- co-op
func pack() -> Array:
	return list.map(func(n): return [n.id, n.pos, n.face, n.act, n.state, int(n.crouch), n.gun, snappedf(n.aim_t, .05), snappedf(n.alert, .1), n.keys, n.calling, snappedf(n.call_p, .05)])

func unpack(a: Array) -> void:
	for e in a:
		var n := by_id(int(e[0]))
		if n.is_empty():
			continue
		n.net_pos = e[1]
		n.net_face = e[2]
		n.act = e[3]
		n.state = e[4]
		n.crouch = e[5] == 1
		n.gun = e[6]
		n.aim_t = e[7]
		n.alert = e[8]
		n.keys = e[9]
		n.calling = e[10] if e.size() > 10 else ""
		n.call_p = e[11] if e.size() > 11 else 0.
		n.seen_t = 0. if n.act == "aim" else 9.

extends RefCounted
# Police act on reports, not on what the simulation knows. A report brings a car to the scene;
# officers interview whoever called, check the footage if there is any, and search the last
# known spot. They chase someone who matches what they've been told, or who gives them a reason.
const L = preload("res://layout.gd")
const P = preload("res://people.gd")
const V = preload("res://cars.gd")

var g
var rng: RandomNumberGenerator
var pending := -1.               # seconds until a car arrives; < 0 when none is coming
var scene := Vector2.ZERO        # where the reported incident happened
var severity := 0
var known := {"outfits": [], "face": false, "mask": false, "car": -1}   # the description so far
var witnesses: Array = []        # people with a story to tell
var car = null
var officers: Array = []
var phase := ""                  # "", "respond", "on_scene", "leaving", "patrol"
var phase_t := 0.
var pursuit := false
var lost_t := 0.
var last_seen := Vector2.INF
var heat_t := 0.                 # time since the police last had anything; attention fades
var arrest := 0.
var shots_fired := false
var patrol_t := 0.
var log: Array = []

func _init(game) -> void:
	g = game
	rng = game.rng

# 0 calm · 1 police called · 2 they have a description · 3 pursuit
func level() -> int:
	if pursuit:
		return 3
	if pending >= 0. or phase in ["respond", "on_scene"]:
		return 2 if has_description() else 1
	if has_description() and heat_t < 150.:
		return 2
	return 0

func has_description() -> bool:
	return not known.outfits.is_empty() or known.car >= 0

func describe_known() -> String:
	var parts := []
	for o in known.outfits:
		parts.append(g.OUTFITS[o].name)
	if known.mask:
		parts.append("masked")
	elif known.face:
		parts.append("face seen")
	if known.car >= 0:
		parts.append("their car")
	return ", ".join(parts)

func learn(mem) -> void:
	if mem == null:
		return
	var o_id: int = mem.get("outfit", -1)
	if o_id >= 0 and not known.outfits.has(o_id):
		known.outfits.append(o_id)
	if mem.get("face", false):
		known.face = true
	if mem.get("mask", false):
		known.mask = true
	if mem.get("car", -1) >= 0:
		known.car = mem.car
	heat_t = 0.

func report(where: Vector2, sev: int, mem, who) -> void:
	scene = where
	severity = maxi(severity, sev)
	if who != null and not witnesses.has(who):
		witnesses.append(who)
	# What the caller says goes straight out over the radio.
	learn(mem)
	heat_t = 0.
	g.job_event("reported")
	if phase in ["respond", "on_scene"]:
		return
	if pending < 0.:
		pending = clampf(26. - sev * 5., 10., 24.)
		g.crew.notice("Someone's called the police. Maybe %ds." % int(pending))

func update(dt: float) -> void:
	heat_t += dt
	if pending >= 0.:
		pending -= dt
		if pending < 0.:
			dispatch()
	phase_t += dt
	match phase:
		"respond":
			drive_in(dt)
		"on_scene":
			if officers.all(func(o): return o.dead) and phase_t > 8.:
				phase = "leaving"
				phase_t = 0.
				car.siren = false
		"leaving":
			drive_off(dt)
		"patrol":
			drive_patrol(dt)
	for o in officers:
		if not o.dead:
			officer(o, dt)
	officers = officers.filter(func(o): return not o.dead)
	if phase == "" and has_description() and heat_t < 150.:
		patrol_t += dt
		if patrol_t > 55.:
			patrol_t = 0.
			start_patrol()
	if heat_t > 150. and level() == 0:
		known = {"outfits": [], "face": false, "mask": false, "car": -1}
		severity = 0
	if pursuit:
		update_pursuit(dt)

# ---------------------------------------------------------------- the car
func spawn_car(x: float, lane: float, ang: float) -> Dictionary:
	var c := V.make("police", Vector2(x, lane), ang, Color("e8e8ee"))
	c.ai = "police"
	c.lights = true
	c.lane = lane
	g.cars.append(c)
	return c

func dispatch() -> void:
	if car != null and not car.gone:
		car.gone = true
	var east := scene.x > 16.
	car = spawn_car(50. if east else -18., L.NEAR_LANE if east else L.FAR_LANE, PI if east else 0.)
	car.siren = true
	car.speed = 13.
	car.phase = "arrive"
	car.dir = -1 if east else 1
	phase = "respond"
	phase_t = 0.
	g.crew.notice("Cops pulling up out front!")
	g.job_event("police")

func drive_in(dt: float) -> void:
	var stop_x := clampf(scene.x, -10., 42.)
	var kerb_y := 16.1 if car.dir == -1 else 22.4
	var dist: float = (stop_x - car.pos.x) * car.dir
	var want := 13. if dist > 16. else maxf(1.2, dist * .85)
	car.speed = move_toward(car.speed, want if dist > .2 else 0., 9. * dt)
	car.brake = car.speed > want + .5
	var old: Vector2 = car.pos
	car.pos.x += car.dir * car.speed * dt
	car.pos.y = move_toward(car.pos.y, kerb_y if dist < 10. else car.lane, dt * minf(1.6, car.speed * .3))
	if car.speed > .1:
		car.ang = (car.pos - old).angle()
	if dist <= .25:
		car.speed = 0.
		car.phase = ""
		phase = "on_scene"
		phase_t = 0.
		var side := Vector2(0, -1.35 if car.dir == -1 else 1.35)
		for k in 2:
			var o: Dictionary = g.npcs.setup(P.make(P.look("26314f", "1a1414", ["c48a62", "e3b48f"][k], {"cap": Color("161b2e")}), car.pos + side + Vector2(k * 1.2 - .6, 0)))
			o.kind = "officer"
			o.spd = 1.6
			o.range = 12.
			o.role = "interview" if k == 0 else "search"
			o.state = "arrive"
			o.t = 0.
			o.search_t = 0.
			o.car_spot = car.pos + side
			g.people.append(o)
			officers.append(o)

func drive_off(dt: float) -> void:
	if car == null:
		phase = ""
		return
	car.speed = move_toward(car.speed, 11., 4. * dt)
	var old: Vector2 = car.pos
	car.pos.x += car.dir * car.speed * dt
	car.pos.y = move_toward(car.pos.y, car.lane, dt * minf(1.4, car.speed * .25))
	car.ang = (car.pos - old).angle() if car.speed > .1 else car.ang
	if car.pos.x < -20. or car.pos.x > 52.:
		car.gone = true
		car = null
		phase = ""
		severity = 0
		witnesses.clear()

func start_patrol() -> void:
	if car != null:
		return
	var east := rng.randf() < .5
	car = spawn_car(50. if east else -18., L.NEAR_LANE if east else L.FAR_LANE, PI if east else 0.)
	car.dir = -1 if east else 1
	car.speed = 5.
	phase = "patrol"
	phase_t = 0.

func _player_car(pl: Dictionary):
	var cid: int = int(pl.get("car_id", -1))
	if cid < 0:
		return null
	for c in g.cars:
		if not c.gone and c.id == cid:
			return c
	return null

func _player_pos(pl: Dictionary) -> Vector2:
	var c = _player_car(pl)
	return c.pos if c != null else pl.pos

func drive_patrol(dt: float) -> void:
	# A slow pass along the street. Any crew member can be recognised from the car.
	car.speed = move_toward(car.speed, 5., 3. * dt)
	car.pos.x += car.dir * car.speed * dt
	for pl in g.crew_players():
		if pl.get("downed", false):
			continue
		var c = _player_car(pl)
		if c != null:
			if car.pos.distance_to(c.pos) < 14. and c.id == known.car:
				start_pursuit(c.pos)
				car.siren = true
				break
		elif not pl.hidden and car.pos.distance_to(pl.pos) < 10. and g.sight.los(car.pos, pl.pos) and matches_player(pl) >= 1:
			start_pursuit(pl.pos)
			car.siren = true
			break
	if car.pos.x < -20. or car.pos.x > 52.:
		car.gone = true
		car = null
		phase = ""

# ---------------------------------------------------------------- officers
func seen_player(o: Dictionary):
	var best = null
	var best_d := 999.
	for pl in g.crew_players():
		if pl.get("downed", false):
			continue
		var c = _player_car(pl)
		var pos: Vector2 = c.pos if c != null else pl.pos
		if c == null and pl.hidden:
			continue
		if g.npcs.can_see(o, pos):
			var d: float = o.pos.distance_to(pos)
			if d < best_d:
				best_d = d
				best = pl
	return best

func can_see_player(o: Dictionary) -> bool:
	return seen_player(o) != null

# How well a player (or their car) fits what the police know, or gives them reason to stop them.
func matches_player(pl: Dictionary) -> int:
	var c = _player_car(pl)
	if c != null:
		return 2 if known.car >= 0 and c.id == known.car else 0
	var m := 0
	if known.outfits.has(pl.outfit):
		m += 1
	if pl.mask:
		m += 1
	if pl.aiming and pl.weapon != "":
		m += 2
	if pl.carry == "safe":
		m += 1
	return m

func matches() -> int:
	return matches_player(g.player)

func _site_of_scene() -> String:
	if L.PAWN.grow(4.).has_point(scene):
		return "pawn"
	if L.SHOP.grow(4.).has_point(scene):
		return "nite"
	return ""

func officer(o: Dictionary, dt: float) -> void:
	o.t += dt
	o.bubble_t = maxf(0., o.bubble_t - dt)
	if o.state == "down":
		g.npcs.update_down(o, dt)
		if o.state != "down":
			o.state = "search"
		return
	var target_pl = seen_player(o)
	var sees := target_pl != null
	o.sees = sees
	if sees:
		var tpos: Vector2 = _player_pos(target_pl)
		last_seen = tpos
		o.target_slot = int(target_pl.get("slot", 0))
		var m := matches_player(target_pl)
		if m >= 1 or shots_fired or (known.face and not target_pl.mask and o.pos.distance_to(tpos) < 4. and o.get("study", 0.) > 1.6):
			if not pursuit:
				start_pursuit(tpos)
			o.state = "chase"
		elif known.face and o.pos.distance_to(tpos) < 5.:
			o.study = o.get("study", 0.) + dt
			g.npcs.face_to(o, tpos, dt)
			if o.bubble_t <= 0. and o.study > .6:
				g.npcs.say(o, "HOLD ON...")
	match o.state:
		"arrive":
			o.state = o.role
			o.t = 0.
		"interview":
			var w = witnesses[0] if not witnesses.is_empty() else null
			var site := _site_of_scene()
			if w == null or w.dead:
				if site == "nite" and not g.clerk.dead:
					w = g.clerk
				elif site == "pawn" and g.broker != null and not g.broker.dead:
					w = g.broker
				elif L.APT.grow(3.).has_point(scene) and g.resident != null and not g.resident.dead:
					w = g.resident
				else:
					w = null
			if w == null:
				o.state = "footage" if site != "" else "search"
				return
			if o.pos.distance_to(w.pos) > 1.2:
				g.npcs.go(o, w.pos + (o.pos - w.pos).normalized())
				g.npcs.walk(o, dt, 1.7)
				o.t = 0.
				return
			o.speed_now = 0.
			o.act = "talk"
			o.act_t += dt
			g.npcs.face_to(o, w.pos, dt)
			w.state = "interviewed" if w.state in ["cower", "", "look"] else w.state
			g.npcs.face_to(w, o.pos, dt)
			if o.t > 6.:
				learn(w.mem)
				if w.mem != null:
					var o_id: int = w.mem.get("outfit", -1)
					if o_id >= 0:
						g.npcs.say(o, "COPY. " + g.OUTFITS[o_id].name.to_upper() + ".")
					elif w.mem.get("car", -1) >= 0:
						g.npcs.say(o, "COPY. WE HAVE THE CAR.")
				witnesses.erase(w)
				o.act = ""
				o.t = 0.
				if w == g.clerk or w == g.broker:
					w.state = ""
				o.state = "footage" if site != "" else "search"
		"footage":
			var site := _site_of_scene()
			var rec: Dictionary = {}
			for r in g.props.of("recorder"):
				if r.site == site:
					rec = r
					break
			if rec.is_empty():
				o.state = "search"
				return
			var spot: Vector2 = rec.pos + Vector2(-.4, .7)
			if o.pos.distance_to(spot) > .6:
				g.npcs.go(o, spot)
				g.npcs.walk(o, dt, 1.6)
				o.t = 0.
				return
			o.speed_now = 0.
			o.act = "reach"
			g.npcs.face_to(o, rec.pos, dt)
			if o.t > 5.:
				if rec.tape and not rec.evidence.is_empty():
					for e in rec.evidence:
						learn(e)
					g.npcs.say(o, "GOT THEM ON TAPE.")
				else:
					g.npcs.say(o, "TAPE'S GONE." if not rec.tape else "NOTHING ON TAPE.")
				o.act = ""
				o.state = "search"
				o.t = 0.
		"search":
			o.search_t += dt
			if o.search_t > 45.:
				o.state = "board"
				return
			var tgt: Vector2 = o.get("search_pt", Vector2.INF)
			if tgt == Vector2.INF or (o.path.is_empty() and o.t > 3.5):
				o.search_pt = g.sight.random_open_near(scene if last_seen == Vector2.INF else last_seen, 7., rng)
				g.npcs.go(o, o.search_pt)
				o.t = 0.
			if not g.npcs.walk(o, dt, 1.5):
				o.act = "torch" if g.sight.light_at(o.pos) < .6 else ""
			else:
				o.act = "torch" if g.sight.light_at(o.pos) < .6 else ""
				o.face += sin(o.t * 1.7) * dt
		"chase":
			chase(o, dt, target_pl)
		"board":
			o.act = ""
			if car == null:
				o.dead = true
				return
			if g.npcs.walk(o, dt, 1.6) or o.pos.distance_to(o.car_spot) < .6:
				o.dead = true
			elif o.path.is_empty():
				g.npcs.go(o, o.car_spot)

func chase(o: Dictionary, dt: float, target_pl) -> void:
	if not pursuit:
		o.state = "search"
		o.search_t = 0.
		return
	var sees := target_pl != null
	var target: Vector2 = _player_pos(target_pl) if sees else last_seen
	if o.bubble_t <= 0.:
		g.npcs.say(o, ["STOP! POLICE!", "HANDS WHERE I CAN SEE THEM!", "DON'T MOVE!"][rng.randi() % 3])
	if shots_fired and sees and o.pos.distance_to(target) < 11.:
		o.act = "aim"
		o.speed_now = 0.
		g.npcs.face_to(o, target, dt, 12.)
		o.fire_t = o.get("fire_t", 0.) + dt
		if o.fire_t > .9:
			o.fire_t = 0.
			g.npc_shoot(o, target)
		return
	o.act = ""
	o.repath = o.get("repath", 0.) - dt
	if o.repath <= 0.:
		o.repath = .4
		g.npcs.go(o, target)
	g.npcs.walk(o, dt, 4.4)
	if sees and not target_pl.hidden and o.pos.distance_to(target_pl.pos) < .85:
		arrest += dt * 1.25
		if arrest >= 1.:
			arrest = 0.
			if g.crew_players().size() > 1:
				g.damage_player(target_pl, 999)
				g.toast("%s was tackled by police! Revive them!" % String(target_pl.get("name", "CREW")))
			else:
				g.busted()
	elif not sees and o.pos.distance_to(last_seen) < .8:
		o.speed_now = 0.

func start_pursuit(where: Vector2) -> void:
	pursuit = true
	lost_t = 0.
	last_seen = where
	heat_t = 0.
	if phase == "" or phase == "patrol":
		scene = where
	for o in officers:
		if o.state != "down":
			o.state = "chase"
	g.crew.notice("They've spotted you! Break line of sight.")

func _any_crew_driving():
	for pl in g.crew_players():
		var c = _player_car(pl)
		if c != null:
			return c
	return null

func update_pursuit(dt: float) -> void:
	var anyone := false
	for o in officers:
		if o.sees:
			anyone = true
	var drv_car = _any_crew_driving()
	if car != null and not car.gone and car.get("chasing", false):
		var tgt: Vector2 = drv_car.pos if drv_car != null else g.player.pos
		if car.pos.distance_to(tgt) < 22. and g.sight.los(car.pos, tgt):
			anyone = true
			last_seen = tgt
	var near_any := false
	for o in officers:
		if o.sees:
			for pl in g.crew_players():
				if not pl.hidden and not pl.get("downed", false) and o.pos.distance_to(pl.pos) < .9:
					near_any = true
	if not near_any:
		arrest = maxf(0., arrest - dt * .5)
	if anyone:
		lost_t = 0.
		heat_t = 0.
	else:
		lost_t += dt
		if lost_t > 8.:
			pursuit = false
			arrest = 0.
			scene = last_seen
			for o in officers:
				if o.state == "chase":
					o.state = "search"
					o.search_t = 15.
			if car != null:
				car.chasing = false
			g.toast("You lost them. They'll search the area.")
	# A police car joins in when any crew member is driving.
	if drv_car != null and car != null and not car.gone and phase in ["patrol", "on_scene", "respond"]:
		if officers.is_empty() or phase == "patrol":
			car.chasing = true
	if car != null and car.get("chasing", false) and drv_car != null:
		car_chase(dt, drv_car)

func car_chase(dt: float, tgt_car: Dictionary) -> void:
	var tgt: Vector2 = tgt_car.pos
	var want: float = (tgt - car.pos).angle()
	var diff := wrapf(want - car.ang, -PI, PI)
	var throttle := 1. if absf(diff) < 1.2 else .3
	if car.pos.distance_to(tgt) < 6.:
		throttle = .4
	g.drive(car, throttle, clampf(diff * 2., -1., 1.), dt, 13.)
	car.siren = true

func reset() -> void:
	pending = -1.
	pursuit = false
	arrest = 0.
	shots_fired = false
	for o in officers:
		o.dead = true
	officers.clear()
	if car != null:
		car.gone = true
		car = null
	phase = ""
	witnesses.clear()

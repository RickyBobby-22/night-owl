extends RefCounted
# Everyone who isn't the player, the crew or the police: what they notice, how worried they get and
# what they do about it. Noticing an event is separate from knowing who did it: a witness only
# remembers a description (clothes, face, car) if they actually saw the player.
const L = preload("res://layout.gd")
const P = preload("res://people.gd")
const V = preload("res://cars.gd")

# Awareness ladder: unaware → curious → suspicious → alarmed.
const CURIOUS := .35
const SUSPICIOUS := .7

var g
var rng: RandomNumberGenerator
var tick := 0.
var delivery_t := 75.
var van = null
var driver = null

func _init(game) -> void:
	g = game
	rng = game.rng

func setup(p: Dictionary) -> Dictionary:
	p.merge({"aware": 0., "alarm": false, "alarm_t": 0., "react": "", "mem": null, "sees": false, "seen_t": 0.,
		"bubble": "", "bubble_t": 0., "call_t": 0., "threat_t": 9., "path": PackedVector2Array(), "goal": Vector2.INF,
		"last_seen": Vector2.INF, "invest": Vector2.INF, "hide_t": 0., "down_t": 0., "fov": deg_to_rad(120.),
		"range": 11., "reported": false, "home": p.pos, "routine_t": 0., "distracted": 0.}, false)
	if p.react == "":
		var r := rng.randf()
		p.react = "flee" if r < .45 else ("call" if r < .75 else "hide")
	return p

func say(p: Dictionary, text: String, t := 2.4) -> void:
	p.bubble = text
	p.bubble_t = t

func alarmed(p: Dictionary) -> bool:
	return p.get("alarm", false)

# ---------------------------------------------------------------- movement
func go(p: Dictionary, target: Vector2) -> void:
	if p.goal.distance_to(target) < .3 and not p.path.is_empty():
		return
	p.goal = target
	p.path = g.sight.path(p.pos, target)

# Follows the current path. Returns true on arrival.
func walk(p: Dictionary, dt: float, spd: float) -> bool:
	if p.path.is_empty():
		p.speed_now = 0.
		return p.goal == Vector2.INF or p.pos.distance_to(p.goal) < .35
	var tgt: Vector2 = p.path[0]
	var door: Dictionary = g.props.door_at(p.pos.lerp(tgt, .5) if p.pos.distance_to(tgt) < 1.2 else p.pos + (tgt - p.pos).normalized() * .6, .25)
	if not door.is_empty() and not door.open:
		if not g.props.pass_door(p, door):
			p.path = PackedVector2Array()
			p.speed_now = 0.
			return false
	if g.walk_to(p, tgt, dt, spd):
		p.path.remove_at(0)
		if p.path.is_empty():
			p.goal = Vector2.INF
			return true
	return false

func face_to(p: Dictionary, target: Vector2, dt: float, rate := 8.) -> void:
	p.face = lerp_angle(p.face, (target - p.pos).angle(), minf(1., dt * rate))

# ---------------------------------------------------------------- perception
func can_see(p: Dictionary, target: Vector2, cone := true) -> bool:
	var d: float = p.pos.distance_to(target)
	var rng_eff: float = p.range * (.45 + .55 * g.sight.light_at(target))
	if g.player.crouch and target == g.player.pos:
		rng_eff *= .7
	if d > rng_eff:
		return false
	if cone and d > 1.6:
		var fov: float = p.fov * (.45 if p.distracted > 0. else 1.)
		if absf(angle_difference(p.face, (target - p.pos).angle())) > fov / 2.:
			return false
	return g.sight.los(p.pos, target)

# Pick the nearest visible crew member (supports 1-4 players in co-op!).
func target_player(p: Dictionary) -> Dictionary:
	var best: Dictionary = g.player
	var best_d := 999.0
	for pl in g.crew_players():
		if pl.hidden or pl.get("downed", false):
			continue
		var d: float = p.pos.distance_to(pl.pos)
		if d < best_d:
			best_d = d
			best = pl
	return best

# How quickly this person grows suspicious of pl, per second, from what they can see.
func suspicion(p: Dictionary, pl: Dictionary) -> float:
	var r := 0.
	if pl.weapon in ["pistol", "shotgun"]:
		r += 2.8 if pl.aiming else 2.0
	elif pl.weapon == "bat":
		r += .7 if pl.aiming else .25
	if pl.mask:
		r += .55
	if pl.carry == "safe":
		r += .75
	elif pl.bag > 0. and p.kind in ["clerk", "tech", "broker", "guard"]:
		r += .10
	var staff_zone: bool = g.in_staff_zone(pl.pos)
	if staff_zone and p.kind == "clerk" and L.SHOP.has_point(pl.pos):
		r += .5
	if staff_zone and p.kind in ["broker", "guard"] and L.PAWN.has_point(pl.pos):
		r += .65
	if L.APT.has_point(pl.pos) and p.kind == "resident":
		r += 1.4
	if L.KIOSK_STAFF.has_point(pl.pos) and p.kind == "tech":
		r += .6
	var d: float = p.pos.distance_to(pl.pos)
	if pl.sprint and pl.speed_now > 3. and d < 5.:
		r += .1
	if pl.crouch and d < 6.:
		r += .12
	if p.kind == "clerk" and g.customer_t > 0.:
		r *= .5
	if p.distracted > 0.:
		r *= .35
	return r

# Is pl pointing a weapon at this person?
func threatened(p: Dictionary, pl: Dictionary) -> bool:
	if pl.hidden or pl.get("downed", false) or pl.weapon not in ["pistol", "shotgun", "bat"]:
		return false
	var d: float = p.pos.distance_to(pl.pos)
	var reach := 10. if pl.weapon in ["pistol", "shotgun"] else 2.8
	if d > reach:
		return false
	if absf(angle_difference(pl.face, (p.pos - pl.pos).angle())) > deg_to_rad(28. if d > 3. else 44.):
		return false
	return g.sight.los(pl.pos, p.pos, true)

func update(dt: float) -> void:
	tick += dt
	var perceive := tick >= .12
	var step := tick
	if perceive:
		tick = 0.
	for p in g.people:
		if p.dead or p == g.player or p.kind in ["crew", "officer"]:
			continue
		if p.kind == "cat":
			update_cat(p, dt)
			continue
		p.bubble_t = maxf(0., p.bubble_t - dt)
		p.distracted = maxf(0., p.distracted - dt)
		if p.state == "down":
			update_down(p, dt)
			continue
		if perceive and not p.hidden:
			perceive_player(p, step)
		behave(p, dt)
	update_delivery(dt)
	if perceive:
		update_cameras()

func perceive_player(p: Dictionary, dt: float) -> void:
	var pl: Dictionary = target_player(p)
	if pl.hidden or pl.get("downed", false):
		p.sees = false
		return
	var see := can_see(p, pl.pos)
	p.sees = see
	p.target_pl = pl
	if see:
		p.last_seen = pl.pos
		p.seen_t += dt
		if threatened(p, pl):
			p.threat_t = 0.
			if p.kind == "guard":
				if not p.alarm:
					alarm(p, 3, true)
				p.state = "fight"
				return
			if p.state != "comply":
				if not p.alarm:
					alarm(p, 2, true)
				comply(p)
			return
		var rate := suspicion(p, pl)
		if rate > 0.:
			p.aware = minf(p.aware + rate * dt, 1.2)
			if p.aware >= 1. and not p.alarm:
				alarm(p, 2 if rate > .6 else 1, true)
		elif not p.alarm:
			p.aware = maxf(0., p.aware - .06 * dt)
	elif not p.alarm:
		p.aware = maxf(0., p.aware - .1 * dt)
	p.threat_t += dt

# The player did something criminal at pos. Anyone who sees it becomes alarmed, and remembers
# the player (or their getaway car) only if actually in view.
func witness(pos: Vector2, severity: int) -> void:
	for p in g.people:
		if p.dead or p.hidden or p.kind in ["crew", "cat", "officer"] or p.state == "down":
			continue
		var close: bool = p.pos.distance_to(pos) < 3.5
		if not (can_see(p, pos, not close) or (close and g.sight.los(p.pos, pos))):
			continue
		var saw_player: bool = false
		var car_only: bool = false
		if g.driving:
			car_only = can_see(p, g.player_car().pos, false)
		else:
			saw_player = can_see(p, g.player.pos, false) and not g.player.hidden
		if not p.alarm:
			alarm(p, severity, saw_player)
			if car_only and p.mem == null:
				p.mem = {"outfit": -1, "face": false, "mask": false, "car": g.player_car().id}
		elif p.mem == null:
			if saw_player:
				p.mem = g.describe()
			elif car_only:
				p.mem = {"outfit": -1, "face": false, "mask": false, "car": g.player_car().id}

func hear(pos: Vector2, radius: float, kind: String) -> void:
	for p in g.people:
		if p.dead or p.hidden or p.kind in ["crew", "cat", "officer"] or p.state == "down":
			continue
		var d: float = p.pos.distance_to(pos)
		var r := radius if g.sight.los(p.pos, pos, true) else radius * .5
		if d > r:
			continue
		if kind == "gunshot":
			var saw: bool = can_see(p, g.player.pos, false)
			if not p.alarm:
				alarm(p, 3, saw)
				if p.state not in ["comply", "call"] and p.kind != "clerk":
					p.state = "flee"
					start_flee(p)
			continue
		if p.alarm:
			continue
		p.aware = maxf(p.aware, .45 if kind != "step" else p.aware + .15)
		p.invest = pos
		if p.kind in ["clerk", "tech", "driver"] and kind != "step" and p.state in ["", "routine"]:
			p.state = "investigate"
			p.routine_t = 0.
			say(p, "WHAT WAS THAT?")
			go(p, pos)
		elif p.state == "":
			p.state = "look"
			p.routine_t = 0.

func alarm(p: Dictionary, severity: int, saw_player: bool) -> void:
	p.alarm = true
	p.alarm_t = 0.
	p.aware = 1.
	p.severity = severity
	if saw_player:
		p.mem = g.describe()
	p.paying = false
	p.plan = []
	p.act = ""
	if p.kind in ["clerk", "broker"]:
		p.state = "alarmed"
		say(p, "WHOA!")
		return
	if p.kind == "guard":
		p.state = "fight"
		say(p, "SECURITY! FREEZE!")
		report(p)
		return
	match p.react:
		"flee":
			p.state = "flee"
			say(p, "AAH!")
			start_flee(p)
		"call":
			p.state = "call"
			p.call_t = 0.
			say(p, "I'M CALLING THE COPS!")
		_:
			p.state = "hide"
			p.hide_t = 0.
			say(p, "DON'T HURT ME!")

func comply(p: Dictionary) -> void:
	p.state = "comply"
	p.act = "hands_up"
	p.path = PackedVector2Array()
	p.plan = []
	p.speed_now = 0.
	say(p, ["OK OK!", "DON'T SHOOT!", "TAKE IT!"][rng.randi() % 3])

func start_flee(p: Dictionary) -> void:
	p.act = ""
	p.crouch = false
	var exits := [Vector2(-13.6, 15.2), Vector2(45.6, 15.2), Vector2(-13.6, 23.5), Vector2(45.6, 23.5)]
	if p.pos.y < 2.:
		exits = [Vector2(-13.6, .55), Vector2(45.6, .55)]
	var best: Vector2 = exits[0]
	var score := -INF
	for e in exits:
		var s: float = e.distance_to(g.player.pos) - e.distance_to(p.pos) * .6
		if s > score:
			score = s
			best = e
	go(p, best)

func report(p: Dictionary) -> void:
	if p.reported:
		return
	p.reported = true
	var where: Vector2 = p.last_seen if p.last_seen != Vector2.INF else p.pos
	g.police.report(where, p.get("severity", 1), p.mem, p)

# ---------------------------------------------------------------- behaviour
func behave(p: Dictionary, dt: float) -> void:
	p.alarm_t += dt
	match p.state:
		"comply":
			p.speed_now = 0.
			p.act = "hands_up"
			p.crouch = p.kind == "clerk" and false
			if p.sees:
				face_to(p, g.player.pos, dt)
			if p.threat_t > 3.:
				after_comply(p)
			return
		"flee":
			if walk(p, dt, 4.3):
				if not p.reported and (p.mem != null or p.get("severity", 1) >= 2):
					report(p)
				p.dead = true
			elif not p.reported and not p.sees and p.alarm_t > 4. and p.pos.distance_to(g.player.pos) > 9. and rng.randf() < dt * .4:
				p.state = "call"
				p.call_t = 0.
			return
		"call":
			p.speed_now = 0.
			p.act = "phone"
			if g.props.is_jammed(p.pos):
				if p.bubble_t <= 0.:
					say(p, "NO SIGNAL?!", 1.8)
				return
			p.call_t += dt
			if p.bubble_t <= 0.:
				say(p, "POLICE? ...", 1.5)
			if p.call_t > 4.5:
				report(p)
				p.act = ""
				p.state = "flee"
				start_flee(p)
			return
		"hide":
			p.speed_now = 0.
			p.crouch = true
			p.act = "hands_up"
			p.hide_t += dt
			if p.hide_t > 14. and not p.sees:
				p.crouch = false
				p.state = "flee"
				start_flee(p)
			return
		"evacuate":
			if walk(p, dt, 2.6):
				p.speed_now = 0.
				face_to(p, Vector2(10., 10.), dt, 3.)
				p.act = "phone" if p.kind == "customer" else ""
			if not g.fire_alarm and g.alarm_quiet > 12.:
				p.state = ""
				p.act = ""
				p.path = PackedVector2Array()
				if p.kind == "customer":
					p.plan = [{"to": Vector2(p.pos.x, 15.2)}, {"to": Vector2(47.5 if rng.randf() < .5 else -15.5, 15.2)}, {"despawn": true}]
			return
		"look":
			p.speed_now = 0.
			if p.invest != Vector2.INF:
				face_to(p, p.invest, dt, 6.)
			p.routine_t += dt
			if p.routine_t > 2.5:
				p.state = ""
			return
	if p.aware >= CURIOUS and not p.alarm and p.sees and p.kind != "clerk":
		face_to(p, g.player.pos, dt, 4.)
		if p.aware >= SUSPICIOUS and p.bubble_t <= 0. and rng.randf() < .02:
			say(p, ["...", "WHAT'S HE DOING?", "HM?"][rng.randi() % 3])
	match p.kind:
		"clerk":
			update_clerk(p, dt)
		"tech":
			update_tech(p, dt)
		"broker":
			update_broker(p, dt)
		"guard":
			update_guard(p, dt)
		"resident":
			update_resident(p, dt)
		"driver":
			pass
		_:
			if p.aware >= CURIOUS and p.sees and not p.alarm:
				p.speed_now = 0.
				return
			g.run_plan(p, dt)

func after_comply(p: Dictionary) -> void:
	p.act = ""
	if p.kind in ["clerk", "broker"]:
		var pwr: bool = g.power if p.kind == "clerk" else g.pawn_power
		p.state = "alarm_button" if pwr else "call_back"
		p.routine_t = 0.
		return
	p.state = "flee"
	start_flee(p)

func update_clerk(c: Dictionary, dt: float) -> void:
	var till: Dictionary = g.props.first("till")
	match c.state:
		"alarmed":
			# Shocked: freezes, then decides.
			c.speed_now = 0.
			c.act = "hands_up"
			if c.sees:
				face_to(c, g.player.pos, dt)
			if c.alarm_t > 1.6 and not c.sees:
				c.state = "alarm_button" if g.power else "call_back"
				c.routine_t = 0.
			elif c.alarm_t > 4.:
				c.state = "alarm_button" if g.power and c.pos.distance_to(L.CLERK_AT) < 2. else "call_back"
				c.routine_t = 0.
			return
		"alarm_button":
			c.act = ""
			c.crouch = true
			c.speed_now = 0.
			c.routine_t += dt
			if c.routine_t > 1.2:
				c.severity = maxi(c.get("severity", 1), 2)
				report(c)
				say(c, "...")
				c.state = "cower"
			return
		"call_back":
			c.crouch = false
			if c.pos.distance_to(Vector2(5.4, 5.2)) > .5:
				go(c, Vector2(5.4, 5.2))
				walk(c, dt, 3.6)
				return
			c.act = "phone"
			c.speed_now = 0.
			c.routine_t += dt
			if c.routine_t > 4.5:
				report(c)
				c.state = "cower"
			return
		"cower":
			c.crouch = true
			c.act = "hands_up" if c.sees else ""
			c.speed_now = 0.
			return
		"investigate":
			c.routine_t += dt
			if walk(c, dt, 1.6) or c.routine_t > 12.:
				c.speed_now = 0.
				c.act = "torch" if not g.power else ""
				if c.invest != Vector2.INF:
					face_to(c, c.invest, dt, 3.)
				if c.routine_t > 7.:
					c.state = ""
					c.act = ""
					c.aware = minf(c.aware, .3)
					c.path = PackedVector2Array()
			return
		"breaker":
			# Lights went out: the clerk goes out back to the breaker and flips it.
			c.routine_t += dt
			var spot := Vector2(2.4, 5.3)
			if c.pos.distance_to(spot) > .4:
				if c.path.is_empty():
					go(c, spot)
				walk(c, dt, 1.7)
				if c.routine_t > 25.:
					c.state = ""
				return
			c.speed_now = 0.
			face_to(c, Vector2(3.5, 5.3), dt)
			c.act = "reach"
			if c.routine_t > 2.5 and c.get("fix_t", 0.) == 0.:
				c.fix_t = c.routine_t
			if c.get("fix_t", 0.) > 0. and c.routine_t - c.fix_t > 1.8:
				c.fix_t = 0.
				c.act = ""
				g.set_power(true)
				say(c, "THERE.")
				c.state = "return"
				go(c, L.CLERK_AT)
			return
		"return":
			if walk(c, dt, 1.5) or c.path.is_empty():
				var door: Dictionary = g.props.first("door")
				if door.open and not door.forced:
					g.props.set_door(door, false)
					door.locked = true
				c.state = ""
			return
		"chat":
			c.distracted = 1.
			c.speed_now = 0.
			c.act = "talk" if fmod(c.alarm_t + c.routine_t, 6.) < 3. else ""
			c.act_t += dt
			face_to(c, g.dee.pos, dt)
			if c.pos.distance_to(L.CLERK_AT) > .3:
				go(c, L.CLERK_AT)
				walk(c, dt, 1.4)
			return
		"delivery":
			c.routine_t += dt
			var spot := Vector2(4.2, 4.1)
			if c.pos.distance_to(spot) > .4:
				if c.path.is_empty():
					go(c, spot)
				walk(c, dt, 1.4)
				return
			c.speed_now = 0.
			face_to(c, Vector2(3., 4.1), dt)
			var door: Dictionary = g.props.first("door")
			if not door.open:
				g.props.set_door(door, true)
			if driver == null or driver.dead or driver.state == "leaving":
				if not door.forced:
					g.props.set_door(door, false)
					door.locked = true
				c.state = "return"
				go(c, L.CLERK_AT)
			return
	if g.fire_alarm:
		return
	# Routine: serve, restock, tidy. Customers waiting or the player at the till bring the clerk over.
	if c.act in ["hands_up", "phone", "torch", "talk"]:
		c.act = ""
	c.crouch = false
	if not g.power and c.state == "" and g.power_off_t > 3.:
		c.state = "breaker"
		c.routine_t = 0.
		say(c, "WHAT THE...?")
		g.crew.notice("Clerk's heading out back to the breaker.")
		return
	if c.aware >= SUSPICIOUS and c.sees and g.in_staff_zone(g.player.pos):
		go(c, g.player.pos)
		walk(c, dt, 1.6)
		if c.bubble_t <= 0.:
			say(c, ["HEY! STAFF ONLY.", "YOU CAN'T BE BACK HERE.", "OUT. NOW."][rng.randi() % 3])
		return
	if c.aware >= CURIOUS and c.sees:
		face_to(c, g.player.pos, dt, 4.)
	var need: bool = g.people.any(func(q): return q.paying) or g.player.pos.distance_to(L.PAY_AT) < .9
	if need:
		c.plan = []
		if g.walk_to(c, L.CLERK_AT, dt, 1.4):
			c.speed_now = 0.
			if c.aware < CURIOUS:
				c.face = lerp_angle(c.face, PI / 2., minf(1., dt * 8.))
		c.serving = c.pos.distance_to(L.CLERK_AT) < .1
		return
	c.serving = false
	if c.plan.is_empty():
		match rng.randi() % 4:
			0, 1:
				c.plan = [{"to": L.CLERK_AT}, {"wait": rng.randf_range(3., 6.), "face": PI / 2.}]
			2:
				c.plan = [{"to": Vector2(15.25, 5.)}, {"to": Vector2(14.9, 3.65)}, {"wait": rng.randf_range(2., 4.), "face": -PI / 2., "act": "reach"}, {"to": Vector2(15.25, 5.)}]
			3:
				c.plan = [{"to": Vector2(17.4, 6.0)}, {"to": Vector2(17.6, 3.65)}, {"wait": rng.randf_range(2., 4.), "face": -PI / 2., "act": "reach"}, {"to": Vector2(17.4, 6.)}]
	c.spd = 1.2
	g.run_plan(c, dt)

func update_tech(t: Dictionary, dt: float) -> void:
	t.routine_t += dt
	var bench := Vector2(1.1, 8.5)
	match t.state:
		"investigate":
			if walk(t, dt, 1.5) or t.routine_t > 10.:
				t.speed_now = 0.
				if t.invest != Vector2.INF:
					face_to(t, t.invest, dt, 3.)
				if t.routine_t > 6.:
					t.state = "return"
					go(t, bench)
			return
		"smoke":
			# Smoke break in the alley; the kiosk door is left unlocked behind him.
			var spot := Vector2(2.1, .45)
			if t.pos.distance_to(spot) > .4:
				if t.path.is_empty():
					go(t, spot)
				walk(t, dt, 1.2)
				return
			t.speed_now = 0.
			t.act = "smoke"
			face_to(t, Vector2(8., .3), dt, 2.)
			if t.routine_t > 20.:
				t.act = ""
				t.state = "return"
				go(t, bench)
			return
		"return":
			if walk(t, dt, 1.2) or t.pos.distance_to(bench) < .4:
				t.state = ""
				t.routine_t = 0.
				var door: Dictionary = g.props.objs[1]
				if door.open and not door.forced:
					g.props.set_door(door, false)
				door.locked = not door.forced
			return
	if t.aware >= SUSPICIOUS and t.sees and L.KIOSK_STAFF.has_point(g.player.pos):
		face_to(t, g.player.pos, dt)
		if t.bubble_t <= 0.:
			say(t, "WE'RE CLOSED, PAL.")
		return
	if t.pos.distance_to(bench) > .3:
		g.walk_to(t, bench, dt, 1.2)
		return
	t.speed_now = 0.
	t.act = "reach" if fmod(t.routine_t, 9.) < 7. else ""
	t.face = lerp_angle(t.face, PI / 2. if t.act == "reach" else -PI / 2., minf(1., dt * 4.))
	g.sparks = maxf(0., g.sparks - dt)
	if t.act == "reach" and rng.randf() < dt * .7:
		g.sparks = .25
	if t.routine_t > t.get("break_at", 80.):
		t.state = "smoke"
		t.routine_t = 0.
		t.break_at = rng.randf_range(70., 110.)
		g.props.objs[1].locked = false
		g.crew.notice("Kiosk guy's stepping out for a smoke.")
		go(t, Vector2(2.1, .45))

func update_down(p: Dictionary, dt: float) -> void:
	p.speed_now = 0.
	p.act = "down"
	p.down_t -= dt
	if p.down_t <= 0.:
		p.act = ""
		p.state = "flee"
		p.alarm = true
		p.react = "flee"
		say(p, "UGH...")
		start_flee(p)

func knock_down(p: Dictionary, secs: float) -> void:
	p.state = "down"
	p.down_t = secs
	p.act = "down"
	p.path = PackedVector2Array()
	p.plan = []
	p.alarm = true
	p.mem = g.describe()
	p.crouch = false

func update_cat(c: Dictionary, dt: float) -> void:
	var pl: Dictionary = g.player
	if not pl.hidden and c.pos.distance_to(pl.pos) < 2. and c.state != "bolt":
		c.state = "bolt"
		var away: Vector2 = c.pos + (c.pos - pl.pos).normalized() * 5.
		away = Vector2(clampf(away.x, .6, 19.), clampf(away.y, -.5, 1.5))
		c.plan = [{"to": away}]
		c.spd = 4.5
	if c.plan.is_empty():
		c.state = ""
		c.spd = .9
		var spots := [Vector2(5., 1.), Vector2(12., 1.2), Vector2(1.5, 2.5), Vector2(2.4, 5.4), Vector2(17., .9), Vector2(19.6, 1.3), Vector2(9., .2)]
		c.plan = [{"to": spots[rng.randi() % spots.size()]}, {"wait": rng.randf_range(2., 6.), "face": rng.randf() * TAU}]
	g.run_plan(c, dt)

func update_broker(b: Dictionary, dt: float) -> void:
	match b.state:
		"alarmed":
			b.speed_now = 0.
			b.act = "hands_up"
			if b.alarm_t > 2.2:
				b.state = "alarm_button" if g.pawn_power else "call"
				b.routine_t = 0.
			return
		"alarm_button":
			b.crouch = true
			b.speed_now = 0.
			b.routine_t += dt
			if b.routine_t > 1.2:
				b.severity = 3
				report(b)
				say(b, "SECURITY!")
				b.state = "cower"
			return
		"cower":
			b.crouch = true
			b.act = "hands_up" if b.sees else ""
			b.speed_now = 0.
			return
	b.serving = b.pos.distance_to(L.PAWN_CLERK_AT) < .4
	if b.pos.distance_to(L.PAWN_CLERK_AT) > .3:
		g.walk_to(b, L.PAWN_CLERK_AT, dt, 1.3)
		return
	b.speed_now = 0.
	b.face = lerp_angle(b.face, PI, minf(1., dt * 6.))

func update_guard(gd: Dictionary, dt: float) -> void:
	var pl: Dictionary = gd.get("target_pl", g.player)
	match gd.state:
		"fight":
			if gd.sees and not pl.hidden and not pl.get("downed", false):
				gd.last_seen = pl.pos
				gd.act = "aim"
				gd.speed_now = 0.
				face_to(gd, pl.pos, dt, 12.)
				gd.fire_t = gd.get("fire_t", 0.) + dt
				if gd.fire_t > 1.1:
					gd.fire_t = 0.
					g.npc_shoot(gd, pl.pos)
			else:
				gd.act = "torch" if not g.pawn_power else ""
				if gd.last_seen != Vector2.INF and gd.pos.distance_to(gd.last_seen) > .6:
					go(gd, gd.last_seen)
					walk(gd, dt, 2.4)
				else:
					gd.routine_t += dt
					if gd.routine_t > 8.:
						gd.state = ""
						gd.alarm = false
						gd.act = ""
			return
		"investigate":
			gd.routine_t += dt
			if walk(gd, dt, 1.8) or gd.routine_t > 9.:
				gd.speed_now = 0.
				gd.act = "torch" if not g.pawn_power else ""
				if gd.routine_t > 5.:
					gd.state = ""
					gd.act = ""
			return
	# Normal patrol around Crown Pawn showroom & office
	gd.act = "torch" if not g.pawn_power else ""
	if gd.plan.is_empty():
		var pts := [Vector2(34.5, 11.8), Vector2(34.5, 7.0), Vector2(37.7, 9.6), Vector2(40.8, 12.2), Vector2(37.7, 6.8)]
		var pick: Vector2 = pts[rng.randi() % pts.size()]
		gd.plan = [{"to": pick}, {"wait": rng.randf_range(2.5, 5.0), "face": rng.randf() * TAU}]
	gd.spd = 1.25
	g.run_plan(gd, dt)

func update_resident(res: Dictionary, dt: float) -> void:
	res.routine_t += dt
	if res.plan.is_empty():
		match rng.randi() % 3:
			0, 1:
				res.plan = [{"to": Vector2(-4.7, 10.6)}, {"wait": rng.randf_range(6., 11.), "face": PI / 2.}]
			2:
				res.plan = [{"to": Vector2(-2.7, 9.2)}, {"wait": rng.randf_range(2.5, 4.5), "face": 0.}]
	res.spd = 1.05
	g.run_plan(res, dt)

# ---------------------------------------------------------------- cameras
# A camera is a witness that never panics and never forgets, unless jammed, broken, or power-cut.
func update_cameras() -> void:
	for cam in g.props.of("camera"):
		var pwr: bool = g.power if cam.site == "nite" else g.pawn_power
		var rec: Dictionary = g.props.by_site("recorder", cam.site)
		if not cam.alive or not pwr or not rec.tape or g.props.is_jammed(cam.pos):
			cam.sees = false
			continue
		cam.sees = false
		for pl in g.crew_players():
			if pl.hidden or pl.get("downed", false):
				continue
			var d: float = cam.pos.distance_to(pl.pos)
			if d > cam.range or absf(angle_difference(cam.ang, (pl.pos - cam.pos).angle())) > cam.fov / 2.:
				continue
			if g.sight.los(cam.pos, pl.pos):
				cam.sees = true
				if pl.mask or (pl.aiming and pl.weapon != "") or pl.carry == "safe" or g.in_staff_zone(pl.pos) or g.recent_crime < 2.:
					var desc := {"outfit": pl.outfit, "face": not pl.mask, "mask": pl.mask, "car": -1}
					if not rec.evidence.any(func(e): return e.outfit == desc.outfit and e.face == desc.face):
						rec.evidence.append(desc)

# ---------------------------------------------------------------- deliveries
# Every few minutes a van stops in the alley. The driver knocks, the clerk opens the back door and
# boxes go in: an open door and a witness out back.
func update_delivery(dt: float) -> void:
	if van == null:
		delivery_t -= dt
		if delivery_t <= 0. and g.clerk.state == "" and not g.clerk.alarm:
			delivery_t = rng.randf_range(150., 210.)
			van = V.make("van", Vector2(48., L.ALLEY_Y), PI, Color("d8d4c8"))
			van.ai = "scripted"
			van.phase = "in"
			van.lights = true
			van.label = "FRESH"
			g.cars.append(van)
			g.crew.notice("Delivery van coming down the alley.")
		return
	match van.phase:
		"in":
			van.speed = move_toward(van.speed, 4. if van.pos.x > 9. else 1.2, 3. * dt)
			van.pos.x -= van.speed * dt
			van.brake = van.pos.x < 9.
			if van.pos.x <= 6.8:
				van.phase = "parked"
				van.speed = 0.
				van.brake = false
				driver = setup(P.make(P.look("4a6a8a", "2a1c18", "c48a62", {"cap": Color("d8d4c8")}), Vector2(6.8, 1.55)))
				driver.kind = "driver"
				driver.state = "routine"
				driver.react = "flee"
				driver.spd = 1.3
				driver.trips = 0
				g.people.append(driver)
		"parked":
			if driver == null or driver.dead:
				van.phase = "out"
				return
			if driver.alarm and driver.state != "routine":
				pass
			else:
				drive_driver(dt)
		"out":
			van.speed = move_toward(van.speed, 5., 2. * dt)
			van.pos.x += van.speed * dt
			van.ang = 0.
			if van.pos.x > 49.:
				van.gone = true
				van = null
				driver = null

func drive_driver(dt: float) -> void:
	var d: Dictionary = driver
	if d.state != "routine":
		if d.state == "flee" or d.state == "call":
			van.phase = "out"
		return
	var door: Dictionary = g.props.first("door")
	var knock := Vector2(2.45, 4.05)
	var inside := Vector2(4.4, 3.95)
	var trips: int = d.trips
	if trips >= 3:
		if walk(d, dt, 1.4) or d.pos.distance_to(Vector2(6.8, 1.55)) < .5:
			d.dead = true
			van.phase = "out"
			d.state = "leaving"
		elif d.path.is_empty():
			go(d, Vector2(6.8, 1.55))
		return
	if not door.open:
		if d.pos.distance_to(knock) > .3:
			if d.path.is_empty():
				go(d, knock)
			walk(d, dt, 1.3)
			return
		d.speed_now = 0.
		face_to(d, Vector2(3., 4.05), dt)
		if g.clerk.state == "" or g.clerk.state == "delivery":
			if g.clerk.state == "":
				g.clerk.state = "delivery"
				g.clerk.routine_t = 0.
				say(d, "DELIVERY!")
		elif door.forced or not door.locked:
			g.props.set_door(door, true)
		return
	# Door open: carry a box in, come back for the next.
	var carrying: bool = d.act == "carry"
	var tgt := inside if carrying else Vector2(6.8, 1.55)
	if d.path.is_empty() or d.goal.distance_to(tgt) > .3:
		go(d, tgt)
	if walk(d, dt, 1.2):
		if carrying:
			d.act = ""
			d.trips += 1
		else:
			d.act = "carry"

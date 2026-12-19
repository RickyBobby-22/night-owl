extends RefCounted
# Street life from Pixel Block: walkers, shoppers, traffic both ways, the bus and its passengers.
const L = preload("res://layout.gd")
const P = preload("res://people.gd")
const V = preload("res://cars.gd")

var g
var rng: RandomNumberGenerator
var spawn_t := {"walker": .5, "east": .5, "west": 1.5, "bus": 20., "waiter": 1.}
var waiter = null

func _init(game) -> void:
	g = game
	rng = game.rng

func random_look(umbrella_chance: float) -> Dictionary:
	var coats := ["3d4a6b", "6b3d3d", "4a5d45", "5b4a6b", "2f3442", "7a6a52", "8a5a3a", "3e5f6f", "5a5a62", "6a4a5a"]
	var hairs := ["1a1414", "3a2618", "5a3a22", "8a6a40", "2a2a30", "b0a090", "6a2a1a"]
	var skins := ["e3b48f", "c48a62", "8d5a3c", "5c3a28", "f0c8a8"]
	var extra := {}
	if g.raining and rng.randf() < umbrella_chance:
		extra.umbrella = Color(["1f2733", "8c2a36", "2a5a6a", "3a3a3a", "6a4a8a", "c8c8d0", "2a4a3a"][rng.randi() % 7])
	elif rng.randf() < .3:
		extra.hood = true
	elif rng.randf() < .2:
		extra.cap = Color(["1c2230", "3a3a3a", "6a2a2a"][rng.randi() % 3])
	if rng.randf() < .3:
		extra.pants = Color(["3a3048", "2a3a4a", "4a3a2a", "1e1e26"][rng.randi() % 4])
	return P.look(coats[rng.randi() % coats.size()], hairs[rng.randi() % hairs.size()], skins[rng.randi() % skins.size()], extra)

func customer_plan(lane_y: float, exit_x: float, from_street := true) -> Array:
	var pl := []
	if from_street:
		pl += [{"to": Vector2(L.DOOR_OUT.x, lane_y)}, {"to": L.DOOR_OUT}, {"to": L.DOOR_IN}]
	match rng.randi() % 3:
		0:
			pl += [{"to": Vector2(12.6, 11.3)}, {"to": Vector2(12.6, 4.4)}, {"wait": rng.randf_range(2., 4.), "face": -PI / 2., "act": "reach"}, {"to": Vector2(12.6, 11.3)}]
		1:
			var y := rng.randf_range(6.8, 8.8)
			pl += [{"to": Vector2(9.25, 11.3)}, {"to": Vector2(9.25, y)}, {"wait": rng.randf_range(2., 4.), "face": PI if rng.randf() < .5 else 0., "act": "reach"}, {"to": Vector2(9.25, 11.3)}]
		2:
			pl += [{"to": Vector2(5.6, 11.3)}, {"to": Vector2(5.6, rng.randf_range(7., 9.5))}, {"wait": rng.randf_range(2., 4.), "face": PI, "act": "reach"}, {"to": Vector2(5.6, 11.3)}]
	pl += [{"to": Vector2(15.6, 11.3)}, {"queue": true}, {"to": L.PAY_AT}, {"pay": 2.6}, {"to": Vector2(15.6, 11.3)},
		{"to": L.DOOR_IN}, {"to": L.DOOR_OUT}, {"to": Vector2(L.DOOR_OUT.x, lane_y)}, {"to": Vector2(exit_x, lane_y)}, {"despawn": true}]
	return pl

func spawn_walker() -> void:
	var walkers: Array = g.people.filter(func(p): return p.kind == "walker")
	if walkers.size() > 18:
		return
	var lanes := [[14.7, 1], [16.15, -1], [23.6, 1], [24.4, -1]]
	var ln: Array = lanes[rng.randi() % 4]
	var dir: int = ln[1]
	var y: float = ln[0] + rng.randf_range(-.12, .12)
	var x0 := -15.5 if dir == 1 else 47.5
	var x1 := 47.5 if dir == 1 else -15.5
	var p: Dictionary = g.npcs.setup(P.make(random_look(.55), Vector2(x0, y)))
	p.spd = rng.randf_range(1.1, 1.5)
	p.face = 0. if dir == 1 else PI
	var roll := rng.randf()
	var customers: int = g.people.filter(func(q): return q.kind == "customer").size()
	if y < 17. and roll < .35 and customers < 2 and g.shop_open():
		p.kind = "customer"
		p.plan = customer_plan(y, x1)
	elif roll < .5:
		var zx := L.ZEBRA_X + rng.randf_range(-.9, .9)
		var near := y < 17.
		var kerb0 := 16.35 if near else 22.2
		var kerb1 := 22.2 if near else 16.35
		var y1 := 23.6 + rng.randf_range(0, .8) if near else 14.7 + rng.randf_range(0, 1.4)
		p.plan = [{"to": Vector2(zx, y)}, {"to": Vector2(zx, kerb0)}, {"cross": true}, {"to": Vector2(zx, kerb1)}, {"end_cross": true},
			{"to": Vector2(zx, y1)}, {"to": Vector2(x1, y1)}, {"despawn": true}]
	else:
		p.plan = [{"to": Vector2(x1, y)}, {"despawn": true}]
	g.people.append(p)

func spawn_traffic(dir: int, model := "") -> void:
	var y := L.FAR_LANE if dir == 1 else L.NEAR_LANE
	var x := -18. if dir == 1 else 50.
	for o in g.cars:
		if not o.gone and absf(o.pos.y - y) < 1.6 and absf(o.pos.x - x) < 9.:
			return
	if model == "":
		model = ["sedan", "sedan", "hatch", "hatch", "van", "coupe"][rng.randi() % 6]
	var cols := ["7a2f3a", "8a8a96", "3f5f4f", "b9a787", "34406a", "d8d8e0", "2a2a33", "5a3a5a", "6a7a8a"]
	var body := Color("2f7a78") if model == "bus" else Color(cols[rng.randi() % cols.size()])
	var car := V.make(model, Vector2(x, y), 0. if dir == 1 else PI, body)
	car.ai = "traffic"
	car.dir = dir
	car.lane = y
	car.cruise = 6. if model == "bus" else rng.randf_range(7.5, 10.5)
	car.speed = car.cruise
	car.lights = true
	g.cars.append(car)

func update(dt: float) -> void:
	for k in spawn_t.keys():
		spawn_t[k] -= dt
	if spawn_t.walker <= 0.:
		spawn_t.walker = rng.randf_range(1.6, 3.6)
		spawn_walker()
	if spawn_t.east <= 0.:
		spawn_t.east = rng.randf_range(3., 8.)
		spawn_traffic(1)
	if spawn_t.west <= 0.:
		spawn_t.west = rng.randf_range(3., 8.)
		spawn_traffic(-1)
	if spawn_t.bus <= 0.:
		spawn_t.bus = rng.randf_range(50., 70.)
		spawn_traffic(1, "bus")
	if (waiter == null or waiter.dead) and spawn_t.waiter <= 0.:
		waiter = g.npcs.setup(P.make(random_look(.6), Vector2(28.1, 23.05)))
		waiter.face = -PI / 2.
		waiter.state = "bus_wait"
		g.people.append(waiter)
	elif waiter != null and not waiter.dead:
		spawn_t.waiter = rng.randf_range(8., 16.)
	for car in g.cars:
		if not car.gone and car.ai == "traffic":
			drive(car, dt)

func crossing_active() -> bool:
	for p in g.people:
		if p.state == "cross" or p.state == "wait_cross":
			return true
	return false

func traffic_clear() -> bool:
	for car in g.cars:
		if car.gone or absf(car.pos.y - 19.4) > 3.:
			continue
		if absf(car.pos.x - L.ZEBRA_X) < car.len / 2. + 1.7:
			return false
		var dir: float = car.dir if car.dir != 0 else signf(cos(car.ang))
		var dist: float = (L.ZEBRA_X - car.pos.x) * dir
		if dist > 0. and dist < 13. and absf(car.speed) > 1.5:
			return false
	return true

func oncoming_clear(car: Dictionary) -> bool:
	for o in g.cars:
		if o.gone or o == car or o.dir == car.dir or o.ai != "traffic":
			continue
		var ahead: float = (o.pos.x - car.pos.x) * car.dir
		if ahead > -6. and ahead < 30.:
			return false
	return true

func drive(car: Dictionary, dt: float) -> void:
	var dir: int = car.dir
	var want: float = car.cruise
	var yielding := false
	for o in g.cars:
		if o != car and o.siren and not o.gone and (o.phase == "arrive" or o.get("chasing", false)):
			var behind: float = (car.pos.x - o.pos.x) * dir
			if behind > 0. and behind < 30. and absf(o.pos.y - car.pos.y) < 2.4:
				yielding = true
	var target_y: float = car.lane + car.yoff
	if yielding:
		target_y = car.lane + (-.95 if dir == -1 else .95)
	var gap := 99.
	for o in g.cars:
		if o == car or o.gone:
			continue
		var dx: float = (o.pos.x - car.pos.x) * dir
		if dx <= 0.:
			continue
		if absf(o.pos.y - car.pos.y) > (o.wid + car.wid) / 2. + .05:
			continue
		if o.ai != "traffic" and absf(o.speed) < .5 and dx < 16. and not yielding and oncoming_clear(car):
			car.yoff = 1.1 if dir == -1 else -1.1
			car.swerve_t = 1.5
		gap = minf(gap, dx - (o.len + car.len) / 2.)
	var walkers: Array = g.people.duplicate()
	for pl in g.crew_players():
		if not pl.hidden and not walkers.has(pl):
			walkers.append(pl)
	for p in walkers:
		if p.hidden or p.pos.y < 16.6 or p.pos.y > 22.1:
			continue
		var dx: float = (p.pos.x - car.pos.x) * dir
		if dx > 0. and absf(p.pos.y - car.pos.y) < car.wid / 2. + .7:
			gap = minf(gap, dx - car.len / 2. - .6)
	if crossing_active():
		var to_line: float = (L.ZEBRA_X - car.pos.x) * dir - car.len / 2. - 1.9
		if to_line > -.6:
			gap = minf(gap, to_line + 1.)
	if car.model == "bus" and not car.served:
		var to_stop: float = L.BUS_STOP.x - car.pos.x
		if to_stop < 10.:
			want = minf(want, maxf(0., to_stop) * .8)
			if to_stop < .4:
				car.dwell += dt
				if car.dwell > .6 and waiter != null and not waiter.dead and waiter.state == "bus_wait":
					waiter.state = "boarding"
					waiter.plan = [{"to": Vector2(car.pos.x + 4.4, 22.3)}, {"despawn": true}]
					waiter.spd = 1.4
				if car.dwell > .8 and car.dwell - dt <= .8:
					var off: Dictionary = g.npcs.setup(P.make(random_look(.5), Vector2(car.pos.x + 4.4, 22.3)))
					off.plan = [{"to": Vector2(car.pos.x + 4.4, 23.7)}, {"to": Vector2(-15.5, 23.7)}, {"despawn": true}]
					g.people.append(off)
				if car.dwell > 5.:
					car.served = true
	if gap < 9.:
		want = minf(want, car.cruise * clampf((gap - 1.2) / 7., 0., 1.))
	if yielding:
		want = minf(want, 0. if absf(car.pos.y - target_y) < .15 else 3.)
	car.swerve_t -= dt
	if car.swerve_t <= 0.:
		car.yoff = 0.
	car.brake = want < car.speed - .3
	car.speed = move_toward(car.speed, want, (10. if car.brake else 3.) * dt)
	var old_y: float = car.pos.y
	car.pos.y = move_toward(car.pos.y, target_y, dt * car.speed * .22)
	car.pos.x += dir * car.speed * dt
	var vy: float = (car.pos.y - old_y) / maxf(dt, 1e-4)
	car.ang = atan2(vy, dir * maxf(car.speed, .5))

extends RefCounted
# Dee, the crewmate. A stand-in for a co-op friend: she keeps watch and texts what she sees, can keep
# the clerk talking, and drives the car round for a pickup. Orders come from the phone's Crew app.
const L = preload("res://layout.gd")

var g
var mode := "wait"        # wait · distract · pickup · ride
var t := 0.
var route: Array = []
var pickup_at := Vector2.ZERO
var honk_t := 0.
var noticed := {}

func _init(game) -> void:
	g = game

# Lookout messages: each kind once every so often, so the phone isn't spammed.
func notice(text: String) -> void:
	if noticed.get(text, -99.) > g.time - 25.:
		return
	noticed[text] = g.time
	g.message("DEE", text)

func order(what: String) -> void:
	var d: Dictionary = g.dee
	match what:
		"distract":
			if g.clerk.alarm or not g.shop_open():
				g.message("DEE", "Not now, the clerk's spooked.")
				return
			leave_car()
			mode = "distract"
			t = 0.
			d.path = PackedVector2Array()
			g.message("DEE", "On it. I'll keep the clerk busy.")
		"pickup":
			mode = "pickup"
			t = 0.
			plan_pickup()
			g.message("DEE", "Bringing the car round.")
		"wait":
			mode = "wait"
			t = 0.
			if g.dee.riding == null:
				d.path = PackedVector2Array()
			g.message("DEE", "Back at the car.")

func car() -> Dictionary:
	return g.getaway

func update(dt: float) -> void:
	var d: Dictionary = g.dee
	t += dt
	d.bubble_t = maxf(0., d.bubble_t - dt)
	if d.riding != null:
		d.pos = d.riding.pos
		if mode == "pickup":
			drive_route(dt)
		return
	match mode:
		"wait":
			idle_by_car(d, dt)
		"distract":
			distract(d, dt)
		"pickup":
			var c := car()
			var door: Vector2 = c.pos - Vector2.from_angle(c.ang).orthogonal() * 1.3
			if d.pos.distance_to(door) > .5 and t < 12.:
				g.npcs.go(d, door)
				g.npcs.walk(d, dt, 4.)
			else:
				d.riding = c
				d.hidden = true
				c.lights = true
				c.ai = "crew"
	watch()

func idle_by_car(d: Dictionary, dt: float) -> void:
	var c := car()
	var h := Vector2.from_angle(c.ang)
	var spot: Vector2 = c.pos + h.orthogonal() * 1.45 + h * 2.55
	if d.pos.distance_to(spot) > .4:
		if d.path.is_empty() or d.goal.distance_to(spot) > .5:
			g.npcs.go(d, spot)
		g.npcs.walk(d, dt, 1.4 if d.pos.distance_to(spot) < 6. else 3.)
		return
	d.speed_now = 0.
	d.act = "phone" if fmod(t, 14.) < 7. else ""
	d.face = lerp_angle(d.face, (L.DOOR_OUT - d.pos).angle(), minf(1., dt * 3.))

func distract(d: Dictionary, dt: float) -> void:
	var spot := L.PAY_AT
	var clerk: Dictionary = g.clerk
	if t > 45. or clerk.alarm or g.fire_alarm:
		if clerk.state == "chat":
			clerk.state = ""
		mode = "wait"
		g.message("DEE", "That's all the small talk I've got.")
		return
	if d.pos.distance_to(spot) > .4:
		if d.path.is_empty():
			g.npcs.go(d, spot)
		g.npcs.walk(d, dt, 1.5)
		return
	d.speed_now = 0.
	d.act = "talk"
	d.act_t += dt
	d.face = lerp_angle(d.face, -PI / 2., minf(1., dt * 6.))
	if clerk.state == "":
		clerk.state = "chat"
		clerk.routine_t = 0.
	if d.bubble_t <= 0. and fmod(t, 7.) < .1:
		g.npcs.say(d, ["SO, ABOUT THESE LOTTO TICKETS...", "YOU GOT ANY OF THE BLUE ONES?", "LONG SHIFT, HUH?", "MY COUSIN WORKED HERE ONCE."][int(t / 7.) % 4], 3.)

func leave_car() -> void:
	var d: Dictionary = g.dee
	if d.riding == null:
		return
	var c: Dictionary = d.riding
	d.riding = null
	d.hidden = false
	d.pos = g.resolve(c.pos - Vector2.from_angle(c.ang).orthogonal() * 1.4, .28)
	if not g.driving:
		c.ai = "parked"
		c.speed = 0.

# Pick the alley or the street, whichever puts the car closer to the player, and plan the drive.
func plan_pickup() -> void:
	var p: Vector2 = g.player.pos
	var c := car()
	var alley := p.y < 8. and p.x < 32.
	route = []
	var start: Vector2 = c.pos
	# Out of the bay first if parked in the lot; if already on the street, drive straight there.
	var in_lot: bool = L.LOT.has_point(start)
	if in_lot and start.y < 10.5:
		route += [start + Vector2(0, 3.2)]
		if alley:
			route += [Vector2(22.8, 10.6), Vector2(22.4, 5.5), Vector2(23.6, 1.6)]
	if alley:
		pickup_at = Vector2(clampf(p.x + 1.5, -12., 44.), L.ALLEY_Y)
		if pickup_at.x < 22.:
			route += [Vector2(21., L.ALLEY_Y), pickup_at]
		else:
			route += [pickup_at]
	else:
		pickup_at = Vector2(clampf(p.x, -11., 44.), L.NEAR_LANE)
		if in_lot:
			route += [Vector2(26.1, 13.0), Vector2(26.1, 16.4), Vector2(23.5, L.NEAR_LANE), pickup_at]
			if pickup_at.x > 25.:
				route = [start + Vector2(0, 3.2), Vector2(26.1, 13.0), Vector2(26.1, 16.4), Vector2(27.8, L.NEAR_LANE + .6), pickup_at]
		else:
			route += [Vector2(start.x, L.NEAR_LANE), pickup_at]

func drive_route(dt: float) -> void:
	var c := car()
	if route.is_empty():
		c.speed = move_toward(c.speed, 0., 10. * dt)
		c.brake = true
		honk_t -= dt
		if honk_t <= 0. and c.pos.distance_to(g.player.pos) > 3.:
			honk_t = 6.
			g.sfx.play("horn", c.pos, .8)
			g.npcs.say(g.dee, "BEEP BEEP!", 1.5)
			g.noise(c.pos, 9., "step", false)
		return
	var tgt: Vector2 = route[0]
	if c.pos.distance_to(tgt) < (1.6 if route.size() > 1 else .9):
		route.pop_front()
		if route.is_empty():
			notice("I'm here. Get in!")
		return
	var want: float = (tgt - c.pos).angle()
	var diff := wrapf(want - c.ang, -PI, PI)
	var rev: bool = absf(diff) > 2.2 and c.pos.distance_to(tgt) < 5.
	var cap := 5. if route.size() > 1 else 3.5
	var throttle := 0.
	if rev:
		throttle = -.6
		diff = -wrapf(want + PI - c.ang, -PI, PI)
	elif c.speed < cap:
		throttle = 1. if absf(diff) < .7 else .45
	g.drive(c, throttle, clampf(diff * 2.4, -1., 1.), dt, 9.)
	if t > 40.:
		route.clear()

func watch() -> void:
	# The lookout notices what a friend on the corner would notice.
	for p in g.people:
		if p.state == "call" and p.get("call_t", 0.) < .2:
			notice("Someone's on the phone, might be calling it in.")
		if p.kind == "clerk" and p.state == "alarm_button":
			notice("The clerk's going for the alarm button!")

func player_got_in() -> void:
	mode = "ride"
	route.clear()

func player_got_out() -> void:
	mode = "wait"
	leave_car()

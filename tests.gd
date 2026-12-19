extends Node
# Plays the game with no window: every route is walked by a bot through the same code the keys use.
var g
var mode := ""
var passed := 0
var failed := 0
const DT := 1. / 60.

func _ready() -> void:
	if mode == "--test":
		g.set_physics_process(false)
		run.call_deferred()
	else:
		lan.call_deferred()

func ok(what: String, cond: bool, note := "") -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("[FAIL] ", what, "  ", note)

# ---------------------------------------------------------------- driving
func fresh(map: String, quiet := false) -> Dictionary:
	g.enter(map)
	g.rng.seed = 7
	if quiet:
		for n in g.npcs.list:
			n.state = "gone"
	g.bot = {"mv": Vector2.ZERO, "aim": g.local().pos + Vector2(0, -1)}
	return g.local()

func run_for(s: float) -> void:
	for i in int(s / DT):
		g.step(DT)

func put(p: Dictionary, pos: Vector2) -> void:
	p.pos = pos
	p.prev = pos
	p.vel = Vector2.ZERO

func walk(to: Vector2, secs := 14., sprint := false) -> bool:
	var p: Dictionary = g.local()
	var path: PackedVector2Array = g.world.path(p.pos, to)
	path.append(to)
	var i := 0
	var left := secs
	while left > 0. and i < path.size():
		left -= DT
		var d: Vector2 = path[i] - p.pos
		if d.length() < .18:
			i += 1
			continue
		g.bot = {"mv": d.normalized(), "aim": p.pos + d.normalized() * 2., "sprint": sprint}
		g.step(DT)
	g.bot = {"mv": Vector2.ZERO, "aim": p.pos + p.aim}
	return p.pos.distance_to(to) < .6

func hold(id: String, secs: float, key := "use") -> bool:
	# press and hold until the named option fires
	var p: Dictionary = g.local()
	g.bot.mv = Vector2.ZERO
	g.step(DT)
	var found := false
	if not g.uses.target.is_empty():
		for k in g.uses.target.opts.size():
			if g.uses.target.opts[k][0] == id:
				found = true
				key = "use" if k == 0 else "alt"
	if not found:
		print("   no option ", id, " at ", p.pos, " got ", g.uses.target)
		return false
	g.bot[key] = true
	g.bot[key + "_p"] = true
	g.step(DT)
	g.bot.erase(key + "_p")
	run_for(secs)
	g.bot.erase(key)
	g.step(DT)
	return true

# Plays any hands-on minigame through the same inputs a player uses.
func play_mg(id: String, secs := 24.) -> bool:
	var p: Dictionary = g.local()
	g.bot.mv = Vector2.ZERO
	g.step(DT)
	var key := ""
	if not g.uses.target.is_empty():
		for k in g.uses.target.opts.size():
			if g.uses.target.opts[k][0] == id:
				key = "use" if k == 0 else "alt"
	if key == "":
		print("   no minigame option ", id, " at ", p.pos, " got ", g.uses.target)
		return false
	g.bot[key] = true
	g.bot[key + "_p"] = true
	g.step(DT)
	g.bot.erase(key)
	g.bot.erase(key + "_p")
	if g.uses.game == null:
		return true
	var steps := int(secs / DT)
	for _i in steps:
		var mg = g.uses.game
		if mg == null:
			return true
		var inp := {"mv": Vector2.ZERO, "aim": p.pos + p.aim, "press": false, "hold": false, "dir": Vector2.ZERO}
		match mg.kind:
			"pick":
				if mg.lock <= 0. and absf(mg.pos - mg.zone) < mg.half * .65:
					inp.press = true
			"dial":
				var diff: float = fposmod(mg.want - mg.val + 50., 100.) - 50.
				if absf(diff) <= 1.8 and mg.lock <= 0.:
					inp.press = true
				else:
					inp.mv.x = signf(diff)
			"drill":
				inp.hold = mg.lock <= 0. and mg.heat < .78
			"grind":
				inp.hold = mg.lock <= 0.
				if absf(mg.x) > .10:
					inp.mv.x = -signf(mg.x)
			"cut":
				inp.dir = Vector2.from_angle(mg.a - PI / 2. + .42)
			"wires":
				if mg.ready and mg.lock <= 0. and mg.at < mg.seq.size():
					inp.mv = Vector2.from_angle(int(mg.seq[mg.at]) * PI / 2.)
			"prise":
				if mg.lock <= 0.:
					if not mg.armed:
						inp.press = true
						inp.hold = true
					elif mg.pos < mg.zone:
						inp.hold = true
		g.bot = inp
		g.step(DT)
	g.bot = {"mv": Vector2.ZERO, "aim": p.pos + p.aim}
	return g.uses.game == null

func face(at: Vector2) -> void:
	g.bot.aim = at

func find_obj(k: String, nth := 0) -> int:
	for i in g.world.objs.size():
		if g.world.objs[i].base == k and not g.world.objs[i].gone:
			if nth == 0:
				return i
			nth -= 1
	return -1

func near(k: String, side := Vector2(0, 1), nth := 0) -> Vector2:
	var o: Dictionary = g.world.objs[find_obj(k, nth)]
	var c: Vector2 = g.world.ocentre(o)
	return c + side * (Vector2(o.w, o.d) * .5 + Vector2(.42, .42))

func npc(kind: String) -> Dictionary:
	for n in g.npcs.list:
		if n.kind == kind:
			return n
	return {}

# ---------------------------------------------------------------- the checks
# --part=2/3 runs every third test starting at the second, so three processes share the suite.
func run() -> void:
	var part := [1, 1]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			var q := a.trim_prefix("--part=").split("/")
			part = [int(q[0]), int(q[1])]
	var all := [t_maps, t_reach, t_movement, t_guns, t_melee, t_doors, t_nite_quiet, t_nite_holdup, t_nite_tools, t_nite_safe_carry, t_nite_ram, t_nite_phone, t_nite_fire, t_nite_police, t_pawn_buzz, t_pawn_smash, t_pawn_power, t_pawn_vault, t_pawn_truck, t_people, t_death, t_payout, t_den_stations, t_packets, t_new_features, t_long_run]
	for i in all.size():
		if i % part[1] == part[0] - 1:
			all[i].call()
	print("[TEST %d/%d] %d passed, %d failed, %.1f s" % [part[0], part[1], passed, failed, Time.get_ticks_msec() / 1000.])
	get_tree().quit(1 if failed > 0 else 0)

func t_maps() -> void:
	for m in ["nite", "pawn", "den"]:
		var p := fresh(m)
		var w = g.world
		for n in g.npcs.list:
			ok("%s: %s stands somewhere free" % [m, n.kind], w.free_spot(n.pos, .2), str(n.pos))
		for k in ["spawn", "browse", "staff", "beat", "till", "phone", "post"]:
			for a in w.marks.get(k, []):
				ok("%s mark %s is walkable" % [m, k], w.free_spot(Vector2(a[0], a[1]), .22), str(a))
		ok(m + " spawn", w.free_spot(p.pos))
		# furniture must not sit inside walls or each other
		for i in w.objs.size():
			var a: Dictionary = w.objs[i]
			if not a.solid:
				continue
			var ra: Rect2 = w.orect(a).grow(-.1)
			for wl in w.walls:
				ok("%s: %s is clear of walls" % [m, a.k], not ra.intersects(wl.rect), "%s %s" % [a.pos, wl.rect])
			for d in w.doors:
				ok("%s: %s is clear of the %s" % [m, a.k, d.name], not ra.intersects(d.rect.grow(.2)), str(a.pos))
			for j in range(i + 1, w.objs.size()):
				var b: Dictionary = w.objs[j]
				if b.solid and not (a.k.contains("counter") and b.k.contains("counter")):
					ok("%s: %s and %s don't overlap" % [m, a.k, b.k], not ra.intersects(w.orect(b).grow(-.1)), "%s %s" % [a.pos, b.pos])

func t_reach() -> void:
	# from the street, with every door open to you, everything worth using can be walked up to
	for m in ["nite", "pawn", "den"]:
		var p := fresh(m, true)
		for d in g.world.doors:
			if d.lock != "never":
				d.locked = false
		g.world.refresh()
		for i in g.world.objs.size():
			var o: Dictionary = g.world.objs[i]
			p.keys = {}
			var opts: Array = g.uses.options(p, "obj", i)
			if opts.is_empty():
				continue
			var hit := false
			var rc: Rect2 = Rect2(o.pos, Vector2(o.w, o.d))
			for k in 24:
				var dir := Vector2.from_angle(k * TAU / 24.)
				var q: Vector2 = rc.get_center() + dir * (Vector2(o.w, o.d).length() * .5 + .45)
				if not g.world.free_spot(q, .25) or q.distance_to(q.clamp(rc.position, rc.end)) > 1.1:
					continue
				var path: PackedVector2Array = g.world.path(p.pos, q)
				if path.size() > 0 and path[-1].distance_to(q) < .6 and g.world.los(path[-1], q, false, true):
					hit = true
					break
			if o.k != "gunrack":
				ok("%s: can walk up to the %s" % [m, o.k], hit, str(o.pos))

func t_movement() -> void:
	var p := fresh("nite", true)
	put(p, Vector2(14, 16.2))
	g.bot = {"mv": Vector2(1, 0), "aim": p.pos + Vector2(5, 0)}
	run_for(.5)
	ok("walk speed", absf(p.speed_now - 3.05) < .15, str(p.speed_now))
	g.bot.sprint = true
	run_for(.4)
	ok("sprint speed", absf(p.speed_now - 5.45) < .25, str(p.speed_now))
	put(p, Vector2(13.1, 17.1))
	g.bot = {"mv": Vector2(0, 1), "aim": p.pos + Vector2(0, 4)}
	run_for(1.)
	ok("glass holds a walker", p.pos.y < 18., str(p.pos))
	g.bot.dive = true
	g.step(DT)
	g.bot.dive = false
	run_for(.8)
	ok("diving goes through the window", p.pos.y > 18.5, str(p.pos))
	ok("window way", g.ways.has("window"))
	put(p, Vector2(18.2, 9.45))
	g.bot = {"mv": Vector2(0, -1), "aim": p.pos + Vector2(0, -3), "dive": true}
	g.step(DT)
	g.bot.dive = false
	run_for(.5)
	ok("vaulted the counter", p.pos.y < 8.3, str(p.pos))
	put(p, Vector2(18, 20.))
	p.bag_w = 40.
	g.bot = {"mv": Vector2(1, 0), "aim": p.pos + Vector2(5, 0)}
	run_for(.5)
	ok("a heavy bag slows you", p.speed_now < 2.6, str(p.speed_now))

func t_guns() -> void:
	var p := fresh("nite", true)
	p.own = ["pistol", "silent", "revolver", "smg", "shotgun", "bat"]
	for w in ["pistol", "silent", "revolver", "smg", "shotgun"]:
		put(p, Vector2(15, 10.4))
		g.combat.equip(p, w)
		run_for(.3)
		g.bot = {"mv": Vector2.ZERO, "aim": Vector2(19, 10), "fire_p": true, "fire": true}
		var had: int = p.ammo[w][0]
		g.step(DT)
		ok(w + " fires", p.ammo[w][0] == had - 1, str(p.ammo[w]))
		run_for(1.2)
		g.bot = {"mv": Vector2.ZERO, "aim": Vector2(19, 10), "reload": true}
		g.step(DT)
		g.bot.reload = false
		run_for(16. if w == "shotgun" else 2.6)
		ok(w + " reloads", p.ammo[w][0] == g.D.WEAPONS[w].mag, str(p.ammo[w]))
	var i := find_obj("cooler0")
	put(p, Vector2(8.5, 8.0))
	g.combat.equip(p, "pistol")
	run_for(.4)
	g.bot = {"mv": Vector2.ZERO, "aim": Vector2(8.5, 5.4), "fire_p": true}
	g.step(DT)
	run_for(.1)
	ok("shot a cooler", g.world.objs[i].st == "x")
	var cam := find_obj("camera")
	put(p, Vector2(7.9, 7.2))
	g.bot = {"mv": Vector2.ZERO, "aim": g.world.objs[cam].pos + Vector2(.25, -.3)}
	run_for(.4)
	g.bot.fire_p = true
	g.step(DT)
	g.bot.fire_p = false
	run_for(.1)
	ok("shot out a camera", g.world.objs[cam].st == "x")
	g.bot = {"mv": Vector2.ZERO, "aim": Vector2(9.5, 4), "throw": true}
	g.step(DT)
	run_for(.8)
	ok("threw the gun away", not ("pistol" in p.own) and g.weaps.size() == 1)

func t_melee() -> void:
	var p := fresh("nite")
	for n in g.npcs.list:
		if n.kind != "clerk":
			n.state = "gone"
	var n := npc("clerk")
	put(p, n.pos + Vector2(0, -.75))
	n.face = PI / 2.
	g.bot = {"mv": Vector2.ZERO, "aim": n.pos + Vector2(0, -.3), "fire_p": true}
	g.step(DT)
	ok("quiet takedown from behind", n.state == "out", n.state)
	ok("nobody heard", g.heat == 0)
	run_for(.8)
	ok("keys drop", g.items.size() > 0 or p.keys.has("store keys"))
	walk(n.pos + Vector2(.3, .2), 2.)
	run_for(.4)
	ok("picked the keys up by touch", p.keys.has("store keys"))
	fresh("nite")
	n = npc("customer")
	p = g.local()
	put(p, n.pos + Vector2(-.8, 0))
	g.combat.equip(p, "bat")
	run_for(.2)
	g.bot = {"mv": Vector2.ZERO, "aim": n.pos + Vector2(0, -.3), "fire_p": true}
	g.step(DT)
	ok("bat puts them out", n.state == "out", n.state)

func t_doors() -> void:
	var p := fresh("nite", true)
	put(p, Vector2(16, 19.4))
	ok("walk in the front door", walk(Vector2(16, 15), 4.), str(p.pos))
	run_for(2.)
	ok("glass doors swing shut", absf(g.world.doors[0].ang) < .4, str(g.world.doors[0].ang))
	put(p, Vector2(22.75, 10.5))
	g.bot = {"mv": Vector2(0, -1), "aim": Vector2(22.75, 6)}
	run_for(1.)
	ok("locked office stops you", p.pos.y > 9.9, str(p.pos))
	p.keys["store keys"] = true
	hold("key", .4)
	g.bot = {"mv": Vector2(0, -1), "aim": Vector2(22.75, 6)}
	run_for(1.)
	ok("key opens the office", p.pos.y < 9.3, str(p.pos))
	fresh("nite", true)
	p = g.local()
	put(p, Vector2(22.75, 10.45))
	face(Vector2(22.75, 9))
	for k in 2:
		hold("kick", .0)
		run_for(.2)
	ok("two kicks open it", not g.world.doors[3].locked)
	fresh("nite", true)
	put(g.local(), Vector2(22.75, 10.45))
	face(Vector2(22.75, 9))
	ok("or pick it", play_mg("pick") and not g.world.doors[3].locked)
	# walk through the wood door so it swings open, then close it behind you
	ok("swing wood door open", walk(Vector2(22.75, 8.9), 2.))
	ok("wood door stays open", absf(g.world.doors[3].ang) > .5, str(g.world.doors[3].ang))
	face(g.world.doors[3].rect.get_center())
	ok("can close the door", hold("close", .1))
	run_for(.6)
	ok("door swung shut", absf(g.world.doors[3].ang) < .2, str(g.world.doors[3].ang))
	fresh("nite", true)
	p = g.local()
	put(p, Vector2(28.7, 12.5))
	g.mouse = Vector2(27.7, 12.5)
	ok("back door is locked from outside", g.world.doors[5].locked and g.uses.door_options(p, g.world.doors[5])[0][0] == "pick")
	put(p, Vector2(26.9, 12.5))
	face(Vector2(28, 12.5))
	hold("latch", .3)
	ok("but opens from inside", not g.world.doors[5].locked)

func t_nite_quiet() -> void:
	# power out, in through the restroom vent, crack the safe, never seen
	var p := fresh("nite")
	for n in g.npcs.list:
		if n.kind != "clerk":
			n.state = "gone"
	put(p, near("breaker"))
	face(g.world.ocentre(g.world.objs[find_obj("breaker")]))
	hold("cut", 1.2)
	ok("power is out", not g.world.power)
	run_for(1.)
	ok("somebody goes to look at the breaker", npc("clerk").state == "look", npc("clerk").state)
	npc("clerk").state = "gone"
	put(p, Vector2(26.9, 16.3))
	face(Vector2(26.9, 15))
	hold("vent", 1.)
	run_for(.5)
	ok("vent leads to the office", p.pos.y < 9.5 and p.pos.x > 24., str(p.pos))
	p.kit.append("stetho")
	put(p, near("safe"))
	face(g.world.ocentre(g.world.objs[find_obj("safe")]))
	ok("cracked safe by ear", play_mg("crack", 30.))
	run_for(1.5)
	walk(p.pos + Vector2(-.5, .3), 1.5)
	walk(p.pos + Vector2(.8, .3), 1.5)
	run_for(.5)
	ok("safe money is in the bag", p.bag > 400., str(p.bag))
	ok("nobody knows", g.heat == 0)

func t_nite_holdup() -> void:
	var p := fresh("nite")
	for n in g.npcs.list:
		if n.kind != "clerk":
			n.state = "gone"
	var n := npc("clerk")
	p.mask = true
	put(p, Vector2(18.0, 10.1))
	g.combat.equip(p, "pistol")
	run_for(.1)
	g.bot = {"mv": Vector2.ZERO, "aim": n.pos + Vector2(0, -.4), "ads": true}
	run_for(.4)
	ok("hands go up at gunpoint", n.state == "hands", n.state)
	var d: Array = g.uses.npc_options(p, n)
	ok("can ask for the till", d.size() == 2 and d[1][0] == "till", str(d))
	g.uses.host_use(p, "npc", n.id, "till")
	run_for(2.5)
	ok("clerk opens the till", g.ways.has("till_open"), n.state)
	run_for(.2)
	g.uses.host_use(p, "npc", n.id, "code")
	ok("and gives up the code", g.known.has("code"))
	g.uses.host_use(p, "npc", n.id, "keys")
	ok("and the keys", p.keys.has("store keys"))
	run_for(.2)
	n.state = "hands"
	g.uses.host_use(p, "npc", n.id, "tie")
	ok("tied", n.state == "tied")
	run_for(30.)
	ok("no police for a tied clerk", g.police_t < 0. and g.wave == 0)

func t_nite_tools() -> void:
	var p := fresh("nite", true)
	put(p, near("microwave"))
	face(g.world.ocentre(g.world.objs[find_obj("microwave")]))
	hold("micro", .6)
	put(p, Vector2(14, 16.4))
	run_for(5.5)
	ok("microwave goes bang", g.world.objs[find_obj("microwave")].st == "x")
	ok("and smokes", g.world.smoke_on)
	fresh("nite", true)
	p = g.local()
	put(p, Vector2(4.2, 17.6))
	var walls: int = g.world.walls.filter(func(w): return w.broken).size()
	var i := find_obj("propane")
	g.combat.obj_hit(i, 5., g.world.ocentre(g.world.objs[i]), Vector2(1, 0), p)
	run_for(.3)
	ok("propane opens the wall", g.world.walls.filter(func(w): return w.broken).size() > walls)
	ok("propane hurts if you stand there", p.hp < 3)
	fresh("nite", true)
	p = g.local()
	p.gad.c4 = 1
	put(p, near("safe") + Vector2(0, .6))
	g.combat.equip(p, "c4")
	run_for(.2)
	g.bot = {"mv": Vector2.ZERO, "aim": g.world.ocentre(g.world.objs[find_obj("safe")]), "fire_p": true}
	g.step(DT)
	put(p, Vector2(22, 12))
	run_for(3.6)
	ok("charge opens the safe", g.world.objs[find_obj("safe")].st == "open", g.world.objs[find_obj("safe")].st)
	fresh("nite", true)
	p = g.local()
	put(p, near("propane") if g.world.free_spot(near("propane")) else Vector2(6.2, 17.5))
	put(p, Vector2(5.0, 16.6))
	face(Vector2(6, 16.5))
	hold("bottle", .8)
	ok("carrying a bottle", p.heavy == "bottle")
	g.bot = {"mv": Vector2.ZERO, "aim": p.pos + Vector2(-3, 0), "fire_p": true}
	g.step(DT)
	run_for(1.)
	var b := find_obj("bottle")
	ok("bottle lands", b >= 0 and p.heavy == "")

func t_nite_safe_carry() -> void:
	var p := fresh("nite", true)
	for d in g.world.doors:
		d.locked = false
	g.world.refresh()
	put(p, near("safe"))
	face(g.world.ocentre(g.world.objs[find_obj("safe")]))
	hold("lift", 1.6)
	ok("safe in your arms", p.heavy == "lootsafe" and p.heavy_v > 500.)
	ok("carried it to the car", walk(Vector2(20.8, 20.9), 40.), str(p.pos))
	face(Vector2(20.8, 22))
	hold("load", .6)
	ok("loaded", g.stash > 500. and p.heavy == "", str(g.stash))
	hold("leave", .9)
	ok("gone", g.over == "paid" and g.ways.has("carry"), g.over)

func t_nite_ram() -> void:
	var p := fresh("nite")
	var i := find_obj("pickup")
	put(p, Vector2(3.5, 10.2))
	face(Vector2(3.5, 11))
	ok("hot-wired pickup", play_mg("ram"))
	put(p, Vector2(4, 16))
	run_for(3.5)
	ok("truck went in", g.world.objs[i].pos.x > 4., str(g.world.objs[i].pos))
	ok("wall is down", g.world.walls.any(func(w): return w.broken))
	ok("everyone noticed", g.heat > 0)
	ok("can walk through the hole", g.world.path(Vector2(4, 16), Vector2(10, 12)).size() > 0)

func t_nite_phone() -> void:
	var p := fresh("nite")
	put(p, near("payphone"))
	face(g.world.ocentre(g.world.objs[find_obj("payphone")]))
	var n := npc("clerk")
	hold("ring", .9)
	run_for(9.)
	ok("clerk leaves the till for the phone", n.pos.distance_to(Vector2(24.6, 7.2)) < 1.6, "%s %s" % [n.pos, n.state])
	ok("still calm", g.heat == 0)
	run_for(16.)
	ok("then goes back", n.pos.distance_to(n.home) < 2.5, "%s %s" % [n.pos, n.state])

func t_nite_fire() -> void:
	for m in ["nite", "pawn"]:
		var p := fresh(m)
		put(p, Vector2(30, 19.6) if m == "nite" else Vector2(30, 21.8))
		g.uses.host_use(p, "obj", find_obj("alarm_box"), "fire")
		run_for(30.)
		var left: int = g.npcs.list.filter(func(n): return n.state not in ["gone"]).size()
		ok(m + ": the building empties", left == 0, str(g.npcs.list.map(func(n): return [n.kind, n.state, n.pos])))
		ok(m + ": sirens are on the way", g.police_t > 0.)

func t_nite_police() -> void:
	var p := fresh("nite", true)
	put(p, Vector2(14, 12))
	p.mask = true
	g.call_police("TEST.", 2.)
	run_for(3.)
	ok("wave comes", g.wave == 1)
	run_for(3.)
	var cops: Array = g.npcs.list.filter(func(n): return n.kind == "cop")
	ok("two officers", cops.size() == 2, str(cops.size()))
	var hp: int = p.hp
	for k in 24:
		run_for(1.)
		if p.hp < hp:
			break
	ok("they find you and shoot", p.hp < hp, str(cops.map(func(n): return [n.pos, n.state, n.seen_t])))

func t_pawn_buzz() -> void:
	var p := fresh("pawn")
	put(p, Vector2(12, 21.1))
	face(Vector2(12, 19))
	run_for(.2)
	hold("buzz", .7)
	ok("buzzed in", not g.world.doors[0].locked)
	ok("walk in", walk(Vector2(12, 18.4), 4.), str(p.pos))
	run_for(8.)
	ok("door locks behind you", g.world.doors[0].locked)
	ok("nobody minds a customer", g.heat == 0)
	ok("can always walk out", walk(Vector2(12, 21.4), 5.) or g.uses.options(p, "door", 0).size() > 0, str(p.pos))
	p = fresh("pawn")
	put(p, Vector2(12, 21.1))
	p.mask = true
	face(Vector2(12, 19))
	run_for(.1)
	hold("buzz", .7)
	ok("not in a mask", g.world.doors[0].locked)

func t_pawn_smash() -> void:
	var p := fresh("pawn", true)
	put(p, near("case_gold") + Vector2(0, .1))
	g.combat.equip(p, "bat")
	run_for(.2)
	g.bot = {"mv": Vector2.ZERO, "aim": g.world.ocentre(g.world.objs[find_obj("case_gold")]), "fire_p": true}
	g.step(DT)
	g.bot.fire_p = false
	ok("case broke", g.world.objs[find_obj("case_gold")].st == "x")
	g.bot = {"mv": Vector2.ZERO, "aim": p.pos + Vector2(0, -1)}
	g.combat.obj_hit(find_obj("crown"), 5., g.world.ocentre(g.world.objs[find_obj("crown")]), Vector2(0, 1), p)
	ok("breaking the glass is not taking the crown", not g.ways.has("crown"))
	for it in g.items.values():
		if it.k == "crown":
			it.vel = Vector2.ZERO
			put(p, it.pos)
	run_for(1.2)
	ok("picking it up is", g.ways.has("crown"), str(g.ways.keys()))
	ok("alarm", g.police_t > 0.)
	run_for(.6)
	walk(p.pos + Vector2(.8, .3), 1.)
	walk(p.pos + Vector2(-1.6, 0), 2.)
	ok("gold in the bag", p.bag >= 520., str(p.bag))

func t_pawn_power() -> void:
	var p := fresh("pawn", true)
	put(p, near("breaker"))
	face(g.world.ocentre(g.world.objs[find_obj("breaker")]))
	hold("cut", 1.2)
	ok("mag lock drops", not g.world.doors[0].locked)
	g.combat.obj_hit(find_obj("case_ring"), 5., Vector2(9, 15), Vector2(0, 1), p)
	ok("cases are silent without power", g.police_t < 0.)

func t_pawn_vault() -> void:
	var p := fresh("pawn", true)
	for d in g.world.doors:
		if d.lock == "key":
			d.locked = false
	g.world.refresh()
	put(p, near("exec_desk"))
	face(g.world.ocentre(g.world.objs[find_obj("exec_desk")]))
	hold("note", 1.5)
	run_for(1.)
	walk(p.pos + Vector2(.1, .5), 1.)
	run_for(.5)
	ok("found the code", g.known.has("code"))
	put(p, Vector2(21, 12.6))
	face(Vector2(21, 11))
	hold("code", 1.6)
	run_for(1.5)
	ok("vault opens", g.world.doors[4].open > .9, str(g.world.doors[4].open))
	ok("walk in", walk(Vector2(21, 10), 4.), str(p.pos))
	ok("to the gold", walk(near("gold6"), 4.), str(p.pos))
	face(g.world.ocentre(g.world.objs[find_obj("gold6")]))
	hold("bar", 3.2)
	ok("keeps grabbing while held", p.bag >= 260. * 5, str(p.bag))
	p = fresh("pawn", true)
	g.combat.explode(Vector2(21, 12.5), 3.4)
	run_for(1.5)
	ok("or blow it", g.world.doors[4].open > .9)
	ok("vault walls hold", g.world.walls.filter(func(w): return w.strong and w.broken).is_empty())

func t_pawn_truck() -> void:
	var p := fresh("pawn", true)
	put(p, Vector2(36, 14.7))
	face(Vector2(36, 16))
	ok("hot-wired tow truck", play_mg("ram"))
	put(p, Vector2(36, 13.2))
	run_for(3.5)
	ok("through the loading door", g.world.doors[8].broken)
	p = fresh("pawn", true)
	g.uses.host_use(p, "obj", find_obj("roller_switch"), "roller")
	run_for(1.5)
	put(p, Vector2(33.4, 14.6))
	ok("roller opens and you can walk in", walk(Vector2(30, 16), 5.), str(p.pos))

func t_people() -> void:
	var p := fresh("nite")
	put(p, Vector2(14.2, 10.6))
	run_for(6.)
	ok("a quiet customer is left alone", g.heat == 0)
	p.mask = true
	run_for(2.5)
	ok("a mask gets noticed", g.heat >= 1)
	p = fresh("nite")
	for n in g.npcs.list:
		if n.kind != "stocker":
			n.state = "gone"
	put(p, Vector2(23.2, 12.4))
	run_for(.2)
	npc("stocker").face = npc("stocker").pos.angle_to_point(p.pos)
	run_for(1.8)
	ok("staff room: a warning first", g.heat == 0 and npc("stocker").warn >= 1, str(npc("stocker").warn))
	p = fresh("nite")
	for n in g.npcs.list:
		if n.kind != "stocker":
			n.state = "gone"
	g.uses.dress(p)
	put(p, Vector2(22.6, 12.4))
	run_for(5.)
	ok("in uniform nobody asks", g.heat == 0 and npc("stocker").warn == 0)
	p = fresh("nite")
	var n := npc("clerk")
	put(p, Vector2(10, 16.4))
	g.combat.host_throw(p, "coin", Vector2(10.4, 13.2), 9.)
	run_for(1.)
	g.npcs.hear(Vector2(18.5, 10.5), 8., "coin", -1)
	ok("a coin gets a look", n.state == "look", n.state)
	p = fresh("nite")
	g.enter("nite")
	for q in g.npcs.list:
		if q.kind != "customer":
			q.state = "gone"
	g.npcs.hear(Vector2(12, 12), 26., "shot", -1)
	put(g.local(), Vector2(33, 23))
	run_for(40.)
	ok("somebody gets out and calls", g.wave > 0 or g.police_t >= 0.)

func t_death() -> void:
	var p := fresh("nite", true)
	p.bag = 600.
	p.hp = 1
	p.hurt = 0.
	var bank: float = g.save.bank
	g.save.stock.c4 = 2
	g.hurt_me(1, Vector2(1, 0))
	ok("dead", g.over == "dead")
	ok("bank untouched", g.save.bank == bank)
	ok("gear lost", int(g.save.stock.c4) == 0)
	run_for(1.)
	g.goto_map("nite")
	for i in 40:
		g.step(DT)
	ok("retry is quick", g.over == "" and g.scene == "job" and g.local().hp >= 3)

func t_payout() -> void:
	var p := fresh("nite", true)
	var bank: float = g.save.bank
	p.bag = 1000.
	put(p, Vector2(30, 12))
	ok("can't leave from the alley", not g.try_leave())
	put(p, Vector2(20.5, 20.8))
	g.job_t = 400.
	ok("leaves from the car", g.try_leave())
	# ghost (x1.5) * no scratch (x1.2) * never fired (x1.15) = x2.07 -> $2,070
	ok("stealth bonuses multiply together", absf(g.result.mult - 2.07) < .01 and absf(g.result.total - 2070.) < 1., str(g.result))
	ok("banked", absf(g.save.bank - bank - g.result.total) < 1.)
	p = fresh("nite", true)
	p.bag = 1000.
	g.tally.seen = true
	g.tally.civ = 1
	g.tally.bill.civ = 1
	g.heat = 2
	g.job_t = 400.
	g.tally.shots = 3
	g.tally.kills = 1
	g.tally.hurt = 1
	put(p, Vector2(20.5, 20.8))
	g.try_leave()
	ok("and costs for a messy one", absf(g.result.total - 550.) < 1., str(g.result.total))

func t_den_stations() -> void:
	var p := fresh("den")
	for k in [["planning", "board"], ["gunrack", "rack"], ["wardrobe", "coat"], ["maskshelf", "masks"], ["records", "records"], ["radio", "radio"]]:
		var i := find_obj(k[0])
		ok("den has " + k[0], i >= 0)
		var o: Dictionary = g.world.objs[i]
		var at := Vector2.ZERO
		for s in [Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1)]:
			var q: Vector2 = g.world.ocentre(o) + s * (Vector2(o.w, o.d) * .5 + Vector2(.5, .5))
			if g.world.free_spot(q):
				at = q
				break
		if at == Vector2.ZERO:
			at = g.world.ocentre(o) + Vector2(0, 1.35)
		put(p, at)
		face(g.world.ocentre(o))
		g.menu = ""
		g.step(DT)
		var t: Dictionary = g.uses.target
		var got: bool = not t.is_empty() and t.opts[0][0] == k[1]
		ok("%s offers %s" % k, got, "%s %s" % [at, t])
	g.menu = ""
	put(p, Vector2(16, 14.4))
	g.combat.equip(p, "pistol")
	run_for(.3)
	g.bot = {"mv": Vector2.ZERO, "aim": g.world.ocentre(g.world.objs[find_obj("target")]) + Vector2(0, -.5), "fire_p": true}
	g.step(DT)
	ok("targets fall", g.world.objs[find_obj("target")].st == "x", str(g.world.objs[find_obj("target")]))
	ok("nothing in the den makes heat", g.heat == 0)

func t_packets() -> void:
	fresh("nite")
	run_for(2.)
	g.combat.explode(Vector2(7.2, 12), 4.)
	run_for(1.)
	var w = g.net._decode_pkt(g.net._encode_pkt({"t": "welcome", "snap": g.welcome()}))
	ok("welcome survives the wire", w is Dictionary and w.snap.log.size() == g.log_ev.size())
	var raw: PackedByteArray = g.net._encode_pkt(g.world_state())
	ok("state packet stays small", raw.size() < 1200, str(raw.size()))
	ok("junk is ignored", g.net._decode_pkt(PackedByteArray([1, 2, 3])) == null)

func t_new_features() -> void:
	# 1. Kill penalties and dollars left behind
	var p := fresh("nite")
	var cust := npc("customer")
	g.npcs.hurt(cust, 99., Vector2(1, 0), 4., p, "gun")
	ok("bystander kill billed", int(g.tally.bill.civ) == 1, str(g.tally.bill))
	p.bag = 320.
	g.stash = 200.
	g.add_item("cash1", p.pos + Vector2(3, 0), 180., Vector2.ZERO)
	p.hp = 1
	p.hurt = 0.
	g.hurt_me(1, Vector2(1, 0))
	ok("dollars left behind counts everything", absf(g.result.take - 700.) < 1., str(g.result.take))

	# 2. Left-behind teammate bail + half share, and dragging them home avoids bail
	p = fresh("nite", true)
	p.bag = 2000.
	var buddy: Dictionary = g.new_player(1, "BUDDY")
	g.gear_up(buddy)
	buddy.dead = true
	buddy.pos = Vector2(14, 12)
	g.players.append(buddy)
	put(p, Vector2(20.5, 20.8))
	ok("can leave with buddy down", g.try_leave())
	ok("left buddy incurs bail", 1 in g.result.left and g.result.lines.any(func(l): return String(l[0]).begins_with("LEFT BUDDY")), str(g.result.lines))
	g.players = [p]

	p = fresh("nite", true)
	p.bag = 2000.
	buddy = g.new_player(1, "BUDDY")
	g.gear_up(buddy)
	buddy.dead = true
	buddy.pos = Vector2(20.5, 20.8)
	g.players.append(buddy)
	put(p, Vector2(20.5, 20.8))
	ok("dragged buddy home avoids bail", g.try_leave() and g.result.left.is_empty(), str(g.result.left))
	g.players = [p]

	# 3. Equipment-gated minigames: glass cutter, angle grinder, core drill, crowbar prise
	p = fresh("pawn", true)
	p.kit = ["picks", "cutter", "grinder", "drill", "stetho"]
	p.own.append("crowbar")
	# cut a window quietly
	var wi := 0
	put(p, g.world.windows[wi].rect.get_center() + Vector2(0, .55))
	face(g.world.windows[wi].rect.get_center())
	ok("glass cutter opens window", play_mg("cutwin") and g.world.windows[wi].broken and g.ways.has("cutwin"))
	# angle grinder cuts the loading shutter
	put(p, Vector2(33.2, 16.2))
	face(Vector2(32.5, 16.2))
	ok("angle grinder cuts shutter", play_mg("cutopen") and not g.world.doors[8].locked and g.ways.has("grind"))
	# core drill opens the vault
	put(p, Vector2(21, 12.6))
	face(Vector2(21, 11.5))
	ok("core drill opens vault", play_mg("crack") and not g.world.doors[4].locked and g.ways.has("vault_drill"))
	# crowbar prises a steel door
	g.combat.equip(p, "crowbar")
	put(p, Vector2(14.5, 12.2))
	face(Vector2(14.5, 11.5))
	ok("crowbar prises steel door", play_mg("prise") and not g.world.doors[3].locked)

	# 4. Smoke, flashbang, signal jammer
	p = fresh("nite")
	var ck := npc("clerk")
	put(p, ck.pos + Vector2(0, 2.2))
	p.gad.smoke = 2
	g.combat.equip(p, "smoke")
	g.bot = {"mv": Vector2.ZERO, "aim": ck.pos, "throw": true}
	g.step(DT)
	g.bot.throw = false
	run_for(2.0)
	ok("smoke fires from G and blocks sight", g.world.smoke_on and g.world.smoke_at(ck.pos) > .3, str(g.world.smoke_at(ck.pos)))
	p.gad.flash = 2
	g.combat.equip(p, "flash")
	g.bot = {"mv": Vector2.ZERO, "aim": ck.pos, "fire_p": true}
	g.step(DT)
	g.bot.fire_p = false
	run_for(1.2)
	ok("flashbang blinds nearby NPC", ck.blind > 0. and ck.act == "hands_up", "%s %s" % [ck.blind, ck.act])
	p = fresh("nite", true)
	p.gad.jam = 1
	g.combat.equip(p, "jam")
	g.bot = {"mv": Vector2.ZERO, "aim": p.pos + Vector2(1, 0), "fire_p": true}
	g.step(DT)
	g.bot.fire_p = false
	run_for(1.0)
	ok("jammer turns on", g.jam_t > 10., str(g.jam_t))
	g.call_police("TEST.")
	ok("jammer stops police call", g.police_t < 0. and g.ways.has("jam"))

	# 5. Tagging (pings)
	p = fresh("nite")
	ck = npc("clerk")
	ck.vis = 1.
	g.point_at(ck.pos)
	ok("tagging NPC adds a ping", g.pings.size() == 1 and g.pings[0].id == ck.id, str(g.pings))
	g.point_at(ck.pos)
	ok("tagging same NPC toggles off", g.pings.is_empty())
	g.point_at(Vector2(15, 15))
	ok("tagging floor adds spot ping", g.pings.size() == 1 and g.pings[0].id == -1)

	# 6. Shooting range reset & timer
	p = fresh("den")
	var tgs: Array = g.uses.targets()
	ok("den has range targets", tgs.size() >= 3, str(tgs.size()))
	g.world.objs[tgs[0]].st = "x"
	run_for(.6)
	for i in tgs:
		g.world.objs[i].st = "x"
	run_for(.1)
	ok("all targets down records best time", float(g.save.get("range", 0.)) > .4, str(g.save.get("range", 0.)))
	g.uses.reset_range()
	ok("reset stands targets back up", tgs.all(func(i): return g.world.objs[i].st == ""))

	# 7. Cosmetics, names, and controller input
	ok("host name is never YOU", g.net.my_name() != "YOU" and g.net.my_name() != "", g.net.my_name())
	for ci in g.D.COATS.size():
		var lk: Dictionary = g.coat_look(ci, ci % g.D.MASKS.size())
		ok("coat %d valid" % ci, lk.has("coat"))
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_A
	jb.pressed = true
	ok("pad event activates controller", g.pad.event(jb) == "jA" and g.pad.on)
	g.pad.on = false

	# 8. Systematic police alerts: loud vs silent vs call, and interrupting radio/panic calls
	p = fresh("pawn")
	var br := npc("broker")
	g.npcs.react(br)
	ok("broker starts visible panic button telegraph", br.calling == "button", str(br.calling))
	run_for(1.0)
	ok("panic button progress advances", br.call_p > .3 and g.police_t < 0., str(br.call_p))
	g.npcs.set_state(br, "hands")
	br.cover = 2.
	run_for(.2)
	ok("hands up stops panic button before alarm", br.calling == "" and g.police_t < 0.)
	# let it finish instead -> triggers silent alarm
	br.state = "fetch"
	br.told = false
	g.npcs.react(br)
	run_for(2.3)
	ok("panic button triggers silent alarm with cause", g.police_t > 0. and g.alarm_kind == "silent" and g.alarm_by == "PANIC BUTTON", "%s %s" % [g.alarm_kind, g.alarm_by])

	p = fresh("pawn")
	var gd := npc("guard")
	g.npcs.react(gd)
	ok("guard starts visible radio telegraph", gd.calling == "radio", str(gd.calling))
	run_for(3.5)
	ok("guard radio triggers call alert", g.police_t > 0. and g.alarm_kind == "call" and g.alarm_by == "GUARD RADIOED IT IN", "%s %s" % [g.alarm_kind, g.alarm_by])

	p = fresh("pawn", true)
	g.combat.obj_hit(find_obj("case_gold"), 5., g.world.ocentre(g.world.objs[find_obj("case_gold")]), Vector2(0, 1), p)
	ok("smashing powered case triggers loud alarm", g.police_t > 0. and g.alarm_kind == "loud" and g.alarm_by == "ALARMED CASE SMASHED", "%s %s" % [g.alarm_kind, g.alarm_by])

func t_long_run() -> void:
	# a bot with a gun and no plan, for two minutes, on each map
	for m in ["nite", "pawn"]:
		var p := fresh(m)
		p.hp = 999
		p.max_hp = 999
		p.own = ["pistol", "shotgun", "smg", "bat", "revolver"]
		var r := RandomNumberGenerator.new()
		r.seed = 5
		var worst := 0
		var total := 0
		for i in 7200:
			if i % 45 == 0:
				g.bot = {"mv": Vector2.from_angle(r.randf() * TAU), "aim": p.pos + Vector2.from_angle(r.randf() * TAU) * 5., "sprint": r.randf() < .4, "fire": r.randf() < .5, "fire_p": r.randf() < .6, "dive": r.randf() < .2, "use": r.randf() < .4, "use_p": true, "alt_p": r.randf() < .3, "alt": r.randf() < .2, "reload": r.randf() < .2, "throw": r.randf() < .05, "mask": r.randf() < .1}
				g.combat.equip(p, ["pistol", "shotgun", "smg", "bat", "revolver", "coin", "smoke", "hands"][r.randi() % 8])
				if i % 900 == 0:
					put(p, g.world.centre(g.world.open_cell(g.world.nav, g.world.size * Vector2(r.randf_range(.2, .8), r.randf_range(.3, .8)))))
			else:
				g.bot.fire_p = false
				g.bot.use_p = false
				g.bot.alt_p = false
				g.bot.dive = false
				g.bot.throw = false
				g.bot.mask = false
			var a := Time.get_ticks_usec()
			g.step(DT)
			var b := Time.get_ticks_usec() - a
			worst = maxi(worst, b)
			total += b
			if g.over != "":
				g.over = ""
				p.dead = false
			if not is_finite(p.pos.x) or not Rect2(Vector2.ZERO, g.world.size).has_point(p.pos):
				ok(m + ": stays on the map", false, str(p.pos))
				break
		ok(m + ": two minutes of chaos", true)
		ok(m + ": nobody stuck in a wall", g.npcs.list.filter(func(n): return n.state != "gone" and g.world.walls.any(func(w): return not w.broken and w.rect.grow(-.05).has_point(n.pos))).is_empty())
		print("   %s sim: %.2f ms average, %.1f ms worst" % [m, total / 7200000., worst / 1000.])

# ---------------------------------------------------------------- two real processes
func lan() -> void:
	if mode == "--host-test":
		g.net.host_enet(7791)
		for i in 60 * 20:
			await get_tree().physics_frame
			if g.players.size() > 1:
				break
		ok("guest joined", g.players.size() == 2)
		await secs(1.)
		g.goto_map("nite")
		await secs(3.)
		ok("host is on the job", g.scene == "job")
		g.set_door(3, false)
		g.combat.explode(Vector2(27.6, 10.5), 3.2)
		g.add_item("cash1", g.by_slot(1).pos, 100., Vector2.ZERO)
		var q: Dictionary = g.by_slot(1)
		var from: Vector2 = q.pos
		var far := 0.
		for i in 60 * 6:
			await get_tree().physics_frame
			far = maxf(far, from.distance_to(g.by_slot(1).pos))
		q = g.by_slot(1)
		ok("guest moved", far > 1., str(far))
		ok("guest has the money", q.bag >= 100., str(q.bag))
		ok("guest's shot counted", g.tally.shots >= 1, str(g.tally))
		g.local().pos = Vector2(19.8, 20.4)
		await secs(5.)
		print("[HOST] ", g.over, " ", g.result.get("total", -1))
		ok("job ends for both", g.over == "paid", g.over)
		await secs(2.)
	else:
		g.net.join_enet("127.0.0.1", 7791)
		for i in 60 * 20:
			await get_tree().physics_frame
			if g.net.joined:
				break
		ok("joined", g.net.joined and g.me == 1)
		for i in 60 * 10:
			await get_tree().physics_frame
			if g.scene == "job" and g.fade < .1:
				break
		ok("followed to the job", g.scene == "job")
		await secs(3.5)
		ok("door state arrived", not g.world.doors[3].locked)
		ok("wall state arrived", g.world.walls.any(func(w): return w.broken))
		var p: Dictionary = g.local()
		g.combat.equip(p, "pistol")
		g.bot = {"mv": Vector2(1, 0), "aim": p.pos + Vector2(4, 0)}
		await secs(.6)
		g.bot = {"mv": Vector2.ZERO, "aim": p.pos + Vector2(0, 5), "fire_p": true}
		await secs(.1)
		g.bot.fire_p = false
		await secs(2.5)
		ok("money arrived", p.bag >= 100., str(p.bag))
		p.pos = Vector2(21, 20.6)
		g.bot = {"mv": Vector2.ZERO, "aim": Vector2(21, 22)}
		await secs(3.)
		g.bot.use = true
		g.bot.use_p = true
		await secs(.05)
		g.bot.use_p = false
		await secs(2.)
		print("[GUEST] ", g.over, " ", g.result.get("total", -1), " target ", g.uses.target.get("opts"))
		ok("guest can call the getaway", g.over == "paid", g.over)
		for i in 60 * 16:
			await get_tree().physics_frame
			if g.net.mode == "solo":
				break
		ok("host leaving sends the guest home", g.net.mode == "solo" and g.scene == "den" and g.players.size() == 1, g.net.mode)
	print("[LAN %s] %d passed, %d failed" % [mode, passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

func secs(s: float) -> void:
	for i in int(s * 60.):
		await get_tree().physics_frame

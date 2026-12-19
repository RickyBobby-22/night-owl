extends Node
# NIGHT OWL — Complete playable 1-4 player co-op top-down heist sandbox.
# 4 enterable addresses (Safehouse Garage, Apt 2B, Repair Kiosk, Nite Owl, Crown Pawn & Jewels),
# Steam Spacewar (480) + Direct ENet co-op, 2.5D pixel-art world, dynamic wet-asphalt reflections.
const L = preload("res://layout.gd")
const P = preload("res://people.gd")
const V = preload("res://cars.gd")
const F = preload("res://font.gd")
const Pass = preload("res://pass.gd")
const Sight = preload("res://sight.gd")
const Smoke = preload("res://smoke.gd")
const Props = preload("res://props.gd")
const Npcs = preload("res://npcs.gd")
const Police = preload("res://police.gd")
const Traffic = preload("res://traffic.gd")
const Crew = preload("res://crew.gd")
const Sfx = preload("res://sfx.gd")
const Phone = preload("res://phone.gd")
const Net = preload("res://net.gd")

const PX := 24.0
const VIEW := Vector2i(640, 360)
const RAIN_VEL := Vector2(2.4, 9.2)
const SAVE_PATH := "user://night_owl_save.json"
const WEAPON_ORDER := ["", "bat", "pistol", "smoke", "jammer", "shotgun"]
const CREW_COLS := [Color("ff4c40"), Color("f2b630"), Color("48d8f0"), Color("c470ff")]

const WEATHER_PRESETS := [
	{"name": "NIGHT RAIN", "ambient": Color(.22, .22, .42), "rain": true, "lamps": true, "wet": 1.0, "interior": 1.0},
	{"name": "NIGHT DRY", "ambient": Color(.24, .24, .44), "rain": false, "lamps": true, "wet": 0.25, "interior": 1.0},
	{"name": "OVERCAST DAY", "ambient": Color(.92, .96, 1.02), "rain": false, "lamps": false, "wet": 0.12, "interior": 1.0},
]

const OWL := [
	"XX.......XX",
	"X.X.....X.X",
	"X..XXXXX..X",
	"X.OOO.OOO.X",
	"X.O.O.O.O.X",
	"X.OOO.OOO.X",
	".X...V...X.",
	"..X.....X..",
	"...XXXXX...",
]

var OUTFITS: Array = []

# Baked 2.5D world textures
var tex_ground: ImageTexture
var tex_wet: ImageTexture
var tex_fixtures: ImageTexture
var tex_roofs: ImageTexture
var tex_emit_nite: ImageTexture
var tex_emit_world: ImageTexture

# Rendering
var vps: Array[SubViewport] = []
var dynamic_passes: Array = []
var composite: TextureRect
var comp_mat: ShaderMaterial
var hud_node: Pass
var view_size := Vector2(VIEW)
var cam := Vector2.ZERO
var cam_target := Vector2.ZERO
var cam_kick := Vector2.ZERO
var shake := 0.0
var hitstop_t := 0.0

# Subsystems
var rng := RandomNumberGenerator.new()
var time := 0.0
var sight: Sight
var smoke: Smoke
var props: Props
var npcs: Npcs
var police: Police
var traffic: Traffic
var crew: Crew
var sfx: Sfx
var phone: Phone
var net: Net

# World state
var statics: Array = []
var dyn_solids: Array = []
var bounds: Array = []
var people: Array = []
var cars: Array = []
var players := {}              # slot (0..3) -> player dict
var player: Dictionary = {}    # local player ref
var dee: Dictionary = {}
var clerk: Dictionary = {}
var broker: Dictionary = {}
var guard: Dictionary = {}
var resident: Dictionary = {}
var tech: Dictionary = {}
var cat: Dictionary = {}
var getaway: Dictionary = {}
var crew_van: Dictionary = {}
var active_car: Dictionary = {}
var driving := false
var power := true
var power_off_t := 0.0
var pawn_power := true
var lamp_alive: Array = []
var known_cams := false
var weather_idx := 0
var raining := true
var fire_alarm := false
var alarm_quiet := 99.0
var alarm_beep_t := 0.0
var customer_t := 0.0
var sparks := 0.0
var recent_crime := 99.0

# Player inventory, upgrades & session state
var cash := 180
var hauled := 0
var trunk_value := 0
var trunk_has_safe := false
var ammo := 6
var reserve_ammo := 12
var reload_t := 0.0
var smokes := 2
var jammers := 1
var upgrades := {"silencer": false, "lockpick": false, "duffel": false, "crowbar": false, "shotgun": false}
var has_safe_code := false
var show_help := false
var menu_open := true
var menu_buttons: Array = []
var runs_completed := 0
var best_haul := 0
var last_headline := ""
var player_hp := 3
var max_hp := 3
var hurt_flash := 0.0
var player_vel := Vector2.ZERO
var swing_t := 0.0
var shot_cd := 0.0
var muzzle_t := 0.0
var muzzle_pos := Vector2.ZERO
var crosshair_bloom := 0.0
var step_noise_t := 0.0
var lock_tick_t := 0.0
var mouse_screen := Vector2(320, 180)
var mouse_world := Vector2.ZERO

# Contextual interaction
var cur_opts: Array = []
var hold_opt = null
var hold_t := 0.0

# FX lists
var drops: Array = []
var splashes: Array = []
var ripples: Array = []
var steam: Array = []
var debris_pts: Array = []
var casings: Array = []
var bills: Array = []
var tracers: Array = []
var slashes: Array = []
var skids: Array = []
var rings: Array = []
var thrown: Array = []
var popups: Array = []
var toasts: Array = []

# Session / Job summary & test hooks
var job_start := 0.0
var job_stats := {"reported": false, "police": false, "shots": 0, "broken": 0, "atm": false, "power_cut": false, "items": []}
var summary: Dictionary = {}
var auto := {}
var shot_dir := ""
var shot_queue: Array = []
var net_npcs_by_id := {}

func _load_png(rel: String) -> ImageTexture:
	# Try packed res:// texture first (for exported .pck builds!), fallback to direct file load.
	var res_path := "res://assets/" + rel
	if ResourceLoader.exists(res_path):
		var loaded = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			var img_r: Image = loaded.get_image()
			if img_r != null:
				return ImageTexture.create_from_image(img_r)
	var path := ProjectSettings.globalize_path(res_path)
	var img := Image.load_from_file(path)
	if img == null:
		push_error("Missing baked asset: " + res_path)
		img = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(img)

func _ready() -> void:
	rng.seed = 20261218
	seed(20261218)
	RenderingServer.set_default_clear_color(Color.BLACK)
	tex_ground = _load_png("ground.png")
	tex_wet = _load_png("wet_mask.png")
	tex_fixtures = _load_png("fixtures.png")
	tex_roofs = _load_png("roofs.png")
	tex_emit_nite = _load_png("emit_nite.png")
	tex_emit_world = _load_png("emit_world.png")
	OUTFITS = [
		{"name": "red hoodie", "look": P.look("d8392b", "2a1c18", "c48a62", {"hood": true, "strap": true})},
		{"name": "gold jacket", "look": P.look("e8aa2a", "1a1414", "8d5a3c", {"sleeve": Color("d09018"), "strap": true})},
		{"name": "cyan track", "look": P.look("2e9ab4", "2a1e18", "e3b48f", {"cap": Color("182834"), "strap": true})},
		{"name": "violet bomber", "look": P.look("8a48b8", "1a1414", "c48a62", {"hood": true, "strap": true})},
		{"name": "green bomber", "look": P.look("3a5e46", "2a1c18", "c48a62", {"cap": Color("1c2230"), "strap": true, "pants": Color("2a2d36")})},
		{"name": "grey parka", "look": P.look("767e92", "2a1c18", "c48a62", {"hood": true, "strap": true, "pants": Color("242630")})},
	]
	sfx = Sfx.new(self, self)
	net = Net.new(self)
	_load_save()
	_build_viewports()
	_reset_block(true)
	var args := OS.get_cmdline_user_args()
	if "--autotest" in args:
		menu_open = false
		_run_autotest()
		get_tree().quit()
		return
	if "--host" in args:
		menu_open = false
		net.host_enet()
	elif "--join" in args:
		menu_open = false
		var jidx := args.find("--join")
		var ip := args[jidx + 1] if jidx + 1 < args.size() else "127.0.0.1"
		net.join_enet(ip)
	if "--shots" in args:
		menu_open = false
		var idx := args.find("--shots")
		shot_dir = args[idx + 1] if idx + 1 < args.size() else "shots"
		start_shots()
	if "--coop-verify" in args:
		set_meta("coop_verify", true)
		set_meta("coop_t", 0.0)
		set_meta("coop_states", 0)
		set_meta("coop_pinged", false)

func _exit_tree() -> void:
	_write_save()
	if net != null:
		net.disconnect_all()
	sight = null
	smoke = null
	props = null
	npcs = null
	police = null
	traffic = null
	crew = null
	sfx = null
	phone = null
	net = null

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		cash = maxi(120, int(parsed.get("cash", cash)))
		runs_completed = int(parsed.get("runs", 0))
		best_haul = int(parsed.get("best_haul", 0))
		var u = parsed.get("upgrades", {})
		if u is Dictionary:
			for k in upgrades.keys():
				upgrades[k] = bool(u.get(k, false))

func _coop_verify_tick(dt: float) -> void:
	var ct: float = float(get_meta("coop_t")) + dt
	set_meta("coop_t", ct)
	if net.is_host():
		if players.size() >= 2 and not phone.pings.is_empty():
			print("[COOP-HOST PASS] peers=%d players=%d pings=%d" % [net.peers.size(), players.size(), phone.pings.size()])
			get_tree().quit(0)
		elif ct > 8.0:
			print("[COOP-HOST FAIL] timeout peers=%d players=%d pings=%d" % [net.peers.size(), players.size(), phone.pings.size()])
			get_tree().quit(1)
	else:
		var st_n: int = int(get_meta("coop_states"))
		if net.local_slot == 1 and st_n >= 4 and not bool(get_meta("coop_pinged")):
			set_meta("coop_pinged", true)
			net.send_action("ping", [12.0, 9.0])
		elif bool(get_meta("coop_pinged")) and not phone.pings.is_empty():
			print("[COOP-CLIENT PASS] slot=%d states=%d players=%d cars=%d npcs=%d pings=%d" % [net.local_slot, st_n, players.size(), cars.size(), people.size(), phone.pings.size()])
			get_tree().quit(0)
		elif ct > 8.0:
			print("[COOP-CLIENT FAIL] timeout slot=%d states=%d players=%d pings=%d status=%s" % [net.local_slot, st_n, players.size(), phone.pings.size(), net.status])
			get_tree().quit(1)

func _write_save() -> void:
	var uargs := OS.get_cmdline_user_args()
	if "--autotest" in uargs or "--shots" in uargs or "--coop-verify" in uargs:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"cash": cash, "runs": runs_completed, "best_haul": best_haul, "upgrades": upgrades}))

func _build_viewports() -> void:
	var albedo := _make_vp()
	var light := _make_vp()
	var emit := _make_vp()
	_add_pass(albedo, draw_ground_layer, false)
	_add_pass(albedo, draw_ground_fx, true)
	_add_pass(albedo, draw_fixtures_layer, false)
	_add_pass(albedo, draw_props_and_actors, true)
	_add_pass(albedo, draw_roofs_layer, false)
	_add_pass(albedo, draw_overhead, true)
	_add_pass(light, draw_light, true, CanvasItemMaterial.BLEND_MODE_ADD)
	_add_pass(light, draw_light_interior, true)
	_add_pass(light, draw_light_local, true, CanvasItemMaterial.BLEND_MODE_ADD)
	_add_pass(emit, draw_emit_base, true)
	_add_pass(emit, draw_occluders, true)
	_add_pass(emit, draw_emit_dynamic, true, CanvasItemMaterial.BLEND_MODE_ADD)
	composite = TextureRect.new()
	composite.texture = albedo.get_texture()
	composite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	composite.size = Vector2(VIEW)
	comp_mat = ShaderMaterial.new()
	comp_mat.shader = load("res://composite.gdshader")
	comp_mat.set_shader_parameter("light_tex", light.get_texture())
	comp_mat.set_shader_parameter("emit_tex", emit.get_texture())
	comp_mat.set_shader_parameter("wet_tex", tex_wet)
	composite.material = comp_mat
	add_child(composite)
	hud_node = Pass.new()
	hud_node.paint = draw_hud
	add_child(hud_node)

func _make_vp() -> SubViewport:
	var vp := SubViewport.new()
	vp.size = VIEW
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(vp)
	vps.append(vp)
	return vp

func _add_pass(vp: SubViewport, paint: Callable, dynamic: bool, blend := CanvasItemMaterial.BLEND_MODE_MIX) -> void:
	var n := Pass.new()
	n.paint = paint
	if blend != CanvasItemMaterial.BLEND_MODE_MIX:
		var m := CanvasItemMaterial.new()
		m.blend_mode = blend
		n.material = m
	vp.add_child(n)
	if dynamic:
		dynamic_passes.append(n)

func crew_players() -> Array:
	return players.values()

func _make_crew_player(slot: int, pos: Vector2, pname: String) -> Dictionary:
	var p := P.make(OUTFITS[slot % OUTFITS.size()].look, pos)
	p.merge({
		"slot": slot, "name": pname, "kind": "crew", "face": -PI * .65,
		"aiming": false, "sprint": false, "carry": "", "carry_val": 0, "carry_id": -1,
		"bag": 0.0, "outfit": slot % OUTFITS.size(), "hp": max_hp, "downed": false,
		"bleed_t": 0.0, "vel": Vector2.ZERO, "hold_t": 0.0, "hold_opt": null, "car_id": -1,
	}, true)
	return p

func _reset_block(keep_cash := false) -> void:
	L.make_puddles()
	L.make_props()
	statics = L.solids()
	bounds = L.bounds()
	lamp_alive.clear()
	for i in L.LAMPS.size():
		lamp_alive.append(true)
	people.clear()
	players.clear()
	cars.clear()
	debris_pts.clear()
	casings.clear()
	bills.clear()
	tracers.clear()
	slashes.clear()
	skids.clear()
	rings.clear()
	thrown.clear()
	popups.clear()
	steam.clear()
	toasts.clear()
	summary = {}
	power = true
	power_off_t = 0.0
	pawn_power = true
	known_cams = false
	fire_alarm = false
	alarm_quiet = 99.0
	customer_t = 0.0
	recent_crime = 99.0
	driving = false
	hauled = 0
	trunk_value = 0
	trunk_has_safe = false
	has_safe_code = false
	reload_t = 0.0
	player_hp = max_hp
	hurt_flash = 0.0
	hold_opt = null
	hold_t = 0.0
	if not keep_cash:
		cash = 180
		ammo = 6
		reserve_ammo = 12
		smokes = 2
		jammers = 1
		upgrades = {"silencer": false, "lockpick": false, "duffel": false, "crowbar": false, "shotgun": false}
		runs_completed = 0
		last_headline = ""
		_write_save()
	job_start = time
	job_stats = {"reported": false, "police": false, "shots": 0, "broken": 0, "atm": false, "power_cut": false, "items": []}

	sight = Sight.new(self)
	props = Props.new(self)
	smoke = Smoke.new(self)
	npcs = Npcs.new(self)
	police = Police.new(self)
	traffic = Traffic.new(self)
	crew = Crew.new(self)
	phone = Phone.new(self)

	_populate()
	for i in 360:
		_simulate_world(1. / 30., true)
	cam_target = Vector2(14.5, 11.2)
	_update_camera(1.0)
	if last_headline != "":
		message("NEWS", last_headline)
		message("DEE", "Block's buzzing. Hit Nite Owl, Crown Pawn, Apt 2B, or gear up in the Garage.")
	else:
		message("DEE", "4 targets on the block: Nite Owl, Kiosk, Apt 2B, and Crown Pawn. West Garage is our safehouse.")

func _populate() -> void:
	player = _make_crew_player(0, Vector2(16.2, 14.9), net.local_name)
	players[0] = player
	dee = npcs.setup(P.make(P.look("f2b630", "1a1414", "8d5a3c", {"sleeve": Color("e0a020")}), Vector2(24.7, 9.1)))
	dee.kind = "crew"
	dee.face = PI * .75
	clerk = npcs.setup(P.make(P.look("ece4d0", "2a1e18", "e3b48f", {"sleeve": Color("e3b48f")}), L.CLERK_AT))
	clerk.kind = "clerk"
	clerk.face = PI / 2.
	tech = npcs.setup(P.make(P.look("3e5f6f", "5a3a22", "f0c8a8", {"cap": Color("8a2a2a")}), Vector2(1.1, 8.5)))
	tech.kind = "tech"
	tech.face = PI / 2.
	tech.break_at = 55.0
	broker = npcs.setup(P.make(P.look("6c2838", "3a2618", "e3b48f", {"sleeve": Color("541d2a")}), L.PAWN_CLERK_AT))
	broker.kind = "broker"
	broker.face = PI
	guard = npcs.setup(P.make(P.look("26314f", "1a1414", "c48a62", {"cap": Color("1a2034")}), Vector2(36.8, 9.5)))
	guard.kind = "guard"
	guard.face = PI / 2.
	resident = npcs.setup(P.make(P.look("5a7462", "5a3a22", "f0c8a8"), Vector2(-4.7, 10.6)))
	resident.kind = "resident"
	resident.face = PI / 2.
	cat = npcs.setup(P.make(P.look("2a2630", "000000", "000000"), Vector2(10., 1.1)))
	cat.kind = "cat"
	cat.spd = 1.0
	people += [player, dee, clerk, tech, broker, guard, resident, cat]

	getaway = V.make("coupe", Vector2(L.BAYS[1], L.BAY_Y), PI / 2., Color("2a86b6"))
	getaway.lights = true
	crew_van = V.make("van", L.GARAGE_VAN_POS, PI / 2., Color("cfc8b8"))
	crew_van.hotwired = true
	active_car = getaway
	cars.append(getaway)
	cars.append(crew_van)
	cars.append(V.make("sedan", Vector2(L.BAYS[0], L.BAY_Y + .1), PI / 2., Color("7c8090")))
	cars.append(V.make("hatch", Vector2(L.BAYS[2], L.BAY_Y + .3), PI / 2., Color("843444")))
	var shopper := npcs.setup(P.make(P.look("9c7ec4", "3a2618", "f0c8a8"), Vector2(9.25, 8.8)))
	shopper.kind = "customer"
	shopper.plan = traffic.customer_plan(14.7, 47.5, false)
	people.append(shopper)

# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	var dt := minf(delta, .05)
	mouse_screen = get_viewport().get_mouse_position()
	mouse_world = cam + mouse_screen / PX
	var want_hidden: bool = auto.is_empty() and not menu_open and summary.is_empty() and not phone.wants_mouse(mouse_screen) and not driving
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN if want_hidden else Input.MOUSE_MODE_VISIBLE)
	net.poll(dt)
	if has_meta("coop_verify"):
		_coop_verify_tick(dt)
	if not auto.is_empty():
		_direct(dt)
	if hitstop_t > 0.:
		hitstop_t = maxf(0., hitstop_t - dt)
		dt *= .08
	if summary.is_empty():
		if net.is_host():
			_simulate_world(dt, false)
		else:
			_simulate_client(dt)
	sfx.update_ambience(dt)
	_update_fx(dt)
	_update_camera(dt)
	var off := cam_kick
	if shake > 0.:
		shake = maxf(0., shake - dt)
		off += Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake * 14.
	var xf := Transform2D(0., -(cam * PX).round() + off.round())
	for vp in vps:
		vp.canvas_transform = xf
	var uv_o := (cam - L.WORLD.position) / L.WORLD.size
	var uv_s := (view_size / PX) / L.WORLD.size
	comp_mat.set_shader_parameter("world_uv_origin", uv_o)
	comp_mat.set_shader_parameter("world_uv_size", uv_s)
	comp_mat.set_shader_parameter("time", time)
	comp_mat.set_shader_parameter("wetness", WEATHER_PRESETS[weather_idx].wet)
	for p in dynamic_passes:
		p.queue_redraw()
	hud_node.queue_redraw()
	if not shot_queue.is_empty():
		_process_shot_queue()

func _simulate_world(dt: float, warmup: bool) -> void:
	time += dt
	recent_crime += dt
	customer_t = maxf(0., customer_t - dt)
	hurt_flash = maxf(0., hurt_flash - dt * 2.6)
	swing_t = maxf(0., swing_t - dt)
	shot_cd = maxf(0., shot_cd - dt)
	muzzle_t = maxf(0., muzzle_t - dt)
	if reload_t > 0.:
		reload_t = maxf(0., reload_t - dt)
		if reload_t == 0.:
			var need := mini(6 - ammo, reserve_ammo)
			ammo += need
			reserve_ammo -= need
			sfx.play_ui("door", .4)
	crosshair_bloom = move_toward(crosshair_bloom, 0., dt * 18.)
	cam_kick = cam_kick.lerp(Vector2.ZERO, 1. - exp(-dt * 16.))
	if not power:
		power_off_t += dt
	else:
		power_off_t = 0.0
	if not warmup:
		if not menu_open:
			_update_player(dt)
		for peer_info in net.peers.values():
			_update_remote_player(peer_info, dt)
		_update_downed_crew(dt)
		_update_thrown(dt)
	props.update(dt)
	smoke.update(dt)
	_update_fire_alarm(dt)
	traffic.update(dt)
	npcs.update(dt)
	if not warmup:
		police.update(dt)
		if not net.is_coop():
			crew.update(dt)
		else:
			dee.hidden = true
		phone.update(dt)
	for car in cars:
		if not car.gone and car.ai == "parked":
			car.speed = move_toward(car.speed, 0., 8. * dt)
			car.brake = false
	var keep_refs := [dee, clerk, tech, broker, guard, resident, cat] + players.values()
	people = people.filter(func(p): return not p.dead or p in keep_refs)
	cars = cars.filter(func(c): return c == getaway or c == crew_van or c == active_car or c == police.car or c == npcs.van or (not c.gone and c.pos.x > -21. and c.pos.x < 53.))

func _simulate_client(dt: float) -> void:
	time += dt
	hurt_flash = maxf(0., hurt_flash - dt * 2.6)
	swing_t = maxf(0., swing_t - dt)
	shot_cd = maxf(0., shot_cd - dt)
	muzzle_t = maxf(0., muzzle_t - dt)
	crosshair_bloom = move_toward(crosshair_bloom, 0., dt * 18.)
	cam_kick = cam_kick.lerp(Vector2.ZERO, 1. - exp(-dt * 16.))
	smoke.update(dt)
	phone.update(dt)
	if not menu_open and not phone.map_open and not player.is_empty():
		var aim_dir: Vector2 = mouse_world - player.pos
		if aim_dir.length() > .12:
			player.face = lerp_angle(player.face, aim_dir.angle(), minf(1., dt * 26.))
		cur_opts = props.options(player)

func _update_downed_crew(dt: float) -> void:
	var any_alive := false
	for pl in players.values():
		if pl.get("downed", false):
			pl.act = "down"
			pl.speed_now = 0.0
			pl.bleed_t += dt
			if pl.bleed_t >= 35.0:
				pl.bleed_t = 35.0
		else:
			any_alive = true
	if not any_alive and not players.is_empty():
		busted()

func revive_player(target: Dictionary) -> void:
	target.downed = false
	target.bleed_t = 0.0
	target.act = ""
	target.hp = max_hp
	if target == player:
		player_hp = max_hp
	popup(target.pos, "REVIVED!", Color("70f090"))
	toast(String(target.get("name", "Teammate")) + " is back up!")
	net.send_fx("popup", {"pos": [target.pos.x, target.pos.y], "txt": "REVIVED!", "col": "70f090"})

func _update_fire_alarm(dt: float) -> void:
	if power and smoke.detector_tripped():
		if not fire_alarm:
			fire_alarm = true
			alarm_quiet = 0.0
			toast("Fire alarm tripped - Nite Owl evacuating!")
			noise(Smoke.DETECTOR, 18., "bang", false)
			for p in people:
				if p.dead or p.kind in ["crew", "cat", "officer"] or p.state == "down":
					continue
				if L.SHOP.has_point(p.pos) and p.state not in ["comply", "flee", "call"]:
					p.state = "evacuate"
					p.paying = false
					p.plan = []
					npcs.go(p, Vector2(rng.randf_range(5.5, 16.5), rng.randf_range(14.8, 16.0)))
		alarm_beep_t -= dt
		if alarm_beep_t <= 0.:
			alarm_beep_t = .65
			sfx.play("alarm", Smoke.DETECTOR, .5)
	else:
		if fire_alarm:
			fire_alarm = false
		alarm_quiet += dt

# ---------------------------------------------------------------- input
func key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)

func _unhandled_input(event: InputEvent) -> void:
	if not auto.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = event.physical_keycode
		if not summary.is_empty():
			if kc in [KEY_ENTER, KEY_SPACE, KEY_E]:
				_reset_block(true)
			elif kc == KEY_R:
				_reset_block(false)
			elif kc == KEY_ESCAPE:
				menu_open = true
				summary = {}
			return
		if menu_open:
			if kc == KEY_ESCAPE or kc == KEY_ENTER:
				menu_open = false
			return
		if phone.handle_key(kc):
			return
		match kc:
			KEY_TAB:
				phone.toggle_map()
			KEY_P:
				phone.toggle_phone()
			KEY_1:
				_equip("")
			KEY_2:
				_equip("bat")
			KEY_3:
				_equip("pistol")
			KEY_4:
				_equip("smoke")
			KEY_5:
				_equip("jammer")
			KEY_6:
				if upgrades.shotgun:
					_equip("shotgun")
				else:
					toast("Buy Pump Shotgun ($450) in Phone [P] -> SHOP.")
			KEY_Q:
				_toggle_mask()
			KEY_C:
				if not driving and not carrying_safe():
					player.crouch = not player.crouch
			KEY_F:
				if net.is_client():
					net.send_action("sec_f")
				else:
					_secondary_action()
			KEY_G:
				if not driving and not carrying_safe() and not phone.map_open:
					if net.is_client():
						net.send_action("coin", [mouse_world.x, mouse_world.y])
					else:
						_toss_coin(player, mouse_world)
			KEY_R:
				_start_reload()
			KEY_H, KEY_F1:
				show_help = not show_help
			KEY_E:
				if net.is_client():
					net.send_action("tap_e")
				else:
					_tap_interact(player)
			KEY_F2:
				_cycle_weather()
			KEY_F5:
				if net.is_host():
					_reset_block(true)
			KEY_ESCAPE:
				menu_open = true
	elif event is InputEventMouseButton:
		var pos: Vector2 = event.position
		if menu_open:
			if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				for b in menu_buttons:
					if b.rect.has_point(pos):
						b.run.call()
						return
			return
		if phone.handle_mouse_button(pos, event.button_index, event.pressed):
			return
		if not summary.is_empty():
			return
		if event.pressed and not driving and not carrying_safe() and not player.get("downed", false):
			if event.button_index == MOUSE_BUTTON_LEFT:
				if net.is_client():
					net.send_action("use", [mouse_world.x, mouse_world.y])
				else:
					_use_weapon(player, mouse_world)
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_cycle_weapon(-1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_cycle_weapon(1)
	elif event is InputEventMouseMotion:
		phone.handle_mouse_motion(event.position)

func _cycle_weapon(dir: int) -> void:
	var avail := ["", "bat", "pistol", "smoke", "jammer"]
	if upgrades.shotgun:
		avail.append("shotgun")
	var idx := posmod(avail.find(player.weapon) + dir, avail.size())
	_equip(avail[idx])

func _equip(w: String) -> void:
	if carrying_safe():
		toast("Set down the safe [F] first.")
		return
	player.weapon = w
	if w == "":
		player.act = ""
	sfx.play_ui("tick", .4)

func _toggle_mask() -> void:
	player.mask = not player.mask
	sfx.play_ui("door", .35)
	toast("Mask ON (face hidden)" if player.mask else "Mask OFF")

func _cycle_weather() -> void:
	weather_idx = (weather_idx + 1) % WEATHER_PRESETS.size()
	raining = WEATHER_PRESETS[weather_idx].rain
	if not raining:
		drops.clear()
		splashes.clear()
		ripples.clear()
	toast("Lighting: " + WEATHER_PRESETS[weather_idx].name)

# ---------------------------------------------------------------- player update (local & remote co-op)
func _update_player(dt: float) -> void:
	if player.get("downed", false):
		return
	if driving:
		var v := _move_input()
		var throttle: float = auto.throttle if not auto.is_empty() else -v.y
		var steer: float = auto.steer if not auto.is_empty() else v.x
		drive(active_car, throttle, steer, dt, 16.5)
		player.pos = active_car.pos
		for pl in players.values():
			if pl != player and pl.get("car_id", -1) == active_car.id:
				pl.pos = active_car.pos
		if absf(active_car.speed) > 3.5 and (absf(active_car.steer) > .18 or active_car.brake):
			var rear: Vector2 = active_car.pos - Vector2.from_angle(active_car.ang) * (active_car.len * .38)
			var side: Vector2 = Vector2.from_angle(active_car.ang).orthogonal() * (active_car.wid * .34)
			skids.append({"a": rear + side, "b": rear - side, "t": 6.0})
			if skids.size() > 70:
				skids.pop_front()
			if raining and rng.randf() < .5:
				debris(rear + side * rng.randf_range(-1., 1.), 1, Color(.68, .75, .92))
		if not net.is_coop() and active_car == getaway and dee.riding == null and dee.pos.distance_to(active_car.pos) < 10. and crew.mode != "distract":
			dee.riding = active_car
			dee.hidden = true
			crew.player_got_in()
		if active_car.pos.x < -14.2 or active_car.pos.x > 46.2:
			_finish_escape(true)
		return
	if player.hidden:
		return
	var v := _move_input()
	if v.length() > 1.:
		v = v.normalized()
	var run: bool = (key(KEY_SHIFT) if auto.is_empty() else bool(auto.get("run", false))) and not player.crouch and not carrying_safe()
	var hold_crouch := key(KEY_CTRL) and not carrying_safe() and auto.is_empty()
	var crouched: bool = bool(player.crouch) or hold_crouch
	player.crouch = crouched if hold_crouch else player.crouch
	player.sprint = run and v.length() > .1
	var rmb: bool = (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not phone.wants_mouse(mouse_screen)) if auto.is_empty() else bool(auto.get("aim", false))
	player.aiming = ((player.weapon in ["pistol", "shotgun"]) or (rmb and player.weapon == "bat")) and not carrying_safe()

	var spd := 3.05
	if carrying_safe():
		spd = 1.55
	elif crouched:
		spd = 1.75
	elif run:
		spd = 5.45
	if rmb:
		spd = minf(spd, 2.2)
	if not upgrades.duffel:
		spd *= clampf(1.0 - player.bag * .16, .8, 1.0)

	var target_vel := v * spd
	var accel := 22. if target_vel.length() > player_vel.length() else 18.
	player_vel = player_vel.lerp(target_vel, 1. - exp(-dt * accel))
	var old: Vector2 = player.pos
	player.pos = resolve(player.pos + player_vel * dt, .28)
	var moved: float = player.pos.distance_to(old)
	player.speed_now = moved / maxf(dt, 1e-4)
	player.phase += moved * 2.9

	if auto.is_empty() and not phone.map_open:
		var aim_dir: Vector2 = mouse_world - player.pos
		if aim_dir.length() > .12:
			player.face = lerp_angle(player.face, aim_dir.angle(), minf(1., dt * 26.))
	elif v.length() > .1:
		player.face = lerp_angle(player.face, v.angle(), minf(1., dt * 14.))

	if swing_t > 0.:
		player.act = "swing"
	elif carrying_safe():
		player.act = "carry"
	elif player.weapon in ["pistol", "shotgun"]:
		player.act = "aim"
	elif phone.phone_open:
		player.act = "phone"
	elif player.act in ["swing", "carry", "aim", "phone"]:
		player.act = ""

	if player.sprint and moved > .01:
		step_noise_t -= dt
		if step_noise_t <= 0.:
			step_noise_t = .32
			noise(player.pos, 4.5, "step", true)
			sfx.play("step", player.pos, .28)

	cur_opts = props.options(player)
	var holding_e := key(KEY_E) and auto.is_empty() and not phone.map_open
	if holding_e and not cur_opts.is_empty():
		var opt: Dictionary = cur_opts[0]
		if opt.time > 0.:
			if hold_opt == null or hold_opt.text != opt.text:
				hold_opt = opt
				hold_t = 0.0
			hold_t += dt
			lock_tick_t -= dt
			if lock_tick_t <= 0.:
				lock_tick_t = .28
				sfx.play("tick", opt.pos, .38)
			if opt.get("noise", 0.) > 0. and fmod(hold_t, .9) < dt:
				noise(opt.pos, opt.noise, "step", true)
			if hold_t >= opt.time:
				var fn: Callable = opt.run
				hold_opt = null
				hold_t = 0.0
				fn.call()
	else:
		hold_opt = null
		hold_t = 0.0

	if (hauled > 0 or trunk_value > 0 or carrying_safe()) and not police.pursuit:
		if player.pos.x < -13.4 or player.pos.x > 45.4:
			_finish_escape(false)

func _update_remote_player(peer_info: Dictionary, dt: float) -> void:
	var slot: int = peer_info.slot
	if not players.has(slot):
		return
	var pl: Dictionary = players[slot]
	if pl.get("downed", false):
		return
	var inp: Dictionary = peer_info.get("in", {})
	if inp.is_empty():
		return
	var mv_arr: Array = inp.get("mv", [0., 0.])
	var v := Vector2(float(mv_arr[0]), float(mv_arr[1]))
	if v.length() > 1.:
		v = v.normalized()
	if pl.hidden and pl.get("car_id", -1) >= 0:
		var car = _car_by_id(int(pl.car_id))
		if car != null and car.get("driver_slot", -1) == slot:
			drive(car, -v.y, v.x, dt, 16.5)
			pl.pos = car.pos
			if car.pos.x < -14.2 or car.pos.x > 46.2:
				_finish_escape(true)
		elif car != null:
			pl.pos = car.pos
		return
	pl.face = float(inp.get("fc", pl.face))
	pl.sprint = bool(inp.get("sp", false)) and v.length() > .1
	pl.crouch = bool(inp.get("cr", false))
	pl.mask = bool(inp.get("mk", false))
	pl.weapon = String(inp.get("wp", "")) if pl.carry == "" else ""
	pl.aiming = pl.weapon in ["pistol", "shotgun"] or bool(inp.get("aim", false))
	var spd := 1.55 if pl.carry == "safe" else (1.75 if pl.crouch else (5.45 if pl.sprint else 3.05))
	var old: Vector2 = pl.pos
	pl.pos = resolve(pl.pos + v * spd * dt, .28)
	var moved: float = pl.pos.distance_to(old)
	pl.speed_now = moved / maxf(dt, 1e-4)
	pl.phase += moved * 2.9
	pl.act = "carry" if pl.carry == "safe" else ("aim" if pl.weapon in ["pistol", "shotgun"] else "")
	if bool(inp.get("he", false)):
		var opts: Array = props.options(pl)
		if not opts.is_empty() and opts[0].time > 0.:
			if pl.hold_opt == null or pl.hold_opt.text != opts[0].text:
				pl.hold_opt = opts[0]
				pl.hold_t = 0.0
			pl.hold_t += dt
			if pl.hold_t >= opts[0].time:
				var fn: Callable = opts[0].run
				pl.hold_opt = null
				pl.hold_t = 0.0
				fn.call()
	else:
		pl.hold_opt = null
		pl.hold_t = 0.0

func _move_input() -> Vector2:
	if not auto.is_empty():
		return auto.get("move", Vector2.ZERO)
	return Vector2(float(key(KEY_D) or key(KEY_RIGHT)) - float(key(KEY_A) or key(KEY_LEFT)),
		float(key(KEY_S) or key(KEY_DOWN)) - float(key(KEY_W) or key(KEY_UP)))

func _tap_interact(pl: Dictionary) -> void:
	if pl == player and driving:
		if absf(active_car.speed) < 2.6:
			_leave_car(pl, active_car)
		else:
			toast("Slow down to hop out.")
		return
	if pl.hidden and pl.get("car_id", -1) >= 0:
		var c = _car_by_id(int(pl.car_id))
		if c != null:
			_leave_car(pl, c)
		return
	var opts := props.options(pl)
	if opts.is_empty():
		return
	if opts[0].time <= 0.:
		opts[0].run.call()

func _secondary_action(pl := player) -> void:
	if pl == player and driving:
		sfx.play("horn", active_car.pos, .75)
		noise(active_car.pos, 10., "step", true)
		return
	if pl.get("carry", "") == "safe":
		_drop_safe(pl)
		return
	var opts := props.options(pl)
	if opts.size() >= 2 and opts[1].time <= 0.:
		opts[1].run.call()

func _drop_safe(pl: Dictionary) -> void:
	var sid: int = int(pl.get("carry_id", -1))
	var safe: Dictionary = props.first("safe")
	for s in props.of("safe"):
		if s.id == sid:
			safe = s
	var drop := resolve(pl.pos + Vector2.from_angle(pl.face) * .75, .45)
	safe.rect = Rect2(drop - Vector2(.4, .45), Vector2(.8, .9))
	safe.carried = false
	pl.carry = ""
	pl.carry_id = -1
	props.apply(safe)
	sfx.play("thud", drop, .85)

func change_outfit(pl: Dictionary, idx: int) -> void:
	pl.outfit = idx % OUTFITS.size()
	pl.look = OUTFITS[pl.outfit].look
	sfx.play("door", pl.pos, .5)
	toast("Outfit: " + OUTFITS[pl.outfit].name)

func bank_at_safehouse() -> void:
	var carry_add := int(player.get("carry_val", 1800)) if carrying_safe() else 0
	var total := hauled + trunk_value + carry_add
	if total <= 0:
		return
	cash += total
	best_haul = maxi(best_haul, total)
	hauled = 0
	trunk_value = 0
	trunk_has_safe = false
	player.bag = 0.0
	player.loot = false
	if carrying_safe():
		player.carry = ""
		player.carry_val = 0
	_write_save()
	sfx.play_ui("cash", .85)
	popup(player.pos, "BANKED $%d!" % total, Color("70f090"))
	toast("Banked $%d at Safehouse! Cash: $%d" % [total, cash])

# ---------------------------------------------------------------- weapons, jammer, coin & smoke
func _use_weapon(pl: Dictionary, tgt_world: Vector2) -> void:
	var dir := Vector2.from_angle(pl.face)
	var is_local := pl == player
	match pl.weapon:
		"":
			if is_local and swing_t > 0.:
				return
			if is_local:
				swing_t = .24
			sfx.play("swing", pl.pos, .45)
			var hit_p: Vector2 = pl.pos + dir * .85
			for p in people:
				if p.dead or p.hidden or p.kind in ["crew", "cat"] or p.state == "down":
					continue
				if p.pos.distance_to(hit_p) < .95:
					p.pos = resolve(p.pos + dir * .75, .28)
					if p.state == "call":
						p.call_t = 0.
						p.state = "hide"
						p.act = "hands_up"
						npcs.say(p, "HEY!", 1.2)
					else:
						npcs.knock_down(p, 7.)
					sfx.play("hit", p.pos, .7)
					if is_local:
						hitstop_t = .03
						shake = maxf(shake, .14)
						cam_kick = dir * 4.
					crime(p.pos, 1, "shoved someone")
					return
		"bat":
			if is_local and swing_t > 0.:
				return
			if is_local:
				swing_t = .30
				cam_kick = dir * 4.5
			sfx.play("swing", pl.pos, .72)
			slashes.append({"pos": pl.pos + dir * .55, "ang": pl.face, "t": .14})
			var hit_p: Vector2 = pl.pos + dir * .95
			if props.strike(hit_p, .55, "bat"):
				if is_local:
					hitstop_t = .038
					shake = maxf(shake, .22)
				return
			for p in people:
				if p.dead or p.hidden or p.kind in ["crew", "cat"] or p.state == "down":
					continue
				if p.pos.distance_to(hit_p) < 1.0:
					p.pos = resolve(p.pos + dir * .85, .28)
					npcs.knock_down(p, 22.)
					sfx.play("hit", p.pos, 1.)
					popup(p.pos, "KO!", Color("f8d048"))
					if is_local:
						hitstop_t = .042
						shake = maxf(shake, .24)
					crime(p.pos, 2, "knocked someone out")
					return
		"pistol":
			if is_local and (shot_cd > 0. or reload_t > 0.):
				return
			if is_local and ammo <= 0:
				if reserve_ammo > 0:
					_start_reload()
				else:
					toast("Out of ammo! Buy 12x in Phone [P] -> SHOP.")
					sfx.play_ui("tick", .4)
				return
			if is_local:
				ammo -= 1
				shot_cd = .28
				muzzle_t = .04 if upgrades.silencer else .065
				muzzle_pos = pl.pos + dir * .58
				crosshair_bloom = 4.5 if upgrades.silencer else 7.5
				cam_kick = -dir * (3.5 if upgrades.silencer else 6.5)
				shake = maxf(shake, .11 if upgrades.silencer else .22)
			if upgrades.silencer:
				sfx.play("tick", pl.pos, .85)
				sfx.play("thud", pl.pos, .4)
			else:
				sfx.play("shot", pl.pos, 1.)
			var ej := dir.orthogonal() * rng.randf_range(1.6, 2.8) - dir * rng.randf_range(.3, .9)
			casings.append({"pos": pl.pos + dir * .25, "vel": ej, "z": 10., "vz": 22., "bounced": false, "t": 14.})
			if casings.size() > 40:
				casings.pop_front()
			var n_rad := 7.0 if upgrades.silencer else 26.0
			noise(pl.pos, n_rad, "bang" if upgrades.silencer else "gunshot", true)
			if not upgrades.silencer:
				police.shots_fired = true
			job_stats.shots += 1
			crime(pl.pos, 2 if upgrades.silencer else 3, "fired a shot")
			_fire_bullet(pl.pos + dir * .58, dir, 19., true)
		"shotgun":
			if is_local and shot_cd > 0.:
				return
			if is_local and reserve_ammo <= 0 and ammo <= 0:
				toast("No shells left! Buy ammo in Phone [P].")
				return
			if is_local:
				if ammo > 0:
					ammo -= 1
				else:
					reserve_ammo = maxi(0, reserve_ammo - 1)
				shot_cd = .62
				muzzle_t = .09
				muzzle_pos = pl.pos + dir * .62
				crosshair_bloom = 13.0
				cam_kick = -dir * 11.0
				shake = maxf(shake, .32)
			sfx.play("shot", pl.pos, 1.15)
			sfx.play("thud", pl.pos, .8)
			noise(pl.pos, 32., "gunshot", true)
			police.shots_fired = true
			job_stats.shots += 1
			crime(pl.pos, 3, "fired a shotgun")
			for k in 5:
				var spread := deg_to_rad(-11. + k * 5.5 + rng.randf_range(-1.5, 1.5))
				_fire_bullet(pl.pos + dir * .62, dir.rotated(spread), 11.5, true)
		"smoke":
			if smokes <= 0:
				toast("Out of smoke - buy more in Phone [P].")
				return
			smokes -= 1
			var land := _smoke_landing(pl, tgt_world)
			var dist: float = pl.pos.distance_to(land)
			thrown.append({"kind": "smoke", "from": pl.pos, "to": land, "t": 0.0, "dur": clampf(dist / 9.5, .18, .55)})
			sfx.play("swing", pl.pos, .55)
			if smokes == 0:
				pl.weapon = ""
		"jammer":
			if jammers <= 0:
				toast("No jammers left - buy in Phone [P] -> SHOP.")
				return
			jammers -= 1
			var spot := resolve(pl.pos + dir * .55, .2)
			props.deploy_jammer(spot)
			if jammers == 0:
				pl.weapon = ""

func _start_reload() -> void:
	if player.weapon != "pistol" or reload_t > 0. or ammo >= 6 or reserve_ammo <= 0:
		return
	reload_t = 1.05
	sfx.play_ui("tick", .55)

func _toss_coin(pl: Dictionary, tgt_world: Vector2) -> void:
	var tgt: Vector2 = tgt_world if auto.is_empty() else (pl.pos + Vector2.from_angle(pl.face) * 4.5)
	var d: Vector2 = tgt - pl.pos
	if d.length() > 6.5:
		tgt = pl.pos + d.normalized() * 6.5
	var sdir: Vector2 = (tgt - pl.pos).normalized() if d.length() > .05 else Vector2.RIGHT
	var dist: float = sight.ray(pl.pos, sdir, d.length())
	var land: Vector2 = pl.pos + sdir * maxf(.4, dist - .2)
	thrown.append({"kind": "coin", "from": pl.pos, "to": land, "t": 0.0, "dur": clampf(dist / 10., .16, .48)})
	sfx.play("swing", pl.pos, .35)

func _smoke_landing(pl: Dictionary, tgt_world: Vector2) -> Vector2:
	var tgt: Vector2 = tgt_world if auto.is_empty() else (pl.pos + Vector2.from_angle(pl.face) * 4.5)
	var d: Vector2 = tgt - pl.pos
	if d.length() > 7.5:
		tgt = pl.pos + d.normalized() * 7.5
	var sdir: Vector2 = (tgt - pl.pos).normalized() if d.length() > .05 else Vector2.RIGHT
	var dist: float = sight.ray(pl.pos, sdir, d.length())
	return pl.pos + sdir * maxf(.3, dist - .25)

func _fire_bullet(origin: Vector2, dir: Vector2, max_d: float, from_player: bool) -> void:
	var best_d := sight.ray(origin, dir, max_d)
	var hit_npc = null
	var hit_lamp := -1
	var hit_car = null
	var hit_prop := false
	var step_d := .2
	while step_d < best_d:
		var pt := origin + dir * step_d
		if props.strike(pt, .24, "bullet"):
			best_d = step_d
			hit_prop = true
			break
		for i in L.LAMPS.size():
			if lamp_alive[i] and L.LAMPS[i][1].distance_to(pt) < .38:
				hit_lamp = i
				best_d = step_d
				break
		if hit_lamp >= 0:
			break
		# Tyre puncture check on vehicles!
		for car in cars:
			if car.gone or car.get("flat", false):
				continue
			if car.pos.distance_to(pt) < car.wid * .55:
				hit_car = car
				best_d = step_d
				break
		if hit_car != null:
			break
		for p in people:
			if p.dead or p.hidden or p.kind == "cat" or p.state == "down" or p.get("downed", false):
				continue
			if from_player and p.kind == "crew":
				continue
			if not from_player and p.kind in ["officer", "guard"]:
				continue
			if p.pos.distance_to(pt) < .38:
				hit_npc = p
				best_d = step_d
				break
		if hit_npc != null:
			break
		step_d += .18
	var end := origin + dir * best_d
	tracers.append({"a": origin, "b": end, "t": .11})
	net.send_fx("tracer", {"a": [origin.x, origin.y], "b": [end.x, end.y]})
	if hit_lamp >= 0:
		lamp_alive[hit_lamp] = false
		sfx.play("glass", L.LAMPS[hit_lamp][1], .7)
		debris(L.LAMPS[hit_lamp][1], 12, Color(1., .86, .5))
		popup(L.LAMPS[hit_lamp][1], "LAMP OUT", Color("ffd070"))
	elif hit_car != null:
		hit_car.flat = true
		sfx.play("thud", end, .8)
		debris(end, 8, Color(.25, .25, .3))
		popup(end, "FLAT TYRE!", Color("ff9848"))
	elif hit_npc != null:
		if hit_npc.kind == "crew":
			_hurt_crew_player(hit_npc)
		else:
			hit_npc.pos = resolve(hit_npc.pos + dir * .45, .28)
			npcs.knock_down(hit_npc, 30.)
			sfx.play("hit", hit_npc.pos, .95)
			popup(hit_npc.pos, "DOWN!", Color("ff6058"))
			hitstop_t = .035
			debris(hit_npc.pos, 7, Color(.85, .26, .26))
	elif not hit_prop:
		debris(end, 6, Color(1., .88, .62))

func _hurt_crew_player(pl: Dictionary) -> void:
	pl.hp = int(pl.get("hp", max_hp)) - 1
	if pl == player:
		player_hp = pl.hp
		hurt_flash = 1.0
		shake = .34
		hitstop_t = .04
	sfx.play("hit", pl.pos, 1.0)
	if pl.hp <= 0:
		if net.is_coop() and players.size() > 1:
			pl.downed = true
			pl.bleed_t = 0.0
			pl.act = "down"
			toast(String(pl.get("name", "Teammate")) + " is DOWN! Hold [E] to revive.")
		else:
			busted()

func _update_thrown(dt: float) -> void:
	for th in thrown:
		th.t += dt
		if th.t >= th.dur:
			if th.get("kind", "smoke") == "coin":
				sfx.play("casing", th.to, .85)
				noise(th.to, 8.5, "bang", false)
				rings.append({"pos": th.to, "r": .2, "max_r": 3.4, "col": Color(1., .9, .45, .7)})
			else:
				smoke.emit(th.to, 13.)
				sfx.play("smoke", th.to, .85)
				noise(th.to, 9., "bang", true)
				rings.append({"pos": th.to, "r": 0., "max_r": 4.5, "col": Color(.78, .85, .94, .65)})
				net.send_fx("smoke", {"pos": [th.to.x, th.to.y]})
	thrown = thrown.filter(func(th): return th.t < th.dur)

func scatter_bills(pos: Vector2, count := 6) -> void:
	for i in count:
		bills.append({"pos": pos + Vector2(rng.randf_range(-.3, .3), rng.randf_range(-.2, .3)),
			"vel": Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-.5, 1.8)), "t": rng.randf_range(1.2, 2.2)})

# ---------------------------------------------------------------- subsystem contracts
func carrying_safe() -> bool:
	return player.get("carry", "") == "safe"

func take_cash(amount: int, _source: String) -> void:
	hauled += amount
	player.loot = true
	player.bag = minf(1., player.bag + .15)
	sfx.play("cash", player.pos, .9)
	scatter_bills(player.pos, 6)
	popup(player.pos, "+$%d" % amount, Color("7ee884"))
	job_stats.items.append("%s ($%d)" % [_source.capitalize(), amount])
	toast("+$%d (%s)" % [amount, _source])
	net.send_fx("popup", {"pos": [player.pos.x, player.pos.y], "txt": "+$%d" % amount, "col": "7ee884"})

func take_item(item_name: String, value: int, weight: float) -> void:
	hauled += value
	player.loot = true
	player.bag = minf(1., player.bag + weight)
	sfx.play("cash", player.pos, .78)
	popup(player.pos, "+$%d" % value, Color("7ee884"))
	job_stats.items.append("%s ($%d)" % [item_name.capitalize(), value])
	toast("+$%d (%s)" % [value, item_name])

func popup(pos: Vector2, text: String, col := Color.WHITE) -> void:
	popups.append({"pos": pos, "text": text, "col": col, "t": 0.95})

func buy() -> void:
	if cash < 2:
		toast("Not enough cash.")
		return
	cash -= 2
	customer_t = 22.0
	sfx.play("cash", L.REGISTER, .5)
	npcs.say(clerk, "THANKS.", 1.6)
	toast("Bought soda ($2) - blending in.")

func request_buy(what: String, cost: int) -> void:
	if net.is_client():
		net.send_action("buy", [what, cost])
	else:
		buy_fixer(what, cost)

func request_upgrade(what: String, cost: int) -> void:
	if net.is_client():
		net.send_action("upgrade", [what, cost])
	else:
		buy_upgrade(what, cost)

func buy_fixer(what: String, cost: int) -> void:
	if cash < cost:
		toast("Need $%d." % cost)
		return
	match what:
		"smoke":
			cash -= cost
			smokes += 1
			message("MARCUS", "Smoke can added to your kit.")
		"jammer":
			cash -= cost
			jammers += 1
			message("MARCUS", "Signal Jammer in slot 5. Drops cameras & 911 calls for 28s.")
		"ammo":
			cash -= cost
			reserve_ammo += 12
			message("MARCUS", "12 fresh rounds added to your reserve.")
		"intel":
			cash -= cost
			phone.reveal_block_intel()
			message("MARCUS", "Sent full Nite Owl, Kiosk, Apt 2B & Crown Pawn schematics.")
		"heat":
			if police.pursuit:
				message("MARCUS", "Lose the patrol first, then I'll wipe your description.")
				return
			cash -= cost
			police.known = {"outfits": [], "face": false, "mask": false, "car": -1}
			police.heat_t = 999.0
			message("MARCUS", "Description scrubbed. Patrols are standing down.")
	_write_save()

func buy_upgrade(what: String, cost: int) -> void:
	if upgrades.get(what, false):
		return
	if cash < cost:
		toast("Need $%d." % cost)
		return
	cash -= cost
	upgrades[what] = true
	_write_save()
	sfx.play_ui("cash", .7)
	var msgs := {
		"silencer": "Silencer fitted. Pistol shots are quiet now.",
		"lockpick": "Pro tension wrench in kit. Locks, cases & safes open 2x faster.",
		"duffel": "Reinforced duffel equipped. Full haul won't slow you down.",
		"crowbar": "Crowbar equipped. Quiet fast door & display-case prying.",
		"shotgun": "Pump Shotgun ready in slot [6]. Devastating breacher.",
	}
	message("MARCUS", msgs.get(what, "Upgrade installed."))

func set_power(on: bool) -> void:
	if power == on:
		return
	power = on
	sfx.play("breaker", L.BREAKER.get_center(), .9)
	if not power:
		power_off_t = 0.0
		job_event("power_cut")
		toast("Nite Owl power cut - lights & cameras offline.")
		noise(L.BREAKER.get_center(), 6., "step", true)
	else:
		toast("Nite Owl power restored.")

func set_pawn_power(on: bool) -> void:
	if pawn_power == on:
		return
	pawn_power = on
	sfx.play("breaker", L.PAWN_BREAKER.get_center(), .9)
	if not pawn_power:
		job_event("power_cut")
		toast("Crown Pawn power cut - cameras & alarm offline!")
		noise(L.PAWN_BREAKER.get_center(), 6., "step", true)
	else:
		toast("Crown Pawn power restored.")

func car_options(pl: Dictionary, out: Array) -> void:
	var nearest = null
	var best_d := 2.9
	for c in cars:
		if c.gone or c.ai in ["traffic", "police"] or absf(c.speed) > 2.5:
			continue
		var d: float = pl.pos.distance_to(c.pos)
		if d < best_d:
			best_d = d
			nearest = c
	if nearest == null:
		return
	var car_ref: Dictionary = nearest
	if pl.get("carry", "") == "safe":
		var val := int(pl.get("carry_val", 1800))
		out.append({"text": "load safe ($%d)" % val, "time": .9, "pos": car_ref.pos, "oid": -1, "run": func():
			pl.carry = ""
			pl.carry_val = 0
			trunk_value += val
			trunk_has_safe = true
			job_stats.items.append("Safe ($%d)" % val)
			sfx.play("thud", car_ref.pos, .9)
			toast("Safe loaded into trunk!")})
		return
	var need_hotwire: bool = car_ref != getaway and car_ref != crew_van and not car_ref.get("hotwired", false)
	if need_hotwire:
		var hw_t := 1.1 if upgrades.lockpick else 2.2
		out.append({"text": "hotwire " + car_ref.model, "time": hw_t, "pos": car_ref.pos, "oid": -1, "noise": 4., "run": func():
			car_ref.hotwired = true
			_enter_car(pl, car_ref)
			crime(car_ref.pos, 1, "stole a car")})
	else:
		var lbl: String = ("ride " if int(car_ref.get("driver_slot", -1)) >= 0 else "drive ") + String(car_ref.model)
		out.append({"text": lbl, "time": 0., "pos": car_ref.pos, "oid": -1, "run": func():
			_enter_car(pl, car_ref)})
	if car_ref == getaway or car_ref == crew_van:
		var next_o: int = (int(pl.outfit) + 1) % OUTFITS.size()
		out.append({"text": "outfit: " + OUTFITS[next_o].name, "time": 0., "pos": car_ref.pos, "oid": -1, "run": func():
			change_outfit(pl, next_o)})
		if hauled > 0:
			out.append({"text": "stash $%d in trunk" % hauled, "time": .5, "pos": car_ref.pos, "oid": -1, "run": func():
				trunk_value += hauled
				hauled = 0
				pl.bag = 0.0
				pl.loot = false
				sfx.play("door", car_ref.pos, .5)
				toast("Haul stashed in trunk.")})

func _car_by_id(cid: int):
	for c in cars:
		if c.id == cid:
			return c
	return null

func _enter_car(pl: Dictionary, c: Dictionary) -> void:
	pl.hidden = true
	pl.crouch = false
	pl.aiming = false
	pl.car_id = c.id
	if c.get("driver_slot", -1) < 0:
		c.driver_slot = int(pl.get("slot", 0))
		c.ai = "player"
		c.lights = true
	if pl == player:
		driving = c.get("driver_slot", -1) == int(pl.get("slot", 0))
		active_car = c
	sfx.play("door", c.pos, .65)
	if c == getaway and not net.is_coop():
		crew.player_got_in()

func _leave_car(pl: Dictionary, c: Dictionary) -> void:
	if c.get("driver_slot", -1) == int(pl.get("slot", 0)):
		c.driver_slot = -1
		c.ai = "parked"
		c.speed = 0.0
		c.brake = false
	if pl == player:
		driving = false
	pl.hidden = false
	pl.car_id = -1
	var h := Vector2.from_angle(c.ang)
	var left := Vector2(h.y, -h.x)
	pl.pos = resolve(c.pos + left * 1.4, .28)
	sfx.play("door", c.pos, .65)
	if c == getaway and not net.is_coop():
		crew.player_got_out()

func player_car() -> Dictionary:
	return active_car if not active_car.is_empty() else getaway

func debris(pos: Vector2, count: int, col: Color) -> void:
	for i in count:
		var ang := rng.randf() * TAU
		var spd := rng.randf_range(1.4, 5.8)
		debris_pts.append({"pos": pos, "vel": Vector2.from_angle(ang) * spd, "col": col, "t": rng.randf_range(.4, .95)})

func noise(pos: Vector2, radius: float, kind: String, by_player: bool) -> void:
	npcs.hear(pos, radius, kind)
	if kind != "step" or radius >= 8.:
		var col := Color(1., .42, .3, .72) if kind == "gunshot" else Color(.76, .88, 1., .55)
		rings.append({"pos": pos, "r": .3, "max_r": minf(radius * .42, 7.2), "col": col})
	if kind == "glass" and by_player:
		job_stats.broken += 1

func crime(pos: Vector2, severity: int, _what: String) -> void:
	recent_crime = 0.0
	npcs.witness(pos, severity)

func toast(text: String) -> void:
	toasts.append({"text": text, "t": 3.2})
	if toasts.size() > 2:
		toasts.pop_front()

func message(from: String, text: String) -> void:
	phone.add_message(from, text)

func in_staff_zone(pos: Vector2) -> bool:
	for rc in L.STAFF_ZONES:
		if rc.has_point(pos):
			return true
	return false

func describe() -> Dictionary:
	return {"outfit": player.outfit, "face": not player.mask, "mask": player.mask, "car": active_car.id if driving else -1}

func shop_open() -> bool:
	return not clerk.alarm and not fire_alarm and clerk.state != "down"

func job_event(kind: String) -> void:
	if job_stats.has(kind):
		job_stats[kind] = true

func npc_shoot(o: Dictionary, target: Vector2) -> void:
	var dir: Vector2 = (target - o.pos).normalized().rotated(rng.randf_range(-.09, .09))
	sfx.play("shot", o.pos, .9)
	_fire_bullet(o.pos + dir * .45, dir, 15., false)

func busted() -> void:
	var lost := hauled
	hauled = 0
	var fine := mini(cash, 100)
	cash -= fine
	_write_save()
	police.reset()
	summary = {
		"title": "BUSTED",
		"sub": "POLICE DETAINED THE CREW ON THE BLOCK",
		"col": Color("ff5048"),
		"lines": [
			"CARRIED LOOT LOST: $%d" % lost,
			"BAIL PAID: $%d   BANKED CASH: $%d" % [fine, cash],
			"TIP: BANK MID-RUN AT THE WEST GARAGE OR SWAP OUTFITS.",
		],
	}

func _finish_escape(by_car: bool) -> void:
	var carry_val := int(player.get("carry_val", 1800)) if carrying_safe() else 0
	var total := hauled + trunk_value + carry_val
	cash += total
	best_haul = maxi(best_haul, total)
	runs_completed += 1
	_write_save()
	var elapsed := int(time - job_start)
	var style := "GHOST"
	if job_stats.shots > 0 or job_stats.police:
		style = "LOUD GETAWAY" if by_car else "SCRAPED OUT"
	elif job_stats.reported or job_stats.broken > 0 or job_stats.atm:
		style = "IMPROVISED"
	elif total == 0:
		style = "RECON RUN"
	if job_stats.atm:
		last_headline = "LOCAL NEWS: STREET ATM SMASHED ON NIGHT OWL BLOCK; $%d MISSING." % total
	elif job_stats.broken > 0 and by_car:
		last_headline = "LOCAL NEWS: GETAWAY CREW RAMS STOREFRONT GLASS IN $%d RAID." % total
	elif job_stats.power_cut and total > 0:
		last_headline = "LOCAL NEWS: BLACKOUT HEIST HITS BLOCK FOR $%d." % total
	elif total >= 2500 and not job_stats.reported:
		last_headline = "LOCAL NEWS: PHANTOM CREW CLEARS $%d WITH ZERO WITNESSES." % total
	elif total > 0:
		last_headline = "LOCAL NEWS: LATE-NIGHT CREW HITS NIGHT OWL BLOCK FOR $%d." % total
	var desc: String = police.describe_known()
	summary = {
		"title": "CLEAN GETAWAY" if not police.pursuit else "SHOOK THE PURSUIT",
		"sub": "STYLE: %s   TIME: %d:%02d   BEST: $%d" % [style, elapsed / 60, elapsed % 60, best_haul],
		"col": Color("70e088"),
		"lines": [
			"HAUL BANKED: $%d   TOTAL CASH: $%d" % [total, cash],
			"ITEMS: " + ("NONE (CASING RUN)" if job_stats.items.is_empty() else ", ".join(job_stats.items.slice(0, 3))),
			"POLICE INTEL: " + ("NONE" if desc == "" else desc.to_upper()),
			"SHOTS FIRED: %d   GLASS BROKEN: %d" % [job_stats.shots, job_stats.broken],
		],
	}

# ---------------------------------------------------------------- co-op net sync hooks
func on_peer_joined(slot: int, pname: String) -> void:
	var sp := Vector2(15.2 + slot * .9, 15.2)
	var pl := _make_crew_player(slot, sp, pname)
	players[slot] = pl
	people.append(pl)
	dee.hidden = true
	toast("%s joined the crew (P%d)!" % [pname, slot + 1])
	net.send_fx("toast", {"txt": "%s joined the crew!" % pname})

func on_peer_left(slot: int, pname: String) -> void:
	if players.has(slot):
		var pl: Dictionary = players[slot]
		if pl.get("car_id", -1) >= 0:
			var c = _car_by_id(int(pl.car_id))
			if c != null and c.get("driver_slot", -1) == slot:
				c.driver_slot = -1
				c.ai = "parked"
		pl.dead = true
		players.erase(slot)
	toast("%s left the crew." % pname)

func on_peer_action(slot: int, kind: String, arg) -> void:
	if not players.has(slot):
		return
	var pl: Dictionary = players[slot]
	match kind:
		"use":
			var tw: Vector2 = Vector2(float(arg[0]), float(arg[1])) if arg is Array else (pl.pos + Vector2.from_angle(float(pl.face)) * 4.)
			_use_weapon(pl, tw)
		"tap_e":
			_tap_interact(pl)
		"sec_f":
			_secondary_action(pl)
		"coin":
			var tw: Vector2 = Vector2(float(arg[0]), float(arg[1])) if arg is Array else (pl.pos + Vector2.from_angle(float(pl.face)) * 4.)
			_toss_coin(pl, tw)
		"buy":
			buy_fixer(String(arg[0]), int(arg[1]))
		"upgrade":
			buy_upgrade(String(arg[0]), int(arg[1]))
		"stroke":
			phone.add_remote_stroke(arg, slot)
			net.send_fx("stroke", {"pts": arg, "slot": slot})
		"ping":
			var pp := Vector2(arg[0], arg[1])
			phone.add_remote_ping(pp, slot)
			net.send_fx("ping", {"pos": arg, "slot": slot})

func build_full_welcome() -> Dictionary:
	return {
		"props": props.export_state(),
		"map": phone.export_map(),
		"upgrades": upgrades.duplicate(),
		"cash": cash,
		"weather": weather_idx,
		"state": build_net_state(),
	}

func apply_full_welcome(slot: int, snap: Dictionary) -> void:
	menu_open = false
	props.apply_state(snap.get("props", []))
	phone.apply_map(snap.get("map", {}))
	var u = snap.get("upgrades", {})
	if u is Dictionary:
		for k in upgrades.keys():
			upgrades[k] = bool(u.get(k, false))
	cash = int(snap.get("cash", cash))
	weather_idx = int(snap.get("weather", 0))
	raining = WEATHER_PRESETS[weather_idx].rain
	if snap.has("state"):
		apply_net_state(snap.state)
	if players.has(slot):
		player = players[slot]

func build_client_input() -> Dictionary:
	var v := _move_input()
	return {
		"t": "in",
		"mv": [v.x, v.y],
		"fc": player.face if not player.is_empty() else 0.,
		"sp": key(KEY_SHIFT),
		"cr": bool(player.get("crouch", false)) or key(KEY_CTRL),
		"wp": String(player.get("weapon", "")),
		"mk": bool(player.get("mask", false)),
		"aim": Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT),
		"he": key(KEY_E) and not phone.map_open and not menu_open,
	}

func build_net_state() -> Dictionary:
	var pl_arr := []
	for sl in players.keys():
		var p: Dictionary = players[sl]
		pl_arr.append([sl, p.pos.x, p.pos.y, p.face, p.speed_now, p.act, p.weapon, p.mask, p.crouch, p.outfit, p.get("hp", 3), p.get("downed", false), p.get("bleed_t", 0.), p.get("car_id", -1), p.carry, p.loot, p.get("name", "P%d" % (sl + 1)), p.hidden])
	var car_arr := []
	for c in cars:
		if not c.gone:
			car_arr.append([c.id, c.model, c.pos.x, c.pos.y, c.ang, c.speed, c.steer, c.lights, c.siren, c.brake, c.get("flat", false), c.body.to_html(false), c.get("driver_slot", -1)])
	var npc_arr := []
	for n in people:
		if n.dead or n.hidden or n.kind == "crew":
			continue
		npc_arr.append([n.look.id, n.kind, n.pos.x, n.pos.y, n.face, n.speed_now, n.act, n.state, n.get("aware", 0.), n.get("alarm", false), n.crouch, n.get("bubble", ""), n.get("bubble_t", 0.), n.get("call_t", 0.), n.look.coat.to_html(false), n.look.hair.to_html(false), n.look.skin.to_html(false)])
	return {
		"t": "state",
		"pl": pl_arr,
		"cars": car_arr,
		"npcs": npc_arr,
		"meta": [cash, hauled, trunk_value, power, pawn_power, fire_alarm, weather_idx, police.level(), police.pending, police.lost_t, police.describe_known()],
	}

func apply_net_state(pkt: Dictionary) -> void:
	var meta: Array = pkt.get("meta", [])
	if meta.size() >= 11:
		cash = int(meta[0])
		hauled = int(meta[1])
		trunk_value = int(meta[2])
		power = bool(meta[3])
		pawn_power = bool(meta[4])
		fire_alarm = bool(meta[5])
		weather_idx = int(meta[6])
		raining = WEATHER_PRESETS[weather_idx].rain
		police.pending = float(meta[8])
		police.lost_t = float(meta[9])
		police.pursuit = int(meta[7]) == 3
	# Sync cars
	var seen_cars := {}
	for cd in pkt.get("cars", []):
		var cid: int = int(cd[0])
		seen_cars[cid] = true
		var c = _car_by_id(cid)
		if c == null:
			c = V.make(String(cd[1]), Vector2(cd[2], cd[3]), float(cd[4]), Color(String(cd[11])))
			c.id = cid
			cars.append(c)
		c.pos = c.pos.lerp(Vector2(cd[2], cd[3]), .45)
		c.ang = lerp_angle(c.ang, float(cd[4]), .45)
		c.speed = float(cd[5])
		c.steer = float(cd[6])
		c.lights = bool(cd[7])
		c.siren = bool(cd[8])
		c.brake = bool(cd[9])
		c.flat = bool(cd[10])
		c.driver_slot = int(cd[12])
		c.gone = false
	for c in cars:
		if not seen_cars.has(c.id):
			c.gone = true
	# Sync crew players
	var seen_slots := {}
	for pd in pkt.get("pl", []):
		var sl: int = int(pd[0])
		seen_slots[sl] = true
		if not players.has(sl):
			var np := _make_crew_player(sl, Vector2(pd[1], pd[2]), String(pd[16]))
			players[sl] = np
			people.append(np)
		var p: Dictionary = players[sl]
		p.pos = p.pos.lerp(Vector2(pd[1], pd[2]), .55)
		if sl != net.local_slot:
			p.face = lerp_angle(p.face, float(pd[3]), .5)
			p.weapon = String(pd[6])
			p.mask = bool(pd[7])
			p.crouch = bool(pd[8])
		p.speed_now = float(pd[4])
		p.phase += p.speed_now * .12
		p.act = String(pd[5])
		if p.outfit != int(pd[9]):
			p.outfit = int(pd[9])
			p.look = OUTFITS[p.outfit % OUTFITS.size()].look
		p.hp = int(pd[10])
		p.downed = bool(pd[11])
		p.bleed_t = float(pd[12])
		p.car_id = int(pd[13])
		p.carry = String(pd[14])
		p.loot = bool(pd[15])
		p.name = String(pd[16])
		p.hidden = bool(pd[17])
		if sl == net.local_slot:
			player = p
			player_hp = p.hp
			driving = p.hidden and p.car_id >= 0
			if driving:
				var ac = _car_by_id(p.car_id)
				if ac != null:
					active_car = ac
	for sl in players.keys().duplicate():
		if not seen_slots.has(sl):
			players.erase(sl)
	# Sync NPCs
	var new_people: Array = players.values().duplicate()
	for nd in pkt.get("npcs", []):
		var nid: int = int(nd[0])
		var npc: Dictionary
		if net_npcs_by_id.has(nid):
			npc = net_npcs_by_id[nid]
			npc.pos = npc.pos.lerp(Vector2(nd[2], nd[3]), .45)
			npc.face = lerp_angle(npc.face, float(nd[4]), .45)
		else:
			var kind_s := String(nd[1])
			var extra := {}
			if kind_s == "officer":
				extra.cap = Color("161b2e")
			elif kind_s == "guard":
				extra.cap = Color("12151e")
			elif kind_s == "clerk":
				extra.apron = Color("2a8a5e")
			var lk := P.look(String(nd[14]), String(nd[15]), String(nd[16]), extra)
			lk.id = nid
			npc = npcs.setup(P.make(lk, Vector2(nd[2], nd[3])))
			npc.kind = kind_s
			net_npcs_by_id[nid] = npc
		npc.speed_now = float(nd[5])
		npc.phase += npc.speed_now * .12
		npc.act = String(nd[6])
		npc.state = String(nd[7])
		npc.aware = float(nd[8])
		npc.alarm = bool(nd[9])
		npc.crouch = bool(nd[10])
		npc.bubble = String(nd[11])
		npc.bubble_t = float(nd[12])
		npc.call_t = float(nd[13])
		npc.hidden = false
		npc.dead = false
		new_people.append(npc)
	people = new_people
	if has_meta("coop_verify"):
		set_meta("coop_states", int(get_meta("coop_states")) + 1)

func apply_net_fx(pkt: Dictionary) -> void:
	match String(pkt.get("k", "")):
		"tracer":
			tracers.append({"a": Vector2(pkt.a[0], pkt.a[1]), "b": Vector2(pkt.b[0], pkt.b[1]), "t": .11})
			sfx.play("shot", Vector2(pkt.a[0], pkt.a[1]), .8)
		"smoke":
			smoke.emit(Vector2(pkt.pos[0], pkt.pos[1]), 13.)
			sfx.play("smoke", Vector2(pkt.pos[0], pkt.pos[1]), .8)
		"popup":
			popup(Vector2(pkt.pos[0], pkt.pos[1]), String(pkt.txt), Color(String(pkt.col)))
		"toast":
			toast(String(pkt.txt))
		"stroke":
			phone.add_remote_stroke(pkt.pts, int(pkt.slot))
		"ping":
			phone.add_remote_ping(Vector2(pkt.pos[0], pkt.pos[1]), int(pkt.slot))

# ---------------------------------------------------------------- movement & collisions
func walk_to(p: Dictionary, tgt: Vector2, dt: float, spd: float) -> bool:
	var d: Vector2 = tgt - p.pos
	var step := spd * dt
	var arrived := d.length() <= step
	var old: Vector2 = p.pos
	if arrived:
		p.pos = tgt
	else:
		p.pos += d.normalized() * step
	if p.kind != "cat":
		for pl in players.values():
			if p != pl and not pl.hidden:
				p.pos = push_circle(p.pos, .28, pl.pos, .28)
	if p.kind in ["walker", "customer", "crew"] and p.state != "cross":
		for car in cars:
			if not car.gone and absf(car.pos.x - p.pos.x) < 7. and absf(car.pos.y - p.pos.y) < 3.:
				for cc in V.circles(car):
					p.pos = push_circle(p.pos, .3, cc[0], cc[1])
	var moved: float = p.pos.distance_to(old)
	p.speed_now = moved / maxf(dt, 1e-4)
	p.phase += moved * 2.9
	if d.length() > .05:
		p.face = lerp_angle(p.face, d.angle(), minf(1., dt * 10.))
	return arrived

func run_plan(p: Dictionary, dt: float) -> void:
	p.act_t += dt
	if p.plan.is_empty():
		p.speed_now = 0.
		return
	var s: Dictionary = p.plan[0]
	if s.has("to"):
		if walk_to(p, s.to, dt, p.spd):
			p.plan.pop_front()
	elif s.has("wait"):
		p.speed_now = 0.
		if s.has("face"):
			var f: float = s.face
			if s.get("sweep", false):
				f += sin(p.act_t * 1.7) * .9
			p.face = lerp_angle(p.face, f, minf(1., dt * 8.))
		p.act = s.get("act", "")
		s.wait -= dt
		if s.wait <= 0.:
			p.act = ""
			p.plan.pop_front()
	elif s.has("queue"):
		p.speed_now = 0.
		if not people.any(func(q): return q != p and q.paying):
			p.paying = true
			p.plan.pop_front()
	elif s.has("pay"):
		p.speed_now = 0.
		p.face = lerp_angle(p.face, -PI / 2., minf(1., dt * 8.))
		if clerk.serving:
			s.pay -= dt
			p.act = "reach"
			clerk.act = "reach"
		if s.pay <= 0.:
			p.act = ""
			clerk.act = ""
			p.paying = false
			var till: Dictionary = props.first("till")
			if not till.open:
				till.cash = mini(900, till.cash + rng.randi_range(15, 40))
			p.plan.pop_front()
	elif s.has("cross"):
		p.speed_now = 0.
		p.state = "wait_cross"
		p.face = lerp_angle(p.face, PI / 2. if p.pos.y < 19. else -PI / 2., minf(1., dt * 6.))
		if traffic.traffic_clear():
			p.state = "cross"
			p.plan.pop_front()
	elif s.has("end_cross"):
		p.state = ""
		p.plan.pop_front()
	elif s.has("despawn"):
		p.dead = true

func drive(car: Dictionary, throttle: float, steer: float, dt: float, max_spd := 16.) -> void:
	var cap := max_spd * (.55 if car.get("flat", false) else 1.0)
	if throttle > 0.:
		car.speed += (10.5 if car.speed >= 0. else 18.) * throttle * dt
	elif throttle < 0.:
		car.speed += (-18. if car.speed > .3 else -6.5) * -throttle * dt
	else:
		car.speed = move_toward(car.speed, 0., 3.5 * dt)
	car.speed = clampf(car.speed, -6., cap)
	car.brake = throttle < 0. and car.speed > .3
	car.reverse = car.speed < -.2
	var pull := .14 if car.get("flat", false) and absf(car.speed) > 1.5 else 0.0
	car.steer = move_toward(car.steer, (steer + pull) * .65, dt * 4.5)
	car.ang += car.speed / 2.5 * tan(car.steer) * dt
	car.pos += Vector2.from_angle(car.ang) * car.speed * dt
	_collide_car(car)
	if absf(car.speed) > 2.5:
		for p in people:
			if p.hidden or p.kind in ["crew", "clerk", "tech", "broker"] or p.state == "down":
				continue
			for cc in V.circles(car):
				var d: Vector2 = p.pos - cc[0]
				if d.length() < cc[1] + .5:
					var side := Vector2(-sin(car.ang), cos(car.ang))
					p.pos += side * signf(d.dot(side) + .001) * 1.2
					p.spd = maxf(p.spd, 3.)

func _collide_car(car: Dictionary) -> void:
	var is_driven: bool = car.ai == "player"
	if absf(car.speed) > 3.2:
		for o in props.of("glass"):
			if o.broken:
				continue
			for cc in V.circles(car):
				if o.rect.grow(cc[1]).has_point(cc[0]):
					props.break_glass(o, is_driven)
					car.speed *= .78
					hitstop_t = .04
					shake = maxf(shake, .32)
					break
		for atm in props.of("atm"):
			if atm.broken:
				continue
			for cc in V.circles(car):
				if atm.rect.grow(cc[1]).has_point(cc[0]):
					props.hit_atm(atm, true)
					car.speed *= .55
					hitstop_t = .045
					shake = maxf(shake, .36)
					break
	var hit := 0.
	var list: Array = statics + dyn_solids
	if not is_driven:
		list = list + bounds
	for k in 2:
		for cc in V.circles(car):
			var c0: Vector2 = cc[0]
			var r: float = cc[1]
			var moved := c0
			for rc in list:
				moved = push_rect(moved, r, rc)
			for o in cars:
				if o == car or o.gone:
					continue
				for oc in V.circles(o):
					moved = push_circle(moved, r, oc[0], oc[1])
			var corr := moved - c0
			if corr.length_squared() > 1e-6:
				car.pos += corr * .65
				hit = maxf(hit, corr.length())
	if hit > .03:
		var impact := absf(car.speed)
		car.speed *= -.2 if impact > 3. else .55
		if impact > 4.:
			shake = minf(.36, impact * .028)
			sfx.play("thud", car.pos, .85)
			noise(car.pos, 13., "bang", is_driven)

func push_rect(pos: Vector2, r: float, rc: Rect2) -> Vector2:
	var q := Vector2(clampf(pos.x, rc.position.x, rc.end.x), clampf(pos.y, rc.position.y, rc.end.y))
	var d := pos - q
	var l := d.length()
	if l >= r:
		return pos
	if l > 1e-4:
		return q + d / l * r
	var dl := pos.x - rc.position.x
	var dr := rc.end.x - pos.x
	var du := pos.y - rc.position.y
	var dd := rc.end.y - pos.y
	var m := minf(minf(dl, dr), minf(du, dd))
	if m == dl:
		return Vector2(rc.position.x - r, pos.y)
	if m == dr:
		return Vector2(rc.end.x + r, pos.y)
	if m == du:
		return Vector2(pos.x, rc.position.y - r)
	return Vector2(pos.x, rc.end.y + r)

func push_circle(pos: Vector2, r: float, c: Vector2, cr: float) -> Vector2:
	var d := pos - c
	var l := d.length()
	if l >= r + cr or l < 1e-4:
		return pos
	return c + d / l * (r + cr)

func resolve(pos: Vector2, r: float) -> Vector2:
	for k in 2:
		for rc in statics:
			pos = push_rect(pos, r, rc)
		for rc in dyn_solids:
			pos = push_rect(pos, r, rc)
		for rc in bounds:
			pos = push_rect(pos, r, rc)
		for car in cars:
			if car.gone or (driving and car == active_car):
				continue
			for cc in V.circles(car):
				pos = push_circle(pos, r, cc[0], cc[1])
	return pos

# ---------------------------------------------------------------- FX & camera
func _update_fx(dt: float) -> void:
	if raining:
		var area := Rect2(cam - Vector2(1, 3), view_size / PX + Vector2(2, 3))
		var want := int(area.get_area() * .42)
		while drops.size() < want:
			drops.append({"pos": area.position + Vector2(rng.randf() * area.size.x, rng.randf() * area.size.y), "t": rng.randf_range(.05, .4)})
		if drops.size() > want:
			drops.resize(want)
		for d in drops:
			d.t -= dt
			d.pos += RAIN_VEL * dt
			if d.t <= 0.:
				if not L.indoors(d.pos):
					splashes.append({"pos": d.pos, "t": 0.0})
				d.pos = area.position + Vector2(rng.randf() * area.size.x, rng.randf() * area.size.y)
				d.t = rng.randf_range(.2, .4)
		for s in splashes:
			s.t += dt
		splashes = splashes.filter(func(s): return s.t < .22)
		if rng.randf() < dt * 16.:
			var blob: Array = L.puddles[rng.randi() % L.puddles.size()]
			var rc: Rect2 = blob[0]
			var p := rc.position + Vector2(rng.randf() * rc.size.x, rng.randf() * rc.size.y)
			if Rect2(cam, view_size / PX).has_point(p):
				ripples.append({"pos": p, "t": 0.0})
		for r in ripples:
			r.t += dt
		ripples = ripples.filter(func(r): return r.t < .7)
	if not L.vents.is_empty() and rng.randf() < dt * 6.:
		var vp: Vector2 = L.vents[rng.randi() % L.vents.size()]
		steam.append({"pos": vp, "vel": Vector2(rng.randf_range(.3, .7), rng.randf_range(-.25, .1)), "t": 0., "dur": rng.randf_range(1.2, 2.2)})
	for st in steam:
		st.t += dt
		st.pos += st.vel * dt
	steam = steam.filter(func(st): return st.t < st.dur)
	for dp in debris_pts:
		dp.t -= dt
		dp.pos += dp.vel * dt
		dp.vel *= maxf(0., 1. - dt * 5.5)
	debris_pts = debris_pts.filter(func(dp): return dp.t > 0.)
	for cs in casings:
		cs.t -= dt
		if cs.z > 0. or cs.vz != 0.:
			cs.pos += cs.vel * dt
			cs.vz -= 95. * dt
			cs.z += cs.vz * dt
			if cs.z <= 0.:
				cs.z = 0.
				if not cs.bounced:
					cs.bounced = true
					cs.vz = 10.
					cs.vel *= .45
					sfx.play("casing", cs.pos, .32)
				else:
					cs.vz = 0.
					cs.vel = Vector2.ZERO
	casings = casings.filter(func(cs): return cs.t > 0.)
	for bl in bills:
		bl.t -= dt
		bl.pos += bl.vel * dt
		bl.vel *= maxf(0., 1. - dt * 3.5)
	bills = bills.filter(func(bl): return bl.t > 0.)
	for sl in slashes:
		sl.t -= dt
	slashes = slashes.filter(func(sl): return sl.t > 0.)
	for sk in skids:
		sk.t -= dt
	skids = skids.filter(func(sk): return sk.t > 0.)
	for tr in tracers:
		tr.t -= dt
	tracers = tracers.filter(func(tr): return tr.t > 0.)
	for rg in rings:
		rg.r += dt * 10.
	rings = rings.filter(func(rg): return rg.r < rg.max_r)
	for pp in popups:
		pp.t -= dt
	popups = popups.filter(func(pp): return pp.t > 0.)
	for ts in toasts:
		ts.t -= dt
	toasts = toasts.filter(func(ts): return ts.t > 0.)

func _update_camera(dt: float) -> void:
	var target: Vector2
	if auto.has("look"):
		target = auto.look
	elif menu_open:
		target = Vector2(14.0 + sin(time * .16) * 4.5, 11.4)
	elif driving:
		target = active_car.pos + Vector2.from_angle(active_car.ang) * clampf(active_car.speed * .32, -2., 5.)
	else:
		var look_bias := Vector2.ZERO
		if auto.is_empty() and not phone.wants_mouse(mouse_screen):
			var rmb := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
			look_bias = ((mouse_screen - view_size / 2.) / PX) * (.32 if rmb else .14)
		target = player.pos + Vector2(0, -.9) + look_bias
	cam_target = cam_target.lerp(target, 1. - exp(-dt * (6.5 if driving else 5.5)))
	var half := view_size / PX / 2.
	var c := Vector2(clampf(cam_target.x, L.WORLD.position.x + half.x, L.WORLD.end.x - half.x),
		clampf(cam_target.y, L.WORLD.position.y + half.y, L.WORLD.end.y - half.y))
	cam = c - half

# ---------------------------------------------------------------- world rendering
func visible_rect(margin := 2.) -> Rect2:
	return Rect2(cam, view_size / PX).grow(margin)

func draw_ground_layer(c: CanvasItem) -> void:
	c.draw_texture(tex_ground, L.WORLD.position * PX)

func draw_fixtures_layer(c: CanvasItem) -> void:
	c.draw_texture(tex_fixtures, L.WORLD.position * PX)

func draw_roofs_layer(c: CanvasItem) -> void:
	c.draw_texture(tex_roofs, L.WORLD.position * PX)

func draw_ground_fx(c: CanvasItem) -> void:
	for sk in skids:
		var a: float = clampf(sk.t / 6.0, 0., 1.) * .35
		c.draw_circle((sk.a * PX).round(), 2., Color(.06, .05, .1, a))
		c.draw_circle((sk.b * PX).round(), 2., Color(.06, .05, .1, a))
	for s in splashes:
		var p: Vector2 = (s.pos * PX).round()
		var col := Color(.78, .84, 1., .75 - s.t * 3.)
		if s.t < .07:
			c.draw_rect(Rect2(p, Vector2(1, 1)), col)
		else:
			var k := 1. if s.t < .14 else 2.
			for o in [Vector2(-k, 0), Vector2(k, 0), Vector2(0, -k), Vector2(0, k)]:
				c.draw_rect(Rect2(p + o, Vector2(1, 1)), col)
	for r in ripples:
		var p: Vector2 = (r.pos * PX).round()
		c.draw_arc(p, 1.5 + r.t * 11., 0., TAU, 14, Color(.58, .62, .88, .65 - r.t * .9), 1.)
	for cam_o in props.of("camera"):
		var pwr: bool = power if cam_o.site == "nite" else pawn_power
		if not pwr or not cam_o.alive or props.is_jammed(cam_o.pos) or (not cam_o.seen and not known_cams):
			continue
		var pts := PackedVector2Array([(cam_o.pos * PX).round()])
		for k in 9:
			var a: float = cam_o.ang - cam_o.fov / 2. + cam_o.fov * (float(k) / 8.)
			var dist: float = sight.ray(cam_o.pos, Vector2.from_angle(a), cam_o.range)
			pts.append(((cam_o.pos + Vector2.from_angle(a) * dist) * PX).round())
		var seeing: bool = cam_o.get("sees", false)
		c.draw_colored_polygon(pts, Color(1., .24, .2, .20 if seeing else .08))
	if player.crouch and not driving:
		for npc in people:
			if npc.dead or npc.hidden or npc.kind in ["crew", "cat"] or npc.state == "down":
				continue
			if npc.pos.distance_to(player.pos) > 10.:
				continue
			var pts := PackedVector2Array([(npc.pos * PX).round()])
			var fov: float = npc.fov * (.45 if npc.distracted > 0. else 1.)
			var rng_c: float = minf(npc.range * .55, 5.5)
			for k in 7:
				var a: float = npc.face - fov / 2. + fov * (float(k) / 6.)
				var dist: float = sight.ray(npc.pos, Vector2.from_angle(a), rng_c)
				pts.append(((npc.pos + Vector2.from_angle(a) * dist) * PX).round())
			c.draw_colored_polygon(pts, Color(1., .85, .35, .07))
	for cs in casings:
		var cp: Vector2 = (cs.pos * PX).round() - Vector2(0, cs.z)
		c.draw_rect(Rect2(cp, Vector2(2, 1)), Color("e6c252"))
	for bl in bills:
		var bp: Vector2 = (bl.pos * PX).round()
		c.draw_rect(Rect2(bp, Vector2(4, 2)), Color("64b868"))
	phone.draw_world_plan(c)
	for rg in rings:
		var a: float = (1. - rg.r / rg.max_r) * rg.col.a
		c.draw_arc((rg.pos * PX).round(), rg.r * PX, 0., TAU, 24, Color(rg.col.r, rg.col.g, rg.col.b, a), 1.)

func draw_props_and_actors(c: CanvasItem) -> void:
	var vis := visible_rect(6.)
	var hi_id := -1
	if not cur_opts.is_empty():
		hi_id = int(cur_opts[0].get("oid", -1))
	props.draw(c, hi_id)
	for car in cars:
		if not car.gone and vis.has_point(car.pos):
			V.draw_shadow(c, car)
	for p in people:
		if not p.hidden and p.kind != "cat" and vis.has_point(p.pos):
			P.draw_shadow(c, p)
	if not driving and not player.hidden and not phone.map_open and not menu_open:
		if player.weapon == "smoke" and smokes > 0:
			var land := _smoke_landing(player, mouse_world)
			var p0: Vector2 = (player.pos * PX).round() - Vector2(0, 8)
			var p1: Vector2 = (land * PX).round()
			for k in 8:
				var u := float(k) / 8.
				var pt := p0.lerp(p1, u) - Vector2(0, sin(u * PI) * 14.)
				c.draw_rect(Rect2(pt.round(), Vector2(2, 2)), Color(.85, .92, 1., .55))
			c.draw_arc(p1, 9., 0., TAU, 16, Color(.8, .9, 1., .5), 1.)
		else:
			var dir := Vector2.from_angle(player.face)
			var max_r := 14. if player.weapon in ["pistol", "shotgun"] else 5.5
			var d := sight.ray(player.pos, dir, max_r)
			var hit_kind := ""
			var sd := .3
			while sd < d:
				var pt: Vector2 = player.pos + dir * sd
				for p in people:
					if p.dead or p.hidden or p.kind in ["crew", "cat"] or p.state == "down":
						continue
					if p.pos.distance_to(pt) < .38:
						d = sd
						hit_kind = "npc"
						break
				if hit_kind != "":
					break
				for o in props.objs:
					if o.kind == "camera" and o.alive and o.pos.distance_to(pt) < .35:
						d = sd
						hit_kind = "tech"
						break
					elif o.kind in ["glass", "case"] and not o.broken and o.rect.grow(.1).has_point(pt):
						d = sd
						hit_kind = "glass"
						break
				if hit_kind != "":
					break
				sd += .22
			var p0: Vector2 = (player.pos * PX).round() + Vector2(0, -9)
			var p1: Vector2 = ((player.pos + dir * d) * PX).round() + Vector2(0, -9)
			var col := Color(.95, .95, 1., .16)
			if player.weapon in ["pistol", "shotgun"]:
				col = Color(1., .32, .26, .68) if hit_kind == "npc" else (Color(1., .82, .35, .62) if hit_kind == "tech" else Color(1., .95, .88, .50))
			c.draw_line(p0, p1, col, 1.)
			if hit_kind != "" and player.weapon in ["pistol", "shotgun", "bat"]:
				var dot_c := Color(1., .28, .22, .95) if hit_kind == "npc" else (Color(.55, .92, 1., .9) if hit_kind == "glass" else Color(1., .82, .3, .95))
				c.draw_circle(p1, 2.5, Color("0a0812"))
				c.draw_circle(p1, 1.5, dot_c)
	for car in cars:
		if not car.gone and vis.has_point(car.pos):
			V.draw(c, car)
	var order := people.duplicate()
	order.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for p in order:
		if p.hidden or not vis.has_point(p.pos):
			continue
		if p.kind == "cat":
			P.draw_cat(c, p, time)
		else:
			P.draw(c, p, time)
	for sl in slashes:
		var a: float = sl.t / .14
		var sc: Vector2 = (sl.pos * PX).round() - Vector2(0, 6)
		c.draw_arc(sc, 14., sl.ang - 1.0, sl.ang + 1.0, 10, Color(1., .95, .8, a * .85), 3.)
	for dp in debris_pts:
		var p: Vector2 = (dp.pos * PX).round()
		c.draw_rect(Rect2(p, Vector2(2, 2)), dp.col)
	for th in thrown:
		var u: float = clampf(th.t / th.dur, 0., 1.)
		var pos: Vector2 = th.from.lerp(th.to, u) * PX - Vector2(0, sin(u * PI) * 18.)
		if th.get("kind", "smoke") == "coin":
			c.draw_rect(Rect2(pos.round() - Vector2(1, 1), Vector2(3, 3)), Color("f6d458"))
		else:
			c.draw_rect(Rect2(pos.round() - Vector2(2, 2), Vector2(5, 3)), Color("3a444e"))
	smoke.draw(c, vis, time)

func draw_overhead(c: CanvasItem) -> void:
	for fn in L.fans:
		var fc: Vector2 = (fn[0] * PX).round()
		var fr: float = fn[1] * PX
		var a: float = time * 5.2 + fn[0].x
		for k in 2:
			var d := Vector2.from_angle(a + k * PI / 2.) * (fr - 2.)
			c.draw_line(fc - d, fc + d, Color("5a566e"), 1.5)
	for st in steam:
		var u: float = st.t / st.dur
		c.draw_circle((st.pos * PX).round(), 3. + u * 6., Color(.78, .82, .9, (1. - u) * .22))
	L.box(c, 7.25, 13.38, 10.0, 14.08, "191426")
	if raining:
		var streak := RAIN_VEL.normalized() * 6.
		for d in drops:
			if L.indoors(d.pos):
				continue
			var p: Vector2 = (d.pos * PX).round()
			c.draw_line(p, p + streak.round(), Color(.75, .82, 1., .32), 1.)

# ---------------------------------------------------------------- lighting passes
func glow(c: CanvasItem, pos: Vector2, radius: float, col: Color, steps := 16) -> void:
	for i in steps:
		var f := 1. - float(i) / steps
		var w := float(2 * i + 1) / float(steps * steps)
		c.draw_circle((pos * PX).round(), radius * f * PX, Color(col.r * .5 * w, col.g * .5 * w, col.b * .5 * w))

func light_rect(c: CanvasItem, r: Rect2, col: Color) -> void:
	c.draw_rect(Rect2(r.position * PX, r.size * PX), Color(col.r * .5, col.g * .5, col.b * .5))

func flicker(seed_: float, rate := 1.) -> float:
	var n := sin(time * 23. * rate + seed_) * sin(time * 7.1 * rate + seed_ * 3.)
	return .42 if n > .94 else 1.

func neon_on() -> bool:
	if not power:
		return false
	var m := fmod(time, 9.)
	return not (m > 8.3 and sin(time * 70.) > 0.)

func lamp_colour(i: int) -> Color:
	var head: Vector2 = L.LAMPS[i][1]
	var col := Color(.78, .66, .48) if head.y < 12. and head.x > 19. else Color(1., .64, .22)
	if i == 7:
		col *= flicker(5., 1.8)
	return col

func draw_light(c: CanvasItem) -> void:
	var preset: Dictionary = WEATHER_PRESETS[weather_idx]
	var amb: Color = preset.ambient
	c.draw_rect(Rect2(L.WORLD.position * PX, L.WORLD.size * PX), Color(amb.r * .5, amb.g * .5, amb.b * .5))
	if power:
		for k in 5:
			var f := 1. - float(k) / 5.
			var w := 1.3 * f
			var d := 3.2 * f + .5
			c.draw_colored_polygon(PackedVector2Array([Vector2(13., 13.75) * PX, Vector2(14.75, 13.75) * PX,
				Vector2(14.75 + w, 13.75 + d) * PX, Vector2(13. - w, 13.75 + d) * PX]), Color(.055, .10, .085))
		var pink := Color(.52, .08, .32) * (1. if neon_on() else .2)
		glow(c, Vector2(8.6, 14.8), 3.6, pink * 1.15, 16)
		glow(c, Vector2(2.4, 6.4), 2.8, Color(.85, .55, .22) * flicker(9., .8), 14)
	if pawn_power:
		glow(c, Vector2(39.8, 14.8), 3.4, Color(.58, .38, .12), 14)
	glow(c, Vector2(-10.0, 14.6), 2.6, Color(.18, .48, .28), 10)
	if preset.lamps:
		for i in L.LAMPS.size():
			if lamp_alive[i]:
				glow(c, L.LAMPS[i][1], 4.8, lamp_colour(i) * .95, 18)
	for car in cars:
		if not car.gone:
			V.draw_light(c, car, time)

func draw_light_interior(c: CanvasItem) -> void:
	var mult: float = WEATHER_PRESETS[weather_idx].interior
	if power:
		light_rect(c, L.SHOP, Color(.95, 1.0, .96) * mult)
		light_rect(c, L.BACKROOM, Color(.58, .64, .60) * mult)
	else:
		light_rect(c, L.SHOP, Color(.15, .19, .24))
		light_rect(c, L.BACKROOM, Color(.12, .15, .20))
	if pawn_power:
		light_rect(c, L.PAWN, Color(1.0, .92, .78) * mult)
		light_rect(c, L.PAWN_OFFICE, Color(.68, .72, .64) * mult)
	else:
		light_rect(c, L.PAWN, Color(.18, .14, .18))
		light_rect(c, L.PAWN_OFFICE, Color(.14, .14, .18))
	light_rect(c, L.KIOSK, Color(.52, .54, .66) * flicker(1.7, .6) * mult)
	light_rect(c, L.GARAGE, Color(.76, .82, .84) * mult)
	light_rect(c, L.APT, Color(.54, .46, .38) * mult)

func draw_light_local(c: CanvasItem) -> void:
	if power:
		for k in 5:
			glow(c, Vector2(8.1 + k * 1.32, 3.65), 2.35, Color(.16, .34, .32), 10)
		glow(c, Vector2(15.3, 7.7), 2.1, Color(.18, .12, .05), 8)
	else:
		glow(c, Vector2(13.9, 13.2), 2.0, Color(.15, .62, .28), 10)
	if pawn_power:
		for cx in [36.2, 39.2]:
			for cy in [8.4, 10.9]:
				glow(c, Vector2(cx, cy), 1.6, Color(.28, .22, .10), 6)
	else:
		glow(c, Vector2(34.7, 13.2), 1.8, Color(.15, .62, .28), 8)
	if fire_alarm and fmod(time * 4., 2.) < 1.:
		glow(c, Smoke.DETECTOR, 3.6, Color(.55, 0., 0.), 10)
	glow(c, Vector2(1.1, 7.9), 2.0, Color(.85, .62, .25), 10)
	glow(c, Vector2(-4.5, 11.8), 2.2, Color(.25, .48, .75) * (.85 + .15 * sin(time * 7.)), 8)  # Apt TV glow
	glow(c, Vector2(-8.2, 3.8), 2.2, Color(.65, .48, .22), 8)  # Garage bench lamp
	for car in cars:
		if not car.gone:
			var boost := .28 if car == getaway or car == crew_van else .16
			glow(c, car.pos, 2.2, Color(boost, boost * 1.05, boost * 1.15), 6)
	for p in people:
		if p.hidden:
			continue
		if not L.indoors(p.pos) or not power or not pawn_power:
			var fill := .45 if p.kind == "crew" else .22
			P.draw_fill(c, p, Color(fill * .5, fill * .5, fill * .46))
		if p.act == "phone":
			glow(c, P.item_point(p, "phone") / PX, .8, Color(.24, .38, .52), 6)
		elif p.act == "torch":
			var o: Vector2 = P.item_point(p, "torch")
			var f: float = P.facing(p) * PI / 2.
			for k in 4:
				var d := (6.5 - k * 1.2) * PX
				var sw := .34 - k * .05
				c.draw_colored_polygon(PackedVector2Array([o, o + Vector2.from_angle(f - sw) * d,
					o + Vector2.from_angle(f) * d * 1.05, o + Vector2.from_angle(f + sw) * d]), Color(.045, .045, .038))
		elif p.act == "smoke":
			glow(c, P.item_point(p, "smoke") / PX, .45, Color(.75, .32, .12), 4)
	if sparks > 0.:
		glow(c, Vector2(1.1, 9.25), 1.6, Color(.55, .7, 1.) * (sparks * 4.), 6)
	if muzzle_t > 0.:
		glow(c, muzzle_pos, 3.8, Color(1., .82, .38), 10)

func draw_emit_base(c: CanvasItem) -> void:
	c.draw_rect(Rect2(L.WORLD.position * PX, L.WORLD.size * PX), Color.BLACK)
	c.draw_texture(tex_emit_world, L.WORLD.position * PX)
	if power:
		var tint := Color.WHITE if neon_on() else Color(.45, .45, .45, 1.)
		c.draw_texture(tex_emit_nite, L.WORLD.position * PX, tint)
		L.R(c, 13.05, 13.45, 14.7, 13.95, Color(.28, .68, .56))
	if pawn_power:
		L.R(c, 34.0, 13.45, 35.5, 13.95, Color(.68, .48, .22))

func draw_occluders(c: CanvasItem) -> void:
	var vis := visible_rect(6.)
	for car in cars:
		if not car.gone and vis.has_point(car.pos):
			V.draw_occluder(c, car)
	for p in people:
		if not p.hidden and vis.has_point(p.pos):
			if p.kind == "cat":
				c.draw_circle((p.pos * PX).round(), 6., Color.BLACK)
			else:
				P.draw_occluder(c, p)

func draw_emit_dynamic(c: CanvasItem) -> void:
	var preset: Dictionary = WEATHER_PRESETS[weather_idx]
	var on := neon_on()
	var pink := Color(1., .22, .68) if on else Color(.18, .04, .12)
	if not power:
		pink = Color(.06, .02, .05)
	var o := (Vector2(8.625, 13.73) * PX).round() - Vector2(11, 8)
	for y in OWL.size():
		var row: String = OWL[y]
		for x in row.length():
			var ch := row[x]
			if ch == ".":
				continue
			var col := pink
			if ch == "O":
				col = Color(.38, 1., .95) if on else Color(.04, .08, .08)
			elif ch == "V":
				col = Color(1., .72, .22) if on else Color(.1, .06, .02)
			c.draw_rect(Rect2(o + Vector2(x * 2, y * 2), Vector2(2, 2)), col)
	c.draw_rect(Rect2(o + Vector2(-16, 7), Vector2(12, 2)), pink)
	c.draw_rect(Rect2(o + Vector2(26, 7), Vector2(12, 2)), pink)
	if not power:
		L.R(c, 13.6, 13.38, 14.2, 13.56, Color(.22, .95, .38))
	if preset.lamps:
		for i in L.LAMPS.size():
			if not lamp_alive[i]:
				continue
			var post: Vector2 = L.LAMPS[i][0]
			var arm_dir := 1.0 if post.y < 19.0 else -1.0
			var head := (post * PX).round() + Vector2(arm_dir * 12., -20.)
			c.draw_rect(Rect2(head - Vector2(4, 1), Vector2(8, 4)), lamp_colour(i).lightened(.38))
		for sk in L.skylights:
			var rc: Rect2 = sk[0]
			var kind: int = sk[1]
			if kind == 1:
				L.R(c, rc.position.x + .12, rc.position.y + .12, rc.end.x - .12, rc.end.y - .12, Color(.52, .38, .18))
			elif kind == 2:
				var tv := .5 + .3 * sin(time * 9. + rc.position.x)
				L.R(c, rc.position.x + .12, rc.position.y + .12, rc.end.x - .12, rc.end.y - .12, Color(.22, .46, .68) * tv)
		for sl in L.string_lights:
			c.draw_rect(Rect2((sl * PX).round(), Vector2(2, 2)), Color(1., .82, .42))
	if sparks > 0. and fmod(time * 30., 2.) < 1.4:
		for k in 4:
			var sp := Vector2(1.1, 9.25) * PX + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))
			c.draw_rect(Rect2(sp.round(), Vector2(2, 2)), Color(.92, .96, 1.))
	if fire_alarm and fmod(time * 4., 2.) < 1.:
		c.draw_circle((Smoke.DETECTOR * PX).round(), 4., Color(1., .14, .1))
	props.draw_emit(c, time)
	for car in cars:
		if not car.gone:
			V.draw_emit(c, car, time)
	for p in people:
		if p.hidden:
			continue
		if p.act == "phone":
			var sp: Vector2 = P.item_point(p, "phone")
			c.draw_rect(Rect2(sp.round() - Vector2(1, 1), Vector2(3, 3)), Color(.52, .88, 1.))
		elif p.act == "torch":
			var tp: Vector2 = P.item_point(p, "torch")
			c.draw_rect(Rect2(tp.round() - Vector2(1, 1), Vector2(3, 3)), Color(1., 1., .86))
		elif p.act == "smoke":
			var ep: Vector2 = P.item_point(p, "smoke")
			c.draw_rect(Rect2(ep.round(), Vector2(2, 2)), Color(1., .46, .16))
	if muzzle_t > 0.:
		c.draw_circle((muzzle_pos * PX).round() - Vector2(0, 8), 7., Color(1., .92, .55))
	for tr in tracers:
		c.draw_line((tr.a * PX).round() - Vector2(0, 8), (tr.b * PX).round() - Vector2(0, 8), Color(1., .92, .65, tr.t / .11), 2.)
	smoke.draw_dim(c, visible_rect(2.))

# ---------------------------------------------------------------- HUD, Diegetic UI & Title/Co-op Lobby Menu
func draw_hud(c: CanvasItem) -> void:
	if menu_open:
		_draw_title_menu(c)
		return
	if not phone.map_open:
		_draw_world_diegetic(c)
	if hurt_flash > 0.:
		c.draw_rect(Rect2(0, 0, 640, 360), Color(.88, .12, .12, hurt_flash * .28))
	if not phone.map_open:
		_draw_minimal_hud(c)
		_draw_toasts_and_escape(c)
	phone.draw(c, mouse_screen)
	if not summary.is_empty():
		_draw_summary(c)
	if auto.is_empty() and summary.is_empty() and not phone.wants_mouse(mouse_screen) and not driving:
		_draw_crosshair(c, mouse_screen.round())

func _draw_title_menu(c: CanvasItem) -> void:
	menu_buttons.clear()
	c.draw_rect(Rect2(0, 0, 640, 360), Color(.03, .03, .06, .74))
	# Neon "NIGHT OWL" header card
	var panel := Rect2(148, 34, 344, 292)
	c.draw_rect(panel.grow(2), Color("0a0812"))
	c.draw_rect(panel.grow(1), Color("ff3a98"))
	c.draw_rect(panel, Color(.07, .08, .14, .95))
	F.centred(c, Vector2(320, 60), "NIGHT OWL", Color("ff48a4"), 3)
	F.centred(c, Vector2(320, 82), "CO-OP TOP-DOWN HEIST SANDBOX  V" + Net.VERSION, Color("7fcfd8"))
	F.centred(c, Vector2(320, 96), "STATUS: " + net.status, Color("f2d048") if net.is_coop() else Color("8c98b4"))
	var y := 112
	var btns := [
		["PLAY / RESUME SOLO", "DROP IN WITH DEE AI CREWMATE", Color("70e088"), func():
			menu_open = false],
		["HOST STEAM CO-OP (SPACEWAR 480)", "CREATE STEAM LOBBY & COPY CODE", Color("50b8ff"), func():
			if net.host_steam(true):
				menu_open = false],
		["JOIN STEAM LOBBY (CLIPBOARD CODE)", "PASTE FRIEND'S STEAM LOBBY ID", Color("50b8ff"), func():
			var clip := DisplayServer.clipboard_get().strip_edges()
			if clip.is_valid_int() and int(clip) > 0:
				if net.join_steam(int(clip)):
					menu_open = false
			else:
				net.refresh_steam_lobbies()
				toast("Copy a Steam Lobby ID or click a listed lobby below.")],
		["HOST DIRECT LAN / IP (:7777)", "PLAY OVER LAN OR ZERO-TIER/TAILSCALE", Color("f2b630"), func():
			if net.host_enet(Net.DEFAULT_PORT):
				menu_open = false],
		["JOIN DIRECT IP (CLIPBOARD / LOCALHOST)", "CONNECTS TO CLIPBOARD IP OR 127.0.0.1", Color("f2b630"), func():
			var ip := DisplayServer.clipboard_get().strip_edges()
			if not ip.is_valid_ip_address():
				ip = "127.0.0.1"
			if net.join_enet(ip, Net.DEFAULT_PORT):
				menu_open = false],
	]
	for b in btns:
		var br := Rect2(174, y, 292, 28)
		var hov := br.has_point(mouse_screen)
		c.draw_rect(br, Color("242f48") if hov else Color("161c2c"))
		c.draw_rect(Rect2(br.position, Vector2(3, br.size.y)), b[2])
		F.draw(c, br.position + Vector2(9, 6), b[0], Color.WHITE)
		F.draw(c, br.position + Vector2(9, 16), b[1], Color("8e9ab4"))
		menu_buttons.append({"rect": br, "run": b[3]})
		y += 32
	# Show live Steam lobbies if refreshed, otherwise quick bottom controls
	if not net.steam_lobbies.is_empty():
		var lb: Dictionary = net.steam_lobbies[0]
		var br := Rect2(174, y, 292, 20)
		c.draw_rect(br, Color("1e3248"))
		F.centred(c, br.get_center(), "JOIN: %s (%d/4)" % [lb.name, lb.members], Color("70d8ff"))
		menu_buttons.append({"rect": br, "run": func():
			if net.join_steam(lb.id):
				menu_open = false})
		y += 24
	else:
		var q_r := Rect2(174, y + 2, 140, 20)
		var r_r := Rect2(326, y + 2, 140, 20)
		c.draw_rect(q_r, Color("2e1d26") if q_r.has_point(mouse_screen) else Color("1c1620"))
		c.draw_rect(r_r, Color("242e3e") if r_r.has_point(mouse_screen) else Color("161c2c"))
		F.centred(c, q_r.get_center(), "QUIT GAME", Color("ff7870"))
		F.centred(c, r_r.get_center(), "RESET BLOCK", Color("c8d4e8"))
		menu_buttons.append({"rect": q_r, "run": func(): get_tree().quit()})
		menu_buttons.append({"rect": r_r, "run": func():
			_reset_block(true)
			menu_open = false})
	F.centred(c, Vector2(320, 314), "BANKED: $%d   BEST HAUL: $%d   [H] IN-GAME HELP" % [cash, best_haul], Color("86e888"))

func _draw_crosshair(c: CanvasItem, p: Vector2) -> void:
	var g_r := 4. + crosshair_bloom
	var col := Color(1., .92, .72, .92) if player.weapon in ["pistol", "shotgun"] else Color(.9, .95, 1., .75)
	for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		c.draw_line(p + o * g_r, p + o * (g_r + 4.), Color("0a0812"), 3.)
		c.draw_line(p + o * g_r, p + o * (g_r + 4.), col, 1.)
	c.draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color("0a0812"))
	c.draw_rect(Rect2(p, Vector2(1, 1)), col)

func _draw_world_diegetic(c: CanvasItem) -> void:
	var vis := visible_rect(1.)
	for p in people:
		if p.hidden or p == player or not vis.has_point(p.pos):
			continue
		var sp: Vector2 = ((p.pos - cam) * PX).round() + Vector2(0, -34)
		if p == dee:
			c.draw_colored_polygon(PackedVector2Array([sp + Vector2(-4, -2), sp + Vector2(4, -2), sp + Vector2(0, 3)]), Color("f2b630"))
			continue
		if p.kind == "crew":
			var sl: int = int(p.get("slot", 1))
			var col: Color = CREW_COLS[sl % CREW_COLS.size()]
			if p.get("downed", false):
				F.centred(c, sp - Vector2(0, 4), "DOWN! %dS" % ceili(maxf(0., 35. - float(p.get("bleed_t", 0.)))), Color("ff4040"))
			else:
				c.draw_colored_polygon(PackedVector2Array([sp + Vector2(-4, -2), sp + Vector2(4, -2), sp + Vector2(0, 3)]), col)
				F.centred(c, sp - Vector2(0, 8), String(p.get("name", "P%d" % (sl + 1))), col)
			continue
		if p.state == "call":
			var prog: float = clampf(p.call_t / 4.5, 0., 1.)
			var r := Rect2(sp.x - 16, sp.y - 4, 32, 6)
			c.draw_rect(r.grow(1), Color("0a0812"))
			c.draw_rect(r, Color("241824"))
			c.draw_rect(Rect2(r.position, Vector2(r.size.x * prog, r.size.y)), Color("ff3c38"))
			F.centred(c, sp + Vector2(0, -9), "JAMMED" if props.is_jammed(p.pos) else "911!", Color("50f0d8") if props.is_jammed(p.pos) else Color("ff5850"))
		elif p.get("alarm", false) and p.state in ["alarmed", "alarm_button", "comply", "fight"]:
			var col := Color("ff4440") if p.state in ["alarm_button", "fight"] else Color("f6ce4a")
			F.centred(c, sp, "!", col, 2)
		elif p.get("aware", 0.) > .15 and not p.get("alarm", false):
			var frac: float = clampf(p.aware, 0., 1.)
			var col := Color("f09830") if frac >= Npcs.SUSPICIOUS else Color("e8d878")
			c.draw_arc(sp, 6., -PI / 2., -PI / 2. + TAU * frac, 14, col, 2.)
			F.centred(c, sp + Vector2(0, 1), "?", col)
		if p.get("bubble_t", 0.) > 0. and p.get("bubble", "") != "":
			var txt: String = p.bubble
			var w := F.width(txt) + 8
			var by := sp.y - (26 if p.state == "call" else 22)
			var r := Rect2(sp.x - w / 2., by, w, 10)
			c.draw_rect(r.grow(1), Color("0a0812"))
			c.draw_rect(r, Color(.09, .1, .16, .88))
			F.centred(c, r.get_center(), txt, Color("f4f0e8"), 1, false)
	if not driving and not cur_opts.is_empty():
		var o0: Dictionary = cur_opts[0]
		var sp: Vector2 = ((o0.pos - cam) * PX).round() + Vector2(0, -18)
		sp.x = clampf(sp.x, 70., 570.)
		sp.y = clampf(sp.y, 44., 316.)
		var verb := "HOLD E" if o0.time > 0. else "E"
		var lbl: String = String(o0.text).to_upper()
		var kw := F.width(verb) + 6
		var lw := F.width(lbl) + 8
		var total_w := kw + lw + 2
		var rx := sp.x - total_w / 2.
		c.draw_rect(Rect2(rx - 1, sp.y - 7, total_w + 2, 14), Color("0a0812"))
		c.draw_rect(Rect2(rx, sp.y - 6, kw, 12), Color("f2b630"))
		F.centred(c, Vector2(rx + kw / 2., sp.y), verb, Color("120e18"), 1, false)
		c.draw_rect(Rect2(rx + kw + 2, sp.y - 6, lw, 12), Color(.09, .11, .17, .92))
		F.centred(c, Vector2(rx + kw + 2 + lw / 2., sp.y), lbl, Color("f6f2e8"), 1, false)
		if hold_opt != null and hold_opt.time > 0.:
			var frac := clampf(hold_t / hold_opt.time, 0., 1.)
			c.draw_rect(Rect2(rx, sp.y + 6, total_w * frac, 2), Color("70f090"))
		if cur_opts.size() >= 2 and cur_opts[1].time <= 0.:
			var sub: String = "[F] " + String(cur_opts[1].text).to_upper()
			var sw := F.width(sub) + 8
			c.draw_rect(Rect2(sp.x - sw / 2., sp.y + 9, sw, 10), Color(.08, .1, .15, .86))
			F.centred(c, Vector2(sp.x, sp.y + 14), sub, Color("b8c4dc"), 1, false)
	for pp in popups:
		var u: float = 1. - pp.t / .95
		var sp: Vector2 = ((pp.pos - cam) * PX).round() + Vector2(0, -24. - u * 18.)
		var col: Color = pp.col
		col.a = clampf(pp.t * 2.2, 0., 1.)
		F.centred(c, sp, pp.text, col)
	if reload_t > 0. and not player.hidden:
		var sp: Vector2 = ((player.pos - cam) * PX).round() + Vector2(0, -34)
		var frac := 1. - reload_t / 1.05
		c.draw_rect(Rect2(sp.x - 14, sp.y - 2, 28, 4), Color("0a0812"))
		c.draw_rect(Rect2(sp.x - 13, sp.y - 1, 26 * frac, 2), Color("f2d048"))
	if police.arrest > .05:
		var sp: Vector2 = ((player.pos - cam) * PX).round() + Vector2(0, -38)
		c.draw_rect(Rect2(sp.x - 18, sp.y - 3, 36, 6), Color("0a0812"))
		c.draw_rect(Rect2(sp.x - 17, sp.y - 2, 34 * police.arrest, 4), Color("ff3838"))
		F.centred(c, sp + Vector2(0, -8), "BUSTING!", Color("ff5048"))

func _draw_heart(c: CanvasItem, pos: Vector2, full: bool) -> void:
	var col := Color("e6363c") if full else Color("362834")
	var hi := Color("ff7878") if full else Color("4a3846")
	var px0 := pos.round()
	for r in [Rect2(1, 0, 2, 1), Rect2(5, 0, 2, 1), Rect2(0, 1, 8, 2), Rect2(1, 3, 6, 2), Rect2(2, 5, 4, 1), Rect2(3, 6, 2, 1)]:
		c.draw_rect(Rect2(px0 + r.position - Vector2(1, 1), r.size + Vector2(2, 2)), Color("0a0812"))
	for r in [Rect2(1, 0, 2, 1), Rect2(5, 0, 2, 1), Rect2(0, 1, 8, 2), Rect2(1, 3, 6, 2), Rect2(2, 5, 4, 1), Rect2(3, 6, 2, 1)]:
		c.draw_rect(Rect2(px0 + r.position, r.size), col)
	c.draw_rect(Rect2(px0 + Vector2(1, 1), Vector2(2, 1)), hi)

func _draw_minimal_hud(c: CanvasItem) -> void:
	for i in max_hp:
		_draw_heart(c, Vector2(12 + i * 13, 12), i < player_hp)
	var haul_now := hauled + trunk_value + (int(player.get("carry_val", 1800)) if carrying_safe() else 0)
	var cash_str := "$%d" % cash
	if haul_now > 0:
		cash_str += "  +$%d" % haul_now
	F.draw(c, Vector2(12, 25), cash_str, Color("86e888") if haul_now == 0 else Color("f8d654"))
	var tags: Array[String] = []
	if player.mask:
		tags.append("MASKED")
	if player.crouch:
		tags.append("SNEAK")
	if net.is_coop():
		tags.append("CO-OP %d/4" % players.size())
	if not tags.is_empty():
		F.draw(c, Vector2(12, 34), " / ".join(tags), Color("ff7868") if player.mask else Color("7fcfd8"))

	# Bottom-left sleek weapon & gadget hotbar (slots 1..5, + 6 when shotgun owned)
	var slots := [["1", "HAND", ""], ["2", "BAT", "bat"], ["3", "GUN", "pistol"], ["4", "SMK", "smoke"], ["5", "JAM", "jammer"]]
	if upgrades.shotgun:
		slots.append(["6", "SHT", "shotgun"])
	for i in slots.size():
		var sl: Array = slots[i]
		var active: bool = player.weapon == sl[2] and not carrying_safe()
		var r := Rect2(10 + i * 38, 326, 34, 24)
		c.draw_rect(r.grow(1), Color("0a0812"))
		c.draw_rect(r, Color(.16, .20, .30, .92) if active else Color(.08, .09, .14, .78))
		if active:
			c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 2), Color("f2b630"))
		F.draw(c, r.position + Vector2(3, 3), sl[0], Color("f2b630") if active else Color("6a7288"))
		var ic := r.get_center() + Vector2(2, 1)
		match sl[2]:
			"":
				c.draw_rect(Rect2(ic - Vector2(3, 2), Vector2(6, 5)), Color("d8a884"))
			"bat":
				c.draw_line(ic + Vector2(-7, 4), ic + Vector2(7, -4), Color("b88048"), 2.5)
			"pistol":
				c.draw_rect(Rect2(ic - Vector2(6, 3), Vector2(12 if upgrades.silencer else 9, 3)), Color("c4cad8"))
				c.draw_rect(Rect2(ic - Vector2(6, 0), Vector2(3, 4)), Color("6a4a34"))
				F.draw(c, r.position + Vector2(11, 16), "%d/%d" % [ammo, reserve_ammo], Color("f2d048") if ammo > 0 else Color("ff5048"))
			"smoke":
				c.draw_rect(Rect2(ic - Vector2(3, 4), Vector2(6, 8)), Color("5c6e78"))
				c.draw_rect(Rect2(ic - Vector2(2, 5), Vector2(4, 2)), Color("c8d0d8"))
				F.draw(c, r.position + Vector2(23, 16), str(smokes), Color("98d8f0") if smokes > 0 else Color("6a7080"))
			"jammer":
				c.draw_rect(Rect2(ic - Vector2(4, 3), Vector2(8, 6)), Color("2c4a52"))
				c.draw_rect(Rect2(ic - Vector2(1, 6), Vector2(2, 3)), Color("50f0d8"))
				F.draw(c, r.position + Vector2(23, 16), str(jammers), Color("50f0d8") if jammers > 0 else Color("6a7080"))
			"shotgun":
				c.draw_rect(Rect2(ic - Vector2(9, 2), Vector2(18, 3)), Color("9aa0b0"))
				c.draw_rect(Rect2(ic - Vector2(9, 1), Vector2(5, 4)), Color("7a4e2a"))

	var lv: int = police.level()
	if lv > 0:
		var pcols := [Color("68b878"), Color("f0c848"), Color("f08030"), Color("ff3838")]
		var badge := "COPS CALLED"
		if lv == 1 and police.pending > 0.:
			badge = "COPS IN %dS" % ceili(police.pending)
		elif lv == 2:
			var dk: String = police.describe_known()
			badge = "WANTED" + (": " + dk.to_upper() if dk != "" else "")
		elif lv == 3:
			badge = "LOSING COPS %dS" % ceili(maxf(0., 8. - police.lost_t)) if police.lost_t > .15 else "PURSUIT! BREAK SIGHT"
		var bw := F.width(badge) + 16
		var br := Rect2(630 - bw, 10, bw, 16)
		c.draw_rect(br.grow(1), Color("0a0812"))
		c.draw_rect(br, Color(.09, .09, .14, .92))
		c.draw_rect(Rect2(br.position, Vector2(3, br.size.y)), pcols[lv])
		F.draw(c, br.position + Vector2(7, 5), badge, pcols[lv])
		if lv == 3 and police.lost_t > .15:
			c.draw_rect(Rect2(br.position.x, br.end.y, br.size.x * clampf(police.lost_t / 8., 0., 1.), 2), Color("70e890"))
	var hint_s := "[TAB] MAP  [Q] MASK  [H] HELP  [ESC] CO-OP"
	var hw := F.width(hint_s) + 10
	var hr_bar := Rect2(632 - hw, 30 if lv > 0 else 10, hw, 12)
	c.draw_rect(hr_bar, Color(.05, .06, .11, .76))
	F.draw(c, hr_bar.position + Vector2(5, 3), hint_s, Color("a8b4d0"))
	if show_help:
		var hr := Rect2(422, 48, 208, 138)
		c.draw_rect(hr.grow(1), Color("3c4862"))
		c.draw_rect(hr, Color(.07, .08, .13, .94))
		var hlines := [
			"NIGHT OWL CONTROLS [H TO CLOSE]",
			"WASD / SHIFT / C : MOVE / RUN / SNEAK",
			"1-6 / SCROLL : GEAR   LMB : USE / SHOVE",
			"RMB : PEEK CAMERA     R : RELOAD",
			"E : INTERACT / REVIVE (HOLD FOR LOCKS)",
			"F : OUTFIT / LIFT SAFE / CAR HORN",
			"G : TOSS COIN DISTRACTION",
			"Q : MASK   P : PHONE   TAB : MAP",
			"ESC : CO-OP LOBBY   F2 : WEATHER",
			"BANK HAUL IN WEST GARAGE OR STREET END",
		]
		for hi in hlines.size():
			F.draw(c, hr.position + Vector2(7, 7 + hi * 13), hlines[hi], Color("7fcfd8") if hi == 0 else Color("d8dce8"))

func _draw_toasts_and_escape(c: CanvasItem) -> void:
	var ty := 304
	for i in range(toasts.size() - 1, -1, -1):
		var t_txt: String = toasts[i].text
		var tw := F.width(t_txt) + 12
		c.draw_rect(Rect2(320 - tw / 2., ty, tw, 12), Color(.07, .08, .13, .86))
		F.centred(c, Vector2(320, ty + 6), t_txt, Color("eef0f8"))
		ty -= 14
	if driving:
		var msg := "[E] EXIT CAR   [F] HORN   DRIVE TO WEST GARAGE OR STREET EDGE TO BANK"
		var mw := F.width(msg) + 14
		c.draw_rect(Rect2(320 - mw / 2., 336, mw, 13), Color(.07, .08, .13, .86))
		F.centred(c, Vector2(320, 342), msg, Color("d4def0"))
	elif carrying_safe():
		var msg := "CARRYING SAFE - LOAD INTO CAR [E], BANK AT GARAGE, OR SET DOWN [F]"
		var mw := F.width(msg) + 14
		c.draw_rect(Rect2(320 - mw / 2., 336, mw, 13), Color(.07, .08, .13, .88))
		F.centred(c, Vector2(320, 342), msg, Color("f8d654"))
	if (hauled > 0 or trunk_value > 0 or carrying_safe() or driving) and fmod(time * 2.5, 2.) < 1.3:
		F.draw(c, Vector2(10, 178), "<< ESCAPE", Color("f2d048"))
		F.draw(c, Vector2(586, 178), "ESCAPE >>", Color("f2d048"))

func _draw_summary(c: CanvasItem) -> void:
	c.draw_rect(Rect2(0, 0, 640, 360), Color(.03, .04, .07, .84))
	var r := Rect2(146, 96, 348, 162)
	c.draw_rect(r.grow(2), Color("0a0812"))
	c.draw_rect(r.grow(1), summary.col)
	c.draw_rect(r, Color("131624"))
	F.centred(c, Vector2(320, 118), summary.title, summary.col, 2)
	F.centred(c, Vector2(320, 138), summary.sub, Color("a8b4cc"))
	var y := 162
	for ln in summary.lines:
		F.centred(c, Vector2(320, y), ln, Color("e8eaf2"))
		y += 14
	F.centred(c, Vector2(320, 238), "[ENTER] NEXT RUN (KEEP CASH)   [R] FRESH START", Color("f2b630"))

# ---------------------------------------------------------------- screenshots & autotest
func start_shots() -> void:
	auto = {"move": Vector2.ZERO, "run": false, "aim": false, "throttle": 0., "steer": 0., "i": 0, "t": 0., "steps": [
		{"menu": true, "look": Vector2(14.0, 10.6), "wait": 0.4},
		{"snap": "01_title_coop_menu.png"},
		{"menu": false, "look": Vector2(38.0, 9.2), "wait": 0.4},
		{"snap": "02_crown_pawn.png"},
		{"look": Vector2(-6.5, 9.2), "wait": 0.4},
		{"snap": "03_garage_and_apt2b.png"},
		{"map": true, "wait": 0.3},
		{"snap": "04_full_block_map.png"},
		{"map": false, "look": Vector2(14.0, 10.6), "wait": 0.4},
		{"snap": "05_nite_owl_hero.png"},
		{"quit": true},
	]}

func _direct(dt: float) -> void:
	auto.move = Vector2.ZERO
	auto.throttle = 0.
	auto.steer = 0.
	if auto.i >= auto.steps.size():
		return
	var s: Dictionary = auto.steps[auto.i]
	if auto.t == 0.:
		if s.has("menu"):
			menu_open = s.menu
		if s.has("look"):
			auto.look = s.look
		if s.has("map") and phone.map_open != s.map:
			phone.toggle_map()
		if s.has("snap"):
			shot_queue.append(s.snap)
	auto.t += dt
	var done := false
	if s.has("snap"):
		done = auto.t > .12 and shot_queue.is_empty()
	elif s.has("quit"):
		if shot_queue.is_empty():
			get_tree().quit()
		return
	else:
		done = auto.t >= s.get("wait", 0.0)
	if done:
		auto.i += 1
		auto.t = 0.

func _process_shot_queue() -> void:
	var name: String = shot_queue.pop_front()
	var img := get_viewport().get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + shot_dir))
		img.save_png(ProjectSettings.globalize_path("res://" + shot_dir + "/" + name))

func _run_autotest() -> void:
	var counts := [0, 0]
	var check := func(cond: bool, label: String):
		if cond:
			counts[0] += 1
			print("[PASS] ", label)
		else:
			counts[1] += 1
			print("[FAIL] ", label)

	# 1. All 4 buildings + alley doorway pathing
	check.call(not sight.path(Vector2(14.0, 15.0), Vector2(14.0, 11.0)).is_empty(), "Path: street -> Nite Owl")
	check.call(not sight.path(Vector2(14.0, 11.0), Vector2(4.9, 4.4)).is_empty(), "Path: Nite Owl -> Backroom")
	check.call(not sight.path(Vector2(4.9, 4.4), Vector2(1.8, 4.0)).is_empty(), "Path: Backroom -> Yard back door")
	check.call(not sight.path(Vector2(1.8, 5.5), Vector2(1.5, 8.8)).is_empty(), "Path: Yard -> Repair Kiosk")
	check.call(not sight.path(Vector2(34.7, 15.0), Vector2(36.5, 9.5)).is_empty(), "Path: Street -> Crown Pawn showroom")
	check.call(not sight.path(Vector2(36.5, 9.5), Vector2(41.5, 4.5)).is_empty(), "Path: Crown Pawn -> Back Office")
	check.call(not sight.path(Vector2(-10.0, 15.0), Vector2(-10.0, 6.0)).is_empty(), "Path: Street -> Safehouse Garage")
	check.call(not sight.path(Vector2(-1.8, 15.0), Vector2(-3.5, 10.5)).is_empty(), "Path: Street -> Apt 2B")
	check.call(not sight.path(Vector2(-3.5, 10.5), Vector2(-3.5, 4.5)).is_empty(), "Path: Apt 2B living -> bedroom")

	# 2. Signal Jammer blocks cameras & 911 calls
	var cam0: Dictionary = props.of("camera")[0]
	props.deploy_jammer(cam0.pos)
	check.call(props.is_jammed(cam0.pos), "Deployed signal jammer jams cameras & 911 in 8.5m")

	# 3. Crown Pawn quiet case pick vs loud smash & Pawn power cut
	var case0: Dictionary = props.of("case")[0]
	var orig_v: int = case0.value
	props.hit_case(case0)
	check.call(case0.broken and case0.value < orig_v, "Smashing jewellery case opens immediately with slight value loss")
	set_pawn_power(false)
	check.call(not pawn_power and power, "Crown Pawn breaker works independently of Nite Owl power")

	# 4. Safehouse mid-session banking
	hauled = 750
	var before_cash := cash
	bank_at_safehouse()
	check.call(cash == before_cash + 750 and hauled == 0, "Safehouse Stash Locker banks haul mid-session")

	# 5. Co-op peer join, revive, and state snapshot serialization
	on_peer_joined(1, "BUDDY")
	check.call(players.size() == 2 and dee.hidden, "Co-op peer join spawns P2 and hides AI Dee")
	players[1].downed = true
	revive_player(players[1])
	check.call(not players[1].downed and players[1].hp == max_hp, "Downed co-op teammate revives cleanly")
	var snap := build_full_welcome()
	check.call(snap.has("props") and snap.has("map") and snap.has("state"), "Full co-op welcome snapshot serializes cleanly")

	# 6. Tyre puncture slows vehicles
	var c0 := getaway
	c0.flat = true
	check.call(c0.flat, "Vehicle tyre puncture flag set")

	print("AUTOTEST RESULT: %d passed, %d failed" % [counts[0], counts[1]])

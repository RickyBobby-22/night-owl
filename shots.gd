extends Node
# Staged pictures and a frame-rate reading. Only run through tools/capture.py, off the owner's desktop.
var g
var mode := ""
var list := []
var out := "res://shots"

func _ready() -> void:
	if not OS.has_feature("editor"):
		out = OS.get_executable_path().get_base_dir() + "/shots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	run.call_deferred()

func wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_window().get_texture().get_image().save_png(out + "/%s.png" % nm)

func go(map: String, pos: Vector2, aim: Vector2, extra := {}) -> void:
	g.enter(map)
	g.fade = 0.
	var p: Dictionary = g.local()
	p.pos = pos
	p.prev = pos
	g.cam = pos
	g.bot = {"mv": Vector2.ZERO, "aim": aim}
	g.bot.merge(extra, true)
	g.job_t = 8.

func run() -> void:
	var sz := Vector2i(2560, 1080)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var q := a.trim_prefix("--size=").split("x")
			sz = Vector2i(int(q[0]), int(q[1]))
		if a.begins_with("--only="):
			list = Array(a.trim_prefix("--only=").split(","))
	get_window().size = sz
	await wait(10)
	if "mix" in list:
		await mix()
	elif mode == "--fps":
		await fps()
	else:
		for k in ["title", "den", "range", "board", "rack", "tools", "coats", "nite", "shop", "wheel", "fight", "ram", "dark", "pawn", "vault", "smash", "alley", "cops", "cruisers", "paid", "dead", "card", "pause", "boom", "smoke", "mg_pick", "mg_dial", "mg_cut", "pad", "glass", "pings", "alarm_call"]:
			if list.is_empty() or k in list:
				await call("s_" + k)
	get_tree().quit()

# Records twenty seconds of the real mix, before the limiter, so its levels can be measured without hearing it.
func mix() -> void:
	var rec := AudioEffectRecord.new()
	rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, rec, 0)
	go("nite", Vector2(15, 12), Vector2(10, 12))
	await get_tree().create_timer(1.).timeout
	g.local().own = ["pistol", "bat", "smg", "shotgun"]
	rec.set_recording_active(true)
	var marks := {}
	var a := Time.get_ticks_msec()
	for part in ["calm", "pistol", "shotgun", "smg", "boom", "den"]:
		marks[part] = (Time.get_ticks_msec() - a) / 1000.
		var p: Dictionary = g.local()
		p.vest = 99; p.hp = 999; p.max_hp = 3
		if part in ["pistol", "shotgun", "smg"]:
			g.combat.equip(p, part)
			g.bot["fire"] = true; g.bot["fire_p"] = true
		if part == "boom":
			g.ev("boom", [Vector2(22, 12), 3.4])
			g.call_police("PANIC BUTTON.", 6.)
		if part == "den":
			g.enter("den")
			g.bot = {"mv": Vector2(1, 0), "aim": Vector2(20, 11)}
		await get_tree().create_timer(3.4).timeout
		print("[MIX] ", part, " w %s ammo %s dead %s over %s heat %d" % [p.w, p.ammo, p.dead, g.over, g.heat])
	rec.set_recording_active(false)
	rec.get_recording().save_to_wav(out + "/mix.wav")
	print("[MIX] ", JSON.stringify(marks), " heat %d music %s" % [g.heat, g.sfx.track])

func fps() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for s in [["den", Vector2(15, 11), Vector2(20, 11)], ["nite", Vector2(15, 12), Vector2(10, 12)], ["pawn", Vector2(12, 17), Vector2(12, 12)]]:
		go(s[0], s[1], s[2])
		await wait(60)
		var a := Time.get_ticks_usec()
		var worst := 0.
		for i in 600:
			var b := Time.get_ticks_usec()
			await get_tree().process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - b) / 1000.)
			if s[0] != "den" and i == 200:
				g.combat.explode(s[1] + Vector2(3, 0), 3.4)
				g.call_police("TEST.", 1.)
		print("[FPS] %s avg %.0f worst frame %.1f ms  size %s" % [s[0], 600. / ((Time.get_ticks_usec() - a) / 1e6), worst, get_window().size])

func s_title() -> void:
	go("den", Vector2(9.4, 9), Vector2(12, 9)); g.menu = "title"; await wait(30); await snap("title"); g.menu = ""
func s_den() -> void:
	go("den", Vector2(13.4, 5.2), Vector2(14.4, 3)); await wait(30); await snap("den")
func s_range() -> void:
	go("den", Vector2(16, 14.8), Vector2(24, 14.4)); g.combat.equip(g.local(), "pistol"); await wait(30)
	g.bot.fire_p = true; await wait(3); g.bot.fire_p = false; await snap("range")
func s_board() -> void:
	go("den", Vector2(13.4, 5.2), Vector2(14.4, 3)); g.menu = "board"; await wait(20); await snap("board"); g.menu = ""
func s_rack() -> void:
	go("den", Vector2(22, 5.2), Vector2(22, 3)); g.menu = "rack"; await wait(20); await snap("rack"); g.menu = ""
func s_nite() -> void:
	go("nite", Vector2(16.4, 19.6), Vector2(16.4, 15)); await wait(60); await snap("nite")
func s_shop() -> void:
	go("nite", Vector2(14.2, 11), Vector2(18, 8)); await wait(60); await snap("shop")
func s_wheel() -> void:
	go("nite", Vector2(14.2, 11), Vector2(18, 8)); g.local().own = ["pistol", "bat", "shotgun", "revolver"]; await wait(10)
	g.open_wheel(); g.wheel_v = Vector2(22, 8); await wait(20); await snap("wheel"); g.wheel = false
func s_fight() -> void:
	go("nite", Vector2(14.6, 12.2), Vector2(18.2, 8)); var p: Dictionary = g.local(); p.own.append("shotgun"); p.mask = true; g.combat.equip(p, "shotgun"); await wait(50)
	g.bot.aim = g.npcs.by_id(1).pos + Vector2(0, -.4); g.bot.fire_p = true; await wait(4); g.bot.fire_p = false; await snap("fight"); await wait(30); await snap("fight2")
func s_ram() -> void:
	go("nite", Vector2(13, 12.5), Vector2(8, 12)); await wait(20)
	for i in g.world.objs.size():
		if g.world.objs[i].base == "pickup":
			g.uses.host_use(g.local(), "obj", i, "ram")
	await wait(64); await snap("ram"); await wait(90); await snap("ram2")
func s_dark() -> void:
	go("nite", Vector2(22.4, 12.2), Vector2(26, 12)); g.combat.cut_power(); await wait(40); await snap("dark")
func s_pawn() -> void:
	go("pawn", Vector2(12, 21.4), Vector2(12, 18)); await wait(60); await snap("pawn")
func s_smash() -> void:
	go("pawn", Vector2(12.2, 17.7), Vector2(9.4, 18.2)); var p: Dictionary = g.local(); p.mask = true; g.combat.equip(p, "bat"); await wait(20)
	for i in g.world.objs.size():
		if g.world.objs[i].base in ["case_gold", "crown"]:
			g.combat.obj_hit(i, 5., g.world.ocentre(g.world.objs[i]), Vector2(0, 1), p)
	await wait(14); await snap("smash")
func s_vault() -> void:
	go("pawn", Vector2(20.9, 10.4), Vector2(21, 7)); await wait(40); await snap("vault")
func s_alley() -> void:
	go("pawn", Vector2(3, 11), Vector2(3, 6)); await wait(40); await snap("alley")
func s_cops() -> void:
	go("pawn", Vector2(24, 21.6), Vector2(16, 22)); var p: Dictionary = g.local(); p.mask = true; p.own.append("smg"); g.combat.equip(p, "smg"); p.max_hp = 99; p.hp = 99; g.raise_heat(2); g.wave = 1; g.npcs.send_wave(1); await wait(150); await snap("cops")
func s_paid() -> void:
	go("nite", Vector2(20, 20.6), Vector2(16, 18)); g.local().bag = 1840.; g.heat = 1; g.way("till_open"); g.way("code"); g.way("power"); g.try_leave(); await wait(170); await snap("paid")
func s_dead() -> void:
	go("nite", Vector2(14, 12), Vector2(16, 12)); g.local().hp = 1; g.local().bag = 600.; await wait(10); g.hurt_me(1, Vector2(1, 0)); await wait(70); await snap("dead")
func s_card() -> void:
	go("nite", Vector2(14, 12), Vector2(16, 12)); await wait(10); g.save.ways = {"nite": ["till_open", "code", "ram"]}; Input.parse_input_event(key(KEY_TAB)); await wait(10); await snap("card"); var up := key(KEY_TAB); up.pressed = false; Input.parse_input_event(up)
func key(k: int) -> InputEventKey:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = true; return e
func s_boom() -> void:
	go("nite", Vector2(12, 12), Vector2(7, 14)); await wait(20); g.combat.explode(Vector2(7, 15.8), 4.2); await wait(9); await snap("boom"); await wait(60); await snap("boom2")
func s_smoke() -> void:
	go("pawn", Vector2(12, 18), Vector2(12, 13)); g.world.emit_smoke(Vector2(15, 15), 9., 14.); await wait(160); await snap("smoke")
func s_pause() -> void:
	go("nite", Vector2(14, 12), Vector2(16, 12)); await wait(20); g.menu = "pause"; await wait(10); await snap("pause")
func s_tools() -> void:
	go("den", Vector2(22, 5.2), Vector2(22, 3)); g.save.bank = 2500.; g.menu = "rack"; g.hud.rack_tab = 1; await wait(16); await snap("tools"); g.menu = ""
func s_coats() -> void:
	go("den", Vector2(26, 5.2), Vector2(26, 3)); g.save.bank = 2500.; g.menu = "coat"; await wait(16); await snap("coats"); g.menu = ""
func s_mg_pick() -> void:
	go("nite", Vector2(22.75, 10.45), Vector2(22.75, 9)); await wait(10); g.bot.use = true; g.bot.use_p = true; await wait(2); g.bot.use = false; g.bot.use_p = false; await wait(20); await snap("mg_pick"); g.uses.stop_game(g.local())
func s_mg_dial() -> void:
	go("nite", Vector2(26.6, 6.7), Vector2(26.6, 5.8)); g.local().kit.append("stetho"); await wait(10); g.bot.use = true; g.bot.use_p = true; await wait(2); g.bot.use = false; g.bot.use_p = false; await wait(20); await snap("mg_dial"); g.uses.stop_game(g.local())
func s_mg_cut() -> void:
	go("pawn", Vector2(12.0, 17.4), Vector2(12.0, 16.0)); g.local().kit.append("cutter"); await wait(10)
	g.uses.start_game(g.local(), "cut_shot", ["cut", "CUT THE GLASS", 0., true, {"k": "cut"}])
	g.uses.game.a = 2.4; await wait(14); await snap("mg_cut"); g.uses.stop_game(g.local())
func s_cruisers() -> void:
	go("pawn", Vector2(20, 21.8), Vector2(16, 22)); g.ev("addobj", ["cruiser", Vector2(14, 21.8), 0]); g.ev("addobj", ["cruiser", Vector2(21, 21.8), 1]); await wait(20); await snap("cruisers")
func s_alarm_call() -> void:
	go("pawn", Vector2(14.5, 16.5), Vector2(14.5, 12)); await wait(16)
	var gd: Dictionary = g.npcs.list.filter(func(n): return n.kind == "guard")[0]
	gd.pos = Vector2(14.5, 14.2); gd.prev = gd.pos; gd.vis = 1.; g.npcs.react(gd); gd.call_t = 1.9; gd.call_p = .6
	g.call_police("PANIC BUTTON", 24., "silent"); await wait(12); await snap("alarm_call")
func s_pad() -> void:
	go("nite", Vector2(16, 19.6), Vector2(16, 15)); g.save.runs = 0; g.job_t = 9.; g.pad.on = true; await wait(20); await snap("pad"); g.pad.on = false
func s_glass() -> void:
	go("nite", Vector2(13.1, 18.8), Vector2(13.1, 15)); await wait(12); g.ev("win", [0]); g.ev("win", [1]); await wait(20); await snap("glass")
func s_pings() -> void:
	go("nite", Vector2(14.5, 12.2), Vector2(18, 8)); var b: Dictionary = g.new_player(1, "BUDDY"); g.gear_up(b); b.pos = Vector2(16.2, 11.4); b.prev = b.pos; b.net_pos = b.pos; b.use_t = .62; b.use_need = 1.; b.use_txt = "PICK THE LOCK"; g.players.append(b); await wait(20); g.point_at(g.npcs.by_id(1).pos); g.point_at(Vector2(18.5, 10.5)); await wait(14); await snap("pings"); g.players = [g.local()]

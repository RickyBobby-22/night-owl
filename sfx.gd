extends RefCounted
# Plays the synthesised bank. Positions are in metres; the music has a calm and a loud stem in step.
const POOL := 22
const NAMES := ["pistol", "revolver", "smg", "shotgun", "silent", "rifle", "pump", "empty", "magout", "magin", "shellin", "cock", "casing0", "casing1", "shell", "hit0", "hit1", "hit2", "crunch", "swing", "punch", "glass0", "glass1", "glass2", "crash", "boom", "thud", "bodyfall", "door", "slam", "locked", "unlock", "pick", "buzz", "power", "cash0", "cash1", "cash2", "till", "bag", "step0", "step1", "step2", "step3", "wetstep0", "wetstep1", "dive", "roll", "alarm", "firebell", "phone", "beep", "beephi", "ui", "uiok", "uino", "wheel", "smoke", "pin", "spray", "drill", "micro", "ding", "spark", "drum", "feedback", "twang", "bark", "gasp", "scream", "grunt", "shout", "engine", "start", "skid", "siren", "rain", "hum", "grind", "scrape", "tick", "set", "jam", "zap", "flash", "cough0", "cough1", "ping", "jamon", "win", "lose", "stinger"]
const TRIM := {"pistol": -3., "smg": -5., "shotgun": -1., "revolver": -1., "boom": 1., "stinger": -5., "win": -7., "lose": -7., "firebell": -8., "feedback": -5., "door": -6., "bodyfall": -4., "scream": -8., "gasp": -8., "shout": -7., "grunt": -5., "flash": -2.}

var g
var bank := {}
var pool: Array = []
var at := 0
var loops := {}
var calm: AudioStreamPlayer
var loud: AudioStreamPlayer
var track := ""
var music_on := true
var silent := false
var alarm_t := 0.

func _init(game) -> void:
	g = game
	silent = g.head
	if silent:
		return
	# a grenade, a shotgun and a siren at once should duck, not crackle
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -.5
		lim.release = .12
		AudioServer.add_bus_effect(0, lim)
	for n in NAMES:
		bank[n] = load("res://assets/sfx/%s.wav" % n)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		g.add_child(p)
		pool.append(p)
	for n in ["rain", "siren", "hum", "alarm", "firebell"]:
		var p := AudioStreamPlayer.new()
		p.stream = looped(bank[n])
		p.volume_db = -60.
		g.add_child(p)
		p.play()
		loops[n] = p
	calm = AudioStreamPlayer.new()
	loud = AudioStreamPlayer.new()
	g.add_child(calm)
	g.add_child(loud)

func looped(s: AudioStreamWAV) -> AudioStreamWAV:
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s

func play(k: String, pos: Vector2, vol := 1., flat := false) -> void:
	if silent or not bank.has(k):
		return
	var v := vol
	var pan := 1.
	if not flat:
		var d: float = g.local().pos.distance_to(pos)
		v *= clampf(1.15 - d / 26., 0., 1.)
		if d > 2. and not g.world.los(g.local().pos, pos, false, true):
			v *= .55
			pan = .94
	if v * g.save.vol < .01:
		return
	var p: AudioStreamPlayer = pool[at % POOL]
	at += 1
	p.stream = bank[k]
	p.volume_db = linear_to_db(v * g.save.vol) + TRIM.get(k, 0.)
	p.pitch_scale = g.rng.randf_range(.95, 1.05) * pan * lerpf(.55, 1., clampf(g.tscale, 0., 1.))
	p.play()

func music(t: String) -> void:
	if silent or t == track:
		return
	track = t
	calm.stream = looped(load("res://assets/sfx/music_%s.wav" % t))
	loud.stream = looped(load("res://assets/sfx/music_%s_loud.wav" % t)) if t != "den" else null
	calm.volume_db = -60.
	loud.volume_db = -60.
	calm.play()
	if loud.stream != null:
		loud.play()

func set_music(on: bool) -> void:
	music_on = on

func glide(p: AudioStreamPlayer, want: float, dt: float, rate := 40.) -> void:
	p.volume_db = move_toward(p.volume_db, linear_to_db(maxf(want, .0008)), dt * rate)

func step(dt: float) -> void:
	if silent:
		return
	var me: Dictionary = g.local()
	var out: bool = not g.world.indoors(me.pos)
	glide(loops.rain, 0. if g.scene == "den" else (.10 if out else .022) * g.save.vol, dt)
	var sir := 0.
	if g.wave > 0 and g.over == "":
		sir = .16
	elif g.police_t >= 0. and g.police_t < 12.:
		sir = (1. - g.police_t / 12.) * .14
	glide(loops.siren, sir * g.save.vol * g.save.music * 1.2, dt)
	glide(loops.hum, .018 * g.save.vol if g.world.power and not out and g.scene == "job" else 0., dt)
	var m: float = g.save.music * g.save.vol * (.42 if music_on else 0.)
	if g.menu == "pause" or g.over != "":
		m *= .4
	var hot: bool = g.heat >= 2 or g.npcs.list.any(func(n): return n.state == "fight")
	glide(calm, m * (0. if hot and loud.stream != null else 1.), dt, 60. if hot else 22.)
	glide(loud, m * 1.15 if hot else 0., dt, 90. if hot else 18.)
	calm.pitch_scale = lerpf(.6, 1., clampf(g.tscale, 0., 1.))
	loud.pitch_scale = calm.pitch_scale
	# the shop alarm rings inside the shop: full at first, then it settles under everything else
	var on: bool = g.scene == "job" and g.over == "" and g.wave == 0
	var ring: bool = on and g.heat >= 2 and g.world.power and not g.world.fire and g.alarm_kind == "loud"
	alarm_t = alarm_t + dt if ring else 0.
	var near := 0.
	if on and (ring or g.world.fire):
		for r in g.world.rooms:
			near = maxf(near, clampf(1.1 - me.pos.distance_to(me.pos.clamp(r.rect.position, r.rect.end)) / 16., .12, 1.))
		near *= .55 if out else 1.
	glide(loops.alarm, near * lerpf(.085, .04, clampf((alarm_t - 4.) / 3., 0., 1.)) * g.save.vol if ring else 0., dt, 70.)
	glide(loops.firebell, near * .075 * g.save.vol if on and g.world.fire else 0., dt, 70.)

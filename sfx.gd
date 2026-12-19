extends RefCounted
# Procedural audio engine: continuous seamless loops (rain ambience, car engine, police siren)
# plus a pool of punchy spatial one-shot sound effects.
const L = preload("res://layout.gd")
const RATE := 22050
const POOL := 12

var g
var host: Node
var bank := {}
var players: Array[AudioStreamPlayer] = []
var cursor := 0

var rain_p: AudioStreamPlayer
var engine_p: AudioStreamPlayer
var siren_p: AudioStreamPlayer

func _init(game, parent: Node) -> void:
	g = game
	host = parent
	for i in POOL:
		var p := AudioStreamPlayer.new()
		host.add_child(p)
		players.append(p)
	_build()
	_setup_loops()

func _make_wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var s := clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes[i * 2] = s & 0xff
		bytes[i * 2 + 1] = (s >> 8) & 0xff
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

func _synth(secs: float, fn: Callable, loop := false) -> AudioStreamWAV:
	var n := maxi(64, int(secs * RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = n * 131 + 29
	for i in n:
		var t := float(i) / RATE
		var u := float(i) / n
		out[i] = clampf(fn.call(t, u, r), -1., 1.)
	return _make_wav(out, loop)

func _build() -> void:
	bank["door"] = _synth(.16, func(t, u, r):
		var env := pow(1. - u, 2.)
		var click := sin(TAU * 920. * t) * (.35 if u < .12 else 0.)
		return (sin(TAU * (145. - u * 55.) * t) * .55 + click + r.randf_range(-.22, .22)) * env * .6)
	bank["glass"] = _synth(.52, func(t, u, r):
		var env := pow(1. - u, 1.35)
		var hi := sin(TAU * (2600. + 950. * sin(t * 75.)) * t) * .35 + sin(TAU * 4100. * t) * .22
		var crack: float = r.randf_range(-1., 1.) * (.85 if u < .2 else .38)
		return (hi + crack) * env * .7)
	bank["thud"] = _synth(.20, func(t, u, r):
		var env := pow(1. - u, 2.1)
		return (sin(TAU * (115. - 75. * u) * t) * .85 + r.randf_range(-.32, .32)) * env * .75)
	bank["swing"] = _synth(.15, func(t, u, r):
		var env := sin(u * PI)
		return r.randf_range(-.5, .5) * env * (.65 + .35 * sin(TAU * 240. * t)))
	bank["shot"] = _synth(.30, func(t, u, r):
		var env := pow(1. - u, 2.2)
		var punch := sin(TAU * (280. * pow(1. - u, 2.2) + 42.) * t) * .68
		var crack: float = r.randf_range(-1., 1.) * (.95 if u < .16 else .45)
		return (punch + crack) * env * .9)
	bank["casing"] = _synth(.10, func(t, u, r):
		var env := pow(1. - u, 2.4)
		return (sin(TAU * 4600. * t) * .45 + sin(TAU * 6200. * t) * .3) * env * .28)
	bank["tick"] = _synth(.05, func(t, u, r):
		var env := pow(1. - u, 3.)
		return (sin(TAU * 1800. * t) * .5 + r.randf_range(-.2, .2)) * env * .35)
	bank["horn"] = _synth(.36, func(t, u, r):
		var env := minf(1., u * 14.) * minf(1., (1. - u) * 8.)
		return (sin(TAU * 370. * t) * .45 + sin(TAU * 466. * t) * .4 + sin(TAU * 740. * t) * .15) * env * .42)
	bank["cash"] = _synth(.28, func(t, u, r):
		var env := pow(1. - u, 1.3)
		var f := 1320. if u < .3 else 1760.
		return (sin(TAU * f * t) * .5 + sin(TAU * f * 1.5 * t) * .28) * env * .42)
	bank["phone"] = _synth(.18, func(t, u, r):
		var env := sin(u * PI)
		var f := 880. if u < .48 else 1175.
		return sin(TAU * f * t) * env * .26)
	bank["ping"] = _synth(.16, func(t, u, r):
		var env := pow(1. - u, 1.8)
		return sin(TAU * (740. + 240. * u) * t) * env * .32)
	bank["breaker"] = _synth(.26, func(t, u, r):
		var env := pow(1. - u, 1.9)
		return (sin(TAU * (175. - 125. * u) * t) * .7 + r.randf_range(-.45, .45)) * env * .7)
	bank["smoke"] = _synth(.55, func(t, u, r):
		var env := minf(1., u * 6.) * pow(1. - u, 1.05)
		return r.randf_range(-.55, .55) * env * .55)
	bank["alarm"] = _synth(.20, func(t, u, r):
		var env := minf(1., u * 10.) * minf(1., (1. - u) * 10.)
		return (sin(TAU * 1520. * t) * .52 + sin(TAU * 1555. * t) * .35) * env * .32)
	bank["step"] = _synth(.06, func(t, u, r):
		var env := pow(1. - u, 2.)
		return r.randf_range(-.28, .28) * env * .25)
	bank["hit"] = _synth(.18, func(t, u, r):
		var env := pow(1. - u, 1.9)
		return (sin(TAU * (105. - 60. * u) * t) * .85 + r.randf_range(-.55, .55)) * env * .8)

func _setup_loops() -> void:
	# Filtered pink-ish rain loop (2 seconds seamless).
	var rain_n := int(2.0 * RATE)
	var rain_s := PackedFloat32Array()
	rain_s.resize(rain_n)
	var r := RandomNumberGenerator.new()
	r.seed = 404
	var lp := 0.0
	for i in rain_n:
		var white := r.randf_range(-1., 1.)
		lp = lp * .78 + white * .22
		var drop := white * .15 if r.randf() < .012 else 0.0
		rain_s[i] = clampf((lp * .7 + drop) * .35, -1., 1.)
	rain_p = AudioStreamPlayer.new()
	rain_p.stream = _make_wav(rain_s, true)
	rain_p.volume_db = -30.0
	host.add_child(rain_p)
	rain_p.play()

	# Warm low engine rumble loop (0.5 s seamless).
	var eng_wav := _synth(.5, func(t, _u, rr):
		return (sin(TAU * 54. * t) * .45 + sin(TAU * 108. * t) * .28 + sin(TAU * 162. * t) * .12 + rr.randf_range(-.08, .08)) * .35, true)
	engine_p = AudioStreamPlayer.new()
	engine_p.stream = eng_wav
	engine_p.volume_db = -60.0
	host.add_child(engine_p)
	engine_p.play()

	# Distant police siren wail loop (1.2 s seamless).
	var sir_wav := _synth(1.2, func(t, u, _rr):
		var f := 640. + 240. * sin(u * TAU)
		return (sin(TAU * f * t) * .55 + sin(TAU * f * 2. * t) * .15) * .32, true)
	siren_p = AudioStreamPlayer.new()
	siren_p.stream = sir_wav
	siren_p.volume_db = -60.0
	host.add_child(siren_p)
	siren_p.play()

func update_ambience(dt: float) -> void:
	if g.player.is_empty():
		return
	var p: Vector2 = g.player.pos
	# Rain loop: fuller outside, muffled inside Nite Owl/Kiosk, silent when dry.
	var want_rain := -60.0
	if g.raining:
		want_rain = -24.0 if L.indoors(p) else -15.5
	rain_p.volume_db = move_toward(rain_p.volume_db, want_rain, dt * 24.)

	# Engine hum when driving.
	if g.driving and not g.active_car.is_empty():
		var spd: float = absf(g.active_car.speed)
		engine_p.volume_db = move_toward(engine_p.volume_db, -14.0 + minf(spd * .4, 5.0), dt * 30.)
		engine_p.pitch_scale = lerpf(engine_p.pitch_scale, .78 + clampf(spd / 13., 0., 1.2), minf(1., dt * 8.))
	else:
		engine_p.volume_db = move_toward(engine_p.volume_db, -60.0, dt * 35.)

	# Police siren distance attenuation.
	var best_s := 0.0
	for car in g.cars:
		if not car.gone and car.siren:
			var att := clampf(1. - p.distance_to(car.pos) / 34., 0., 1.)
			best_s = maxf(best_s, att)
	var want_s := linear_to_db(best_s * .35) if best_s > .02 else -60.0
	siren_p.volume_db = move_toward(siren_p.volume_db, want_s, dt * 28.)

func play(kind: String, pos: Vector2, gain := 1.0) -> void:
	if not bank.has(kind):
		return
	var ear: Vector2 = g.player.pos if not g.player.is_empty() else Vector2(15., 14.)
	var d := ear.distance_to(pos)
	var atten := clampf(1. - d / 28., 0., 1.)
	var vol := atten * gain
	if vol < .02:
		return
	var p := players[cursor % POOL]
	cursor += 1
	p.stream = bank[kind]
	p.volume_db = linear_to_db(vol * .78)
	p.pitch_scale = g.rng.randf_range(.92, 1.08)
	p.play()

func play_ui(kind: String, gain := .7) -> void:
	if not bank.has(kind):
		return
	var p := players[cursor % POOL]
	cursor += 1
	p.stream = bank[kind]
	p.volume_db = linear_to_db(gain * .65)
	p.pitch_scale = 1.0
	p.play()

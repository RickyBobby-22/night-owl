extends RefCounted
# Short hands-on jobs: locks, dials, drills, glass, wires. The world keeps moving while you do them.
# Rules only: no drawing, no sound. step() returns what just happened so the caller can react, and the
# tests can play every one of them with nothing but the same inputs a person has.
#   inp: mv (WASD or left stick), dir (where the mouse or stick points from the middle), press, hold
const NAMES := {"pick": "SET THE PINS", "dial": "LISTEN FOR THE NUMBER", "drill": "KEEP IT IN THE GREEN", "grind": "HOLD THE LINE", "cut": "TRACE THE CIRCLE", "wires": "MATCH THE WIRES", "prise": "LET GO IN THE GREEN"}

var kind := ""
var lv := 0
var span := 4.           # seconds of good work, for the ones that are about work
var n := 3
var rng := RandomNumberGenerator.new()
var t := 0.
var prog := 0.
var at := 0             # pins set, numbers found, wires matched, pulls made
var lock := 0.          # a moment lost after a mistake
var good := 0.          # for flashes
var bad := 0.
var still := false      # the player has let go of the movement keys since starting
var still_t := 0.
# pick
var ph := 0.
var pos := 0.
var zone := .5
var half := .12
# dial
var val := 0.
var want := 0.
var run := 0.
var near := 0.
# drill
var heat := 0.
# grind
var x := 0.
var v := 0.
# cut
var a := 0.
var lead := 0.
var strain := 0.
var cracks := 0
# wires
var seq: Array = []
var ready := true
# prise
var armed := false

func _init(k: String, o := {}) -> void:
	kind = k
	lv = int(o.get("lv", 0))
	span = float(o.get("len", 4.))
	rng.randomize()
	if o.has("seed"):
		rng.seed = int(o.seed)
	match kind:
		"pick":
			var pro: bool = o.get("pro", false)
			n = 3 + lv - (1 if pro else 0)
			half = .18 if pro else .125
			next_pin()
		"dial":
			n = 3
			val = rng.randf_range(0., 100.)
			next_number()
		"wires":
			n = 4 + lv
			for i in n:
				seq.append(rng.randi_range(0, 3))
		"prise":
			n = int(o.get("n", 2))
			next_pull()
		"cut":
			a = 0.

func next_pin() -> void:
	ph = 0.
	zone = rng.randf_range(.35, .86)

func next_number() -> void:
	want = fposmod(val + rng.randf_range(22., 78.), 100.)

func next_pull() -> void:
	zone = rng.randf_range(.62, .84)
	half = .1
	pos = 0.

func slip(secs := .3) -> String:
	bad = 1.
	lock = secs
	return "slip"

func hit() -> String:
	at += 1
	good = 1.
	return "set"

func over() -> bool:
	return prog >= 1.

# Which of them use the movement keys, so walking away can't be how you stop.
func steers() -> bool:
	return kind in ["dial", "grind", "wires"]

func gap(p: float, q: float) -> float:
	return absf(fposmod(p - q + 50., 100.) - 50.)

func step(dt: float, inp: Dictionary) -> Array:
	var ev := []
	t += dt
	lock = maxf(0., lock - dt)
	good = maxf(0., good - dt * 3.)
	bad = maxf(0., bad - dt * 2.5)
	var mv: Vector2 = inp.get("mv", Vector2.ZERO)
	var press: bool = inp.get("press", false) and lock <= 0.
	var hold: bool = inp.get("hold", false) and lock <= 0.
	match kind:
		"pick":
			ph += dt * (2.1 + at * .3)
			pos = .5 - .5 * cos(ph)
			if press:
				if absf(pos - zone) < half:
					ev.append(hit())
					next_pin()
				else:
					if at > 0 and lv > 0:
						at -= 1
					ev.append(slip())
			prog = float(at) / n
		"dial":
			var was := int(val)
			if absf(mv.x) > .2:
				run += dt
				val = fposmod(val + mv.x * lerpf(7., 46., minf(1., run / .7)) * dt, 100.)
			else:
				run = 0.
			var d := gap(val, want)
			near = clampf(1. - d / 16., 0., 1.)
			if int(val) != was:
				ev.append("tick")
			if press:
				if d <= 2.2:
					ev.append(hit())
					next_number()
				else:
					ev.append(slip(.45))
			prog = float(at) / n
		"drill":
			if hold:
				heat += dt * .36
				prog += dt / span * (1. if heat > .45 and heat < .85 else .45)
				ev.append("work")
			else:
				heat = maxf(0., heat - dt * .5)
			if heat >= 1.:
				heat = .55
				ev.append(slip(1.4))
		"grind":
			var force := sin(t * 1.7 + float(rng.seed % 7)) * 1.5 + sin(t * 3.3) * .9
			if hold:
				v += (force + mv.x * 4.2) * dt
				v *= exp(-dt * 1.6)
				x += v * dt
				ev.append("work")
				if absf(x) < .36:
					prog += dt / span
				if absf(x) >= 1.:
					x = 0.
					v = 0.
					prog = maxf(0., prog - .08)
					ev.append(slip(.7))
			else:
				v = 0.
				x = move_toward(x, 0., dt * 1.4)
		"cut":
			var dir: Vector2 = inp.get("dir", Vector2.ZERO)
			lead = 0.
			if dir.length() > .4 and lock <= 0.:
				lead = angle_difference(a - PI / 2., dir.angle())
				if lead > .03 and lead < 1.5:
					a += minf(lead, 2.3 * dt)
					ev.append("work")
			strain = maxf(0., strain + (1.7 if lead > .85 and lead < 1.5 else -.7) * dt)
			if strain >= 1.:
				strain = 0.
				cracks += 1
				ev.append(slip(.4) if cracks < 3 else "break")
			prog = a / TAU
		"wires":
			if mv.length() < .35:
				ready = true
			elif ready and mv.length() > .6 and lock <= 0.:
				ready = false
				var k := posmod(roundi(mv.angle() / (PI / 2.)), 4)       # 0 right, 1 down, 2 left, 3 up
				if k == seq[at]:
					ev.append(hit())
				else:
					at = maxi(0, at - 1)
					ev.append(slip(.35))
			prog = float(at) / n
		"prise":
			if hold:
				if press:
					armed = true
				if armed:
					pos += dt * 1.15
					if pos >= 1.:
						armed = false
						pos = 0.
						ev.append(slip(.45))
			elif armed:
				armed = false
				if absf(pos - zone) < half:
					ev.append(hit())
					next_pull()
				elif pos > .25:
					ev.append(slip(.35))
				pos = 0.
			else:
				pos = 0.
			prog = float(at) / n
	if prog >= .999:
		prog = 1.
		ev.append("done")
	return ev

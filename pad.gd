extends RefCounted
# A controller, twin-stick style: left stick walks, right stick aims, triggers steady and shoot.
# Whichever device was touched last owns the screen, so prompts always match what is in your hands.
const BTN := {JOY_BUTTON_A: "jA", JOY_BUTTON_B: "jB", JOY_BUTTON_X: "jX", JOY_BUTTON_Y: "jY", JOY_BUTTON_LEFT_SHOULDER: "jLB", JOY_BUTTON_RIGHT_SHOULDER: "jRB", JOY_BUTTON_LEFT_STICK: "jLS", JOY_BUTTON_RIGHT_STICK: "jRS",
	JOY_BUTTON_DPAD_UP: "jUP", JOY_BUTTON_DPAD_DOWN: "jDOWN", JOY_BUTTON_DPAD_LEFT: "jLEFT", JOY_BUTTON_DPAD_RIGHT: "jRIGHT", JOY_BUTTON_START: "jMENU", JOY_BUTTON_BACK: "jVIEW"}
# what each action shows: keyboard text, pad sprite
const KEYS := {"use": ["E", "b_a"], "alt": ["F", "b_y"], "wheel": ["Q", "b_lb"], "mask": ["V", "b_ddown"], "crouch": ["C", "b_b"], "dive": ["SPACE", "b_rb"], "ads": ["RMB", "b_lt"], "fire": ["LMB", "b_rt"], "reload": ["R", "b_x"],
	"throw": ["G", "b_dright"], "drop": ["X", "b_dleft"], "ping": ["T", "b_dup"], "plan": ["TAB", "b_view"], "menu": ["ESC", "b_menu"], "move": ["WASD", "b_ls"], "aim": ["MOUSE", "b_rs"], "sprint": ["SHIFT", "b_ls"], "ok": ["E", "b_a"], "back": ["ESC", "b_b"], "again": ["R", "b_x"]}

var g
var on := false
var dev := 0
var ls := Vector2.ZERO
var rs := Vector2.ZERO
var aim := Vector2.RIGHT
var dist := 3.5
var aimed := 0.           # seconds since the right stick last pointed somewhere
var run := false
var trig := {"jLT": false, "jRT": false}
var locked := {}          # who the aim is leaning towards

func _init(game) -> void:
	g = game
	var have := Input.get_connected_joypads()
	if not have.is_empty():
		dev = have[0]
		on = not g.head
	Input.joy_connection_changed.connect(_changed)

func _changed(d: int, there: bool) -> void:
	if there:
		dev = d
		on = true
		g.toast("CONTROLLER READY.", "8fe0ff")
	elif d == dev:
		on = false
		g.toast("CONTROLLER GONE. BACK TO THE KEYBOARD.", "ffd88a")
		var left := Input.get_connected_joypads()
		if not left.is_empty():
			dev = left[0]
		if g.menu == "" and g.over == "" and g.scene == "job" and not g.net.is_coop():
			g.menu = "pause"

# Turns an event into the name of a press ("jA"), a release ("-jA") or nothing.
func event(e: InputEvent) -> String:
	if e is InputEventJoypadButton:
		dev = e.device
		on = true
		var k: String = BTN.get(e.button_index, "")
		return k if e.pressed or k == "" else "-" + k
	if e is InputEventJoypadMotion:
		if absf(e.axis_value) > .4:
			dev = e.device
			on = true
		var k: String = {JOY_AXIS_TRIGGER_LEFT: "jLT", JOY_AXIS_TRIGGER_RIGHT: "jRT"}.get(e.axis, "")
		if k != "":
			var down: bool = e.axis_value > (.3 if trig[k] else .45)
			if down != trig[k]:
				trig[k] = down
				return k if down else "-" + k
	return ""

static func dead(q: Vector2, z := .2) -> Vector2:
	var l := q.length()
	return Vector2.ZERO if l < z else q / l * minf(1., (l - z) / (.95 - z))

func held(b: int) -> bool:
	return Input.is_joy_button_pressed(dev, b)

func sample() -> void:
	ls = dead(Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)))
	rs = dead(Vector2(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y)), .25)
	var d := Vector2(float(held(JOY_BUTTON_DPAD_RIGHT)) - float(held(JOY_BUTTON_DPAD_LEFT)), float(held(JOY_BUTTON_DPAD_DOWN)) - float(held(JOY_BUTTON_DPAD_UP)))
	if g.uses.game != null and d != Vector2.ZERO:
		ls = d

func read(i: Dictionary, p: Dictionary, dt: float) -> void:
	i.pad = true
	i.mv = ls
	if g.pressed.has("jLS"):
		run = not run
	if ls.length() < .4:
		run = false
	i.sprint = run
	aimed += dt
	if not g.wheel:
		if rs.length() > .05:
			aim = Vector2.from_angle(lerp_angle(aim.angle(), rs.angle(), 1. - exp(-dt * 30.)))
			dist = lerpf(dist, lerpf(2.2, 8.5, rs.length()), 1. - exp(-dt * 14.))
			aimed = 0.
		elif ls.length() > .25 and aimed > .5:
			aim = Vector2.from_angle(lerp_angle(aim.angle(), ls.angle(), 1. - exp(-dt * 12.)))
			dist = lerpf(dist, 2.6, 1. - exp(-dt * 8.))
	i.ads = trig.jLT
	i.aim = lean(p, i.ads)
	g.mouse = i.aim
	i.dir = ls
	i.crouch_p = g.pressed.has("jB")
	i.dive = g.pressed.has("jRB")
	i.cancel = i.crouch_p or i.dive
	if not g.wheel:
		i.fire = trig.jRT
		i.fire_p = g.pressed.has("jRT")
	i.use = held(JOY_BUTTON_A)
	i.use_p = g.pressed.has("jA")
	i.alt = held(JOY_BUTTON_Y)
	i.alt_p = g.pressed.has("jY")
	i.hold = i.use or trig.jRT
	i.press = i.use_p or g.pressed.has("jRT")
	i.reload = g.pressed.has("jX")
	i.throw = g.pressed.has("jRIGHT")
	i.drop = g.pressed.has("jLEFT")
	i.mask = g.pressed.has("jDOWN")
	i.ping = g.pressed.has("jUP")

# A stick is coarser than a mouse. With a gun up, aim leans on to whoever is nearly in line already.
func lean(p: Dictionary, ads: bool) -> Vector2:
	var free: Vector2 = p.pos + aim * dist - Vector2(0, .35)
	locked = {}
	var d: Dictionary = g.D.WEAPONS[p.w]
	if p.dead or g.world == null or d.get("gadget", false) or aimed > 1.2:
		return free
	var reach: float = minf(15., d.get("range", 2.4))
	var best := .19 if ads else .13
	var out := free
	for n in g.npcs.list:
		if not g.npcs.upright(n) or n.get("vis", 1.) < .3:
			continue
		var to: Vector2 = n.pos - p.pos
		var off := absf(aim.angle_to(to))
		if to.length() < reach and off < best + .12 / maxf(.6, to.length()) and g.world.los(p.pos, n.pos):
			best = off
			out = n.pos - Vector2(0, .35)
			locked = n
	if locked.is_empty() and d.has("mag"):
		for i in g.npcs.cams:
			var o: Dictionary = g.world.objs[i]
			var c: Vector2 = o.pos + Vector2(o.w * .5, -(o.h + o.z) / 48.)
			var to: Vector2 = c + Vector2(0, .35) - p.pos
			if o.st != "x" and to.length() < reach and absf(aim.angle_to(to)) < .1:
				out = c
	return out

func rumble(weak: float, strong: float, secs: float) -> void:
	if on and g.save.get("rumble", 1.) > .05 and not g.head:
		Input.start_joy_vibration(dev, clampf(weak, 0., 1.) * g.save.rumble, clampf(strong, 0., 1.) * g.save.rumble, secs)

extends RefCounted
# Night Owl — Full 4-address neighbourhood block (60m x 38m, 24 px/m).
# West to East: Crew Safehouse Garage -> Apt 2B (Home Burglary) -> Quick-Fix Kiosk ->
# Nite Owl Convenience Store -> Parking Lot -> Crown Pawn & Jewels.
# Connected north by a continuous service alley and south by the main wet avenue.
const PX := 24.0

const WORLD := Rect2(-14., -6., 60., 38.)

# Enterable buildings
const GARAGE := Rect2(-13.0, 2.5, 6.0, 11.0)
const APT := Rect2(-6.5, 2.5, 6.0, 11.0)
const APT_BED := Rect2(-6.5, 2.5, 6.0, 5.0)
const KIOSK := Rect2(.25, 7.5, 2.75, 6.0)
const YARD := Rect2(.25, .1, 2.75, 6.9)
const SHOP := Rect2(3.5, 2.5, 15.0, 11.0)
const BACKROOM := Rect2(3.5, 2.5, 3.0, 3.25)
const LOT := Rect2(19.0, 1.75, 13.0, 12.0)
const PAWN := Rect2(32.5, 2.5, 12.0, 11.0)
const PAWN_OFFICE := Rect2(39.5, 2.5, 5.0, 3.5)

const AWNING := Rect2(4.5, 14., 8.25, 1.5)
const SHELTER := Rect2(24., 22.35, 3.5, .9)
const NEAR_LANE := 18.05   # westbound
const FAR_LANE := 20.7     # eastbound
const ZEBRA_X := -3.
const DOOR_IN := Vector2(13.9, 12.4)
const DOOR_OUT := Vector2(13.9, 15.)
const REGISTER := Vector2(15.25, 7.62)
const PAY_AT := Vector2(15.25, 8.75)
const CLERK_AT := Vector2(15.25, 6.85)
const PAWN_DOOR_IN := Vector2(34.75, 12.4)
const PAWN_DOOR_OUT := Vector2(34.75, 15.0)
const PAWN_CLERK_AT := Vector2(43.2, 9.8)
const PAWN_PAY_AT := Vector2(40.9, 9.8)
const PAWN_REGISTER := Vector2(42.2, 9.8)

const BAYS := [23.125, 26.125, 29.125]
const BAY_Y := 6.6
const GARAGE_VAN_POS := Vector2(-9.8, 9.0)
const BUS_STOP := Vector2(25.75, 23.)

# [post, lamp head]
const LAMPS := [
	[Vector2(2.1, 15.6), Vector2(2.1, 16.3)], [Vector2(16.85, 15.6), Vector2(16.85, 16.3)],
	[Vector2(-8., 15.6), Vector2(-8., 16.3)], [Vector2(38., 15.6), Vector2(38., 16.3)],
	[Vector2(-5., 22.4), Vector2(-5., 21.7)], [Vector2(9., 22.4), Vector2(9., 21.7)],
	[Vector2(21., 22.4), Vector2(21., 21.7)], [Vector2(35., 22.4), Vector2(35., 21.7)],
	[Vector2(30.6, 3.1), Vector2(30.05, 3.55)], [Vector2(24.6, 10.6), Vector2(24.6, 10.)],
]
const TREES := [Vector2(-10., 22.75), Vector2(3., 22.75), Vector2(15., 22.75), Vector2(31., 22.75), Vector2(41., 22.75), Vector2(7.2, 27.4), Vector2(10.6, 28.5)]

# Surrounding roofs (west & east street-front buildings are now enterable interiors!).
const ROOFS := [
	[-14., -6., -4., -1., "4a4560", "gravel"], [-4., -6., 3., -1., "3f3b54", "tar"], [3., -6., 12., -1., "585066", "metal"],
	[12., -6., 21., -1., "433f5a", "tar"], [21., -6., 33., -1., "4e4a60", "gravel"], [33., -6., 46., -1., "3d3a52", "tar"],
	[-14., 25., -2., 32., "433f5a", "gravel"], [-2., 25., 5.5, 32., "4d4458", "deck"], [5.5, 30., 12., 32., "3f3b54", "tar"],
	[12., 25., 24., 32., "4a4560", "tar"], [24., 25., 36., 32., "3d3a52", "gravel"], [36., 25., 46., 32., "524c66", "metal"],
]

const CABLES := [[Vector2(-.6, 14.), Vector2(-4.5, 25.)], [Vector2(20.5, 14.), Vector2(17.2, 25.)], [Vector2(32.4, 13.), Vector2(37.5, 25.)]]
const FIRE_ESCAPES := [Rect2(-9.5, -1., 3., 1.1), Rect2(13.5, -1., 3., 1.1), Rect2(35., -1., 3., 1.1)]
const BILLBOARD := Rect2(-11.5, -1.6, 8., .45)

const ALLEY_Y := .55
const BACK_DOOR := Rect2(3., 3.6, .5, .9)
const KIOSK_DOOR := Rect2(2., 7., .75, .5)
const APT_FRONT_DOOR := Rect2(-2.2, 13.5, .9, .5)
const APT_ALLEY_DOOR := Rect2(-4.2, 2.0, .9, .5)
const GARAGE_ALLEY_DOOR := Rect2(-10.4, 2.0, .9, .5)
const PAWN_ALLEY_DOOR := Rect2(35.5, 2.0, 1.0, .5)
const PAWN_OFFICE_DOOR := Rect2(39.25, 4.1, .5, 1.0)

const BREAKER := Rect2(2.8, 5.0, .2, .6)
const PAWN_BREAKER := Rect2(32.0, 5.0, .25, .6)
const DESK := Rect2(5.3, 3.9, 1.1, .6)
const SAFE := Rect2(3.7, 4.6, .8, .9)
const PAWN_SAFE := Rect2(43.2, 4.5, .9, .9)

const STAFF_ZONES := [
	Rect2(3.5, 2.5, 3., 3.25),
	Rect2(14.5, 3.3, 4., 4.2),
	Rect2(.25, 7.5, 2.75, 1.5),
	Rect2(39.5, 2.5, 5.0, 3.5),
	Rect2(41.8, 7.8, 2.7, 4.5),
	Rect2(-6.5, 2.5, 6.0, 11.0),  # Apt 2B is private residence!
]
const KIOSK_STAFF := Rect2(.25, 7.5, 2.75, 1.6)

static var fans: Array = []
static var vents: Array = []
static var skylights: Array = []
static var string_lights: Array = []
static var props: Array = []
static var puddles: Array = []

const OUTLINE := Color("120e18")
const PRODUCTS := ["e2504a", "f08a34", "f4cc4e", "8fd24e", "4aaee2", "9d6ad8", "e46cac", "efeadc", "4ec8a8"]

static func rr(x0: float, y0: float, x1: float, y1: float) -> Rect2:
	return Rect2(x0, y0, x1 - x0, y1 - y0)

static func R(c: CanvasItem, x0: float, y0: float, x1: float, y1: float, col) -> void:
	c.draw_rect(Rect2(Vector2(x0, y0) * PX, Vector2(x1 - x0, y1 - y0) * PX), col if col is Color else Color(col))

static func box(c: CanvasItem, x0: float, y0: float, x1: float, y1: float, col, edge = OUTLINE) -> void:
	R(c, x0, y0, x1, y1, edge)
	R(c, x0 + .05, y0 + .05, x1 - .05, y1 - .05, col)

static func dot(c: CanvasItem, p: Vector2, r: float, col) -> void:
	c.draw_circle((p * PX).round(), r * PX, col if col is Color else Color(col))

static func walls() -> Array:
	return [
		# --- Crew Safehouse Garage (-13..-7, 2..14) ---
		rr(-13.5, 2.0, -10.4, 2.5), rr(-9.5, 2.0, -6.5, 2.5),
		rr(-13.5, 2.0, -13.0, 14.0), rr(-7.0, 2.0, -6.5, 14.0),
		rr(-13.5, 13.5, -11.6, 14.0), rr(-8.2, 13.5, -6.5, 14.0),
		# --- Apt 2B Residential (-6.5..-0.5, 2..14) ---
		rr(-6.5, 2.0, -4.2, 2.5), rr(-3.3, 2.0, 0.0, 2.5),
		rr(-0.5, 2.0, 0.0, 14.0),
		rr(-6.5, 7.25, -4.5, 7.6), rr(-3.3, 7.25, -0.5, 7.6),
		rr(-6.5, 13.5, -5.8, 14.0), rr(-3.0, 13.5, -2.2, 14.0), rr(-1.3, 13.5, 0.0, 14.0),
		# --- Repair Kiosk & Yard (0..3, 0.1..14) ---
		rr(0, 7, 2, 7.5), rr(2.75, 7, 3, 7.5), rr(0, 7.5, .25, 14),
		rr(0, 13.5, .25, 14), rr(1.75, 13.5, 2, 14), rr(0, .1, .25, 7),
		# --- Nite Owl Convenience Store (3..19, 2..14) ---
		rr(3, 2, 19, 2.5), rr(3, 2, 3.5, 3.6), rr(3, 4.5, 3.5, 14), rr(18.5, 2, 19, 14),
		rr(3, 13.5, 4.75, 14), rr(12.5, 13.5, 13, 14), rr(14.75, 13.5, 19, 14),
		rr(6.5, 2.5, 6.75, 6), rr(3.5, 5.75, 4.5, 6), rr(5.25, 5.75, 6.75, 6),
		# --- Crown Pawn & Jewels (32..45, 2..14) ---
		rr(32.0, 2.0, 35.5, 2.5), rr(36.5, 2.0, 45.0, 2.5),
		rr(32.0, 2.0, 32.5, 14.0), rr(44.5, 2.0, 45.0, 14.0),
		rr(32.0, 13.5, 33.8, 14.0), rr(35.6, 13.5, 36.2, 14.0), rr(43.8, 13.5, 45.0, 14.0),
		rr(39.25, 2.5, 39.75, 4.1), rr(39.25, 5.1, 39.75, 6.2), rr(39.25, 5.85, 44.5, 6.2),
	]

static func solids() -> Array:
	var s := walls()
	# Nite Owl fixtures
	s += [rr(7.25, 6, 8.25, 9.5), rr(10.25, 6, 11.25, 9.5), rr(3.5, 6.5, 4, 10.5), rr(14.25, 2.5, 15.5, 3), rr(16.75, 2.5, 18.5, 3)]
	s += [rr(7.5, 2.5, 14, 3.25), rr(14, 7.5, 17.5, 8), rr(14, 8, 14.5, 10.5)]
	s += [rr(3.75, 2.75, 5, 3.5), rr(5.2, 2.7, 6.3, 3.6), rr(5.3, 3.9, 6.4, 4.5), rr(2.8, 5.0, 3.0, 5.6)]
	# Kiosk & Yard fixtures
	s += [rr(.25, 9, 2, 9.5), rr(.25, 7.5, 1.75, 8), rr(2.2, 10.3, 2.95, 12.4), rr(.4, 11.6, 1.3, 12.5)]
	s += [rr(8, -.95, 9.75, -.2), rr(20, 2.5, 21.75, 3.5), rr(.5, 3.5, 1.5, 4.5), rr(2.2, 1.8, 2.9, 2.6)]
	# Safehouse Garage fixtures (locker, workbench, wardrobe)
	s += [rr(-12.9, 3.4, -12.0, 5.0), rr(-12.9, 6.0, -12.0, 7.6), rr(-8.9, 3.2, -7.2, 4.5)]
	# Apt 2B fixtures (bed, dresser, sofa, TV stand, kitchen counter)
	s += [rr(-6.2, 2.9, -4.6, 5.0), rr(-2.2, 2.8, -.8, 3.7), rr(-5.8, 9.2, -3.8, 10.2), rr(-5.4, 12.1, -3.6, 12.9), rr(-1.8, 8.2, -.7, 10.8)]
	# Crown Pawn & Jewels fixtures (counter, office desk, display case plinths)
	s += [rr(41.5, 8.0, 42.2, 12.0), rr(41.5, 8.0, 44.5, 8.6), rr(41.8, 2.8, 43.8, 3.6), rr(39.9, 2.8, 41.2, 3.6)]
	s += [rr(35.3, 8.0, 37.1, 8.8), rr(38.3, 8.0, 40.1, 8.8), rr(35.3, 10.5, 37.1, 11.3), rr(38.3, 10.5, 40.1, 11.3)]
	# Street furniture
	for x in [21.5, 24.5, 27.5, 30.5]:
		s.append(rr(x, 13.75, x + .25, 14))
	for l in LAMPS:
		s.append(Rect2(l[0] - Vector2(.12, .12), Vector2(.24, .24)))
	for t in TREES:
		s.append(Rect2(t - Vector2(.15, .15), Vector2(.3, .3)))
	s += [rr(24, 22.35, 24.15, 23.25), rr(27.35, 22.35, 27.5, 23.25)]
	for r in ROOFS:
		s.append(rr(r[0], r[1], r[2], r[3]))
	return s

static func bounds() -> Array:
	return [rr(-15, -7, -14, 33), rr(46, -7, 47, 33), rr(-15, 32, 47, 33)]

static func indoors(p: Vector2) -> bool:
	return SHOP.grow(.25).has_point(p) or KIOSK.grow(.25).has_point(p) or PAWN.grow(.25).has_point(p) or APT.grow(.25).has_point(p) or GARAGE.grow(.25).has_point(p)

static func make_puddles() -> void:
	if not puddles.is_empty():
		return
	var r := RandomNumberGenerator.new()
	r.seed = 41
	var zones := [Rect2(-14, 17.1, 60, 4.6), Rect2(19.4, 9.4, 12.4, 4.2), Rect2(19.4, 2.0, 2.0, 7.0), Rect2(-14, -.9, 60, 2.4), Rect2(-14, 14.2, 60, 2.2), Rect2(-14, 22.2, 60, 2.7), Rect2(.5, .4, 2.3, 2.5)]
	var counts := [30, 6, 2, 14, 9, 8, 2]
	for z in zones.size():
		var zr: Rect2 = zones[z]
		for i in counts[z]:
			var w := snappedf(r.randf_range(.6, 2.6), .0625)
			var h := snappedf(r.randf_range(.3, .8), .0625)
			var p := Vector2(snappedf(r.randf_range(zr.position.x, zr.end.x - w), .0625), snappedf(r.randf_range(zr.position.y, zr.end.y - h), .0625))
			puddles.append([Rect2(p, Vector2(w, h))])

static func make_props() -> void:
	if not props.is_empty():
		return
	var r := RandomNumberGenerator.new()
	r.seed = 99
	props.append(["tower", Rect2(26., -4.8, 3.2, 3.2)])
	props.append(["ac", Rect2(14.5, -4.5, 1.6, 1.3)])
	props.append(["ac", Rect2(37.0, -4.5, 1.6, 1.3)])
	props.append(["ac", Rect2(-9.5, -4.2, 1.6, 1.3)])
	for i in 9:
		string_lights.append(Vector2(-1.4 + i * .8, 27.2 + sin(i * .8) * .3))
	for i in 8:
		string_lights.append(Vector2(5.8 + i * .8, 26.2 + absf(i - 3.5) * .15))
	for q in props:
		var rc: Rect2 = q[1]
		if q[0] == "ac":
			fans.append([rc.get_center() + Vector2(rc.size.x * .18, 0), minf(rc.size.x, rc.size.y) * .32])
	for vx in [-8.0, 8.0, 20.0, 38.0]:
		vents.append(Vector2(vx, -2.5))
	for sx in [-12.0, -9.8, 16.0, 24.0]:
		skylights.append([Rect2(sx, 26.5, 1.4, .9), 1 if int(sx) % 2 == 0 else 2])

extends RefCounted
# A 3×5 pixel font drawn from an atlas built at start-up, so HUD and phone text stays crisp at 480×270.
# Text is upper case only. Each glyph is 3 pixels wide plus 1 pixel of spacing.
const GLYPHS := {
	"A": ".#.#.#####.##.#",
	"B": "##.#.###.#.###.",
	"C": ".###..#..#...##",
	"D": "##.#.##.##.###.",
	"E": "####..##.#..###",
	"F": "####..##.#..#..",
	"G": ".###..#.##.#.##",
	"H": "#.##.#####.##.#",
	"I": "###.#..#..#.###",
	"J": "..#..#..##.#.#.",
	"K": "#.##.###.#.##.#",
	"L": "#..#..#..#..###",
	"M": "#.########.##.#",
	"N": "##.#.##.##.##.#",
	"O": ".#.#.##.##.#.#.",
	"P": "##.#.###.#..#..",
	"Q": ".#.#.##.###..##",
	"R": "##.#.###.#.##.#",
	"S": ".###...#...###.",
	"T": "###.#..#..#..#.",
	"U": "#.##.##.##.####",
	"V": "#.##.##.##.#.#.",
	"W": "#.##.########.#",
	"X": "#.##.#.#.#.##.#",
	"Y": "#.##.#.#..#..#.",
	"Z": "###..#.#.#..###",
	"0": "####.##.##.####",
	"1": ".#.##..#..#.###",
	"2": "##...#.#.#..###",
	"3": "##...#.#...###.",
	"4": "#.##.####..#..#",
	"5": "####..##...###.",
	"6": ".###..####.####",
	"7": "###..#.#..#..#.",
	"8": "####.#####.####",
	"9": "####.####..###.",
	".": ".............#.",
	",": "..........#.#..",
	"!": ".#..#..#.....#.",
	"?": "##...#.#.....#.",
	":": "....#.....#....",
	"'": ".#..#..........",
	"-": "......###......",
	"+": "....#.###.#....",
	"/": "..#..#.#.#..#..",
	"$": ".####..#..####.",
	"%": "#.#..#.#.#..#.#",
	"(": ".#.#..#..#...#.",
	")": ".#...#..#..#.#.",
	"[": "##.#..#..#..##.",
	"]": ".##..#..#..#.##",
	"#": "#.#####.#####.#",
	"*": "...#.#.#.#.#...",
	"<": "..#.#.#...#...#",
	">": "#...#...#.#.#..",
	"=": "...###...###...",
	"&": ".#.#.#.#.#.#.##",
	"_": "............###",
	"\"": "#.##.#.........",
	" ": "...............",
}
const W := 4
const H := 6
static var atlas: ImageTexture
static var index := {}

static func build() -> void:
	if atlas != null:
		return
	var keys := GLYPHS.keys()
	var img := Image.create(keys.size() * W, H, false, Image.FORMAT_RGBA8)
	for k in keys.size():
		var g: String = GLYPHS[keys[k]]
		# Glyph strings are 15 cells, row by row; a few short ones are padded.
		g = g.rpad(15, ".")
		for y in 5:
			for x in 3:
				if g[y * 3 + x] == "#":
					img.set_pixel(k * W + x, y, Color.WHITE)
		index[keys[k]] = k
	atlas = ImageTexture.create_from_image(img)

static func width(text: String, scale := 1) -> int:
	return text.length() * W * scale - scale

static func draw(c: CanvasItem, pos: Vector2, text: String, col := Color.WHITE, scale := 1, shadow := true) -> void:
	build()
	text = text.to_upper()
	var p := pos.round()
	if shadow:
		_line(c, p + Vector2(scale, scale), text, Color(0, 0, 0, col.a * .85), scale)
	_line(c, p, text, col, scale)

static func _line(c: CanvasItem, p: Vector2, text: String, col: Color, scale: int) -> void:
	for i in text.length():
		var k: int = index.get(text[i], index["?"]) if text[i] != " " else -1
		if k >= 0:
			c.draw_texture_rect_region(atlas, Rect2(p + Vector2(i * W * scale, 0), Vector2(3, 5) * scale), Rect2(k * W, 0, 3, 5), col)

static func centred(c: CanvasItem, centre: Vector2, text: String, col := Color.WHITE, scale := 1, shadow := true) -> void:
	draw(c, centre - Vector2(width(text, scale) / 2., 2.5 * scale), text, col, scale, shadow)

# Word-wraps text to a pixel width; returns the lines.
static func wrap(text: String, max_w: int) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in text.split(" "):
		var t := word if line == "" else line + " " + word
		if width(t) > max_w and line != "":
			out.append(line)
			line = word
		else:
			line = t
	if line != "":
		out.append(line)
	return out

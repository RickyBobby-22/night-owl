extends RefCounted
# Five pixels tall, upper case only, and as wide as each letter needs: M and W get room to be themselves.
# The atlas is built at start-up, so HUD text stays crisp at any whole-number scale.
const GLYPHS := {
	"A": ".##. #..# #### #..# #..#",
	"B": "###. #..# ###. #..# ###.",
	"C": ".### #... #... #... .###",
	"D": "###. #..# #..# #..# ###.",
	"E": "### #.. ##. #.. ###",
	"F": "### #.. ##. #.. #..",
	"G": ".### #... #.## #..# .###",
	"H": "#..# #..# #### #..# #..#",
	"I": "### .#. .#. .#. ###",
	"J": "..## ...# ...# #..# .##.",
	"K": "#..# #.#. ##.. #.#. #..#",
	"L": "#.. #.. #.. #.. ###",
	"M": "#...# ##.## #.#.# #...# #...#",
	"N": "#..# ##.# #.## #..# #..#",
	"O": ".##. #..# #..# #..# .##.",
	"P": "###. #..# ###. #... #...",
	"Q": ".##. #..# #..# #.#. .#.#",
	"R": "###. #..# ###. #.#. #..#",
	"S": ".### #... .##. ...# ###.",
	"T": "### .#. .#. .#. .#.",
	"U": "#..# #..# #..# #..# .##.",
	"V": "#...# #...# .#.#. .#.#. ..#..",
	"W": "#...# #...# #.#.# ##.## #...#",
	"X": "#..# #..# .##. #..# #..#",
	"Y": "#.# #.# .#. .#. .#.",
	"Z": "#### ..#. .#.. #... ####",
	"0": "#### #..# #..# #..# ####",
	"1": ".#. ##. .#. .#. ###",
	"2": "###. ...# .##. #... ####",
	"3": "###. ...# .##. ...# ###.",
	"4": "#..# #..# #### ...# ...#",
	"5": "#### #... ###. ...# ###.",
	"6": ".### #... ###. #..# .##.",
	"7": "#### ...# ..#. .#.. .#..",
	"8": ".##. #..# .##. #..# .##.",
	"9": ".##. #..# .### ...# ###.",
	".": ". . . . #",
	",": ".. .. .. .# #.",
	"!": "# # # . #",
	"?": "##. ..# .#. ... .#.",
	":": ". # . # .",
	"'": "# # . . .",
	"-": "... ... ### ... ...",
	"+": "... .#. ### .#. ...",
	"/": "..# ..# .#. #.. #..",
	"$": "..#.. .#### #.... .###. ....# ####. ..#..",
	"%": "#..# ..#. .#.. #..# ....",
	"(": ".# #. #. #. .#",
	")": "#. .# .# .# #.",
	"[": "## #. #. #. ##",
	"]": "## .# .# .# ##",
	"#": ".#.#. ##### .#.#. ##### .#.#.",
	"*": "... #.# .#. #.# ...",
	"<": "..# .#. #.. .#. ..#",
	">": "#.. .#. ..# .#. #..",
	"=": "... ### ... ### ...",
	"&": ".##. #... .#.# #.#. .#.#",
	"_": "... ... ... ... ###",
	'"': "#.# #.# ... ... ...",
}
const CELL := 6
const SPACE := 3
static var atlas: ImageTexture
static var index := {}       # glyph -> [cell, width]

static func build() -> void:
	if atlas != null:
		return
	var keys := GLYPHS.keys()
	var img := Image.create(keys.size() * CELL, 7, false, Image.FORMAT_RGBA8)
	for k in keys.size():
		var rows: PackedStringArray = GLYPHS[keys[k]].split(" ")
		# a seven-row glyph sticks out a pixel above and below the line
		var top := 1 if rows.size() == 5 else 0
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] == "#":
					img.set_pixel(k * CELL + x, y + top, Color.WHITE)
		index[keys[k]] = [k, rows[0].length()]
	atlas = ImageTexture.create_from_image(img)

static func adv(ch: String) -> int:
	return SPACE if ch == " " else index.get(ch, index["?"])[1] + 1

static func width(text: String, scale := 1) -> int:
	build()
	var n := -1
	for ch in text.to_upper():
		n += adv(ch)
	return maxi(0, n) * scale

static func draw(c: CanvasItem, pos: Vector2, text: String, col := Color.WHITE, scale := 1, shadow := true) -> void:
	build()
	text = text.to_upper()
	var p := pos.round()
	if shadow:
		_line(c, p + Vector2(scale, scale), text, Color(0, 0, 0, col.a * .85), scale)
	_line(c, p, text, col, scale)

static func _line(c: CanvasItem, p: Vector2, text: String, col: Color, scale: int) -> void:
	for ch in text:
		if ch != " ":
			var g: Array = index.get(ch, index["?"])
			c.draw_texture_rect_region(atlas, Rect2(p - Vector2(0, scale), Vector2(g[1], 7) * scale), Rect2(g[0] * CELL, 0, g[1], 7), col)
		p.x += adv(ch) * scale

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

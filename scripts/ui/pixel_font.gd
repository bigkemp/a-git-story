class_name PixelFont
extends Object

## A 5x8 bitmap font drawn as whole pixels, in the same spirit as Pixelbound's PixelFont, but with
## real lowercase letters (git commands are lowercase) and the shell symbols a terminal needs.
## Capitals sit on rows 0-6; lowercase descenders use row 7. Each string is baked once into a white
## mask texture per scale and tinted when drawn.

const GLYPH_W := 5
const GLYPH_H := 8
const GAP := 1
const ADVANCE := GLYPH_W + GAP
const MASK_LIMIT := 1024
const INK := Color("0c0a09")

static var _masks := {}

const GLYPHS := {
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
	"C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
	"D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
	"G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".####"],
	"H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"I": [".###.", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
	"J": ["..###", "...#.", "...#.", "...#.", "#..#.", "#..#.", ".##.."],
	"K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
	"L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
	"M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
	"N": ["#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#"],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
	"Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
	"S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
	"T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
	"W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "#.#.#", ".#.#."],
	"X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
	"Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
	"Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
	"a": [".....", ".....", ".###.", "....#", ".####", "#...#", ".####"],
	"b": ["#....", "#....", "####.", "#...#", "#...#", "#...#", "####."],
	"c": [".....", ".....", ".####", "#....", "#....", "#....", ".####"],
	"d": ["....#", "....#", ".####", "#...#", "#...#", "#...#", ".####"],
	"e": [".....", ".....", ".###.", "#...#", "#####", "#....", ".###."],
	"f": ["..##.", ".#...", ".#...", "####.", ".#...", ".#...", ".#..."],
	"g": [".....", ".....", ".####", "#...#", "#...#", ".####", "....#", ".###."],
	"h": ["#....", "#....", "####.", "#...#", "#...#", "#...#", "#...#"],
	"i": ["..#..", ".....", ".##..", "..#..", "..#..", "..#..", ".###."],
	"j": ["...#.", ".....", "..##.", "...#.", "...#.", "...#.", "#..#.", ".##.."],
	"k": ["#....", "#....", "#..#.", "#.#..", "##...", "#.#..", "#..#."],
	"l": [".##..", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
	"m": [".....", ".....", "##.#.", "#.#.#", "#.#.#", "#.#.#", "#...#"],
	"n": [".....", ".....", "####.", "#...#", "#...#", "#...#", "#...#"],
	"o": [".....", ".....", ".###.", "#...#", "#...#", "#...#", ".###."],
	"p": [".....", ".....", "####.", "#...#", "#...#", "####.", "#....", "#...."],
	"q": [".....", ".....", ".####", "#...#", "#...#", ".####", "....#", "....#"],
	"r": [".....", ".....", "#.##.", "##..#", "#....", "#....", "#...."],
	"s": [".....", ".....", ".####", "#....", ".###.", "....#", "####."],
	"t": [".#...", ".#...", "####.", ".#...", ".#...", ".#..#", "..##."],
	"u": [".....", ".....", "#...#", "#...#", "#...#", "#..##", ".##.#"],
	"v": [".....", ".....", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
	"w": [".....", ".....", "#...#", "#...#", "#.#.#", "#.#.#", ".#.#."],
	"x": [".....", ".....", "#...#", ".#.#.", "..#..", ".#.#.", "#...#"],
	"y": [".....", ".....", "#...#", "#...#", "#...#", ".####", "....#", ".###."],
	"z": [".....", ".....", "#####", "...#.", "..#..", ".#...", "#####"],
	"0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
	"1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
	"2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
	"3": ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
	"4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
	"5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
	"6": [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."],
	"7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
	"8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
	"9": [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."],
	".": [".....", ".....", ".....", ".....", ".....", ".##..", ".##.."],
	",": [".....", ".....", ".....", ".....", ".##..", "..#..", ".#..."],
	":": [".....", ".##..", ".##..", ".....", ".##..", ".##..", "....."],
	";": [".....", ".##..", ".##..", ".....", ".##..", "..#..", ".#..."],
	"!": ["..#..", "..#..", "..#..", "..#..", "..#..", ".....", "..#.."],
	"?": [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."],
	"-": [".....", ".....", ".....", ".###.", ".....", ".....", "....."],
	"+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
	"=": [".....", ".....", "#####", ".....", "#####", ".....", "....."],
	"*": [".....", "#.#.#", ".###.", "#####", ".###.", "#.#.#", "....."],
	"/": ["....#", "...#.", "...#.", "..#..", ".#...", ".#...", "#...."],
	"\\": ["#....", ".#...", ".#...", "..#..", "...#.", "...#.", "....#"],
	"'": ["..#..", "..#..", ".#...", ".....", ".....", ".....", "....."],
	"`": [".#...", "..#..", ".....", ".....", ".....", ".....", "....."],
	"\"": [".#.#.", ".#.#.", ".#.#.", ".....", ".....", ".....", "....."],
	"%": ["##..#", "##..#", "...#.", "..#..", ".#...", "#..##", "#..##"],
	"(": ["...#.", "..#..", ".#...", ".#...", ".#...", "..#..", "...#."],
	")": [".#...", "..#..", "...#.", "...#.", "...#.", "..#..", ".#..."],
	"[": [".###.", ".#...", ".#...", ".#...", ".#...", ".#...", ".###."],
	"]": [".###.", "...#.", "...#.", "...#.", "...#.", "...#.", ".###."],
	"{": ["...##", "..#..", "..#..", ".#...", "..#..", "..#..", "...##"],
	"}": ["##...", "..#..", "..#..", "...#.", "..#..", "..#..", "##..."],
	"<": ["...#.", "..#..", ".#...", "#....", ".#...", "..#..", "...#."],
	">": [".#...", "..#..", "...#.", "....#", "...#.", "..#..", ".#..."],
	"#": [".#.#.", "#####", ".#.#.", ".#.#.", ".#.#.", "#####", ".#.#."],
	"~": [".....", ".....", ".#...", "#.#.#", "...#.", ".....", "....."],
	"$": ["..#..", ".####", "#.#..", ".###.", "..#.#", "####.", "..#.."],
	"@": [".###.", "#...#", "#.###", "#.#.#", "#.###", "#....", ".###."],
	"&": [".##..", "#..#.", "#.#..", ".#...", "#.#.#", "#..#.", ".##.#"],
	"|": ["..#..", "..#..", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"_": [".....", ".....", ".....", ".....", ".....", ".....", ".....", "#####"],
	"^": ["..#..", ".#.#.", "#...#", ".....", ".....", ".....", "....."],
}


static func width(text: String, scale: int = 1) -> int:
	if text.is_empty():
		return 0
	return (text.length() * ADVANCE - GAP) * scale


static func height(scale: int = 1) -> int:
	return GLYPH_H * scale


## Draws `text` with its top-left at `at`. `shadow` adds a one-scale drop shadow below right.
static func draw(item: CanvasItem, at: Vector2, text: String, color: Color, scale: int = 1, shadow: Color = Color(0, 0, 0, 0)) -> void:
	if text.is_empty():
		return
	at = at.round()
	if shadow.a > 0.0:
		item.draw_texture(_mask(text, scale), at + Vector2(scale, scale), shadow)
	item.draw_texture(_mask(text, scale), at, color)


static func draw_centered(item: CanvasItem, center_x: float, top: float, text: String, color: Color, scale: int = 1, shadow: Color = Color(0, 0, 0, 0)) -> void:
	draw(item, Vector2(round(center_x - width(text, scale) * 0.5), top), text, color, scale, shadow)


static func draw_right(item: CanvasItem, right_x: float, top: float, text: String, color: Color, scale: int = 1, shadow: Color = Color(0, 0, 0, 0)) -> void:
	draw(item, Vector2(right_x - width(text, scale), top), text, color, scale, shadow)


## Inked outline all round, then the text: for titles and labels over busy art.
static func draw_outlined(item: CanvasItem, at: Vector2, text: String, color: Color, scale: int = 1, outline: Color = INK) -> void:
	at = at.round()
	var tex := _mask(text, scale)
	for offset in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
		item.draw_texture(tex, at + offset * float(maxi(1, scale / 2)), outline)
	item.draw_texture(tex, at, color)


## Two-tone title text: `top` on the upper rows, `bottom` below, with an inked outline.
static func draw_title(item: CanvasItem, center_x: float, top_y: float, text: String, top: Color, bottom: Color, scale: int) -> void:
	var at := Vector2(round(center_x - width(text, scale) * 0.5), round(top_y))
	var tex := _mask(text, scale)
	var step := float(maxi(1, scale / 2))
	for offset in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1) * 2.0, Vector2(0, 2)]:
		item.draw_texture(tex, at + offset * step, INK)
	item.draw_texture(tex, at, bottom)
	var split := 3 * scale
	item.draw_texture_rect_region(tex, Rect2(at, Vector2(tex.get_width(), split)), Rect2(0, 0, tex.get_width(), split), top)


## Proportional text: each glyph trimmed to its own inked columns (a space is 3 wide), one pixel
## between letters. Narrow letters (i l t . ,) stop leaving holes, so long lines read as words.
## Used where reading matters most on a phone: the narrator and the repo chip.
static var _glyph_cols := {}


static func _cols(character: String) -> Vector2i:
	if _glyph_cols.has(character):
		return _glyph_cols[character]
	var glyph: Array = GLYPHS.get(character, GLYPHS.get(character.to_upper(), []))
	var lo := GLYPH_W
	var hi := -1
	for line in glyph:
		for column in GLYPH_W:
			if (line as String).unicode_at(column) == 35:
				lo = mini(lo, column)
				hi = maxi(hi, column)
	var out := Vector2i(lo, hi - lo + 1) if hi >= 0 else Vector2i(0, 2)
	_glyph_cols[character] = out
	return out


static func width_p(text: String, scale: int = 1) -> int:
	if text.is_empty():
		return 0
	var w := 0
	for character in text:
		w += _cols(character).y + GAP
	return (w - GAP) * scale


static func draw_p(item: CanvasItem, at: Vector2, text: String, color: Color, scale: int = 1) -> void:
	if text.is_empty():
		return
	item.draw_texture(_mask_p(text, scale), at.round(), color)


## Proportional text with the same inked outline as draw_outlined.
static func draw_p_outlined(item: CanvasItem, at: Vector2, text: String, color: Color, outline: Color = INK) -> void:
	if text.is_empty():
		return
	at = at.round()
	var tex := _mask_p(text, 1)
	for offset in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
		item.draw_texture(tex, at + offset, outline)
	item.draw_texture(tex, at, color)


static func _mask_p(text: String, scale: int) -> ImageTexture:
	var key := "p|%s|%d" % [text, scale]
	var texture: ImageTexture = _masks.get(key)
	if texture == null:
		texture = _old_masks.get(key)
		if texture != null:
			_masks[key] = texture
	if texture != null:
		return texture
	var image := Image.create(maxi(width_p(text, scale), 1), GLYPH_H * scale, false, Image.FORMAT_RGBA8)
	var x := 0
	for character in text:
		var cols := _cols(character)
		var glyph: Array = GLYPHS.get(character, GLYPHS.get(character.to_upper(), []))
		for row in glyph.size():
			var line: String = glyph[row]
			for column in cols.y:
				if line.unicode_at(cols.x + column) == 35:
					image.fill_rect(Rect2i(x + column * scale, row * scale, scale, scale), Color.WHITE)
		x += (cols.y + GAP) * scale
	texture = ImageTexture.create_from_image(image)
	_masks[key] = texture
	return texture


static var _old_masks := {}


static func _redraw_all(node: Node) -> void:
	if node is CanvasItem:
		(node as CanvasItem).queue_redraw()
	for c in node.get_children():
		_redraw_all(c)


static func _mask(text: String, scale: int) -> ImageTexture:
	var key := "%s|%d" % [text, scale]
	var texture: ImageTexture = _masks.get(key)
	if texture != null:
		return texture
	texture = _old_masks.get(key)
	if texture != null:
		_masks[key] = texture
		return texture
	var image := Image.create(maxi(width(text, scale), 1), GLYPH_H * scale, false, Image.FORMAT_RGBA8)
	var x := 0
	for character in text:
		var glyph: Array = GLYPHS.get(character, GLYPHS.get(character.to_upper(), []))
		for row in glyph.size():
			var line: String = glyph[row]
			for column in GLYPH_W:
				if line.unicode_at(column) == 35: # '#'
					image.fill_rect(Rect2i(x + column * scale, row * scale, scale, scale), Color.WHITE)
		x += ADVANCE * scale
	texture = ImageTexture.create_from_image(image)
	if _masks.size() >= MASK_LIMIT:
		# Dropping a texture that a still-standing button drew with leaves a white box where its
		# label was (seen on SHARE). Keep the old set alive one more round and redraw everything.
		_old_masks = _masks
		_masks = {}
		var tree := Engine.get_main_loop() as SceneTree
		if tree and tree.root:
			_redraw_all.call_deferred(tree.root)
	_masks[key] = texture
	return texture

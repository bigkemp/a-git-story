class_name Sprites
extends Object

## Pixel sprites written as character grids and baked once into textures. Each letter is a
## palette slot; "." is clear. Sprites face right; facing left mirrors them.

static var _cache := {}

## A young wizard: pointed hat with a gold star, hooded face with glowing eyes, a blue robe.
const HERO_COLORS := {
	"#": "0c0a09", "O": "c4522a", "o": "8a3a22", "K": "1c1613", "W": "f0f0a0",
	"B": "3d6bcd", "b": "2a3a6a", "S": "3a312c", "Y": "f0c14a", "P": "6a4fc4",
	"y": "c8902a", "F": "e8b48a", "f": "c98e6a",
}

const HERO_HEAD := [
	".......##...",
	"......#P#...",
	".....#PPP#..",
	"....#PPYP#..",
	"...#PPPPPP#.",
	"..#yyyyyyy#.",
	"#PPPPPPPPPP#",
	".##########.",
	"..#FKFFKF#..",
	"..#fFFFFf#..",
]

## Hoodie rows, with or without arms out.
const HERO_BODY := {
	"rest": [".#BBBBBBBB#.", ".#bBBYBBBb#.", "..#bbbbbb#.."],
	"swing_f": [".#BBBBBBBB#.", ".#bBBYBBBbO#", "..#bbbbbb##."],
	"swing_b": [".#BBBBBBBB#.", "#ObBBYBBBb#.", "##.bbbbbb#.."],
	"up": ["O#BBBBBBBB#O", "##bBBYBBBb##", "..#bbbbbb#.."],
}

const HERO_LEGS := {
	"stand": ["..#S#..#S#..", "..##....##.."],
	"stride": [".#S#....#S#.", ".##......##."],
	"pass": ["...#S##S#...", "...##..##..."],
	"tuck": [".#S##..#S#..", "............"],
	"dangle": ["..#S#..#S#..", "..#S#...#S#."],
}

## pose -> [body, legs, bob]. bob 1 lifts the top a pixel, -1 sinks it (breathing out).
const HERO_POSES := {
	"idle": ["rest", "stand", 0],
	"idle_b": ["rest", "stand", -1],
	"run_1": ["swing_f", "stride", 0],
	"run_2": ["rest", "pass", 1],
	"run_3": ["swing_b", "stride", 0],
	"run_4": ["rest", "pass", 1],
	"jump": ["swing_b", "tuck", 0],
	"fall": ["up", "dangle", 0],
	"cheer": ["up", "stand", 1],
}

const DOC := [
	"o######o",
	"#wWWWWw#",
	".#PPPPh.",
	".#PgGPh.",
	".#PPPPh.",
	".#PbBBh.",
	".#PPPPh.",
	".#PrRPh.",
	"#wWWWWw#",
	"o######o",
]
## A little scroll of code: wooden rods top and bottom, warm parchment with a shaded right edge,
## coloured code lines, and a dark-brown outline instead of pure black.
const DOC_COLORS := {"#": "2a1a10", "o": "6e4a2a", "W": "b07a48", "w": "7a5030", "P": "f0e0b8", "h": "c8b088",
	"g": "2a8a5a", "G": "4ade80", "b": "2a6a9a", "B": "38bdf8", "r": "9a5a1a", "R": "ffb84d"}

const STAR := [
	"...#...",
	"..#Y#..",
	"###Y###",
	"#YYYYY#",
	".#YYY#.",
	".#Y#Y#.",
	".##.##.",
]
const STAR_COLORS := {"#": "0c0a09", "Y": "f0c14a"}

const LOCK := [
	"..###..",
	".#...#.",
	".#...#.",
	"#######",
	"#GGGGG#",
	"#GG#GG#",
	"#GGGGG#",
	"#######",
]
const LOCK_COLORS := {"#": "0c0a09", ".": "", "G": "8a8a96"}


## The hero is 12x16: a spare row on top lets the body bob without changing the sprite's size.
## Your companions: the hero's shape in their own colours.
const FRIEND_COLORS := {
	"MIRA": {"O": "3ecf8e", "o": "2c7a5a", "B": "5a8f6e", "b": "2c4a3e", "Y": "e7d7b1", "P": "2c7a5a", "W": "a8f0d0"},
	"SAM": {"O": "8d6b4a", "o": "6e5a3a", "B": "c4522a", "b": "8a3a22", "Y": "f2f2f2", "P": "8a8a96", "W": "ffd080"},
}


static func friend(name: String, pose: String) -> Texture2D:
	return char_tex(name, pose)


static func hero(pose: String, blink: bool = false, who: String = "") -> Texture2D:
	return char_tex(who, pose, blink)


## The first, 12x16 hand-drawn hero (kept for reference; the game now uses the Pocket cast).
static func hero_classic(pose: String, blink: bool = false, who: String = "") -> Texture2D:
	var key := "hero_%s_%s_%s" % [pose, blink, who]
	if _cache.has(key):
		return _cache[key]
	var spec: Array = HERO_POSES.get(pose, HERO_POSES["idle"])
	var top: Array = HERO_HEAD.duplicate()
	if blink:
		top[8] = "..#FFFFFF#.."
	if spec[0] == "up":
		top[8] = "O.#FKFFKF#.O"
		top[9] = "#O#fFFFFf#O#"
	top.append_array(HERO_BODY[spec[0]])
	var legs: Array = HERO_LEGS[spec[1]].duplicate()
	var rows: Array = []
	match int(spec[2]):
		1:
			rows = top
			legs.push_front(legs[0])
		-1:
			rows = ["............", "............"]
			top.remove_at(top.size() - 1)
			rows.append_array(top)
		_:
			rows = ["............"]
			rows.append_array(top)
	rows.append_array(legs)
	var colors: Dictionary = HERO_COLORS.duplicate()
	colors.merge(FRIEND_COLORS.get(who, {}), true)
	var tex := bake(rows, colors)
	_cache[key] = tex
	return tex


static func doc() -> Texture2D:
	return _cached("doc", DOC, DOC_COLORS)


static func star() -> Texture2D:
	return _cached("star", STAR, STAR_COLORS)


## A big polished star for the results tome, baked at an exact pixel size: a rounded five-point
## shape with an ink outline, warm gold faces lit from the top left, a darker lower rim and a glint.
## Unearned stars are an empty socket.
static func big_star(px: int, earned: bool) -> Texture2D:
	var key := "bigstar%d%s" % [px, "e" if earned else "o"]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	var c := Vector2(px * 0.5, px * 0.53)
	var ro := px * 0.5 - 1.0
	var ri := ro * 0.48
	var pts := PackedVector2Array()
	for i in 10:
		var ang := -PI * 0.5 + i * PI / 5.0
		var r := ro if i % 2 == 0 else ri
		pts.append(c + Vector2(cos(ang), sin(ang)) * r)
	var inside := func(x: int, y: int) -> bool:
		return Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pts)
	var fill := {}
	for y in px:
		for x in px:
			if inside.call(x, y):
				fill[Vector2i(x, y)] = true
	for y in px:
		for x in px:
			var p := Vector2i(x, y)
			if fill.has(p):
				# Shade by direction from the centre: light upper-left, deep lower-right, plus a rim.
				var d := (Vector2(x + 0.5, y + 0.5) - c) / ro
				var edge := not (fill.has(p + Vector2i(1, 0)) and fill.has(p + Vector2i(-1, 0)) and fill.has(p + Vector2i(0, 1)) and fill.has(p + Vector2i(0, -1)))
				var col: Color
				if earned:
					var lit := -d.x * 0.5 - d.y * 0.7
					col = Color("f2c24e")
					if lit > 0.25:
						col = Color("ffe08a")
					elif lit < -0.35:
						col = Color("d18a2c")
					if edge and (d.y > 0.0 or d.x > 0.3):
						col = Color("a85f1e")
					elif edge:
						col = Color("ffeeb0")
				else:
					col = Color("2a2130") if not edge else Color("4a3c52")
					if edge and d.y < -0.2:
						col = Color("1a141e")
				img.set_pixelv(p, col)
			else:
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if fill.has(p + o):
						img.set_pixelv(p, Color("140c10"))
						break
	if earned:
		# A small four-point glint on the upper-left arm.
		var g := Vector2i(int(c.x - ro * 0.18), int(c.y - ro * 0.42))
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if fill.has(g + o):
				img.set_pixelv(g + o, Color("fffbe8"))
	_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


static func lock() -> Texture2D:
	return _cached("lock", LOCK, LOCK_COLORS)


static func _cached(key: String, rows: Array, colors: Dictionary) -> Texture2D:
	if not _cache.has(key):
		_cache[key] = bake(rows, colors)
	return _cache[key]


static func bake(rows: Array, colors: Dictionary) -> ImageTexture:
	var w := 0
	for r in rows:
		w = maxi(w, (r as String).length())
	var image := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var line: String = rows[y]
		for x in line.length():
			var ch := line.substr(x, 1)
			var hex: String = colors.get(ch, "")
			if ch != "." and not hex.is_empty():
				image.set_pixel(x, y, Color(hex))
	return ImageTexture.create_from_image(image)


# --- The cast, "Pocket" style (P's pick, 2026-12-07) ---------------------------------------------
# Baked by tools/chars/bake.js into assets/chars/<who>.png, one row of frames per character, all
# cropped to one box so the feet stay put. Frames: idle0-3 (idle2 blinks), run0-5, jump0 (crouch),
# jump1-3 (rise, apex, fall), jump4 (landing squash), cheer. The Chronicler and familiar: f0-f3.

static var _sheets := {}


static func char_who(who: String) -> String:
	match who.to_upper():
		"MIRA":
			return "mira"
		"SAM":
			return "sam"
		"CHRON", "CHRONICLER":
			return "chron"
		"FAM", "FAMILIAR":
			return "fam"
	return "hero"


## A pose name from older code (idle, idle_b, run_1-4, jump, fall, cheer) or a frame name.
static func char_frame(who: String, pose: String, blink: bool = false) -> String:
	var w := char_who(who)
	var frames: Array = CharLayout.LAYOUT.who[w].frames
	if w == "chron" or w == "fam":
		return pose if pose in frames else "f0"
	if blink and pose.begins_with("idle"):
		return "idle2"
	if pose in frames:
		return pose
	match pose:
		"idle":
			return "idle0"
		"idle_b":
			return "idle3"
		"run_1":
			return "run0"
		"run_2":
			return "run2"
		"run_3":
			return "run3"
		"run_4":
			return "run5"
		"jump":
			return "jump1"
		"fall":
			return "jump3"
		"cast":
			return "cheer"
	return "idle0"


static func char_tex(who: String, pose: String, blink: bool = false) -> Texture2D:
	var w := char_who(who)
	var f := char_frame(who, pose, blink)
	var key := "char_%s_%s" % [w, f]
	if _cache.has(key):
		return _cache[key]
	if not _sheets.has(w):
		_sheets[w] = load("res://assets/chars/%s.png" % w)
	var info: Dictionary = CharLayout.LAYOUT.who[w]
	var at := AtlasTexture.new()
	at.atlas = _sheets[w]
	var i: int = (info.frames as Array).find(f)
	at.region = Rect2(i * info.size[0], 0, info.size[0], info.size[1])
	_cache[key] = at
	return at


## Where the feet are inside a frame of this character.
static func char_feet(who: String) -> Vector2:
	var info: Dictionary = CharLayout.LAYOUT.who[char_who(who)]
	return Vector2(info.feet[0], info.feet[1])


static func char_size(who: String) -> Vector2:
	var info: Dictionary = CharLayout.LAYOUT.who[char_who(who)]
	return Vector2(info.size[0], info.size[1])


## Draws a character standing on `feet`, facing right (or left with flip), scaled by k.
static func draw_char(ci: CanvasItem, who: String, pose: String, feet: Vector2, flip: bool = false, k: float = 1.0, mod: Color = Color.WHITE, blink: bool = false) -> void:
	var tex := char_tex(who, pose, blink)
	var f := char_feet(who) * k
	var s := char_size(who) * k
	var r := Rect2((feet - f).round(), s)
	if flip:
		# A negative width mirrors the texture but still fills rightwards from the rect's x, so
		# the mirrored feet column (s.x - f.x from the left) must land on feet.x.
		r = Rect2(Vector2(round(feet.x + f.x - s.x), round(feet.y - f.y)), Vector2(-s.x, s.y))
	ci.draw_texture_rect(tex, r, false, mod)


## The hero with the robe (and its outline) recoloured to a party colour, for the campfire.
static func char_tex_robed(pose: String, col: Color) -> Texture2D:
	var f := char_frame("", pose)
	var key := "robed_%s_%s" % [col.to_html(false), f]
	if _cache.has(key):
		return _cache[key]
	var sheet_key := "robed_sheet_%s" % col.to_html(false)
	if not _cache.has(sheet_key):
		var src: Image = (load("res://assets/chars/hero.png") as Texture2D).get_image()
		var img := src.duplicate() as Image
		img.convert(Image.FORMAT_RGBA8)
		var ks := clampf(col.s / 0.6, 0.35, 1.4)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a < 0.99 or c.s < 0.35 or c.h < 195.0 / 360.0 or c.h > 265.0 / 360.0:
					continue
				var v := c.v * (0.75 + 0.35 * col.v)
				img.set_pixel(x, y, Color.from_hsv(fposmod(col.h + (c.h - 0.6) * 0.3, 1.0), minf(1.0, c.s * ks), minf(1.0, v)))
		_cache[sheet_key] = ImageTexture.create_from_image(img)
	var info: Dictionary = CharLayout.LAYOUT.who["hero"]
	var at := AtlasTexture.new()
	at.atlas = _cache[sheet_key]
	at.region = Rect2((info.frames as Array).find(f) * info.size[0], 0, info.size[0], info.size[1])
	_cache[key] = at
	return at


static func draw_char_robed(ci: CanvasItem, pose: String, feet: Vector2, col: Color, flip: bool = false) -> void:
	var tex := char_tex_robed(pose, col)
	var f := char_feet("")
	var s := char_size("")
	var r := Rect2((feet - f).round(), s)
	if flip:
		# A negative width mirrors the texture but still fills rightwards from the rect's x, so
		# the mirrored feet column (s.x - f.x from the left) must land on feet.x.
		r = Rect2(Vector2(round(feet.x + f.x - s.x), round(feet.y - f.y)), Vector2(-s.x, s.y))
	ci.draw_texture_rect(tex, r, false)

class_name Sprites
extends Object

## Pixel sprites written as character grids and baked once into textures. Each letter is a
## palette slot; "." is clear. Sprites face right; facing left mirrors them.

static var _cache := {}

const HERO_COLORS := {
	"#": "0c0a09", "O": "e07a3d", "o": "c4522a", "K": "1c1613", "W": "f2f2f2",
	"B": "3d8bfd", "b": "2a4a6a", "S": "3a312c", "Y": "f0c14a",
}

const HERO_HEAD := [
	".....##.....",
	"....#YY#....",
	"...######...",
	"..#OOOOOO#..",
	".#OOOOOOOO#.",
	".#OKKKKKKo#.",
	".#OKKWKKWo#.",
	".#OKKWKKWo#.",
	".#ooKKKKoo#.",
	"..##oooo##..",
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
	"######..",
	"#PPPP##.",
	"#PPPP#p#",
	"#PLLLpp#",
	"#PPPPPP#",
	"#PLLLLP#",
	"#PPPPPP#",
	"#PLLLLP#",
	"#PPPPPP#",
	"########",
]
const DOC_COLORS := {"#": "0c0a09", "P": "e7d7b1", "p": "b8a47e", "L": "8f7d5c"}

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
	"MIRA": {"O": "d27bff", "o": "9a4fc4", "B": "3ecf8e", "b": "2c7a5a", "Y": "f0c14a"},
	"SAM": {"O": "7ec8ff", "o": "3d8bfd", "B": "e0b15a", "b": "8d6b4a", "Y": "f2f2f2"},
}


static func friend(name: String, pose: String) -> Texture2D:
	return hero(pose, false, name)


static func hero(pose: String, blink: bool = false, who: String = "") -> Texture2D:
	var key := "hero_%s_%s_%s" % [pose, blink, who]
	if _cache.has(key):
		return _cache[key]
	var spec: Array = HERO_POSES.get(pose, HERO_POSES["idle"])
	var top: Array = HERO_HEAD.duplicate()
	if blink:
		top[6] = ".#OKKKKKKo#."
		top[7] = ".#OKKWKKWo#."
	if spec[0] == "up":
		top[8] = "O#ooKKKKoo#O"
		top[9] = "#O##oooo##O#"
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

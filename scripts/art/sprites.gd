class_name Sprites
extends Object

## Pixel sprites written as character grids and baked once into textures. Each letter is a
## palette slot; "." is clear. Sprites face right; facing left mirrors them.

static var _cache := {}

const HERO_COLORS := {
	"#": "0c0a09", "O": "e07a3d", "o": "c4522a", "K": "1c1613", "W": "f2f2f2",
	"B": "3d8bfd", "b": "2a4a6a", "S": "3a312c", "Y": "f0c14a",
}

const HERO_TOP := [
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
	".#BBBBBBBB#.",
	".#bBBYBBBb#.",
	"..#bbbbbb#..",
]

const HERO_LEGS := {
	"idle": ["..#S#..#S#..", "..##....##.."],
	"run_a": [".#S#....#S#.", ".##......##."],
	"run_b": ["...#S##S#...", "...##..##..."],
	"jump": [".#S#....#S#.", "............"],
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


static func hero(pose: String, blink: bool = false) -> Texture2D:
	var key := "hero_%s_%s" % [pose, blink]
	if _cache.has(key):
		return _cache[key]
	var rows: Array = HERO_TOP.duplicate()
	if blink:
		rows[6] = ".#OKKKKKKo#."
		rows[7] = ".#OKKWKKWo#."
	if pose == "run_b":
		# A one-pixel bob on the passing step.
		rows.pop_front()
		rows.append("............")
		rows[rows.size() - 1] = rows[rows.size() - 2]
		rows[rows.size() - 2] = "..#bbbbbb#.."
	rows.append_array(HERO_LEGS.get(pose, HERO_LEGS["idle"]))
	var tex := bake(rows, HERO_COLORS)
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

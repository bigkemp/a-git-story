class_name Campfire
extends Node2D

## The title screen's scene (P picked "Campfire", 2026-12-07): a night valley, a road climbing to
## a castle labelled origin with commits lighting up as a push travels along it, and a crackling
## fire. Only your own wizard sits at the fire; everyone who joins your party comes and sits around
## it too, robed in their party colour (up to 10).
##
## Drawn in the mock's own coordinates (480x272 on desktop, 240x520 on an upright phone) and
## stretched to the screen; the still parts are baked once into a texture.

const D := {"W": 480.0, "H": 272.0, "hor": 168.0, "ground": 234.0, "castle": Vector2(232, 116), "fire": Vector2(356, 233),
	"moon": Vector2(424, 42), "trees": [[8, 60], [22, 46], [466, 58], [452, 44], [182, 30], [198, 22]]}
const P := {"W": 240.0, "H": 520.0, "hor": 262.0, "ground": 334.0, "castle": Vector2(120, 196), "fire": Vector2(124, 333),
	"moon": Vector2(196, 132), "trees": [[6, 54], [20, 40], [234, 50], [220, 36]]}

var _t := 0.0
var _bg: ImageTexture
var _bg_key := ""
var _road: PackedVector2Array = []
var _stars: Array = []


func L() -> Dictionary:
	return P if Layout.portrait else D


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var l := L()
	var vp := get_viewport_rect().size
	# Keep the mock's width; stretch height on phones so the ground sits in the same place.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(vp.x / l.W, vp.y / l.H))
	_bake(l)
	draw_texture(_bg, Vector2.ZERO)
	_draw_stars(l)
	_draw_moon(l.moon, 9)
	_draw_clouds(l)
	_draw_castle(l.castle)
	_draw_origin(l.castle)
	_draw_push()
	_draw_mist(l)
	_draw_party(l, true)
	_draw_fire(l.fire)
	_draw_party(l, false)
	_draw_pines(l)
	draw_set_transform(Vector2.ZERO)


# --- Still background, baked once per layout ------------------------------------------------------

func _bake(l: Dictionary) -> void:
	var key := "p" if Layout.portrait else "d"
	if key == _bg_key:
		return
	_bg_key = key
	var w := int(l.W)
	var h := int(l.H)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hor: float = l.hor
	var ground: float = l.ground
	# Sky in dithered bands, violet at the top to dusky rose at the horizon.
	var cols := ["120e2a", "181336", "201844", "2b1d52", "3a2260", "4e2a68", "673370", "7e3d70"]
	var bh := (hor + 10.0) / cols.size()
	for i in cols.size():
		img.fill_rect(Rect2i(0, int(i * bh), w, int(ceil(bh)) + 1), Color(cols[i]))
	for i in range(1, cols.size()):
		var yy := int(i * bh)
		for r in 3:
			var x := r % 2
			while x < w:
				img.set_pixel(x, mini(h - 1, yy + r), Color(cols[i - 1]))
				x += 2 + r
	# Mountains in three depths: hazy snow peaks far off, darker rocky peaks nearer, each with a
	# lit face toward the moon, a shadow face, rock facets, snow caps and mist pooled at the feet.
	var sky_low := Color(cols[cols.size() - 1])
	_mountains(img, hor + 4.0, 64.0, 11, {"base": Color("3e2d6c"), "lit": Color("6a5098"), "dark": Color("2f2259"),
		"snow": Color("d8d0f4"), "snow_dark": Color("9488c8"), "snowline": 0.74}, 1.0, sky_low, 0.55)
	_mountains(img, hor + 14.0, 44.0, 29, {"base": Color("2b2052"), "lit": Color("47376f"), "dark": Color("1f1740"),
		"snow": Color("b4aade"), "snow_dark": Color("6c62a0"), "snowline": 0.82}, 0.8, Color("3a2560"), 0.4)
	# The castle's crag: a flat rock top the castle stands on, jagged cliffs with ledges and rock
	# strata, then grassy slopes running down to the valley.
	var c: Vector2 = l.castle
	_crag(img, c, ground)
	_castle(img, c)
	_forest(img, ground - 12.0, l.W)
	img.fill_rect(Rect2i(0, int(ground), w, h - int(ground)), Color("120e28"))
	for x in w:
		img.fill_rect(Rect2i(x, int(ground), 1, 1 + (1 if (x * 7) % 3 == 0 else 0)), Color("1f2a3e"))
		if x % 3 == 0 and (x * 13) % 7 < 3:
			img.set_pixel(x, int(ground) - 1, Color("2c3b4e"))
	# The big foreground pines are drawn live so they can sway (see _draw_pines).
	# The road from the camp up to the castle gate.
	var f: Vector2 = l.fire
	var k := 1.0 if not Layout.portrait else 0.4
	var k2 := 1.0 if not Layout.portrait else 0.6
	var p0 := Vector2(f.x - 8, ground)
	var p3 := Vector2(c.x, c.y + 14)
	var c1 := Vector2(p0.x - 70 * k, p0.y - 10)
	var c2 := Vector2(p3.x + 70 * k2, p3.y + 34)
	_road = PackedVector2Array()
	for i in 121:
		var t := i / 120.0
		var u := 1.0 - t
		_road.append(p0 * u * u * u + c1 * 3 * u * u * t + c2 * 3 * u * t * t + p3 * t * t * t)
	for p in _road:
		var rw := maxi(1, int(round(3.0 * (p.y - c.y) / (ground - c.y))))
		img.fill_rect(Rect2i(int(round(p.x - rw * 0.5)), int(round(p.y)), rw, 1), Color("2f2652"))
	_bg = ImageTexture.create_from_image(img)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_stars.clear()
	for i in (110 if not Layout.portrait else 130):
		_stars.append([rng.randi_range(0, w - 1), rng.randi_range(0, int(hor) - 20), rng.randf(), rng.randf() * TAU])


func _ridge(img: Image, base: float, amp: float, seed: float, col: Color, f: Array) -> void:
	for x in img.get_width():
		var hh := base - amp * (0.55 * sin(x * f[0] + seed) + 0.3 * sin(x * f[1] + seed * 2.1) + 0.15 * sin(x * f[2] + seed * 3.7))
		var y0 := int(round(hh))
		img.fill_rect(Rect2i(x, y0, 1, img.get_height() - y0), col)


## Height of the crag's surface at column x (smaller is higher). Also says which part it is.
func _crag_top(x: int, c: Vector2, ground: float, w: float) -> Array:
	var by := c.y + 14.0
	var dx := absf(x - c.x)
	var side := 1 if x >= c.x else -1
	var plateau := 35.0 + (_noise(side * 3.0, 5) - 0.5) * 4.0
	var cliff := 14.0
	if dx <= plateau:
		return [by - 1.0 + (1.0 if _hash(x, 77) > 0.8 else 0.0), "top"]
	# Cliffs fall in steps: a steep run, a small ledge, steep again.
	var cb := by + 34.0
	if dx <= plateau + cliff:
		var u := (dx - plateau) / cliff
		var stepped: float = floor(u * 4.0) / 4.0 + clampf(fmod(u * 4.0, 1.0) * 1.6, 0.0, 1.0) / 4.0
		return [by + stepped * (cb - by) + (_hash(x, 13) - 0.5) * 2.0, "cliff"]
	var span := maxf(40.0, minf(c.x, w - c.x) - plateau - cliff + 10.0)
	var t := clampf((dx - plateau - cliff) / span, 0.0, 1.0)
	var y := cb + (ground - cb) * pow(t, 0.75) + (_noise(x / 6.0, 21) - 0.5) * 3.0
	return [minf(y, ground), "slope"]


func _crag(img: Image, c: Vector2, ground: float) -> void:
	var w := img.get_width()
	var rock := Color("3a3160")
	var lit := Color("5a4d8a")
	var dark := Color("241d45")
	var strata := Color("2d2650")
	var crack := Color("17122e")
	var grass := Color("233446")
	var grass_lit := Color("35546a")
	var hill := Color("1d1640")
	for x in w:
		var info := _crag_top(x, c, ground, w)
		var top: float = info[0]
		var kind: String = info[1]
		var y0 := int(round(top))
		var right := x >= c.x
		var dx := absf(x - c.x)
		for y in range(maxi(0, y0), int(ground) + 1):
			var depth := y - y0
			var col: Color
			# Rock in the crag's core (it shows down to the cliffs' foot), grass and earth outside it.
			# Rock in the crag's core, with ragged sides; grass and earth outside it.
			var core := 38.0 + (y - c.y - 14.0) * 0.55 + (_noise(y / 3.0, 61 if right else 67) - 0.5) * 12.0
			if dx < core and y < c.y + 14.0 + 52.0:
				# Faceted chunks of stone: each chunk has its own shade, edges between them are dark.
				var fx := int(floor((x + y * (0.45 if right else -0.45)) / 7.0))
				var fy := int(floor((y + _noise(x / 4.0, 71) * 3.0) / 5.0))
				var hv := _hash(fx, fy)
				col = rock.lerp(lit, 0.55) if hv > 0.66 else (rock if hv > 0.3 else dark.lerp(rock, 0.4))
				if right and dx > core - 6.0:
					col = col.lerp(lit, 0.6)
				elif not right and dx > core - 8.0:
					col = col.lerp(dark, 0.7)
				var fx2 := int(floor((x + 1 + y * (0.45 if right else -0.45)) / 7.0))
				var fy2 := int(floor((y + 1 + _noise(x / 4.0, 71) * 3.0) / 5.0))
				if fx2 != fx or fy2 != fy:
					col = strata if hv > 0.3 else crack
				if _hash(x / 2, y / 4) > 0.96 and depth > 2:
					col = crack
				if depth == 0:
					col = lit if right or kind == "top" else rock
				# Moss and grass hang over the lower rock.
				if y > c.y + 40.0 and _hash(x, y / 2) > 0.9:
					col = grass
			else:
				col = hill
				if depth < 2 and kind == "slope":
					col = grass_lit if right else grass
				elif not right and (x + y) % 2 == 0:
					col = Color("18123a")
				if depth > 3 and _hash(x, y) > 0.985:
					col = Color("2c2456")
			# The crag fades into the hill at its foot.
			if y > c.y + 14.0 + 38.0 and dx < core and _hash(x, y) < clampf((y - c.y - 52.0) / 14.0, 0.0, 1.0):
				col = hill
			img.set_pixel(x, y, col)
		# Tufts of grass along the slopes, and the odd boulder.
		if kind == "slope" and y0 > 0 and _hash(x, 3) > 0.55:
			img.set_pixel(x, y0 - 1, grass if not right else grass_lit)
		if kind == "slope" and _hash(x, 9) > 0.97 and y0 > 3:
			for j in 3:
				for i in 4:
					if (i + j) != 0 and (i + j) != 5 and x + i < w:
						img.set_pixel(x + i, y0 - 2 + j, lit if i >= 2 else rock)
	# A rubble skirt where the castle meets the rock, so it sits in the stone, not on it.
	var by := int(c.y) + 14
	for x in range(int(c.x) - 36, int(c.x) + 37):
		if x < 0 or x >= w:
			continue
		var r := _hash(x, 51)
		if r > 0.45:
			img.set_pixel(x, by - 1, rock if r < 0.8 else lit)
		if r > 0.8:
			img.set_pixel(x, by - 2, dark)


func _hash(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n % 10000) / 10000.0


## A smooth-ish 1D noise from hashed points.
func _noise(x: float, seed: int) -> float:
	var i := int(floor(x))
	var f := x - i
	f = f * f * (3.0 - 2.0 * f)
	return lerpf(_hash(i, seed), _hash(i + 1, seed), f)


## A mountain range: sharp peaks (each a pyramid with jittered slopes), shaded per face, with rock
## facet streaks, snow caps with ragged edges and mist at the base. Light comes from the moon's
## side (the right).
func _mountains(img: Image, base: float, tall: float, seed: int, pal: Dictionary, density: float, mist: Color, mist_a: float) -> void:
	var w := img.get_width()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var peaks: Array = []
	var x := -30.0
	while x < w + 30:
		peaks.append([x, tall * rng.randf_range(0.45, 1.0), rng.randf_range(0.75, 1.25), rng.randf_range(0.75, 1.25)])
		x += rng.randf_range(34.0, 64.0) / density
	var hs := PackedFloat32Array()
	hs.resize(w)
	var who := PackedInt32Array()
	who.resize(w)
	for xi in w:
		var best := 0.0
		var bi := 0
		for i in peaks.size():
			var pk: Array = peaks[i]
			var dx: float = xi - pk[0]
			var slope: float = 0.9 * (pk[2] if dx < 0 else pk[3])
			var hh: float = pk[1] - absf(dx) * slope
			if hh > best:
				best = hh
				bi = i
		best += (_noise(xi / 2.0, seed) - 0.5) * 3.0 + (_noise(xi / 7.0, seed + 5) - 0.5) * 5.0 + (_hash(xi, seed) - 0.5) * 1.2
		hs[xi] = best
		who[xi] = bi
	for xi in w:
		var top := int(round(base - hs[xi]))
		var pk: Array = peaks[who[xi]]
		var lit_side: bool = xi > pk[0]
		var peak_top: float = base - pk[1]
		var snow_to: float = peak_top + pk[1] * (1.0 - pal.snowline) + (_noise(xi / 2.0, seed + 9) - 0.5) * 6.0
		for y in range(maxi(0, top), mini(img.get_height(), int(base) + 2)):
			var depth := y - top
			var col: Color = pal.lit if lit_side else pal.dark
			if lit_side and depth > 2 + int(_noise(y / 4.0, seed + 3) * 8.0):
				col = pal.base
			# Facets: streaks running down the slope, a shade lighter or darker.
			var streak := _hash(int((xi + (y - peak_top) * (0.8 if lit_side else -0.8)) / 3.0), seed)
			if streak > 0.82:
				col = col.lerp(pal.lit, 0.35) if lit_side else col.lerp(pal.base, 0.4)
			elif streak < 0.12:
				col = col.darkened(0.12)
			# Snow runs further down the gullies in thin streaks.
			var gully := _hash(int((xi + (y - peak_top) * (0.8 if lit_side else -0.8)) / 2.0), seed + 17)
			if y < snow_to or (gully > 0.86 and y < snow_to + pk[1] * 0.22 and depth > 1):
				col = pal.snow if lit_side else pal.snow_dark
				if depth == 0:
					col = col.lightened(0.15)
			elif y < snow_to + 3 and _hash(xi, y) > 0.6:
				col = pal.snow_dark
			if depth == 0 and not y < snow_to:
				col = col.lightened(0.18) if lit_side else col
			# Mist pooled at the feet of the range.
			var m := clampf((y - (base - 14.0)) / 16.0, 0.0, 1.0) * mist_a
			if m > 0.0:
				col = col.lerp(mist, m)
			img.set_pixel(xi, y, col)
		var foot: Color = (pal.base as Color).lerp(mist, mist_a)
		img.fill_rect(Rect2i(xi, int(base) + 2, 1, maxi(0, img.get_height() - int(base) - 2)), foot)


## The castle on its hill, in stone: curtain wall, two round towers and a keep with a tall spire,
## conical slate roofs, battlements, banners, a gate, brick courses and an ink outline.
const CASTLE_SHAPES := [
	# [x0, x1, top above base, roof height (0 = battlements)]
	[-22, 22, 13, 0], [-31, -20, 28, 13], [20, 31, 28, 13], [-12, 12, 34, 0], [-12, -6, 40, 8], [3, 10, 46, 13],
]


func _castle(img: Image, c: Vector2) -> void:
	var bx := int(c.x)
	var by := int(c.y) + 14
	var stone := Color("433c72")
	var lit := Color("6a5fa3")
	var dark := Color("2b2552")
	var mortar := Color("221d42")
	var roof := Color("2a2858")
	var roof_lit := Color("4d4a8c")
	var ink := Color("0d0a20")
	var mask := {}
	var put := func(x: int, y: int, col: Color):
		if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
			img.set_pixel(x, y, col)
			mask[Vector2i(x, y)] = true
	for sh in CASTLE_SHAPES:
		var x0: int = bx + sh[0]
		var x1: int = bx + sh[1]
		var top: int = by - sh[2]
		var wdt := x1 - x0
		for x in range(x0, x1):
			var u := float(x - x0) / wdt
			for y in range(top, by):
				# Rounded shading across each tower: dark on the left, lit edge on the right.
				var col := stone
				if u < 0.3:
					col = dark
				elif u > 0.78:
					col = lit if u > 0.9 else stone.lerp(lit, 0.5)
				var row := (by - y) / 3
				var brick_off := 2 if row % 2 == 0 else 0
				if (by - y) % 3 == 0 or (x - x0 + brick_off) % 5 == 0:
					col = col.lerp(mortar, 0.45)
				elif _hash(x, y) > 0.85:
					col = col.darkened(0.1)
				put.call(x, y, col)
		if sh[3] > 0:
			# A conical roof with an overhang, lit on the right half.
			var rh: int = sh[3]
			for j in rh:
				var t := float(j) / rh
				var hw := int(round((wdt * 0.5 + 1) * (1.0 - t)))
				var cx := (x0 + x1) / 2
				for x in range(cx - hw, cx + hw + 1):
					var col := roof_lit if x >= cx else roof
					if j % 3 == 2 and x != cx:
						col = col.darkened(0.15)
					put.call(x, top - 1 - j, col)
			put.call((x0 + x1) / 2, top - rh - 1, roof_lit)
		else:
			# Battlements: merlons two wide with two-wide gaps.
			var x := x0
			while x < x1:
				for k in 2:
					if x + k < x1:
						put.call(x + k, top - 1, lit if float(x + k - x0) / wdt > 0.78 else stone)
						put.call(x + k, top - 2, lit if float(x + k - x0) / wdt > 0.78 else stone)
				x += 4
	# A plinth of big dressed stones the walls rise from, sunk into the rock.
	for x in range(bx - 33, bx + 34):
		for y in range(by - 2, by + 2):
			var col := Color("2f2858") if (x + (y % 2) * 3) % 6 != 0 else mortar
			if x >= bx + 24:
				col = col.lightened(0.12)
			put.call(x, y, col)
	# The gate: an arched dark opening with a portcullis.
	for x in range(bx - 4, bx + 4):
		var arch := 1 if absi(x - bx) >= 3 else 0
		for y in range(by - 8 + arch, by):
			put.call(x, y, Color("120c22") if (x - bx) % 2 == 0 or (by - y) % 3 == 0 else Color("2e2238"))
	# Hanging banners on the keep, red with a gold stripe and a notched tail.
	for bxo in [-9, 6]:
		for y in range(by - 31, by - 22):
			for x in range(bx + bxo, bx + bxo + 3):
				var tail: bool = y >= by - 24 and x == bx + bxo + 1
				if tail:
					continue
				put.call(x, y, Color("c84a3c") if x != bx + bxo + 1 else Color("e8b44a"))
	# Ink outline around everything, chunky style.
	var outline: Array = []
	for p in mask:
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			var q: Vector2i = p + o
			if not mask.has(q):
				outline.append(q)
	for q in outline:
		if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
			img.set_pixel(q.x, q.y, ink)


## A band of pines along the foot of the hills, tallest at the edges, lit on their moon side.
func _forest(img: Image, base: float, w: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var x := -4.0
	while x < w + 4:
		var edge := absf(x / w - 0.5) * 2.0
		var h := int(rng.randf_range(5.0, 9.0) + edge * 7.0)
		var y := int(base + 6 + sin(x * 0.05) * 3.0)
		_pine(img, int(x), y, h, Color("150f30"))
		for j in range(1, h - 1):
			var hw := int(round((1.0 - float(j) / h) * h * 0.34))
			if j % 3 == 1 and int(x) + hw < img.get_width() and int(x) + hw >= 0 and y - j >= 0:
				img.set_pixel(int(x) + hw, y - j, Color("2a2350"))
		img.fill_rect(Rect2i(int(x) - 3, y, 7, maxi(0, img.get_height() - y)), Color("150f30"))
		x += rng.randf_range(3.0, 6.0)


func _pine(img: Image, cx: int, base: int, h: int, col: Color) -> void:
	for j in h:
		var t := float(j) / h
		var hw := int(round((1.0 - t) * h * 0.34 * (1.0 - 0.35 * ((j % 5) / 5.0))))
		img.fill_rect(Rect2i(cx - hw, base - j, 2 * hw + 1, 1), col)


# --- Living parts ---------------------------------------------------------------------------------

## The tall pines at the edges bend in the wind: each row of needles shifts a little more the
## higher it is, with a slow gust running through them one after another.
func _draw_pines(l: Dictionary) -> void:
	var base := int(l.ground) + 2
	for k in l.trees.size():
		var tr: Array = l.trees[k]
		var h := int(tr[1])
		var cx := int(tr[0])
		var col := Color("0c0920") if h > 40 else Color("150f30")
		var gust := sin(_t * 0.9 + k * 0.8) * 0.6 + sin(_t * 2.3 + k) * 0.25
		for j in h:
			var t := float(j) / h
			var hw := int(round((1.0 - t) * h * 0.34 * (1.0 - 0.35 * ((j % 5) / 5.0))))
			var sway := round(gust * t * t * 3.0)
			draw_rect(Rect2(cx - hw + sway, base - j, 2 * hw + 1, 1), col)
			# A faint rim of moonlight on the right edge of every few rows.
			if j % 5 == 1 and hw > 1:
				draw_rect(Rect2(cx + hw + sway, base - j, 1, 1), Color("2a2350"))


## Thin bands of mist drift between the mountain ridges and along the valley floor.
func _draw_mist(l: Dictionary) -> void:
	var w: float = l.W
	var rows := [[l.hor + 8.0, 0.10, 9.0], [l.hor + 20.0, 0.08, -6.0], [l.ground - 18.0, 0.07, 5.0]]
	for r in rows:
		var y: float = r[0]
		for i in 6:
			var len := 40.0 + (i * 23) % 50
			var x := fposmod(i * 97.0 + _t * float(r[2]), w + len * 2.0) - len
			draw_rect(Rect2(round(x), y + (i % 3), len, 2), Color(Color("b8b0e8"), float(r[1])))
			draw_rect(Rect2(round(x + len * 0.15), y + (i % 3) - 1, len * 0.6, 1), Color(Color("b8b0e8"), float(r[1]) * 0.6))

func _draw_stars(l: Dictionary) -> void:
	for s in _stars:
		var tw := sin(_t / 0.7 + float(s[3]))
		var k: float = s[2]
		var col := Color.WHITE if k > 0.9 else Color("c8c4ff") if k > 0.55 else Color("8d8fbf")
		col.a = 1.0 if k > 0.9 else 0.55 + 0.45 * tw
		draw_rect(Rect2(s[0], s[1], 1, 1), col)
		if k > 0.97 and tw > 0.4:
			for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				draw_rect(Rect2(Vector2(s[0], s[1]) + o, Vector2.ONE), Color(1, 1, 1, 0.5))


func _disc(c: Vector2, r: int, col: Color) -> void:
	for j in range(-r, r + 1):
		var hw := int(round(sqrt(float(r * r - j * j))))
		draw_rect(Rect2(round(c.x) - hw, round(c.y) + j, 2 * hw + 1, 1), col)


func _glow(c: Vector2, r: float, col: Color, a: float, steps: int) -> void:
	for k in steps:
		_disc(c, int(round(r * (1.0 - float(k) / steps))), Color(col, a))


func _draw_moon(c: Vector2, r: int) -> void:
	_glow(c, r + 12, Color("ffecbe"), 0.035, 3)
	_disc(c, r, Color("f4ead0"))
	_disc(c + Vector2(3, -2), 3, Color("d9cba8"))
	_disc(c + Vector2(-4, 4), 2, Color("d9cba8"))
	draw_rect(Rect2(c.x - r + 3, c.y - 4, 1, 5), Color("fffaf0"))


func _draw_castle(c: Vector2) -> void:
	var by := c.y + 14
	# Pennants on the spire and the two round towers, flapping.
	var w := int(_t / 0.22) % 3
	for tip in [[c.x + 6, by - 60, Pal.GOLD], [c.x - 26, by - 42, Color("c84a3c")], [c.x + 25, by - 42, Color("c84a3c")]]:
		var col: Color = tip[2]
		draw_rect(Rect2(tip[0], tip[1], 1, 4), Color("0d0a20"))
		draw_rect(Rect2(tip[0] + 1, tip[1], 4 + (1 if w == 1 else 0), 1), col)
		draw_rect(Rect2(tip[0] + 1, tip[1] + 1, 3 + (1 if w == 2 else 0), 1), col)
		draw_rect(Rect2(tip[0] + 1, tip[1] + 2, 1 + (1 if w == 0 else 0), 1), col)
	# Lit arched windows that flicker now and then.
	var lit := [[-27, 20, 1], [24, 20, 2], [-27, 13, 7], [24, 13, 8], [-4, 26, 3], [2, 26, 4], [-9, 33, 9], [6, 38, 5],
		[6, 31, 10], [-17, 8, 6], [15, 8, 11]]
	for p in lit:
		var on := sin(_t / 0.5 + p[2] * 1.7) > -0.75
		var col := Color("ffd27e") if on else Color("b07848")
		draw_rect(Rect2(c.x + p[0], by - p[1], 2, 3), Color("0d0a20"))
		draw_rect(Rect2(c.x + p[0], by - p[1] + 1, 2, 2), col)
		draw_rect(Rect2(c.x + p[0], by - p[1], 1, 1), col.darkened(0.2))
	# Warm light spilling from the gate.
	draw_rect(Rect2(c.x - 2, by - 5, 4, 5), Color(Color("ffb860"), 0.55 + 0.15 * sin(_t * 3.0)))
	_glow(c + Vector2(0, 6), 30, Color("ffc878"), 0.022, 3)


## Thin pixel clouds drifting slowly across the sky, passing in front of the moon.
func _draw_clouds(l: Dictionary) -> void:
	var w: float = l.W
	for i in 4:
		var y: float = [22.0, 38.0, 54.0, 30.0][i] + (l.moon.y - 42.0)
		var len := 34 + (i * 13) % 24
		var x := fposmod(i * 131.0 + _t * (3.0 + i * 1.2), w + len * 2.0) - len
		var col := Color("4a3a78", 0.55) if i % 2 == 0 else Color("5a4a88", 0.45)
		draw_rect(Rect2(round(x), y, len, 2), col)
		draw_rect(Rect2(round(x + len * 0.2), y - 2, len * 0.5, 2), col)
		draw_rect(Rect2(round(x + len * 0.25), y - 2, len * 0.4, 1), Color(Color("8d84c8"), 0.35))
		draw_rect(Rect2(round(x - 6), y + 2, len * 0.6, 1), Color(col, col.a * 0.6))


## The origin sigil: a small runestone banner floating over the spire, glowing arcane cyan, with
## rune sparks circling it and a faint beam down to the tower.
func _draw_origin(c: Vector2) -> void:
	var bob := round(sin(_t / 0.6))
	var tw := PixelFont.width("origin")
	var r := Rect2(round(c.x - tw * 0.5 - 7), c.y - 62 + bob, tw + 14, 13)
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	# Beam to the spire.
	for i in 6:
		draw_rect(Rect2(c.x + 6, r.end.y + 1 + i * 2, 1, 1), Color(Color("38bdf8"), 0.5 - i * 0.07))
	_glow(r.get_center(), 18, Color("38bdf8"), 0.05 + 0.03 * pulse, 3)
	draw_rect(r.grow(1), Color("0d0a20"))
	draw_rect(r, Color("1e1640"))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color("c9a25a"))
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color("7a5a30"))
	draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), Color("a8843e"))
	draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), Color("7a5a30"))
	# Little pointed caps at each end, like a carved tablet.
	for side in [-1, 1]:
		var ex: float = r.position.x - 1 if side < 0 else r.end.x
		draw_rect(Rect2(ex + (side * 1 if side > 0 else -1), r.position.y + 3, 1, r.size.y - 6), Color("c9a25a"))
		draw_rect(Rect2(ex + (side * 2 if side > 0 else -2), r.position.y + 5, 1, r.size.y - 10), Color("c9a25a"))
	PixelFont.draw(self, Vector2(r.position.x + 7, r.position.y + 3), "origin", Color("38bdf8").lerp(Color("e0f6ff"), 0.3 * pulse))
	# Rune sparks orbiting the tablet.
	for k in 6:
		var ang := _t * 0.9 + k * TAU / 6.0
		var p := r.get_center() + Vector2(cos(ang) * (r.size.x * 0.5 + 8), sin(ang) * 9.0)
		var a := 0.35 + 0.35 * sin(_t * 3.0 + k)
		if sin(ang) < 0.0:
			a *= 0.5
		draw_rect(Rect2(p.round(), Vector2(1, 1)), Color(Color("7fe3f8"), a))


## How far along the story the player is, 0..1 (chapters won out of the story chapters).
func _progress() -> float:
	var won := 0
	for i in range(1, Levels.STORY + 1):
		if Save.best_stars(i) > 0:
			won += 1
	return won / float(Levels.STORY)


## The road is a path of carved stepping stones, one per commit. Stones you have reached glow warm
## gold with fireflies drifting over them, the next one pulses cyan, and the ones ahead are dim
## stone. A spark of light runs from the camp up to where you are.
func _draw_push() -> void:
	if _road.is_empty():
		return
	var n := _road.size()
	var idx: Array = []
	var i := 6
	while i < n - 4:
		idx.append(i)
		i += 13
	var reached := int(round(_progress() * (idx.size() - 1)))
	for j in idx.size():
		var at := _road[idx[j]].round()
		var done := j < reached
		var current := j == reached
		if done:
			_glow(at, 5, Color("ffc060"), 0.08, 2)
		elif current:
			_glow(at, 7 + round(sin(_t * 4.0)), Color("38bdf8"), 0.12 + 0.06 * sin(_t * 4.0), 3)
		# The stone: an ink outline, a slab face and a lit top.
		draw_rect(Rect2(at + Vector2(-3, -1), Vector2(7, 4)), Color("140c1e"))
		draw_rect(Rect2(at + Vector2(-2, -2), Vector2(5, 6)), Color("140c1e"))
		var face := Color("e0a040") if done else Color("38bdf8") if current else Color("4a4268")
		var top := Color("ffe08a") if done else Color("c8f0ff") if current else Color("6a6290")
		draw_rect(Rect2(at + Vector2(-2, -1), Vector2(5, 3)), face)
		draw_rect(Rect2(at + Vector2(-1, -1), Vector2(3, 1)), top)
		draw_rect(Rect2(at + Vector2(-2, 1), Vector2(5, 1)), face.darkened(0.3))
		if done:
			for fk in 2:
				var ph := _t * 0.7 + j * 1.3 + fk * 2.1
				var fp := at + Vector2(sin(ph * 1.3) * 5.0, -4.0 - fposmod(ph * 3.0, 8.0))
				var a := 0.6 * (0.5 + 0.5 * sin(ph * 4.0))
				draw_rect(Rect2(fp.round(), Vector2.ONE), Color(Color("fff2a0"), a))
	# A spark runs up the lit path to the current stone.
	var goal: int = idx[mini(reached, idx.size() - 1)]
	var p := fmod(_t, 3.4) / 2.4
	if p <= 1.0 and goal > 0:
		var h := _road[mini(n - 1, int(p * goal))]
		_glow(h, 6, Color("ffd76a"), 0.18, 2)
		draw_rect(Rect2(h.round() - Vector2(1, 1), Vector2(2, 2)), Color("fff6d0"))


func _draw_fire(f: Vector2) -> void:
	_glow(f - Vector2(0, 6), 40, Color("ff8c3c"), 0.03, 4)
	_glow(f - Vector2(0, 4), 14, Color("ffaa50"), 0.05, 2)
	draw_rect(Rect2(f.x - 6, f.y - 2, 12, 2), Color("5a3020"))
	draw_rect(Rect2(f.x - 5, f.y - 1, 3, 1), Color("3a2018"))
	draw_rect(Rect2(f.x + 2, f.y - 1, 3, 1), Color("3a2018"))
	var cols := [Color("c8401e"), Color("ff7a2a"), Color("ffc94a"), Color("fff2b0")]
	var ms := _t * 1000.0
	for i in range(-4, 5):
		var h0 := (9.0 - absi(i) * 1.8) + sin(ms / 85.0 + i * 1.7) * 2.0 + sin(ms / 140.0 - i) * 1.2
		for k in cols.size():
			var h := int(round(h0 * (1.0 - k * 0.27)))
			if h <= 0 or absi(i) > 4 - k:
				continue
			draw_rect(Rect2(f.x + i, f.y - 2 - h, 1, h), cols[k])
	for i in 16:
		var life := fmod(_t + i * 0.37, 1.7) / 1.7
		var e := Vector2(f.x + sin(i * 12.9 + life * 5.0) * 5.0 * life, f.y - 8 - life * 40.0)
		draw_rect(Rect2(e.round(), Vector2.ONE), Color(Color("ffc060") if i % 3 else Color("ff7a3a"), 1.0 - life))


## Seats around the fire: yours first (right of the fire, facing it), then the party alternating
## left and right, each further out; every other seat sits a step back, behind the fire.
func seats(n: int) -> Array:
	var out: Array = []
	for i in n:
		var side := 1 if i % 2 == 0 else -1
		var ring := i / 2
		var dx := 24.0 + ring * 17.0
		var back := ring % 2 == 1
		out.append([Vector2(side * dx, -3.0 if back else 0.0), side, back, ring])
	return out


func _party() -> Array:
	# [name, colour or null for you, id]
	var out: Array = [[Net.my_name, null, 0]]
	if Net.party_on():
		var ids := Net.players.keys()
		ids.sort()
		for id in ids:
			if out.size() >= Net.MAX_PLAYERS:
				break
			out.append([str(Net.players[id].get("name", "?")), Net.color_of(id), id])
	return out


func _draw_party(l: Dictionary, behind: bool) -> void:
	var party := _party()
	var st := seats(party.size())
	var f: Vector2 = l.fire
	for i in party.size():
		var s: Array = st[i]
		if bool(s[2]) != behind:
			continue
		var feet := Vector2(f.x, l.ground) + (s[0] as Vector2)
		var face_left: bool = int(s[1]) > 0
		var cyc := fmod(_t + i * 0.7, 3.6)
		var pose := "idle2" if cyc < 0.15 else ("idle0" if int(_t * 1.4 + i) % 2 == 0 else "idle3")
		if party[i][1] == null:
			Sprites.draw_char(self, "", pose, feet, face_left)
		else:
			Sprites.draw_char_robed(self, pose, feet, party[i][1], face_left)
	if not behind and party.size() > 1:
		_draw_name_tags(l, party, st)


## Names under the wizards, each on the first row where it doesn't touch a neighbour's name.
func _draw_name_tags(l: Dictionary, party: Array, st: Array) -> void:
	var f: Vector2 = l.fire
	var tags: Array = []   # [x, name, colour]
	for i in party.size():
		var x: float = f.x + (st[i][0] as Vector2).x
		var name := "YOU" if party[i][1] == null else str(party[i][0]).to_upper().substr(0, 8)
		tags.append([x, name, Pal.WHITE if party[i][1] == null else party[i][1]])
	tags.sort_custom(func(a, b): return a[0] < b[0])
	var rows: Array = []   # right edge of the last tag in each row
	for t in tags:
		var w := PixelFont.width(t[1])
		var left: float = round(t[0] - w * 0.5)
		var row := 0
		while row < rows.size() and left < float(rows[row]) + 3.0:
			row += 1
		if row == rows.size():
			rows.append(0.0)
		rows[row] = left + w
		PixelFont.draw_outlined(self, Vector2(left, round(float(l.ground)) + 5 + row * 9), t[1], t[2])

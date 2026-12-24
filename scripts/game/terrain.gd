class_name Terrain
extends Node2D

## The solid islands of a level: dressed stone under a thick cap of turf (or snow, ash, flagstones),
## painted per biome by tools/art/make_world.py and lit by the level's LightField. Shrine niches,
## carved commit graphs and banners are set into the tall walls; small props and live grass stand
## on top.

const CAP_UP := 6.0
const CAP_H := 34.0
const WALL := 256.0
const ROW := 8.0
const NICHE := Rect2(32, 292, 22, 34)
const CARVING := Rect2(56, 292, 40, 30)

var islands: Array[Rect2] = []
var biome := "dusk"
var lights: LightField
var _tex: Texture2D
var _set: Array = []   # [atlas rect, position] of ornaments in the walls
var _props: PropLayer
var _grass: Grass


## avoid: world x positions (with the island tops they sit on) that props keep clear of, such
## as files, posts and the goal house.
func setup(rects: Array[Rect2], avoid: Array = [], in_biome: String = "dusk", field: LightField = null) -> void:
	islands = rects
	biome = in_biome
	lights = field
	_tex = load("res://assets/world/stone_%s.png" % biome)
	if lights:
		material = lights.stone
	_props = PropLayer.new()
	_props.biome = biome
	_props.place(rects, avoid)
	add_child(_props)
	_grass = Grass.new()
	_grass.setup(rects, biome)
	add_child(_grass)
	if lights:
		for l in _props.lamps:
			lights.lamp(l[0], l[1], l[2], l[3])
	_ornament(rects)
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for r in rects:
		var shape := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = r.size
		shape.shape = rs
		shape.position = r.get_center()
		body.add_child(shape)
	queue_redraw()


## Who the grass bends away from.
func follow(who: CharacterBody2D) -> void:
	_grass.walker = who


## Shrines and carvings between the banners of each wall that is tall enough.
func _ornament(rects: Array[Rect2]) -> void:
	var k := 0
	for r in rects:
		if r.size.y < 60.0:
			continue
		for i in _props.banners.size():
			var b: Vector2 = _props.banners[i]
			if b.x < r.position.x or b.x > r.end.x or absf(b.y - r.position.y) > 20.0:
				continue
			var x := b.x + 34.0
			var src := NICHE if k % 2 == 0 else CARVING
			if x + src.size.x > r.end.x - 18.0:
				continue
			var at := Vector2(round(x), r.position.y + (28.0 if k % 2 == 0 else 31.0))
			_set.append([src, at])
			if lights:
				if k % 2 == 0:
					_props.shrines.append(at)
					lights.lamp(at + Vector2(11, 17), Color("ffa850"), 46.0, 1.0)
				else:
					lights.lamp(at + Vector2(20, 15), Color("4fd1c5"), 34.0, 0.55, false)
			k += 1


func _draw() -> void:
	for r in islands:
		_draw_island(r)
	for o in _set:
		var src: Rect2 = o[0]
		draw_texture_rect_region(_tex, Rect2(o[1], src.size), src)


func _draw_island(r: Rect2) -> void:
	draw_rect(Rect2(r.position.x - 1, r.position.y + 3, r.size.x + 2, r.size.y), Pal.INK)
	# Stone, row by row, sinking into violet shadow. The pattern follows the world, so neighbouring
	# islands don't repeat each other.
	var y := r.position.y
	var ox := fposmod(round(r.position.x * 0.7), WALL)
	while y < r.end.y + 80.0:
		var h := ROW
		var deep := clampf((y - r.position.y - 16.0) / 110.0, 0.0, 1.0)
		var tint := Color.WHITE.lerp(Color(0.26, 0.22, 0.42), deep)
		var sy := fposmod(y - r.position.y, WALL)
		var x := r.position.x
		while x < r.end.x:
			var sx := fposmod(x - r.position.x + ox, WALL)
			var w := minf(r.end.x - x, WALL - sx)
			draw_texture_rect_region(_tex, Rect2(x, y, w, h), Rect2(sx, sy, w, h), tint)
			x += w
		# Corner stones up both sides.
		draw_texture_rect_region(_tex, Rect2(r.position.x, y, 16, h), Rect2(256, sy, 16, h), tint)
		draw_texture_rect_region(_tex, Rect2(r.end.x - 16, y, 16, h), Rect2(272, sy, 16, h), tint)
		y += ROW
	# The turf cap with its rounded ends.
	var top := r.position.y - CAP_UP
	var cx := r.position.x + 12.0
	while cx < r.end.x - 12.0:
		var sx := fposmod(cx + ox, WALL)
		var w := minf(r.end.x - 12.0 - cx, WALL - sx)
		draw_texture_rect_region(_tex, Rect2(cx, top, w, CAP_H), Rect2(sx, 256, w, CAP_H))
		cx += w
	draw_texture_rect_region(_tex, Rect2(r.position.x, top, 12, CAP_H), Rect2(0, 292, 12, CAP_H))
	draw_texture_rect_region(_tex, Rect2(r.end.x - 12, top, 12, CAP_H), Rect2(16, 292, 12, CAP_H))


## Blades that lean in the gusts and part around whoever walks through them.
class Grass:
	extends Node2D

	const COLORS := {
		"dusk": ["2c5445", "3f7257", "5f9a6c", "93c47d"], "aurora": ["4f86a0", "8cc3d2", "c8ecec", "ffffff"],
		"storm": ["2b3f35", "3f5744", "5a7353", "82946a"], "dawn": ["6f7a3c", "9c9c48", "ccc060", "f4e488"],
		"ember": ["33201f", "5c3c38", "8a5a44", "d87a3a"],
	}
	var walker: CharacterBody2D
	var _blades: Array = []   # [x, ground y, height, colour index]
	var _cols: Array = []
	var _time := 0.0
	var _tick := 0

	func setup(rects: Array[Rect2], biome: String) -> void:
		if not COLORS.has(biome):
			set_process(false)
			return
		for c in COLORS[biome]:
			_cols.append(Color(c))
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		var tall := 0.6 if biome in ["ember", "aurora"] else 1.0
		for r in rects:
			var x := r.position.x + 4.0
			while x < r.end.x - 4.0:
				var clump := 0.5 + 0.5 * sin(x * 0.11 + r.position.y) * sin(x * 0.037)
				if rng.randf() < 0.3 + clump * 0.65:
					_blades.append([round(x), r.position.y, round((2.0 + clump * 4.0 + rng.randf() * 2.0) * tall), rng.randi_range(0, 2)])
				x += rng.randf_range(1.6, 3.6)

	func _process(delta: float) -> void:
		_time += delta
		_tick += 1
		if _tick % 2 == 0:
			queue_redraw()

	func _draw() -> void:
		if _cols.is_empty():
			return
		var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
		var who := walker.global_position if is_instance_valid(walker) else Vector2(-9999, 0)
		for b in _blades:
			var x: float = b[0]
			if x < view.position.x - 4.0 or x > view.end.x + 4.0:
				continue
			var y: float = b[1]
			var h: float = b[2]
			# A gust rolls across the land from left to right.
			var lean := sin(_time * 1.6 - x * 0.045) * 0.9 + sin(_time * 3.3 - x * 0.11) * 0.45
			var dx := x - who.x
			if absf(dx) < 11.0 and absf(who.y - y) < 7.0:
				var push := 1.0 - absf(dx) / 11.0
				lean += signf(dx) * push * 3.5
				h = maxf(1.0, h - push * 2.0)
			var low := floorf(h * 0.5)
			var c: int = b[3]
			draw_rect(Rect2(x, y - low, 1, low + 1.0), _cols[c])
			draw_rect(Rect2(x + round(lean * 0.5), y - h + 1.0, 1, h - low - 1.0), _cols[c])
			draw_rect(Rect2(x + round(lean), y - h, 1, 1), _cols[c + 1])


## Small things on the island tops: bushes, boulders, crystals, barrels, torches and lanterns, and
## the banners on the walls.
class PropLayer:
	extends Node2D

	var biome := "dusk"
	var lamps: Array = []      # [position, colour, radius, power]
	var banners: Array[Vector2] = []
	var shrines: Array[Vector2] = []   # niches in the walls whose candles burn
	var _sheet: Texture2D
	var _props: Array = []  # [kind, pos, seed]
	var _time := 0.0
	var _tick := 0

	func place(rects: Array[Rect2], avoid: Array) -> void:
		_sheet = load("res://assets/world/props_%s.png" % biome)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		for r in rects:
			var x := r.position.x + 14
			var last := -1
			while x < r.end.x - 20:
				var ok := true
				for a in avoid:
					var ax: float = a.x
					var reach: float = a.z if a is Vector3 else 14.0
					if absf(a.y - r.position.y) < 24.0 and x > ax - reach - 6.0 and x < ax + reach + 6.0:
						ok = false
						break
				var roll := rng.randf()
				if ok:
					var at := Vector2(round(x), r.position.y)
					if roll < 0.2:
						var kind := "torch" if rng.randf() < 0.6 else "lantern"
						_props.append([kind, at, rng.randf() * TAU])
						if kind == "torch":
							lamps.append([at + Vector2(1, -15), Color("ff9a48"), 74.0, 1.15])
						else:
							lamps.append([at + Vector2(5, -10), Color("ffd070"), 60.0, 0.95])
					elif roll < 0.74:
						var n := rng.randi_range(0, 5)
						if n == last:
							n = (n + 1) % 6
						last = n
						_props.append([n, at, 0.0])
						if biome == "ember" and n in [2, 3]:
							lamps.append([at + Vector2(0, -8), Color("ff6a2a"), 40.0, 0.7])
						elif biome in ["dusk", "dungeon"] and n == (5 if biome == "dusk" else 3):
							lamps.append([at + Vector2(0, -8), Color("a070ff"), 38.0, 0.7])
						elif biome == "aurora" and n in [2, 3]:
							lamps.append([at + Vector2(0, -8), Color("7ae0ff"), 36.0, 0.5])
				x += rng.randf_range(20.0, 34.0)
			# Banners hang on tall walls, one every so often.
			if r.size.y > 40.0 and r.size.x >= 64.0:
				var bx := r.position.x + 20.0
				while bx < r.end.x - 26.0:
					var at := Vector2(round(bx), r.position.y + 18)
					banners.append(at)
					_props.append(["banner", at, rng.randf() * TAU])
					bx += rng.randf_range(96.0, 130.0)

	func _process(delta: float) -> void:
		_time += delta
		_tick += 1
		if _tick % 3 == 0:
			queue_redraw()

	func _draw() -> void:
		var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
		for s in shrines:
			for c in [Vector2(11, 20), Vector2(8, 24), Vector2(14.5, 25)]:
				Flame.draw(self, s + c, _time + s.x + c.x, 0.5 if c.x == 11 else 0.34)
		for p in _props:
			var at: Vector2 = p[1]
			if at.x < view.position.x - 30.0 or at.x > view.end.x + 30.0:
				continue
			var ph: float = p[2]
			if p[0] is int:
				draw_texture_rect_region(_sheet, Rect2(at.x - 12, at.y - 23, 24, 24), Rect2(int(p[0]) * 24, 0, 24, 24))
				continue
			match p[0]:
				"torch":
					draw_rect(Rect2(at.x, at.y - 10, 3, 10), Pal.INK)
					draw_rect(Rect2(at.x + 1, at.y - 10, 1, 10), Pal.WOOD)
					draw_rect(Rect2(at.x - 2, at.y - 13, 7, 4), Pal.INK)
					draw_rect(Rect2(at.x - 1, at.y - 12, 5, 2), Color("6a6a7a"))
					draw_rect(Rect2(at.x - 1, at.y - 12, 5, 1), Color("a8a8b8"))
					Flame.draw(self, at + Vector2(1.5, -12), _time + ph)
				"banner":
					_banner(at, ph)
				"lantern":
					var flick := 0.8 + 0.2 * sin(_time * 9.0 + ph) * sin(_time * 3.7 + ph * 2.0)
					var sw := round(sin(_time * 1.4 + ph) * 0.8)
					draw_rect(Rect2(at.x, at.y - 17, 3, 17), Pal.INK)
					draw_rect(Rect2(at.x + 1, at.y - 16, 1, 16), Pal.WOOD)
					draw_rect(Rect2(at.x + 1, at.y - 17, 6, 1), Pal.INK)
					var g := Vector2(at.x + 6 + sw, at.y - 10)
					draw_rect(Rect2(g.x, g.y - 6, 1, 3), Pal.INK)
					draw_rect(Rect2(g.x - 3, g.y - 3, 7, 8), Pal.INK)
					draw_rect(Rect2(g.x - 2, g.y - 3, 5, 1), Color("c9a25a"))
					draw_rect(Rect2(g.x - 2, g.y + 3, 5, 1), Color("8a6a30"))
					draw_rect(Rect2(g.x - 2, g.y - 1, 5, 3), Color("ffb84d").lerp(Color("ffe9a8"), flick * 0.6))
					draw_rect(Rect2(g.x, g.y - 1, 1, 3), Color(1, 1, 0.9, flick))


	## A heraldic wall banner: an iron rod with gold finials, cloth that ripples, gold trim, a pointed
	## tail with a tassel, and one of four emblems (tower, key, branch fork, star) stitched in gold.
	func _banner(at: Vector2, ph: float) -> void:
		var kind := int(ph * 10.0) % 4
		var col: Color = [Pal.RUST, Pal.NAVY, Color("6a4fc4"), Pal.MOSS_DARK][kind]
		var gold := Color("e0b15a")
		var gold_l := Color("ffd76a")
		var sway := round(sin(_time * 1.6 + ph) * 1.0)
		# Rod and finials.
		draw_rect(Rect2(at.x - 3, at.y - 2, 16, 3), Pal.INK)
		draw_rect(Rect2(at.x - 2, at.y - 1, 14, 1), Color("3a3a48"))
		for fx in [at.x - 4, at.x + 12]:
			draw_rect(Rect2(fx, at.y - 2, 3, 3), Pal.INK)
			draw_rect(Rect2(fx + 1, at.y - 1, 1, 1), gold_l)
		# Cloth: 12 wide, 18 tall, then a point; each column shaded by the fold passing over it.
		var w := 12
		for cx in w:
			var fold := sin(_time * 2.4 + ph + cx * 0.6)
			var cc := col.lightened(0.16 * fold) if fold > 0.0 else col.darkened(-0.22 * fold)
			var tail := 4 - absi(cx - 5) if cx <= 5 else 4 - absi(cx - 6)
			var hgt := 18 + maxi(0, tail)
			var off: float = sway * (float(cx) / w)
			draw_rect(Rect2(at.x + cx - 1, at.y, 1, hgt + 1 + off), Pal.INK)
			draw_rect(Rect2(at.x + cx - 1, at.y + 1, 1, hgt - 1 + off), cc)
			# Gold edge stitching down both sides and along the point.
			if cx == 1 or cx == w - 2:
				draw_rect(Rect2(at.x + cx - 1, at.y + 2, 1, hgt - 3 + off), Color(gold, 0.85))
			draw_rect(Rect2(at.x + cx - 1, at.y + hgt - 2 + off, 1, 1), Color(gold, 0.85))
		draw_rect(Rect2(at.x - 2, at.y + 1, 1, 18), Pal.INK)
		draw_rect(Rect2(at.x + w - 1, at.y + 1, 1, 18), Pal.INK)
		draw_rect(Rect2(at.x, at.y + 1, w - 2, 1), col.darkened(0.35))
		# Tassel under the point.
		var tp := Vector2(at.x + 5 + sway, at.y + 23)
		draw_rect(Rect2(tp.x - 1, tp.y, 3, 4), Pal.INK)
		draw_rect(Rect2(tp.x, tp.y, 1, 3), gold)
		# Emblem.
		var e := Vector2(at.x + 2, at.y + 5)
		var ec := gold_l
		match kind:
			0:
				# Tower.
				draw_rect(Rect2(e.x + 1, e.y + 2, 5, 6), ec)
				for i in 3:
					draw_rect(Rect2(e.x + 1 + i * 2, e.y, 1, 2), ec)
				draw_rect(Rect2(e.x + 3, e.y + 5, 1, 3), col.darkened(0.3))
			1:
				# Key.
				draw_rect(Rect2(e.x + 1, e.y, 4, 4), ec)
				draw_rect(Rect2(e.x + 2, e.y + 1, 2, 2), col)
				draw_rect(Rect2(e.x + 2, e.y + 4, 2, 5), ec)
				draw_rect(Rect2(e.x + 4, e.y + 6, 2, 1), ec)
				draw_rect(Rect2(e.x + 4, e.y + 8, 1, 1), ec)
			2:
				# A branch fork, git's own sigil.
				draw_rect(Rect2(e.x + 1, e.y, 1, 9), ec)
				draw_rect(Rect2(e.x + 2, e.y + 5, 1, 1), ec)
				draw_rect(Rect2(e.x + 3, e.y + 4, 1, 1), ec)
				draw_rect(Rect2(e.x + 4, e.y + 2, 1, 2), ec)
				for n in [Vector2(e.x + 1, e.y), Vector2(e.x + 1, e.y + 8), Vector2(e.x + 4, e.y + 1)]:
					draw_rect(Rect2(n - Vector2(1, 1), Vector2(3, 3)), ec)
			3:
				# Star.
				draw_rect(Rect2(e.x + 3, e.y, 1, 9), ec)
				draw_rect(Rect2(e.x, e.y + 3, 7, 1), ec)
				draw_rect(Rect2(e.x + 2, e.y + 2, 3, 3), ec)
				draw_rect(Rect2(e.x + 1, e.y + 6, 1, 2), ec)
				draw_rect(Rect2(e.x + 5, e.y + 6, 1, 2), ec)
		draw_rect(Rect2(e.x + 1, e.y, 1, 1), Color("fff2c0"))

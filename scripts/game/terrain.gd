class_name Terrain
extends Node2D

## The solid stone islands of a level, drawn once: mossy tops, brick faces, darker as they sink.

var islands: Array[Rect2] = []
var _props: PropLayer


## avoid: world x positions (with the island tops they sit on) that props keep clear of, such
## as files, posts and the goal house.
func setup(rects: Array[Rect2], avoid: Array = []) -> void:
	islands = rects
	_props = PropLayer.new()
	_props.place(rects, avoid)
	add_child(_props)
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


## Cool stone: warm brown at the lit top shading to royal violet in the depths.
const STONE_BASE := Color("2c2533")
const BRICK_TOP := Color("40363f")
const BRICK_DEEP := Color("1d1829")
const MORTAR_TOP := Color("1f1822")
const MORTAR_DEEP := Color("0e0b16")


func _draw() -> void:
	for r in islands:
		_draw_island(r)


func _draw_island(r: Rect2) -> void:
	draw_rect(r.grow(1), Pal.INK)
	draw_rect(r, STONE_BASE)
	# Bricks: rows of 8px, staggered, darkening with depth into cool violet shadow.
	var row := 0
	var y := r.position.y + 5
	while y < r.end.y:
		var depth := clampf((y - r.position.y) / 90.0, 0.0, 1.0)
		var face := BRICK_TOP.lerp(BRICK_DEEP, depth)
		var line := MORTAR_TOP.lerp(MORTAR_DEEP, depth)
		var h := minf(8.0, r.end.y - y)
		draw_rect(Rect2(r.position.x, y, r.size.x, h), face)
		draw_rect(Rect2(r.position.x, y, r.size.x, 1), line)
		# Each brick's lower edge in shadow, so the courses read as bevelled blocks.
		if h >= 6.0:
			draw_rect(Rect2(r.position.x, y + h - 1, r.size.x, 1), face.darkened(0.18))
		var x := r.position.x + (8.0 if row % 2 == 0 else 0.0)
		while x < r.end.x:
			draw_rect(Rect2(x, y, 1, h), line)
			x += 16
		# A highlight on each brick's top-left.
		x = r.position.x + (8.0 if row % 2 == 0 else 0.0) + 1
		while x < r.end.x - 2:
			draw_rect(Rect2(x, y + 1, 3, 1), Color(face.lightened(0.12), 1.0 - depth))
			x += 16
		# Per-brick character: a tint, now and then a crack, a moss patch or a carved rune.
		x = r.position.x + (8.0 if row % 2 == 0 else 0.0) - 16.0
		var bi := 0
		while x < r.end.x:
			var bx0 := maxf(x + 1.0, r.position.x + 1.0)
			var bx1 := minf(x + 16.0, r.end.x - 1.0)
			if bx1 - bx0 >= 4.0 and h >= 6.0:
				var hsh := absi(int(x) * 73856093 ^ int(y) * 19349663) % 97
				if hsh % 3 == 0:
					draw_rect(Rect2(bx0, y + 1, bx1 - bx0, h - 1), Color(face.darkened(0.08), 0.8))
				elif hsh % 5 == 0:
					draw_rect(Rect2(bx0, y + 1, bx1 - bx0, h - 1), Color(face.lightened(0.06), 0.7))
				if hsh % 11 == 0 and bx1 - bx0 >= 10.0:
					var cx := bx0 + 4.0
					draw_rect(Rect2(cx, y + 2, 1, 2), line)
					draw_rect(Rect2(cx + 1, y + 4, 1, 1), line)
					draw_rect(Rect2(cx + 2, y + 5, 1, 2), line)
				elif hsh % 13 == 0 and depth < 0.6:
					draw_rect(Rect2(bx0, y + 1, 4, 2), Color(Pal.MOSS_DARK, 0.85))
					draw_rect(Rect2(bx0, y + 3, 2, 1), Color(Pal.MOSS_DARK, 0.6))
				elif hsh % 29 == 0 and bx1 - bx0 >= 10.0 and depth > 0.15:
					# A faint carved rune that glows like the build beams.
					var rc := Color(Pal.TEAL, 0.5)
					var mx := floorf((bx0 + bx1) * 0.5)
					draw_rect(Rect2(mx, y + 2, 1, 5), rc)
					draw_rect(Rect2(mx - 2, y + 3, 2, 1), rc)
					draw_rect(Rect2(mx + 1, y + 5, 2, 1), rc)
			x += 16.0
			bi += 1
		y += 8
		row += 1
	# Hanging roots under the moss line.
	var rx := r.position.x + 7.0
	var ri := 0
	while rx < r.end.x - 4.0:
		var rlen := 4 + (ri * 5) % 9
		if ri % 2 == 0:
			draw_rect(Rect2(rx, r.position.y + 9, 1, rlen), Color(Pal.SOIL, 0.9))
			draw_rect(Rect2(rx + 1, r.position.y + 9 + rlen - 2, 1, 2), Color(Pal.MOSS_DARK, 0.9))
		rx += 13.0 + float(ri % 3) * 4.0
		ri += 1
	# Mossy top.
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 5), Pal.MOSS_DARK)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 3), Pal.MOSS)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), Pal.LEAF)
	var x2 := r.position.x + 3
	var i := 0
	while x2 < r.end.x - 2:
		var drip := 1 + (i * 7 % 3)
		draw_rect(Rect2(x2, r.position.y + 5, 2, drip), Pal.MOSS_DARK)
		if i % 3 == 0:
			draw_rect(Rect2(x2 + 1, r.position.y - 2, 1, 2), Pal.LEAF)
		x2 += 6 + (i % 2) * 3
		i += 1
	# A stone lip under the moss, lit from the top-left.
	draw_rect(Rect2(r.position.x, r.position.y + 7, r.size.x, 1), Pal.STONE_TOP)
	draw_rect(Rect2(r.position.x, r.position.y + 8, r.size.x, 1), Pal.INK)
	# Ink edges on the sides, a lit left edge, and rounded top corners.
	draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), Pal.SOIL)
	draw_rect(Rect2(r.position.x + 1, r.position.y + 9, 1, 24), Color(Pal.STONE_LIGHT, 0.6))
	draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), Pal.VOID)
	draw_rect(Rect2(r.end.x - 2, r.position.y + 9, 1, r.size.y - 9), Color(Pal.VOID, 0.6))
	for cx in [r.position.x - 1, r.end.x]:
		draw_rect(Rect2(cx, r.position.y - 1, 1, 1), Color(0, 0, 0, 0))
	draw_rect(Rect2(r.position.x - 1, r.position.y - 1, 2, 1), Pal.INK)
	draw_rect(Rect2(r.end.x - 1, r.position.y - 1, 2, 1), Pal.INK)
	draw_rect(Rect2(r.position.x, r.position.y, 1, 1), Pal.INK)
	draw_rect(Rect2(r.end.x - 1, r.position.y, 1, 1), Pal.INK)


## Small things on the island tops: grass that sways, bushes, crates, mushrooms, and lanterns
## that flicker. Redrawn every few frames, like Pixelbound's animated layer.
class PropLayer:
	extends Node2D

	var _props: Array = []  # [kind, pos, seed]
	var _time := 0.0
	var _tick := 0

	func place(rects: Array[Rect2], avoid: Array) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		for r in rects:
			var x := r.position.x + 10
			while x < r.end.x - 14:
				var ok := true
				for a in avoid:
					var ax: float = a.x
					var reach: float = a.z if a is Vector3 else 14.0
					if absf(a.y - r.position.y) < 24.0 and x > ax - reach and x < ax + reach:
						ok = false
						break
				var roll := rng.randf()
				if ok:
					var kind := ""
					if roll < 0.32:
						kind = "grass"
					elif roll < 0.44:
						kind = "bush"
					elif roll < 0.52:
						kind = "mushroom"
					elif roll < 0.6:
						kind = "torch" if rng.randf() < 0.6 else "lantern"
					elif roll < 0.66:
						kind = "crate"
					elif roll < 0.72:
						kind = "rock"
					if kind != "":
						_props.append([kind, Vector2(round(x), r.position.y), rng.randf() * TAU])
				x += rng.randf_range(12.0, 22.0)
			# Banners hang on tall walls, one every so often.
			if r.size.y > 40.0 and r.size.x >= 64.0:
				var bx := r.position.x + 14.0
				while bx < r.end.x - 20.0:
					_props.append(["banner", Vector2(round(bx), r.position.y + 12), rng.randf() * TAU])
					bx += rng.randf_range(70.0, 120.0)

	func _process(delta: float) -> void:
		_time += delta
		_tick += 1
		if _tick % 4 == 0:
			queue_redraw()

	func _draw() -> void:
		for p in _props:
			var at: Vector2 = p[1]
			var ph: float = p[2]
			match p[0]:
				"grass":
					var sway := round(sin(_time * 2.0 + ph) * 1.0)
					draw_rect(Rect2(at.x, at.y - 3, 1, 3), Pal.LEAF)
					draw_rect(Rect2(at.x + 2 + sway, at.y - 5, 1, 2), Pal.LEAF)
					draw_rect(Rect2(at.x + 2, at.y - 3, 1, 3), Pal.MOSS)
					draw_rect(Rect2(at.x + 4, at.y - 2, 1, 2), Pal.LEAF)
				"bush":
					var sway := round(sin(_time * 1.5 + ph) * 0.6)
					draw_rect(Rect2(at.x - 1 + sway, at.y - 7, 11, 7), Pal.INK)
					draw_rect(Rect2(at.x + sway, at.y - 6, 9, 6), Pal.MOSS_DARK)
					draw_rect(Rect2(at.x + 1 + sway, at.y - 6, 6, 3), Pal.MOSS)
					draw_rect(Rect2(at.x + 2 + sway, at.y - 6, 2, 1), Pal.LEAF)
					if int(ph * 10.0) % 3 == 0:
						draw_rect(Rect2(at.x + 6 + sway, at.y - 4, 1, 1), Pal.RED)
				"mushroom":
					draw_rect(Rect2(at.x, at.y - 5, 5, 3), Pal.INK)
					draw_rect(Rect2(at.x + 1, at.y - 5, 3, 2), Pal.RUST)
					draw_rect(Rect2(at.x + 2, at.y - 5, 1, 1), Pal.PAPER)
					draw_rect(Rect2(at.x + 2, at.y - 2, 1, 2), Pal.PAPER_SHADE)
					draw_rect(Rect2(at.x + 5, at.y - 3, 3, 2), Pal.INK)
					draw_rect(Rect2(at.x + 6, at.y - 3, 1, 1), Pal.RUST)
					draw_rect(Rect2(at.x + 6, at.y - 1, 1, 1), Pal.PAPER_SHADE)
				"crate":
					draw_rect(Rect2(at.x - 1, at.y - 9, 10, 9), Pal.INK)
					draw_rect(Rect2(at.x, at.y - 8, 8, 8), Pal.WOOD)
					draw_rect(Rect2(at.x, at.y - 8, 8, 1), Pal.GOLD)
					draw_rect(Rect2(at.x, at.y - 5, 8, 1), Pal.WOOD_DARK)
					draw_rect(Rect2(at.x + 3, at.y - 8, 1, 8), Pal.WOOD_DARK)
				"rock":
					draw_rect(Rect2(at.x, at.y - 3, 6, 3), Pal.INK)
					draw_rect(Rect2(at.x + 1, at.y - 3, 4, 2), Pal.STONE_LIGHT)
					draw_rect(Rect2(at.x + 1, at.y - 3, 2, 1), Pal.STONE_TOP)
				"torch":
					var fl := sin(_time * 11.0 + ph) * 0.5 + sin(_time * 7.3 + ph * 3.0) * 0.5
					draw_rect(Rect2(at.x, at.y - 10, 3, 10), Pal.INK)
					draw_rect(Rect2(at.x + 1, at.y - 10, 1, 10), Pal.WOOD_DARK)
					draw_rect(Rect2(at.x - 1, at.y - 12, 5, 3), Pal.INK)
					draw_rect(Rect2(at.x, at.y - 12, 3, 2), Pal.STONE_LIGHT)
					var fh: float = 5.0 + round(fl * 1.5)
					draw_rect(Rect2(at.x - 6, at.y - 22, 15, 14), Color(Pal.ORANGE, 0.07 + 0.03 * fl))
					draw_rect(Rect2(at.x - 3, at.y - 18, 9, 8), Color(Pal.ORANGE, 0.12))
					draw_rect(Rect2(at.x, at.y - 12 - fh, 3, fh), Pal.ORANGE)
					draw_rect(Rect2(at.x + 1, at.y - 12 - fh + 1, 1, fh - 2), Pal.YELLOW)
					if fl > 0.6:
						draw_rect(Rect2(at.x + 1, at.y - 14 - fh, 1, 1), Pal.YELLOW)
				"banner":
					_banner(at, ph)
				"lantern":
					var flick := 0.75 + 0.25 * sin(_time * 9.0 + ph) * sin(_time * 3.7 + ph * 2.0)
					draw_rect(Rect2(at.x + 1, at.y - 14, 1, 14), Pal.INK)
					draw_rect(Rect2(at.x + 1, at.y - 14, 5, 1), Pal.INK)
					var glow := Vector2(at.x + 5, at.y - 10)
					draw_rect(Rect2(glow - Vector2(5, 5), Vector2(11, 11)), Color(Pal.GOLD, 0.08 * flick))
					draw_rect(Rect2(glow - Vector2(3, 3), Vector2(7, 7)), Color(Pal.GOLD, 0.14 * flick))
					draw_rect(Rect2(glow - Vector2(2, 2), Vector2(5, 5)), Pal.INK)
					draw_rect(Rect2(glow - Vector2(1, 1), Vector2(3, 3)), Color(Pal.YELLOW, flick))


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

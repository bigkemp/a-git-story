class_name CodePiece
extends StaticBody2D

## A stretch of path made of code blocks that a git command builds. Before it is built it shows as
## a faint dotted outline with a "?" so the player can see where something is missing. Building
## pops the blocks in one by one, left to right, and turns on the collision.

signal block_placed(at: Vector2)

const BLOCK_W := 16.0

var rects: Array[Rect2] = []
var color := Pal.GREEN
var label := ""
var built := false
var style := "bridge"  # "bridge" | "steps" | "cable"
var _blocks: Array = []  # [Rect2, order, first in its span, last in its span]
## Seconds between one block landing and the next; long bridges go faster so none takes too long.
var _gap := 0.06
## The spell flies from the staff first; then the blocks start to land.
const FLIGHT := 0.3
const SLABS: Texture2D = preload("res://assets/world/slab.png")
var _time := 0.0
var _build_start := -1.0
var _shapes: Array[CollisionShape2D] = []
var _glitch := 0.0
## A piece on a branch layer: built once, but solid only while its branch (or file) is checked out.
## Inactive, it shows as a dashed outline in its own colour with `layer_label` on it.
var active := true
var layer_label := ""
## Shown on the ghost instead of "?", e.g. "PR #1: waiting for review". `conflict` keeps it glitching.
var ghost_label := ""
## File bridges hang from chains like a drawbridge, so their height reads as hoisted.
var chained := false
var ghost_color := Color(0, 0, 0, 0)
var conflict := false
## The hero, so a plaque over the deck can step out from behind them.
var hero: Node2D


func setup(piece_rects: Array[Rect2], piece_color: Color, piece_style: String = "bridge") -> void:
	rects = piece_rects
	color = piece_color
	style = piece_style
	collision_layer = 1
	collision_mask = 0
	for r in rects:
		var shape := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = r.size
		shape.shape = rs
		shape.position = r.get_center()
		shape.disabled = true
		if style == "bridge" or style == "cable":
			shape.one_way_collision = false
		add_child(shape)
		_shapes.append(shape)
	# Split each rect into 16px blocks for the build animation.
	var i := 0
	for r in rects:
		var x := r.position.x
		while x < r.end.x - 0.5:
			var w := minf(BLOCK_W, r.end.x - x)
			if style == "steps" and not _is_gate(r):
				w = r.size.x   # each step is one stone
			_blocks.append([Rect2(x, r.position.y, w, r.size.y), i, x == r.position.x, x + w >= r.end.x - 0.5])
			x += w
			i += 1
	_gap = minf(0.06, 0.7 / maxf(1.0, i))


func build(text: String, piece_color: Color = Color(0, 0, 0, 0)) -> void:
	if built:
		return
	built = true
	label = text
	if piece_color.a > 0.0:
		color = piece_color
	_build_start = _time
	_sync_shapes()


func set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	if built and on:
		_build_start = _time
	_sync_shapes()


func _sync_shapes() -> void:
	for s in _shapes:
		s.set_deferred("disabled", not (built and active))


func glitch() -> void:
	_glitch = 0.8


func _process(delta: float) -> void:
	_time += delta
	if _glitch > 0.0:
		_glitch -= delta
	if built and active and _build_start >= 0.0:
		# Emit a spark/sound as each block lands.
		for b in _blocks:
			var t: float = _time - _build_start - FLIGHT - b[1] * _gap
			if t >= 0.12 and t - delta < 0.12:
				block_placed.emit(b[0].get_center())
				Sfx.play("block", 1.0 + b[1] * 0.04)
	queue_redraw()


func _draw() -> void:
	if not built:
		_draw_ghost()
		return
	if not active:
		_draw_layer_ghost()
		return
	for b in _blocks:
		var r: Rect2 = b[0]
		var t: float = _time - _build_start - FLIGHT - b[1] * _gap
		if t < 0.0 and t > -FLIGHT:
			_comet(r, b[1], 1.0 + t / FLIGHT)
		if t < -0.18:
			continue
		if t < 0.0:
			# Summoning: a rune square glows where the block will land.
			var a := 1.0 - (-t / 0.18)
			_rune(r, Color(color, a))
			continue
		# A beam of light from above, the block dropping down it and settling with a bounce.
		if t < 0.35:
			var beam := 1.0 - t / 0.35
			draw_rect(Rect2(r.position.x + 1, r.position.y - 40, r.size.x - 2, 40), Color(Pal.light(color, 0.5), 0.18 * beam))
			draw_rect(Rect2(r.position.x + r.size.x * 0.5 - 1, r.position.y - 40, 2, 40), Color(Pal.WHITE, 0.25 * beam))
		var k := clampf(t / 0.14, 0.0, 1.0)
		var drop := -16.0 * (1.0 - k) * (1.0 - k)
		if t > 0.14 and t < 0.24:
			drop = sin((t - 0.14) / 0.1 * PI) * 1.5
		var rr := Rect2(r.position + Vector2(0, round(drop)), r.size)
		_draw_block(rr, b[1], t, b[2], b[3])
		if t > 0.12 and t < 0.6:
			# Sparks rise off the fresh stone.
			var u := (t - 0.12) / 0.48
			for i in 3:
				var sx := r.position.x + 2 + fposmod(i * 7.0 + b[1] * 3.0, maxf(1.0, r.size.x - 4))
				draw_rect(Rect2(sx, r.position.y - 2 - u * (8 + i * 4), 1, 1), Color(Pal.light(color, 0.6), 1.0 - u))
	if label != "":
		var top := rects[0].position.y
		for r in rects:
			top = minf(top, r.position.y)
		var cx := (rects[0].position.x + rects[rects.size() - 1].end.x) * 0.5
		var text := _fit_label(label) if chained else label
		var w := PixelFont.width(text)
		var pos := Vector2(round(cx - w * 0.5), top - 14)
		if style == "steps":
			pos = Vector2(rects[0].position.x, rects[0].end.y + 4)
		elif chained:
			# A file's bridge wears its plaque under the deck, clear of the hero and the scrolls.
			pos.y = rects[0].end.y + 5
		# Keep the whole label on screen, sliding it along its bridge.
		# The view in this piece's own coordinates (pieces can sit under a moved parent).
		var vw := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
		var local := get_global_transform().affine_inverse()
		var view := Rect2(local * vw.position, Vector2.ZERO).expand(local * vw.end)
		var span := Rect2(rects[0].position, Vector2(rects[rects.size() - 1].end.x - rects[0].position.x, 8))
		if span.position.x < view.end.x and span.end.x > view.position.x:
			# Slide within both the screen and the bridge itself; the brass frame reaches 6 px out.
			var lo := maxf(view.position.x + 7.0, span.position.x - w * 0.5)
			var hi := minf(view.end.x - w - 7.0, span.end.x - w * 0.5)
			if lo <= hi:
				pos.x = round(clampf(pos.x, lo, hi))
			else:
				# Wider than the close-up view: at least its first words stay readable.
				pos.x = round(view.position.x + 7.0)
		if not chained and style != "steps" and is_instance_valid(hero):
			# The hero standing on the deck hid the words: the plaque rises over their head instead.
			var hp: Vector2 = get_global_transform().affine_inverse() * hero.global_position
			var hr := Rect2(hp.x - 9.0, hp.y - 34.0, 18.0, 34.0)
			if hr.intersects(Rect2(pos.x - 7.0, pos.y - 3.0, w + 14.0, 13.0)):
				var lift := 16.0
				var lv := hero.get_parent()
				if lv != null and lv.has_method("show_terminal_prompt") and lv.show_terminal_prompt():
					lift += 22.0   # and over the TAP >_ slate floating above the hero
				pos.y = minf(pos.y, round(hr.position.y - lift))
		var k2 := clampf((_time - _build_start - FLIGHT - 0.3) / 0.3, 0.0, 1.0)
		if chained and k2 > 0.0:
			_draw_chains(k2)
		if k2 > 0.0:
			_plaque(pos, w, text, color, k2)


## A brass plaque with rivets for a label: dark bronze face, gold rim, the text in its colour.
func _plaque(pos: Vector2, w: float, text: String, c: Color, a: float) -> void:
	var r := Rect2(pos - Vector2(5, 3), Vector2(w + 10, 13))
	draw_rect(Rect2(r.position + Vector2(0, 2), r.size), Color(Pal.INK, 0.6 * a))
	draw_rect(r.grow(1), Color(Pal.INK, a))
	draw_rect(r, Color(Color("8a6a30"), a))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(Color("f0d080"), a))
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color(Color("5a3e18"), a))
	var face := r.grow(-2)
	draw_rect(face, Color(Color("241a12"), 0.95 * a))
	draw_rect(Rect2(face.position, Vector2(face.size.x, 1)), Color(Color("120c08"), a))
	for rv in [Vector2(r.position.x + 1, r.position.y + 5), Vector2(r.end.x - 2, r.position.y + 5)]:
		draw_rect(Rect2(rv, Vector2(1, 2)), Color(Color("f0d080"), a))
	PixelFont.draw(self, pos, text, Color(c.lightened(0.15), a))


## Iron chains from both ends of the span up to rings above, swaying a touch, like a drawbridge.
func _draw_chains(a: float) -> void:
	var first: Rect2 = rects[0]
	var last: Rect2 = rects[rects.size() - 1]
	var lift := 46.0
	for end in [[Vector2(first.position.x + 2, first.position.y), -1.0], [Vector2(last.end.x - 3, last.position.y), 1.0]]:
		var base: Vector2 = end[0]
		var side: float = end[1]
		var ring := base + Vector2(side * 10.0, -lift)
		var n := 12
		for i in n:
			var t := float(i) / n
			var p := base.lerp(ring, t) + Vector2(sin(_time * 1.5 + i * 0.4) * 0.6 * sin(t * PI), 0)
			var link := Rect2(p.round() - Vector2(1, 1), Vector2(3, 3) if i % 2 == 0 else Vector2(2, 3))
			draw_rect(link.grow(1), Color(Pal.INK, 0.8 * a))
			draw_rect(link, Color(Color("6a6a78") if i % 2 == 0 else Color("4a4a58"), a))
			if i % 2 == 0:
				draw_rect(Rect2(link.position, Vector2(1, 1)), Color(Color("a8a8b8"), a))
		# The anchor ring with a soft rune glow.
		draw_rect(Rect2(ring.round() - Vector2(3, 3), Vector2(7, 7)), Color(Color("38bdf8"), 0.15 * a * (0.7 + 0.3 * sin(_time * 3.0))))
		draw_rect(Rect2(ring.round() - Vector2(2, 2), Vector2(5, 5)), Color(Pal.INK, a))
		draw_rect(Rect2(ring.round() - Vector2(1, 1), Vector2(3, 3)), Color(Color("8a8a98"), a))
		draw_rect(Rect2(ring.round(), Vector2(1, 1)), Color(Pal.INK, a))


## A platform not cast yet: a faint glassy slab of light with rune brackets on its corners,
## a spark running along its top edge and motes drifting up off it.
func _spectral(r: Rect2, c: Color) -> void:
	r.position = r.position.round()
	var a := c.a
	c = c.lightened(0.25)
	draw_rect(r, Color(0.05, 0.04, 0.1, 0.35))
	draw_rect(r, Color(c, a * 0.22))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(c, minf(1.0, a * 1.2)))
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color(c, a * 0.25))
	# Faint block seams every 16 px so it reads as stones waiting to be summoned.
	var x := r.position.x + 16
	while x < r.end.x - 1:
		draw_rect(Rect2(x, r.position.y + 2, 1, maxf(1.0, r.size.y - 3)), Color(c, a * 0.22))
		x += 16
	# Corner brackets.
	var l := minf(4.0, r.size.x * 0.25)
	var hh := minf(3.0, r.size.y)
	for corner in [[r.position, 1.0, 1.0], [Vector2(r.end.x - 1, r.position.y), -1.0, 1.0], [Vector2(r.position.x, r.end.y - 1), 1.0, -1.0], [Vector2(r.end.x - 1, r.end.y - 1), -1.0, -1.0]]:
		var p: Vector2 = corner[0]
		var sx: float = corner[1]
		var sy: float = corner[2]
		draw_rect(Rect2(p.x if sx > 0 else p.x - l + 1, p.y, l, 1), Color(c, minf(1.0, a * 1.6)))
		draw_rect(Rect2(p.x, p.y if sy > 0 else p.y - hh + 1, 1, hh), Color(c, minf(1.0, a * 1.6)))
	# A spark running along the top edge.
	var sp := r.position.x + fmod(_time * 40.0 + r.position.x, r.size.x)
	draw_rect(Rect2(sp, r.position.y - 1, 3, 1), Color(c.lightened(0.4), minf(1.0, a * 1.8)))
	draw_rect(Rect2(sp + 1, r.position.y, 1, 1), Color(1, 1, 1, minf(1.0, a * 1.5)))
	# Motes drifting up.
	for i in 3:
		var t := fmod(_time * 0.5 + i * 0.33 + r.position.x * 0.01, 1.0)
		var mx := r.position.x + fmod(r.size.x * (0.2 + i * 0.3) + sin(_time + i) * 3.0, r.size.x)
		draw_rect(Rect2(round(mx), round(r.position.y - 2 - t * 10.0), 1, 1), Color(c.lightened(0.3), a * (1.0 - t)))


## Tall thin pieces are gates (walls that bar the way), not platforms.
func _is_gate(r: Rect2) -> bool:
	return r.size.y >= r.size.x * 2.5


## An iron portcullis with stone jambs and a rune lintel in the piece's colour; a = how solid.
func _draw_gate(r: Rect2, a: float) -> void:
	var iron := Color("3a3a48")
	var iron_l := Color("6a6a7a")
	# Stone jambs either side and a lintel stone on top.
	for jx in [r.position.x - 4, r.end.x]:
		draw_rect(Rect2(jx - 1, r.position.y - 1, 6, r.size.y + 1), Color(Pal.INK, minf(1.0, a * 2.0)))
		draw_rect(Rect2(jx, r.position.y, 4, r.size.y), Color(Color("4c4656"), minf(1.0, a * 2.0)))
		for yy in range(int(r.position.y) + 5, int(r.end.y), 7):
			draw_rect(Rect2(jx, yy, 4, 1), Color(Color("3a3442"), minf(1.0, a * 2.0)))
	var lint := Rect2(r.position.x - 6, r.position.y - 6, r.size.x + 12, 6)
	draw_rect(lint.grow(1), Color(Pal.INK, minf(1.0, a * 2.0)))
	draw_rect(lint, Color(Color("5e586a"), minf(1.0, a * 2.0)))
	var glow := 0.6 + 0.4 * sin(_time * 3.0)
	draw_rect(Rect2(lint.get_center().x - 2, lint.position.y + 2, 5, 2), Color(color, glow * minf(1.0, a * 2.0)))
	# Bars and cross rails.
	var x := r.position.x + 1
	while x < r.end.x - 1:
		draw_rect(Rect2(x, r.position.y, 3, r.size.y), Color(Pal.INK, a))
		draw_rect(Rect2(x + 1, r.position.y, 1, r.size.y - 3), Color(iron_l, a))
		# Spiked tips at the bottom.
		draw_rect(Rect2(x + 1, r.end.y - 3, 1, 3), Color(Color("c8c8d8"), a))
		x += 5
	var y := r.position.y + 6
	while y < r.end.y - 6:
		draw_rect(Rect2(r.position.x, y, r.size.x, 2), Color(Pal.INK, a))
		draw_rect(Rect2(r.position.x, y, r.size.x, 1), Color(iron, a))
		y += 12
	# Rune light running down the bars, in the piece's colour.
	var ry := r.position.y + fmod(_time * 30.0, r.size.y)
	draw_rect(Rect2(r.position.x, ry, r.size.x, 2), Color(color, 0.35 * a))


## A glowing rune outline: corners and a sigil in the middle.
func _rune(r: Rect2, c: Color) -> void:
	var l := minf(4.0, r.size.x * 0.3)
	for corner in [r.position, Vector2(r.end.x - l, r.position.y), Vector2(r.position.x, r.end.y - 1), Vector2(r.end.x - l, r.end.y - 1)]:
		draw_rect(Rect2(corner, Vector2(l, 1)), c)
	draw_rect(Rect2(r.position, Vector2(1, minf(4.0, r.size.y))), c)
	draw_rect(Rect2(Vector2(r.end.x - 1, r.position.y), Vector2(1, minf(4.0, r.size.y))), c)
	var m := r.get_center().round()
	draw_rect(Rect2(m - Vector2(1, 0), Vector2(3, 1)), c)
	draw_rect(Rect2(m - Vector2(0, 1), Vector2(1, 3)), c)


## The spell on its way: a spark arcs from the hero's staff to where its block will land.
func _comet(r: Rect2, index: int, k: float) -> void:
	if not is_instance_valid(hero):
		return
	var from := get_global_transform().affine_inverse() * (hero.global_position + Vector2(0, -20))
	var to := r.get_center()
	if from.distance_to(to) > 420.0:
		return
	var up := (from + to) * 0.5 + Vector2(0, -30.0 - 14.0 * (index % 3))
	for j in 9:
		var u := clampf(k - j * 0.035, 0.0, 1.0)
		u = u * u * (3.0 - 2.0 * u)
		var p := from.lerp(up, u).lerp(up.lerp(to, u), u).round()
		var a := 1.0 - j / 9.0
		if j < 3:
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color(color, 0.7 * a))
		draw_rect(Rect2(p, Vector2.ONE), Color(Pal.light(color, 0.7), a))


## An arcane slab: dressed stone with broken rock hanging under it, and an inlay of light in the
## spell's colour that breathes along the bridge.
func _draw_block(r: Rect2, index: int, t: float, first: bool = false, last: bool = false) -> void:
	if _is_gate(r):
		_draw_gate(r, 1.0)
		if t < 0.25:
			draw_rect(r, Color(1, 1, 1, (0.25 - t) * 3.0))
		return
	if style == "cable":
		_draw_rope_span(r, index, t)
		return
	var wave := 0.72 + 0.28 * sin(_time * 2.4 - r.position.x * 0.05)
	if t < 0.8:
		wave = lerpf(1.6, wave, t / 0.8)
	var x := 0.0
	while x < r.size.x:
		var w := minf(8.0, r.size.x - x)
		var tile := (index + int(x / 16.0)) % 4
		if first and x < 8.0:
			tile = 4
		elif last and x + w >= r.size.x - 0.5:
			tile = 5
		var sx := tile * 16.0 + (8.0 if (tile == 5 or (tile != 4 and fmod(x, 16.0) >= 8.0)) else 0.0)
		if tile == 5:
			sx += 8.0 - w
		var at := Vector2(r.position.x + x, r.position.y)
		draw_texture_rect_region(SLABS, Rect2(at, Vector2(w, 20)), Rect2(sx, 0, w, 20))
		draw_texture_rect_region(SLABS, Rect2(at, Vector2(w, 8)), Rect2(sx, 20, w, 8), Color(Pal.light(color, 0.12), minf(1.0, wave)))
		x += w
	# Light spilling up off the inlay.
	draw_rect(Rect2(r.position.x, r.position.y - 1, r.size.x, 1), Color(color, 0.28 * wave))
	draw_rect(Rect2(r.position.x, r.position.y + 1, r.size.x, 2), Color(color, minf(0.9, 0.62 * wave)))
	if t < 0.25:
		draw_rect(r, Color(1, 1, 1, (0.25 - t) * 3.0))


## A rope bridge: wooden planks in the piece's colour, posts at each block, and a sagging rope rail.
func _draw_rope_span(r: Rect2, index: int, t: float) -> void:
	# Weathered boards on two ropes, with the spell's light running between them.
	draw_rect(Rect2(r.position.x, r.position.y + 1, r.size.x, 5), Pal.INK)
	var glow := 0.6 + 0.3 * sin(_time * 2.4 - r.position.x * 0.05)
	var x := r.position.x
	var pi := int(r.position.x / 4.0)
	while x < r.end.x - 0.5:
		var w := minf(4.0, r.end.x - x)
		var tone: Color = [Color("8d6b4a"), Color("7a5a3c"), Color("9a7852"), Color("6e5036")][posmod(pi * 7, 4)]
		var sag := 1.0 if pi % 5 == 2 else 0.0
		draw_rect(Rect2(x, r.position.y, w - 1.0, 4.0 + sag), tone)
		draw_rect(Rect2(x, r.position.y, w - 1.0, 1), tone.lightened(0.28))
		draw_rect(Rect2(x, r.position.y + 3.0 + sag, w - 1.0, 1), tone.darkened(0.35))
		draw_rect(Rect2(x + w - 1.0, r.position.y + 1, 1, 3), Color(color, glow))
		x += 4.0
		pi += 1
	draw_rect(Rect2(r.position.x, r.position.y + 5, r.size.x, 1), Color(color, 0.55 * glow))
	var top := r.position.y - 11
	var last := index == _blocks.size() - 1
	for px in ([r.position.x, r.end.x - 2] if last else [r.position.x]):
		draw_rect(Rect2(px - 1, top - 1, 4, 13), Pal.INK)
		draw_rect(Rect2(px, top, 2, 11), Pal.WOOD)
		draw_rect(Rect2(px, top, 1, 11), Pal.light(Pal.WOOD, 0.3))
		draw_rect(Rect2(px - 1, top - 2, 4, 2), Pal.GOLD)
	if t < 0.25:
		draw_rect(r, Color(1, 1, 1, (0.25 - t) * 3.0))
	# Rope from this post to the next, sagging in the middle; it follows once the block lands.
	if t < 0.2:
		return
	var w := r.size.x
	for i in int(w):
		var sag := round(sin(PI * float(i) / w) * 3.0)
		draw_rect(Rect2(r.position.x + i, top + 1 + sag, 1, 1), Pal.WOOD_DARK)
		draw_rect(Rect2(r.position.x + i, top + 2 + sag, 1, 1), Pal.INK)
		if i % 5 == 2:
			# Hanger threads down to the deck.
			draw_rect(Rect2(r.position.x + i, top + 3 + sag, 1, r.position.y - top - 3 - sag), Color(Pal.WOOD_DARK, 0.7))


func _draw_layer_ghost() -> void:
	var a := 0.55 + 0.15 * sin(_time * 3.0)
	var c := Color(color, a)
	for r in rects:
		if _is_gate(r):
			# A raised gate: only its frame and a faint shimmer where the bars will drop.
			_draw_gate(r, 0.28 + 0.08 * sin(_time * 3.0))
			continue
		_spectral(r, c)
	if layer_label != "":
		var first := rects[0]
		var last := rects[rects.size() - 1]
		var w := PixelFont.width(layer_label)
		var cx := _on_screen_x((first.position.x + last.end.x) * 0.5, w)
		var top := minf(first.position.y, last.position.y) - 11
		draw_rect(Rect2(round(cx - w * 0.5) - 2, top - 1, w + 4, 9), Color(Pal.INK, 0.6))
		PixelFont.draw_centered(self, cx, top, layer_label, Color(color, a + 0.2))


func _draw_ghost() -> void:
	var a := 0.45 + 0.15 * sin(_time * 3.0)
	var c := Color(Pal.DUSK, a)
	if ghost_color.a > 0.0:
		c = Color(ghost_color, a + 0.1)
	var glitching := _glitch > 0.0 or conflict
	if glitching:
		c = Color(Pal.RED, 0.6 * maxf(_glitch, 0.5) + 0.2) if ghost_color.a == 0.0 or _glitch > 0.0 else Color(ghost_color, 0.8)
	for r in rects:
		var jitter := Vector2(randf_range(-2, 2), 0) if glitching and randf() < 0.5 else Vector2.ZERO
		var rr := Rect2(r.position + jitter, r.size)
		_spectral(rr, c)
	var first := rects[0]
	var last := rects[rects.size() - 1]
	var center := Vector2((first.position.x + last.end.x) * 0.5, minf(first.position.y, last.position.y) - 12)
	if ghost_label != "":
		# Hung under its slab, so it never sits on the hero or the file scrolls on the ledge above;
		# on a narrow phone view "theirs (raise-bridge): 4" shortens to "theirs: 4".
		var text := _fit_label(ghost_label)
		var w := PixelFont.width(text)
		center.x = _on_screen_x(center.x, w)
		var ty := maxf(first.end.y, last.end.y) + 5.0
		_plaque(Vector2(round(center.x - w * 0.5), ty), w, text, Color(c, 1.0), 0.9)
	else:
		PixelFont.draw_outlined(self, Vector2(center.x - 2.0, center.y + 2.0 * sin(_time * 2.0)), "?", Pal.LILAC)


## The label as it fits the view: "theirs (raise-bridge): 4" loses its "(...)" part when the whole
## of it is wider than the view (an upright phone, zoomed in).
func _fit_label(text: String) -> String:
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var cut := text.find(" (")
	var close := text.find(")", cut)
	var room := view.size.x * 0.75
	if PixelFont.width(text) + 40.0 <= room:
		return text
	if cut >= 0 and close >= 0:
		text = text.substr(0, cut) + text.substr(close + 1)
	if PixelFont.width(text) + 40.0 > room and text.contains(": "):
		text = text.substr(0, text.find(": "))
	return text


## A label centred over this piece, slid sideways so all of it stays on screen while any of the
## piece is (narrow phone views cut "theirs (raise-bridge): 4" in half otherwise).
func _on_screen_x(cx: float, w: float) -> float:
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var local := get_global_transform().affine_inverse()
	var l := (local * view.position).x
	var r := (local * view.end).x
	var span_l := rects[0].position.x
	var span_r := rects[rects.size() - 1].end.x
	if span_r < l or span_l > r or w + 10.0 > r - l:
		return cx
	return clampf(cx, l + w * 0.5 + 5.0, r - w * 0.5 - 5.0)

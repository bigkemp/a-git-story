class_name Terrain
extends Node2D

## The solid stone islands of a level, drawn once: mossy tops, brick faces, darker as they sink.

var islands: Array[Rect2] = []


func setup(rects: Array[Rect2]) -> void:
	islands = rects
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


func _draw() -> void:
	for r in islands:
		_draw_island(r)


func _draw_island(r: Rect2) -> void:
	draw_rect(r.grow(1), Pal.INK)
	draw_rect(r, Pal.STONE)
	# Bricks: rows of 8px, staggered, darkening with depth.
	var row := 0
	var y := r.position.y + 5
	while y < r.end.y:
		var depth := clampf((y - r.position.y) / 90.0, 0.0, 1.0)
		var face := Pal.STONE_HI.lerp(Pal.DARK, depth)
		var line := Pal.SOIL.lerp(Pal.VOID, depth)
		var h := minf(8.0, r.end.y - y)
		draw_rect(Rect2(r.position.x, y, r.size.x, h), face)
		draw_rect(Rect2(r.position.x, y, r.size.x, 1), line)
		var x := r.position.x + (8.0 if row % 2 == 0 else 0.0)
		while x < r.end.x:
			draw_rect(Rect2(x, y, 1, h), line)
			x += 16
		# A highlight on each brick's top-left.
		x = r.position.x + (8.0 if row % 2 == 0 else 0.0) + 1
		while x < r.end.x - 2:
			draw_rect(Rect2(x, y + 1, 3, 1), Color(face.lightened(0.12), 1.0 - depth))
			x += 16
		y += 8
		row += 1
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
	# Ink edges on the sides.
	draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), Pal.SOIL)
	draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), Pal.VOID)

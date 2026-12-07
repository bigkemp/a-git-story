class_name Wipe
extends Control

## A page-turn of pixel diamonds between screens: the old screen is gone at once, and the new
## one shows through diamonds that grow from left to right.

const CELL := 16.0
const TIME := 0.45
var _t := 0.0
var color := Pal.INK


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	if _t > TIME + 0.1:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	var cols := int(vp.x / CELL) + 2
	var rows := int(vp.y / CELL) + 2
	for cy in rows:
		for cx in cols:
			# Each diamond shrinks a little later than the one to its left.
			var delay := float(cx) / cols * TIME * 0.6
			var k := clampf((_t - delay) / (TIME * 0.4), 0.0, 1.0)
			var r := CELL * (1.0 - k)
			if r <= 0.5:
				continue
			var c := Vector2(cx * CELL, cy * CELL)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), color)

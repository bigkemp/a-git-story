class_name Gear
extends Object

## What each character carries, drawn beside their sprite so they read at a glance:
## the wizard's staff, Mira's longbow (she scouts ahead) and Sam's forge hammer (he builds).
## feet: where they stand; k: pixel scale (1 in levels, 2 in cutscenes); face: +1 right, -1 left.


static func draw(ci: CanvasItem, who: String, feet: Vector2, k: float, face: int, t: float) -> void:
	match who:
		"MIRA":
			_bow(ci, feet + Vector2(face * 5.0 * k, -9.0 * k), k, face)
		"SAM":
			_hammer(ci, feet + Vector2(face * 6.0 * k, -7.0 * k), k, face, t)


static func _px(ci: CanvasItem, at: Vector2, k: float, x: float, y: float, w: float, h: float, c: Color) -> void:
	ci.draw_rect(Rect2(at + Vector2(x, y) * k, Vector2(w, h) * k), c)


static func _bow(ci: CanvasItem, at: Vector2, k: float, face: int) -> void:
	# A curved wooden bow with a taut string, held upright.
	var f := float(face)
	for i in 9:
		var y := -4.0 + i
		var bend := 2.0 - absf(y) * 0.5
		_px(ci, at, k, f * bend - 0.5, y, 1, 1, Pal.INK if i in [0, 8] else Pal.WOOD)
	_px(ci, at, k, f * 2.0 - 0.5, -1, 1, 3, Pal.WOOD_DARK)
	ci.draw_line(at + Vector2(-0.0, -4.0 * k), at + Vector2(0, 4.0 * k), Color(Pal.PAPER, 0.8), 1.0)


static func _hammer(ci: CanvasItem, at: Vector2, k: float, face: int, t: float) -> void:
	# A short-handled forge hammer, head glinting.
	var f := float(face)
	_px(ci, at, k, -0.5, -2, 1, 7, Pal.WOOD)
	_px(ci, at, k, -2.5, -4, 5, 3, Pal.INK)
	_px(ci, at, k, -2.0, -3.5, 4, 2, Pal.STONE_LIGHT)
	if fmod(t, 3.0) < 0.2:
		_px(ci, at, k, f * 1.0, -4, 1, 1, Pal.WHITE)

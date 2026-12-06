class_name Fx
extends Node2D

## Square pixel sparks that pop, fall and fade.

var _parts: Array = []  # [pos, vel, life, color]


func _ready() -> void:
	z_index = 10


func burst(at: Vector2, color: Color, count: int = 8) -> void:
	for i in count:
		var a := randf_range(-PI, 0.0)
		var v := Vector2(cos(a), sin(a)) * randf_range(30.0, 90.0)
		_parts.append([at, v, randf_range(0.35, 0.8), color if i % 3 else Pal.WHITE])


func _process(delta: float) -> void:
	for p in _parts:
		p[1].y += 220.0 * delta
		p[0] += p[1] * delta
		p[2] -= delta
	_parts = _parts.filter(func(p): return p[2] > 0.0)
	queue_redraw()


func _draw() -> void:
	for p in _parts:
		var s := 2.0 if p[2] > 0.3 else 1.0
		draw_rect(Rect2(p[0].round(), Vector2(s, s)), p[3])

class_name Fx
extends Node2D

## Square pixel sparks that pop, fall and fade, and soft dust puffs that drift and shrink.

var _parts: Array = []  # [pos, vel, life, color]
var _puffs: Array = []  # [pos, vel, life, max_life, size]


func _ready() -> void:
	z_index = 10


func burst(at: Vector2, color: Color, count: int = 8) -> void:
	for i in count:
		var a := randf_range(-PI, 0.0)
		var v := Vector2(cos(a), sin(a)) * randf_range(30.0, 90.0)
		_parts.append([at, v, randf_range(0.35, 0.8), color if i % 3 else Pal.WHITE])


## Dust at someone's feet. dir < 0 or > 0 kicks it backwards; 0 spreads it both ways.
func dust(at: Vector2, count: int = 3, dir: float = 0.0, strength: float = 1.0) -> void:
	for i in count:
		var side := dir if dir != 0.0 else (-1.0 if i % 2 == 0 else 1.0)
		var v := Vector2(side * randf_range(12.0, 34.0) * strength, randf_range(-14.0, -4.0))
		var life := randf_range(0.25, 0.45)
		_puffs.append([at + Vector2(randf_range(-2, 2), -1), v, life, life, randf_range(2.0, 4.0)])


func _process(delta: float) -> void:
	for p in _parts:
		p[1].y += 220.0 * delta
		p[0] += p[1] * delta
		p[2] -= delta
	_parts = _parts.filter(func(p): return p[2] > 0.0)
	for p in _puffs:
		p[1] *= 1.0 - 4.0 * delta
		p[0] += p[1] * delta
		p[2] -= delta
	_puffs = _puffs.filter(func(p): return p[2] > 0.0)
	queue_redraw()


func _draw() -> void:
	for p in _puffs:
		var k: float = p[2] / p[3]
		var s := maxf(1.0, round(p[4] * (0.4 + 0.6 * k)))
		draw_rect(Rect2((p[0] - Vector2(s, s) * 0.5).round(), Vector2(s, s)), Color(Pal.PAPER_SHADE, 0.25 + 0.45 * k))
	for p in _parts:
		var s := 2.0 if p[2] > 0.3 else 1.0
		draw_rect(Rect2(p[0].round(), Vector2(s, s)), p[3])

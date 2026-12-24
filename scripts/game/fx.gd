class_name Fx
extends Node2D

## Everything a spell throws into the air: sparks that pop and fall, dust, shockwave rings, a circle
## of runes under the caster, and streamers for a win. Light is drawn on an additive layer.

var lights: LightField
var _parts: Array = []  # [pos, vel, life, color, floats?]
var _puffs: Array = []  # [pos, vel, life, max_life, size]
var _rings: Array = []  # [pos, colour, radius, life, max_life, flatness]
var _circles: Array = []  # [pos, colour, life, max_life]
var _bits: Array = []   # confetti: [pos, vel, life, colour, spin]
var _air: Node2D


func _ready() -> void:
	z_index = 10
	_air = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_air.material = add
	_air.draw.connect(_draw_air)
	add_child(_air)


func burst(at: Vector2, color: Color, count: int = 8) -> void:
	for i in count:
		var a := randf_range(-PI, 0.0)
		var v := Vector2(cos(a), sin(a)) * randf_range(30.0, 95.0)
		_parts.append([at, v, randf_range(0.35, 0.8), color if i % 3 else Pal.WHITE])
	if lights:
		lights.flash(at, color, 46.0 + count, minf(1.6, 0.5 + count * 0.05), 0.4)


## Dust at someone's feet. dir < 0 or > 0 kicks it backwards; 0 spreads it both ways.
func dust(at: Vector2, count: int = 3, dir: float = 0.0, strength: float = 1.0) -> void:
	for i in count:
		var side := dir if dir != 0.0 else (-1.0 if i % 2 == 0 else 1.0)
		var v := Vector2(side * randf_range(12.0, 38.0) * strength, randf_range(-14.0, -4.0))
		var life := randf_range(0.28, 0.5)
		_puffs.append([at + Vector2(randf_range(-2, 2), -1), v, life, life, randf_range(2.0, 4.5)])


## A ring of light racing outward; flat < 1 lays it on the ground.
func ring(at: Vector2, color: Color, radius: float, life: float = 0.4, flat: float = 1.0) -> void:
	_rings.append([at, color, radius, life, life, flat])


## A spell cast: a circle of runes opens at the wizard's feet, a ring runs along the ground, and
## sparks spiral up into the air.
func cast(at: Vector2, color: Color) -> void:
	for i in 22:
		var a := i * TAU / 22.0
		var v := Vector2(cos(a) * 28.0, -44.0 - (i % 4) * 14.0)
		_parts.append([at + Vector2(cos(a) * 7.0, -8.0 + sin(a) * 3.0), v, randf_range(0.45, 0.85), color if i % 2 else Pal.light(color, 0.6), true])
	_circles.append([at, color, 0.9, 0.9])
	ring(at + Vector2(0, -1), color, 58.0, 0.5, 0.22)
	ring(at + Vector2(0, -16), color, 26.0, 0.32)
	if lights:
		lights.flash(at + Vector2(0, -16), color, 150.0, 2.0, 0.8)


## A win: rings, and streamers in every spell's colour raining around the hero.
func celebrate(at: Vector2) -> void:
	var cols := [Pal.GOLD, Pal.GREEN, Pal.SKY_BLUE, Pal.PURPLE, Pal.ORANGE, Pal.RED]
	for i in 54:
		var a := randf_range(-PI * 0.95, -PI * 0.05)
		_bits.append([at, Vector2(cos(a) * randf_range(30.0, 130.0), sin(a) * randf_range(80.0, 210.0)), randf_range(1.4, 2.6), cols[i % cols.size()], randf() * TAU])
	ring(at, Pal.GOLD, 90.0, 0.6)
	ring(at, Color("fff0c0"), 50.0, 0.4)
	if lights:
		lights.flash(at, Color("ffd070"), 210.0, 2.4, 1.6)


## A fizzled spell: grey smoke rising from the hat.
func fizzle(at: Vector2) -> void:
	for i in 9:
		var life := randf_range(0.45, 0.9)
		_puffs.append([at + Vector2(randf_range(-3, 3), 0), Vector2(randf_range(-10, 10), randf_range(-28, -14)), life, life, randf_range(3.0, 5.5)])
	if lights:
		lights.flash(at, Pal.RED, 70.0, 1.3, 0.35)


func _process(delta: float) -> void:
	for p in _parts:
		# Spell sparks float (they slow down) instead of falling.
		if p.size() > 4:
			p[1] *= 1.0 - 3.0 * delta
		else:
			p[1].y += 220.0 * delta
		p[0] += p[1] * delta
		p[2] -= delta
	_parts = _parts.filter(func(p): return p[2] > 0.0)
	for p in _puffs:
		p[1] *= 1.0 - 4.0 * delta
		p[0] += p[1] * delta
		p[2] -= delta
	_puffs = _puffs.filter(func(p): return p[2] > 0.0)
	for r in _rings:
		r[3] -= delta
	_rings = _rings.filter(func(r): return r[3] > 0.0)
	for c in _circles:
		c[2] -= delta
	_circles = _circles.filter(func(c): return c[2] > 0.0)
	for b in _bits:
		b[1].x *= 1.0 - 1.6 * delta
		b[1].y = minf(b[1].y + 260.0 * delta, 34.0)
		b[0] += (b[1] + Vector2(sin(b[4] + b[2] * 7.0) * 14.0, 0)) * delta
		b[2] -= delta
	_bits = _bits.filter(func(b): return b[2] > 0.0)
	queue_redraw()
	_air.queue_redraw()


func _draw() -> void:
	for p in _puffs:
		var k: float = p[2] / p[3]
		var s := maxf(1.0, round(p[4] * (0.4 + 0.6 * k)))
		var at: Vector2 = (p[0] - Vector2(s, s) * 0.5).round()
		draw_rect(Rect2(at, Vector2(s, s)), Color(Pal.PAPER_SHADE, 0.2 + 0.4 * k))
		if s > 2.0:
			draw_rect(Rect2(at, Vector2(s - 1.0, 1)), Color(Pal.WHITE, 0.2 * k))
	for b in _bits:
		var turn := int(b[4] * 3.0 + b[2] * 9.0) % 3
		var size: Vector2 = [Vector2(2, 1), Vector2(1, 2), Vector2(2, 2)][turn]
		draw_rect(Rect2(b[0].round(), size), Color(b[3] if turn != 2 else (b[3] as Color).lightened(0.3), minf(1.0, b[2] * 2.0)))
	for p in _parts:
		var s := 2.0 if p[2] > 0.3 else 1.0
		draw_rect(Rect2(p[0].round(), Vector2(s, s)), p[3])


func _draw_air() -> void:
	for p in _parts:
		if p[2] > 0.25:
			_air.draw_rect(Rect2(p[0].round() - Vector2(1, 1), Vector2(4, 4)), Color(p[3], 0.22))
	for r in _rings:
		var u: float = 1.0 - r[3] / r[4]
		var rad: float = r[2] * (1.0 - (1.0 - u) * (1.0 - u))
		var a := (1.0 - u)
		var n := int(clampf(rad * 3.0, 16.0, 200.0))
		for i in n:
			var d := Vector2.from_angle(i * TAU / n) * Vector2(1.0, r[5])
			var q: Vector2 = (r[0] + d * rad).round()
			_air.draw_rect(Rect2(q, Vector2(2 if a > 0.5 else 1, 1)), Color(r[1], 0.8 * a))
	for c in _circles:
		_rune_circle(c[0], c[1], 1.0 - c[2] / c[3])


## Two turning ellipses on the ground with rune marks between them.
func _rune_circle(at: Vector2, color: Color, u: float) -> void:
	var open := clampf(u / 0.18, 0.0, 1.0)
	var a := clampf((1.0 - u) / 0.45, 0.0, 1.0)
	for ring_r in [24.0, 17.0]:
		var rad: float = ring_r * open
		for i in 72:
			if ring_r < 20.0 and i % 6 == 0:
				continue
			var d := Vector2.from_angle(i * TAU / 72.0 + u) * Vector2(rad, rad * 0.24)
			_air.draw_rect(Rect2((at + d).round(), Vector2.ONE), Color(color, 0.75 * a))
	for i in 8:
		var d := Vector2.from_angle(i * TAU / 8.0 + u * 2.4) * Vector2(20.5 * open, 5.0 * open)
		var q := (at + d).round()
		_air.draw_rect(Rect2(q - Vector2(1, 1), Vector2(3, 1 + i % 2)), Color(Pal.light(color, 0.5), a))
		# Each rune sends up a thread of light.
		var h := 16.0 * sin(PI * clampf(u * 1.3, 0.0, 1.0))
		_air.draw_rect(Rect2(q.x, q.y - h, 1, h), Color(color, 0.32 * a))

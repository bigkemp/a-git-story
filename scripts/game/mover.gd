class_name Mover
extends AnimatableBody2D

## A platform that travels between two points once a command builds it: the commit raft that
## ferries you across, and the push lift that carries you up to GitHub.

signal block_placed(at: Vector2)

var size := Vector2(48, 10)
var point_a := Vector2.ZERO
var point_b := Vector2.ZERO
var speed := 40.0
var wait := 0.8
var color := Pal.ORANGE
var kind := "raft"  # "raft" | "lift"
var label := ""
var tag := ""
var built := false
var _t := 0.0
var _dir := 1
var _pause := 0.0
var _time := 0.0
var _built_at := 0.0
var _shape: CollisionShape2D
var _glitch := 0.0
## Like CodePiece.active: a mover on a branch layer only carries you while that branch is out.
var active := true
var layer_label := ""


func setup(a: Vector2, b: Vector2, body_size: Vector2, body_color: Color, body_kind: String) -> void:
	point_a = a
	point_b = b
	size = body_size
	color = body_color
	kind = body_kind
	position = a
	sync_to_physics = true
	collision_layer = 1
	collision_mask = 0
	_shape = CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = size
	_shape.shape = rs
	_shape.position = size * 0.5
	_shape.disabled = true
	_shape.one_way_collision = kind == "lift"
	add_child(_shape)


func build(text: String, sub: String = "") -> void:
	label = text
	tag = sub
	if built:
		return
	built = true
	_built_at = _time
	_pause = 0.6
	_shape.set_deferred("disabled", not active)
	block_placed.emit(position + size * 0.5)


func set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	if built:
		_shape.set_deferred("disabled", not on)
		if on:
			_built_at = _time


func glitch() -> void:
	_glitch = 0.8


func _physics_process(delta: float) -> void:
	_time += delta
	if _glitch > 0.0:
		_glitch -= delta
	queue_redraw()
	if not built:
		return
	if _pause > 0.0:
		_pause -= delta
		return
	var dist := point_a.distance_to(point_b)
	_t += _dir * speed * delta / maxf(dist, 1.0)
	if _t >= 1.0:
		_t = 1.0
		_dir = -1
		_pause = wait * (1.6 if kind == "lift" else 1.0)
	elif _t <= 0.0:
		_t = 0.0
		_dir = 1
		_pause = wait
	var eased := _t * _t * (3.0 - 2.0 * _t)
	position = point_a.lerp(point_b, eased).round()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if not built:
		var a := 0.45 + 0.15 * sin(_time * 3.0)
		var c := Color(Pal.DUSK, a)
		if _glitch > 0.0:
			c = Color(Pal.RED, 0.8)
		var x := 0.0
		while x < size.x:
			draw_rect(Rect2(x, 0, 2, 1), c)
			draw_rect(Rect2(x, size.y - 1, 2, 1), c)
			x += 4
		draw_rect(Rect2(0, 0, 1, size.y), c)
		draw_rect(Rect2(size.x - 1, 0, 1, size.y), c)
		PixelFont.draw_centered(self, size.x * 0.5, -12 + 2.0 * sin(_time * 2.0), "?", Color(Pal.DUSK, a + 0.2))
		# The lift's dotted rail up to the cloud.
		if kind == "lift":
			var y := 0.0
			while y > point_b.y - point_a.y:
				draw_rect(Rect2(size.x * 0.5, y, 1, 2), Color(Pal.DUSK, a * 0.6))
				y -= 6
		return
	if not active:
		var a2 := 0.55 + 0.15 * sin(_time * 3.0)
		var c2 := Color(color, a2)
		var x2 := 0.0
		while x2 < size.x:
			draw_rect(Rect2(x2, 0, 3, 1), c2)
			draw_rect(Rect2(x2, size.y - 1, 3, 1), Color(c2, a2 * 0.6))
			x2 += 6
		draw_rect(Rect2(0, 0, 1, size.y), c2)
		draw_rect(Rect2(size.x - 1, 0, 1, size.y), c2)
		if layer_label != "":
			PixelFont.draw_centered(self, size.x * 0.5, -11, layer_label, Color(color, a2 + 0.2))
		return
	var k := clampf((_time - _built_at) / 0.25, 0.0, 1.0)
	var grow := Rect2(r.get_center() - r.size * 0.5 * k, r.size * k)
	if kind == "lift":
		# A light beam under the lift.
		var beam_h := position.y - point_a.y
		draw_rect(Rect2(6, size.y, size.x - 12, point_a.y - position.y + 40), Color(color, 0.10))
		var yy := size.y + fmod(_time * 30.0, 12.0)
		while yy < size.y + (point_a.y - position.y) + 40:
			draw_rect(Rect2(size.x * 0.5 - 3, yy, 6, 1), Color(color, 0.35))
			yy += 12
		beam_h = beam_h
	draw_rect(grow, Pal.INK)
	var inner := grow.grow(-1)
	draw_rect(inner, Pal.shade(color, 0.35))
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 3)), color)
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1)), Pal.light(color, 0.4))
	if k >= 1.0:
		# Riveted ends and a turning cog on each side, Pixelbound-lift style.
		for rx in [2.0, size.x - 3.0]:
			draw_rect(Rect2(rx, size.y - 3, 1, 1), Pal.light(color, 0.5))
		var turn := int(_time * 8.0) % 2
		for cx in [-3.0, size.x + 1.0]:
			var cy := size.y * 0.5 - 1
			draw_rect(Rect2(cx - 1, cy - 1, 4, 4), Pal.INK)
			draw_rect(Rect2(cx, cy, 2, 2), Pal.STONE_LIGHT)
			if turn == 0:
				draw_rect(Rect2(cx + 0.5, cy - 2, 1, 1), Pal.INK)
				draw_rect(Rect2(cx + 0.5, cy + 3, 1, 1), Pal.INK)
			else:
				draw_rect(Rect2(cx - 2, cy + 0.5, 1, 1), Pal.INK)
				draw_rect(Rect2(cx + 3, cy + 0.5, 1, 1), Pal.INK)
		if kind == "lift":
			for i in 3:
				var ax := 10.0 + i * 12.0
				var ay := 5.0 - (1 if int(_time * 4.0 + i) % 3 == 0 else 0)
				draw_rect(Rect2(ax, ay, 1, 1), Pal.WHITE)
				draw_rect(Rect2(ax - 1, ay + 1, 3, 1), Pal.WHITE)
		else:
			PixelFont.draw_centered(self, size.x * 0.5, 3, tag, Pal.shade(color, 0.75))
		if label != "":
			var w := PixelFont.width(label)
			var p := Vector2(round(size.x * 0.5 - w * 0.5), -14)
			draw_rect(Rect2(p - Vector2(3, 2), Vector2(w + 6, 11)), Color(Pal.INK, 0.8))
			PixelFont.draw(self, p, label, color)
	if _time - _built_at < 0.3:
		draw_rect(grow, Color(1, 1, 1, (0.3 - (_time - _built_at)) * 3.0))

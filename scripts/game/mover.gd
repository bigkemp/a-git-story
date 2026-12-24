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
		_spectral(r, c)
		PixelFont.draw_outlined(self, Vector2(size.x * 0.5 - 2.0, -12 + 2.0 * sin(_time * 2.0)), "?", Pal.LILAC)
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
		_spectral(r, c2)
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
	if kind == "lift":
		_draw_lift_deck(grow, k)
	else:
		_draw_raft(grow, k)
	if k >= 1.0:
		if kind == "lift":
			for i in 3:
				var ax := size.x * 0.5 - 12.0 + i * 12.0
				var ay := 5.0 - (1 if int(_time * 4.0 + i) % 3 == 0 else 0)
				draw_rect(Rect2(ax, ay, 1, 1), Pal.WHITE)
				draw_rect(Rect2(ax - 1, ay + 1, 3, 1), Pal.WHITE)
		if label != "":
			var w := PixelFont.width(label)
			# A lift's plaque hangs under its deck: on top, the rider stood right in front of it.
			var py := size.y + 3.0 if kind == "lift" else -16.0
			_plaque(Vector2(round(size.x * 0.5 - w * 0.5), py), w, label, color)
	if _time - _built_at < 0.3:
		draw_rect(grow, Color(1, 1, 1, (0.3 - (_time - _built_at)) * 3.0))


## A log raft lashed with rope, a painted band in the spell's colour and the commit id burnt in.
func _draw_raft(g: Rect2, k: float) -> void:
	draw_rect(g, Pal.INK)
	var inner := g.grow(-1)
	var logs := maxi(1, int(inner.size.y / 4.0))
	for i in logs:
		var ly := inner.position.y + i * 4
		var lh := minf(4.0, inner.end.y - ly)
		draw_rect(Rect2(inner.position.x, ly, inner.size.x, lh), Color("6b4a32") if i % 2 == 0 else Color("5a3e2a"))
		draw_rect(Rect2(inner.position.x, ly, inner.size.x, 1), Color("8a6444"))
		draw_rect(Rect2(inner.position.x, ly + lh - 1, inner.size.x, 1), Color("3a2618"))
		# Log ends.
		for ex in [inner.position.x, inner.end.x - 2]:
			draw_rect(Rect2(ex, ly + 1, 2, maxf(1.0, lh - 2)), Color("a07a50"))
	if k < 1.0:
		return
	# Painted band and rope lashings.
	draw_rect(Rect2(inner.position.x, inner.position.y, inner.size.x, 2), color)
	draw_rect(Rect2(inner.position.x, inner.position.y, inner.size.x, 1), Pal.light(color, 0.35))
	var x := inner.position.x + 5
	while x < inner.end.x - 4:
		draw_rect(Rect2(x, inner.position.y, 2, inner.size.y), Color("c8b080"))
		draw_rect(Rect2(x + 1, inner.position.y, 1, inner.size.y), Color("8a7450"))
		x += 14
	if tag != "":
		var tw := PixelFont.width(tag)
		# The commit id on a small paper tag hanging under the raft on a string.
		var tp := Vector2(round(size.x * 0.5 - tw * 0.5), g.end.y + 4)
		draw_rect(Rect2(size.x * 0.5, g.end.y, 1, 3), Color("c8b080"))
		draw_rect(Rect2(tp - Vector2(3, 2), Vector2(tw + 6, 11)), Pal.INK)
		draw_rect(Rect2(tp - Vector2(2, 1), Vector2(tw + 4, 9)), Pal.PAPER)
		draw_rect(Rect2(tp.x - 2, tp.y + 7, tw + 4, 1), Pal.PAPER_SHADE)
		PixelFont.draw(self, tp, tag, Color("5a3a1a"))


## The lift: an iron deck with brass trim and chains running up out of sight.
func _draw_lift_deck(g: Rect2, k: float) -> void:
	if k >= 1.0:
		for cx in [4.0, size.x - 5.0]:
			var y := -2.0
			var i := 0
			while y > -120.0:
				draw_rect(Rect2(cx - 1, y - 3, 3, 4), Pal.INK)
				draw_rect(Rect2(cx, y - 2, 1, 2), Color("8a8a9a") if i % 2 == 0 else Color("5a5a6a"))
				y -= 4
				i += 1
	draw_rect(g, Pal.INK)
	var inner := g.grow(-1)
	draw_rect(inner, Color("3a3a48"))
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 2)), Color("c9a25a"))
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1)), Color("f0d080"))
	draw_rect(Rect2(inner.position.x, inner.end.y - 2, inner.size.x, 2), Pal.shade(color, 0.3))
	var x := inner.position.x + 4
	while x < inner.end.x - 2:
		draw_rect(Rect2(x, inner.position.y + 3, 1, 1), Color("8a8a9a"))
		x += 8
	# A glowing rune strip in the spell's colour.
	draw_rect(Rect2(inner.position.x + 2, inner.end.y - 4, inner.size.x - 4, 1), Color(color, 0.6 + 0.4 * sin(_time * 3.0)))


## Brass label plate, the same as on file bridges.
func _plaque(pos: Vector2, w: float, text: String, c: Color) -> void:
	var r := Rect2(pos - Vector2(5, 3), Vector2(w + 10, 13))
	draw_rect(Rect2(r.position + Vector2(0, 2), r.size), Color(Pal.INK, 0.6))
	draw_rect(r.grow(1), Pal.INK)
	draw_rect(r, Color("8a6a30"))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color("f0d080"))
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color("5a3e18"))
	var face := r.grow(-2)
	draw_rect(face, Color("241a12"))
	for rv in [Vector2(r.position.x + 1, r.position.y + 5), Vector2(r.end.x - 2, r.position.y + 5)]:
		draw_rect(Rect2(rv, Vector2(1, 2)), Color("f0d080"))
	PixelFont.draw(self, pos, text, c.lightened(0.15))


## Not cast yet: a faint slab of light with rune corners and a spark along its top.
func _spectral(r: Rect2, c: Color) -> void:
	var a := c.a
	c = c.lightened(0.25)
	draw_rect(r, Color(0.05, 0.04, 0.1, 0.35))
	draw_rect(r, Color(c, a * 0.22))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(c, minf(1.0, a * 1.2)))
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color(c, a * 0.25))
	for corner in [Vector2(0, 0), Vector2(r.size.x - 4, 0), Vector2(0, r.size.y - 1), Vector2(r.size.x - 4, r.size.y - 1)]:
		draw_rect(Rect2(corner, Vector2(4, 1)), Color(c, minf(1.0, a * 1.6)))
	for corner in [Vector2(0, 0), Vector2(r.size.x - 1, 0)]:
		draw_rect(Rect2(corner, Vector2(1, minf(3.0, r.size.y))), Color(c, minf(1.0, a * 1.6)))
	var sp := fmod(_time * 40.0, r.size.x)
	draw_rect(Rect2(sp, -1, 3, 1), Color(c.lightened(0.4), minf(1.0, a * 1.8)))

class_name Backdrop
extends Node2D

## Screen-space night sky behind the level: banded dusk, twinkling stars, a commit graph drawn as
## a constellation, and two rows of hills that drift with the camera.

var camera: Camera2D
## Used instead of a camera on menus: the sky drifts on its own.
var drift := 0.0
var _time := 0.0
var _stars: Array = []
var _graph: Array = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 70:
		_stars.append([Vector2(rng.randf_range(0, 900), rng.randf_range(0, 170)), rng.randf_range(0, TAU), rng.randi_range(0, 2)])
	# A little branching commit graph, in sky coordinates.
	_graph = [
		[Vector2(60, 40), Vector2(100, 34)], [Vector2(100, 34), Vector2(140, 46)], [Vector2(140, 46), Vector2(180, 38)],
		[Vector2(100, 34), Vector2(130, 18)], [Vector2(130, 18), Vector2(170, 20)], [Vector2(170, 20), Vector2(180, 38)],
		[Vector2(180, 38), Vector2(220, 30)],
	]


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	var cam := camera.get_screen_center_position() if camera else vp * 0.5 + Vector2(_time * drift, 0)
	# Banded sky.
	var bands := [Pal.NIGHT_0, Color("221a3a"), Color("2a2044"), Color("33284c"), Pal.NIGHT_1, Color("4a3a62")]
	var band_h := vp.y / bands.size()
	for i in bands.size():
		draw_rect(Rect2(0, floor(i * band_h), vp.x, ceil(band_h) + 1), bands[i])
	# Stars, slow parallax.
	for s in _stars:
		var p: Vector2 = s[0] - Vector2(cam.x * 0.05, 0)
		p.x = fposmod(p.x, vp.x + 20) - 10
		var tw := 0.5 + 0.5 * sin(_time * 1.5 + s[1])
		var c := Color(Pal.LILAC, 0.35 + 0.5 * tw)
		draw_rect(Rect2(p.round(), Vector2.ONE), c)
		if s[2] == 0 and tw > 0.8:
			draw_rect(Rect2(p.round() + Vector2(-1, 0), Vector2(3, 1)), Color(c, 0.5))
			draw_rect(Rect2(p.round() + Vector2(0, -1), Vector2(1, 3)), Color(c, 0.5))
	# The commit-graph constellation.
	var off := Vector2(fposmod(-cam.x * 0.08 + 260, vp.x + 300) - 150, 10)
	for seg in _graph:
		_dotted(seg[0] + off, seg[1] + off, Color(Pal.NIGHT_2, 0.9))
	for seg in _graph:
		for p in seg:
			var q: Vector2 = (p + off).round()
			draw_rect(Rect2(q - Vector2(2, 2), Vector2(5, 5)), Color(Pal.NIGHT_2, 0.9))
			draw_rect(Rect2(q - Vector2(1, 1), Vector2(3, 3)), Color(Pal.LILAC, 0.7))
	# Moon.
	var moon := Vector2(vp.x * 0.6 - cam.x * 0.02, 26).round()
	_disc(moon, 14, Color("e8dcc0"))
	_disc(moon + Vector2(5, -3), 11, Color("f2ead2"))
	_disc(moon + Vector2(-5, 4), 3, Color("d9c9a8"))
	# Far hills.
	_hills(cam.x * 0.15, vp, vp.y - 96, 30, Pal.NIGHT_4, 97)
	_hills(cam.x * 0.3, vp, vp.y - 66, 22, Pal.NIGHT_3, 61)
	# Mist at the bottom.
	draw_rect(Rect2(0, vp.y - 40, vp.x, 40), Color(Pal.NIGHT_3, 0.9))
	draw_rect(Rect2(0, vp.y - 20, vp.x, 20), Color(Pal.VOID, 0.9))


func _hills(scroll: float, vp: Vector2, base: float, amp: float, color: Color, period: float) -> void:
	var x := 0.0
	while x < vp.x + 4:
		var wx := x + scroll
		var h := amp * (0.55 + 0.25 * sin(wx / period) + 0.2 * sin(wx / (period * 0.37) + 1.3))
		# Little server-tower silhouettes poke out of the far row.
		if color == Pal.NIGHT_4 and int(wx / 4.0) % 37 == 0:
			h += 18
		var y := round(base - h)
		draw_rect(Rect2(x, y, 2, vp.y - y), color)
		x += 2


func _dotted(a: Vector2, b: Vector2, c: Color) -> void:
	var n := int(a.distance_to(b) / 3.0)
	for i in n:
		var p := a.lerp(b, float(i) / n).round()
		draw_rect(Rect2(p, Vector2.ONE), c)


func _disc(center: Vector2, r: int, c: Color) -> void:
	for dy in range(-r, r + 1):
		var half := int(sqrt(float(r * r - dy * dy)))
		draw_rect(Rect2(center.x - half, center.y + dy, half * 2 + 1, 1), c)

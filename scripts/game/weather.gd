class_name Weather
extends Node2D

## What drifts in the air in front of the level: pollen at dusk, snow under the aurora, rain in the
## storm, petals at dawn, ash and embers under the burning sky, dust in the dungeon. Screen-space,
## with a little parallax so it sits nearer than the world. Also darkens the corners of the view.

var camera: Camera2D
var mood := ""
var dungeon := false
## Screen rows at the bottom that belong to the phone's docked terminal.
var bottom_inset := 0.0
var _time := 0.0


static func _h(i: int, k: int) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	vp.y -= bottom_inset
	var cam := camera.get_screen_center_position() if camera else Vector2.ZERO
	var kind := "dust" if dungeon else {"": "pollen", "aurora": "snow", "storm": "rain", "dawn": "petals", "ember": "ash"}.get(mood, "pollen") as String
	var amount := vp.x * vp.y / 130560.0
	match kind:
		"pollen":
			for i in int(16 * amount):
				var p := _drift(i, vp, cam, 5.0, -4.0, 9.0)
				var b := 0.5 + 0.5 * sin(_time * (0.8 + _h(i, 5)) + i)
				draw_rect(Rect2(p, Vector2.ONE), Color(Color("ffe39a"), 0.55 * b))
		"snow":
			for i in int(74 * amount):
				var near := _h(i, 4)
				var p := _drift(i, vp, cam, -7.0 - near * 8.0, 13.0 + near * 24.0, 7.0)
				var s := 2.0 if near > 0.8 else 1.0
				draw_rect(Rect2(p, Vector2(s, s)), Color(Color("e8f8ff"), 0.35 + 0.45 * near))
		"rain":
			for i in int(80 * amount):
				var near := _h(i, 4)
				var p := _drift(i, vp, cam, -58.0, 300.0 + near * 160.0, 0.0)
				var n := 4 + int(near * 6.0)
				for k in 3:
					draw_rect(Rect2(p + Vector2(k, -k * n / 3.0 * 1.6).round(), Vector2(1, ceilf(n / 1.9))), Color(Color("a8bcd8"), (0.12 + 0.24 * near) * (1.0 - k * 0.25)))
		"petals":
			for i in int(26 * amount):
				var p := _drift(i, vp, cam, 16.0 + _h(i, 4) * 12.0, 9.0 + _h(i, 6) * 9.0, 12.0)
				var turn := int(_time * (2.0 + _h(i, 7) * 2.0) + i) % 4
				var c := Color("ffb0a0") if i % 3 else Color("fff0c8")
				draw_rect(Rect2(p, [Vector2(2, 1), Vector2(1, 2), Vector2(2, 2), Vector2(1, 1)][turn]), Color(c, 0.75))
		"ash":
			for i in int(56 * amount):
				var hot := i % 3 == 0
				var p := _drift(i, vp, cam, 9.0, (-26.0 - _h(i, 4) * 20.0) if hot else (9.0 + _h(i, 4) * 10.0), 9.0)
				if hot:
					var b := 0.5 + 0.5 * sin(_time * 5.0 + i * 2.0)
					draw_rect(Rect2(p, Vector2.ONE), Color(Color("ff8c3a").lerp(Color("ffe090"), b), 0.5 + 0.4 * b))
				else:
					draw_rect(Rect2(p, Vector2.ONE), Color(Color("a89088"), 0.4))
		"dust":
			for i in int(26 * amount):
				var p := _drift(i, vp, cam, 2.0, -3.0, 10.0)
				var b := 0.5 + 0.5 * sin(_time * 0.7 + i * 1.3)
				draw_rect(Rect2(p, Vector2.ONE), Color(Color("d8c8f0"), 0.35 * b))
	# The sides of the view fall away into the dark: a smooth fade, narrower on a phone. (Steps of
	# flat rectangles showed as vertical stripes over a bright sky.)
	var w := roundf(vp.x * 0.075)
	var edge := Color(0.03, 0.02, 0.07, 0.28)
	var clear := Color(edge, 0.0)
	for x in [0.0, vp.x]:
		var inner: float = w if x == 0.0 else vp.x - w
		draw_polygon(PackedVector2Array([Vector2(x, 0), Vector2(inner, 0), Vector2(inner, vp.y), Vector2(x, vp.y)]), PackedColorArray([edge, clear, clear, edge]))


## Where speck i is now: it falls and blows across the view and wraps around the edges.
func _drift(i: int, vp: Vector2, cam: Vector2, vx: float, vy: float, sway: float) -> Vector2:
	var x := _h(i, 1) * 997.0 + _time * vx - cam.x * (0.9 + 0.5 * _h(i, 3)) + sin(_time * (0.6 + _h(i, 8)) + i) * sway
	var y := _h(i, 2) * 991.0 + _time * vy - cam.y * 0.9
	return Vector2(fposmod(x, vp.x + 12.0) - 6.0, fposmod(y, vp.y + 12.0) - 6.0).round()

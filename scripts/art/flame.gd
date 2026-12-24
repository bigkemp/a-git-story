class_name Flame
extends Object

## A little pixel fire that licks and throws sparks: torches, candles and pillars all burn the same.


static func draw(on: CanvasItem, foot: Vector2, t: float, size: float = 1.0) -> void:
	var h := 7.0 * size
	var rows := int(ceil(h + 1.5 * size * (0.5 + 0.5 * sin(t * 11.0))))
	for j in rows:
		var k := float(j) / rows
		var sway := sin(t * 9.0 + k * 4.0) * k * 1.6 * size
		var hw := size * 2.1 * sin(PI * clampf(0.28 + k * 0.72, 0.0, 1.0))
		var y := foot.y - 1 - j
		_row(on, foot.x + sway, y, hw, Color("d8481e"))
		if k < 0.8:
			_row(on, foot.x + sway, y, hw * 0.68, Color("ff8c3a"))
		if k < 0.55:
			_row(on, foot.x + sway * 0.6, y, hw * 0.36, Color("ffd76a"))
	for i in 2:
		var u := fposmod(t * 0.9 + i * 0.53, 1.0)
		var p := foot + Vector2(sin(t * 3.0 + i * 2.4) * 3.0 * u, -h - u * 9.0 * size)
		on.draw_rect(Rect2(p.round(), Vector2.ONE), Color(Color("ffb45c"), 1.0 - u))


static func _row(on: CanvasItem, x: float, y: float, hw: float, c: Color) -> void:
	var x0 := round(x - hw)
	on.draw_rect(Rect2(x0, y, maxf(1.0, round(x + hw) - x0), 1), c)

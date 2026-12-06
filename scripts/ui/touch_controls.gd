class_name TouchControls
extends Node2D

## On-screen buttons for phones and tablets: left, right and jump at the bottom corners, and a
## terminal button. They press the same input actions as the keyboard.

var _buttons := {}


func _ready() -> void:
	_add("left", "move_left", "<", Pal.STONE_HI)
	_add("right", "move_right", ">", Pal.STONE_HI)
	_add("jump", "jump", "^", Pal.shade(Pal.GREEN, 0.35))
	_add("term", "terminal", ">_", Pal.NIGHT_2)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _add(id: String, action: String, glyph: String, color: Color) -> void:
	var b := TouchScreenButton.new()
	b.action = action
	b.texture_normal = _texture(glyph, color, false)
	b.texture_pressed = _texture(glyph, color, true)
	var shape := CircleShape2D.new()
	shape.radius = 22
	b.shape = shape
	b.shape_centered = true
	b.passby_press = id != "term"
	b.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	add_child(b)
	_buttons[id] = b


func _layout() -> void:
	var vp := get_viewport_rect().size
	var s := 32.0
	_buttons["left"].position = Vector2(10, vp.y - s - 10)
	_buttons["right"].position = Vector2(10 + s + 10, vp.y - s - 10)
	_buttons["jump"].position = Vector2(vp.x - s - 10, vp.y - s - 10)
	_buttons["term"].position = Vector2(vp.x - s * 2 - 22, vp.y - s - 4)


func set_moving_visible(v: bool) -> void:
	for id in ["left", "right", "jump", "term"]:
		_buttons[id].visible = v


func _texture(glyph: String, color: Color, pressed: bool) -> Texture2D:
	var n := 32
	var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n * 0.5 - 0.5, n * 0.5 - 0.5)
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(c)
			if d <= 15.5:
				var col := Pal.INK
				if d <= 14.0:
					col = color.lightened(0.25) if pressed else color
					if y < 10 and d <= 13.0:
						col = col.lightened(0.12)
				image.set_pixel(x, y, Color(col, 0.85 if not pressed else 0.95))
	# Glyph, 2x pixel font, centred.
	var gw := PixelFont.width(glyph, 2)
	var ox := int((n - gw) / 2.0)
	var oy := 9 + (1 if pressed else 0)
	var i := 0
	for ch in glyph:
		var rows: Array = PixelFont.GLYPHS.get(ch, [])
		for ry in rows.size():
			var line: String = rows[ry]
			for rx in 5:
				if line.substr(rx, 1) == "#":
					image.fill_rect(Rect2i(ox + i * PixelFont.ADVANCE * 2 + rx * 2, oy + ry * 2, 2, 2), Pal.WHITE)
		i += 1
	return ImageTexture.create_from_image(image)

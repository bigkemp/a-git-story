class_name PixelButton
extends Control

## A chunky inked button drawn with PixelFont. Works with mouse, touch (via emulated mouse) and
## keyboard focus (ui_accept).

signal pressed

@export var text := "BUTTON"
@export var accent := Pal.GOLD
var text_scale := 1
var disabled := false
## Called at the end of _draw with this button, to paint extra content (level cards).
var extra_draw: Callable
## Floating-word style for the campfire title: outlined words, gold with a spark when picked.
var flat := false
var flat_left := false
## Small dim words after (or, centred, under) the label, like "ch 4".
var flat_sub := ""
## Draw nothing but extra_draw (chapter cards paint their whole face themselves).
var card := false
var _hover := false
var _down := false


func _init(label: String = "BUTTON", color: Color = Pal.GOLD, scale_: int = 1) -> void:
	text = label
	accent = color
	text_scale = scale_
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; _down = false; queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	if size == Vector2.ZERO:
		size = Vector2(PixelFont.width(text, text_scale) + 16, PixelFont.height(text_scale) + 8)


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = true
			queue_redraw()
		elif _down:
			_down = false
			queue_redraw()
			Sfx.play("click")
			pressed.emit()
		accept_event()
	elif event.is_action_pressed("ui_accept"):
		Sfx.play("click")
		pressed.emit()
		accept_event()


func is_lit() -> bool:
	return (_hover or has_focus()) and not disabled


func is_down() -> bool:
	return _down


func _draw() -> void:
	if card:
		if extra_draw.is_valid():
			extra_draw.call(self)
		if is_lit():
			queue_redraw()
		return
	if flat:
		_draw_flat()
		return
	var r := Rect2(Vector2.ZERO, size)
	var lit := (_hover or has_focus()) and not disabled
	var off := Vector2(0, 2) if _down else Vector2.ZERO
	# A carved plaque: chamfered ink outline, a banded face in the accent colour, a bevel,
	# gold rivets in the corners and little diamond tips on the sides.
	_chamfer(Rect2(r.position + Vector2(0, 3), r.size - Vector2(0, 1)), Color(Pal.INK, 0.9), 2)
	var face := Rect2(r.position + off, r.size - Vector2(0, 2))
	_chamfer(face.grow(1), Pal.INK, 2)
	var base := Pal.STONE if disabled else Pal.shade(accent, 0.25)
	_chamfer(face, base, 2)
	var top := Rect2(face.position, face.size - Vector2(0, 3))
	var fill := Pal.STONE_HI if disabled else Pal.shade(accent, 0.62 if lit else 0.48)
	var hi := Pal.light(fill, 0.12)
	var bands := 4
	for i in bands:
		var y0: float = top.position.y + floor(top.size.y * i / bands)
		var y1: float = top.position.y + floor(top.size.y * (i + 1) / bands)
		var c := hi.lerp(fill, i / float(bands - 1))
		var inset := 2.0 if i == 0 else 0.0
		draw_rect(Rect2(top.position.x + inset, y0, top.size.x - inset * 2, y1 - y0), c)
	draw_rect(Rect2(top.position.x + 2, top.position.y, top.size.x - 4, 1), Pal.light(fill, 0.4 if lit else 0.25))
	draw_rect(Rect2(top.position.x + 1, top.end.y - 1, top.size.x - 2, 1), Pal.shade(fill, 0.2))
	draw_rect(Rect2(top.position.x, top.position.y + 2, 1, top.size.y - 3), Pal.light(fill, 0.15))
	if not disabled:
		var gold := Pal.GOLD if lit else Pal.shade(Pal.GOLD, 0.15)
		for c in [top.position + Vector2(2, 2), Vector2(top.end.x - 4, top.position.y + 2)]:
			if top.size.y >= 10 and top.size.x >= 30:
				draw_rect(Rect2(c, Vector2(2, 2)), Pal.INK)
				draw_rect(Rect2(c, Vector2(1, 1)), gold)
		if top.size.y >= 10:
			var my: float = round(face.position.y + face.size.y * 0.5) - 1
			for side in [face.position.x - 1, face.end.x]:
				draw_rect(Rect2(side - 1, my - 1, 3, 3), Pal.INK)
				draw_rect(Rect2(side, my, 1, 1), gold)
		if lit:
			# A sheen that sweeps across while hovered or focused.
			var sweep := fposmod(Time.get_ticks_msec() / 900.0, 1.6) - 0.3
			var sx := top.position.x + sweep * top.size.x
			if sx > top.position.x + 2 and sx < top.end.x - 6:
				draw_rect(Rect2(sx, top.position.y + 1, 2, top.size.y - 2), Color(Pal.WHITE, 0.18))
				draw_rect(Rect2(sx + 3, top.position.y + 1, 1, top.size.y - 2), Color(Pal.WHITE, 0.1))
	var col := Pal.STONE_LIGHT if disabled else Pal.WHITE
	var ty: float = top.position.y + round((top.size.y - PixelFont.height(text_scale)) * 0.5) + text_scale
	PixelFont.draw_centered(self, top.position.x + top.size.x * 0.5, ty, text, col, text_scale, Pal.INK)
	if lit:
		var bob := round(sin(Time.get_ticks_msec() / 150.0))
		draw_rect(Rect2(face.position + Vector2(-6 + bob, face.size.y * 0.5 - 3), Vector2(3, 6)), accent)
		queue_redraw()
	if extra_draw.is_valid():
		extra_draw.call(self)


## A rectangle with its corners cut by c pixels, for a carved look.
func _chamfer(r: Rect2, col: Color, c: int) -> void:
	if r.size.x <= c * 2 or r.size.y <= c * 2:
		draw_rect(r, col)
		return
	draw_rect(Rect2(r.position.x + c, r.position.y, r.size.x - c * 2, r.size.y), col)
	draw_rect(Rect2(r.position.x, r.position.y + c, c, r.size.y - c * 2), col)
	draw_rect(Rect2(r.end.x - c, r.position.y + c, c, r.size.y - c * 2), col)
	if c >= 2:
		draw_rect(Rect2(r.position.x + 1, r.position.y + 1, 1, 1), col)
		draw_rect(Rect2(r.end.x - 2, r.position.y + 1, 1, 1), col)
		draw_rect(Rect2(r.position.x + 1, r.end.y - 2, 1, 1), col)
		draw_rect(Rect2(r.end.x - 2, r.end.y - 2, 1, 1), col)


## Height of a floating word with its sub-card (the chapter to continue, on one or two lines).
func flat_height() -> float:
	if flat_sub == "":
		return 16.0
	return 12.0 + flat_sub.split("\n").size() * 9.0 + 6.0


func _draw_flat() -> void:
	var lit := (_hover or has_focus()) and not disabled
	var w := PixelFont.width(text, text_scale)
	var th := PixelFont.height(text_scale)
	var subs := flat_sub.split("\n", false)
	var ty: float = 4.0 if flat_sub != "" else round((size.y - th) * 0.5)
	var tx: float = 12.0 + (3.0 if lit else 0.0) if flat_left else round((size.x - w) * 0.5)
	var col := Color("ffd76a") if lit else Color(Color("e4dcfa"), 0.85)
	if disabled:
		col = Color(Pal.STONE_LIGHT, 0.8)
	PixelFont.draw_outlined(self, Vector2(tx, ty), text, col, text_scale, Color("140c1e"))
	if not subs.is_empty():
		# The save preview sits in its own small dark-violet card with a gold rule on top.
		var sw := 0
		for ln in subs:
			sw = maxi(sw, PixelFont.width(ln))
		var card := Rect2(round(tx - 4 if flat_left else (size.x - sw) * 0.5 - 5), ty + th + 3, sw + 10, subs.size() * 9 + 4)
		draw_rect(card.grow(1), Color("140c1e", 0.85))
		draw_rect(card, Color("2a1d44", 0.88))
		draw_rect(Rect2(card.position, Vector2(card.size.x, 1)), Color(Color("ffd76a"), 0.7 if lit else 0.35))
		draw_rect(Rect2(card.position.x, card.end.y - 1, card.size.x, 1), Color("1c1430"))
		for i in subs.size():
			PixelFont.draw(self, Vector2(card.position.x + 5, card.position.y + 3 + i * 9), subs[i], Color("c9bff0") if i == 0 else Color("a99fd4"))
	if lit:
		# A glowing HEAD pointer (a commit node with an arrow) marks the pick, and a thin gold underline.
		var b: float = round(sin(Time.get_ticks_msec() / 160.0) * 1.0)
		var my: float = ty + round(th * 0.5)
		_head(Vector2(tx - 12 + b, my), false)
		if not flat_left:
			_head(Vector2(tx + w + 12 - b, my), true)
		draw_rect(Rect2(tx, ty + th + 1, w, 1), Color(Color("ffd76a"), 0.55))
		queue_redraw()


## A git HEAD marker: a glowing commit node with a little arrow pointing at the word.
func _head(c: Vector2, flip: bool) -> void:
	var s := -1.0 if flip else 1.0
	var pulse := 0.25 + 0.2 * sin(Time.get_ticks_msec() / 220.0)
	draw_rect(Rect2(c + Vector2(-4, -4), Vector2(9, 9)), Color(Color("38bdf8"), pulse * 0.5))
	draw_rect(Rect2(c + Vector2(-3, -5), Vector2(7, 11)), Color(Color("38bdf8"), pulse * 0.35))
	draw_rect(Rect2(c + Vector2(-2, -3), Vector2(5, 7)), Color("140c1e"))
	draw_rect(Rect2(c + Vector2(-3, -2), Vector2(7, 5)), Color("140c1e"))
	draw_rect(Rect2(c + Vector2(-2, -2), Vector2(5, 5)), Color("38bdf8"))
	draw_rect(Rect2(c + Vector2(-1, -1), Vector2(3, 3)), Color("e0f6ff"))
	# The arrow.
	var ax := c.x + s * 4.0
	draw_rect(Rect2(min(ax, ax + s * 3.0), c.y, 3, 1), Color("ffd76a"))
	draw_rect(Rect2(ax + s * 3.0 - (0 if flip else 1), c.y - 1, 1, 3), Color("ffd76a"))


func _spark(at: Vector2) -> void:
	draw_rect(Rect2(at + Vector2(-1, 1), Vector2(5, 5)), Color("140c1e"))
	draw_rect(Rect2(at, Vector2(3, 7)), Color("140c1e"))
	draw_rect(Rect2(at + Vector2(0, 2), Vector2(3, 3)), Color("ffb060"))
	draw_rect(Rect2(at + Vector2(1, 1), Vector2(1, 5)), Color("fff2c0"))
	draw_rect(Rect2(at + Vector2(0, 3), Vector2(3, 1)), Color("fff2c0"))

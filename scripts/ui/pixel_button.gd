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


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var lit := (_hover or has_focus()) and not disabled
	var off := Vector2(0, 2) if _down else Vector2.ZERO
	# A chunky coloured key: drop shadow, dark base, accent face with a lit top and a shaded lip.
	draw_rect(Rect2(r.position + Vector2(0, 3), r.size), Pal.INK)
	var face := Rect2(r.position + off, r.size - Vector2(0, 2))
	draw_rect(face.grow(1), Pal.INK)
	var base := Pal.STONE if disabled else Pal.shade(accent, 0.25)
	draw_rect(face, base)
	var top := Rect2(face.position, face.size - Vector2(0, 3))
	var fill := Pal.STONE_HI if disabled else Pal.shade(accent, 0.62 if lit else 0.48)
	draw_rect(top, fill)
	draw_rect(Rect2(top.position, Vector2(top.size.x, 1)), Pal.light(fill, 0.35 if lit else 0.2))
	draw_rect(Rect2(top.position, Vector2(1, top.size.y)), Pal.light(fill, 0.15))
	if not disabled:
		for c in [top.position + Vector2(1, 1), Vector2(top.end.x - 2, top.position.y + 1)]:
			draw_rect(Rect2(c, Vector2(1, 1)), Pal.light(accent, 0.5))
	var col := Pal.STONE_LIGHT if disabled else Pal.WHITE
	var ty: float = top.position.y + round((top.size.y - PixelFont.height(text_scale)) * 0.5) + text_scale
	PixelFont.draw_centered(self, top.position.x + top.size.x * 0.5, ty, text, col, text_scale, Pal.INK)
	if lit:
		var bob := round(sin(Time.get_ticks_msec() / 150.0))
		draw_rect(Rect2(face.position + Vector2(-6 + bob, face.size.y * 0.5 - 3), Vector2(3, 6)), accent)
		queue_redraw()
	if extra_draw.is_valid():
		extra_draw.call(self)

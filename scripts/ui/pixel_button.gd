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
	var off := Vector2(0, 1) if _down else Vector2.ZERO
	draw_rect(Rect2(r.position + Vector2(0, 2), r.size), Pal.INK)
	var face := Rect2(r.position + off, r.size - Vector2(0, 0))
	draw_rect(face, Pal.INK)
	var inner := face.grow(-1)
	var fill := Pal.STONE_HI if not lit else Pal.shade(accent, 0.55)
	if disabled:
		fill = Pal.STONE
	draw_rect(inner, fill)
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1)), Pal.light(fill, 0.25))
	if lit:
		draw_rect(Rect2(inner.position + Vector2(0, inner.size.y - 1), Vector2(inner.size.x, 1)), accent)
	var col := Pal.STONE_LIGHT if disabled else (Pal.WHITE if lit else Pal.PAPER)
	var ty: float = face.position.y + round((face.size.y - PixelFont.height(text_scale)) * 0.5) + text_scale
	PixelFont.draw_centered(self, face.position.x + face.size.x * 0.5, ty, text, col, text_scale, Pal.INK)
	if lit:
		draw_rect(Rect2(face.position + Vector2(-4, face.size.y * 0.5 - 2), Vector2(2, 4)), accent)
	if extra_draw.is_valid():
		extra_draw.call(self)

class_name PauseMenu
extends Control

signal resume
signal restart
signal quit

var _buttons: Array[PixelButton] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var labels := [["RESUME", Pal.GREEN, resume], ["RESTART LEVEL", Pal.YELLOW, restart], ["MAIN MENU", Pal.ORANGE, quit]]
	var y := 110.0
	for l in labels:
		var b := PixelButton.new(l[0], l[1], 1)
		b.size = Vector2(120, 18)
		add_child(b)
		var sig: Signal = l[2]
		b.pressed.connect(func(): sig.emit())
		_buttons.append(b)
		y += 24
	_layout()
	get_viewport().size_changed.connect(_layout)
	_buttons[0].grab_focus.call_deferred()


func _layout() -> void:
	var vp := get_viewport_rect().size
	for i in _buttons.size():
		_buttons[i].position = Vector2(round(vp.x * 0.5 - 60), round(vp.y * 0.5 - 20 + i * 24))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		resume.emit()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(Pal.INK, 0.7))
	PixelFont.draw_title(self, vp.x * 0.5, vp.y * 0.5 - 56, "PAUSED", Pal.WHITE, Pal.GOLD, 2)

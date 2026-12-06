class_name ResultsScreen
extends Control

## Shown over the level once the player reaches GitHub's cloud.

signal replay
signal menu

var result := {}
var _time := 0.0
var _buttons: Array[PixelButton] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var again := PixelButton.new("PLAY AGAIN", Pal.GREEN, 1)
	again.size = Vector2(96, 18)
	again.pressed.connect(func(): replay.emit())
	var back := PixelButton.new("LEVELS", Pal.ORANGE, 1)
	back.size = Vector2(96, 18)
	back.pressed.connect(func(): menu.emit())
	for b in [again, back]:
		add_child(b)
		_buttons.append(b)
	_layout()
	get_viewport().size_changed.connect(_layout)
	again.grab_focus.call_deferred()
	Sfx.play("win")


func _layout() -> void:
	var vp := get_viewport_rect().size
	_buttons[0].position = Vector2(round(vp.x * 0.5 - 100), round(vp.y * 0.5 + 76))
	_buttons[1].position = Vector2(round(vp.x * 0.5 + 4), round(vp.y * 0.5 + 76))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
		var i := _buttons.find(get_viewport().gui_get_focus_owner())
		_buttons[(i + 1) % 2].grab_focus()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(Pal.INK, minf(_time * 2.0, 0.72)))
	var panel := Rect2(round(vp.x * 0.5 - 160), round(vp.y * 0.5 - 104), 320, 206)
	draw_rect(Rect2(panel.position + Vector2(0, 3), panel.size), Pal.INK)
	draw_rect(panel.grow(1), Pal.INK)
	draw_rect(panel, Pal.SOIL)
	draw_rect(Rect2(panel.position, Vector2(panel.size.x, 1)), Pal.STONE_HI)
	var cx := vp.x * 0.5
	PixelFont.draw_title(self, cx, panel.position.y + 10, "PUSHED TO GITHUB!", Pal.WHITE, Pal.PURPLE, 2)
	# Stars pop in one by one.
	var stars: int = result.get("stars", 1)
	for i in 3:
		var t := _time - 0.4 - i * 0.25
		var s := 3 if t > 0.0 else 0
		if s == 0:
			continue
		var tex := Sprites.star()
		var pos := Vector2(cx - 40 + i * 30, panel.position.y + 34)
		var c := Color.WHITE if i < stars else Color(0.22, 0.2, 0.28)
		draw_texture_rect(tex, Rect2(pos, Vector2(21, 21)), false, c)
	var y := panel.position.y + 66
	var path: String = result.get("path", "init")
	var rows := [
		["PATH", "git clone" if path == "clone" else "git init + remote", Pal.ICE if path == "clone" else Pal.GREEN],
		["TIME", "%d:%02d" % [int(result.get("time", 0.0)) / 60, int(result.get("time", 0.0)) % 60], Pal.PAPER],
		["COMMANDS", str(result.get("commands", 0)), Pal.PAPER],
		["ERRORS", str(result.get("errors", 0)), Pal.GREEN if result.get("errors", 0) == 0 else Pal.RED],
		["COMMITS", str(result.get("commits", 0)), Pal.ORANGE],
	]
	for r in rows:
		PixelFont.draw(self, Vector2(panel.position.x + 60, y), r[0], Pal.DUSK)
		PixelFont.draw_right(self, panel.end.x - 60, y, r[1], r[2])
		y += 11
	y += 4
	var done: Array = result.get("paths_done", [])
	var tip := ""
	if not "clone" in done:
		tip = "Try the other path: git clone skips init + remote."
	elif not "init" in done:
		tip = "Try the other path: git init, then git remote add."
	elif result.get("errors", 0) > 0:
		tip = "Can you do it with no errors for 3 stars?"
	else:
		tip = "Both paths done. Level 2 is on its way!"
	PixelFont.draw_centered(self, cx, y, tip, Pal.YELLOW)
	if stars < 3:
		PixelFont.draw_centered(self, cx, y + 10, "3 stars: no errors. 2 stars: 3 or fewer.", Color(Pal.DUSK, 0.9))

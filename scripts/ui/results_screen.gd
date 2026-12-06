class_name ResultsScreen
extends Control

## Shown over the level once the player reaches GitHub's cloud.

signal replay
signal next
signal menu

var result := {}
var _time := 0.0
var _buttons: Array[PixelButton] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var lv: int = result.get("level", 1)
	if lv <= Levels.COUNT:
		var label := "NEXT CHAPTER"
		if lv == Levels.STORY:
			label = "EPILOGUE"
		elif lv >= Levels.TRIALS_FROM:
			label = "NEXT TRIAL" if lv < Levels.COUNT else "LEVELS"
		var nxt := PixelButton.new(label, Pal.GREEN, 1)
		nxt.pressed.connect(func(): next.emit())
		_buttons.append(nxt)
	var again := PixelButton.new("PLAY AGAIN", Pal.YELLOW, 1)
	again.pressed.connect(func(): replay.emit())
	_buttons.append(again)
	var back := PixelButton.new("LEVELS", Pal.ORANGE, 1)
	back.pressed.connect(func(): menu.emit())
	_buttons.append(back)
	for b in _buttons:
		b.size = Vector2(90, 18)
		add_child(b)
	_layout()
	get_viewport().size_changed.connect(_layout)
	_buttons[0].grab_focus.call_deferred()
	Sfx.play("win")


func _layout() -> void:
	var vp := get_viewport_rect().size
	if Layout.portrait:
		for i in _buttons.size():
			_buttons[i].size = Vector2(150, 24)
			_buttons[i].position = Vector2(round(vp.x * 0.5 - 75), round(vp.y * 0.5 + 110 + i * 30))
		return
	var total := _buttons.size() * 96 - 6
	for i in _buttons.size():
		_buttons[i].position = Vector2(round(vp.x * 0.5 - total * 0.5 + i * 96), round(vp.y * 0.5 + 76))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
		var i := _buttons.find(get_viewport().gui_get_focus_owner())
		var d := 1 if event.keycode in [KEY_RIGHT, KEY_D] else -1
		_buttons[posmod(i + d, _buttons.size())].grab_focus()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(Pal.INK, minf(_time * 2.0, 0.72)))
	var pw := minf(320.0, vp.x - 8.0)
	var panel := Rect2(round(vp.x * 0.5 - pw * 0.5), round(vp.y * 0.5 - 104), pw, 206)
	draw_rect(Rect2(panel.position + Vector2(0, 3), panel.size), Pal.INK)
	draw_rect(panel.grow(1), Pal.INK)
	draw_rect(panel, Pal.SOIL)
	draw_rect(Rect2(panel.position, Vector2(panel.size.x, 1)), Pal.STONE_HI)
	var cx := vp.x * 0.5
	var title: String = result.get("title", "PUSHED TO GITHUB!" if result.get("goal_kind", "cloud") == "cloud" else "COMMIT SAVED!")
	var ts := 2 if PixelFont.width(title, 2) < panel.size.x - 8 else 1
	PixelFont.draw_title(self, cx, panel.position.y + (10 if ts == 2 else 14), title, Pal.WHITE, Pal.PURPLE if result.get("goal_kind", "cloud") == "cloud" else Pal.ORANGE, ts)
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
	var rows := [
		["LEVEL", "%d  %s" % [result.get("level", 1), result.get("name", "")], Pal.GOLD],
		["TIME", "%d:%02d" % [int(result.get("time", 0.0)) / 60, int(result.get("time", 0.0)) % 60], Pal.PAPER],
		["COMMANDS", str(result.get("commands", 0)), Pal.PAPER],
		["ERRORS", str(result.get("errors", 0)), Pal.GREEN if result.get("errors", 0) == 0 else Pal.RED],
		["COMMITS", str(result.get("commits", 0)), Pal.ORANGE],
	]
	for r in rows:
		var m := 60.0 if panel.size.x >= 300 else 16.0
		PixelFont.draw(self, Vector2(panel.position.x + m, y), r[0], Pal.DUSK)
		PixelFont.draw_right(self, panel.end.x - m, y, r[1], r[2])
		y += 11
	y += 4
	var tips := {
		1: "Your files are saved on this computer. Next: GitHub.",
		2: "Your commit is on GitHub. Next: start from a clone.",
		3: "You've used all the basics. Next: branches.",
		4: "main stayed safe while you worked on a branch.",
		5: "First a fast-forward, then a real merge commit.",
		6: "Both sides changed one line, so you picked one.",
		7: "That's the everyday GitHub flow.",
		8: "git status always says how to undo things.",
		9: "Pushed already? Revert. Never rewrite shared history.",
		10: "Not pushed yet? reset is fine. Untracked files stay.",
		11: "Pull first, then push. Teams do this all day.",
		12: "Stash parks unfinished work without a commit.",
	}
	var tip: String = tips.get(result.get("level", 1), "")
	if result.get("errors", 0) > 0:
		tip = "Can you do it with no errors for 3 stars?"
	var max_chars := int((panel.size.x - 8) / PixelFont.ADVANCE)
	for l in _wrap(tip, max_chars):
		PixelFont.draw_centered(self, cx, y, l, Pal.YELLOW)
		y += 10
	if stars < 3:
		for l in _wrap("3 stars: no errors. 2 stars: 3 or fewer.", max_chars):
			PixelFont.draw_centered(self, cx, y, l, Color(Pal.DUSK, 0.9))
			y += 10


static func _wrap(text: String, n: int) -> Array:
	var out: Array = []
	var line := ""
	for w in text.split(" "):
		if line.length() + w.length() + 1 > n and line != "":
			out.append(line)
			line = w
		else:
			line = w if line == "" else line + " " + w
	if line != "":
		out.append(line)
	return out

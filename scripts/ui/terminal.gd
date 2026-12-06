class_name Terminal
extends Control

## The in-game shell. Slides up from the bottom; what you type goes to a hidden LineEdit (so phone
## keyboards, paste and cursor keys all work) and is drawn in the pixel font. On touch screens a
## row of word chips lets you build commands by tapping.

signal submitted(line: String)
signal opened
signal closed

const PANEL_H := 128
const TOUCH_PANEL_H := 162
const LINE_H := 9
const PROMPT := "you@laptop:~/hello-world$ "
const MAX_HISTORY := 200
const KIND_COLORS := {
	"out": Color("d9c9a8"), "err": Color("e24a4a"), "hint": Color("f0c14a"),
	"ok": Color("3ecf8e"), "cmd": Color("f2f2f2"), "title": Color("c9b6ff"),
}
const CHIPS := ["git", "init", "clone", "remote", "add", "commit", "push", "status", "origin", "main", "-u", "-m", ".", "URL", "\"msg\"", "hint"]

var is_open := false
## The level sets its own chips and extra Tab-completion words (branch names, files).
var chips: Array = CHIPS
var words: Array = []
var touch_mode := false
var lines: Array = []  # [text, kind]
var _history: Array[String] = []
var _history_i := 0
var _slide := 0.0
var _time := 0.0
var _line: LineEdit
var _chip_rects: Array = []  # [Rect2, token]
var _close_rect := Rect2()
var _pressed_chip := -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line = LineEdit.new()
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.modulate = Color(1, 1, 1, 0)
	_line.position = Vector2(8, 200)
	_line.size = Vector2(200, 12)
	_line.context_menu_enabled = false
	_line.caret_blink = false
	# Stay in edit mode after Enter, so the next command can be typed straight away.
	_line.keep_editing_on_text_submit = true
	_line.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	_line.text_submitted.connect(_on_submit)
	_line.text_changed.connect(func(_t): Sfx.play("key", randf_range(0.9, 1.1)))
	add_child(_line)
	visible = false


func panel_height() -> int:
	return TOUCH_PANEL_H if touch_mode else PANEL_H


func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not touch_mode:
		_focus_input()
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.release_focus()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	closed.emit()


func print_line(text: String, kind: String = "out") -> void:
	var vw := size.x if size.x > 100.0 else get_viewport_rect().size.x
	var width := maxi(20, int((vw - 16) / PixelFont.ADVANCE))
	if text.is_empty():
		lines.append(["", kind])
	var rest := text
	while not rest.is_empty():
		if rest.length() <= width:
			lines.append([rest, kind])
			break
		var cut := rest.substr(0, width).rfind(" ")
		if cut < width / 2:
			cut = width
		lines.append([rest.substr(0, cut), kind])
		rest = "  " + rest.substr(cut).strip_edges(true, false)
	while lines.size() > MAX_HISTORY:
		lines.pop_front()


func clear() -> void:
	lines.clear()


func _on_submit(text: String) -> void:
	var line := text.strip_edges()
	_line.text = ""
	print_line(PROMPT + line, "cmd")
	if not line.is_empty():
		_history.append(line)
	_history_i = _history.size()
	submitted.emit(line)
	if not touch_mode:
		_focus_input.call_deferred()


func _input_event_keys(event: InputEventKey) -> bool:
	if not event.pressed:
		return false
	match event.keycode:
		KEY_ESCAPE:
			close()
			return true
		KEY_UP:
			if not _history.is_empty():
				_history_i = maxi(0, _history_i - 1)
				_line.text = _history[_history_i]
				_line.caret_column = _line.text.length()
			return true
		KEY_DOWN:
			if not _history.is_empty():
				_history_i = mini(_history.size(), _history_i + 1)
				_line.text = _history[_history_i] if _history_i < _history.size() else ""
				_line.caret_column = _line.text.length()
			return true
		KEY_TAB:
			_complete()
			return true
	return false


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and _input_event_keys(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not (_line.has_focus() and _line.is_editing()):
		_focus_input()


## Tab completes the last word against the words this level knows.
func _complete() -> void:
	var words: Array = ["git", "gh", "init", "clone", "remote", "add", "commit", "push", "status", "log", "branch", "switch", "checkout", "merge", "restore", "--ours", "--theirs", "--abort", "pr", "create", "origin", "main", "README.md", "app.js", GitRepo.REMOTE_URL, "help", "hint", "clear", "cat", "echo"]
	for w in self.words:
		if not w in words:
			words.append(w)
	var text := _line.text
	var start := text.rfind(" ") + 1
	var part := text.substr(start)
	if part.is_empty():
		return
	for w in words:
		if w.begins_with(part) and w != part:
			_line.text = text.substr(0, start) + w + " "
			_line.caret_column = _line.text.length()
			return


func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = event.position
		if event.pressed:
			_pressed_chip = -1
			for i in _chip_rects.size():
				if (_chip_rects[i][0] as Rect2).has_point(p):
					_pressed_chip = i
			accept_event()
		else:
			if _close_rect.has_point(p):
				close()
			elif _pressed_chip >= 0 and (_chip_rects[_pressed_chip][0] as Rect2).has_point(p):
				_tap_chip(_chip_rects[_pressed_chip][1])
			elif p.y > size.y - panel_height():
				_focus_input()
			_pressed_chip = -1
			accept_event()


func _tap_chip(token: String) -> void:
	Sfx.play("key")
	match token:
		"RUN":
			_on_submit(_line.text)
		"DEL":
			var t := _line.text.strip_edges(false, true)
			var cut := t.rfind(" ")
			_line.text = t.substr(0, cut + 1) if cut >= 0 else ""
		"KEYS":
			_focus_input()
			if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
				DisplayServer.virtual_keyboard_show(_line.text)
		"URL":
			_line.text += GitRepo.REMOTE_URL + " "
		"\"msg\"":
			_line.text += "\"first commit\" "
		_:
			_line.text += token + " "
	_line.caret_column = _line.text.length()


func _process(delta: float) -> void:
	size = get_viewport_rect().size
	_time += delta
	var target := 1.0 if is_open else 0.0
	_slide = move_toward(_slide, target, delta * 7.0)
	if _slide <= 0.0 and not is_open:
		visible = false
	elif not visible:
		visible = true
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var ph := float(panel_height())
	var eased := 1.0 - pow(1.0 - _slide, 3.0)
	var top := round(size.y - ph * eased)
	var panel := Rect2(4, top, w - 8, ph)
	draw_rect(panel.grow(1), Pal.INK)
	draw_rect(panel, Color(Pal.VOID, 0.96))
	# Title bar.
	var bar := Rect2(panel.position, Vector2(panel.size.x, 11))
	draw_rect(bar, Pal.STONE_HI)
	draw_rect(Rect2(bar.position + Vector2(0, bar.size.y), Vector2(bar.size.x, 1)), Pal.INK)
	for i in 3:
		var c: Color = [Pal.RED, Pal.YELLOW, Pal.GREEN][i]
		draw_rect(Rect2(bar.position + Vector2(5 + i * 7, 3), Vector2(5, 5)), c)
	PixelFont.draw_centered(self, w * 0.5, bar.position.y + 2, "bash - ~/hello-world", Pal.PAPER_SHADE)
	_close_rect = Rect2(bar.end.x - 34, bar.position.y, 34, 11)
	PixelFont.draw_right(self, bar.end.x - 4, bar.position.y + 2, "ESC x" if not touch_mode else "CLOSE", Pal.DUSK)
	# Layout from the bottom up: chips, input line, output.
	var bottom := panel.end.y - 3
	_chip_rects.clear()
	if touch_mode:
		bottom = _draw_chips(panel, bottom)
	var input_y := bottom - LINE_H - 1
	draw_rect(Rect2(panel.position.x + 2, input_y - 2, panel.size.x - 4, LINE_H + 3), Pal.DARK)
	var prompt := "$ "
	PixelFont.draw(self, Vector2(panel.position.x + 6, input_y), prompt, Pal.GREEN)
	var max_chars := int((panel.size.x - 24) / PixelFont.ADVANCE) - 2
	var shown := _line.text
	var caret := _line.caret_column
	var first := 0
	if shown.length() > max_chars:
		first = maxi(0, caret - max_chars)
		shown = shown.substr(first, max_chars)
	var tx := panel.position.x + 6 + PixelFont.width(prompt) + PixelFont.GAP
	PixelFont.draw(self, Vector2(tx, input_y), shown, Pal.WHITE)
	if is_open and int(_time * 2.5) % 2 == 0:
		var cx := tx + (caret - first) * PixelFont.ADVANCE
		draw_rect(Rect2(cx, input_y - 1, 5, 9), Color(Pal.GREEN, 0.8))
	if shown.is_empty() and not is_open:
		pass
	elif _line.text.is_empty():
		PixelFont.draw(self, Vector2(tx + 8, input_y), "type a command" if not touch_mode else "tap words below, or KEYS to type", Color(Pal.DUSK, 0.6))
	# Output, newest at the bottom.
	var out_top := bar.end.y + 3
	var y := input_y - 4 - LINE_H
	var i2 := lines.size() - 1
	while i2 >= 0 and y >= out_top:
		var l: Array = lines[i2]
		PixelFont.draw(self, Vector2(panel.position.x + 6, y), l[0], KIND_COLORS.get(l[1], Pal.PAPER))
		y -= LINE_H
		i2 -= 1


func _draw_chips(panel: Rect2, bottom: float) -> float:
	var tokens: Array = chips.duplicate()
	tokens.append_array(["DEL", "KEYS", "RUN"])
	var rows: Array = [[]]
	var x := 0.0
	var max_w := panel.size.x - 8
	for t in tokens:
		var cw := PixelFont.width(t) + 10.0
		if x + cw > max_w:
			rows.append([])
			x = 0.0
		rows[rows.size() - 1].append(t)
		x += cw + 3
	var row_h := 15.0
	var y := bottom - rows.size() * row_h
	var top_of_chips := y
	for row in rows:
		var cx := panel.position.x + 4
		for t in row:
			var cw := PixelFont.width(t) + 10.0
			var r := Rect2(cx, y, cw, row_h - 3)
			var idx := _chip_rects.size()
			var accent := Pal.STONE_HI
			if t == "RUN":
				accent = Pal.shade(Pal.GREEN, 0.3)
			elif t in ["DEL", "KEYS"]:
				accent = Pal.NIGHT_2
			elif Pal.COMMAND.has(t):
				accent = Pal.shade(Pal.COMMAND[t], 0.45)
			draw_rect(r.grow(1), Pal.INK)
			draw_rect(r, accent.lightened(0.2) if idx == _pressed_chip else accent)
			draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), accent.lightened(0.25))
			PixelFont.draw(self, r.position + Vector2(5, 2), t, Pal.WHITE)
			_chip_rects.append([r, t])
			cx += cw + 3
		y += row_h
	return top_of_chips - 2


func _focus_input() -> void:
	if not is_open:
		return
	_line.grab_focus()
	if not _line.is_editing():
		_line.edit()

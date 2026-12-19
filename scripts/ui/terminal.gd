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
## Inks on the parchment.
const KIND_COLORS := {
	"out": Color("4a3020"), "err": Color("a8281e"), "hint": Color("8a5200"), "story": Color("5a3a8a"),
	"ok": Color("1f6e42"), "cmd": Color("1a120c"), "title": Color("5a3a8a"),
}
const PARCH := Color("ead6a8")
const PARCH_DARK := Color("c9a874")
const INK_TEXT := Color("1a120c")
const CHIPS := ["git", "init", "clone", "remote", "add", "commit", "push", "status", "origin", "main", "-u", "-m", ".", "URL", "\"msg\"", "hint"]

var is_open := false
## The level sets its own chips and extra Tab-completion words (branch names, files).
var chips: Array = CHIPS
## Portrait phones: the terminal sits under the level (while at a >_ post) and shows the repo's status.
var docked: bool:
	get:
		return touch_mode and Layout.portrait
## Lines of [text, colour] pairs drawn under the title bar when docked (set by the level).
var status: Array = []
var words: Array = []
## Whole command lines that solve this chapter (Levels def.solution); suggest() offers their next word.
var solve_lines: Array = []
var touch_mode := false
var lines: Array = []  # [text, kind]
var _clear_rect := Rect2()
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
	if touch_mode:
		var vh := size.y if size.y > 100.0 else get_viewport_rect().size.y
		if docked:
			return int(vh - Layout.game_h(vh))
		# Landscape phones: about 60% so the wizard and the post stay in sight above it.
		return maxi(TOUCH_PANEL_H, int(vh * 0.6))
	return PANEL_H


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
	var line := GitRepo.phone_clean(text).strip_edges()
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
		KEY_L:
			if event.ctrl_pressed:
				clear()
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


## Touch chips that fit what's typed so far: after "git", its subcommands; after "git switch",
## the branch names; and so on. Falls back to the level's own chips.
func suggest() -> Array:
	var w := GitRepo.tokenize(_line.text)
	var files: Array = words.filter(func(x): return str(x).contains("."))
	var branch_names: Array = words.filter(func(x): return not str(x).contains("."))
	# Lines this chapter is solved with: the next word of any line that starts like what's typed
	# comes first, so every chapter (tags, stash, gh release, claude -w...) has the chips it needs.
	var from_lines: Array = []
	for l in solve_lines:
		var t := GitRepo.tokenize(str(l))
		if t.size() <= w.size():
			continue
		var same := true
		for i in w.size():
			if t[i] != w[i]:
				same = false
				break
		if same and not t[w.size()] in from_lines:
			from_lines.append(t[w.size()])
	if w.is_empty():
		var first: Array = ["git"]
		for f in ["gh", "cat", "echo", "claude"]:
			if f in chips or f in from_lines:
				first.append(f)
		first.append_array(["hint", "clear"])
		return first
	var rules := _suggest_rules(w, files, branch_names)
	var out: Array = from_lines.duplicate()
	for r in rules:
		if not r in out:
			out.append(r)
	return out


const GIT_SUBS := ["init", "clone", "remote", "add", "commit", "push", "pull", "fetch", "status", "log", "diff",
	"branch", "switch", "checkout", "merge", "restore", "rm", "stash", "revert", "reset", "tag", "cherry-pick", "worktree"]


func _suggest_rules(w: Array, files: Array, branch_names: Array) -> Array:
	var last: String = w[w.size() - 1]
	if w[0] == "gh":
		if w.size() == 1:
			var g: Array = chips.filter(func(c): return c in ["pr", "release", "workflow", "run", "secret", "repo"])
			return g if not g.is_empty() else ["pr"]
		if w.size() == 2:
			match w[1]:
				"pr":
					return ["create", "merge", "status", "checks", "list"]
				"release":
					return ["create", "list"]
				"workflow":
					return ["run"]
				"run":
					return ["list", "watch"]
				"secret":
					return ["set", "list"]
		return []
	if w[0] == "cat":
		return files if w.size() == 1 else []
	if w[0] == "echo":
		return [">"] + files if w.size() == 2 else (files if last == ">" else [])
	if w[0] != "git":
		return []
	if w.size() == 1:
		var s: Array = chips.filter(func(c): return c in GIT_SUBS)
		for extra in ["status", "log"]:
			if not extra in s:
				s.append(extra)
		return s
	var sub: String = w[1]
	match sub:
		"add":
			return ["."] + files
		"commit":
			if last in ["-m", "-am"]:
				return ["\"msg\""]
			return ["-m", "-am"] if w.size() == 2 else []
		"push":
			if w.size() == 2:
				return ["-u", "origin"]
			if last == "-u":
				return ["origin"]
			if last == "origin":
				return branch_names
			return []
		"remote":
			if w.size() == 2:
				return ["add", "-v", "set-url"]
			if last in ["add", "set-url"]:
				return ["origin"]
			if last == "origin":
				return ["URL"]
			return []
		"clone":
			return ["URL"] if w.size() == 2 else []
		"switch":
			if w.size() == 2:
				return ["-c"] + branch_names
			return ["feature", "fix"] if last == "-c" else []
		"branch":
			return ["feature", "-d"] + branch_names if w.size() == 2 else branch_names
		"checkout":
			if w.size() == 2:
				return ["--ours", "--theirs", "-b"] + branch_names
			if last in ["--ours", "--theirs"]:
				return files
			return ["feature", "fix"] if last == "-b" else []
		"merge":
			return branch_names + ["--abort"] if w.size() == 2 else []
		"log":
			return ["--oneline", "--all"] if w.size() == 2 else []
		"stash":
			return ["pop", "list"] if w.size() == 2 else []
		"restore":
			return ["--staged"] + files if w.size() == 2 else files
		"rm":
			return ["--cached"] + files if w.size() == 2 else files
		"reset":
			if w.size() == 2:
				return ["--hard", "HEAD~1"]
			return ["HEAD~1", "HEAD~2"] if last == "--hard" else []
		"revert":
			return ["HEAD", "HEAD~1"] if w.size() == 2 else []
		"init", "status":
			return []
	return []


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
		if event.pressed and _close_rect.has_point(p):
			_pressed_chip = -1
			close()
			accept_event()
			return
		if event.pressed:
			_pressed_chip = -1
			for i in _chip_rects.size():
				if (_chip_rects[i][0] as Rect2).has_point(p):
					_pressed_chip = i
			accept_event()
		else:
			if _close_rect.has_point(p):
				close()
			elif _clear_rect.has_point(p):
				Sfx.play("key")
				clear()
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
		"hint", "clear":
			# Nothing to add after these, so run them straight away.
			if _line.text.strip_edges().is_empty():
				_on_submit(token)
				if token == "clear":
					clear()
			else:
				_line.text += token + " "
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
	# A scroll unrolling upward: the bottom rod stays at the foot of the screen, the top rod rises
	# and the parchment unfurls behind it. The words are inked once it's fully open.
	var top := round(size.y - ph * eased)
	var panel := Rect2(4, top, w - 8, size.y - top)
	_draw_parchment(panel)
	_draw_rod(top - 3, w)
	_draw_rod(size.y - 3, w)
	if eased < 0.97:
		_chip_rects.clear()
		_close_rect = Rect2()
		_clear_rect = Rect2()
		return
	panel = Rect2(4, top + 4, w - 8, size.y - top - 8)
	# Title band: a ribbon of red leather with three wax seals and the scroll's name in gold.
	var bar := Rect2(panel.position, Vector2(panel.size.x, 11))
	draw_rect(Rect2(bar.position.x + 10, bar.position.y, bar.size.x - 20, bar.size.y), Color("6a2028"))
	draw_rect(Rect2(bar.position.x + 10, bar.position.y, bar.size.x - 20, 1), Color("8a3038"))
	draw_rect(Rect2(bar.position.x + 10, bar.end.y - 1, bar.size.x - 20, 1), Color("3a1018"))
	for i in 3:
		var c: Color = [Color("c0302a"), Color("d89a2a"), Color("2a8a5a")][i]
		var gp := bar.position + Vector2(16 + i * 9, 5)
		draw_rect(Rect2(gp - Vector2(3, 2), Vector2(7, 5)), Pal.INK)
		draw_rect(Rect2(gp - Vector2(2, 3), Vector2(5, 7)), Pal.INK)
		draw_rect(Rect2(gp - Vector2(2, 2), Vector2(5, 5)), c)
		draw_rect(Rect2(gp - Vector2(1, 1), Vector2(1, 1)), Pal.light(c, 0.5))
	var heading := "SPELL SCROLL  ~/hello-world"
	if PixelFont.width(heading) > w - 150:
		heading = "SPELL SCROLL"
	PixelFont.draw_centered(self, w * 0.5, bar.position.y + 2, heading, Pal.GOLD, 1, Pal.INK)
	# A CLEAR button, so hints and old output can be wiped without typing.
	if touch_mode:
		var cw := 44.0 if docked else 70.0
		var right := bar.end.x if docked else bar.end.x - 74
		_clear_rect = Rect2(right - cw, bar.position.y, cw, 11 if docked else 22)
		draw_rect(_clear_rect.grow(1), Pal.INK)
		draw_rect(_clear_rect, Pal.shade(Pal.YELLOW, 0.4))
		PixelFont.draw_centered(self, _clear_rect.get_center().x, _clear_rect.position.y + (2 if docked else 4), "CLEAR", Pal.WHITE, 1 if docked else 2)
	else:
		_clear_rect = Rect2(bar.end.x - 108, bar.position.y, 72, 11)
		PixelFont.draw_right(self, bar.end.x - 38, bar.position.y + 2, "CTRL+L clear", Color("f0d8b0"))
	if docked:
		_close_rect = Rect2()
	elif touch_mode:
		# A real button: big enough for a thumb, hanging off the title bar.
		_close_rect = Rect2(bar.end.x - 70, bar.position.y, 70, 22)
		draw_rect(_close_rect.grow(1), Pal.INK)
		draw_rect(_close_rect, Pal.shade(Pal.RED, 0.45))
		PixelFont.draw_centered(self, _close_rect.get_center().x, _close_rect.position.y + 4, "CLOSE", Pal.WHITE, 2)
	else:
		# A proper red X button with a roomy hit area.
		var xb := Rect2(bar.end.x - 13, bar.position.y + 1, 11, 9)
		draw_rect(xb.grow(1), Pal.INK)
		draw_rect(xb, Pal.shade(Pal.RED, 0.6))
		for i in 5:
			draw_rect(Rect2(xb.position.x + 3 + i, xb.position.y + 2 + i, 1, 1), Pal.WHITE)
			draw_rect(Rect2(xb.position.x + 7 - i, xb.position.y + 2 + i, 1, 1), Pal.WHITE)
		PixelFont.draw_right(self, xb.position.x - 4, bar.position.y + 2, "ESC", Color("f0d8b0"))
		_close_rect = Rect2(bar.end.x - 34, bar.position.y - 4, 38, 19)
	# Layout from the bottom up: chips, input line, output.
	var bottom := panel.end.y - 3
	_chip_rects.clear()
	if docked and not is_open:
		# Portrait, away from a post: the journal waits. Point the way instead of the keyboard.
		var box := Rect2(panel.position.x + 4, bottom - 52, panel.size.x - 8, 50)
		draw_rect(box, Color(Pal.NIGHT_1, 0.6))
		draw_rect(Rect2(box.position, Vector2(box.size.x, 1)), Pal.NIGHT_2)
		var pulse := 0.6 + 0.4 * sin(_time * 4.0)
		PixelFont.draw_centered(self, box.get_center().x, box.position.y + 10, "WALK TO THE NEXT >_ POST", Color(Pal.GREEN, pulse), 1, Pal.INK)
		PixelFont.draw_centered(self, box.get_center().x, box.position.y + 22, "to write in your journal", Pal.PAPER_SHADE)
		var ax: float = box.get_center().x + round(sin(_time * 5.0) * 3.0)
		for i in 3:
			draw_rect(Rect2(ax - 4 + i * 4, box.position.y + 36, 2, 2), Color(Pal.GREEN, 0.4 + 0.3 * i))
		draw_rect(Rect2(ax + 8, box.position.y + 34, 2, 6), Pal.GREEN)
		draw_rect(Rect2(ax + 10, box.position.y + 35, 1, 4), Pal.GREEN)
		bottom = box.position.y - 2
	elif touch_mode:
		bottom = _draw_chips(panel, bottom)
	# On phones the line you're building is drawn twice as big.
	var sc := 2 if touch_mode and not docked else 1
	var lh := LINE_H * sc
	var input_y := bottom - lh - 1
	if docked and not is_open:
		input_y = bottom + 3
	else:
		_draw_input(panel, input_y, sc, lh)
	_draw_output(panel, bar, input_y)


## The parchment: warm vellum with darker, slightly ragged edges and a few old stains.
func _draw_parchment(r: Rect2) -> void:
	draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(Pal.INK, 0.45))
	draw_rect(r.grow_individual(1, 0, 1, 0), Pal.INK)
	draw_rect(r, PARCH)
	# Ragged sides: small bites out of each edge, fixed down the sheet.
	var y := r.position.y
	var bottom := r.end.y
	var k := 0
	var ry := size.y
	while ry > r.position.y:
		var bite := posmod(k * 7 + 3, 5)
		var yy := maxf(ry - 6, r.position.y)
		draw_rect(Rect2(r.position.x, yy, 2 + (1 if bite > 2 else 0), ry - yy), PARCH_DARK)
		draw_rect(Rect2(r.end.x - 2 - (1 if bite < 2 else 0), yy, 3, ry - yy), PARCH_DARK)
		if bite == 4:
			draw_rect(Rect2(r.position.x, yy + 2, 1, 2), Pal.INK)
		ry -= 6
		k += 1
	# Shading in from the edges.
	draw_rect(Rect2(r.position.x + 3, y, 3, bottom - y), Color(PARCH_DARK, 0.45))
	draw_rect(Rect2(r.end.x - 6, y, 3, bottom - y), Color(PARCH_DARK, 0.45))
	# Stains, anchored to the bottom so they don't swim while it unrolls.
	for st in [[0.22, 40.0, 14.0], [0.7, 90.0, 10.0], [0.45, 130.0, 18.0]]:
		var sy: float = size.y - st[1]
		if sy > y + 6:
			var sx: float = r.position.x + r.size.x * st[0]
			draw_rect(Rect2(sx, sy, st[2], 3), Color("d8be8a"))
			draw_rect(Rect2(sx + 2, sy - 1, st[2] - 4, 5), Color(Color("d8be8a"), 0.6))


## A wooden roller with gold end knobs, running the width of the screen.
func _draw_rod(y: float, w: float) -> void:
	draw_rect(Rect2(0, y - 1, w, 8), Pal.INK)
	draw_rect(Rect2(1, y, w - 2, 6), Pal.WOOD_DARK)
	draw_rect(Rect2(1, y + 1, w - 2, 2), Pal.WOOD)
	draw_rect(Rect2(1, y + 1, w - 2, 1), Pal.light(Pal.WOOD, 0.3))
	for kx in [0.0, w - 7.0]:
		draw_rect(Rect2(kx, y - 2, 7, 10), Pal.INK)
		draw_rect(Rect2(kx + 1, y - 1, 5, 8), Pal.shade(Pal.GOLD, 0.2))
		draw_rect(Rect2(kx + 1, y - 1, 5, 2), Pal.light(Pal.GOLD, 0.25))
		draw_rect(Rect2(kx + 2, y, 1, 1), Color("fff3c0"))


func _draw_input(panel: Rect2, input_y: float, sc: int, lh: float) -> void:
	var row := Rect2(panel.position.x + 4, input_y - 2 * sc, panel.size.x - 8, lh + 3 * sc)
	draw_rect(row, Color("dcc290"))
	draw_rect(Rect2(row.position, Vector2(row.size.x, 1)), PARCH_DARK)
	draw_rect(Rect2(row.position.x, row.end.y - 1, row.size.x, 1), Color("f4e4c0"))
	var prompt := "$ "
	PixelFont.draw(self, Vector2(panel.position.x + 6, input_y), prompt, Color("1f6e42"), sc)
	var max_chars := int((panel.size.x - 24) / (PixelFont.ADVANCE * sc)) - 2
	var shown := _line.text
	var caret := _line.caret_column
	var first := 0
	if shown.length() > max_chars:
		first = maxi(0, caret - max_chars)
		shown = shown.substr(first, max_chars)
	var tx := panel.position.x + 6 + PixelFont.width(prompt, sc) + PixelFont.GAP * sc
	PixelFont.draw(self, Vector2(tx, input_y), shown, INK_TEXT, sc)
	if is_open and int(_time * 2.5) % 2 == 0:
		var cx := tx + (caret - first) * PixelFont.ADVANCE * sc
		draw_rect(Rect2(cx, input_y - 1, 5 * sc, 9 * sc), Color(Color("1f6e42"), 0.7))
	if shown.is_empty() and not is_open:
		pass
	elif _line.text.is_empty():
		PixelFont.draw(self, Vector2(tx + 8, input_y), "type a command" if not touch_mode else "tap the words below", Color("8a7458"), sc)


func _draw_output(panel: Rect2, bar: Rect2, input_y: float) -> void:
	# Output, newest at the bottom.
	var out_top := bar.end.y + (14 if touch_mode and not docked else 3)
	if docked and not status.is_empty():
		var sy := bar.end.y + 3
		for seg_line in status:
			var sx := panel.position.x + 5
			for seg in seg_line:
				var sw := PixelFont.width(seg[0])
				if sx + sw > panel.end.x - 4 and sx > panel.position.x + 5:
					sx = panel.position.x + 5
					sy += LINE_H
				PixelFont.draw(self, Vector2(sx, sy), seg[0], (seg[1] as Color).darkened(0.55))
				sx += sw + PixelFont.ADVANCE
			sy += LINE_H
		draw_rect(Rect2(panel.position.x + 4, sy, panel.size.x - 8, 1), PARCH_DARK)
		out_top = sy + 4
	var y := input_y - 4 - LINE_H
	var i2 := lines.size() - 1
	while i2 >= 0 and y >= out_top:
		var l: Array = lines[i2]
		PixelFont.draw(self, Vector2(panel.position.x + 6, y), l[0], KIND_COLORS.get(l[1], Pal.PAPER))
		y -= LINE_H
		i2 -= 1


func _draw_chips(panel: Rect2, bottom: float) -> float:
	var cs := 1 if docked else 2
	var tokens: Array = suggest().duplicate()   # suggest() may hand back a read-only literal
	tokens.append_array(["DEL", "KEYS", "RUN"])
	var rows: Array = [[]]
	var x := 0.0
	var max_w := panel.size.x - 8
	for t in tokens:
		var cw := maxf(PixelFont.width(t, cs) + 8.0 * cs + 8.0, 20.0 * cs + 18.0)
		if x + cw > max_w:
			rows.append([])
			x = 0.0
		rows[rows.size() - 1].append(t)
		x += cw + 5
	var row_h := 24.0 if docked else 28.0
	var y := bottom - rows.size() * row_h
	var top_of_chips := y
	for row in rows:
		var cx := panel.position.x + 4
		for t in row:
			var cw := maxf(PixelFont.width(t, cs) + 8.0 * cs + 8.0, 20.0 * cs + 18.0)
			var r := Rect2(cx, y, cw, row_h - 5)
			var idx := _chip_rects.size()
			var accent := Pal.STONE_HI
			if t == "RUN":
				accent = Pal.shade(Pal.GREEN, 0.3)
			elif t in ["DEL", "KEYS"]:
				accent = Pal.NIGHT_2
			elif Pal.COMMAND.has(t):
				accent = Pal.shade(Pal.COMMAND[t], 0.45)
			# Rune tiles: a shadowed, chamfered stone with a lit top half and a dark lip.
			var down := idx == _pressed_chip
			var face := accent.lightened(0.2) if down else accent
			var rr := Rect2(r.position + Vector2(0, 1 if down else 0), r.size)
			draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(Pal.INK, 0.8))
			draw_rect(Rect2(rr.position.x, rr.position.y - 1, rr.size.x, rr.size.y + 2).grow_individual(-1, 0, -1, 0), Pal.INK)
			draw_rect(Rect2(rr.position.x - 1, rr.position.y, rr.size.x + 2, rr.size.y), Pal.INK)
			draw_rect(rr, Pal.shade(face, 0.25))
			draw_rect(Rect2(rr.position, Vector2(rr.size.x, rr.size.y - 2)), face)
			draw_rect(Rect2(rr.position, Vector2(rr.size.x, round(rr.size.y * 0.4))), face.lightened(0.08))
			draw_rect(Rect2(rr.position.x + 1, rr.position.y, rr.size.x - 2, 1), face.lightened(0.3))
			PixelFont.draw_centered(self, rr.get_center().x, rr.position.y + (7 if cs == 1 else 4), t, Pal.WHITE, cs, Pal.INK)
			_chip_rects.append([r, t])
			cx += cw + 5
		y += row_h
	return top_of_chips - 2


func _focus_input() -> void:
	if not is_open:
		return
	_line.grab_focus()
	if not _line.is_editing():
		_line.edit()

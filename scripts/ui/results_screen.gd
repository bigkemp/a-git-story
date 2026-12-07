class_name ResultsScreen
extends Control

## Shown over the level once the player reaches GitHub's cloud.

signal replay
signal next
signal menu

var result := {}
var _time := 0.0
var _buttons: Array[PixelButton] = []
var _popped := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var lv: int = result.get("level", 1)
	if lv <= Levels.COUNT:
		var label := "NEXT CHAPTER"
		if lv == Levels.STORY:
			label = "EPILOGUE"
		elif lv >= Levels.TRIALS_FROM:
			label = ("NEXT LESSON" if lv + 1 >= Levels.ACADEMY_FROM else "NEXT RIDDLE" if lv + 1 >= Levels.RIDDLES_FROM else "NEXT TRIAL") if lv < Levels.COUNT else "THE END"
		var nxt := PixelButton.new(label, Pal.GREEN, 1)
		nxt.pressed.connect(func(): next.emit())
		_buttons.append(nxt)
	var again := PixelButton.new("PLAY AGAIN", Pal.YELLOW, 1)
	again.pressed.connect(func(): replay.emit())
	_buttons.append(again)
	var back := PixelButton.new("LEVELS", Pal.ORANGE, 1)
	back.pressed.connect(func(): menu.emit())
	_buttons.append(back)
	var share := PixelButton.new("SHARE", Pal.LILAC, 1)
	share.pressed.connect(_share)
	_buttons.append(share)
	for b in _buttons:
		b.size = Vector2(90, 18)
		add_child(b)
	_layout()
	get_viewport().size_changed.connect(_layout)
	_buttons[0].grab_focus.call_deferred()
	Sfx.play("win")


var _shared_t := 0.0


## Your result as a line of text: the phone's share sheet where there is one, else the clipboard.
func share_text() -> String:
	var lv: int = result.get("level", 1)
	var stars: int = result.get("stars", 0)
	var t: float = result.get("time", 0.0)
	var where := "Chapter %d" % lv
	if lv >= Levels.GUILD_FROM:
		where = "Git + AI %d" % (lv - Levels.GUILD_FROM + 1)
	elif lv >= Levels.ACADEMY_FROM:
		where = "Academy %d" % (lv - Levels.ACADEMY_FROM + 1)
	elif lv >= Levels.RIDDLES_FROM:
		where = "Riddle %d" % (lv - Levels.RIDDLES_FROM + 1)
	elif lv >= Levels.TRIALS_FROM:
		where = "Dungeon trial %d" % (lv - Levels.TRIALS_FROM + 1)
	return "A Git Story - %s, %s: %s%s in %d:%02d. Learning git, one spell at a time." % [
		where, str(result.get("name", "")).capitalize(), "★".repeat(stars), "☆".repeat(3 - stars), int(t) / 60, int(t) % 60]


func _share() -> void:
	var text := share_text()
	DisplayServer.clipboard_set(text)
	if OS.has_feature("web"):
		var js := JSON.stringify(text)
		JavaScriptBridge.eval("(navigator.share ? navigator.share({text: %s}) : navigator.clipboard.writeText(%s)).catch(function(){})" % [js, js], true)
	_shared_t = 2.0
	Sfx.play("click")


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
	_shared_t = maxf(0.0, _shared_t - delta)
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(Pal.INK, minf(_time * 2.0, 0.72)))
	var pw := minf(320.0, vp.x - 8.0)
	var panel := Rect2(round(vp.x * 0.5 - pw * 0.5), round(vp.y * 0.5 - 104), pw, 206)
	# A leather-bound tome: dark cover, gold trim and corner studs, a parchment strip inside.
	var rise := maxf(0.0, 1.0 - _time * 4.0) * 30.0
	panel.position.y += round(rise)
	draw_rect(Rect2(panel.position + Vector2(0, 4), panel.size), Pal.INK)
	draw_rect(panel.grow(2), Pal.INK)
	draw_rect(panel.grow(1), Pal.GOLD.darkened(0.35))
	draw_rect(panel, Color("3a2418"))
	draw_rect(panel.grow(-3), Color("4a2e1e"))
	draw_rect(Rect2(panel.position + Vector2(3, 3), Vector2(panel.size.x - 6, 1)), Color(Pal.GOLD, 0.5))
	draw_rect(Rect2(panel.position + Vector2(3, panel.size.y - 4), Vector2(panel.size.x - 6, 1)), Color(Pal.GOLD, 0.5))
	for corner in [panel.position, Vector2(panel.end.x - 6, panel.position.y), Vector2(panel.position.x, panel.end.y - 6), panel.end - Vector2(6, 6)]:
		draw_rect(Rect2(corner, Vector2(6, 6)), Pal.INK)
		draw_rect(Rect2(corner + Vector2(1, 1), Vector2(4, 4)), Pal.GOLD)
		draw_rect(Rect2(corner + Vector2(1, 1), Vector2(2, 1)), Pal.WHITE)
	var cx := vp.x * 0.5
	# A red ribbon behind the title, with notched tails.
	var rb := Rect2(panel.position.x + 14, panel.position.y + 6, panel.size.x - 28, 24)
	for side in [-1, 1]:
		var tx := rb.position.x - 10 if side < 0 else rb.end.x - 2
		draw_rect(Rect2(tx, rb.position.y + 5, 12, rb.size.y), Pal.INK)
		draw_rect(Rect2(tx + 1, rb.position.y + 6, 10, rb.size.y - 2), Pal.RED.darkened(0.35))
		var nx := tx if side < 0 else tx + 12
		draw_colored_polygon(PackedVector2Array([Vector2(nx, rb.position.y + 5), Vector2(nx + 6 * side * -1 + (0 if side < 0 else 0), rb.position.y + 5 + rb.size.y * 0.5), Vector2(nx, rb.end.y + 5)]), Pal.INK)
	draw_rect(rb.grow(1), Pal.INK)
	draw_rect(rb, Pal.RED.darkened(0.1))
	draw_rect(Rect2(rb.position, Vector2(rb.size.x, 2)), Pal.RED.lightened(0.2))
	var title: String = result.get("title", "PUSHED TO GITHUB!" if result.get("goal_kind", "cloud") == "cloud" else "COMMIT SAVED!")
	var ts := 2 if PixelFont.width(title, 2) < panel.size.x - 8 else 1
	PixelFont.draw_title(self, cx, panel.position.y + (10 if ts == 2 else 14), title, Pal.WHITE, Pal.GOLD, ts)
	# Stars pop in one by one.
	var stars: int = result.get("stars", 1)
	for i in 3:
		var t := _time - 0.4 - i * 0.25
		var s := 3 if t > 0.0 else 0
		if s == 0:
			continue
		var tex := Sprites.star()
		var earned := i < stars
		# Earned stars land big and settle; each one rings and throws sparks.
		var k := clampf(t / 0.18, 0.0, 1.0)
		var scale := lerpf(2.0, 1.0, k) if earned else 1.0
		if earned and k >= 1.0 and t < 0.32:
			scale = 1.0 + sin((t - 0.18) / 0.14 * PI) * 0.15
		var sz := 21.0 * scale
		var center := Vector2(cx - 30 + i * 30, panel.position.y + 44)
		if earned and _popped <= i:
			_popped = i + 1
			Sfx.play("star")
		if earned and t < 0.7:
			for sp in 8:
				var ang := sp * TAU / 8.0 + i
				var d := t * 70.0
				draw_rect(Rect2(center + Vector2(cos(ang), sin(ang)) * d, Vector2(2, 2)), Color(Pal.YELLOW, 1.0 - t / 0.7))
		var c := Color.WHITE if earned else Color(0.22, 0.2, 0.28)
		draw_texture_rect(tex, Rect2(center - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, c)
	var y := panel.position.y + 66
	var lv: int = result.get("level", 1)
	var kind := "GIT + AI %d" % (lv - Levels.GUILD_FROM + 1) if lv >= Levels.GUILD_FROM else "ACADEMY %d" % (lv - Levels.ACADEMY_FROM + 1) if lv >= Levels.ACADEMY_FROM else "RIDDLE %d" % (lv - Levels.RIDDLES_FROM + 1) if lv >= Levels.RIDDLES_FROM else ("TRIAL %d" % (lv - Levels.TRIALS_FROM + 1) if lv >= Levels.TRIALS_FROM else "CHAPTER %d" % lv)
	var rows := [
		[kind, result.get("name", ""), Pal.GOLD],
		["TIME", ("NEW RECORD!  " if result.get("record", false) else "") + "%d:%02d" % [int(result.get("time", 0.0)) / 60, int(result.get("time", 0.0)) % 60], Pal.YELLOW if result.get("record", false) else Pal.PAPER],
		["COMMANDS", str(result.get("commands", 0)), Pal.PAPER] if int(result.get("budget", 0)) == 0 else ["SPELLS", "%d / %d" % [result.get("spells", 0), result.get("budget", 0)], Pal.GREEN if int(result.get("spells", 0)) <= int(result.get("budget", 0)) else Pal.RED],
		["ERRORS", str(result.get("errors", 0)), Pal.GREEN if result.get("errors", 0) == 0 else Pal.RED],
		["COMMITS", str(result.get("commits", 0)), Pal.ORANGE],
	]
	if int(result.get("place", 0)) > 0:
		var pl: int = result.place
		var suffix: String = ["ST", "ND", "RD"][pl - 1] if pl <= 3 else "TH"
		rows.insert(1, ["PARTY RACE", "%d%s OF %d" % [pl, suffix, int(result.get("party", 1))], Pal.GOLD if pl == 1 else Pal.LILAC])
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
	if tip == "" and not Layout.portrait:
		# On phones the Chronicler says this above the tome instead.
		tip = Story.win(lv)
	if stars < 3:
		tip = "Can you earn all three stars?"
	var max_chars := int((panel.size.x - 8) / PixelFont.ADVANCE)
	for l in _wrap(tip, max_chars):
		PixelFont.draw_centered(self, cx, y, l, Pal.YELLOW)
		y += 10
	var rule := "3 stars: no errors. 2 stars: 3 or fewer."
	if int(result.get("budget", 0)) > 0:
		rule = "3 stars: within %d spells, no errors. Looking (status, log) is free." % int(result.get("budget", 0))
	elif float(result.get("par", 0.0)) > 0.0:
		rule = "3 stars: under %d:%02d with no errors." % [int(result.par) / 60, int(result.par) % 60]
	if stars < 3:
		for l in _wrap(rule, max_chars):
			PixelFont.draw_centered(self, cx, y, l, Color(Pal.DUSK, 0.9))
			y += 10
	_chronicler_verdict(vp, panel)
	if _shared_t > 0.0:
		var b: PixelButton = _buttons[-1]
		var msg := "SHARED!" if OS.has_feature("web") else "COPIED!"
		_draw_shared(b, msg)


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


func _draw_shared(b: PixelButton, msg: String) -> void:
	var a := minf(1.0, _shared_t * 2.0)
	var at := b.position + Vector2(b.size.x * 0.5, -10 - (2.0 - _shared_t) * 4.0)
	PixelFont.draw_centered(self, at.x, at.y, msg, Color(Pal.YELLOW, a), 1, Pal.INK)


## On phones there's room above the tome for the Chronicler's closing words on the chapter.
func _chronicler_verdict(vp: Vector2, panel: Rect2) -> void:
	if not Layout.portrait:
		return
	var lv: int = result.get("level", 1)
	var words := Story.win(lv)
	if words == "":
		return
	var a := clampf((_time - 0.6) * 2.0, 0.0, 1.0)
	if a <= 0.0:
		return
	var rows := _wrap(words, int((panel.size.x - 64) / PixelFont.ADVANCE))
	var h := rows.size() * 10 + 10.0
	# The Chronicler himself, floating beside his words.
	var top_y: float = panel.position.y - h - 10
	Sprites.draw_char(self, "CHRON", "f%d" % (int(_time * 5.0) % 4), Vector2(panel.position.x + 16, top_y + maxf(h, 40.0) - 4), false, 1.0, Color(1, 1, 1, a))
	# Floating words above the tome, no panel: pale text with a dark outline.
	var shown := int((_time - 0.6) * 40.0)
	var y: float = panel.position.y - h - 10
	for r in rows:
		if shown <= 0:
			break
		var part := String(r).substr(0, shown)
		var x: float = round(vp.x * 0.5 + 14 - PixelFont.width(r) * 0.5)
		for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
			PixelFont.draw(self, Vector2(x, y) + o, part, Color(Pal.INK, 0.9 * a))
		PixelFont.draw(self, Vector2(x, y), part, Color(Pal.PAPER, a))
		shown -= String(r).length() + 1
		y += 10

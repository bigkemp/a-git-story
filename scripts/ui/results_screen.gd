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
	var back := PixelButton.new("CHAPTERS", Pal.ORANGE, 1)
	back.pressed.connect(func(): menu.emit())
	_buttons.append(back)
	var share := PixelButton.new("SHARE", Pal.LILAC, 1)
	share.pressed.connect(_share)
	_buttons.append(share)
	for b in _buttons:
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
	var where := Levels.place_name(lv)
	t = t
	return "A Git Story - %s, %s: %s%s. Learning git, one spell at a time. https://bigkemp.github.io/a-git-story/" % [
		where, str(result.get("name", "")).capitalize(), "★".repeat(stars), "☆".repeat(3 - stars)]


func _share() -> void:
	var text := share_text()
	DisplayServer.clipboard_set(text)
	if OS.has_feature("web"):
		var js := JSON.stringify(text)
		JavaScriptBridge.eval("(navigator.share ? navigator.share({text: %s}) : navigator.clipboard.writeText(%s)).catch(function(){})" % [js, js], true)
	_shared_t = 2.0
	Sfx.play("click")


## Where everything goes, worked out once from the screen size and the result, so the drawing and
## the buttons always agree: a tome sized to its contents, centred, with the buttons inside it.
## The results title: one big line, or two big lines when one would have to shrink to small print.
func _title_rows(title: String, panel_w: float) -> Array:
	if PixelFont.width(title, 2) + 40 < panel_w:
		return [[title], 2]
	if title.contains(" "):
		var words := title.split(" ")
		var best := 1
		for k in range(1, words.size()):
			if absi(" ".join(words.slice(0, k)).length() - " ".join(words.slice(k)).length()) < absi(" ".join(words.slice(0, best)).length() - " ".join(words.slice(best)).length()):
				best = k
		var two := [" ".join(words.slice(0, best)), " ".join(words.slice(best))]
		if PixelFont.width(two[0], 2) + 40 < panel_w and PixelFont.width(two[1], 2) + 40 < panel_w:
			return [two, 2]
	return [[title], 1]


func _geom() -> Dictionary:
	var vp := get_viewport_rect().size
	var portrait := Layout.portrait
	var pw := minf(228.0 if portrait else 300.0, vp.x - 12.0)
	var pad := 10.0
	var inner := pw - pad * 2
	var g := {"vp": vp, "pw": pw, "pad": pad, "inner": inner}
	var y := 20.0                               # below the ribbon, which overhangs the top edge
	var t_rows: Array = _title_rows(result.get("title", "PUSHED TO GITHUB!" if result.get("goal_kind", "cloud") == "cloud" else "COMMIT SAVED!"), pw)[0]
	y += (PixelFont.height(2) + 3.0) * (t_rows.size() - 1)
	g.stars_y = y + 12.0
	y += 28.0
	g.name_y = y
	y += 14.0
	g.rule1_y = y
	y += 6.0
	# Stat cells: as many per row as fit.
	var cells := _cells()
	var min_w := 46.0
	var cols := mini(cells.size(), maxi(1, int((inner + 6.0) / (min_w + 6.0))))
	var rows := int(ceil(cells.size() / float(cols)))
	g.cells = cells
	g.cols = cols
	g.cell_y = y
	g.cell_h = 24.0
	y += rows * (g.cell_h + 4.0) - 4.0 + 8.0
	# The lesson, on a parchment strip.
	var max_chars := int((inner - 12.0) / PixelFont.ADVANCE)
	g.tip = _wrap(_tip(), max_chars)
	g.rule = _wrap(_rule(), max_chars) if int(result.get("stars", 1)) < 3 else []
	g.tip_y = y
	g.tip_h = (g.tip.size() + g.rule.size()) * 10.0 + 8.0 if not (g.tip.is_empty() and g.rule.is_empty()) else 0.0
	y += g.tip_h + (10.0 if g.tip_h > 0.0 else 2.0)
	# Buttons: the main one wide, the others in a row beneath.
	g.btn_y = y
	var main_h := 24.0 if portrait else 20.0
	var sub_h := 22.0 if portrait else 18.0
	g.main_h = main_h
	g.sub_h = sub_h
	y += main_h + 6.0 + sub_h + pad + 2.0
	var ph := y
	var top := round(vp.y * 0.5 - ph * 0.5 + (22.0 if portrait else 6.0))
	if portrait:
		# Leave room above for the Chronicler's words.
		top = round(maxf(vp.y * 0.5 - ph * 0.5 + 24.0, 70.0))
	g.panel = Rect2(round(vp.x * 0.5 - pw * 0.5), top, pw, ph)
	return g


func _cells() -> Array:
	var portrait := Layout.portrait
	var out := []
	if int(result.get("budget", 0)) == 0:
		out.append(["CMDS" if portrait else "COMMANDS", str(result.get("commands", 0)), Pal.PAPER])
	else:
		var ok := int(result.get("spells", 0)) <= int(result.get("budget", 0))
		out.append(["SPELLS", "%d/%d" % [result.get("spells", 0), result.get("budget", 0)], Pal.GREEN if ok else Pal.RED])
	out.append(["ERRORS", str(result.get("errors", 0)), Pal.GREEN if result.get("errors", 0) == 0 else Pal.RED])
	out.append(["COMMITS", str(result.get("commits", 0)), Pal.ORANGE])
	if int(result.get("place", 0)) > 0:
		var pl: int = result.place
		var suffix: String = ["ST", "ND", "RD"][pl - 1] if pl <= 3 else "TH"
		out.insert(0, ["RACE", "%d%s/%d" % [pl, suffix, int(result.get("party", 1))], Pal.GOLD if pl == 1 else Pal.LILAC])
	return out


const TIPS := {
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


func _tip() -> String:
	var lv: int = result.get("level", 1)
	if int(result.get("stars", 1)) < 3:
		return "Can you earn all three stars?"
	var tip: String = TIPS.get(lv, "")
	if tip == "" and not Layout.portrait:
		# On phones the Chronicler says this above the tome instead.
		tip = Story.win(lv)
	return tip


func _rule() -> String:
	if int(result.get("budget", 0)) > 0:
		return "3 stars: within %d spells, no errors. Looking (status, log) is free." % int(result.get("budget", 0))
	return "3 stars: no hearts lost. 2 stars: one lost."


func _layout() -> void:
	var g := _geom()
	var panel: Rect2 = g.panel
	var inner: float = g.inner
	var x0: float = panel.position.x + g.pad
	var y: float = panel.position.y + g.btn_y
	var main := _buttons[0] if _buttons.size() == 4 else null
	var rest: Array = _buttons.slice(1) if main else _buttons
	if main:
		var mw := minf(inner, 200.0 if Layout.portrait else 160.0)
		main.size = Vector2(mw, g.main_h)
		main.position = Vector2(round(panel.position.x + panel.size.x * 0.5 - mw * 0.5), y)
		y += g.main_h + 6.0
	var n := rest.size()
	var bw: float = floor((inner - 6.0 * (n - 1)) / n)
	var row_w: float = bw * n + 6.0 * (n - 1)
	var short := {"PLAY AGAIN": "AGAIN"}
	for i in n:
		var b: PixelButton = rest[i]
		if Layout.portrait and short.has(b.text):
			b.text = short[b.text]
		b.size = Vector2(bw, g.sub_h)
		b.position = Vector2(round(x0 + (inner - row_w) * 0.5 + i * (bw + 6.0)), y)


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
	var g := _geom()
	var vp: Vector2 = g.vp
	draw_rect(Rect2(Vector2.ZERO, vp), Color(Pal.INK, minf(_time * 2.0, 0.78)))
	var panel: Rect2 = g.panel
	if Layout.portrait:
		# Phones: the Chronicler's verdict floats up here, and the dimmed narrator line under it
		# said the same words, so the two read as one crossed-out sentence. Darken that band.
		var band := Rect2(0, 0, vp.x, maxf(0.0, panel.position.y - 16.0))
		draw_rect(band, Color(Pal.INK, minf(_time * 2.0, 1.0) * 0.8))
		for i in 6:
			draw_rect(Rect2(0, band.end.y + i * 2, vp.x, 2), Color(Pal.INK, minf(_time * 2.0, 1.0) * 0.8 * (1.0 - (i + 1) / 7.0)))
	var cx: float = round(panel.position.x + panel.size.x * 0.5)
	# A leather-bound tome: dark cover, gold trim and corner studs.
	draw_rect(Rect2(panel.position + Vector2(0, 5), panel.size), Color(Pal.INK, 0.8))
	draw_rect(panel.grow(2), Pal.INK)
	draw_rect(panel.grow(1), Pal.GOLD.darkened(0.35))
	draw_rect(panel, Color("3a2418"))
	draw_rect(panel.grow(-3), Color("4a2e1e"))
	# Leather grain: faint horizontal streaks.
	for i in int(panel.size.y / 7):
		var gy := panel.position.y + 6 + i * 7 + (i * 37 % 3)
		var gx := panel.position.x + 6 + (i * 53 % 40)
		draw_rect(Rect2(gx, gy, minf(30.0 + (i * 29 % 60), panel.size.x - 20.0), 1), Color("553522", 0.6))
	draw_rect(Rect2(panel.position + Vector2(3, 3), Vector2(panel.size.x - 6, 1)), Color(Pal.GOLD, 0.45))
	draw_rect(Rect2(panel.position + Vector2(3, panel.size.y - 4), Vector2(panel.size.x - 6, 1)), Color(Pal.GOLD, 0.45))
	for corner in [panel.position, Vector2(panel.end.x - 6, panel.position.y), Vector2(panel.position.x, panel.end.y - 6), panel.end - Vector2(6, 6)]:
		draw_rect(Rect2(corner, Vector2(6, 6)), Pal.INK)
		draw_rect(Rect2(corner + Vector2(1, 1), Vector2(4, 4)), Pal.GOLD)
		draw_rect(Rect2(corner + Vector2(1, 1), Vector2(2, 1)), Pal.WHITE)
	# The title on a red ribbon that overhangs the top edge, notched tails behind it.
	var title: String = result.get("title", "PUSHED TO GITHUB!" if result.get("goal_kind", "cloud") == "cloud" else "COMMIT SAVED!")
	var tr2 := _title_rows(title, panel.size.x)
	var rows: Array = tr2[0]
	var ts: int = tr2[1]
	var widest := 0
	for r in rows:
		widest = maxi(widest, PixelFont.width(r, ts))
	var rw := minf(float(widest) + 36.0, panel.size.x + 12.0)
	var rh := (22.0 if ts == 2 else 16.0) + (PixelFont.height(2) + 3.0) * (rows.size() - 1)
	# Two lines grow the ribbon down into the tome (_geom leaves room), never up over the verdict.
	var rb := Rect2(round(cx - rw * 0.5), panel.position.y - (11.0 if rows.size() > 1 else rh * 0.5) + 2.0, rw, rh)
	for side in [-1, 1]:
		var tx: float = rb.position.x - 12.0 if side < 0 else rb.end.x
		var tr := Rect2(tx, rb.position.y + 5, 12, rb.size.y)
		draw_rect(tr.grow(1), Pal.INK)
		draw_rect(tr, Pal.RED.darkened(0.4))
		var nx: float = tr.position.x if side < 0 else tr.end.x
		var nd: float = 5.0 * (1 if side < 0 else -1)
		draw_colored_polygon(PackedVector2Array([Vector2(nx - side, tr.position.y - 1), Vector2(nx + nd, tr.position.y + tr.size.y * 0.5), Vector2(nx - side, tr.end.y + 1)]), Pal.INK)
	draw_rect(rb.grow(1), Pal.INK)
	draw_rect(rb, Pal.RED.darkened(0.1))
	draw_rect(Rect2(rb.position, Vector2(rb.size.x, 2)), Pal.RED.lightened(0.25))
	draw_rect(Rect2(rb.position.x, rb.end.y - 2, rb.size.x, 2), Pal.RED.darkened(0.35))
	var th := PixelFont.height(ts)
	var block := th * rows.size() + 3.0 * (rows.size() - 1)
	for i in rows.size():
		PixelFont.draw_title(self, cx, round(rb.position.y + (rh - block) * 0.5 + i * (th + 3.0)), rows[i], Pal.WHITE, Pal.GOLD, ts)
	# Stars pop in one by one.
	var stars: int = result.get("stars", 1)
	var sy: float = panel.position.y + g.stars_y
	for i in 3:
		var t := _time - 0.4 - i * 0.25
		if t <= 0.0:
			continue
		var earned := i < stars
		var base := 23 if i == 1 else 19
		var tex := Sprites.big_star(base, earned)
		var k := clampf(t / 0.18, 0.0, 1.0)
		var sc := lerpf(2.0, 1.0, k) if earned else 1.0
		if earned and k >= 1.0 and t < 0.32:
			sc = 1.0 + sin((t - 0.18) / 0.14 * PI) * 0.15
		var sz := round(base * sc)
		var center := Vector2(round(cx - 27 + i * 27), round(sy - (3.0 if i == 1 else 0.0)))
		if earned and _popped <= i:
			_popped = i + 1
			Sfx.play("star")
		if earned and t < 0.7:
			for sp in 8:
				var ang := sp * TAU / 8.0 + i
				var d := t * 70.0
				draw_rect(Rect2(center + Vector2(cos(ang), sin(ang)) * d, Vector2(2, 2)), Color(Pal.YELLOW, 1.0 - t / 0.7))
		if earned:
			# A soft warm glow behind an earned star.
			draw_circle(center, base * 0.6, Color(Pal.YELLOW, 0.06))
		draw_texture_rect(tex, Rect2((center - Vector2(sz, sz) * 0.5).round(), Vector2(sz, sz)), false)
	# Which page this was: "CHAPTER 1 - FIRST COMMIT".
	var lv: int = result.get("level", 1)
	var kind := "ACTIONS %d" % (lv - Levels.ACTIONS_FROM + 1) if lv >= Levels.ACTIONS_FROM else "GIT + AI %d" % (lv - Levels.GUILD_FROM + 1) if lv >= Levels.GUILD_FROM else "ACADEMY %d" % (lv - Levels.ACADEMY_FROM + 1) if lv >= Levels.ACADEMY_FROM else "RIDDLE %d" % (lv - Levels.RIDDLES_FROM + 1) if lv >= Levels.RIDDLES_FROM else ("TRIAL %d" % (lv - Levels.TRIALS_FROM + 1) if lv >= Levels.TRIALS_FROM else "CHAPTER %d" % lv)
	var nm := str(result.get("name", ""))
	var ny: float = panel.position.y + g.name_y
	var kw: int = PixelFont.width(kind + "  ")
	var full: int = kw + PixelFont.width(nm)
	if full <= g.inner:
		var nx0: float = round(cx - full * 0.5)
		PixelFont.draw(self, Vector2(nx0, ny), kind, Pal.DUSK)
		PixelFont.draw(self, Vector2(nx0 + kw, ny), nm, Pal.GOLD)
	else:
		PixelFont.draw_centered(self, cx, ny, nm, Pal.GOLD)
	# A gold rule with a diamond.
	var ry: float = panel.position.y + g.rule1_y
	draw_rect(Rect2(panel.position.x + g.pad + 10, ry, g.inner - 20, 1), Color(Pal.GOLD, 0.35))
	draw_rect(Rect2(cx - 2, ry - 2, 5, 5), Pal.INK)
	draw_rect(Rect2(cx - 1, ry - 1, 3, 3), Pal.GOLD)
	# Stat cells, each a little inset plate: label above, value below.
	var cells: Array = g.cells
	var cols: int = g.cols
	for i in cells.size():
		var row := i / cols
		var in_row := mini(cols, cells.size() - row * cols)
		var cw: float = floor((float(g.inner) - 6.0 * (cols - 1)) / cols)
		var row_w: float = cw * in_row + 6.0 * (in_row - 1)
		var col := i % cols
		var r := Rect2(round(cx - row_w * 0.5 + col * (cw + 6.0)), panel.position.y + g.cell_y + row * (g.cell_h + 4.0), cw, g.cell_h)
		var a := clampf((_time - 0.25 - i * 0.06) * 5.0, 0.0, 1.0)
		draw_rect(r.grow(1), Color(Pal.INK, 0.7 * a))
		draw_rect(r, Color("2c1a10", a))
		draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color(Pal.GOLD, 0.25 * a))
		var c: Array = cells[i]
		PixelFont.draw_centered(self, r.position.x + r.size.x * 0.5, r.position.y + 3, c[0], Color(Pal.DUSK, a))
		PixelFont.draw_centered(self, r.position.x + r.size.x * 0.5, r.position.y + 13, c[1], Color(c[2], a), 1, Color(Pal.INK, a))
	# The lesson on a parchment strip, then how to earn the stars.
	if g.tip_h > 0.0:
		var pr := Rect2(panel.position.x + g.pad, panel.position.y + g.tip_y, g.inner, g.tip_h)
		draw_rect(pr.grow(1), Pal.INK)
		draw_rect(pr, Color("e8d3a6"))
		draw_rect(Rect2(pr.position, Vector2(pr.size.x, 1)), Color("f6e7c4"))
		draw_rect(Rect2(pr.position.x, pr.end.y - 2, pr.size.x, 2), Color("c9ab78"))
		var ty := pr.position.y + 4
		for l in g.tip:
			PixelFont.draw_centered(self, cx, ty, l, Color("3a2418"))
			ty += 10
		for l in g.rule:
			PixelFont.draw_centered(self, cx, ty, l, Color("7a5638"))
			ty += 10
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

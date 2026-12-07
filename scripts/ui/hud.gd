class_name Hud
extends Control

## The level's heads-up display: the goal at the top left, a live `git status` card at the top
## right, a key hint, and short toasts in the middle.

var repo: GitRepo
var goal := "PUSH TO GITHUB"
var level_name := "LEVEL 1 - FIRST PUSH"
var touch_mode := false
## Shown under the goal on levels that use GitHub, so the address is always in view.
var github_url := ""
var errors := 0
var elapsed := 0.0
var steps_done: Array = []  # labels of built steps, in order
var _toast := ""
var _toast_color := Pal.WHITE
var _toast_t := 0.0
var _toast_len := 1.0
var _time := 0.0
var _intro := 3.0
var pause_rect := Rect2()
## The narrator's queue: lines type out one by one in a box at the top.
var _say: Array = []
var _say_t := 0.0
var _say_bottom := 0.0


## The chapter on screen, to count friends in it.
var level_id := 0
## The narrator's clue for the next step, shown whenever nothing new is being said.
var quest_line := ""
var _goal_bottom := 36.0
var _idle_t := 0.0
## Riddles: the spell budget, and spells cast so far.
var budget := 0
var spells := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Queue narrator lines.
func narrate(lines: Array) -> void:
	for l in lines:
		if str(l) != "":
			_say.append(str(l))
	# Don't fall far behind a quick player: skip to the newest few lines.
	while _say.size() > 3:
		_say.pop_front()
		_say_t = 0.0


func toast(text: String, color: Color = Pal.WHITE, duration: float = 1.6) -> void:
	_toast = text
	_toast_color = color
	_toast_t = duration
	_toast_len = duration


func _process(delta: float) -> void:
	size = get_viewport_rect().size
	_time += delta
	_toast_t -= delta
	if not _say.is_empty():
		if _say_t == 0.0:
			Sfx.say(_say[0])
		_say_t += delta
		if _say_t > _say_len(_say[0]):
			_say.pop_front()
			_say_t = 0.0
	_intro -= delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	_draw_goal()
	if not Layout.portrait:
		_draw_status(w)
	if not touch_mode and elapsed < 40.0:
		var hint := "ENTER: TERMINAL   ARROWS/WASD: MOVE   SPACE: JUMP"
		PixelFont.draw(self, Vector2(6, size.y - 11), hint, Color(Pal.PAPER, 0.55), 1, Pal.INK)
	# Intro card.
	if _intro > 0.0:
		# A band that unrolls from the centre, gold rules either side, the title, then the goal.
		var a := clampf(_intro, 0.0, 1.0)
		var open := clampf((3.0 - _intro) * 4.0, 0.0, 1.0)
		var cy := size.y * 0.36
		var bw := w * open
		draw_rect(Rect2(w * 0.5 - bw * 0.5, cy - 6, bw, 38), Color(Pal.INK, 0.8 * a))
		draw_rect(Rect2(w * 0.5 - bw * 0.5, cy - 6, bw, 1), Color(Pal.GOLD, 0.7 * a))
		draw_rect(Rect2(w * 0.5 - bw * 0.5, cy + 31, bw, 1), Color(Pal.GOLD, 0.7 * a))
		if open >= 1.0:
			var tw := PixelFont.width(level_name, 1 if Layout.portrait else 2) * 0.5 + 10
			for side in [-1, 1]:
				var x0: float = w * 0.5 + side * tw
				draw_rect(Rect2(minf(x0, x0 + side * 30), cy + 3, 30, 1), Color(Pal.GOLD, a))
				draw_rect(Rect2(x0 + side * 32 - 1, cy + 2, 3, 3), Color(Pal.GOLD, a))
			PixelFont.draw_title(self, w * 0.5, cy, level_name, Color(Pal.WHITE, a), Color(Pal.GOLD, a), 1 if Layout.portrait else 2)
			var ga := clampf((2.6 - _intro) * 3.0, 0.0, 1.0) * a
			PixelFont.draw_centered(self, w * 0.5, cy + 20, "GOAL: " + goal, Color(Pal.GREEN, ga), 1, Color(Pal.INK, ga))
	if size.y > size.x and not Layout.portrait:
		PixelFont.draw_centered(self, w * 0.5, size.y * 0.5 + 60, "TURN YOUR PHONE SIDEWAYS FOR MORE ROOM", Pal.YELLOW, 1, Pal.INK)
	_say_bottom = 0.0
	if not _say.is_empty():
		_idle_t = 0.0
		_draw_narrator(w)
	elif quest_line != "":
		# Between lines, the narrator's current clue stays up, so you always know what's next.
		_draw_narrator(w, true)
	if _toast_t > 0.0:
		_draw_toast(w)
	if Net.online():
		# The party badge: how many wizards are travelling together.
		var here := 1
		for p in Net.players.values():
			if int(p.get("level", -1)) == level_id:
				here += 1
		var label := "PARTY %d  HERE %d" % [Net.count(), here]
		var bw := PixelFont.width(label) + 8
		var by := size.y - (40.0 if touch_mode else 24.0)
		draw_rect(Rect2(4, by, bw, 11), Color(Pal.INK, 0.75))
		PixelFont.draw(self, Vector2(8, by + 2), label, Pal.LILAC)


const SAY_CPS := 38.0
var _clips := {}


func _clip_of(line: String) -> float:
	if not _clips.has(line):
		_clips[line] = Sfx.clip_length(line)
	return _clips[line]


## How long a line stays: typing time, then time to read it.
func _say_len(line: String) -> float:
	# A recorded line stays up until the voice is done, plus a beat to finish reading.
	var clip := _clip_of(line)
	if clip > 0.0:
		return clip + 1.4
	var typed := line.length() / SAY_CPS + 2.2 + line.length() * 0.03
	if Sfx.voice_on and not Sfx.muted:
		# Leave time for the spoken line too.
		typed = maxf(typed, line.split(" ").size() * 0.4 + 1.2)
	return typed


## The narrator: an old terminal with a face, and a parchment box where its words type out.
func _draw_narrator(w: float, idle: bool = false) -> void:
	var line: String = quest_line if idle else _say[0]
	var shown := line.length() if idle else mini(line.length(), int(_say_t * SAY_CPS))
	if not idle and _clip_of(line) > 0.0:
		# Words follow the voice (word timings when the clip has them).
		var pos := Sfx.voice_pos()
		shown = Sfx.chars_at(line, (pos if pos >= 0.0 else _say_t) + 0.15, _clip_of(line))
	var fade := 0.88 if idle else clampf((_say_len(line) - _say_t) * 3.0, 0.0, 1.0)
	if idle:
		# Fade back in gently after a line ends.
		_idle_t += get_process_delta_time()
		fade *= clampf(_idle_t * 2.0, 0.0, 1.0)
	var top := maxf(40.0, _goal_bottom + 4.0)
	var left := 4.0
	var right := w - 4.0
	if not Layout.portrait and repo != null:
		right = w - _status_width() - 10.0
	var icon_w := 22.0
	var max_chars := int((right - left - icon_w - 12.0) / PixelFont.ADVANCE)
	var rows := _wrap_words(line, max_chars)
	var box := Rect2(left, top, right - left, rows.size() * 9 + 9)
	var a := fade
	draw_rect(Rect2(box.position + Vector2(0, 2), box.size).grow(1), Color(Pal.INK, a))
	draw_rect(box.grow(1), Color(Pal.INK, a))
	draw_rect(box, Color(Pal.PAPER, a))
	draw_rect(Rect2(box.position, Vector2(box.size.x, 1)), Color(Pal.WHITE, 0.6 * a))
	draw_rect(Rect2(box.position.x, box.end.y - 2, box.size.x, 2), Color(Pal.PAPER_SHADE, a))
	# Rolled scroll ends on both sides.
	for sx in [box.position.x - 2, box.end.x - 1]:
		draw_rect(Rect2(sx - 1, box.position.y - 2, 4, box.size.y + 4), Color(Pal.INK, a))
		draw_rect(Rect2(sx, box.position.y - 1, 2, box.size.y + 2), Color(Pal.PAPER_SHADE, a))
		draw_rect(Rect2(sx, box.position.y - 1, 1, box.size.y + 2), Color(Pal.WHITE, 0.5 * a))
	# The narrator: a crystal ball on a little stand, swirling brighter while it speaks.
	var talking := shown < line.length()
	var orb := Vector2(box.position.x + 11, box.position.y + 9)
	var glow := 0.5 + 0.5 * sin(_time * (9.0 if talking else 2.0))
	draw_circle(orb, 7.5, Color(Pal.INK, a))
	draw_circle(orb, 6.5, Color(Pal.NAVY, a))
	draw_circle(orb, 5.0, Color(Pal.PURPLE.lerp(Pal.SKY_BLUE, glow), a * (0.55 + 0.35 * glow)))
	var sw := _time * (5.0 if talking else 1.5)
	for k in 3:
		var ang := sw + k * TAU / 3.0
		draw_rect(Rect2(orb + Vector2(cos(ang), sin(ang)) * 3.0 - Vector2(0.5, 0.5), Vector2(1, 1)), Color(Pal.WHITE, a * 0.8))
	draw_rect(Rect2(orb + Vector2(-3, -4), Vector2(2, 1)), Color(Pal.WHITE, a * 0.7))
	draw_rect(Rect2(orb.x - 5, orb.y + 6, 10, 3), Color(Pal.INK, a))
	draw_rect(Rect2(orb.x - 4, orb.y + 6, 8, 2), Color(Pal.WOOD, a))
	draw_rect(Rect2(orb.x - 4, orb.y + 6, 8, 1), Color(Pal.GOLD, a))
	# The words, typing out.
	var x := box.position.x + icon_w + 2
	var y := box.position.y + 5
	var left_chars := shown
	for r in rows:
		var part: String = r.substr(0, clampi(left_chars, 0, r.length()))
		PixelFont.draw(self, Vector2(x, y), part, Color(Pal.SOIL, a))
		left_chars -= r.length() + 1
		y += 9
	if shown >= line.length() and _say.size() > 1 and int(_time * 3.0) % 2 == 0:
		draw_rect(Rect2(box.end.x - 8, box.end.y - 6, 4, 2), Color(Pal.RUST, a))
	_say_bottom = box.end.y + 2


static func _wrap_words(text: String, n: int) -> Array:
	var out: Array = []
	var line := ""
	for word in text.split(" "):
		if line.length() + word.length() + 1 > n and line != "":
			out.append(line)
			line = word
		else:
			line = word if line == "" else line + " " + word
	if line != "":
		out.append(line)
	return out


func _status_width() -> float:
	var bw := PixelFont.width(repo.head) + 6
	var cw := maxf(120.0, 92.0 + bw)
	if repo.merging():
		cw = maxf(cw, PixelFont.width("MERGING " + repo.merge_branch) + 12)
	return cw


## A ribbon banner that drops in, holds, then fades: folded tails in a darker shade.
func _draw_toast(w: float) -> void:
	var age := _toast_len - _toast_t
	var a2 := clampf(_toast_t * 2.0, 0.0, 1.0)
	var drop := clampf(age * 8.0, 0.0, 1.0)
	var top := size.y * 0.18 if Layout.portrait else size.y * 0.24
	top = maxf(top, _say_bottom + 10)
	var ty := round(top - (1.0 - drop) * 10.0 - (1.0 - a2) * 4.0)
	var sc := 1 if Layout.portrait and PixelFont.width(_toast, 2) > w - 40 else 2
	var tw := PixelFont.width(_toast, sc)
	var h := 12 + 7 * sc
	var band := Rect2(round(w * 0.5 - tw * 0.5 - 10), ty - 5, tw + 20, h)
	var dark := Color(_toast_color.darkened(0.55), a2)
	var mid := Color(_toast_color.darkened(0.3), a2)
	var ink := Color(Pal.INK, a2)
	# Tails, tucked behind the band.
	for side in [-1, 1]:
		var tx := band.position.x - 10 if side < 0 else band.end.x + 2
		var tail := Rect2(tx, band.position.y + 4, 8, h)
		draw_rect(tail.grow(1), ink)
		draw_rect(tail, dark)
		var notch_x := tail.position.x if side < 0 else tail.end.x - 3
		draw_rect(Rect2(notch_x, tail.position.y + h * 0.5 - 2, 3, 4), ink)
	draw_rect(Rect2(band.position + Vector2(0, 2), band.size).grow(1), ink)
	draw_rect(band.grow(1), ink)
	draw_rect(band, mid)
	draw_rect(Rect2(band.position, Vector2(band.size.x, 2)), Color(_toast_color.lightened(0.2), a2))
	draw_rect(Rect2(band.position.x, band.end.y - 2, band.size.x, 2), dark)
	# A sparkle sweeping across as it lands.
	if age < 0.6:
		var sx := band.position.x + band.size.x * (age / 0.6)
		draw_rect(Rect2(round(sx), band.position.y + 2, 2, band.size.y - 4), Color(Pal.WHITE, 0.35 * a2))
	PixelFont.draw_centered(self, w * 0.5, ty + 1, _toast, Color(Pal.WHITE, a2), sc, ink)


func _draw_goal() -> void:
	var r := Rect2(4, 4, maxf(150.0, PixelFont.width(goal) + 42.0), 32)
	if Layout.portrait:
		r.size.x = size.x - 8 - (24 if touch_mode else 0)
	# A long goal on a narrow phone wraps onto a second line.
	var goal_lines := [goal]
	var avail := r.size.x - 38.0
	if PixelFont.width(goal) > avail:
		var words := goal.split(" ")
		var first := ""
		var i := 0
		while i < words.size() and PixelFont.width((first + " " + words[i]).strip_edges()) <= avail:
			first = (first + " " + words[i]).strip_edges()
			i += 1
		goal_lines = [first, " ".join(words.slice(i))]
		r.size.y += 9
	_panel(r)
	PixelFont.draw(self, r.position + Vector2(5, 4), "GOAL", Pal.DUSK)
	for gi in goal_lines.size():
		PixelFont.draw(self, r.position + Vector2(33, 4 + gi * 9), goal_lines[gi], Pal.GREEN)
	_goal_bottom = r.end.y
	# One pip per command built so far.
	var x := r.position.x + 5
	var y := r.end.y - 15
	var mins := int(elapsed) / 60
	var secs := int(elapsed) % 60
	PixelFont.draw(self, Vector2(x, y), "%d:%02d" % [mins, secs], Pal.PAPER_SHADE)
	x += 34
	for label in steps_done:
		var c: Color = Pal.COMMAND.get(label, Pal.WHITE)
		draw_rect(Rect2(x, y, 7, 7), Pal.INK)
		draw_rect(Rect2(x + 1, y + 1, 5, 5), c)
		x += 9
	if budget > 0:
		var sp := "SPELLS %d/%d" % [spells, budget]
		PixelFont.draw_right(self, r.end.x - 5 - (34 if errors > 0 else 0), y, sp, Pal.GOLD if spells <= budget else Pal.RED)
	if errors > 0:
		PixelFont.draw_right(self, r.end.x - 5, y, "ERR %d" % errors, Pal.RED)
	if github_url != "":
		var shown := github_url.trim_prefix("https://") if Layout.portrait else github_url
		var g := Rect2(4, r.end.y + 5, PixelFont.width(shown) + 54, 13)
		_panel(g)
		_goal_bottom = g.end.y
		PixelFont.draw(self, g.position + Vector2(5, 3), "GITHUB", Pal.LILAC)
		PixelFont.draw(self, g.position + Vector2(47, 3), shown, Pal.WHITE)
	if touch_mode:
		pause_rect = Rect2(r.end.x + 4, r.position.y, 20, 18)
		_panel(pause_rect)
		draw_rect(Rect2(pause_rect.position + Vector2(7, 5), Vector2(2, 8)), Pal.PAPER)
		draw_rect(Rect2(pause_rect.position + Vector2(11, 5), Vector2(2, 8)), Pal.PAPER)


## The status card as a couple of short lines, for the docked terminal in portrait.
func status_lines() -> Array:
	if repo == null:
		return []
	var top: Array = []
	if not repo.initialized:
		top.append(["not a git repo", Pal.DUSK])
	else:
		top.append([repo.head, Pal.GREEN if repo.head == GitRepo.BRANCH else Pal.TEAL])
		top.append(["commits: %d" % repo.commits.size(), Pal.ORANGE if repo.commits.size() > 0 else Pal.DUSK])
		if github_url != "":
			top.append(["remote: " + (repo.remotes.keys()[0] if not repo.remotes.is_empty() else "-"), Pal.SKY_BLUE if not repo.remotes.is_empty() else Pal.DUSK])
		if repo.merging():
			top.append(["MERGING", Pal.RED])
		elif repo.is_pushed() and github_url != "":
			top.append(["PUSHED", Pal.PURPLE])
	var files_line: Array = []
	var states := repo.files
	for f in states:
		var st: String = states[f]
		var tag := "?"
		var c := Pal.RED
		if not repo.initialized:
			tag = ""
			c = Pal.PAPER_SHADE
		else:
			match st:
				"conflict":
					tag = "U"
				"modified":
					tag = "M"
					c = Pal.ORANGE
				"staged":
					tag = "A"
					c = Pal.GREEN
				"committed":
					tag = "*"
					c = Pal.SKY_BLUE if repo.is_pushed() else Pal.ORANGE
		files_line.append([(tag + " " + f) if tag != "" else f, c])
	return [top, files_line]


func _draw_status(w: float) -> void:
	if repo == null:
		return
	var states := repo.files
	var bw := PixelFont.width(repo.head) + 6
	var cw := maxf(120.0, 92.0 + bw)
	if repo.merging():
		cw = maxf(cw, PixelFont.width("MERGING " + repo.merge_branch) + 12)
	var r := Rect2(w - cw - 4, 4, cw, 40 + states.size() * 9 + (9 if repo.merging() else 0))
	_panel(r)
	var x := r.position.x + 5
	var y := r.position.y + 4
	PixelFont.draw(self, Vector2(x, y), "~/hello-world", Pal.LILAC)
	if repo.initialized:
		var bc := Pal.GREEN if repo.head == GitRepo.BRANCH else Pal.TEAL
		draw_rect(Rect2(r.end.x - bw - 4, y - 1, bw, 9), Pal.shade(bc, 0.5))
		PixelFont.draw(self, Vector2(r.end.x - bw - 1, y), repo.head, Pal.WHITE)
	y += 11
	if repo.merging():
		PixelFont.draw(self, Vector2(x, y), "MERGING " + repo.merge_branch, Pal.RED)
		y += 9
	for f in states:
		var state: String = states[f]
		var tag := "?"
		var c := Pal.RED
		if not repo.initialized:
			tag = " "
			c = Pal.PAPER_SHADE
		elif state == "conflict":
			tag = "U"
			c = Pal.RED
		elif state == "modified":
			tag = "M"
			c = Pal.ORANGE
		elif state == "staged":
			tag = "A"
			c = Pal.GREEN
		elif state == "committed":
			tag = "*"
			c = Pal.SKY_BLUE if repo.is_pushed() else Pal.ORANGE
		PixelFont.draw(self, Vector2(x, y), tag, c)
		PixelFont.draw(self, Vector2(x + 10, y), f, c if repo.initialized else Pal.PAPER_SHADE)
		y += 9
	y += 2
	if not repo.initialized:
		PixelFont.draw(self, Vector2(x, y), "not a git repo", Pal.DUSK)
		return
	var remote_text := "remote: -"
	var rc := Pal.DUSK
	if not repo.remotes.is_empty():
		var n: String = repo.remotes.keys()[0]
		remote_text = "remote: " + n
		rc = Pal.SKY_BLUE
	if github_url != "":
		PixelFont.draw(self, Vector2(x, y), remote_text, rc)
		y += 9
	var commit_text := "commits: %d" % repo.commits.size()
	PixelFont.draw(self, Vector2(x, y), commit_text, Pal.ORANGE if repo.commits.size() > 0 else Pal.DUSK)
	if repo.is_pushed():
		PixelFont.draw_right(self, r.end.x - 5, y, "PUSHED", Pal.PURPLE)


func _panel(r: Rect2) -> void:
	# Dark leather, banded, with a bevel and gold corner brackets like a bound grimoire.
	draw_rect(Rect2(r.position + Vector2(0, 2), r.size), Pal.INK)
	draw_rect(r.grow(1), Pal.INK)
	var top := Color("2a201c")
	var low := Color("1a1412")
	for i in 3:
		var y0: float = r.position.y + floor(r.size.y * i / 3.0)
		var y1: float = r.position.y + floor(r.size.y * (i + 1) / 3.0)
		draw_rect(Rect2(r.position.x, y0, r.size.x, y1 - y0), Color(top.lerp(low, i / 2.0), 0.95))
	draw_rect(Rect2(r.position.x + 1, r.position.y, r.size.x - 2, 1), Pal.STONE_LIGHT)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Pal.VOID)
	draw_rect(Rect2(r.position.x + 2, r.position.y + 2, r.size.x - 4, 1), Color(Pal.GOLD, 0.12))
	var g := Pal.shade(Pal.GOLD, 0.1)
	var l := floorf(minf(5.0, r.size.y * 0.4))
	draw_rect(Rect2(r.position.x, r.position.y, l, 1), g)
	draw_rect(Rect2(r.position.x, r.position.y, 1, l), g)
	draw_rect(Rect2(r.end.x - l, r.position.y, l, 1), g)
	draw_rect(Rect2(r.end.x - 1, r.position.y, 1, l), g)
	draw_rect(Rect2(r.position.x, r.end.y - 1, l, 1), g)
	draw_rect(Rect2(r.position.x, r.end.y - l, 1, l), g)
	draw_rect(Rect2(r.end.x - l, r.end.y - 1, l, 1), g)
	draw_rect(Rect2(r.end.x - 1, r.end.y - l, 1, l), g)

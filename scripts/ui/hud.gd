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
## Three strikes: how many hearts are gone (0..3), and whether they belong to the whole party.
var lost := 0
var party_hearts := false
var _break := [-1.0, -1.0, -1.0]
var _tags: Array = []
## Set by the level while a death plays: sky darkness, lightning flash, race countdown, rewind.
var dark := 0.0
var flash := 0.0
var blame := 0.0
var countdown := 0.0
var rewinding := false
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
## Bottom of the level view on screen (above the docked terminal on a phone), set by the level.
var view_bottom := 0.0
var _goal_bottom := 36.0
## The party's shadows, for the race strip under the goal.
var ghosts: Ghosts
var _idle_t := 0.0
## Riddles: the spell budget, and spells cast so far.
var budget := 0
var spells := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


var _tint := 0.0


## Off the main branch the whole world takes on a faint amber-violet cast (and a thin frame of it
## at the edges), so you can feel which timeline you're standing in.
func _draw_branch_tint() -> void:
	if repo == null or not repo.initialized:
		return
	var off := repo.head != GitRepo.BRANCH
	_tint = move_toward(_tint, 1.0 if off else 0.0, get_process_delta_time() * 1.5)
	if _tint <= 0.0:
		return
	var h := Layout.game_h(size.y) if Layout.portrait else size.y
	var c := Color("ffb84d").lerp(Color("b07bff"), 0.35)
	draw_rect(Rect2(0, 0, size.x, h), Color(c, 0.07 * _tint))
	for i in 4:
		var a := 0.09 * _tint * (1.0 - i / 4.0)
		draw_rect(Rect2(0, i * 2, size.x, 2), Color(c, a))
		draw_rect(Rect2(0, h - (i + 1) * 2, size.x, 2), Color(c, a))
		draw_rect(Rect2(i * 2, 0, 2, h), Color(c, a))
		draw_rect(Rect2(size.x - (i + 1) * 2, 0, 2, h), Color(c, a))


## Queue narrator lines.
func narrate(lines: Array) -> void:
	var fresh: Array = []
	for l in lines:
		if str(l) != "":
			fresh.append(str(l))
	if fresh.is_empty():
		return
	if not _say.is_empty():
		# Still talking about a step the player has already passed: cut it off and jump straight
		# to the newest line, so the narrator never lags behind a quick player.
		_say.clear()
		Sfx.stop_voice()
		fresh = [fresh[-1]]
	_say.append_array(fresh)
	_say_t = 0.0


## Hearts gone so far. New losses crack and drop; going back to 0 refills them.
func set_lost(n: int) -> void:
	n = clampi(n, 0, 3)
	if n < lost:
		_break = [-1.0, -1.0, -1.0]
	for k in range(lost, n):
		_break[2 - k] = 0.0
	lost = n


## A floating "Name -1" tag under the hearts.
func tag(text: String, col: Color) -> void:
	_tags.append([text, col, 0.0])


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
		# On the web a clip may still be downloading: hold the line back a moment for it.
		if _say_t == 0.0 and _clip_wait < 1.5 and Sfx.clip_pending(_say[0]):
			_clip_wait += delta
		else:
			if _say_t == 0.0:
				_clips.erase(_say[0])
				_clip_wait = 0.0
				Sfx.say(_say[0])
			_say_t += delta
			if _say_t > _say_len(_say[0]):
				_say.pop_front()
				_say_t = 0.0
	_intro -= delta
	for i in 3:
		if _break[i] >= 0.0:
			_break[i] += delta
	for tg in _tags:
		tg[2] += delta
	_tags = _tags.filter(func(tg): return tg[2] < 1.4)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	_draw_branch_tint()
	if dark > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.02, 0.07, 0.5 * dark))
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, flash))
	_draw_goal()
	if not Layout.portrait:
		_draw_status(w)
	if not touch_mode and elapsed < 40.0:
		_draw_keys()
	# Intro card.
	if _intro > 0.0:
		# A band that unrolls from the centre, gold rules either side, the title, then the goal.
		var a := clampf(_intro, 0.0, 1.0)
		var open := clampf((3.0 - _intro) * 4.0, 0.0, 1.0)
		var cy := size.y * 0.36
		var bw := w * open
		# Dim the world a little behind the title while it is up.
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.06, 0.35 * a))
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
	if blame > 0.0:
		var bt := "BLAME: LINE 1 -> YOU"
		var bs := 2 if w >= 300 else 1
		var bw := bt.length() * 6.0 * bs + 16.0
		var by := round(size.y * 0.3)
		draw_rect(Rect2(round(w * 0.5 - bw * 0.5), by - 6, bw, 12 + 7 * bs), Color(Pal.INK, 0.75 * blame))
		PixelFont.draw_centered(self, w * 0.5, by, bt, Color(Pal.YELLOW, blame), bs, Color(Pal.INK, blame))
	if countdown > 0.0:
		var n := str(int(ceil(countdown)))
		var sub := "THE RACE GOES ON." if w < 300 else "BLAME FELL ON YOU. THE RACE GOES ON."
		var pw := maxf(sub.length() * 6.0, 120.0) + 16.0
		var plate := Rect2(round(w * 0.5 - pw * 0.5), round(size.y * 0.36) - 6, pw, 40)
		draw_rect(plate, Color(Pal.INK, 0.82))
		draw_rect(plate, Color(Pal.GREEN, 0.5), false, 1.0)
		PixelFont.draw_centered(self, w * 0.5, size.y * 0.36, "BACK IN " + n, Pal.GREEN, 2, Pal.INK)
		PixelFont.draw_centered(self, w * 0.5, size.y * 0.36 + 22, sub, Pal.PAPER, 1, Pal.INK)
	if rewinding:
		PixelFont.draw_centered(self, w * 0.5, size.y * 0.36, "<< REWINDING", Pal.WHITE, 2, Pal.INK)
	if _toast_t > 0.0:
		_draw_toast(w)


const SAY_CPS := 38.0
var _last_line := ""
var _clips := {}
var _clip_wait := 0.0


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
	# No flicker between lines: a spoken line stays solid to its end, and the standing clue only
	# fades in when it says something different from what was just on screen.
	var fade := 1.0
	if idle:
		if line != _last_line:
			_idle_t += get_process_delta_time()
			fade = clampf(_idle_t * 2.0, 0.0, 1.0)
			if fade >= 1.0:
				_last_line = line
	else:
		_last_line = line
	var top := maxf(6.0, _goal_bottom + 4.0)
	var left := 4.0
	var right := w - 4.0
	if not Layout.portrait and repo != null:
		right = w - _status_width() - 10.0
	# Floating words, no panel: pale text with a dark outline so it reads over any sky.
	# On an upright phone the words sit on a solid dark slate instead, in proportional letters,
	# because thin outlined text over a busy night sky was hard to scan on a small screen.
	var phone := Layout.portrait
	var rows: Array
	if phone:
		rows = _wrap_px(line, right - left - 24.0)
	else:
		rows = _wrap_words(line, int((right - left - (30.0 if idle else 8.0)) / PixelFont.ADVANCE))
	var a := fade
	var cx := (left + right) * 0.5
	var y: float = top + 3.0
	var left_chars := shown
	var ink := Color(Pal.INK, 0.9 * a)
	var col := Color(Pal.PAPER, a)
	if (idle or phone) and not rows.is_empty():
		# The standing clue sits in a quest pill: a dark slate band with a small scroll icon.
		var pw := 0.0
		for r in rows:
			pw = maxf(pw, _row_w(r, phone))
		var pill := Rect2(round(cx - pw * 0.5) - 16, y - 4, pw + 22, rows.size() * 10 + 5)
		var pa := a if idle else 1.0
		var fill := 0.72 if not phone else 0.94
		draw_rect(pill.grow(1), Color(Color("0d0a14"), 0.7 * pa if not phone else 0.95 * pa))
		draw_rect(pill, Color(Color("1c1830"), fill * pa))
		draw_rect(Rect2(pill.position.x + 2, pill.position.y, pill.size.x - 4, 1), Color(Color("c9a25a"), 0.6 * pa))
		draw_rect(Rect2(pill.position.x + 2, pill.end.y - 1, pill.size.x - 4, 1), Color(Color("6a4a2a"), 0.6 * pa))
		var sx: float = pill.position.x + 4
		var sy: float = pill.position.y + floor(pill.size.y * 0.5) - 4
		draw_rect(Rect2(sx, sy + 1, 7, 6), Color(Pal.INK, pa))
		draw_rect(Rect2(sx + 1, sy + 1, 5, 6), Color(Pal.PAPER, pa))
		draw_rect(Rect2(sx, sy, 7, 2), Color(Pal.WOOD, pa))
		draw_rect(Rect2(sx, sy + 7, 7, 2), Color(Pal.WOOD, pa))
		draw_rect(Rect2(sx + 2, sy + 3, 3, 1), Color(Pal.WOOD_DARK, pa))
		draw_rect(Rect2(sx + 2, sy + 5, 2, 1), Color(Pal.WOOD_DARK, pa))
		cx += 6.0
	for r in rows:
		var part: String = r.substr(0, clampi(left_chars, 0, r.length()))
		# Centre on the full row so the words don't slide while they type.
		var x: float = round(cx - _row_w(r, phone) * 0.5)
		if phone:
			PixelFont.draw_p(self, Vector2(x, y + 1), part, ink)
			PixelFont.draw_p(self, Vector2(x, y), part, col)
		else:
			for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
				PixelFont.draw(self, Vector2(x, y) + o, part, ink)
			PixelFont.draw(self, Vector2(x, y), part, col)
		left_chars -= r.length() + 1
		y += 10
	if shown >= line.length() and _say.size() > 1 and int(_time * 3.0) % 2 == 0:
		PixelFont.draw_centered(self, cx, y, "...", Color(Pal.GOLD, a), 1, Pal.INK)
	_say_bottom = y + 2


static func _row_w(r: String, prop: bool) -> float:
	return float(PixelFont.width_p(r) if prop else PixelFont.width(r))


## Word wrap by pixel width in proportional letters.
static func _wrap_px(text: String, max_w: float) -> Array:
	var out: Array = []
	var line := ""
	for word in text.split(" "):
		var trial := word if line == "" else line + " " + word
		if line != "" and PixelFont.width_p(trial) > max_w:
			out.append(line)
			line = word
		else:
			line = trial
	if line != "":
		out.append(line)
	return out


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
	var top := size.y * 0.24
	if Layout.portrait:
		# On an upright phone the top is the narrator's and the git panel's: the banner drops in
		# over the dark ground under the hero instead, above the docked terminal.
		var bottom := view_bottom if view_bottom > 0.0 else size.y
		top = round(bottom * (0.72 if bottom < size.y - 40.0 else 0.66))
	else:
		top = maxf(top, _say_bottom + 10)
	var ty: float = roundf(top - (1.0 - drop) * 10.0 - (1.0 - a2) * 4.0)
	# Big letters for short news; long lines (NEW SPELL: ...) drop to normal size instead of filling the view.
	var sc := 1 if PixelFont.width(_toast, 2) > (w - 40 if Layout.portrait else w * 0.55) else 2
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
	# No goal box, timer or link bar: the narrator says what to do, and the GitHub address lives on
	# the sign in the world. Only what a riddle needs (its spell budget) floats in the corner.
	var x := 4.0
	var y := 4.0
	if touch_mode:
		pause_rect = Rect2(4, 4, 20, 18)
		_panel(pause_rect)
		draw_rect(Rect2(pause_rect.position + Vector2(7, 5), Vector2(2, 8)), Pal.PAPER)
		draw_rect(Rect2(pause_rect.position + Vector2(11, 5), Vector2(2, 8)), Pal.PAPER)
		x = pause_rect.end.x + 6.0
	_goal_bottom = pause_rect.end.y if touch_mode else 0.0
	# Three hearts: a wrong spell cracks one; lose all three and blame strikes.
	for i in 3:
		var state := "full" if i < 3 - lost else ("break" if _break[i] >= 0.0 and _break[i] < 0.45 else "empty")
		var pulse := lost == 2 and i == 0 and int(_time * 6.0) % 2 == 0
		_heart(Vector2(x + 1 + i * 12, y + 3), state, clampf(_break[i] / 0.45, 0.0, 1.0) if _break[i] >= 0.0 else 0.0, pulse)
	x += 38.0
	if party_hearts:
		PixelFont.draw(self, Vector2(x, y + 5), "PARTY", Pal.GOLD, 1, Pal.INK)
		x += PixelFont.width("PARTY") + 6.0
	for ti in _tags.size():
		var tg: Array = _tags[ti]
		var ta := 1.0 - clampf((tg[2] - 0.9) / 0.5, 0.0, 1.0)
		PixelFont.draw(self, Vector2(4.0 if not touch_mode else 30.0, y + 16 + ti * 10 - tg[2] * 6.0), tg[0], Color(tg[1], ta), 1, Color(Pal.INK, ta))
	_goal_bottom = maxf(_goal_bottom, y + 14.0)
	if budget > 0:
		var sp := "SPELLS %d/%d" % [spells, budget]
		var c := Pal.GOLD if spells <= budget else Pal.RED
		for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
			PixelFont.draw(self, Vector2(x, y + 5) + o, sp, Color(Pal.INK, 0.9))
		PixelFont.draw(self, Vector2(x, y + 5), sp, c)
		_goal_bottom = maxf(_goal_bottom, y + 15.0)
	if Net.party_on():
		# The party badge, in the top bar beside the hearts (down by the key hints it sat on them):
		# the mode, and how many of the party are in this chapter.
		var here := 1
		for p in Net.players.values():
			if int(p.get("level", -1)) == level_id:
				here += 1
		var label := "%s %d/%d HERE" % ["CO-OP" if Net.coop() else "RACE", here, Net.count()]
		if budget > 0:
			x += PixelFont.width("SPELLS 00/00") + 6.0
		var chip := Rect2(x, y + 2, PixelFont.width(label) + 8, 11)
		_panel(chip)
		PixelFont.draw(self, chip.position + Vector2(4, 2), label, Pal.LILAC)
	if ghosts != null and ghosts.strip_height() > 0.0:
		var sw := size.x - 8.0 if Layout.portrait else 200.0
		ghosts.draw_strip(self, _goal_bottom + 2.0, sw)
		_goal_bottom += 2.0 + ghosts.strip_height()


const HEART := [".XXX.XXX.", "XXXXXXXXX", "XXXXXXXXX", "XXXXXXXXX", ".XXXXXXX.", "..XXXXX..", "...XXX...", "....X...."]


## A 9x8 heart with an ink outline, a drop shadow, a glint and a darker lower half. A heart that
## breaks flashes white and shakes before its halves fall away.
func _heart(at: Vector2, state: String, k: float, pulse: bool) -> void:
	if state == "break" and k < 0.35:
		at.x += round(sin(k * 90.0) * 2.0)
	for r in HEART.size():
		for c in 9:
			if HEART[r][c] == "X":
				draw_rect(Rect2(at.x + c, at.y + r + 2, 1, 1), Color(0, 0, 0, 0.45))
	for r in HEART.size():
		for c in 9:
			if HEART[r][c] == "X":
				draw_rect(Rect2(at.x + c - 1, at.y + r - 1, 3, 3), Pal.INK)
	for r in HEART.size():
		for c in 9:
			if HEART[r][c] != "X":
				continue
			var cell := Rect2(at.x + c, at.y + r, 1, 1)
			if state == "full":
				var col := Color("e0434f")
				if r >= 4 or (r == 3 and c > 5):
					col = Color("a8283a")
				if (r == 1 and (c == 1 or c == 2)) or (r == 2 and c == 1):
					col = Color("ffd0d0")
				if pulse:
					col = col.lightened(0.35)
				draw_rect(cell, col)
			else:
				draw_rect(cell, Color("3a2f5c"))
				if r == 1 and c < 3:
					draw_rect(cell, Color("4a3f70"))
				if state == "break":
					var sd := -1.0 if c <= 4 else 1.0
					var col := Color.WHITE if k < 0.2 else (Color("a8283a") if r > 3 else Color("e0434f"))
					draw_rect(Rect2(cell.position + Vector2(sd * k * 4.0, k * k * 10.0), cell.size), Color(col, 1.0 - k))
	if state == "break" and k < 0.3:
		draw_rect(Rect2(at.x + 4, at.y + 1, 1, 5), Color.WHITE)
		draw_rect(Rect2(at.x + 3, at.y + 3, 1, 2), Color.WHITE)


## The key hint as a footer strip with small keycaps: [ENTER] Terminal  [WASD] Move  [SPACE] Jump.
func _draw_keys() -> void:
	var items := [["ENTER", "Terminal"], ["WASD", "Move"], ["SPACE", "Jump"]]
	var y := size.y - 13.0
	var total := 0.0
	for it in items:
		total += PixelFont.width(it[0]) + 6 + 4 + PixelFont.width(it[1]) + 12
	var x := 6.0
	var a := clampf((40.0 - elapsed) / 3.0, 0.0, 1.0)
	draw_rect(Rect2(0, y - 3, total + 6, 16), Color(Color("0d0a14"), 0.55 * a))
	draw_rect(Rect2(0, y - 3, total + 6, 1), Color(Color("c9a25a"), 0.3 * a))
	for it in items:
		var kw := PixelFont.width(it[0]) + 6
		var cap := Rect2(x, y - 1, kw, 10)
		draw_rect(Rect2(cap.position + Vector2(0, 2), cap.size), Color(Pal.INK, a))
		draw_rect(cap.grow(1), Color(Pal.INK, a))
		draw_rect(cap, Color(Color("d8d0c0"), a))
		draw_rect(Rect2(cap.position, Vector2(cap.size.x, 1)), Color(Color.WHITE, a))
		draw_rect(Rect2(cap.position.x, cap.end.y - 1, cap.size.x, 1), Color(Color("9a907e"), a))
		PixelFont.draw(self, Vector2(x + 3, y), it[0], Color(Pal.INK, a))
		x += kw + 4
		PixelFont.draw(self, Vector2(x, y), it[1], Color(Pal.PAPER, 0.85 * a), 1, Color(Pal.INK, a))
		x += PixelFont.width(it[1]) + 12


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
	var r := Rect2(w - cw - 4, 4, cw, 40 + states.size() * 10 + (9 if repo.merging() else 0))
	_panel(r)
	var x := r.position.x + 5
	var y := r.position.y + 4
	PixelFont.draw(self, Vector2(x, y), "~/hello-world", Pal.LILAC)
	if repo.initialized:
		var bc := Pal.GREEN if repo.head == GitRepo.BRANCH else Pal.TEAL
		# The branch as a rounded pill.
		var pill := Rect2(r.end.x - bw - 6, y - 1, bw + 2, 9)
		draw_rect(Rect2(pill.position.x + 1, pill.position.y - 1, pill.size.x - 2, pill.size.y + 2), Pal.shade(bc, 0.55))
		draw_rect(pill, Pal.shade(bc, 0.45))
		draw_rect(Rect2(pill.position.x + 1, pill.position.y - 1, pill.size.x - 2, 1), Pal.shade(bc, 0.2))
		PixelFont.draw(self, Vector2(pill.position.x + 2, y), repo.head, Pal.WHITE)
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
		if repo.initialized:
			# A small coloured status badge in front of each file.
			var badge := "+" if tag == "*" else tag
			draw_rect(Rect2(x - 1, y - 1, 8, 9), c.darkened(0.55))
			draw_rect(Rect2(x - 1, y - 1, 8, 1), c.darkened(0.2))
			PixelFont.draw(self, Vector2(x + 1, y), badge if tag != "*" else "", c.lightened(0.3))
			if tag == "*":
				# Committed: a tick.
				for q in [Vector2(1, 4), Vector2(2, 5), Vector2(3, 4), Vector2(4, 3), Vector2(5, 2)]:
					draw_rect(Rect2(Vector2(x, y) + q, Vector2(1, 1)), c.lightened(0.3))
		PixelFont.draw(self, Vector2(x + 11, y), f, c if repo.initialized else Pal.PAPER_SHADE)
		y += 10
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
	var cc := Pal.ORANGE if repo.commits.size() > 0 else Pal.DUSK
	# A tiny commit-node icon before the count.
	draw_rect(Rect2(x, y + 3, 7, 1), Color(cc, 0.6))
	draw_rect(Rect2(x + 2, y + 1, 3, 5), Pal.INK)
	draw_rect(Rect2(x + 1, y + 2, 5, 3), Pal.INK)
	draw_rect(Rect2(x + 2, y + 2, 3, 3), cc)
	PixelFont.draw(self, Vector2(x + 10, y), commit_text, cc)
	if repo.is_pushed():
		PixelFont.draw_right(self, r.end.x - 5, y, "PUSHED", Pal.PURPLE)


func _panel(r: Rect2) -> void:
	# Dark slate-obsidian with a muted copper frame, a gold top edge and gold corner studs.
	draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(Pal.INK, 0.7))
	draw_rect(r.grow(1), Color("0d0a14"))
	var top := Color("221d36")
	var low := Color("16121f")
	for i in 3:
		var y0: float = r.position.y + floor(r.size.y * i / 3.0)
		var y1: float = r.position.y + floor(r.size.y * (i + 1) / 3.0)
		draw_rect(Rect2(r.position.x, y0, r.size.x, y1 - y0), Color(top.lerp(low, i / 2.0), 0.92))
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), Color("c9a25a"))
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color("6a4a2a"))
	draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), Color("8a6a3a"))
	draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), Color("6a4a2a"))
	draw_rect(Rect2(r.position.x + 2, r.position.y + 2, r.size.x - 4, 1), Color(Pal.GOLD, 0.08))
	if r.size.x >= 12 and r.size.y >= 12:
		for c in [r.position, Vector2(r.end.x - 2, r.position.y), Vector2(r.position.x, r.end.y - 2), r.end - Vector2(2, 2)]:
			draw_rect(Rect2(c, Vector2(2, 2)), Color("e0b15a"))

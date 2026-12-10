class_name TitleScreen
extends Control

## Title, then the level list. Behind it the hero runs along a looping row of command blocks.

signal play_level(id: int)
signal play_together
signal open_spellbook

var LEVELS: Array = []
const PARADE := ["git init", "git add .", "git commit", "git push"]

var _time := 0.0
var _mode := "title"  # "title" | "levels"
var _buttons: Array[PixelButton] = []
var _selected := 0
## The title's campfire scene; the chapter map keeps the drifting sky.
var _camp: Campfire
var _backdrop: Backdrop
## In someone else's party: this screen mirrors the host's menu and only LEAVE PARTY works.
var _follow := false
var _leave: PixelButton


func _ready() -> void:
	Sfx.music("title")
	Sfx.stop_voice()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for i in range(1, Levels.COUNT + 1):
		var d := Levels.get_level(i)
		LEVELS.append([i, d.name, d.brief])
	LEVELS.append_array(Levels.SOON)
	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	_backdrop = Backdrop.new()
	_backdrop.drift = 12.0
	bg.add_child(_backdrop)
	_camp = Campfire.new()
	bg.add_child(_camp)
	_follow = Net.follower() and Net.started()
	if _follow:
		_leave = PixelButton.new("LEAVE PARTY", Pal.RED, 1)
		_leave.size = Vector2(110, 22 if Layout.portrait else 16)
		_leave.pressed.connect(func():
			Net.leave()
			_follow = false
			_leave.queue_free()
			_leave = null
			_show_title())
		add_child(_leave)
	_show_title()
	get_viewport().size_changed.connect(_layout)


func _clear() -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()


func _show_title() -> void:
	_mode = "title"
	_clear()
	_camp.visible = true
	_backdrop.visible = false
	# With progress saved, the big button picks up the tale where you left it.
	var next := next_chapter()
	var play := PixelButton.new("CONTINUE" if next > 1 else "PLAY", Pal.GREEN, 1)
	play.size = Vector2(110, 24)
	if next > 1:
		play.pressed.connect(func(): play_level.emit(next))
		var ch := Story.chapter(next) if next <= Levels.STORY else ""
		play.flat_sub = ("ch %d" % next) if next <= Levels.STORY else ("#%d" % next)
		if ch != "":
			# Short enough to stay clear of the castle: cut at a word, not mid-word.
			var sub := ch.to_lower().replace("chapter ", "ch ")
			while sub.length() > 24 and sub.contains(" "):
				sub = sub.substr(0, sub.rfind(" "))
			play.flat_sub = sub.trim_suffix(" -")
	else:
		play.pressed.connect(_show_levels)
	add_child(play)
	_buttons.append(play)
	if next > 1:
		var chapters := PixelButton.new("ALL CHAPTERS", Pal.GREEN.darkened(0.25), 1)
		chapters.size = Vector2(110, 16)
		chapters.pressed.connect(_show_levels)
		add_child(chapters)
		_buttons.append(chapters)
	var party := PixelButton.new("PLAY TOGETHER (%d)" % Net.count() if Net.online() else "PLAY TOGETHER", Pal.LILAC, 1)
	party.size = Vector2(110, 16)
	party.pressed.connect(func(): play_together.emit())
	add_child(party)
	_buttons.append(party)
	var book := PixelButton.new("SPELLBOOK", Pal.GOLD, 1)
	book.size = Vector2(110, 16)
	book.pressed.connect(func(): open_spellbook.emit())
	if Spellbook.has_new():
		book.extra_draw = func(btn: PixelButton):
			PixelFont.draw_right(btn, btn.size.x - 4, btn.size.y * 0.5 - 4, "NEW", Pal.YELLOW, 1, Pal.INK)
	add_child(book)
	_buttons.append(book)
	for b in _buttons:
		b.flat = true
	var sound := PixelButton.new("SOUND: ON" if not Sfx.muted else "SOUND: OFF", Pal.SKY_BLUE, 1)
	sound.size = Vector2(110, 16)
	sound.pressed.connect(func():
		Sfx.muted = not Sfx.muted
		sound.text = "SOUND: ON" if not Sfx.muted else "SOUND: OFF"
		sound.queue_redraw())
	add_child(sound)
	_buttons.append(sound)
	var voice := PixelButton.new("NARRATOR VOICE: ON" if Sfx.voice_on else "NARRATOR VOICE: OFF", Pal.LILAC, 1)
	voice.size = Vector2(110, 16)
	voice.pressed.connect(func():
		Sfx.voice_on = not Sfx.voice_on
		voice.text = "NARRATOR VOICE: ON" if Sfx.voice_on else "NARRATOR VOICE: OFF"
		if Sfx.voice_on:
			Sfx.say("The narrator is with you.")
		else:
			Sfx.stop_voice()
		voice.queue_redraw())
	add_child(voice)
	_buttons.append(voice)
	for b in [sound, voice]:
		b.flat = true
		b.flat_left = true
	_layout()
	play.grab_focus.call_deferred()


## The chapter list comes in pages: the story, the shipping chapters, and the dungeon trials.
const PAGES := [["THE STORY", 1, 12], ["SHIPPING", 13, 20], ["THE DUNGEON", 21, 32], ["THE DEEP RIDDLES", 33, 40], ["DEPLOY ACADEMY", 41, 44], ["GIT + AI", 45, 48]]
const PAGE_BLURB := [
	"A fog erases any work that isn't saved. Walk to each >_ post and type git commands to build your path.",
	"Ship your work: tags, releases and deploys send it out to the realm.",
	"Chapters 1-12 again, against the clock. No hints down here.",
	"Logic puzzles: only the result counts, and your commands are limited.",
	"Deploy safely: staging first, secrets in the vault.",
	"Work with an AI helper: give it its own branch, read its work, then merge.",
]
var _page := 0
var _shown: Array = []


func _show_levels() -> void:
	_camp.visible = false
	_backdrop.visible = true
	_mode = "levels"
	_clear()
	_shown = LEVELS.filter(func(l): return int(l[0]) >= PAGES[_page][1] and int(l[0]) <= PAGES[_page][2])
	for l in _shown:
		var n: int = int(l[0])
		# Each part of the story has its own colour; the dungeon is torchlit stone.
		var tint: Color = [Pal.GREEN, Pal.PURPLE, Pal.PURPLE, Pal.TEAL, Pal.BLUE, Pal.RED, Pal.LILAC, Pal.YELLOW, Pal.ORANGE, Pal.GOLD, Pal.SKY_BLUE, Pal.LILAC][(n - 1) % 12]
		if n >= Levels.GUILD_FROM:
			tint = [Pal.ORANGE, Pal.RUST, Pal.LILAC, Pal.GOLD][(n - Levels.GUILD_FROM) % 4]
		elif n >= Levels.ACADEMY_FROM:
			tint = [Pal.TEAL, Pal.GREEN, Pal.GOLD, Pal.SKY_BLUE][(n - Levels.ACADEMY_FROM) % 4]
		elif n >= Levels.RIDDLES_FROM:
			tint = Pal.PURPLE if n % 2 == 0 else Pal.TEAL
		elif n >= Levels.TRIALS_FROM:
			tint = Pal.RUST if n % 2 == 0 else Pal.STONE_LIGHT
		var b := PixelButton.new("", tint, 1)
		b.size = Vector2(62, 92)
		b.disabled = not is_unlocked(n)
		b.pressed.connect(func(): play_level.emit(n))
		b.extra_draw = func(btn): _draw_card(btn, l)
		add_child(b)
		_buttons.append(b)
	var back := PixelButton.new("BACK", Pal.ORANGE, 1)
	back.size = Vector2(60, 16)
	back.pressed.connect(_show_title)
	add_child(back)
	_buttons.append(back)
	var prev := PixelButton.new("<", Pal.GOLD, 1)
	prev.size = Vector2(24, 16)
	prev.pressed.connect(func():
		_page = (_page + PAGES.size() - 1) % PAGES.size()
		_show_levels())
	add_child(prev)
	_buttons.append(prev)
	var nxt := PixelButton.new(">", Pal.GOLD, 1)
	nxt.size = Vector2(24, 16)
	nxt.pressed.connect(func():
		_page = (_page + 1) % PAGES.size()
		_show_levels())
	add_child(nxt)
	_buttons.append(nxt)
	_layout()
	_buttons[0].grab_focus.call_deferred()


## The first unlocked level not yet won: the story first, then the rest. 1 with no progress.
static func next_chapter() -> int:
	for i in range(1, Levels.COUNT + 1):
		if is_unlocked(i) and Save.best_stars(i) == 0:
			return i
	return 1


static func is_unlocked(id: int) -> bool:
	if id > Levels.COUNT:
		return false
	if id >= Levels.GUILD_FROM:
		return Save.best_stars(12 if id == Levels.GUILD_FROM else id - 1) > 0
	if id >= Levels.ACADEMY_FROM:
		return Save.best_stars(Levels.STORY if id == Levels.ACADEMY_FROM else id - 1) > 0
	if id >= Levels.RIDDLES_FROM:
		return Save.best_stars(12 if id == Levels.RIDDLES_FROM else id - 1) > 0
	if id >= Levels.TRIALS_FROM:
		return Save.best_stars(id - Levels.TRIALS_FROM + 1) > 0
	return id == 1 or Save.best_stars(id - 1) > 0


func _layout() -> void:
	_layout_inner()
	if _follow:
		for b in _buttons:
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if is_instance_valid(_leave):
			var vp := get_viewport_rect().size
			_leave.position = Vector2(round(vp.x * 0.5 - _leave.size.x * 0.5), round(vp.y - _leave.size.y - (40 if Layout.portrait else 22)))
			move_child(_leave, get_child_count() - 1)


func _layout_inner() -> void:
	var vp := get_viewport_rect().size
	if _mode == "title":
		# Floating words over the campfire: on the left on desktop, centred under the fire on
		# phones. Sound and narrator voice sit small in the bottom corner.
		var menu := _buttons.size() - 2
		var sy := vp.y / (520.0 if Layout.portrait else 272.0)
		for i in menu:
			var b := _buttons[i]
			if Layout.portrait:
				var lh := 26.0 if i > 0 else 34.0
				b.size = Vector2(200, lh if b.flat_sub == "" else 30)
				var y := 368.0 * sy - 6.0
				for j in i:
					y += 26.0 if _buttons[j].flat_sub == "" else 34.0
				b.position = Vector2(round(vp.x * 0.5 - 100), round(y))
			else:
				b.size = Vector2(230, 16 if b.flat_sub == "" else 24)
				b.flat_left = true
				var y := 106.0 * sy + i * 18
				if i > 0 and _buttons[0].flat_sub != "":
					y += 8.0
				b.position = Vector2(24, round(y))
		var sb := _buttons[menu]
		var vb := _buttons[menu + 1]
		sb.size = Vector2(PixelFont.width(sb.text) + 22, 16)
		vb.size = Vector2(PixelFont.width("NARRATOR VOICE: OFF") + 22, 16)
		sb.position = Vector2(-4, vp.y - 18)
		vb.position = Vector2(sb.size.x - 4, vp.y - 18)
	else:
		var n := _shown.size()
		var per_row := mini(n, 6) if not Layout.portrait else 4
		var cw := 62.0 if not Layout.portrait else 56.0
		var gap := 4.0 if not Layout.portrait else 3.0
		var total := per_row * cw + (per_row - 1) * gap
		var top := 42.0 if not Layout.portrait else 52.0
		for i in n:
			var col := i % per_row
			var row := i / per_row
			_buttons[i].size = Vector2(cw, 92)
			_buttons[i].position = Vector2(round(vp.x * 0.5 - total * 0.5 + col * (cw + gap)), top + row * 96)
		var rows := (n + per_row - 1) / per_row
		var by := top + rows * 96 + 18
		if Layout.portrait:
			# Thumb-sized: BACK in the middle, page arrows either side.
			_buttons[n].size = Vector2(80, 26)
			_buttons[n + 1].size = Vector2(44, 26)
			_buttons[n + 2].size = Vector2(44, 26)
			_buttons[n].position = Vector2(round(vp.x * 0.5 - 40), by)
			_buttons[n + 1].position = Vector2(round(vp.x * 0.5 - 94), by)
			_buttons[n + 2].position = Vector2(round(vp.x * 0.5 + 50), by)
			return
		_buttons[n].position = Vector2(round(vp.x * 0.5 - 30), by)
		_buttons[n + 1].position = Vector2(round(vp.x * 0.5 - 64), by)
		_buttons[n + 2].position = Vector2(round(vp.x * 0.5 + 40), by)


func _draw_card(b: PixelButton, l: Array) -> void:
	var id: int = l[0]
	var cx := b.size.x * 0.5
	var trial := id >= Levels.TRIALS_FROM
	var guild := id >= Levels.GUILD_FROM
	var academy := id >= Levels.ACADEMY_FROM and not guild
	var riddle := id >= Levels.RIDDLES_FROM and not academy
	PixelFont.draw_centered(b, cx, 4, "GIT + AI" if guild else "ACADEMY" if academy else "RIDDLE" if riddle else "TRIAL" if trial else "CHAPTER", Color(Pal.WHITE, 0.6) if not b.disabled else Pal.STONE_LIGHT)
	PixelFont.draw_centered(b, cx, 13, str(id - Levels.GUILD_FROM + 1 if guild else id - Levels.ACADEMY_FROM + 1 if academy else id - Levels.RIDDLES_FROM + 1 if riddle else id - Levels.TRIALS_FROM + 1 if trial else id), Pal.WHITE if not b.disabled else Pal.STONE_LIGHT, 3, Pal.INK)
	# The name in at most two short lines: trials show their chapter's name, "THE" is dropped.
	var name: String = l[1]
	if trial and not riddle and not academy:
		name = Levels.get_level(id - Levels.TRIALS_FROM + 1).name
	# A small gold rule between the number and the name.
	var ink := Color(Pal.GOLD, 0.7) if not b.disabled else Color(Pal.STONE_LIGHT, 0.5)
	b.draw_rect(Rect2(cx - 11, 35, 8, 1), ink)
	b.draw_rect(Rect2(cx + 3, 35, 8, 1), ink)
	b.draw_rect(Rect2(cx - 1, 34, 2, 3), ink)
	# The chapter to play next wears a gold corner ribbon.
	if not b.disabled and id == next_chapter() and Save.best_stars(id) == 0:
		var w := b.size.x
		b.draw_colored_polygon(PackedVector2Array([Vector2(w - 18, 0), Vector2(w, 0), Vector2(w, 18)]), Pal.GOLD)
		b.draw_line(Vector2(w - 18, 0), Vector2(w, 18), Pal.INK)
		PixelFont.draw(b, Vector2(w - 8, 2), "!", Pal.INK)
	var lines := _card_lines(name, int(b.size.x / PixelFont.ADVANCE) - 1)
	for i in lines.size():
		PixelFont.draw_centered(b, cx, 38 + i * 10, lines[i], Pal.WHITE if not b.disabled else Pal.STONE_LIGHT, 1, Pal.INK)
	if b.disabled:
		b.draw_texture(Sprites.lock(), Vector2(cx - 3, 64))
		PixelFont.draw_centered(b, cx, 76, "SOON" if id > Levels.COUNT else "LOCKED", Pal.STONE_LIGHT)
	else:
		var stars := Save.best_stars(id)
		var bt := Save.best_time(id)
		if trial and not riddle and not academy and bt > 0.0:
			PixelFont.draw_centered(b, cx, 77, "BEST %d:%02d" % [int(bt) / 60, int(bt) % 60], Pal.YELLOW, 1, Pal.INK)
		for s in 3:
			var t := Sprites.star()
			b.draw_texture(t, Vector2(cx - 13 + s * 9, 66), Color.WHITE if s < stars else Color(0.2, 0.2, 0.25))


func _input(event: InputEvent) -> void:
	# Friends watch the host's menu: keys and pads do nothing here (the LEAVE button still taps).
	if _follow and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _mode == "levels":
		_show_title()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var dir := 0
		if event.keycode in [KEY_LEFT, KEY_A, KEY_UP, KEY_W]:
			dir = -1
		elif event.keycode in [KEY_RIGHT, KEY_D, KEY_DOWN, KEY_S]:
			dir = 1
		if dir != 0:
			var focus := get_viewport().gui_get_focus_owner()
			var i := _buttons.find(focus)
			i = posmod(i + dir, _buttons.size())
			_buttons[i].grab_focus()
			Sfx.play("key")
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_time += delta
	if _follow:
		_follow_host()
	elif Net.mode == "host" and Net.online():
		var f := get_viewport().gui_get_focus_owner()
		var i := _buttons.find(f)
		var lid := int(_shown[i][0]) if _mode == "levels" and i >= 0 and i < _shown.size() else 0
		Net.set_ui("map" if _mode == "levels" else "title", _page, lid)
	queue_redraw()


## Mirror the host: the same screen, map page and highlighted chapter.
func _follow_host() -> void:
	if not Net.follower():
		return
	var ui := Net.host_ui
	var s := str(ui.get("s", "title"))
	if s == "map":
		var pg := clampi(int(ui.get("pg", 0)), 0, PAGES.size() - 1)
		if _mode != "levels" or _page != pg:
			_page = pg
			_show_levels()
		var fc := int(ui.get("fc", 0))
		for i in _shown.size():
			if int(_shown[i][0]) == fc and get_viewport().gui_get_focus_owner() != _buttons[i]:
				_buttons[i].grab_focus()
	elif _mode != "title":
		_show_title()


func _draw() -> void:
	var vp := get_viewport_rect().size
	if _mode == "title":
		# The big block logo in warm red over the night scene, two words stacked.
		var sy := vp.y / (520.0 if Layout.portrait else 272.0)
		var c := 7 if Layout.portrait else 6
		var top := round((14.0 if Layout.portrait else 9.0) * sy)
		var gap := 5 * c + (10 if Layout.portrait else 8)
		for i in 2:
			var word: String = ["A GIT", "STORY"][i]
			var x := round(vp.x * 0.5 - BlockLogo.width(word, c) * 0.5) if Layout.portrait else 22.0 + i * 4.0
			BlockLogo.draw(self, word, Vector2(x, top + i * gap), c, _time - i * 0.25, i * 3)
		var tag := "a tale told in git commands"
		var ty: float = top + gap + 5 * c + 9
		if Layout.portrait:
			PixelFont.draw_outlined(self, Vector2(round(vp.x * 0.5 - PixelFont.width(tag) * 0.5), ty), tag, Color("ffd9a8"))
		else:
			PixelFont.draw_outlined(self, Vector2(26, ty), tag, Color("ffd9a8"))
	else:
		var hw := PixelFont.width(PAGES[_page][0], 2) * 0.5 + 18
		var ban := Rect2(vp.x * 0.5 - hw, 17, hw * 2, 24)
		draw_rect(Rect2(ban.position + Vector2(0, 2), ban.size), Color(Pal.INK, 0.6))
		draw_rect(ban.grow(1), Pal.INK)
		draw_rect(ban, Color("3a1a2e"))
		draw_rect(Rect2(ban.position, Vector2(ban.size.x, 1)), Color("5a2a4a"))
		draw_rect(Rect2(ban.position.x, ban.end.y - 2, ban.size.x, 1), Pal.GOLD)
		for side in [-1, 1]:
			var ex: float = ban.position.x if side < 0 else ban.end.x
			draw_colored_polygon(PackedVector2Array([Vector2(ex, ban.position.y + 3), Vector2(ex + side * 12.0, ban.position.y + 3), Vector2(ex + side * 8.0, ban.get_center().y + 1), Vector2(ex + side * 12.0, ban.end.y + 3), Vector2(ex, ban.end.y + 3)]), Color("2a1222"))
		PixelFont.draw_title(self, vp.x * 0.5, 22, PAGES[_page][0], Pal.WHITE, Pal.GOLD, 2)
		var f := get_viewport().gui_get_focus_owner()
		var i := _buttons.find(f)
		if i >= 0 and i < _shown.size():
			var info: String = _shown[i][2]
			var lid: int = int(_shown[i][0])
			if _buttons[i].disabled:
				info = "finish chapter 12 to unlock" if lid == Levels.GUILD_FROM else "finish chapter 20 to unlock" if lid == Levels.ACADEMY_FROM else "finish chapter 12 to unlock" if lid == Levels.RIDDLES_FROM else ("solve the riddle before" if lid > Levels.RIDDLES_FROM else "finish chapter %d to unlock" % (lid - Levels.TRIALS_FROM + 1 if lid >= Levels.TRIALS_FROM else lid - 1))
			var info_y := _buttons[_shown.size()].position.y - 13
			PixelFont.draw_centered(self, vp.x * 0.5, info_y, info, Pal.LILAC, 1, Pal.INK)
		# What this part of the map is about, in a line or two under the buttons.
		var by: float = _buttons[_shown.size()].position.y + _buttons[_shown.size()].size.y + 10.0
		var rows := Hud._wrap_words(PAGE_BLURB[_page], int((vp.x - 24.0) / PixelFont.ADVANCE))
		for r in rows:
			PixelFont.draw_centered(self, vp.x * 0.5, by, r, Pal.PAPER, 1, Pal.INK)
			by += 10
	if _mode == "levels" and Layout.portrait:
		_draw_parade(vp)
	if _follow and Net.follower():
		var host := str(Net.players.get(1, {}).get("name", "THE HOST")).to_upper()
		var msg := "%s PICKS THE CHAPTER. YOU FOLLOW." % host
		var my := (_leave.position.y - 12.0) if is_instance_valid(_leave) else vp.y - 40.0
		PixelFont.draw_centered(self, vp.x * 0.5, my, msg, Color("ffd76a"), 1, Pal.INK)
	# On an upright phone the logo fills the top, so the version moves to the bottom corner.
	if not (Layout.portrait and _mode == "title"):
		PixelFont.draw_right(self, vp.x - 4, 4.0, "VERSION 0.87 - PLAYTEST FIXES", Color(Pal.YELLOW, 0.8), 1, Pal.INK)


## Every few seconds a sheen sweeps across the gold title.
func _gleam(vp: Vector2, sy: float) -> void:
	var t := fmod(_time, 5.2) / 0.9
	if t >= 1.0:
		return
	var r := Rect2(vp.x * 0.5 - PixelFont.width("STORY", 4) * 0.5, round(22 * sy), PixelFont.width("STORY", 4), 76) if Layout.portrait \
		else Rect2(24, round(20 * sy), PixelFont.width("A GIT STORY", 3), 22)
	var x := r.position.x - 20 + t * (r.size.x + 40)
	for i in 4:
		var yy := r.position.y + i * r.size.y / 4.0
		draw_rect(Rect2(round(x - i * r.size.y / 8.0), yy, 4, r.size.y / 4.0), Color(1, 1, 1, 0.18))


## The hero runs along an endless row of command blocks at the bottom of the screen.
func _draw_parade(vp: Vector2) -> void:
	var ground := vp.y - 26
	var scroll := fmod(_time * 40.0, 96.0 * PARADE.size())
	var x := -scroll
	var i := 0
	while x < vp.x + 96:
		var label: String = PARADE[i % PARADE.size()]
		var cmd := label.get_slice(" ", 1)
		var c: Color = Pal.COMMAND.get(cmd, Pal.GREEN)
		var r := Rect2(x, ground, 92, 8)
		draw_rect(r.grow(1), Pal.INK)
		draw_rect(r, Pal.shade(c, 0.35))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), c)
		PixelFont.draw(self, Vector2(x + 4, ground + 11), label, Color(c, 0.8))
		x += 96
		i += 1
	var pose := "run%d" % (int(_time * 11.0) % 6)
	Sprites.draw_char(self, "", pose, Vector2(round(vp.x * 0.3) + 6, ground))


static func _card_lines(name: String, width: int) -> Array:
	var t := name.trim_prefix("THE ").replace("-", "- ")
	var out: Array = []
	var line := ""
	for w in t.split(" ", false):
		if line != "" and line.length() + 1 + w.length() > width:
			out.append(line)
			line = w
		else:
			line = w if line == "" else (line + w if line.ends_with("-") else line + " " + w)
	if line != "":
		out.append(line)
	if out.size() > 2:
		out = [out[0], " ".join(out.slice(1))]
	for i in out.size():
		if (out[i] as String).length() > width:
			out[i] = (out[i] as String).substr(0, width - 1) + "."
	return out


## Behind the title: a soft arcane halo, a hanging banner with gold fringe, rune circles
## turning slowly, and sparkles that wink on and off around the letters.
func _title_dressing(vp: Vector2, bob: float) -> void:
	var portrait := Layout.portrait
	var cx := vp.x * 0.5
	var cy := (52.0 if portrait else 56.0) + bob
	var w := (vp.x - 24.0) if portrait else 300.0
	for i in 5:
		var rr := (w * 0.5 + 10.0) - i * (w * 0.08)
		draw_circle(Vector2(cx, cy), rr * 0.35 + i * 2.0, Color(Pal.PURPLE, 0.03))
	# Two rune rings turning in opposite directions.
	for ring in 2:
		var rad := (46.0 if portrait else 60.0) + ring * 9.0
		var n := 24 + ring * 8
		for k in n:
			var ang := _time * (0.15 if ring == 0 else -0.1) + k * TAU / n
			var p := Vector2(cx, cy) + Vector2(cos(ang), sin(ang) * 0.42) * rad
			var a := 0.18 + 0.12 * sin(_time * 2.0 + k)
			draw_rect(Rect2(p.round(), Vector2(2 if k % 3 == 0 else 1, 1)), Color(Pal.GOLD if ring == 0 else Pal.LILAC, a))
	# The banner.
	var bh := 30.0 if portrait else 38.0
	var banner := Rect2(cx - w * 0.5, cy - bh * 0.5 - 2, w, bh)
	draw_rect(Rect2(banner.position + Vector2(0, 3), banner.size), Color(Pal.INK, 0.6))
	draw_rect(banner.grow(1), Pal.INK)
	draw_rect(banner, Color("3a1a2e"))
	draw_rect(Rect2(banner.position, Vector2(banner.size.x, 2)), Color("5a2a4a"))
	draw_rect(Rect2(banner.position.x, banner.end.y - 3, banner.size.x, 1), Pal.GOLD)
	for i in int(banner.size.x / 4):
		draw_rect(Rect2(banner.position.x + i * 4 + 1, banner.end.y - 1, 2, 2 + (i % 2)), Pal.shade(Pal.GOLD, 0.2))
	# Swallowtail ends.
	for side in [-1, 1]:
		var ex: float = banner.position.x if side < 0 else banner.end.x
		var tip := Vector2(ex + side * 12.0, banner.get_center().y)
		draw_colored_polygon(PackedVector2Array([Vector2(ex, banner.position.y + 4), Vector2(ex + side * 16.0, banner.position.y + 4), tip, Vector2(ex + side * 16.0, banner.end.y + 4), Vector2(ex, banner.end.y + 4)]), Color("2a1222"))
	# Sparkles around the title.
	for k in 7:
		var ph := fmod(_time * 0.6 + k * 0.37, 1.0)
		if ph < 0.25:
			var sp := Vector2(banner.position.x + fposmod(k * 53.0 + floor(_time * 0.6 + k * 0.37) * 31.0, banner.size.x), banner.position.y + fposmod(k * 17.0, banner.size.y))
			var a := sin(ph / 0.25 * PI)
			draw_rect(Rect2(sp.round() - Vector2(1, 0), Vector2(3, 1)), Color(Pal.WHITE, a))
			draw_rect(Rect2(sp.round() - Vector2(0, 1), Vector2(1, 3)), Color(Pal.WHITE, a))


## Phones have room for the heroes: the wizard on a rock with staff raised, Mira and Sam beside.
func _title_party(vp: Vector2) -> void:
	var play_y: float = _buttons[0].position.y if not _buttons.is_empty() else vp.y * 0.5
	var ground := play_y - 14.0
	var cx := vp.x * 0.5
	var k := 3.0
	# The rock.
	draw_rect(Rect2(cx - 40, ground - 4, 80, 8), Pal.INK)
	draw_rect(Rect2(cx - 38, ground - 5, 76, 8), Pal.STONE)
	draw_rect(Rect2(cx - 36, ground - 5, 72, 2), Pal.STONE_TOP)
	draw_rect(Rect2(cx - 38, ground - 6, 76, 1), Pal.MOSS)
	var t := _time
	var cyc := fmod(t, 6.0)
	var frame := "cheer" if cyc < 0.8 else "idle2" if cyc > 3.0 and cyc < 3.15 else ("idle0" if int(t * 1.5) % 2 == 0 else "idle3")
	Sprites.draw_char(self, "", frame, Vector2(cx, ground - 5), false, k)
	Sprites.draw_char(self, "FAM", "f%d" % (int(t * 6.0) % 4), Vector2(cx - 30, ground - 50 + round(sin(t * 2.5) * 3.0)), false, 2.0)
	for who in [["MIRA", -1], ["SAM", 1]]:
		var fx: float = cx + who[1] * 52.0
		Sprites.draw_char(self, who[0], "idle0" if int(t * 1.3 + who[1]) % 2 == 0 else "idle3", Vector2(fx, ground - 3), who[1] > 0, 2.0)
		PixelFont.draw_centered(self, fx, ground + 2, who[0], Pal.LILAC if who[0] == "MIRA" else Pal.SKY_BLUE, 1, Pal.INK)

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
		play.flat_sub = ("ch %d" % next) if next <= Levels.STORY else ("%s\n%s" % [Levels.place_name(next).to_lower(), Levels.get_level(next).name.to_lower()])
		if ch != "":
			# The whole chapter name, wrapped onto at most two lines inside a small framed card.
			var title := ch.to_lower()
			var num := title.get_slice(" - ", 0).replace("chapter ", "ch ")
			var rest := title.get_slice(" - ", 1) if title.contains(" - ") else ""
			var rows := Hud._wrap_words(rest, 24) if rest != "" else []
			if rows.size() > 2:
				rows = [rows[0], " ".join(rows.slice(1))]
			play.flat_sub = num
			for r in rows:
				play.flat_sub += "\n" + r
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
const PAGES := [["THE STORY", 1, 12], ["SHIPPING", 13, 20], ["THE DUNGEON", 21, 32], ["THE DEEP RIDDLES", 33, 40], ["DEPLOY ACADEMY", 41, 44], ["GIT + AI", 45, 48], ["GITHUB ACTIONS", 49, 49]]
const PAGE_BLURB := [
	"A fog erases any work that isn't saved. Walk to each >_ post and type git commands to build your path.",
	"Ship your work: tags, releases and deploys send it out to the realm.",
	"Chapters 1-12 again, against the clock. No hints down here.",
	"Logic puzzles: only the result counts, and your commands are limited.",
	"Deploy safely: staging first, secrets in the vault.",
	"Work with an AI helper: give it its own branch, read its work, then merge.",
	"Golems that work on GitHub for you: workflows, their runs, and the minutes they burn.",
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
		if n >= Levels.ACTIONS_FROM:
			tint = [Pal.ORANGE, Pal.GOLD, Pal.RUST, Pal.TEAL][(n - Levels.ACTIONS_FROM) % 4]
		elif n >= Levels.GUILD_FROM:
			tint = [Pal.ORANGE, Pal.RUST, Pal.LILAC, Pal.GOLD][(n - Levels.GUILD_FROM) % 4]
		elif n >= Levels.ACADEMY_FROM:
			tint = [Pal.TEAL, Pal.GREEN, Pal.GOLD, Pal.SKY_BLUE][(n - Levels.ACADEMY_FROM) % 4]
		elif n >= Levels.RIDDLES_FROM:
			tint = Pal.PURPLE if n % 2 == 0 else Pal.TEAL
		elif n >= Levels.TRIALS_FROM:
			tint = Pal.RUST if n % 2 == 0 else Pal.STONE_LIGHT
		var b := PixelButton.new("", tint, 1)
		b.size = Vector2(62, 88)
		b.card = true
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


## What opens a locked card, in the words of that page.
static func lock_text(lid: int) -> String:
	if lid == Levels.GUILD_FROM or lid == Levels.RIDDLES_FROM or lid == Levels.ACTIONS_FROM:
		return "finish chapter 12 to unlock"
	if lid == Levels.ACADEMY_FROM:
		return "finish chapter 20 to unlock"
	if lid > Levels.ACTIONS_FROM:
		return "finish actions %d to unlock" % (lid - Levels.ACTIONS_FROM)
	if lid > Levels.GUILD_FROM:
		return "finish git + ai %d to unlock" % (lid - Levels.GUILD_FROM)
	if lid > Levels.ACADEMY_FROM:
		return "finish academy %d to unlock" % (lid - Levels.ACADEMY_FROM)
	if lid > Levels.RIDDLES_FROM:
		return "solve riddle %d to unlock" % (lid - Levels.RIDDLES_FROM)
	return "finish chapter %d to unlock" % (lid - Levels.TRIALS_FROM + 1 if lid >= Levels.TRIALS_FROM else lid - 1)


static func is_unlocked(id: int) -> bool:
	if id > Levels.COUNT:
		return false
	if id >= Levels.ACTIONS_FROM:
		return Save.best_stars(12 if id == Levels.ACTIONS_FROM else id - 1) > 0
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
				b.size = Vector2(200, lh if b.flat_sub == "" else b.flat_height() + 4)
				var y := 368.0 * sy - 6.0
				for j in i:
					y += 26.0 if _buttons[j].flat_sub == "" else _buttons[j].flat_height() + 8
				b.position = Vector2(round(vp.x * 0.5 - 100), round(y))
			else:
				b.size = Vector2(230, 16 if b.flat_sub == "" else b.flat_height())
				b.flat_left = true
				var y := 106.0 * sy + i * 18
				if i > 0 and _buttons[0].flat_sub != "":
					y += _buttons[0].flat_height() - 16 + 6
				b.position = Vector2(24, round(y))
		var sb := _buttons[menu]
		var vb := _buttons[menu + 1]
		sb.size = Vector2(PixelFont.width(sb.text) + 22, 16)
		vb.size = Vector2(PixelFont.width("NARRATOR VOICE: OFF") + 22, 16)
		sb.position = Vector2(-4, vp.y - 18)
		vb.position = Vector2(sb.size.x - 4, vp.y - 18)
	else:
		var n := _shown.size()
		var per_row := mini(n, 6) if not Layout.portrait else mini(n, 4)
		var cw := 62.0 if not Layout.portrait else 56.0
		var gap := 4.0 if not Layout.portrait else 3.0
		var total := per_row * cw + (per_row - 1) * gap
		var top := 42.0 if not Layout.portrait else 52.0
		# Short pages (4 or 8 notices) sit in the middle of the screen instead of leaving the
		# bottom half empty.
		var rows_n := (n + per_row - 1) / per_row
		var blurb_rows := Hud._wrap_words(PAGE_BLURB[_page], int((vp.x - 24.0) / PixelFont.ADVANCE)).size()
		var content := rows_n * 92.0 + 22.0 + (26.0 if Layout.portrait else 16.0) + 10.0 + blurb_rows * 10.0
		var bottom_keep := 44.0 if Layout.portrait else 6.0
		top = maxf(top, round((top + vp.y - bottom_keep - content) * 0.5))
		for i in n:
			var col := i % per_row
			var row := i / per_row
			_buttons[i].size = Vector2(cw, 88)
			_buttons[i].position = Vector2(round(vp.x * 0.5 - total * 0.5 + col * (cw + gap)), top + row * 92)
		var rows := (n + per_row - 1) / per_row
		var by := top + rows * 92 + 22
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


## Each chapter is a quest notice pinned to the tavern board: torn parchment, a coloured ribbon,
## the number pressed into a wax seal, the name in brown ink and the stars earned. Locked ones
## are older, darker sheets tied shut with a cord and a padlock.
func _draw_card(b: PixelButton, l: Array) -> void:
	var id: int = l[0]
	var w := b.size.x
	var cx := round(w * 0.5)
	var trial := id >= Levels.TRIALS_FROM
	var actions := id >= Levels.ACTIONS_FROM
	var guild := id >= Levels.GUILD_FROM and not actions
	var academy := id >= Levels.ACADEMY_FROM and not guild and not actions
	var riddle := id >= Levels.RIDDLES_FROM and not academy
	var locked := b.disabled
	var lit := b.is_lit()
	var tint: Color = b.accent
	var lift := -2.0 if lit and not b.is_down() else 0.0
	var o := Vector2(0, lift)
	var paper := Color("e9d8b0") if not locked else Color("8a7a62")
	var paper_lo := Color("cdb68a") if not locked else Color("6c5e4a")
	var ink := Color("3b2716") if not locked else Color("3a2f24")
	var sheet := Rect2(Vector2(2, 5) + o, Vector2(w - 4, b.size.y - 8))
	# A soft shadow on the board, longer when the notice is lifted.
	b.draw_rect(Rect2(sheet.position + Vector2(2, 3 - lift), sheet.size), Color(0, 0, 0, 0.35))
	if lit:
		b.draw_rect(sheet.grow(2), Color(Pal.GOLD, 0.35 + 0.15 * sin(_time * 5.0)))
		b.draw_rect(sheet.grow(1), Pal.GOLD)
	else:
		b.draw_rect(sheet.grow(1), Color("1a110a"))
	# Parchment in bands, darker toward the bottom, with a torn lower edge.
	var bands := 6
	for i in bands:
		var y0: float = sheet.position.y + floor(sheet.size.y * i / bands)
		var y1: float = sheet.position.y + floor(sheet.size.y * (i + 1) / bands)
		b.draw_rect(Rect2(sheet.position.x, y0, sheet.size.x, y1 - y0), paper.lerp(paper_lo, i / float(bands - 1)))
	for x in range(int(sheet.position.x), int(sheet.end.x), 3):
		var d := (x * 7 + id * 3) % 3
		if d > 0:
			b.draw_rect(Rect2(x, sheet.end.y - d + 1, 3, d), Color("1a110a") if not lit else Pal.GOLD)
	# Edge wear and a few fibres.
	b.draw_rect(Rect2(sheet.position.x, sheet.position.y, 1, sheet.size.y - 3), Color(paper_lo, 0.9))
	b.draw_rect(Rect2(sheet.end.x - 1, sheet.position.y, 1, sheet.size.y - 3), Color(paper_lo.darkened(0.2), 0.9))
	for k in 5:
		var fx := sheet.position.x + 3 + fposmod(id * 13.0 + k * 17.0, sheet.size.x - 6)
		var fy := sheet.position.y + 22 + fposmod(id * 7.0 + k * 23.0, sheet.size.y - 30)
		b.draw_rect(Rect2(round(fx), round(fy), 2, 1), Color(paper_lo.darkened(0.15), 0.6))
	# The ribbon across the top, in the chapter's colour (faded on locked sheets).
	var rib := tint if not locked else tint.lerp(Color("5a4a3a"), 0.7)
	var rr := Rect2(sheet.position.x - 2, sheet.position.y + 4, sheet.size.x + 4, 9)
	b.draw_rect(rr.grow(1), Color("1a110a"))
	b.draw_rect(rr, Pal.shade(rib, 0.35))
	b.draw_rect(Rect2(rr.position, Vector2(rr.size.x, 1)), Pal.light(rib, 0.1))
	b.draw_rect(Rect2(rr.position.x, rr.end.y - 1, rr.size.x, 1), Pal.shade(rib, 0.55))
	var kind := "ACTIONS" if actions else "GIT+AI" if guild else "ACADEMY" if academy else "RIDDLE" if riddle else "TRIAL" if trial else "CHAPTER"
	PixelFont.draw_centered(b, cx, rr.position.y + 1, kind, Color("fff4dc") if not locked else Color("b8a890"), 1, Color(0, 0, 0, 0.5))
	# The pin that holds it to the board.
	var pin := Vector2(cx - 1, 1 + lift)
	b.draw_rect(Rect2(pin + Vector2(-1, 0), Vector2(5, 5)), Color("1a110a"))
	b.draw_rect(Rect2(pin + Vector2(0, 1), Vector2(3, 3)), Pal.RUST if not locked else Pal.STONE_LIGHT)
	b.draw_rect(Rect2(pin + Vector2(0, 1), Vector2(1, 1)), Color("ffb58a") if not locked else Pal.STONE_TOP)
	# The wax seal with the number pressed into it.
	var num := str(id - Levels.ACTIONS_FROM + 1 if actions else id - Levels.GUILD_FROM + 1 if guild else id - Levels.ACADEMY_FROM + 1 if academy else id - Levels.RIDDLES_FROM + 1 if riddle else id - Levels.TRIALS_FROM + 1 if trial else id)
	var sc := Vector2(cx, sheet.position.y + 28)
	var wax := tint if not locked else Color("5a4636")
	_wax_seal(b, sc, 12.0, wax, locked)
	PixelFont.draw_centered(b, sc.x + 1, sc.y - 7, num, Color(0, 0, 0, 0.45), 2)
	PixelFont.draw_centered(b, sc.x, sc.y - 8, num, Color("fff4dc") if not locked else Color("a89880"), 2)
	# The name in at most two short lines: trials show their chapter's name, "THE" is dropped.
	var name: String = l[1]
	if trial and not riddle and not academy:
		name = Levels.get_level(id - Levels.TRIALS_FROM + 1).name
	# Proportional letters fit whole names ("FAMILIAR'S ROOM") where the fixed font cut them.
	var lines := _card_lines_p(name, sheet.size.x - 4.0)
	var ny := sheet.position.y + 44
	for i in lines.size():
		PixelFont.draw_p(b, Vector2(round(cx - PixelFont.width_p(lines[i]) * 0.5), ny + i * 9), lines[i], ink)
	var fy2 := sheet.position.y + 61
	if locked:
		# A cord tied across the sheet with a padlock on the knot.
		var cy := sheet.position.y + 28
		for x in range(int(sheet.position.x - 1), int(sheet.end.x + 1)):
			var yy: float = cy + round((x - cx) * 0.4)
			if yy > sheet.position.y + 15 and yy < sheet.position.y + 39:
				b.draw_rect(Rect2(x, yy, 1, 2), Color("2a1e14"))
				b.draw_rect(Rect2(x, yy, 1, 1), Color("8a6a40") if x % 3 else Color("6a5030"))
		var label := "SOON" if id > Levels.COUNT else "LOCKED"
		var lw := PixelFont.width(label) + 14
		var lk := Vector2(round(cx - lw * 0.5), fy2 + 5)
		b.draw_rect(Rect2(lk + Vector2(2, -4), Vector2(7, 6)), Color("1a110a"))
		b.draw_rect(Rect2(lk + Vector2(3, -3), Vector2(5, 4)), Color("6a6a74"))
		b.draw_rect(Rect2(lk + Vector2(4, -2), Vector2(3, 3)), Color("1a110a"))
		b.draw_rect(Rect2(lk + Vector2(0, 0), Vector2(11, 9)), Color("1a110a"))
		b.draw_rect(Rect2(lk + Vector2(1, 1), Vector2(9, 7)), Color("b08a3a"))
		b.draw_rect(Rect2(lk + Vector2(1, 1), Vector2(9, 2)), Color("e0b15a"))
		b.draw_rect(Rect2(lk + Vector2(5, 4), Vector2(1, 3)), Color("1a110a"))
		PixelFont.draw(b, Vector2(lk.x + 14, fy2 + 6), label, Color("3a2f24"))
	else:
		# Little ink rule, then the stars earned.
		b.draw_rect(Rect2(cx - 12, fy2 - 3, 24, 1), Color(ink, 0.35))
		b.draw_rect(Rect2(cx - 1, fy2 - 4, 2, 3), Color(ink, 0.5))
		var stars := Save.best_stars(id)
		for s in 3:
			b.draw_texture(Sprites.star(), Vector2(cx - 13 + s * 9, fy2 + 1), Color.WHITE if s < stars else Color(0.25, 0.18, 0.12, 0.55))
	# The chapter to play next wears a gold corner and glints.
	if not locked and id == next_chapter() and Save.best_stars(id) == 0:
		var ex := sheet.end.x
		var ey := sheet.position.y
		b.draw_colored_polygon(PackedVector2Array([Vector2(ex - 15, ey), Vector2(ex + 1, ey), Vector2(ex + 1, ey + 16)]), Color("1a110a"))
		b.draw_colored_polygon(PackedVector2Array([Vector2(ex - 13, ey), Vector2(ex, ey), Vector2(ex, ey + 13)]), Pal.GOLD)
		b.draw_line(Vector2(ex - 12, ey + 1), Vector2(ex - 1, ey + 12), Color("fff2c0"))
		var tw := fmod(_time * 0.8, 1.0)
		if tw < 0.3:
			var a := sin(tw / 0.3 * PI)
			var sp := Vector2(ex - 5, ey + 4)
			b.draw_rect(Rect2(sp - Vector2(2, 0), Vector2(5, 1)), Color(1, 1, 1, a))
			b.draw_rect(Rect2(sp - Vector2(0, 2), Vector2(1, 5)), Color(1, 1, 1, a))
		b.queue_redraw()
	if lit:
		# A sheen sweeps across the lifted notice.
		var sweep := fposmod(_time / 0.9, 1.8) - 0.3
		var sx := sheet.position.x + sweep * sheet.size.x
		if sx > sheet.position.x + 1 and sx < sheet.end.x - 4:
			b.draw_rect(Rect2(sx, sheet.position.y + 14, 2, sheet.size.y - 18), Color(1, 1, 1, 0.16))


## A round blob of wax: a darker rim, a lit top-left and a few drips at the edge.
func _wax_seal(ci: CanvasItem, c: Vector2, r: float, col: Color, dull: bool) -> void:
	var lo := Pal.shade(col, 0.45)
	var hi := Pal.light(col, 0.25 if not dull else 0.05)
	for dy in range(-int(r) - 1, int(r) + 2):
		for dx in range(-int(r) - 1, int(r) + 2):
			var d := Vector2(dx + 0.5, dy + 0.5).length()
			var wob := r + (1.0 if (dx * 3 + dy * 5) % 7 == 0 else 0.0)
			if d > wob + 1.0:
				continue
			var p := Rect2(c.x + dx, c.y + dy, 1, 1)
			if d > wob:
				ci.draw_rect(p, Color("1a110a"))
			elif d > r - 2.0:
				ci.draw_rect(p, lo)
			elif dx + dy < -r * 0.6:
				ci.draw_rect(p, hi)
			else:
				ci.draw_rect(p, Pal.shade(col, 0.15))
	# The pressed ring inside the rim.
	for k in 28:
		var ang := k * TAU / 28.0
		var q := c + Vector2(cos(ang), sin(ang)) * (r - 3.0)
		ci.draw_rect(Rect2(q.round(), Vector2(1, 1)), Color(lo, 0.7))


## Behind the chapter notices: a tavern quest board of dark planks in a heavy frame with iron
## corner brackets, lit warmly from above.
func _draw_board(vp: Vector2) -> void:
	var n := _shown.size()
	if n == 0 or _buttons.size() < n:
		return
	var r := Rect2(_buttons[0].position, Vector2.ZERO)
	for i in n:
		r = r.merge(Rect2(_buttons[i].position, _buttons[i].size))
	r = r.grow_individual(8, 6, 8, 4)
	r.position = r.position.round()
	r.size = r.size.round()
	draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.45))
	var fr := r.grow(5)
	draw_rect(fr.grow(1), Color("120b07"))
	draw_rect(fr, Color("4a3020"))
	draw_rect(Rect2(fr.position, Vector2(fr.size.x, 1)), Color("7a5636"))
	draw_rect(Rect2(fr.position.x, fr.end.y - 1, fr.size.x, 1), Color("2a1a10"))
	draw_rect(r.grow(1), Color("120b07"))
	# Planks.
	var ph := 11
	var y := int(r.position.y)
	var row := 0
	while y < r.end.y:
		var h := mini(ph, int(r.end.y) - y)
		var base := Color("3a2618") if row % 2 == 0 else Color("33211a")
		draw_rect(Rect2(r.position.x, y, r.size.x, h), base)
		draw_rect(Rect2(r.position.x, y, r.size.x, 1), Color("4a3222"))
		if h == ph:
			draw_rect(Rect2(r.position.x, y + h - 1, r.size.x, 1), Color("1e140d"))
		# Grain and a seam where two boards meet.
		var seam := r.position.x + fposmod(row * 97.0 + 41.0, r.size.x - 20.0) + 10.0
		draw_rect(Rect2(round(seam), y, 1, h), Color("1e140d"))
		for g in 4:
			var gx := r.position.x + fposmod(row * 53.0 + g * 71.0, r.size.x - 30.0)
			draw_rect(Rect2(round(gx), y + 3 + (g % 3) * 2, 14 + (g * 5) % 11, 1), Color("2c1c12"))
		y += ph
		row += 1
	# Warm light falling from the top, and a dark vignette at the bottom.
	for i in 6:
		draw_rect(Rect2(r.position.x, r.position.y + i * 4, r.size.x, 4), Color(1.0, 0.75, 0.4, 0.05 - i * 0.008))
	for i in 5:
		draw_rect(Rect2(r.position.x, r.end.y - (i + 1) * 4, r.size.x, 4), Color(0, 0, 0, 0.04 * (5 - i)))
	# Iron corner brackets with rivets.
	for cxy in [fr.position, Vector2(fr.end.x - 9, fr.position.y), Vector2(fr.position.x, fr.end.y - 9), fr.end - Vector2(9, 9)]:
		draw_rect(Rect2(cxy - Vector2(1, 1), Vector2(11, 11)), Color("120b07"))
		draw_rect(Rect2(cxy, Vector2(9, 9)), Color("4a4a54"))
		draw_rect(Rect2(cxy, Vector2(9, 1)), Color("7a7a88"))
		draw_rect(Rect2(cxy + Vector2(3, 3), Vector2(3, 3)), Color("2a2a30"))
		draw_rect(Rect2(cxy + Vector2(3, 3), Vector2(1, 1)), Color("9a9aa8"))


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
		var tw := PixelFont.width(tag)
		var tx := round(vp.x * 0.5 - tw * 0.5) if Layout.portrait else 30.0
		_ribbon(Rect2(tx - 8, ty - 3, tw + 16, 13))
		PixelFont.draw_outlined(self, Vector2(tx, ty), tag, Color("ffd9a8"))
	else:
		_draw_board(vp)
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
				info = lock_text(lid)
			var info_y := _buttons[_shown.size()].position.y - 13
			PixelFont.draw_centered(self, vp.x * 0.5, info_y, info, Pal.LILAC, 1, Pal.INK)
		# What this part of the map is about, in a line or two under the buttons.
		var by: float = _buttons[_shown.size()].position.y + _buttons[_shown.size()].size.y + 10.0
		var rows := Hud._wrap_words(PAGE_BLURB[_page], int((vp.x - 24.0) / PixelFont.ADVANCE))
		# A dark band behind them, so the words stay clear of the painted peaks.
		for band in 3:
			draw_rect(Rect2(0, by - 6 + band * 2, vp.x, rows.size() * 10 + 10 - band * 4), Color(0.05, 0.04, 0.1, 0.3))
		for r in rows:
			PixelFont.draw_centered(self, vp.x * 0.5, by, r, Pal.PAPER, 1, Pal.INK)
			by += 10
		_blurb_end = by
	if _mode == "levels" and Layout.portrait:
		_draw_parade(vp)
	if _follow and Net.follower():
		var host := str(Net.players.get(1, {}).get("name", "THE HOST")).to_upper()
		var msg := "%s PICKS THE CHAPTER. YOU FOLLOW." % host
		var my := (_leave.position.y - 12.0) if is_instance_valid(_leave) else vp.y - 40.0
		PixelFont.draw_centered(self, vp.x * 0.5, my, msg, Color("ffd76a"), 1, Pal.INK)
	# On an upright phone the logo fills the top, so the version moves to the bottom corner.
	if not (Layout.portrait and _mode == "title"):
		PixelFont.draw_right(self, vp.x - 4, 4.0, "VERSION 1.10 - A NEW STORY", Color(Pal.YELLOW, 0.8), 1, Pal.INK)


## A dark translucent ribbon under the subtitle, with gold filigree running out from both ends.
func _ribbon(r: Rect2) -> void:
	r.position = r.position.round()
	draw_rect(r, Color("140c1e", 0.55))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(Color("e0b15a"), 0.45))
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color(Color("e0b15a"), 0.45))
	for side in [-1, 1]:
		var ex: float = r.position.x if side < 0 else r.end.x
		var my: float = r.position.y + floor(r.size.y * 0.5)
		# Swallowtail notch.
		for i in 4:
			draw_rect(Rect2(ex + (side * i if side > 0 else -i - 1), r.position.y + i, 1, r.size.y - i * 2), Color("140c1e", 0.55 - i * 0.1))
		# Filigree: a fading gold line with a diamond and a small curl.
		var fx: float = ex + side * 6.0
		for i in 14:
			draw_rect(Rect2(fx + side * i - (0 if side > 0 else 1), my, 1, 1), Color(Color("e0b15a"), 0.8 - i * 0.05))
		var dx: float = fx + side * 5.0
		draw_rect(Rect2(dx - 1, my - 1, 3, 3), Color("140c1e"))
		draw_rect(Rect2(dx, my - 2, 1, 5), Color("ffd76a"))
		draw_rect(Rect2(dx - 2, my, 5, 1), Color("ffd76a"))
		draw_rect(Rect2(fx + side * 12.0, my - 2, 1, 2), Color(Color("e0b15a"), 0.5))
		draw_rect(Rect2(fx + side * 13.0, my - 3, 1, 1), Color(Color("e0b15a"), 0.4))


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
var _blurb_end := 0.0


func _draw_parade(vp: Vector2) -> void:
	var ground := vp.y - 26
	# Short phone screens: keep the runner clear of the page blurb. Lower the road a little,
	# and when there still isn't room, the blocks run alone along the bottom edge.
	var hero := true
	if ground - 34.0 < _blurb_end:
		ground = maxf(ground, _blurb_end + 34.0)
		if ground > vp.y - 10.0:
			ground = vp.y - 9.0
			hero = false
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
		if ground + 18.0 <= vp.y:
			PixelFont.draw(self, Vector2(x + 4, ground + 11), label, Color(c, 0.8))
		x += 96
		i += 1
	if hero:
		var pose := "run%d" % (int(_time * 11.0) % 6)
		Sprites.draw_char(self, "", pose, Vector2(round(vp.x * 0.3) + 6, ground))


static func _card_lines_p(name: String, px: float) -> Array:
	var t := name.trim_prefix("THE ").replace("-", "- ")
	# A word wider than the notice: drop a possessive ("FAMILIAR'S" -> "FAMILIAR"), else break
	# it in two with a hyphen ("CHECK-" "POINTS") rather than cutting it short.
	var words: Array = []
	for w in t.split(" ", false):
		if PixelFont.width_p(w) > px and w.ends_with("'S"):
			w = w.trim_suffix("'S")
		if PixelFont.width_p(w) > px and w.length() >= 6:
			var cut := int(ceil(w.length() / 2.0)) - 1
			words.append(w.substr(0, cut) + "-")
			words.append(w.substr(cut))
		else:
			words.append(w)
	var out: Array = []
	var line := ""
	for w in words:
		var joined: String = w if line == "" else (line + w if line.ends_with("-") else line + " " + w)
		if line != "" and PixelFont.width_p(joined) > px:
			out.append(line)
			line = w
		else:
			line = joined
	if line != "":
		out.append(line)
	if out.size() > 2:
		out = [out[0], " ".join(out.slice(1))]
	for i in out.size():
		var l: String = out[i]
		while l.length() > 2 and PixelFont.width_p(l) > px:
			l = l.substr(0, l.length() - 2) + "."
		out[i] = l
	return out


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

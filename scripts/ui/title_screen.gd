class_name TitleScreen
extends Control

## Title, then the level list. Behind it the hero runs along a looping row of command blocks.

signal play_level(id: int)

var LEVELS: Array = []
const PARADE := ["git init", "git add .", "git commit", "git push"]

var _time := 0.0
var _mode := "title"  # "title" | "levels"
var _buttons: Array[PixelButton] = []
var _selected := 0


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
	var backdrop := Backdrop.new()
	backdrop.drift = 12.0
	bg.add_child(backdrop)
	_show_title()
	get_viewport().size_changed.connect(_layout)


func _clear() -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()


func _show_title() -> void:
	_mode = "title"
	_clear()
	var play := PixelButton.new("PLAY", Pal.GREEN, 2)
	play.size = Vector2(110, 24)
	play.pressed.connect(_show_levels)
	add_child(play)
	_buttons.append(play)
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
	_layout()
	play.grab_focus.call_deferred()


func _show_levels() -> void:
	_mode = "levels"
	_clear()
	for l in LEVELS:
		# Each part of the story has its own colour: the valley, the sky, the team, the fixes.
		var tint: Color = [Pal.GREEN, Pal.PURPLE, Pal.PURPLE, Pal.TEAL, Pal.BLUE, Pal.RED, Pal.LILAC, Pal.YELLOW, Pal.ORANGE, Pal.GOLD, Pal.SKY_BLUE, Pal.LILAC][(int(l[0]) - 1) % 12]
		var b := PixelButton.new("", tint, 1)
		b.size = Vector2(62, 92)
		b.disabled = not is_unlocked(l[0])
		var id: int = l[0]
		b.pressed.connect(func(): play_level.emit(id))
		b.extra_draw = func(btn): _draw_card(btn, l)
		add_child(b)
		_buttons.append(b)
	var back := PixelButton.new("BACK", Pal.ORANGE, 1)
	back.size = Vector2(60, 16)
	back.pressed.connect(_show_title)
	add_child(back)
	_buttons.append(back)
	_layout()
	_buttons[0].grab_focus.call_deferred()


static func is_unlocked(id: int) -> bool:
	if id > Levels.COUNT:
		return false
	return id == 1 or Save.best_stars(id - 1) > 0


func _layout() -> void:
	var vp := get_viewport_rect().size
	if _mode == "title":
		_buttons[0].position = Vector2(round(vp.x * 0.5 - 55), round(vp.y * 0.5 + 18))
		_buttons[1].position = Vector2(round(vp.x * 0.5 - 55), round(vp.y * 0.5 + 50))
		_buttons[2].position = Vector2(round(vp.x * 0.5 - 55), round(vp.y * 0.5 + 72))
	else:
		var n := LEVELS.size()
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
		_buttons[n].position = Vector2(round(vp.x * 0.5 - 30), top + rows * 96 + 18)


func _draw_card(b: PixelButton, l: Array) -> void:
	var id: int = l[0]
	var cx := b.size.x * 0.5
	PixelFont.draw_centered(b, cx, 4, "CHAPTER", Color(Pal.WHITE, 0.6) if not b.disabled else Pal.STONE_LIGHT)
	PixelFont.draw_centered(b, cx, 13, str(id), Pal.WHITE if not b.disabled else Pal.STONE_LIGHT, 3, Pal.INK)
	var words: PackedStringArray = (l[1] as String).split(" ")
	for i in words.size():
		PixelFont.draw_centered(b, cx, 38 + i * 10, words[i], Pal.WHITE if not b.disabled else Pal.STONE_LIGHT, 1, Pal.INK)
	if b.disabled:
		b.draw_texture(Sprites.lock(), Vector2(cx - 3, 64))
		PixelFont.draw_centered(b, cx, 76, "SOON" if id > Levels.COUNT else "LOCKED", Pal.STONE_LIGHT)
	else:
		var stars := Save.best_stars(id)
		for s in 3:
			var t := Sprites.star()
			b.draw_texture(t, Vector2(cx - 13 + s * 9, 66), Color.WHITE if s < stars else Color(0.2, 0.2, 0.25))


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
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	if _mode == "title":
		var bob := round(sin(_time * 1.6) * 2.0)
		if Layout.portrait:
			PixelFont.draw_title(self, vp.x * 0.5, 40 + bob, "A GIT STORY", Pal.WHITE, Pal.GOLD, 3)
			PixelFont.draw_centered(self, vp.x * 0.5, 76, "an adventure in 12 chapters,", Pal.LILAC, 1, Pal.INK)
			PixelFont.draw_centered(self, vp.x * 0.5, 86, "written in git commands", Pal.LILAC, 1, Pal.INK)
		else:
			PixelFont.draw_title(self, vp.x * 0.5, 40 + bob, "A GIT STORY", Pal.WHITE, Pal.GOLD, 4)
			PixelFont.draw_centered(self, vp.x * 0.5, 82, "an adventure in 12 chapters, written in git commands", Pal.LILAC, 1, Pal.INK)
		# Tiny commit graph under the title.
		var colors := [Pal.GREEN, Pal.YELLOW, Pal.ORANGE, Pal.PURPLE]
		for i in 4:
			var p := Vector2(vp.x * 0.5 - 45 + i * 30, 104)
			if i < 3:
				draw_rect(Rect2(p.x + 4, p.y + 3, 26, 1), Pal.DUSK)
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(9, 9)), Pal.INK)
			var lit := int(_time * 2.0) % 5 > i
			draw_rect(Rect2(p, Vector2(7, 7)), colors[i] if lit else Pal.NIGHT_2)
	else:
		PixelFont.draw_title(self, vp.x * 0.5, 22, "CHOOSE A CHAPTER", Pal.WHITE, Pal.GOLD, 2)
		var f := get_viewport().gui_get_focus_owner()
		var i := _buttons.find(f)
		if i >= 0 and i < LEVELS.size():
			var info: String = LEVELS[i][2]
			if _buttons[i].disabled and LEVELS[i][0] <= Levels.COUNT:
				info = "finish level %d to unlock" % (LEVELS[i][0] - 1)
			var info_y := _buttons[LEVELS.size()].position.y - 13
			PixelFont.draw_centered(self, vp.x * 0.5, info_y, info, Pal.LILAC, 1, Pal.INK)
	if _mode == "title" or Layout.portrait:
		_draw_parade(vp)
	PixelFont.draw_right(self, vp.x - 4, 4, "VERSION 0.8 - FANTASY", Pal.YELLOW, 1, Pal.INK)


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
	var pose := "run_%d" % (int(_time * 12.0) % 4 + 1)
	draw_texture(Sprites.hero(pose), Vector2(round(vp.x * 0.3), ground - 16))

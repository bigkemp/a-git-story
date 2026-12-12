class_name PauseMenu
extends Control

signal resume
signal restart
signal quit
signal spellbook
signal journal_map

var _buttons: Array[PixelButton] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var labels := [["RESUME", Pal.GREEN, resume], ["RESTART CHAPTER", Pal.YELLOW, restart], ["MAIN MENU", Pal.ORANGE, quit]]
	if Net.coop() and Net.follower():
		# In co-op the shared world belongs to the host: a friend restarting alone would split it.
		labels.remove_at(1)
	for l in labels:
		var b := PixelButton.new(l[0], l[1], 1)
		b.size = Vector2(120, 18)
		add_child(b)
		var sig: Signal = l[2]
		b.pressed.connect(func(): sig.emit())
		_buttons.append(b)
	# Sound and narrator switches, so a phone player can change them mid-chapter.
	var sound := PixelButton.new("SOUND: ON" if not Sfx.muted else "SOUND: OFF", Pal.SKY_BLUE, 1)
	sound.pressed.connect(func():
		Sfx.muted = not Sfx.muted
		sound.text = "SOUND: ON" if not Sfx.muted else "SOUND: OFF"
		sound.queue_redraw())
	var voice := PixelButton.new("VOICE: ON" if Sfx.voice_on else "VOICE: OFF", Pal.LILAC, 1)
	voice.pressed.connect(func():
		Sfx.voice_on = not Sfx.voice_on
		voice.text = "VOICE: ON" if Sfx.voice_on else "VOICE: OFF"
		if not Sfx.voice_on:
			Sfx.stop_voice()
		voice.queue_redraw())
	var buzz := PixelButton.new("BUZZ: ON" if Sfx.haptics else "BUZZ: OFF", Pal.TEAL, 1)
	buzz.pressed.connect(func():
		Sfx.haptics = not Sfx.haptics
		buzz.text = "BUZZ: ON" if Sfx.haptics else "BUZZ: OFF"
		Sfx.buzz(30)
		buzz.queue_redraw())
	var book := PixelButton.new("SPELLBOOK", Pal.GOLD, 1)
	book.pressed.connect(func(): spellbook.emit())
	var map := PixelButton.new("JOURNAL MAP", Pal.TEAL, 1)
	map.pressed.connect(func(): journal_map.emit())
	var extras: Array = [voice, sound, book, map]
	if DisplayServer.is_touchscreen_available():
		extras.push_front(buzz)
	for b in extras:
		add_child(b)
		_buttons.insert(2, b)
	_layout()
	get_viewport().size_changed.connect(_layout)
	_buttons[0].grab_focus.call_deferred()


func _layout() -> void:
	var vp := get_viewport_rect().size
	var w := 170.0 if Layout.portrait else 120.0
	var h := 26.0 if Layout.portrait else 18.0
	var step := h + 6.0
	var top := vp.y * 0.5 - step * _buttons.size() * 0.5 + 18.0
	for i in _buttons.size():
		_buttons[i].size = Vector2(w, h)
		_buttons[i].position = Vector2(round(vp.x * 0.5 - w * 0.5), round(top + i * step))


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		resume.emit()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(Pal.INK, 0.7))
	# A grimoire page behind the buttons: leather border, parchment-dark inside, gold corners.
	var first := _buttons[0].position
	var last := _buttons[-1].position + _buttons[-1].size
	var panel := Rect2(first.x - 14, first.y - 36, (last.x - first.x) + 28, (last.y - first.y) + 48)
	draw_rect(Rect2(panel.position + Vector2(0, 4), panel.size), Color(Pal.INK, 0.6))
	draw_rect(panel.grow(2), Pal.INK)
	draw_rect(panel.grow(1), Color("3a1a2e"))
	draw_rect(panel, Color("1a1214"))
	draw_rect(Rect2(panel.position, Vector2(panel.size.x, 1)), Color("5a2a4a"))
	for c in [panel.position, Vector2(panel.end.x - 6, panel.position.y), Vector2(panel.position.x, panel.end.y - 6), panel.end - Vector2(6, 6)]:
		draw_rect(Rect2(c, Vector2(6, 6)), Pal.shade(Pal.GOLD, 0.15))
		draw_rect(Rect2(c + Vector2(2, 2), Vector2(2, 2)), Pal.light(Pal.GOLD, 0.3))
	draw_rect(Rect2(panel.position.x + 8, first.y - 8, panel.size.x - 16, 1), Color(Pal.GOLD, 0.35))
	PixelFont.draw_title(self, vp.x * 0.5, first.y - 28, "PAUSED", Pal.WHITE, Pal.GOLD, 2)

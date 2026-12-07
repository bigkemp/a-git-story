class_name PartyScreen
extends Control

## PLAY TOGETHER: gather a party of up to 10 wizards. Each one plays their own journal, but
## everyone in the same chapter sees the others walking about, and hears when someone finishes.
##
## Browser games link up with invite codes (no server): the host makes one invite per friend,
## the friend pastes it and gets an answer code, the host pastes the answer. Desktop builds can
## also host on the local network and join by IP address.

signal back

var _buttons: Array[PixelButton] = []
var _field: LineEdit
var _code := ""
var _code_label := ""
var _time := 0.0
var _busy := false
var _mode_seen := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	var backdrop := Backdrop.new()
	backdrop.drift = 8.0
	bg.add_child(backdrop)
	_field = LineEdit.new()
	_field.placeholder_text = "paste a code (or an IP address) here"
	_field.add_theme_font_size_override("font_size", 8)
	var box := StyleBoxFlat.new()
	box.bg_color = Pal.INK
	box.border_color = Pal.GOLD
	box.set_border_width_all(1)
	box.set_content_margin_all(3)
	_field.add_theme_stylebox_override("normal", box)
	var focus := box.duplicate()
	focus.border_color = Pal.GREEN
	_field.add_theme_stylebox_override("focus", focus)
	_field.add_theme_color_override("font_color", Pal.GREEN)
	_field.size = Vector2(220, 16)
	add_child(_field)
	Net.changed.connect(func():
		# The host may switch modes while a friend looks at this screen.
		if _mode_seen != Net.party_mode:
			_mode_seen = Net.party_mode
			_build()
		queue_redraw())
	_mode_seen = Net.party_mode
	_build()
	get_viewport().size_changed.connect(_layout)


func _btn(text: String, color: Color, cb: Callable) -> PixelButton:
	var b := PixelButton.new(text, color, 1)
	b.size = Vector2(108, 16)
	b.pressed.connect(cb)
	add_child(b)
	_buttons.append(b)
	return b


func _build() -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	var web := OS.has_feature("web")
	if Net.mode == "":
		_btn("HOST A PARTY", Pal.GREEN, func():
			Net.host_rtc() if Net.webrtc_ok() else Net.host_lan()
			_build())
		_btn("JOIN WITH INVITE", Pal.SKY_BLUE, _join_invite)
		if not web:
			_btn("HOST ON LAN", Pal.TEAL, func():
				Net.host_lan()
				_build())
			_btn("JOIN LAN BY IP", Pal.TEAL, func():
				if Net.join_lan(_field.text if _field.text.strip_edges() != "" else "127.0.0.1"):
					_build())
	elif Net.mode == "host":
		if Net._rtc != null:
			_btn("NEW INVITE", Pal.GREEN, _new_invite)
			_btn("ADD ANSWER", Pal.SKY_BLUE, func():
				var t := _paste()
				if t != "" and Net.accept_answer(t):
					_field.text = ""
					_code = ""
				queue_redraw())
		_btn("LEAVE PARTY", Pal.RED, func():
			Net.leave()
			_code = ""
			_build())
	else:
		_btn("COPY ANSWER", Pal.GREEN, func(): _copy())
		_btn("LEAVE PARTY", Pal.RED, func():
			Net.leave()
			_code = ""
			_build())
	if Net.mode == "host":
		_btn("MODE: " + ("QUEST TOGETHER" if Net.party_mode == "coop" else "RACE"), Pal.ORANGE, func():
			Net.set_party_mode("race" if Net.party_mode == "coop" else "coop")
			_build())
	if web:
		_btn("PASTE", Pal.LILAC, func():
			var t := _paste(true)
			if t != "":
				_field.text = t)
	_btn("START PLAYING", Pal.GOLD, func(): back.emit())
	_layout()
	queue_redraw()


func _new_invite() -> void:
	if _busy:
		return
	_busy = true
	_code_label = "GATHERING THE ROAD..."
	queue_redraw()
	Net.make_invite(func(code: String):
		_busy = false
		_code = code
		_code_label = "INVITE COPIED: SEND IT TO ONE FRIEND"
		_copy()
		queue_redraw())


func _join_invite() -> void:
	var t := _paste()
	if t == "":
		Net.status = "paste the host's invite in the box, then press JOIN again" if OS.has_feature("web") else "paste the host's invite code first"
		queue_redraw()
		return
	_code_label = "WRITING YOUR ANSWER..."
	if Net.accept_invite(t, func(code: String):
		_code = code
		_code_label = "ANSWER COPIED: SEND IT BACK TO THE HOST"
		_copy()
		queue_redraw()):
		_field.text = ""
		_build()


## The code in the box. In the browser, an empty box (or the PASTE button) opens a real text box
## over the game, where phones can long-press to paste; its result lands in the field.
func _paste(force_prompt: bool = false) -> String:
	var t := _field.text.strip_edges()
	if t == _code.strip_edges():
		t = ""  # that's our own code, shown for copying, not something to paste
	if (t == "" or force_prompt) and OS.has_feature("web"):
		_ask_web_paste()
		return ""
	return Net.clean_code(t)


var _waiting_paste := false
var _then: Callable


func _ask_web_paste(then: Callable = Callable()) -> void:
	_then = then
	_waiting_paste = true
	JavaScriptBridge.eval("window.gitStory && window.gitStory.askPaste()", true)


func _poll_web_paste() -> void:
	if not _waiting_paste:
		return
	if bool(JavaScriptBridge.eval("!!(window.gitStory && window.gitStory.open)", true)):
		return
	_waiting_paste = false
	var got := str(JavaScriptBridge.eval("(window.gitStory && window.gitStory.result) || ''", true))
	got = Net.clean_code(got)
	if got == "":
		return
	_field.text = got
	Net.status = "code pasted: now press %s" % ("ADD ANSWER" if Net.mode == "host" else "JOIN WITH INVITE")
	queue_redraw()


func _copy() -> void:
	if _code == "":
		return
	DisplayServer.clipboard_set(_code)
	_field.text = _code
	_field.select_all()
	Sfx.play("ok")
	if OS.has_feature("web"):
		# Some phone browsers refuse silent copying; show the code in a box they can copy from.
		JavaScriptBridge.eval("window.gitStory ? window.gitStory.showCopy(%s) : (navigator.clipboard && navigator.clipboard.writeText(%s))" % [JSON.stringify(_code), JSON.stringify(_code)], true)


func _layout() -> void:
	var vp := get_viewport_rect().size
	var cols := 1 if Layout.portrait else 2
	var top := vp.y * 0.5 - 6 if not Layout.portrait else 150.0
	for i in _buttons.size():
		var col := i % cols
		var row := i / cols
		if Layout.portrait:
			# Big thumb-sized keys on phones.
			_buttons[i].size = Vector2(170, 26)
			_buttons[i].position = Vector2(round(vp.x * 0.5 - 85), round(top + row * 32))
			continue
		var x := vp.x * 0.5 - (cols * 112 - 4) * 0.5 + col * 112
		_buttons[i].position = Vector2(round(x), round(top + row * 20))
	_field.size = Vector2(minf(vp.x - 20, 230), 22 if Layout.portrait else 16)
	_field.position = Vector2(round(vp.x * 0.5 - _field.size.x * 0.5), round(top - 24))


func _process(delta: float) -> void:
	_time += delta
	if OS.has_feature("web"):
		_poll_web_paste()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		back.emit()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var vp := get_viewport_rect().size
	var cx := vp.x * 0.5
	var t := 10.0
	var pw := minf(vp.x - 12, 300)
	draw_rect(Rect2(cx - pw * 0.5 - 1, 5, pw + 2, _field.position.y - 14), Pal.INK)
	draw_rect(Rect2(cx - pw * 0.5, 6, pw, _field.position.y - 16), Color(Pal.NIGHT_2, 0.92))
	draw_rect(Rect2(cx - pw * 0.5, 6, pw, 1), Pal.GOLD)
	PixelFont.draw_title(self, cx, t, "PLAY TOGETHER", Pal.WHITE, Pal.GOLD, 2)
	t += 22
	PixelFont.draw_centered(self, cx, t, "A PARTY OF UP TO %d WIZARDS" % Net.MAX_PLAYERS, Pal.PAPER, 1, Pal.INK)
	t += 10
	PixelFont.draw_centered(self, cx, t, "YOU ARE " + Net.my_name.to_upper(), Pal.GOLD, 1, Pal.INK)
	t += 14
	# The party: a little wizard for everyone connected.
	var n := Net.count()
	var looks := ["", "MIRA", "SAM"]
	var w := n * 16
	for i in n:
		var bob := round(sin(_time * 4.0 + i) * 1.5) if Net.online() else 0.0
		draw_texture(Sprites.hero("idle" if i > 0 else "cheer" if Net.online() else "idle", false, looks[i % 3]), Vector2(cx - w * 0.5 + i * 16 + 2, t + bob))
	t += 22
	if Net.mode != "":
		var mode_text := "QUEST TOGETHER: ONE WORLD, ANY SPELL BUILDS FOR ALL" if Net.party_mode == "coop" else "RACE: SAME CHAPTER, RIVALS RUN AS COLOURED SHADOWS"
		for line in _wrap(mode_text, 46 if not Layout.portrait else 38):
			PixelFont.draw_centered(self, cx, t, line, Pal.ORANGE, 1, Pal.INK)
			t += 9
		t += 3
	var st := Net.status if Net.status != "" else "host a party, or join one with an invite code"
	for line in _wrap(st.to_upper(), 46 if not Layout.portrait else 38):
		PixelFont.draw_centered(self, cx, t, line, Pal.GREEN if Net.online() else Pal.PAPER_SHADE, 1, Pal.INK)
		t += 9
	if _code_label != "":
		PixelFont.draw_centered(self, cx, _field.position.y - 10, _code_label, Pal.YELLOW, 1, Pal.INK)
	# How it works, at the bottom.
	var how := [
		"HOST: NEW INVITE, SEND IT. PASTE THEIR ANSWER, ADD ANSWER.",
		"FRIEND: PASTE THE INVITE, JOIN, SEND THE ANSWER BACK.",
		"HOST PICKS THE MODE: RACE OR QUEST TOGETHER.",
	]
	var lines: Array = []
	for line in how:
		lines.append_array(_wrap(line, 60 if not Layout.portrait else 38))
	var by := vp.y - 6 - lines.size() * 9
	for l in lines:
		PixelFont.draw_centered(self, cx, by, l, Color(Pal.PAPER, 0.7), 1, Pal.INK)
		by += 9


static func _wrap(text: String, n: int) -> Array:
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

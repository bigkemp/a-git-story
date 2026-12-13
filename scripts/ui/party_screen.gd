class_name PartyScreen
extends Control

## PLAY TOGETHER, as a wizard with one step per screen (P, 2026-12-07):
##   1. Host a party, or join one.
##   2. Host: pick Race or Quest together, and the chapter.   Join: type the 5-number code.
##   3. Host: the party code to share, and the campfire filling up as friends arrive; START.
##      Join: waiting at the fire until the host starts.
## Parties link through the page host's room service with a short number code. Where that
## service isn't there (a page opened outside claude.ai, or a desktop build) the old long invite
## codes (browser) or LAN by IP address (desktop) take its place, still one step per screen.

signal back

var _step := "choose"
var _buttons: Array[PixelButton] = []
var _time := 0.0
var _chapter := 1
var _typed := ""
var _kind := ""  # "room", "rtc" or "lan", once known
var _probe_t := 0.0
var _rtc_code := ""
var _rtc_wait := 0.0
var _rtc_busy := false
var _waiting_paste := ""
var _note := ""
var _note_t := 0.0
var _camp: Campfire
var _count_seen := 1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	_camp = Campfire.new()
	bg.add_child(_camp)
	_chapter = TitleScreen.next_chapter()
	Net.room_probe()
	Net.changed.connect(_on_net)
	if Net.mode != "":
		_step = "host_lobby" if Net.mode == "host" else "join_lobby"
		_kind = Net.transport
	_build()
	get_viewport().size_changed.connect(_build)


func _on_net() -> void:
	var n := Net.count()
	if n > _count_seen:
		_flash("%s JOINED THE FIRE" % _newest_name())
	_count_seen = n
	# Dropped out of a party (host left, link lost): back to where the error makes sense.
	if Net.mode == "" and _step in ["host_lobby", "join_lobby", "join_connecting", "join_answer"]:
		_step = "join_code" if _step != "host_lobby" else "host_setup"
		_build()
		return
	if _step == "join_connecting" and Net.online():
		_step = "join_lobby"
		_build()
		return
	queue_redraw()


func _newest_name() -> String:
	var ids := Net.players.keys()
	ids.sort()
	return str(Net.players[ids[-1]].get("name", "A WIZARD")).to_upper() if not ids.is_empty() else "A WIZARD"


func _flash(t: String) -> void:
	_note = t
	_note_t = 3.0


# --- Which way can this page link up? ------------------------------------------------------------

func _resolve_kind() -> String:
	if _kind != "":
		return _kind
	var st := Net.room_state()
	if st == "ready":
		_kind = "room"
	elif st == "off" or _probe_t > 25.0:
		_kind = "rtc" if OS.has_feature("web") else "lan"
	return _kind


# --- Steps --------------------------------------------------------------------------------------

func _go(step: String) -> void:
	_step = step
	Net.error = "" if step in ["choose", "host_setup"] else Net.error
	_build()


func _btn(text: String, color: Color, cb: Callable, w: float = 0.0, h: float = 0.0) -> PixelButton:
	var b := PixelButton.new(text, color, 1)
	b.size = Vector2(w if w > 0 else 160.0, h if h > 0 else (26.0 if Layout.portrait else 18.0))
	b.pressed.connect(cb)
	add_child(b)
	_buttons.append(b)
	return b


func _panel() -> Rect2:
	var vp := get_viewport_rect().size
	# The panel spans the width; the campfire (where the party gathers) shows below it.
	if Layout.portrait:
		return Rect2(8, 8, vp.x - 16, round(vp.y * 0.58))
	# Desktop: a narrower page, so lines stay short and the fire shows on both sides.
	var w := minf(vp.x - 16, 400.0)
	return Rect2(round(vp.x * 0.5 - w * 0.5), 10, w, round(vp.y * 0.7))


func _build() -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	var pr := _panel()
	var cx := pr.position.x + pr.size.x * 0.5
	var bw := minf(pr.size.x - 24, 200)
	var bh := 26.0 if Layout.portrait else 18.0
	var gap := bh + (8.0 if Layout.portrait else 5.0)
	var y := pr.position.y + (96.0 if Layout.portrait else 70.0)
	var back_text := "BACK"
	var next_text := ""
	var next_cb := Callable()
	match _step:
		"choose":
			var h := _btn("HOST A PARTY", Pal.GREEN, func(): _go("host_setup"), bw, bh + 8)
			h.position = Vector2(round(cx - bw * 0.5), y)
			var j := _btn("JOIN A PARTY", Pal.SKY_BLUE, func():
				_typed = ""
				_go("join_code"), bw, bh + 8)
			j.position = Vector2(round(cx - bw * 0.5), y + gap + 30)
		"host_setup":
			var half := (bw - 6) * 0.5
			var race := _btn("RACE", Pal.ORANGE if Net.party_mode == "race" else Pal.shade(Pal.GOLD, 0.55), func():
				Net.party_mode = "race"
				_build(), half, bh)
			race.position = Vector2(round(cx - bw * 0.5), y)
			var coop := _btn("TOGETHER", Pal.TEAL if Net.party_mode == "coop" else Pal.shade(Pal.GOLD, 0.55), func():
				Net.party_mode = "coop"
				_build(), half, bh)
			coop.position = Vector2(round(cx - bw * 0.5 + half + 6), y)
			next_text = "NEXT"
			next_cb = _open_party
		"host_lobby":
			if _kind == "room":
				var copy := _btn("COPY CODE", Pal.LILAC, _copy_code, (bw - 6) * 0.5, bh)
				copy.position = Vector2(round(cx - bw * 0.5), y + (52.0 if Layout.portrait else 40.0))
				var share := _btn("SHARE", Pal.SKY_BLUE, _share_code, (bw - 6) * 0.5, bh)
				share.position = Vector2(round(cx + 3), y + (52.0 if Layout.portrait else 40.0))
			elif _kind == "rtc":
				var inv := _btn("1. MAKE AN INVITE", Pal.GREEN, _new_invite, bw, bh)
				inv.position = Vector2(round(cx - bw * 0.5), y)
				var ans := _btn("2. PASTE THEIR ANSWER", Pal.SKY_BLUE, func(): _ask_paste("answer"), bw, bh)
				ans.position = Vector2(round(cx - bw * 0.5), y + gap)
			back_text = "LEAVE"
			next_text = "TO THE MAP" if Net.locked else "START"
			next_cb = func():
				Sfx.play("ok")
				Net.start_party()
		"join_code":
			if _resolve_kind() == "room" or _kind == "lan" or _kind == "":
				var box := _btn("", Pal.GOLD, _ask_code, bw, 34 if Layout.portrait else 26)
				box.position = Vector2(round(cx - bw * 0.5), y + 8)
				box.extra_draw = _draw_code_box
				box.disabled = _kind == ""
				if OS.has_feature("web"):
					var tp := _btn("TYPE OR PASTE", Pal.LILAC, _ask_code, bw, bh)
					tp.position = Vector2(round(cx - bw * 0.5), y + gap + 30)
				next_text = "JOIN"
				next_cb = _join
			else:
				var p := _btn("PASTE THE INVITE", Pal.SKY_BLUE, func(): _ask_paste("invite"), bw, bh + 8)
				p.position = Vector2(round(cx - bw * 0.5), y + (64.0 if Layout.portrait else 48.0))
		"join_connecting":
			back_text = "CANCEL"
		"join_answer":
			var c := _btn("COPY ANSWER AGAIN", Pal.GREEN, _copy_rtc, bw, bh)
			c.position = Vector2(round(cx - bw * 0.5), y + 30)
			back_text = "CANCEL"
		"join_lobby":
			back_text = "LEAVE"
	# Back and next live at the bottom of the panel (phones: at the bottom of the screen).
	var vp := get_viewport_rect().size
	var by := vp.y - bh - (12 if Layout.portrait else 8)
	var nav_w := 96.0 if Layout.portrait else 100.0
	var bk := _btn(back_text, Pal.RED if back_text in ["LEAVE", "CANCEL"] else Pal.ORANGE, _on_back, nav_w, bh)
	bk.position = Vector2(round(pr.position.x + 6), by)
	if next_text != "":
		var nx := _btn(next_text, Pal.GOLD, next_cb, nav_w, bh)
		# Desktop: both on the left, clear of the party round the fire on the right.
		nx.position = Vector2(round(pr.end.x - nav_w - 6), by) if Layout.portrait else Vector2(round(pr.position.x + nav_w + 16), by)
		if _step == "join_code" and _kind != "lan" and _typed.length() < 5:
			nx.disabled = true
	queue_redraw()


func _on_back() -> void:
	match _step:
		"choose":
			back.emit()
		"host_setup", "join_code":
			_go("choose")
		"host_lobby":
			Net.leave()
			_go("host_setup")
		"join_connecting", "join_answer", "join_lobby":
			Net.leave()
			Net.error = ""
			_go("join_code")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_on_back()
		get_viewport().set_input_as_handled()
		return
	# Desktop keyboards type the code (or an IP address on LAN) straight in.
	if _step == "join_code" and event is InputEventKey and event.pressed:
		var k := event as InputEventKey
		var ch := char(k.unicode) if k.unicode > 0 else ""
		if k.keycode == KEY_BACKSPACE:
			_typed = _typed.substr(0, maxi(0, _typed.length() - 1))
		elif k.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			_join()
		elif ch >= "0" and ch <= "9" or (ch == "." and _kind == "lan"):
			_typed = (_typed + ch).substr(0, 15 if _kind == "lan" else 5)
		else:
			return
		Net.error = ""
		_build()
		get_viewport().set_input_as_handled()


# --- Host ---------------------------------------------------------------------------------------

func _unlocked() -> Array:
	var out: Array = []
	for i in range(1, Levels.COUNT + 1):
		if TitleScreen.is_unlocked(i):
			out.append(i)
	return out if not out.is_empty() else [1]


func _shift_chapter(d: int) -> void:
	var list := _unlocked()
	var at := list.find(_chapter)
	_chapter = list[posmod((at if at >= 0 else 0) + d, list.size())]
	queue_redraw()


func _chapter_name(id: int) -> String:
	var n := Story.chapter(id)
	if n == "":
		n = str(Levels.get_level(id).get("name", ""))
	return n.to_upper()


func _open_party() -> void:
	match _resolve_kind():
		"room":
			Net.host_room()
		"rtc":
			Net.host_rtc()
		"lan":
			if not Net.host_lan():
				Net.error = Net.status
				queue_redraw()
				return
		_:
			_flash("ONE MOMENT...")
			return
	Net.set_party_mode(Net.party_mode)
	_count_seen = 1
	_go("host_lobby")


func _copy_code() -> void:
	_copy_text(Net.code, false)
	_flash("CODE COPIED")


func _share_code() -> void:
	var text := "Join my A Git Story party! Open the game, tap PLAY TOGETHER, JOIN A PARTY and type %s" % Net.code
	if OS.has_feature("web") and bool(Net._js("window.gitStoryRoom.share(%s)" % JSON.stringify(text))):
		return
	_copy_text(text, false)
	_flash("MESSAGE COPIED: PASTE IT TO A FRIEND")


func _new_invite() -> void:
	if _rtc_busy:
		return
	_rtc_busy = true
	_flash("WRITING THE INVITE...")
	Net.make_invite(func(c: String):
		_rtc_busy = false
		_rtc_code = c
		_copy_rtc()
		_flash("INVITE COPIED: SEND IT TO ONE FRIEND"))


func _copy_rtc() -> void:
	_copy_text(_rtc_code, true)


func _copy_text(t: String, box: bool) -> void:
	if t == "":
		return
	DisplayServer.clipboard_set(t)
	Sfx.play("ok")
	if OS.has_feature("web"):
		if box:
			# Some phone browsers refuse silent copying; show a box they can copy from.
			Net._js("window.gitStory && window.gitStory.showCopy(%s)" % JSON.stringify(t))
		else:
			Net._js("navigator.clipboard && navigator.clipboard.writeText(%s).catch(function(){})" % JSON.stringify(t))


# --- Join ---------------------------------------------------------------------------------------

func _ask_code() -> void:
	if OS.has_feature("web"):
		_waiting_paste = "code"
		Net._js("window.gitStory && window.gitStory.askCode()")


func _ask_paste(what: String) -> void:
	if not OS.has_feature("web"):
		var t := DisplayServer.clipboard_get()
		_use_paste(what, t)
		return
	_waiting_paste = what
	var title := "Paste the invite" if what == "invite" else "Paste your friend's answer"
	Net._js("window.gitStory && window.gitStory.askPaste(%s)" % JSON.stringify(title))


func _poll_paste() -> void:
	if _waiting_paste == "":
		return
	if bool(Net._js("!!(window.gitStory && window.gitStory.open)")):
		return
	var what := _waiting_paste
	_waiting_paste = ""
	var got = Net._js("(window.gitStory && window.gitStory.result) || ''")
	_use_paste(what, str(got) if got != null else "")


func _use_paste(what: String, got: String) -> void:
	Net.error = ""
	match what:
		"code":
			_typed = Net.clean_number(got)
			_build()
			if _typed.length() == 5:
				_join()
		"invite":
			if got.strip_edges() == "":
				return
			var ok := Net.accept_invite(Net.clean_code(got), func(c: String):
				_rtc_code = c
				_copy_rtc())
			if ok:
				_rtc_wait = 0.0
				_go("join_answer")
			else:
				Net.error = "That doesn't look like an invite. Ask the host to copy it again."
				queue_redraw()
		"answer":
			if got.strip_edges() == "":
				return
			if Net.accept_answer(Net.clean_code(got)):
				_flash("CONNECTING YOUR FRIEND...")
			else:
				Net.error = "That answer doesn't match an invite. Make a new invite for that friend."
			queue_redraw()


func _join() -> void:
	match _resolve_kind():
		"room":
			if _typed.length() != 5:
				Net.error = "Party codes have 5 numbers."
				queue_redraw()
				return
			Net.join_room(_typed)
			_go("join_connecting")
		"lan":
			if Net.join_lan(_typed if _typed != "" else "127.0.0.1"):
				_go("join_connecting")


# --- Drawing ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_probe_t += delta
	_note_t = maxf(0.0, _note_t - delta)
	if _kind == "" and _resolve_kind() != "" and _step == "join_code":
		_build()
	if OS.has_feature("web"):
		_poll_paste()
	if _step == "join_answer":
		_rtc_wait += delta
		if Net.online():
			_go("join_lobby")
		elif _rtc_wait > 60.0:
			Net.leave()
			Net.error = "Couldn't reach the host. Some phone networks and browsers (Safari) block direct links. Try both on the same Wi-Fi, in Chrome."
			_go("join_code")
	queue_redraw()


func _step_no() -> int:
	match _step:
		"choose":
			return 1
		"host_setup", "join_code", "join_connecting", "join_answer":
			return 2
	return 3


func _draw() -> void:
	var pr := _panel()
	var cx := pr.position.x + pr.size.x * 0.5
	_frame(pr)
	var t := pr.position.y + 6
	PixelFont.draw_title(self, cx, t, "PLAY TOGETHER", Pal.WHITE, Pal.GOLD, 2)
	t += 20
	# Step pips.
	var sn := _step_no()
	for i in 3:
		var px := cx - 16 + i * 12
		draw_rect(Rect2(px - 1, t - 1, 6, 6), Pal.INK)
		draw_rect(Rect2(px, t, 4, 4), Pal.GOLD if i < sn else Pal.STONE)
	# Gold rules either side of the pips.
	for side in [-1, 1]:
		var x0: float = cx + side * 24.0
		var len := minf(70.0, pr.size.x * 0.5 - 40.0)
		draw_rect(Rect2(x0 if side > 0 else x0 - len, t + 1, len, 1), Color(Pal.GOLD, 0.35))
	t += 8
	PixelFont.draw_centered(self, cx, t, "STEP %d OF 3" % sn, Pal.PAPER_SHADE, 1, Pal.INK)
	t += 14
	var wrap := int((pr.size.x - 16) / 6)
	var head := ""
	var body: Array = []
	match _step:
		"choose":
			head = "HOW DO YOU WANT TO PLAY?"
			_label_under(0, "YOU PICK THE CHAPTER. FRIENDS JOIN YOU.")
			_label_under(1, "A FRIEND GAVE YOU A PARTY CODE.")
		"host_setup":
			head = "PICK THE GAME"
			var r0 := _buttons[0].get_rect()
			var desc := "RACE: SAME CHAPTER, EVERYONE IN THEIR OWN WORLD. RIVALS RUN AS COLOURED SHADOWS." if Net.party_mode == "race" else "QUEST TOGETHER: ONE SHARED WORLD. ANY WIZARD'S SPELL BUILDS FOR THE WHOLE PARTY."
			var dy := r0.end.y + 6
			for line in _wrap(desc, wrap):
				PixelFont.draw_centered(self, cx, dy, line, Pal.ORANGE if Net.party_mode == "race" else Pal.TEAL, 1, Pal.INK)
				dy += 9
			dy += 8
			for line in _wrap("NEXT YOU GET A 5-NUMBER CODE FOR YOUR FRIENDS. ONCE YOU START, THE DOOR CLOSES AND EVERYONE FOLLOWS YOU TO THE MAP, WHERE YOU PICK THE CHAPTERS.", wrap):
				PixelFont.draw_centered(self, cx, dy, line, Pal.PAPER_SHADE, 1, Pal.INK)
				dy += 9
		"host_lobby":
			if _kind == "room":
				head = "YOUR PARTY CODE"
				var code := Net.code if Net.code != "" else "....."
				PixelFont.draw_title(self, cx, t + 10, code, Pal.WHITE, Pal.GOLD, 4 if Layout.portrait else 3)
				body = ["FRIENDS TAP PLAY TOGETHER, JOIN A PARTY, AND TYPE THESE 5 NUMBERS."]
				if not Net.online():
					body.append("OPENING YOUR PARTY...")
			elif _kind == "rtc":
				head = "INVITE YOUR FRIENDS"
				body = ["THE PARTY RELAY CAN'T BE REACHED, SO THIS FALLS BACK TO DIRECT INVITES. ONE INVITE PER FRIEND."]
			else:
				head = "PARTY OPEN ON YOUR NETWORK"
				body = [Net.status.to_upper()]
			body.append("MODE: " + ("QUEST TOGETHER" if Net.party_mode == "coop" else "RACE") + "  -  " + _here_line())
			body.append("THE PARTY HAS STARTED: THE DOOR IS CLOSED." if Net.locked else "PRESS START WHEN EVERYONE IS HERE. NOBODY CAN JOIN AFTER THAT.")
		"join_code":
			head = "ENTER THE PARTY CODE" if _kind != "rtc" else "PASTE THE HOST'S INVITE"
			if _kind == "":
				body = ["ONE MOMENT..."]
			elif _kind == "lan":
				body = ["TYPE THE HOST'S IP ADDRESS (SAME NETWORK)."]
			elif _kind == "rtc":
				body = ["SHORT CODES NEED THE PARTY RELAY, AND IT CAN'T BE REACHED RIGHT NOW. CHECK YOUR CONNECTION AND TRY AGAIN, OR USE A DIRECT INVITE."]
		"join_connecting":
			head = "CONNECTING..."
			body = [Net.status.to_upper(), "", "THIS TAKES A FEW SECONDS."]
		"join_answer":
			head = "SEND YOUR ANSWER BACK"
			body = ["YOUR ANSWER CODE IS COPIED. SEND IT TO THE HOST, WHO PASTES IT IN.", "", "WAITING FOR THE HOST... %d" % int(_rtc_wait)]
		"join_lobby":
			head = "YOU'RE IN THE PARTY"
			body = [Net.status.to_upper(), "MODE: " + ("QUEST TOGETHER" if Net.party_mode == "coop" else "RACE"), _here_line(), "", "WAITING FOR THE HOST TO START" + ".".repeat(int(_time * 2.0) % 4), "THEN YOU FOLLOW THE HOST TO THE MAP."]
	for line in _wrap(head, wrap):
		PixelFont.draw_centered(self, cx, t, line, Pal.YELLOW, 1, Pal.INK)
		t += 10
	if _step == "host_lobby" and _kind == "room":
		t += 34 if Layout.portrait else 26
		if not _buttons.is_empty():
			t = _buttons[0].get_rect().end.y + 8
	elif _step == "host_lobby" and _kind == "rtc" and _buttons.size() > 1:
		t = _buttons[1].get_rect().end.y + 6
	elif _step in ["join_answer"] and not _buttons.is_empty():
		t = _buttons[0].get_rect().end.y + 6
	elif _step == "join_code" and not _buttons.is_empty() and _kind != "rtc":
		t = _buttons[0].get_rect().end.y + (36 if OS.has_feature("web") else 6)
	elif _step == "join_code" and _kind == "rtc":
		t += 2
		for b in body:
			for line in _wrap(str(b), wrap):
				PixelFont.draw_centered(self, cx, t, line, Pal.PAPER, 1, Pal.INK)
				t += 9
		body = []
		t = _buttons[0].get_rect().end.y + 6
	t += 2
	for b in body:
		for line in _wrap(str(b), wrap):
			PixelFont.draw_centered(self, cx, t, line, Pal.PAPER, 1, Pal.INK)
			t += 9
		t += 3   # a little air between sentences
	# What went wrong, in plain words, in red.
	if Net.error != "":
		t += 4
		# Light text on a dark plate: red on purple couldn't be read.
		var rows := _wrap(Net.error.to_upper(), wrap)
		var plate := Rect2(cx - wrap * 3.0 - 6.0, t - 3, wrap * 6.0 + 12.0, rows.size() * 9 + 5)
		draw_rect(plate.grow(1), Pal.INK)
		draw_rect(plate, Color("2a1018"))
		for line in rows:
			PixelFont.draw_centered(self, cx, t, line, Color("ffb0a0"), 1, Pal.INK)
			t += 9
	# Which way this page links up, and why (helps when parties don't connect).
	if _step in ["choose", "host_setup", "join_code", "host_lobby", "join_connecting"] and OS.has_feature("web"):
		var why := "CONNECTION: " + Net.room_why().to_upper()
		var wy := pr.end.y - 6.0 - _wrap(why, wrap).size() * 8
		for line in _wrap(why, wrap):
			PixelFont.draw_centered(self, cx, wy, line, Color(Pal.PAPER_SHADE, 0.75), 1, Pal.INK)
			wy += 8
	if _note_t > 0.0:
		var ny := get_viewport_rect().size.y - (26.0 if Layout.portrait else 22.0) - (26.0 if Layout.portrait else 18.0)
		PixelFont.draw_centered(self, cx if Layout.portrait else pr.position.x + 110, ny, _note, Color(Pal.GREEN, minf(1.0, _note_t)), 1, Pal.INK)


## A leather-bound grimoire page over the campfire: dark plum leather border, a deep
## night-blue page that fades downward, gold corner guards and a faint inner rule.
func _frame(pr: Rect2) -> void:
	draw_rect(Rect2(pr.position + Vector2(2, 4), pr.size), Color(Pal.INK, 0.55))
	draw_rect(pr.grow(3), Pal.INK)
	draw_rect(pr.grow(2), Color("3a1a2e"))
	draw_rect(Rect2(pr.position - Vector2(2, 2), Vector2(pr.size.x + 4, 1)), Color("6a3458"))
	draw_rect(pr.grow(0), Pal.INK)
	var bands := 6
	for i in bands:
		var y0: float = pr.position.y + 1 + floor((pr.size.y - 2) * i / bands)
		var y1: float = pr.position.y + 1 + floor((pr.size.y - 2) * (i + 1) / bands)
		draw_rect(Rect2(pr.position.x + 1, y0, pr.size.x - 2, y1 - y0), Color(Color("262040").lerp(Color("15121f"), float(i) / (bands - 1)), 0.94))
	draw_rect(Rect2(pr.position.x + 1, pr.position.y + 1, pr.size.x - 2, 1), Color(Pal.GOLD, 0.25))
	# Inner rule.
	var ir := pr.grow(-4)
	for e in [Rect2(ir.position, Vector2(ir.size.x, 1)), Rect2(ir.position.x, ir.end.y - 1, ir.size.x, 1), Rect2(ir.position, Vector2(1, ir.size.y)), Rect2(ir.end.x - 1, ir.position.y, 1, ir.size.y)]:
		draw_rect(e, Color(Pal.GOLD, 0.12))
	# Gold corner guards.
	for k in 4:
		var cx: float = pr.position.x - 3 if k % 2 == 0 else pr.end.x - 6
		var cy: float = pr.position.y - 3 if k < 2 else pr.end.y - 6
		draw_rect(Rect2(cx - 1, cy - 1, 11, 11), Pal.INK)
		draw_rect(Rect2(cx, cy, 9, 9), Pal.shade(Pal.GOLD, 0.2))
		draw_rect(Rect2(cx, cy, 9, 1), Pal.light(Pal.GOLD, 0.3))
		draw_rect(Rect2(cx + 3, cy + 3, 3, 3), Color("2a1a10"))
		draw_rect(Rect2(cx + 4, cy + 4, 1, 1), Pal.light(Pal.GOLD, 0.5))


func _here_line() -> String:
	var n := Net.count()
	return "%d WIZARD%s AT THE FIRE" % [n, "" if n == 1 else "S"] + ("" if n > 1 else ": WAITING FOR FRIENDS")


func _label_under(i: int, text: String) -> void:
	if i >= _buttons.size():
		return
	var r := _buttons[i].get_rect()
	for j in _wrap(text, int((_panel().size.x - 16) / 6)).size():
		PixelFont.draw_centered(self, r.position.x + r.size.x * 0.5, r.end.y + 5 + j * 9, _wrap(text, int((_panel().size.x - 16) / 6))[j], Pal.PAPER_SHADE, 1, Pal.INK)


func _draw_code_box(btn: PixelButton) -> void:
	var n := 15 if _kind == "lan" else 5
	if _kind == "lan":
		var s := _typed if _typed != "" else "127.0.0.1"
		PixelFont.draw_centered(btn, btn.size.x * 0.5, btn.size.y * 0.5 - 6, s, Pal.WHITE if _typed != "" else Pal.STONE_LIGHT, 2, Pal.INK)
		return
	var sc := 2
	var cw := 22.0 if Layout.portrait else 18.0
	var x0 := btn.size.x * 0.5 - cw * n * 0.5
	for i in n:
		var r := Rect2(x0 + i * cw + 2, 5, cw - 4, btn.size.y - 12)
		btn.draw_rect(r, Pal.INK)
		if i < _typed.length():
			PixelFont.draw_centered(btn, r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5 - 6, _typed[i], Pal.WHITE, sc, Pal.INK)
		elif i == _typed.length() and int(_time * 2.0) % 2 == 0:
			btn.draw_rect(Rect2(r.position.x + 3, r.end.y - 4, r.size.x - 6, 2), Pal.GOLD)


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

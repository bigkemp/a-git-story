extends Node

## Sets up input, decides whether to show touch controls, and swaps between the title, the level
## and the results.

var touch_mode := false
var _screen: Node
var _results_layer: CanvasLayer


func _ready() -> void:
	_setup_input()
	touch_mode = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	var args := OS.get_cmdline_user_args()
	if "--touch" in args:
		touch_mode = true
	if "--desktop" in args:
		touch_mode = false
	if OS.has_feature("web") or OS.has_feature("mobile"):
		# Fill phone and browser screens edge to edge; integer steps leave wide black bars there.
		get_tree().root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	_portrait_forced = "--portrait" in args
	# The host started the party: the host goes to the map; friends follow the host's menu.
	Net.party_started.connect(func():
		show_title()
		if Net.mode == "host":
			(_screen as TitleScreen)._show_levels())
	# Friends in a chapter go back to the menu with the host.
	Net.host_ui_changed.connect(func():
		if Net.follower() and Net.started() and str(Net.host_ui.get("s", "")) in ["title", "map"] and not (_screen is TitleScreen):
			show_title())
	# In a party, the host's choice of chapter takes everyone along.
	Net.summoned.connect(func(id: int):
		if not (_screen is Level and current_level == id):
			start_level(id))
	_apply_orientation()
	get_tree().root.size_changed.connect(_apply_orientation)
	show_title()
	if OS.has_feature("web"):
		# Tells the page's loader that the game is up and drawing, so it can hide its status box.
		JavaScriptBridge.eval("window.gitStoryReady && window.gitStoryReady()", true)
	if "--clicktest" in args:
		var ct: Node = load("res://tools/clicktest.gd").new()
		ct.set("main", self)
		add_child(ct)
	for a in args:
		if a.begins_with("--party-sim="):
			Net.start_sim(int(a.get_slice("=", 1)))
		if a == "--coop":
			Net.party_mode = "coop"
		if a.begins_with("--nettest="):
			var nt: Node = load("res://tools/nettest.gd").new()
			nt.set("main", self)
			add_child(nt)
	if "--capture" in args:
		var cap: Node = load("res://tools/capture.gd").new()
		cap.set("main", self)
		add_child(cap)


var _portrait_forced := false
var capturing := "--capture" in OS.get_cmdline_user_args()


## Phones held upright get the portrait layout; everything else stays landscape.
func _apply_orientation() -> void:
	var win := DisplayServer.window_get_size()
	var p := _portrait_forced or (touch_mode and win.y > win.x)
	if p == Layout.portrait and get_tree().root.content_scale_size != Vector2i.ZERO:
		var want: Vector2i = Vector2i(Layout.PORTRAIT_W, Layout.PORTRAIT_W) if p else Layout.LANDSCAPE
		if get_tree().root.content_scale_size == want:
			return
	Layout.portrait = p
	# Upright phones zoom the level by 1.7, which a 240-pixel-wide picture can't show evenly: letters
	# and faces came out lumpy. Drawing at the screen's own resolution keeps every art pixel square.
	_apply_sharpness()
	get_tree().root.content_scale_size = Vector2i(Layout.PORTRAIT_W, Layout.PORTRAIT_W) if p else Layout.LANDSCAPE


func _apply_sharpness() -> void:
	var sharp := Layout.portrait and not _slow
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if sharp else Window.CONTENT_SCALE_MODE_VIEWPORT


## A phone that can't keep up at full resolution drops to the small picture for this session: three
## seconds in a row under 40 frames a second. If that doesn't make it faster, the frame rate was capped
## by something else (iPhones hold 30 in Low Power Mode), so the sharp picture comes back for good.
var _slow := false
var _slow_t := 0.0
var _slow_from := 0.0
var _speed_known := false


func _process(delta: float) -> void:
	if _speed_known or not Layout.portrait or _screen == null or capturing:
		return
	var fps := Engine.get_frames_per_second()
	# Long frames are loading, not drawing: count at most a fifth of a second for each.
	var step := minf(delta, 0.2)
	if _slow:
		_slow_t += step
		if _slow_t > 3.0:
			_speed_known = true
			if fps < _slow_from * 1.2:
				_slow = false
				_apply_sharpness()
		return
	_slow_t = _slow_t + step if fps < 40.0 else 0.0
	if _slow_t > 3.0:
		_slow = true
		_slow_t = 0.0
		_slow_from = fps
		_apply_sharpness()


func _input(event: InputEvent) -> void:
	# A real touch switches a desktop session (say a touch laptop) over to touch controls.
	if event is InputEventScreenTouch and not touch_mode:
		touch_mode = true
		_apply_orientation()
		if _screen is Level:
			start_level(current_level)


func _swap(node: Node) -> void:
	if _results_layer:
		_results_layer.queue_free()
		_results_layer = null
	if _screen:
		_screen.queue_free()
	_screen = node
	add_child(node)
	if _wipe_layer == null:
		_wipe_layer = CanvasLayer.new()
		_wipe_layer.layer = 60
		add_child(_wipe_layer)
	for w in _wipe_layer.get_children():
		w.queue_free()
	_wipe_layer.add_child(Wipe.new())


var _wipe_layer: CanvasLayer


func show_title() -> void:
	var t := TitleScreen.new()
	t.play_level.connect(play_story)
	t.play_together.connect(show_party)
	t.open_spellbook.connect(show_spellbook)
	_swap(t)


func show_spellbook() -> void:
	var b := Spellbook.new()
	b.back.connect(show_title)
	_swap(b)


## After the last lesson: everything you learned rolls by.
func show_credits() -> void:
	var c := Credits.new()
	c.done.connect(func():
		show_title()
		(_screen as TitleScreen)._show_levels())
	_swap(c)


func show_party() -> void:
	var p := PartyScreen.new()
	p.back.connect(func():
		show_title()
		if Net.online():
			(_screen as TitleScreen)._show_levels())
	_swap(p)


var current_level := 1


## A chapter's storybook page first, then the level. 0 is the epilogue, then the level list.
const SHOW_CUTSCENES := false


func play_story(id: int) -> void:
	# No story scenes between chapters (P, 2026-12-07): straight into the level; after the last
	# chapter, back to the map. The short page blurbs on the map explain each part instead.
	if id == 0:
		show_title()
		(_screen as TitleScreen)._show_levels()
		return
	if not SHOW_CUTSCENES:
		start_level(id)
		return
	var c := Cutscene.new()
	c.chapter = id
	if id == 0:
		c.done.connect(func():
			show_title()
			(_screen as TitleScreen)._show_levels())
	else:
		c.done.connect(start_level.bind(id))
	_swap(c)


func start_level(id: int) -> void:
	current_level = id
	# Web: start fetching this chapter's narrator clips (then the next one's) right away.
	var sid := int(Levels.get_level(id).get("base_id", id))
	Sfx.prefetch(Story.spoken(sid), true)
	Sfx.prefetch(Story.spoken(sid + 1))
	Net.summon(id)
	Net.set_ui("level", 0, id)
	var level := Level.new()
	level.def = Levels.get_level(id)
	level.touch_mode = touch_mode
	level.finished.connect(_on_finished)
	level.request_menu.connect(show_title)
	level.request_restart.connect(start_level.bind(id))
	_swap(level)


func _on_finished(result: Dictionary) -> void:
	_results_layer = CanvasLayer.new()
	_results_layer.layer = 30
	add_child(_results_layer)
	var r := ResultsScreen.new()
	r.result = result
	r.replay.connect(func():
		# In someone else's party the host picks what comes next.
		if not Net.follower():
			start_level(current_level))
	r.next.connect(func():
		if Net.follower():
			show_title()
			return
		if current_level >= Levels.TRIALS_FROM:
			if current_level >= Levels.COUNT:
				show_credits()
				return
			# The next one may still be locked (the academy waits for chapter 20): then the map.
			var nxt := current_level + 1
			if TitleScreen.is_unlocked(nxt):
				play_story(nxt)
			else:
				show_title()
				(_screen as TitleScreen)._show_levels()
		elif current_level < Levels.STORY:
			play_story(current_level + 1)
		else:
			play_story(0))
	r.menu.connect(func():
		show_title()
		(_screen as TitleScreen)._show_levels())
	_results_layer.add_child(r)


func _setup_input() -> void:
	var map := {
		"move_left": [KEY_LEFT, KEY_A],
		"move_right": [KEY_RIGHT, KEY_D],
		"jump": [KEY_SPACE, KEY_UP, KEY_W, KEY_Z],
		"terminal": [KEY_ENTER, KEY_KP_ENTER, KEY_T, KEY_QUOTELEFT],
		"pause": [KEY_ESCAPE, KEY_P],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in map[action]:
			var e := InputEventKey.new()
			e.physical_keycode = key
			InputMap.action_add_event(action, e)
	var pads := {"move_left": JOY_BUTTON_DPAD_LEFT, "move_right": JOY_BUTTON_DPAD_RIGHT, "jump": JOY_BUTTON_A, "terminal": JOY_BUTTON_Y, "pause": JOY_BUTTON_START}
	for action in pads:
		var j := InputEventJoypadButton.new()
		j.button_index = pads[action]
		InputMap.action_add_event(action, j)

extends Node

## Plays level 1 by itself and saves screenshots to user://shots (or --shots=<dir>).
## Run: godot --path . -- --capture [--touch] [--clone]

var main: Node
var out_dir := "user://shots"
var clone := false
var touch := false
var _frame := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	clone = "--clone" in OS.get_cmdline_user_args()
	touch = "--touch" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var prefix := ("touch_" if touch else "") + ("clone_" if clone else "")
	img.save_png(out_dir.path_join(prefix + name + ".png"))
	print("shot ", prefix + name)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func type_command(level: Level, line: String) -> void:
	level.terminal.open()
	for i in line.length():
		level.terminal._line.text = line.substr(0, i + 1)
		level.terminal._line.caret_column = i + 1
		await get_tree().process_frame
	level.terminal._on_submit(line)
	await wait(0.25)


func type_keys(level: Level, line: String) -> void:
	level.terminal.open()
	await get_tree().process_frame
	for ch in line:
		var e := InputEventKey.new()
		e.pressed = true
		e.unicode = ch.unicode_at(0)
		e.keycode = KEY_SPACE if ch == " " else OS.find_keycode_from_string(ch.to_upper())
		Input.parse_input_event(e)
		var up := e.duplicate()
		up.pressed = false
		Input.parse_input_event(up)
		await get_tree().process_frame
	for pressed in [true, false]:
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.physical_keycode = KEY_ENTER
		enter.pressed = pressed
		Input.parse_input_event(enter)
		await get_tree().process_frame
	await wait(0.2)


func _run() -> void:
	await wait(1.2)
	if not touch and not clone:
		await shot("01_title")
		var title: TitleScreen = main._screen
		title._show_levels()
		await wait(0.4)
		await shot("02_levels")
	main.start_level(1)
	await wait(1.0)
	var level: Level = main._screen
	if not touch and not clone:
		await shot("03_level_intro")
	await wait(2.2)
	await shot("04_level_start")
	# A couple of honest mistakes first, so the shot shows git's errors.
	await type_command(level, "git add .")
	if clone:
		await type_command(level, "git clone https://github.com/you/hello-world.git")
	else:
		await type_command(level, "git init")
		# Too early: the remote has to be added from the end of the first bridge.
		await type_command(level, "git remote add origin https://github.com/you/hello-world.git")
		level.terminal.close()
		await wait(0.8)
		await _walk_to(level, 300.0)
		await type_command(level, "git remote add origin https://github.com/you/hello-world.git")
	await wait(0.6)
	await shot("05_terminal")
	level.terminal.close()
	await wait(0.8)
	await _walk_to(level, 300.0)
	await shot("06_bridges")
	await _walk_to(level, 470.0)
	await type_command(level, "git add README.md")
	# Real key presses, twice in a row: the second must still reach the terminal.
	await type_keys(level, "git log")
	await type_keys(level, "git status")
	var got := level.terminal.lines.filter(func(l): return l[1] == "cmd").map(func(l): return l[0])
	print("typed by keys: log=", got.any(func(t): return t.ends_with("git log")), " status=", got.any(func(t): return t.ends_with("git status")))
	await wait(1.0)
	await shot("07_staged_one")
	await type_command(level, "git add app.js")
	level.terminal.close()
	await wait(1.4)
	await _walk_to(level, 640.0)
	await type_command(level, "git commit")
	await type_command(level, "git commit -m \"first commit\"")
	level.terminal.close()
	await wait(1.2)
	await shot("08_commit_raft")
	# Ride the raft: wait for it to come close, step on, ride, step off.
	await _ride_raft(level)
	await type_command(level, "git push")
	if not clone:
		await type_command(level, "git push -u origin main")
	level.terminal.close()
	await wait(1.2)
	await shot("09_push_lift")
	await _ride_lift(level)
	await _walk_to(level, 1070.0)
	await wait(0.4)
	await shot("10_goal")
	await wait(2.5)
	await shot("11_results")
	get_tree().quit()


func _press(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


## Walks right (jumping up steps and small rises) until x is reached.
func _walk_to(level: Level, x: float) -> void:
	var p := level.player
	var stuck := 0.0
	var last_x := p.position.x
	var t := 0.0
	while p.position.x < x and t < 12.0:
		_press("move_right", true)
		var dt := get_physics_process_delta_time()
		if p.is_on_wall() or (p.is_on_floor() and absf(p.position.x - last_x) < 0.2):
			stuck += dt
		else:
			stuck = 0.0
		if stuck > 0.05 and p.is_on_floor():
			_press("jump", true)
			await get_tree().physics_frame
			await get_tree().physics_frame
			_press("jump", false)
			stuck = 0.0
		last_x = p.position.x
		await get_tree().physics_frame
		t += dt
	_press("move_right", false)
	_press("jump", false)
	await wait(0.2)


func _ride_raft(level: Level) -> void:
	var p := level.player
	var raft := level.raft
	while raft.position.x > 660.0:
		await get_tree().physics_frame
	await _walk_to(level, 668.0)
	# Stay on while it crosses.
	while raft.position.x < 776.0:
		await get_tree().physics_frame
	await _walk_to(level, 845.0)
	print("after raft: ", p.position)


func _ride_lift(level: Level) -> void:
	var lift := level.lift
	while lift.position.y < 143.0:
		await get_tree().physics_frame
	await _walk_to(level, 915.0)
	while lift.position.y > 65.0:
		await get_tree().physics_frame
	await wait(0.1)
	await _walk_to(level, 960.0)
	print("after lift: ", level.player.position)

class_name Level
extends Node2D

## Level 1, "First Push". The player's folder ~/hello-world sits on the left; their empty GitHub
## repository floats on a cloud on the right. Between them are gaps that only the right git
## commands bridge:
##   git init          -> bridge over the first gap
##   git remote add    -> cable bridge over the second
##   git clone         -> builds both at once (the shortcut)
##   git add <file>    -> one pair of steps per file
##   git commit -m ... -> a raft that ferries you over the pit
##   git push          -> the lift up to the cloud

signal finished(result: Dictionary)
signal request_menu
signal request_restart

const LEVEL_ID := 1
const WORLD_W := 1136.0
const WORLD_BOTTOM := 272.0
const FALL_Y := 340.0
const ISLAND_BOTTOM := 460.0

const ISLANDS := [
	Rect2(0, 224, 176, ISLAND_BOTTOM - 224),
	Rect2(272, 208, 48, ISLAND_BOTTOM - 208),
	Rect2(432, 208, 64, ISLAND_BOTTOM - 208),
	Rect2(592, 144, 64, ISLAND_BOTTOM - 144),
	Rect2(832, 144, 64, ISLAND_BOTTOM - 144),
]
const CLOUD := Rect2(944, 64, 192, 12)
## Where each path-building command has to be typed: the index of the island at the edge of the
## gap it bridges. The path can't be built from afar, so no step can be skipped.
const STATIONS := {"init": 0, "clone": 0, "remote": 1, "add": 2, "commit": 3, "push": 4}
const STATION_NAMES := ["your folder", "the first bridge's end", "the second bridge's end", "the top of the steps", "the local repo pillar"]
const GOAL_X := 1060.0
const START := Vector2(60, 224)
const DOC_SPOTS := {"README.md": Vector2(92, 224), "app.js": Vector2(148, 224)}

var touch_mode := false
var repo := GitRepo.new()
var player: Player
var camera: Camera2D
var terminal: Terminal
var hud: Hud
var touch: TouchControls
var fx: Fx
var pieces := {}
var raft: Mover
var lift: Mover
var _checkpoint := START
var _focus := Vector2.ZERO
var _focus_t := 0.0
var _shake := 0.0
var _done := false
var _commands := 0
var _time := 0.0
var _terminal_seen := false
var _pause_layer: CanvasLayer
var _decor: Node2D


func _ready() -> void:
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	var backdrop := Backdrop.new()
	bg_layer.add_child(backdrop)

	_decor = Decor.new()
	_decor.level = self
	add_child(_decor)

	var terrain := Terrain.new()
	add_child(terrain)
	var islands: Array[Rect2] = []
	for r in ISLANDS:
		islands.append(r)
	terrain.setup(islands)

	var cloud_body := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var cr := RectangleShape2D.new()
	cr.size = CLOUD.size
	cs.shape = cr
	cs.position = CLOUD.get_center()
	cloud_body.add_child(cs)
	add_child(cloud_body)

	_make_piece("init", [Rect2(176, 224, 96, 8)], Pal.GREEN, "bridge")
	_make_piece("remote", [Rect2(320, 208, 112, 8)], Pal.SKY_BLUE, "cable")
	_make_piece("README.md", [Rect2(496, 192, 24, 8), Rect2(520, 176, 24, 8)], Pal.YELLOW, "steps")
	_make_piece("app.js", [Rect2(544, 160, 24, 8), Rect2(568, 144, 24, 8)], Pal.YELLOW, "steps")

	raft = Mover.new()
	raft.setup(Vector2(656, 144), Vector2(776, 144), Vector2(56, 12), Pal.ORANGE, "raft")
	raft.speed = 46.0
	add_child(raft)
	lift = Mover.new()
	lift.setup(Vector2(896, 144), Vector2(896, 64), Vector2(48, 8), Pal.PURPLE, "lift")
	lift.speed = 34.0
	lift.wait = 1.0
	add_child(lift)
	for m in [raft, lift]:
		m.block_placed.connect(func(at): fx.burst(at, m.color, 14))

	player = Player.new()
	player.position = START
	add_child(player)
	player.landed.connect(_on_landed)

	fx = Fx.new()
	add_child(fx)

	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_right = int(WORLD_W)
	camera.limit_top = -120
	camera.limit_bottom = int(WORLD_BOTTOM)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	camera.position = player.position
	add_child(camera)
	camera.make_current()
	backdrop.camera = camera

	var ui := CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	hud = Hud.new()
	hud.repo = repo
	hud.touch_mode = touch_mode
	ui.add_child(hud)

	if touch_mode:
		var touch_layer := CanvasLayer.new()
		touch_layer.layer = 6
		add_child(touch_layer)
		touch = TouchControls.new()
		touch_layer.add_child(touch)

	var term_layer := CanvasLayer.new()
	term_layer.layer = 8
	add_child(term_layer)
	terminal = Terminal.new()
	terminal.touch_mode = touch_mode
	term_layer.add_child(terminal)
	terminal.submitted.connect(_on_command)
	terminal.opened.connect(_on_terminal_opened)
	terminal.closed.connect(_on_terminal_closed)
	_welcome.call_deferred()


func _make_piece(id: String, rects: Array, color: Color, style: String) -> void:
	var p := CodePiece.new()
	var typed: Array[Rect2] = []
	for r in rects:
		typed.append(r)
	p.setup(typed, color, style)
	p.block_placed.connect(func(at): fx.burst(at, p.color, 6))
	add_child(p)
	pieces[id] = p


func _welcome() -> void:
	terminal.print_line("A GIT STORY  -  Level 1: First Push", "title")
	terminal.print_line("")
	terminal.print_line("Your project ~/hello-world has two files: README.md and app.js.")
	terminal.print_line("You made an empty repository on GitHub. Its address is:")
	terminal.print_line("    " + GitRepo.REMOTE_URL, "ok")
	terminal.print_line("Goal: push your files to GitHub. Stand by the >_ post at the edge")
	terminal.print_line("of each gap: the right command there builds the next piece.")
	terminal.print_line("Type help for commands, hint if stuck.", "hint")


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event.is_action_pressed("terminal") and not terminal.is_open:
		terminal.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and not terminal.is_open:
		_toggle_pause()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and event.pressed and touch_mode and hud.pause_rect.has_point(event.position):
		_toggle_pause()


func _physics_process(delta: float) -> void:
	_time += delta
	if not _done:
		hud.elapsed += delta
	player.controls_enabled = not terminal.is_open and not _done
	# Camera: follow the player, or glance at whatever a command just built.
	var target := player.position + Vector2(0, -24)
	if _focus_t > 0.0:
		_focus_t -= delta
		target = target.lerp(_focus, 0.7)
	camera.position = target
	var panel := float(terminal.panel_height()) if terminal.is_open else 0.0
	camera.offset.y = move_toward(camera.offset.y, panel * 0.5, delta * 400.0)
	camera.limit_bottom = int(WORLD_BOTTOM + camera.offset.y)
	if _shake > 0.0:
		_shake -= delta
		camera.offset.x = randf_range(-2.0, 2.0) * (_shake / 0.3)
	else:
		camera.offset.x = 0.0
	if player.position.y > FALL_Y:
		_respawn()
	if not _done and repo.is_pushed() and player.is_on_floor() and player.position.x > GOAL_X - 30 and player.position.y <= CLOUD.position.y + 1:
		_win()


func _on_landed() -> void:
	# Checkpoint on solid stone only (not rafts or lifts).
	for r in ISLANDS:
		if absf(player.position.y - r.position.y) < 2.0 and player.position.x > r.position.x and player.position.x < r.end.x:
			_checkpoint = Vector2(clampf(player.position.x, r.position.x + 8, r.end.x - 8), r.position.y)


func _respawn() -> void:
	Sfx.play("fall")
	player.position = _checkpoint
	player.stop()
	hud.toast("HEAD RESET", Pal.YELLOW, 1.2)
	fx.burst(_checkpoint + Vector2(0, -8), Pal.YELLOW, 10)


func _on_terminal_opened() -> void:
	_terminal_seen = true
	if touch:
		touch.set_moving_visible(false)


func _on_terminal_closed() -> void:
	if touch:
		touch.set_moving_visible(true)


func _on_command(line: String) -> void:
	if line.is_empty():
		return
	_commands += 1
	var need := _station_for(line)
	var here := _station_here()
	# Only stop a command that would really build something: one git would reject anyway still
	# gets git's own error, which is the lesson.
	if need > here and not repo.copy().run(line).builds.is_empty():
		terminal.print_line("hint: you're too far from where that piece goes.", "hint")
		terminal.print_line("hint: walk to the >_ post at the edge of the next gap, then try again.", "hint")
		terminal.print_line(repo.hint(), "hint")
		Sfx.play("error")
		_shake = 0.15
		return
	var result := repo.run(line)
	if result.clear:
		terminal.clear()
	for l in result.lines:
		terminal.print_line(l[0], l[1])
	if not result.ok:
		hud.errors += 1
		Sfx.play("error")
		_shake = 0.3
		if hud.errors == 3 or hud.errors == 6:
			terminal.print_line(repo.hint(), "hint")
	for b in result.builds:
		_apply_build(b)


func _apply_build(b: Dictionary) -> void:
	match b.kind:
		"init":
			pieces["init"].build("git init")
			_step("init", pieces["init"], "REPO CREATED!", Pal.GREEN)
		"clone":
			pieces["init"].build("git clone", Pal.ICE)
			pieces["remote"].build("", Pal.ICE)
			_step("clone", pieces["init"], "CLONED!", Pal.ICE)
			_focus = Vector2(300, 200)
		"remote":
			if not pieces["remote"].built:
				pieces["remote"].build("git remote add")
				_step("remote", pieces["remote"], "REMOTE LINKED!", Pal.SKY_BLUE)
		"remote_bad":
			pieces["remote"].glitch()
			_shake = 0.2
			Sfx.play("error")
		"add":
			for f in b.files:
				pieces[f].build(f)
				_fly_doc(f)
			_step("add", pieces[b.files[0]], "STAGED!", Pal.YELLOW)
		"commit":
			var hash := GitRepo.short_hash(b.count)
			raft.build("git commit", hash)
			_step("commit", raft, "COMMITTED!", Pal.ORANGE)
		"push":
			lift.build("git push")
			_step("push", lift, "PUSHED!", Pal.PURPLE)
			Sfx.play("push")


func _step(tag: String, node: Node2D, toast: String, color: Color) -> void:
	if not tag in hud.steps_done:
		hud.steps_done.append(tag)
	hud.toast(toast, color)
	Sfx.play("ok")
	var at: Vector2
	if node is CodePiece:
		var rs: Array[Rect2] = node.rects
		at = (rs[0].position + rs[rs.size() - 1].end) * 0.5
	else:
		at = node.position + Vector2(24, 0)
	_focus = at
	_focus_t = 1.4


func _fly_doc(file: String) -> void:
	var piece: CodePiece = pieces[file]
	var from: Vector2 = DOC_SPOTS[file] + Vector2(0, -10)
	var to: Vector2 = piece.rects[0].get_center()
	var s := Sprite2D.new()
	s.texture = Sprites.doc()
	s.position = from
	s.z_index = 5
	add_child(s)
	var tw := create_tween()
	var mid := (from + to) * 0.5 + Vector2(0, -60)
	tw.tween_method(func(t: float):
		s.position = from.lerp(mid, t).lerp(mid.lerp(to, t), t)
		s.rotation = t * TAU, 0.0, 1.0, 0.8)
	tw.tween_callback(func():
		fx.burst(to, Pal.YELLOW, 8)
		s.queue_free())


func _win() -> void:
	_done = true
	player.stop()
	terminal.close()
	Sfx.play("win")
	fx.burst(player.position + Vector2(0, -10), Pal.GOLD, 30)
	hud.toast("GOAL REACHED!", Pal.GOLD, 2.0)
	var stars := 3 if hud.errors == 0 else (2 if hud.errors <= 3 else 1)
	var path := "clone" if repo.cloned else "init"
	Save.record(LEVEL_ID, stars, path)
	var result := {
		"stars": stars, "errors": hud.errors, "time": hud.elapsed, "commands": _commands,
		"path": path, "commits": repo.commits.size(), "paths_done": Save.paths_done(LEVEL_ID),
	}
	get_tree().create_timer(1.6).timeout.connect(func(): finished.emit(result))


func _toggle_pause() -> void:
	if _pause_layer:
		_pause_layer.queue_free()
		_pause_layer = null
		get_tree().paused = false
		return
	get_tree().paused = true
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 20
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)
	var menu := PauseMenu.new()
	_pause_layer.add_child(menu)
	menu.resume.connect(_toggle_pause)
	menu.restart.connect(func(): get_tree().paused = false; request_restart.emit())
	menu.quit.connect(func(): get_tree().paused = false; request_menu.emit())


func show_terminal_prompt() -> bool:
	return not _terminal_seen


## Which station a command line builds at, or -1 when it builds nothing (status, log, help...).
func _station_for(line: String) -> int:
	var words := GitRepo.tokenize(line)
	if words.size() < 2 or words[0] != "git":
		return -1
	var sub: String = words[1]
	if sub == "remote":
		if words.size() >= 3 and words[2] in ["add", "set-url"]:
			return STATIONS["remote"]
		return -1
	return STATIONS.get(sub, -1)


## The furthest station the player stands at: the island under their feet, or the one they last
## stood on while riding a raft or lift.
func _station_here() -> int:
	var best := 0
	for i in ISLANDS.size():
		var r: Rect2 = ISLANDS[i]
		if player.position.x >= r.position.x - 4 and player.position.x <= r.end.x + 4 and player.position.y <= r.position.y + 2:
			best = i
	for i in ISLANDS.size():
		var r2: Rect2 = ISLANDS[i]
		if absf(_checkpoint.y - r2.position.y) < 2.0 and _checkpoint.x >= r2.position.x and _checkpoint.x <= r2.end.x:
			best = maxi(best, i)
	return best

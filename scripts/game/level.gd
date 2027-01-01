class_name Level
extends Node2D

## One level, built from a Levels definition: stone islands, gaps that only the right git command
## bridges (typed at that gap's >_ post), and a goal: the local repo vault, or GitHub's cloud.

signal finished(result: Dictionary)
signal request_menu
signal request_restart

const WORLD_BOTTOM := 272.0
const FALL_Y := 340.0

var def: Dictionary = {}
var touch_mode := false
var repo := GitRepo.new()
var player: Player
var camera: Camera2D
var _cam_lift := 0.0
var terminal: Terminal
var hud: Hud
var _best_ghost: BestGhost
var decor: Decor
var touch: TouchControls
var fx: Fx
var pieces := {}
var movers := {}
var _islands: Array[Rect2] = []
## Where a command can be typed: the islands, then any branch clouds.
var _stands: Array[Rect2] = []
var _base_commits := 0
var _base_remote := {}
## file -> {sig, nodes: Array[CodePiece]} for bridges whose height comes from a file.
var _file_bridges := {}
## Branches the player has switched to (for steps like "visit:ladder").
var _visited := {}
var _checkpoint := Vector2.ZERO
var _pit_t := 0.0
## Three strikes: wrong spells this life. Lose three and blame strikes the wizard down.
const MAX_STRIKES := 3
var strikes := 0
var _dead := false
var _death: BlameDeath
var _death_t := 0.0
var _restart_sent := false
var _party_seen := {}
var _rival_dead := {}
## Set before a restart caused by death, so the new level skips its title card.
static var rewound := false
## The capture bot makes deliberate mistakes; it turns hearts off unless it is testing them.
static var strikes_off := false
var _focus := Vector2.ZERO
var _focus_t := 0.0
var _shake := 0.0
## A hard landing pushes the view down a touch and it springs back.
var _dip := 0.0
var _done := false
var _commands := 0
var _terminal_seen := false
var _pause_layer: CanvasLayer
var backdrop: Backdrop
var lights: LightField
var weather: Weather
## How much of its own colour the stone shows before any lamp reaches it, per biome.
const BIOME_AMBIENT := {"dusk": Vector3(0.86, 0.84, 1.0), "aurora": Vector3(0.78, 0.9, 1.0), "storm": Vector3(0.92, 0.96, 1.04),
	"dawn": Vector3(0.98, 0.9, 0.9), "ember": Vector3(1.05, 0.9, 0.88), "dungeon": Vector3(0.86, 0.82, 0.98)}
const FOG_TINT := {"dusk": Color("4a3f6e"), "aurora": Color("2c5a74"), "storm": Color("3c434f"), "dawn": Color("a8687a"), "ember": Color("6a2a22"), "dungeon": Color("241c38")}
var ghosts: Ghosts
## The >_ post the player was last standing at (-1: none), so arriving pops the terminal once.
var _at_post := -1
var _last_next := ""
var _look := 0.0
var _hints_asked := 0


func _ready() -> void:
	if def.is_empty():
		def = Levels.get_level(1)
	for r in def.islands:
		_islands.append(r)
		_stands.append(r)
	for r in def.get("branch_clouds", []):
		_stands.append(r)
	if not def.has("friends") and def.id >= 6 and def.id <= Levels.STORY:
		# Story chapters 6-20: Mira and Sam travel with you from the first step (they argue, warn
		# and cheer beside you), so they start at your side, not waiting at the far end.
		def = def.duplicate()
		var sx: float = def.start.x
		def["friends"] = [["MIRA", sx - 14.0, ""], ["SAM", sx - 28.0, ""]]
	elif not def.has("friends") and def.goal_kind == "vault" and def.id >= 5:
		# Later levels: Mira and Sam wait by the goal house, out front on the left where you walk
		# in (on a phone the view is narrow, and the right side of the house is off screen).
		def = def.duplicate()
		var g: Rect2 = _islands[def.goal_island]
		var cx: float = def.goal_x + 22.0
		if cx - 66.0 >= g.position.x + 4.0:
			def["friends"] = [["SAM", cx - 62.0], ["MIRA", cx - 44.0]]
		else:
			def["friends"] = [["MIRA", cx + 44.0], ["SAM", cx + 62.0]]
	_setup_repo()
	var track := "level"
	if def.get("riddle", false):
		track = "riddle"
	elif def.get("dungeon", false):
		track = "dungeon"
	elif def.id >= 17 and def.id <= Levels.STORY:
		track = "finale"
	elif not def.get("dark", false):
		# Each sky has its own version of the travelling music.
		track = {"aurora": "aurora", "storm": "storm", "dawn": "dawn", "ember": "finale"}.get(_mood(), "level")
	Sfx.music(track)
	if def.get("dungeon", false) or def.get("dark", false):
		var dark := CanvasModulate.new()
		dark.color = Color(0.78, 0.7, 0.84)
		add_child(dark)

	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	backdrop = Backdrop.new()
	backdrop.dungeon = def.get("dungeon", false) or def.get("dark", false)
	# The sky changes as the tale goes on: dusk, aurora nights, a storm, dawn, then the ember sky.
	backdrop.mood = _mood()
	bg_layer.add_child(backdrop)
	lights = LightField.new()
	var biome := "dungeon" if backdrop.dungeon else "dusk" if backdrop.mood == "" else backdrop.mood
	lights.stone.set_shader_parameter("ambient", BIOME_AMBIENT[biome])
	add_child(_fog_bank(biome, 226.0, 60.0, 5.0, 0.95))

	decor = Decor.new()
	decor.level = self
	add_child(decor)

	var terrain := Terrain.new()
	add_child(terrain)
	terrain.setup(_islands, _prop_keep_out(), biome, lights)

	var clouds: Array = def.get("branch_clouds", []).duplicate()
	if def.has("cloud"):
		clouds.append(def.cloud)
	for cloud: Rect2 in clouds:
		var cloud_body := StaticBody2D.new()
		var cs := CollisionShape2D.new()
		var cr := RectangleShape2D.new()
		cr.size = cloud.size
		cs.shape = cr
		cs.position = cloud.get_center()
		cloud_body.add_child(cs)
		add_child(cloud_body)

	# Invisible walls at both ends of the world, so you can't walk off the edge of the map.
	for wall_x in [-16.0, float(def.world_w)]:
		var wall := StaticBody2D.new()
		var ws := CollisionShape2D.new()
		var wr := RectangleShape2D.new()
		wr.size = Vector2(16, 2000)
		ws.shape = wr
		ws.position = Vector2(wall_x + 8.0, 0)
		wall.add_child(ws)
		add_child(wall)

	fx = Fx.new()
	for p in def.pieces:
		var piece := CodePiece.new()
		var rects: Array[Rect2] = []
		for r in p.rects:
			rects.append(r)
		piece.setup(rects, p.color, p.style)
		piece.layer_label = p.get("layer", "")
		piece.block_placed.connect(func(at):
			fx.burst(at, piece.color, 6)
			Sfx.play("block", randf_range(0.9, 1.15)))
		add_child(piece)
		pieces[p.id] = piece
	for m in def.movers:
		var mover := Mover.new()
		mover.setup(m.a, m.b, m.size, m.color, m.kind)
		mover.speed = m.speed
		mover.wait = m.wait
		mover.layer_label = m.get("layer", "")
		mover.block_placed.connect(func(at):
			fx.burst(at, mover.color, 14)
			Sfx.play("appear"))
		add_child(mover)
		movers[m.id] = mover

	if def.get("dungeon", false):
		_best_ghost = BestGhost.new()
		_best_ghost.level_id = def.id
		add_child(_best_ghost)
	ghosts = Ghosts.new()
	ghosts.level_id = def.id
	add_child(ghosts)

	player = Player.new()
	player.position = def.start
	_checkpoint = def.start
	add_child(player)
	for pc in pieces.values():
		pc.hero = player
	player.landed.connect(_on_landed)
	player.hard_landed.connect(func():
		_dip = 3.0
		fx.ring(player.position, Pal.PAPER, 22.0, 0.25, 0.18)
		Sfx.buzz(18))
	player.fx = fx
	player.lights = lights
	fx.lights = lights
	terrain.follow(player)
	add_child(_fog_bank(biome, 252.0, 74.0, 9.0, 0.6))
	add_child(lights)
	add_child(fx)

	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_right = int(def.world_w)
	camera.limit_top = -120
	camera.limit_bottom = int(WORLD_BOTTOM)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	camera.position = player.position
	add_child(camera)
	camera.make_current()
	backdrop.camera = camera
	var air_layer := CanvasLayer.new()
	air_layer.layer = 2
	add_child(air_layer)
	weather = Weather.new()
	weather.camera = camera
	weather.mood = backdrop.mood
	weather.dungeon = backdrop.dungeon
	air_layer.add_child(weather)

	var ui := CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	hud = Hud.new()
	hud.repo = repo
	hud.touch_mode = touch_mode
	hud.level_id = def.id
	hud.budget = int(def.get("max_cmds", 0))
	hud.goal = def.goal
	hud.level_name = Story.chapter(def.id) if Story.chapter(def.id) != "" else "%s - %s" % [Levels.place_name(def.id).to_upper(), def.name]
	hud.github_url = GitRepo.REMOTE_URL if def.github else ""
	hud.ghosts = ghosts
	ui.add_child(hud)
	hud.party_hearts = Net.coop()
	if rewound:
		rewound = false
		_rewind_start = true
		hud._intro = 0.0
		hud.toast("BACK AT THE START. TRY AGAIN.", Pal.YELLOW, 2.4)
	Net.said.connect(_on_friend_said)
	Net.coop_cast.connect(_on_coop_cast)

	if touch_mode:
		var touch_layer := CanvasLayer.new()
		touch_layer.layer = 6
		add_child(touch_layer)
		touch = TouchControls.new()
		touch_layer.add_child(touch)
		touch.terminal_pressed.connect(func():
			if not terminal.is_open and not _done:
				_try_open_terminal())

	var term_layer := CanvasLayer.new()
	term_layer.layer = 8
	add_child(term_layer)
	terminal = Terminal.new()
	terminal.touch_mode = touch_mode
	term_layer.add_child(terminal)
	terminal.submitted.connect(_on_command)
	terminal.opened.connect(_on_terminal_opened)
	terminal.closed.connect(_on_terminal_closed)
	if def.has("chips"):
		var seen: Array = []
		for c in def.chips:
			if not c in seen:
				seen.append(c)
		terminal.chips = seen
	# Riddles are puzzles about which spells to spend: no solution chips there.
	var riddle: bool = def.id >= Levels.RIDDLES_FROM and def.id < Levels.ACADEMY_FROM
	for g in ([] if riddle else def.get("solution", [])):
		for c in g:
			if c != "WAIT":
				terminal.solve_lines.append(c)
	_refresh_world(false)
	_welcome.call_deferred()


## This start is a rewind after the third miss: the narrator skips the opening.
var _rewind_start := false


## Lights that come and go: the next >_ post, what your spells have built, and the goal once saved.
func _update_lights() -> void:
	var st := next_station() if not _done else -1
	if st >= 0 and st < _stands.size():
		var r := stand_rect(st)
		lights.hold("post", Vector2(r.end.x - 9.0, r.position.y - 14.0), Color("4ade80"), 58.0, 0.75 + 0.2 * sin(Time.get_ticks_msec() / 500.0))
	else:
		lights.hold("post", Vector2.ZERO, Color.WHITE, 1.0, 0.0)
	for id in pieces:
		var pc: CodePiece = pieces[id]
		var on := pc.built and pc.active
		for k in pc.rects.size():
			if k % 2 == 1 and pc.rects.size() > 2:
				continue
			var pr: Rect2 = pc.rects[k]
			lights.hold("%s/%d" % [id, k], pr.get_center(), pc.color, minf(90.0, 34.0 + pr.size.x * 0.4), 0.6 if on else 0.0)
	for id in movers:
		var mv: Mover = movers[id]
		lights.hold(id, mv.position + mv.size * 0.5, mv.color, 60.0, 0.6 if mv.built and mv.active else 0.0)
	if def.goal_kind == "vault":
		var g: Rect2 = _islands[def.goal_island]
		lights.hold("goal", Vector2(def.goal_x + 22.0, g.position.y - 12.0), Color("ffb84d"), 92.0, 1.1 if next_step() == "" else 0.45)


## The sky over this chapter: "" is dusk.
func _mood() -> String:
	var ch := int(def.id)
	return "ember" if def.get("actions", false) else "aurora" if def.get("guild", false) else "dawn" if def.get("academy", false) else "" if ch <= 4 else ("aurora" if ch <= 8 else ("storm" if ch <= 12 else ("dawn" if ch <= 16 else "ember")))


## A bank of the Forgetting: fog that starts at world height `top` and thickens over `depth`.
func _fog_bank(biome: String, top: float, depth: float, speed: float, strength: float) -> Node2D:
	var bank := Node2D.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/art/fog.gdshader")
	m.set_shader_parameter("tint", FOG_TINT[biome])
	m.set_shader_parameter("top", top)
	m.set_shader_parameter("depth", depth)
	m.set_shader_parameter("speed", speed)
	m.set_shader_parameter("strength", strength)
	bank.material = m
	var area := Rect2(-200.0, top - 50.0, float(def.world_w) + 400.0, 500.0)
	bank.draw.connect(func(): bank.draw_rect(area, Color.WHITE))
	return bank


## Spots the island props stay away from: files, the start, every >_ post, the sign, the goal
## house and the commit chain. Vector3(x, island top, reach).
func _prop_keep_out() -> Array:
	var out: Array = []
	for f in def.docs:
		var d: Vector2 = def.docs[f]
		out.append(Vector3(d.x, d.y, 16))
	out.append(Vector3(def.start.x, def.start.y, 14))
	for r in _stands:
		out.append(Vector3(r.end.x - 9, r.position.y, 16))
	var first: Rect2 = _islands[0]
	out.append(Vector3(first.position.x, first.position.y, 100))
	if def.goal_kind != "cloud" and def.goal_island >= 0:
		var g: Rect2 = _islands[def.goal_island]
		out.append(Vector3(def.goal_x + 16, g.position.y, 44))
	if def.has("repo_chain"):
		var c: Vector2 = def.repo_chain
		for r in _islands:
			if c.y < r.position.y and c.y > r.position.y - 48:
				out.append(Vector3(c.x + 30, r.position.y, 44))
	for f in def.get("friends", []):
		for r in _islands:
			if f[1] >= r.position.x and f[1] <= r.end.x:
				out.append(Vector3(f[1], r.position.y, 12))
	if def.has("branch_board"):
		var b: Vector2 = def.branch_board
		out.append(Vector3(b.x + 30, first.position.y, 44))
	return out


func _setup_repo() -> void:
	repo.setup(def.get("setup", {}))
	# What GitHub holds before a clone counts as already there (chapter 3), not as your commits.
	_base_commits = repo.commits.size() + def.get("setup", {}).get("on_github", []).size()
	_base_remote = repo.remote_branches.duplicate()
	_base_tags = repo.tags.size()
	_base_remote_tags = repo.remote_tags.size()
	_base_releases = repo.releases.size()
	_base_deploys = repo.deploys.size()
	_base_tips = repo.branches.duplicate()


var _base_tags := 0
var _base_tips := {}
## Commands that change something (looking around is free), for the riddles' spell budget.
var _spells := 0


static func _is_spell(words: Array) -> bool:
	if words.is_empty() or words[0] in ["hint", "clear", "help", "ls", "cat", "pwd", "man"]:
		return false
	if _looking(words):
		return false
	if words.size() >= 2 and words[0] == "git" and words[1] == "worktree" and (words.size() == 2 or words[2] == "list"):
		return false
	if words.size() >= 2 and words[0] == "git" and words[1] in ["status", "log", "show", "diff", "help", "remote"]:
		return words[1] == "remote" and words.size() > 2
	if words.size() == 2 and words[0] == "git" and words[1] in ["branch", "tag", "stash"]:
		return words[1] == "stash"
	if words.size() >= 3 and words[0] == "gh" and words[2] == "list":
		return false
	return true
var _base_remote_tags := 0
var _base_releases := 0
var _base_deploys := 0


func _welcome() -> void:
	# The terminal greets you but doesn't give answers away: the narrator guides, and hint helps.
	for l in def.welcome:
		if l[1] != "hint":
			terminal.print_line(l[0], l[1])
	if def.get("dungeon", false):
		terminal.print_line("Stuck? Type hint for a riddle.", "out")
	else:
		terminal.print_line("Listen to the narrator. Stuck? Type hint.", "out")


func islands() -> Array[Rect2]:
	return _islands


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event.is_action_pressed("terminal") and not terminal.is_open:
		_try_open_terminal()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and not terminal.is_open:
		_toggle_pause()
		get_viewport().set_input_as_handled()



## The pause button is checked before the GUI, because the open (or docked) terminal covers
## the whole screen and would swallow the tap.
func _input(event: InputEvent) -> void:
	if _done or not touch_mode or get_tree().paused:
		return
	var tapped := false
	if event is InputEventScreenTouch and event.pressed:
		tapped = hud.pause_rect.has_point(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		tapped = hud.pause_rect.has_point(event.position)
	if tapped:
		get_viewport().set_input_as_handled()
		_toggle_pause()


func _physics_process(delta: float) -> void:
	if not _done:
		hud.elapsed += delta
		if _best_ghost:
			_best_ghost.sample(hud.elapsed, player)
	player.controls_enabled = (not terminal.is_open or terminal.docked) and not _done and not _dead
	_update_strikes(delta)
	var ns := next_step()
	if ns != _last_next:
		var say: Array = []
		if _last_next != "":
			say.append(Story.done(_sid(), _last_next))
		elif not _rewind_start:
			# The chapter's opening, spoken as you start walking (not again after a rewind).
			say.append_array(Story.intro(_sid()))
		if ns != "":
			say.append(Story.nudge(_sid(), ns))
		if not def.get("dungeon", false):
			hud.narrate(say)
			hud.quest_line = Story.nudge(_sid(), ns) if ns != "" else ""
		_last_next = ns
		_hints_asked = 0
	_update_post_terminal()
	camera.limit_top = -400 if Layout.portrait else -120
	if touch:
		touch.blocked_rects = [hud.pause_rect]
	if terminal.docked:
		terminal.status = hud.status_lines()
	# Look ahead where you're running, so you see the gap before you reach it.
	_look = move_toward(_look, player.facing * 28.0 * clampf(absf(player.velocity.x) / Player.RUN_SPEED, 0.0, 1.0), delta * 60.0)
	# On an upright phone with the terminal away, the ground sits lower on screen: less bare wall under
	# your feet, more open sky over the scene for the narrator, the git panel and the file names.
	var lift := -24.0
	if Layout.portrait and not terminal.is_open:
		lift = -36.0
	_cam_lift = move_toward(_cam_lift if _cam_lift != 0.0 else lift, lift, delta * 60.0)
	_dip = move_toward(_dip, 0.0, delta * 14.0)
	var target := player.position + Vector2(_look, _cam_lift + _dip * 2.0)
	_update_lights()
	if _focus_t > 0.0:
		_focus_t -= delta
		target = target.lerp(_focus, 0.7)
	camera.position = target
	var panel := float(terminal.panel_height()) if terminal.is_open else 0.0
	hud.view_bottom = get_viewport_rect().size.y - panel
	# Phones held upright: with the terminal away, zoom in so the level fills the tall screen.
	var want_zoom := 1.0
	if Layout.portrait and not terminal.is_open:
		want_zoom = 1.7
	var zoom_speed := 1.6
	if _dead and _death_t < BlameDeath.DURATION + 0.2:
		# Close in on the wizard while blame strikes.
		want_zoom = 2.0 if not Layout.portrait else 2.4
		zoom_speed = 5.0
	camera.zoom = Vector2.ONE * move_toward(camera.zoom.x, want_zoom, delta * zoom_speed)
	camera.offset.y = move_toward(camera.offset.y, panel * 0.5, delta * 400.0)
	if Layout.portrait:
		backdrop.bottom_inset = camera.offset.y * 2.0 * camera.zoom.y
		weather.bottom_inset = panel
		# Where the ground is on screen, so the hills and towers stand on it (smoothed).
		var ground_y := player.position.y
		for r in _islands:
			if player.position.x >= r.position.x - 8 and player.position.x <= r.end.x + 8:
				ground_y = r.position.y
		var want_h := (ground_y - camera.get_screen_center_position().y) * camera.zoom.y + get_viewport_rect().size.y * 0.5
		backdrop.horizon = want_h if backdrop.horizon == 0.0 else lerpf(backdrop.horizon, want_h, 0.08)
		if touch:
			touch.bottom_inset = camera.offset.y * 2.0
	camera.limit_bottom = int(WORLD_BOTTOM + camera.offset.y + (70.0 if Layout.portrait else 0.0))
	if _shake > 0.0:
		_shake -= delta
		camera.offset.x = randf_range(-2.0, 2.0) * (_shake / 0.3)
	else:
		camera.offset.x = 0.0
	if player.position.y > FALL_Y:
		_respawn()
	# Standing on something too far below the ground you came from to jump back up (chapter 6's
	# lowered bridge): after a moment, back to the last ground instead of a soft-lock.
	if player.is_on_floor() and player.position.y > _checkpoint.y + 44.0 and _over_file_bridge():
		_pit_t += delta
		if _pit_t > 1.2:
			_pit_t = 0.0
			_respawn()
	else:
		_pit_t = 0.0
	if not _done and next_step() == "" and player.is_on_floor() and _at_goal():
		var broken := _broken_outcome()
		if broken == "":
			_goal_blocked = ""
			_win()
		elif broken != _goal_blocked:
			_goal_blocked = broken
			hud.toast(broken, Pal.RED, 2.4)
			terminal.open()
			terminal.print_line("hint: something you fixed came undone after you passed it. " + _rehint(), "hint")


## Where the goal star floats: in front of the house's door.
func goal_point() -> Vector2:
	if def.goal_kind == "cloud":
		var c: Rect2 = def.cloud
		return Vector2(c.position.x + 144, c.position.y - 12)
	var r: Rect2 = _islands[def.goal_island]
	return Vector2(def.goal_x + 22, r.position.y - 12)


func _at_goal() -> bool:
	var g := goal_point()
	return absf(player.position.x - g.x) < 8.0 and absf(player.position.y - (g.y + 12)) < 3.0


## The first step of this level not done yet, or "" when all are.
func next_step() -> String:
	for s in def.steps:
		if not _step_done(s):
			return s
	return ""


## Steps already done stay done in levels marked sticky (where you leave a branch on purpose).
var _sticky_done := {}


func _step_done(step: String) -> bool:
	if _sticky_done.has(step):
		return true
	var ok := _step_check(step)
	if ok and def.get("sticky", false):
		_sticky_done[step] = true
	return ok


func _step_check(step: String) -> bool:
	if step.begins_with("visit:"):
		return _visited.has(step.substr(6))
	if step.begins_with("back:"):
		return _visited.size() > 0 and repo.head == step.substr(5)
	var parts := step.split(":")
	if parts.size() >= 2:
		var br: String = parts[1]
		match parts[0]:
			"on":
				return repo.head == br and not repo.merging()
			"grew":
				return repo.tip(br) != int(_base_tips.get(br, 0))
			"same":
				return repo.tip(br) == int(_base_tips.get(br, 0))
			"file":
				return repo.branch_tree(br).has(parts[2])
			"nofile":
				return not repo.branch_tree(br).has(parts[2])
			"uncursed":
				return not repo.cursed(repo.tip(br))
			"kept":
				return repo.is_ancestor(int(_base_tips.get(br, 0)), repo.tip(br))
			"synced":
				return repo.remote_branches.get(br, 0) == repo.tip(br) and repo.remote_branches != _base_remote
			"tagat":
				return repo.tags.has(br) and repo.commit_msg(repo.tags[br]) == parts[2]
			"rtag":
				return repo.remote_tags.has(br) and repo.remote_tags[br] == repo.tags.get(br, -1)
			"neverfile":
				for c in repo.ancestors(repo.tip(br)):
					if repo._tree_of(c).has(parts[2]):
						return false
				return true
			"dirty":
				return repo.working.get(br) != repo.head_tree().get(br) and repo.working.has(br)
			"tagtip":
				return repo.tags.has(br) and repo.tags[br] == repo.tip(GitRepo.BRANCH)
			"live":
				return repo.deployed == br and repo.deploy_healthy()
			"staged":
				return repo.staging == br and repo.remote_tags.has(br) and not repo.cursed(repo.remote_tags[br])
			"tried":
				return br in repo.staging_deploys
			"released":
				return br in repo.releases
			"secret":
				return br in repo.secrets
			"aiwork":
				return br in repo.ai_sessions
			"aifork":
				return br in repo.ai_forks
			"reviewed":
				return br in repo.reviewed
			"wtgone":
				return br in repo.ai_sessions and not repo.worktrees.has(GitRepo.WT_DIR + br)
			"aiedit":
				return repo.ai_edits > 0
			"aiclean":
				return repo.ai_edits > 0 and repo._local_changes().is_empty() and not repo.cursed(repo.tip(repo.head))
			"prfrom":
				return repo.prs.any(func(pr): return pr.head == br)
			"ran":
				return repo.runs.any(func(r): return r.wf == br and r.event == "push")
			"viewed":
				return br in repo.runs_viewed
			"wfoff":
				return repo.workflows.has(br) and not repo.workflows[br].active
	if step == "runs_read":
		return repo.runs_listed
	if step == "clean":
		return repo._local_changes().is_empty() and repo.untracked_files().is_empty()
	if step.begins_with("merge:"):
		var br := step.substr(6)
		var bt := repo.tip(br) if repo.branches.has(br) else int(repo.deleted_tips.get(br, 0))
		return bt > 0 and repo.is_ancestor(bt, repo.tip(repo.head)) and not repo.merging()
	match step:
		"init", "clone":
			return repo.initialized
		"remote":
			return _piece_on_built("remote")
		"branch":
			return repo.branches.size() > 1 or repo.head != GitRepo.BRANCH
		"switch":
			if def.get("hotfix", false):
				return repo.head != GitRepo.BRANCH or repo.branches.size() > _base_tips.size()
			return repo.head != GitRepo.BRANCH or repo.commits.size() > _base_commits
		"add":
			return (repo.untracked_files().is_empty() and repo.modified_files().is_empty()) or repo.commits.size() > _base_commits
		"commit":
			return repo.commits.size() > _base_commits
		"push":
			return repo.remote_branches != _base_remote
		"pr":
			return not repo.prs.is_empty()
		"pr_merge":
			return repo.prs.any(func(p): return p.state == "merged")
		"conflict":
			return repo.merging() or _merged_in()
		"fix":
			return (_merged_in() and file_bridge_target_ok()) or (repo.merging() and not _any_markers() and _bridge_target_in(repo.working))
		"mark":
			return (_merged_in() and file_bridge_target_ok()) or (repo.merging() and repo.unmerged.is_empty() and _bridge_target_in(repo.index))
		"commit_merge":
			return _merged_in() and file_bridge_target_ok()
		"unstage":
			return not repo.staged_files().any(func(f): return f in def.get("secrets", []))
		"restore", "reset":
			return file_bridge_target_ok()
		"revert":
			# Fixed with a new commit on top of what's on GitHub, not by rewriting it.
			return file_bridge_target_ok() and repo.is_ancestor(_base_remote.get(GitRepo.BRANCH, 0), repo.tip(repo.head))
		"pull":
			return repo.is_ancestor(repo.remote_branches.get(GitRepo.BRANCH, 0), repo.tip(repo.head))
		"stash":
			return not repo.stash_stack.is_empty() or repo.stash_pops > 0 or _parked_in_commit()
		"pop":
			return repo.stash_pops > 0 or (_parked_in_commit() and repo.head == GitRepo.BRANCH)
		"tag":
			return repo.tags.size() > _base_tags
		"push_tag":
			return repo.remote_tags.size() > _base_remote_tags
		"release":
			return repo.releases.size() > _base_releases
		"deploy":
			if repo.releases.size() > _base_releases and repo.deployed != repo.releases[repo.releases.size() - 1]:
				return false
			return repo.deploys.size() > _base_deploys and repo.deploy_healthy()
		"rollback":
			return repo.deploys.size() > _base_deploys and repo.deploy_healthy()
		"ignore":
			return repo.is_ignored(".env")
		"commit_clean":
			return repo.commits.size() > _base_commits and repo.head_tree().has(".gitignore") and not repo.head_tree().has(".env")
		"cherry":
			return parse_height(repo.head_tree().get("bridge.md", "")) == 4 and not repo.head_tree().has("wild.md") and _has_msg_since_base(def.get("cherry_msg", "fix the bridge height"))
		"fix_bug":
			if def.get("hotfix", false) and repo.tip(GitRepo.BRANCH) != int(_base_tips.get(GitRepo.BRANCH, 0)):
				return false
			return repo.commits.size() > _base_commits and not repo.cursed(repo.tip(repo.head))
		"push_fix":
			return repo.remote_branches.get(repo.head, 0) == repo.tip(repo.head) and not repo.cursed(repo.tip(repo.head)) and repo.remote_branches != _base_remote
		"merge_fix":
			return repo.head == GitRepo.BRANCH and not repo.cursed(repo.tip(GitRepo.BRANCH)) and repo.commits.size() > _base_commits
		"return":
			return repo.head == GitRepo.BRANCH
		"merge_side":
			return repo.head == GitRepo.BRANCH and repo.head_tree().has("leap-spell.md") and not repo.merging()
	return true


## Work parked as a commit on main instead of a stash (chapter 12), with nothing stashed.
func _parked_in_commit() -> bool:
	return def.get("steps", []).has("pop") and repo.stash_stack.is_empty() and repo.stash_pops == 0 \
		and repo.tip(GitRepo.BRANCH) != int(_base_tips.get(GitRepo.BRANCH, 0))


## Does the file bridge's file in this snapshot (working or index) reach its target?
func _bridge_target_in(tree: Dictionary) -> bool:
	for fb in def.get("file_bridges", []):
		if parse_height(tree.get(fb.file)) != fb.target:
			return false
	return true


## A commit with this message on the current branch since the level began.
func _has_msg_since_base(msg: String) -> bool:
	var base := int(_base_tips.get(GitRepo.BRANCH, 0))
	var old: Dictionary = repo.ancestors(base) if base > 0 else {}
	for c in repo.ancestors(repo.tip(repo.head)):
		if not old.has(c) and repo.commit_msg(c) == msg:
			return true
	return false


func _merged_in() -> bool:
	var br: String = def.get("merge_branch", "")
	return repo.branches.has(br) and not repo.merging() and repo.is_ancestor(repo.tip(br), repo.tip(repo.head))


func _any_markers() -> bool:
	for f in repo.working:
		if GitRepo.has_markers(repo.working[f]):
			return true
	return false


func _piece_on_built(on: String) -> bool:
	for p in def.pieces:
		if p.get("on", "") == on and pieces[p.id].built:
			return true
	return false


## Where the next step's command has to be typed (an index into stand_rect), or -1.
func next_station() -> int:
	var s := next_step()
	if s == "":
		return -1
	return station_of_step(s)


## The >_ post a step is cast at. Steps the level doesn't place (a conflict to fix, a file to
## unstage) are cast at the same post as the step before them, or the first post: without one
## there was no post and no terminal at all (chapter 6 got stuck at its start).
func station_of_step(s: String) -> int:
	var key := s.get_slice(":", 0)
	if def.stations.has(key):
		return int(def.stations[key])
	var steps: Array = def.get("steps", [])
	var i := steps.find(s)
	while i > 0:
		i -= 1
		var k := str(steps[i]).get_slice(":", 0)
		if def.stations.has(k):
			return int(def.stations[k])
	return 0


## The ground of station i: an island, or a branch cloud after the islands.
func stand_rect(i: int) -> Rect2:
	return _stands[i]


func _on_landed() -> void:
	for r in _islands:
		if absf(player.position.y - r.position.y) < 2.0 and player.position.x > r.position.x and player.position.x < r.end.x:
			if _beyond_next_post(r):
				# Jumped ahead past the post you still need: don't respawn here, or a fall would keep
				# putting you on the far side with no way back.
				if _ahead_warned != r:
					_ahead_warned = r
					hud.toast("TOO FAR! THE >_ POST IS BEHIND YOU", Pal.YELLOW, 2.2)
				return
			_checkpoint = Vector2(clampf(player.position.x, r.position.x + 8, r.end.x - 8), r.position.y)


var _ahead_warned := Rect2()


## True when island r lies past the ground of the post where the next command must be typed.
func _beyond_next_post(r: Rect2) -> bool:
	var st := next_station()
	if st < 0 or st >= _stands.size():
		return false
	var post: Rect2 = stand_rect(st)
	return r.position.x > post.end.x + 1.0


## The steps typed at station i, in order, each [step, done].
func station_steps(i: int) -> Array:
	var out: Array = []
	for s in def.steps:
		if station_of_step(s) == i:
			out.append([s, _step_done(s)])
	return out


func _over_file_bridge() -> bool:
	for fb in def.get("file_bridges", []):
		if player.position.x > float(fb.x) and player.position.x < float(fb.x) + float(fb.w):
			return true
	return false


func _respawn() -> void:
	Sfx.play("fall")
	player.position = _checkpoint
	player.stop()
	player.flash()
	hud.toast("HEAD RESET", Pal.YELLOW, 1.2)
	fx.burst(_checkpoint + Vector2(0, -8), Pal.YELLOW, 10)


## Hints get stronger each time you ask: the narrator's nudge, then a clue in git words, then
## the command itself.
func _give_hint() -> void:
	var step := next_step()
	_hints_asked += 1
	var n := Story.nudge(_sid(), step)
	var c := Story.clue(_sid(), step)
	if def.get("dungeon", false):
		# The dungeon only gives riddles.
		_hints_asked = mini(_hints_asked, 1)
	if step == "" or (n == "" and c == ""):
		terminal.print_line(level_hint(), "hint")
		return
	if _hints_asked == 1 and n != "":
		terminal.print_line(n, "story")
		hud.narrate([n])
		terminal.print_line("(stuck? hint again for a clearer clue)", "out")
	elif _hints_asked <= 2 and c != "":
		terminal.print_line("clue: " + c, "hint")
		terminal.print_line("(hint once more for the exact command)", "out")
	else:
		terminal.print_line(level_hint(), "hint")


## Which chapter's story lines to use (a trial uses its chapter's).
func _sid() -> int:
	return int(def.get("base_id", def.id))


## Standing on a raft or lift deck that is carrying you.
func riding_mover() -> bool:
	if player == null:
		return false
	for m in movers.values():
		var mv: Mover = m
		if not mv.built:
			continue
		var top := mv.position.y
		if player.position.x >= mv.position.x - 2.0 and player.position.x <= mv.position.x + mv.size.x + 2.0 and absf(player.position.y - top) < 3.0:
			return true
	return false


## Is the player standing by the next >_ post?
func near_post() -> bool:
	var next := next_station()
	if _done:
		return false
	if _goal_blocked != "" and _at_goal():
		return true
	if next < 0:
		# Every step counts as done but you're not home: any post (or the goal) still opens the
		# terminal, so a strange order of spells can never leave you without one.
		for i in _stands.size():
			var rr: Rect2 = stand_rect(i)
			if absf(player.position.x - (rr.end.x - 9)) < 30.0 and absf(player.position.y - rr.position.y) < 6.0:
				return true
		return false
	var r: Rect2 = stand_rect(next)
	var post_x := r.end.x - 9
	return absf(player.position.x - post_x) < 30.0 and absf(player.position.y - r.position.y) < 6.0


## The terminal only opens at a >_ post: it pops up when you arrive, and walking away hides it.
func _update_post_terminal() -> void:
	var near := near_post()
	if touch:
		touch.show_terminal = near
	var here := next_station() if near else -1
	if here != _at_post:
		if here >= 0 and not terminal.is_open:
			terminal.open()
		elif here < 0 and terminal.is_open and (terminal.docked or terminal._line.text.is_empty()):
			terminal.close()
	_at_post = here


func _try_open_terminal() -> void:
	if near_post():
		terminal.open()
	elif next_station() >= 0:
		hud.toast("FIND THE >_ POST", Pal.GREEN, 1.2)
		Sfx.play("error")


func _on_terminal_opened() -> void:
	_terminal_seen = true
	player.beam()
	if touch:
		touch.quiet = true
	if touch and not terminal.docked:
		touch.set_moving_visible(false)


func _on_terminal_closed() -> void:
	player.wait_release = true
	if touch:
		touch.quiet = false
	if touch and not terminal.docked:
		touch.set_moving_visible(true)


func _on_command(line: String) -> void:
	if line.is_empty():
		return
	_commands += 1
	var words := GitRepo.tokenize(line)
	if _is_spell(words):
		_spells += 1
		hud.spells = _spells
		if def.has("max_cmds"):
			Sfx.play("spell", 1.0 if _spells <= int(def.max_cmds) else 0.7)
	if words == ["hint"]:
		_give_hint()
		return
	var sub: String = words[1] if words.size() >= 2 and words[0] in ["git", "gh"] else ""
	if words.size() >= 1 and words[0] == "git" and def.blocked.has(sub):
		terminal.print_line(def.blocked[sub], "hint")
		Sfx.play("error")
		return
	var guard := _guard(words)
	if guard != "":
		for gl in guard.split("\n"):
			terminal.print_line(gl, "hint")
		Sfx.play("error")
		_shake = 0.15
		return
	if sub == "commit" and words[0] == "git" and def.has("commit_off") and repo.head == def.commit_off and not repo.merging():
		terminal.print_line("hint: you're on %s. In this chapter, new work goes on its own branch." % repo.head, "hint")
		terminal.print_line("hint: make one and move onto it first: git switch -c <name>", "hint")
		Sfx.play("error")
		return
	var need := _station_for(words)
	var pending := next_step()
	if pending.begins_with("back:") and words.size() >= 3 and words[0] == "git" and words[1] in ["switch", "checkout"] and words[2] == pending.substr(5):
		need = maxi(need, station_of_step(pending))
	# Only stop a command that would really build something here: one git would reject anyway
	# still gets git's own error, which is the lesson.
	if need > _station_here() and not repo.copy().run(line).builds.is_empty():
		terminal.print_line("hint: you're too far from where that piece goes.", "hint")
		terminal.print_line("hint: walk to the >_ post at the edge of the next gap, then try again.", "hint")
		Sfx.play("error")
		_shake = 0.15
		return
	var result := repo.run(line)
	if result.ok and not result.lines.any(func(l): return "CONFLICT" in str(l[0])):
		_maybe_new_spell(line)
	if result.ok:
		Net.cast(def.id, line)
	if result.clear:
		terminal.clear()
	for l in result.lines:
		terminal.print_line(l[0], l[1])
	if not result.ok:
		Sfx.play("error")
		_shake = 0.3
		fx.fizzle(player.position + Vector2(0, -18))
		Sfx.buzz(70)
		decor.react("error")
		player.flash()
		var first_slip: bool = _sid() <= 2 and result.lines.any(func(l): return "not a git repository" in str(l[0]))
		if not _free_look(words) and not first_slip:
			hud.errors += 1
			if hud.errors == 2 or hud.errors == 5:
				terminal.print_line(level_hint(), "hint")
			_strike(line)
		elif first_slip:
			terminal.print_line("(no harm done: every journal starts with git init)", "hint")
	var before := next_step()
	if result.ok and not result.builds.is_empty():
		# The wizard casts it: arms up, sparks in the colour of the spell.
		player.cast()
		var kind: String = result.builds[0].get("kind", "")
		fx.cast(player.position, Pal.COMMAND.get(kind, Pal.LILAC))
		Sfx.play("cast")
		player.crystal = Pal.COMMAND.get(kind, Pal.LILAC)
		Sfx.buzz(25)
		decor.react("ok")
	if result.ok and def.get("steps", []).has("unstage") and words.size() >= 2 and words[1] == "stash" and (words.size() == 2 or words[2] in ["push", "save"]):
		terminal.print_line("hint: the secret is hidden in the stash, not gone. git stash drop throws it away;", "hint")
		terminal.print_line("hint: next time git restore --staged <file> and git restore <file> undo just what you meant.", "hint")
	for b in result.builds:
		_apply_build(b)
	_refresh_world(true)
	if result.ok and not result.builds.is_empty() and (next_step() != before or _builds_piece(result.builds)):
		_close_after_build()


var _goal_blocked := ""
const OUTCOMES := ["deploy", "rollback", "uncursed", "live", "commit_clean", "aiclean", "cherry", "neverfile", "clean", "wfoff"]


## A sticky step that was passed but isn't true any more (the realm cursed again, a secret sealed
## after the fix): the door stays shut until it's put right. "" when all is well.
func _broken_outcome() -> String:
	for st in def.get("steps", []):
		var key := str(st).get_slice(":", 0)
		if key in OUTCOMES and _sticky_done.has(st) and not _step_check(st):
			return {"deploy": "THE REALM IS CURSED AGAIN", "rollback": "THE REALM IS CURSED AGAIN", "live": "THE REALM IS CURSED AGAIN",
				"uncursed": "THE CURSE IS BACK", "aiclean": "THE CURSE IS BACK", "commit_clean": "THE SECRET IS SEALED IN",
				"neverfile": "THE SECRET IS SEALED IN", "cherry": "THE FIX IS GONE", "clean": "LOOSE PAGES LEFT",
				"wfoff": "THE NIGHTLY GOLEM WOKE UP"}.get(key, "SOMETHING CAME UNDONE")
	return ""


func _rehint() -> String:
	for st in def.get("steps", []):
		var key := str(st).get_slice(":", 0)
		if key in OUTCOMES and _sticky_done.has(st) and not _step_check(st):
			_sticky_done.erase(st)
			var h := level_hint()
			_sticky_done[st] = true
			return h.trim_prefix("hint: ")
	return ""


## Story rules checked before a command runs: "" to let it through, else the hint lines.
func _guard(words: Array) -> String:
	if words.is_empty():
		return ""
	var pending := next_step()
	# A4: don't let a branch whose work a chapter still needs be burned.
	if words.size() >= 4 and words[0] == "git" and words[1] == "branch" and (words[2] in ["-d", "-D", "--delete"]):
		var br: String = words[3]
		for st in def.get("steps", []):
			if str(st) == "merge:" + br and not _step_done(st) and repo.branches.has(br) and not repo.is_ancestor(repo.tip(br), repo.tip(GitRepo.BRANCH)):
				return "hint: %s still holds work this tale needs. Merge it first (git merge %s), then delete it." % [br, br]
	# A13: the familiar only works after a checkpoint.
	if words[0] == "claude" and pending.begins_with("grew:"):
		return "hint: seal a checkpoint before the familiar touches anything: git add . and git commit -m \"checkpoint\""
	return ""


## A right command closes the terminal a moment later, so you see what it built and can move on.
var _close_token := 0


func _close_after_build() -> void:
	_close_token += 1
	var token := _close_token
	# 1.5 s: long enough to read what the spell printed before the scroll rolls up.
	get_tree().create_timer(1.5).timeout.connect(func():
		if token == _close_token and terminal.is_open and not _done and terminal._line.text.is_empty():
			terminal.close()
			# Still at the post with more to do here? Pop back up after a moment.
			get_tree().create_timer(1.2).timeout.connect(func():
				if token == _close_token and not terminal.is_open:
					_at_post = -1))


func _builds_piece(builds: Array) -> bool:
	for b in builds:
		if b.kind in ["init", "clone", "remote", "add", "commit", "push", "pr_merge", "revert", "reset", "stash", "stash_pop", "unstage", "edit", "merge", "ai", "worktree_remove"]:
			return true
	return false


func _station_for(words: Array[String]) -> int:
	if words.size() < 2:
		return -1
	if words[0] == "gh":
		return def.stations.get("gh", -1)
	if words[0] == "claude":
		return def.stations.get("claude", -1)
	if words[0] != "git":
		return -1
	var sub: String = words[1]
	if sub == "remote" and not (words.size() >= 3 and words[2] in ["add", "set-url"]):
		return -1
	return def.stations.get(sub, -1)


## The furthest place the player has reached (rafts and lifts count as the island they left).
func _station_here() -> int:
	var best := 0
	for i in _stands.size():
		var r: Rect2 = _stands[i]
		var on_it := player.position.x >= r.position.x - 4 and player.position.x <= r.end.x + 4 and player.position.y <= r.position.y + 2
		var checkpoint_here := absf(_checkpoint.y - r.position.y) < 2.0 and _checkpoint.x >= r.position.x and _checkpoint.x <= r.end.x
		if on_it or checkpoint_here:
			best = maxi(best, i)
	return best


const TOASTS := {
	"init": ["REPO CREATED!", Pal.GREEN], "clone": ["CLONED!", Pal.ICE], "remote": ["REMOTE LINKED!", Pal.SKY_BLUE],
	"branch": ["BRANCH CREATED!", Pal.TEAL], "merge": ["MERGED!", Pal.BLUE], "conflict": ["CONFLICT!", Pal.RED],
	"merge_abort": ["MERGE ABORTED", Pal.YELLOW], "revert": ["REVERTED!", Pal.GREEN], "reset": ["HEAD MOVED", Pal.YELLOW],
	"stash": ["STASHED!", Pal.LILAC], "tag": ["BANNER RAISED!", Pal.GOLD], "push_tag": ["BANNER SENT!", Pal.PURPLE],
	"release": ["RELEASED!", Pal.GOLD], "cherry": ["CHERRY PICKED!", Pal.RED], "stash_pop": ["WORK RESTORED!", Pal.LILAC], "unstage": ["UNSTAGED!", Pal.GREEN], "pr_open": ["PR OPENED!", Pal.LILAC], "pr_merge": ["PR MERGED!", Pal.PURPLE],
}


func _apply_build(b: Dictionary) -> void:
	match b.kind:
		"remote_bad":
			for p in def.pieces:
				if p.get("on", "") == "remote":
					pieces[p.id].glitch()
			_shake = 0.2
			Sfx.play("error")
			return
		"add":
			var first2: CodePiece = null
			for f in b.files:
				for p in def.pieces:
					if p.get("on", "") == "add:" + f and not pieces[p.id].built:
						pieces[p.id].build(p.label)
						_fly_doc(f, pieces[p.id])
						if first2 == null:
							first2 = pieces[p.id]
			if first2:
				_step("add", first2, "STAGED!", Pal.YELLOW)
			else:
				# Staged, but nothing is built until it's sealed (chapter 4: the steps come with the commit).
				hud.toast("STAGED!", Pal.YELLOW)
				Sfx.play("ok")
			return
		"commit", "push":
			var any := false
			for m in def.movers:
				if m.get("on", "") == b.kind:
					var mover: Mover = movers[m.id]
					var tag := GitRepo.short_hash(b.get("id", 0)) if b.kind == "commit" else ""
					mover.build(m.label, tag)
					_step(b.kind, mover, "COMMITTED!" if b.kind == "commit" else "PUSHED!", m.color)
					any = true
			# Path pieces a commit or push lays down (chapter 4's steps up to the jump spell).
			for p in def.pieces:
				if p.get("on", "") == b.kind and not pieces[p.id].built:
					pieces[p.id].build(p.label)
					if not any:
						_step(b.kind, pieces[p.id], "COMMITTED!" if b.kind == "commit" else "PUSHED!", p.color)
					any = true
			if not any:
				hud.toast("COMMITTED!" if b.kind == "commit" else "PUSHED!", Pal.ORANGE if b.kind == "commit" else Pal.PURPLE)
				Sfx.play("ok")
			if b.kind == "push":
				Sfx.play("push")
				# A new push to a PR's branch runs its checks again.
				for pr in repo.prs:
					if pr.state == "open" and pr.head == b.branch and pr.checks != "pending":
						pr.checks = "pending"
						pr.approved = false
						_start_review(pr.num)
			return
		"switch":
			_visited[b.branch] = true
			hud.toast("ON " + str(b.branch).to_upper(), Pal.TEAL)
			Sfx.play("ok")
			if not "switch" in hud.steps_done:
				hud.steps_done.append("switch")
			return
		"pr_open":
			_start_review(b.num)
		"actions":
			if b.has("run"):
				hud.toast("A GOLEM WAKES: RUN %d" % b.run, Pal.ORANGE)
				Sfx.play("spell")
				fx.cast(player.position, Pal.ORANGE)
			elif b.has("off"):
				hud.toast("%s SLEEPS" % str(b.off).to_upper(), Pal.TEAL)
				Sfx.play("ok")
			else:
				Sfx.play("ok")
			_refresh_world(true)
			return
		"secret":
			hud.toast("KEY SEALED IN THE VAULT", Pal.GOLD)
			Sfx.play("key")
			fx.cast(player.position, Pal.GOLD)
			_refresh_world(true)
			return
		"deploy":
			if b.get("env", "") == "staging":
				hud.toast("STAGING IS LIVE" if b.ok else "STAGING CAUGHT A CURSE!", Pal.TEAL if b.ok else Pal.RED)
				Sfx.play("ok" if b.ok else "error")
			elif b.ok:
				hud.toast("THE REALM IS LIVE!", Pal.GREEN)
				Sfx.play("push")
				fx.burst(player.position + Vector2(0, -20), Pal.GREEN, 30)
			else:
				hud.toast("THE REALM IS CURSED!", Pal.RED)
				Sfx.play("error")
				_shake = 0.4
			_refresh_world(true)
			return
	var built: Node2D = null
	for p in def.pieces:
		if p.get("on", "") == b.kind and not pieces[p.id].built:
			pieces[p.id].build(p.label)
			if built == null:
				built = pieces[p.id]
	if TOASTS.has(b.kind):
		var t: Array = TOASTS[b.kind]
		if built:
			_step(b.kind, built, t[0], t[1])
		else:
			hud.toast(t[0], t[1])
			Sfx.play("error" if b.kind == "conflict" else "ok")
			if b.kind in ["merge", "conflict", "pr_open"] and not b.kind in hud.steps_done:
				hud.steps_done.append(b.kind)


## Pieces and movers on a branch layer, and bridges set by a file: match them to what's checked out.
func _refresh_world(animate: bool) -> void:
	for p in def.pieces:
		var piece: CodePiece = pieces[p.id]
		if p.has("while"):
			var on := _cond(p.while)
			if on and not piece.built and not p.has("on"):
				piece.build(p.label)
				if animate:
					_step(p.id, piece, p.label.to_upper() + "!", piece.color)
			piece.set_active(on)
		if p.get("pr_ghost", false) and not piece.built:
			piece.ghost_color = Pal.PURPLE
			piece.ghost_label = _pr_label()
	for m in def.movers:
		var mover: Mover = movers[m.id]
		if m.has("while"):
			var on2 := _cond(m.while)
			if on2 and not mover.built and not m.has("on"):
				mover.build(m.label, GitRepo.short_hash(repo.tip(repo.head)))
				if animate:
					_step("commit", mover, "COMMITTED!", mover.color)
			mover.set_active(on2)
	for fb in def.get("file_bridges", []):
		_refresh_file_bridge(fb, animate)
	terminal.words = repo.branches.keys() + repo.working.keys()


func _cond(w: Dictionary) -> bool:
	if w.has("head_not") and repo.head == w.head_not:
		return false
	if w.has("head") and repo.head != w.head:
		return false
	if w.has("file") and not repo.head_tree().has(w.file):
		return false
	if w.has("step") and not _step_done(w.step):
		return false
	if w.has("staged") and not (repo.index.has(w.staged) and repo.index[w.staged] != repo.head_tree().get(w.staged)):
		return false
	return true


static func parse_height(content) -> int:
	if content == null or GitRepo.has_markers(content):
		return -1
	var m := RegEx.create_from_string("height\\s*=\\s*(\\d+)").search(str(content))
	return clampi(int(m.get_string(1)), 0, 6) if m else -1


## A bridge whose height is the number in a file: solid at the committed height, a preview at an
## uncommitted one, and both sides flickering during a conflict.
func _refresh_file_bridge(fb: Dictionary, animate: bool) -> void:
	var f: String = fb.file
	var committed := parse_height(repo.head_tree().get(f))
	if fb.get("source", "") == "working":
		# This bridge is built from the file as it is on disk, saved or not.
		committed = parse_height(repo.working.get(f))
	var work := parse_height(repo.working.get(f))
	var sig := "%d|%d|%s" % [committed, work, str(repo.unmerged.get(f, ""))]
	var state: Dictionary = _file_bridges.get(f, {"sig": "", "nodes": []})
	if state.sig == sig:
		return
	for n in state.nodes:
		n.queue_free()
	var nodes: Array = []
	var y_of := func(h: int) -> float: return fb.y0 - h * fb.dy
	var make := func(h: int, c: Color) -> CodePiece:
		var piece := CodePiece.new()
		var rr: Array[Rect2] = [Rect2(fb.x, y_of.call(h), fb.w, 8)]
		piece.setup(rr, c, "bridge")
		piece.chained = true
		piece.block_placed.connect(func(at): fx.burst(at, c, 6))
		add_child(piece)
		nodes.append(piece)
		return piece
	var conflicted := repo.unmerged.has(f)
	if committed >= 0:
		var solid: CodePiece = make.call(committed, Pal.SKY_BLUE)
		solid.build(("ours (%s): %d" % [repo.head, committed]) if conflicted else ("%s: height = %d" % [f, committed]))
		if animate and committed != state.get("height", committed):
			_step("fix", solid, "BRIDGE AT %d" % committed, Pal.SKY_BLUE)
	if conflicted and work < 0:
		var u: Dictionary = repo.unmerged[f]
		var ho := parse_height(u.ours)
		var ht := parse_height(u.theirs)
		if ho >= 0 and ho != committed:
			var g1: CodePiece = make.call(ho, Pal.ORANGE)
			g1.ghost_color = Pal.ORANGE
			g1.ghost_label = "ours (HEAD): %d" % ho
			g1.conflict = true
		if ht >= 0:
			var g2: CodePiece = make.call(ht, Pal.TEAL)
			g2.ghost_color = Pal.TEAL
			g2.ghost_label = "theirs (%s): %d" % [repo.merge_branch, ht]
			g2.conflict = true
	elif work >= 0 and work != committed:
		var g3: CodePiece = make.call(work, Pal.YELLOW)
		g3.ghost_color = Pal.YELLOW
		g3.ghost_label = ("picked %d: now git add %s" % [work, f]) if conflicted else ("height = %d (not committed yet)" % work)
	_file_bridges[f] = {"sig": sig, "nodes": nodes, "height": committed}


func file_bridge_target_ok() -> bool:
	for fb in def.get("file_bridges", []):
		var content = repo.working.get(fb.file) if fb.get("source", "") == "working" else repo.head_tree().get(fb.file)
		if parse_height(content) != fb.target:
			return false
	return true


## GitHub's side of a pull request: checks run, then a reviewer approves.
func _start_review(num: int) -> void:
	get_tree().create_timer(2.0).timeout.connect(func():
		repo.pr_checks_pass(num)
		var pr := _pr(num)
		if pr.get("checks", "") == "fail":
			terminal.print_line("github: PR #%d  X tests failed: the code is cursed (CURSE found)" % num, "err")
			terminal.print_line("hint: fix the cursed file on your branch, commit, and push again.", "hint")
			hud.toast("CHECKS FAILED", Pal.RED)
			Sfx.play("error")
		else:
			terminal.print_line("github: PR #%d  All checks have passed (build, test)" % num, "ok")
			hud.toast("CHECKS PASSED", Pal.GREEN)
			Sfx.play("ok")
		_refresh_world(false))
	get_tree().create_timer(4.0).timeout.connect(func():
		if _pr(num).get("checks", "") != "pass":
			return
		repo.pr_approve(num)
		terminal.print_line("github: PR #%d  @sam approved these changes" % num, "ok")
		terminal.print_line("hint: it's ready. Merge it: gh pr merge", "hint")
		hud.toast("PR APPROVED!", Pal.LILAC)
		Sfx.play("ok")
		_refresh_world(false))


func _pr(num: int) -> Dictionary:
	for p in repo.prs:
		if p.num == num:
			return p
	return {}


func _pr_label() -> String:
	if repo.prs.is_empty():
		return "pull request"
	var p: Dictionary = repo.prs[repo.prs.size() - 1]
	if p.state == "merged":
		return "PR #%d merged" % p.num
	if p.checks != "pass":
		return "PR #%d: checks..." % p.num
	if not p.approved:
		return "PR #%d: in review" % p.num
	return "PR #%d: approved!" % p.num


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


func _fly_doc(file: String, piece: CodePiece) -> void:
	var from: Vector2 = def.docs[file] + Vector2(0, -10)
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


var star_taken := false


func _win() -> void:
	_done = true
	player.stop()
	terminal.close()
	if touch:
		touch.set_moving_visible(false)
	star_taken = true
	_play_star_pickup()
	hud.toast("GOAL REACHED!", Pal.GOLD, 2.0)
	Net.finish(def.id)
	Net.shout("finished " + (Story.chapter(def.id) if Story.chapter(def.id) != "" else def.name))
	if not def.get("dungeon", false):
		hud.narrate([Story.win(_sid())])
	# Stars follow the hearts: none lost = 3, one lost = 2, two lost = 1 (a third is a rewind).
	# Trials used to be timed; time no longer counts anywhere.
	var stars := 3 if hud.errors == 0 else (2 if hud.errors == 1 else 1)
	if def.has("max_cmds"):
		# Riddles: solve it within the spell budget, with no errors, for three stars.
		var budget: int = def.max_cmds
		stars = 3 if _spells <= budget and hud.errors == 0 else (2 if _spells <= budget + 2 else 1)
	var old_best := Save.best_time(def.id)
	var record := Save.record_time(def.id, hud.elapsed)
	if _best_ghost and (record or old_best <= 0.0):
		_best_ghost.keep()
	Save.record(def.id, stars, "done")
	var result := {
		"level": def.id, "name": def.name, "goal_kind": def.goal_kind, "title": def.get("win_title", "PUSHED TO GITHUB!" if def.goal_kind == "cloud" else "COMMIT SAVED!"), "stars": stars, "errors": hud.errors,
		"time": hud.elapsed, "commands": _commands, "spells": _spells, "budget": int(def.get("max_cmds", 0)), "record": record, "place": Net.place(def.id), "party": Net.count(), "best": old_best if not record else hud.elapsed, "par": float(def.get("par", 0.0)), "commits": repo.commits.size() - _base_commits,
	}
	get_tree().create_timer(4.2).timeout.connect(func(): finished.emit(result))


## The star hops into the player's hands, the player holds it up, then walks in the door.
func _play_star_pickup() -> void:
	var g := goal_point()
	var star := Sprite2D.new()
	star.texture = Sprites.star()
	star.position = g
	star.z_index = 6
	add_child(star)
	Sfx.play("star")
	var head := player.position + Vector2(0, -26)
	var tw := create_tween()
	tw.tween_property(star, "position", head + Vector2(0, -8), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(star, "rotation", TAU, 0.35)
	tw.parallel().tween_property(star, "scale", Vector2(1.6, 1.6), 0.35)
	tw.tween_callback(func():
		Sfx.play("win")
		Sfx.buzz(120)
		fx.burst(star.position, Pal.GOLD, 30)
		fx.celebrate(star.position)
		player.cheer())
	tw.tween_property(star, "position", head, 0.25).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(star, "scale", Vector2(1.2, 1.2), 0.25)
	tw.tween_interval(0.7)
	# Into the house: the player and the star shrink and fade at the door.
	var door := g + Vector2(0, 12)
	tw.tween_property(player, "position:x", door.x, 0.25)
	tw.parallel().tween_property(star, "position", door + Vector2(0, -16), 0.25)
	tw.tween_property(player, "modulate:a", 0.0, 0.35)
	tw.parallel().tween_property(star, "modulate:a", 0.0, 0.35)
	tw.parallel().tween_property(star, "scale", Vector2(0.3, 0.3), 0.35)


func _toggle_pause() -> void:
	if _pause_layer:
		_pause_layer.queue_free()
		_pause_layer = null
		get_tree().paused = false
		return
	get_tree().paused = true
	# The chapter banner would stay frozen behind the pause book.
	hud._intro = minf(hud._intro, 0.0)
	hud.queue_redraw()
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 20
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)
	var menu := PauseMenu.new()
	_pause_layer.add_child(menu)
	menu.resume.connect(_toggle_pause)
	menu.restart.connect(func(): get_tree().paused = false; request_restart.emit())
	menu.quit.connect(func(): get_tree().paused = false; request_menu.emit())
	menu.journal_map.connect(func():
		var m := JournalMap.new()
		m.repo = repo
		menu.visible = false
		_pause_layer.add_child(m)
		m.back.connect(func():
			m.queue_free()
			menu.visible = true))
	menu.spellbook.connect(func():
		var book := Spellbook.new()
		book.overlay = true
		menu.visible = false
		_pause_layer.add_child(book)
		book.back.connect(func():
			book.queue_free()
			menu.visible = true))


func show_terminal_prompt() -> bool:
	return near_post() and not terminal.is_open


## The next thing to try in this level, worded as a nudge.
## When a step can't pass from where you are because of something already sealed, say how to
## undo it instead of repeating the usual hint.
func _recovery_hint(step: String) -> String:
	var tree := repo.head_tree()
	if step in ["fix", "mark", "commit_merge"] and _merged_in() and not file_bridge_target_ok():
		for fb in def.get("file_bridges", []):
			return "hint: the merge is sealed, but %s still says height = %d. Write the height that reaches: echo \"height = %d\" > %s, then git add %s and git commit -m \"raise it\"" % [fb.file, parse_height(tree.get(fb.file)), fb.target, fb.file, fb.file]
	if step in ["fix", "mark"] and repo.merging() and not _any_markers() and not _bridge_target_in(repo.working):
		for fb in def.get("file_bridges", []):
			return "hint: that side leaves %s at height %d, too low to reach. Take the other side: git checkout --theirs %s" % [fb.file, parse_height(repo.working.get(fb.file)), fb.file]
	if step == "commit_clean" and tree.has(".env"):
		return "hint: .env is already sealed in a page. Take it out of git but keep the file: git rm --cached .env, then git commit -m \"forget the key\""
	if step == "cherry" and tree.has("wild.md"):
		return "hint: that page brought wild.md along. It isn't pushed, so undo it: git reset --hard HEAD~1, then cherry-pick only the fix (git log --oneline --all)"
	if step == "fix_bug" and def.get("hotfix", false) and repo.tip(GitRepo.BRANCH) != int(_base_tips.get(GitRepo.BRANCH, 0)):
		return "hint: the fix went straight onto main. A hotfix gets its own path: git switch main, git reset --hard HEAD~1, then git switch -c hotfix and fix it there"
	if step.begins_with("aiclean") and repo.ai_edits > 0 and repo.cursed(repo.tip(repo.head)):
		return "hint: the familiar's curse got sealed in a commit. Go back to your checkpoint: git reset --hard HEAD~1 (git log shows it)"
	if step == "deploy" and repo.releases.size() > _base_releases and repo.deployed != repo.releases[repo.releases.size() - 1]:
		return "hint: the realm is running %s. Ship the new release: gh workflow run deploy -f version=%s" % [repo.deployed, repo.releases[repo.releases.size() - 1]]
	return ""


func level_hint() -> String:
	var h := _level_hint()
	# A branch pushed without -u has no upstream, so a bare "git push" would be refused: say the long form.
	if repo.initialized and repo.upstream == "" and repo.remotes.has("origin"):
		for tail in ["", " (walk to the >_ post first)"]:
			if h.ends_with(": git push" + tail):
				return h.trim_suffix("git push" + tail) + "git push -u origin %s" % repo.head + tail
	return h


func _level_hint() -> String:
	var step := next_step()
	var station: int = station_of_step(step) if step != "" else -1
	var walk := " (walk to the >_ post first)" if station > _station_here() else ""
	var fix := _recovery_hint(step)
	if fix != "":
		return fix
	if def.get("hint_cmds", {}).has(step):
		return "hint: " + def.hint_cmds[step] + walk
	if step.begins_with("visit:"):
		return "hint: your unfinished edit blocks the switch. Put it aside first: git stash, then git switch %s" % step.substr(6) if repo.stash_stack.is_empty() else "hint: your work is stashed. Now: git switch %s" % step.substr(6)
	if step.begins_with("back:"):
		return "hint: you're up! Go back to your own branch: git switch %s" % step.substr(5)
	if step.begins_with("merge:"):
		var br := step.substr(6)
		if repo.head != GitRepo.BRANCH and not repo.merging():
			return "hint: you're on %s. Go back to main first (git switch main), then git merge %s" % [repo.head, br]
		return "hint: bring the %s branch into main: git merge %s" % [br, br] + walk
	match step:
		"tag":
			return "hint: mark this commit as a version: git tag v1.0 (use the version the level asks for)" + walk
		"push_tag":
			return "hint: tags stay on your computer until you send them: git push origin <tag>  (or git push --tags)" + walk
		"release":
			return "hint: publish the pushed tag as a release: gh release create <tag>" + walk
		"deploy":
			return "hint: ship the latest release to the realm: gh workflow run deploy" + walk
		"rollback":
			return "hint: put the last good release back live: gh workflow run deploy -f version=<good tag>  (gh release list shows them)" + walk
		"ignore":
			return "hint: tell git to never track .env: echo \".env\" > .gitignore" + walk
		"commit_clean":
			return "hint: stage everything (.env is skipped now) and commit: git add .  then  git commit -m \"ignore secrets\"" + walk
		"cherry":
			return "hint: copy just the fix commit onto main: find it with git log --oneline --all, then git cherry-pick <hash>" + walk
		"fix_bug":
			return "hint: remove the curse from shield-spell.md: echo \"power = 9\" > shield-spell.md, then git add shield-spell.md and git commit -m \"lift the curse\"" + walk
		"push_fix":
			return "hint: send the fix up so the checks run again: git push" + walk
		"merge_fix":
			return "hint: bring the fix home: git switch main, then git merge <your fix branch>" + walk
		"return":
			return "hint: go back to the main story: git switch main" + walk
		"merge_side":
			var side: Array = repo.branches.keys().filter(func(b): return b != GitRepo.BRANCH)
			return "hint: bring your side quest into main: git merge %s" % (side[0] if not side.is_empty() else "<branch>") + walk
		"init":
			return "hint: this folder isn't a git repository yet. Start one: git init" + walk
		"clone":
			return "hint: copy your GitHub repo down: git clone <url>. The address is on the sign." + walk
		"remote":
			if not repo.remotes.is_empty():
				return repo.hint()
			return "hint: git doesn't know where GitHub is: git remote add origin <url>. The address is on the sign." + walk
		"branch":
			return "hint: make a branch: git branch <name>, e.g. git branch feature" + walk
		"switch":
			if repo.branches.size() > 1:
				var other: String = repo.branches.keys().filter(func(b): return b != GitRepo.BRANCH)[0]
				return "hint: move onto your branch: git switch %s" % other + walk
			return "hint: make a branch and move onto it in one go: git switch -c <name>, e.g. git switch -c fix" + walk
		"add":
			return "hint: git only saves files you stage: git add <file>, or all at once: git add ." + walk
		"commit":
			return "hint: save a snapshot of what you staged: git commit -m \"your message\"" + walk
		"push":
			if repo.head != GitRepo.BRANCH:
				return "hint: send your branch up to GitHub: git push -u origin %s" % repo.head + walk
			if repo.upstream != "":
				return "hint: send your commit up: git push" + walk
			return "hint: send your commit up and remember where: git push -u origin main" + walk
		"pr":
			return "hint: ask to merge your branch into main: gh pr create" + walk
		"pr_merge":
			var p: Dictionary = repo.prs[repo.prs.size() - 1] if not repo.prs.is_empty() else {}
			if not p.is_empty() and not p.approved:
				return "hint: GitHub is running checks and a reviewer is looking. Wait for the approval, then: gh pr merge"
			return "hint: the PR is approved. Merge it: gh pr merge" + walk
		"conflict":
			return "hint: bring the branch in: git merge %s" % def.get("merge_branch", "")
		"fix":
			return "hint: bridge.md has both versions. Look with cat bridge.md, then keep one: git checkout --ours bridge.md or git checkout --theirs bridge.md"
		"mark":
			return "hint: tell git the conflict is fixed: git add bridge.md"
		"commit_merge":
			return "hint: finish the merge: git commit (git fills in the message)"
		"unstage":
			return "hint: vault-key.txt is staged, so it would go in the next commit. Unstage it: git restore --staged vault-key.txt"
		"restore":
			return "hint: your edit to bridge.md broke it. Throw the edit away: git restore bridge.md"
		"reset":
			return "hint: the last two commits broke the bridge, and you never pushed them. See them with git log --oneline, then go back: git reset --hard HEAD~2"
		"revert":
			if file_bridge_target_ok():
				return "hint: you rewrote history that's already on GitHub. Go back to it (git reset --hard origin/main), then undo with a new commit: git revert HEAD"
			return "hint: the bad commit is already on GitHub, so don't rewrite history. Undo it with a new commit: git revert HEAD"
		"pull":
			return "hint: GitHub has a commit you don't. Bring it down first: git pull" + walk
		"stash":
			return "hint: you have an unfinished edit. Put it aside without committing: git stash"
		"pop":
			return "hint: get your unfinished work back: git stash pop"
	if not file_bridge_target_ok():
		return "hint: the committed bridge can't reach the other side. Change it, e.g. echo \"height = 4\" > bridge.md, then git add and git commit."
	return "hint: all done here. Walk to the goal!"


## A friend online reached a goal (or joined): a ribbon, not a narrator line.
## The pieces of this chapter you have built, for the party's ghost bridges.
func built_ids() -> Array:
	var out: Array = []
	for id in pieces:
		if pieces[id].built:
			out.append(id)
	return out


## Reading the journal never costs a heart; a wrong spell does.
static func _free_look(words: Array) -> bool:
	if words.is_empty():
		return true
	if words[0] in ["hint", "help", "clear", "ls", "pwd", "cat", "man"]:
		return true
	return _looking(words)


## Commands that only list or show things: they never cost a heart or a spell.
static func _looking(words: Array) -> bool:
	if words.size() < 2:
		return false
	var w: Array = words.map(func(x): return str(x))
	if w[0] == "git":
		if w[1] in ["status", "log", "help", "diff", "show", "--version", "version", "fetch"]:
			return true
		if w[1] == "remote":
			return w.size() == 2 or w[2] in ["-v", "show", "get-url"]
		if w[1] in ["branch", "tag"]:
			return w.size() == 2 or w.slice(2).all(func(x): return x in ["-a", "-r", "-l", "--list", "-v", "-vv", "--all"])
		if w[1] == "stash":
			return w.size() >= 3 and w[2] in ["list", "show"]
		if w[1] == "worktree":
			return w.size() == 2 or w[2] == "list"
		return false
	if w[0] == "gh":
		return w.size() >= 3 and w[2] in ["list", "view", "status", "checks", "watch"] or w[1] in ["help", "--help", "auth", "repo"]
	return false


func _strike(line: String) -> void:
	if strikes_off or _dead or _done or _free_look(GitRepo.tokenize(line)):
		return
	strikes += 1
	Sfx.buzz(90)
	if Net.coop():
		hud.tag("YOU -1", Pal.WHITE)
		return   # the party's hearts are counted in _update_strikes
	hud.set_lost(strikes)
	if strikes == MAX_STRIKES - 1:
		hud.toast("ONE HEART LEFT", Pal.RED, 1.6)
	if strikes >= MAX_STRIKES:
		_die()


## [level, party epoch, strikes, dead] for the party.
func strike_state() -> Array:
	return [def.id, Net.coop_epoch, strikes, 1 if _dead else 0]


func _update_strikes(delta: float) -> void:
	if Net.coop():
		# Shared party hearts: everyone's misses in this chapter and this try count together.
		var total := strikes
		for id in Net.players:
			var p: Dictionary = Net.players[id]
			var k = p.get("strikes", [])
			if not (k is Array) or k.size() < 3 or int(k[0]) != def.id or int(k[1]) != Net.coop_epoch:
				continue
			var n := int(k[2])
			if n > int(_party_seen.get(id, 0)):
				hud.tag("%s -1" % str(p.get("name", "?")).to_upper(), Net.color_of(id))
			_party_seen[id] = n
			total += n
		hud.set_lost(total)
		if total >= MAX_STRIKES and not _dead and not _done:
			_die()
	elif Net.party_on():
		# Race: say when a rival falls.
		for id in Net.players:
			var p: Dictionary = Net.players[id]
			var down: bool = str(p.get("pose", "")) == "dead" and int(p.get("level", -1)) == def.id
			if down and not _rival_dead.get(id, false):
				hud.toast("%s WAS STRUCK BY BLAME" % str(p.get("name", "?")).to_upper(), Net.color_of(id), 2.0)
			_rival_dead[id] = down
	if not _dead:
		return
	_death_t += delta
	if is_instance_valid(_death):
		hud.dark = _death.dark()
		hud.flash = _death.flash()
		hud.blame = _death.label_alpha()
	if _death_t < BlameDeath.DURATION + 0.4:
		return
	if Net.party_on() and not Net.coop():
		# Race: wait it out, then back at the last waystone with fresh hearts.
		var left := BlameDeath.DURATION + 0.4 + 5.0 - _death_t
		hud.countdown = maxf(left, 0.0)
		if left <= 0.0:
			_revive()
		return
	# Alone or together: the whole chapter rewinds.
	hud.rewinding = true
	if _death_t > BlameDeath.DURATION + 1.2 and not _restart_sent:
		_restart_sent = true
		if Net.coop():
			Net.coop_epoch += 1
		rewound = true
		request_restart.emit()


func _die() -> void:
	_dead = true
	_death_t = 0.0
	if terminal.is_open:
		terminal.close()
	player.stop()
	player.visible = false
	_death = BlameDeath.new()
	_death.position = player.position
	player.get_parent().add_child(_death)
	Sfx.play("thunder")
	Sfx.buzz(250)
	_shake = 0.5
	if Net.coop():
		hud.toast("THE PARTY FALLS TOGETHER.", Pal.RED, 2.4)
	hud.narrate(["Blame lands on line 1: you."])


func _revive() -> void:
	_dead = false
	strikes = 0
	hud.set_lost(0)
	hud.countdown = 0.0
	hud.dark = 0.0
	hud.flash = 0.0
	hud.blame = 0.0
	if is_instance_valid(_death):
		_death.queue_free()
	player.position = _checkpoint
	player.visible = true
	player.stop()
	player.flash()
	fx.burst(_checkpoint + Vector2(0, -8), Pal.YELLOW, 12)
	Sfx.play("appear")
	hud.toast("BACK AT THE WAYSTONE", Pal.GREEN, 1.8)


## Co-op: a friend's spell worked in their world. Cast it here too, so the world stays shared.
func _on_coop_cast(level: int, who: String, line: String) -> void:
	if level != def.id or _done:
		return
	var result := repo.run(line)
	if not result.ok:
		return
	for b in result.builds:
		_apply_build(b)
	_refresh_world(true)
	if not result.builds.is_empty():
		hud.toast(("%s cast %s" % [who, line]).to_upper().substr(0, 44), Pal.TEAL, 2.2)
		Sfx.play("spell")


func _on_friend_said(text: String) -> void:
	hud.toast(text.to_upper().substr(0, 44), Pal.LILAC, 2.6)


## The first time a command works, it is written into the spellbook, with a gold ribbon.
func _maybe_new_spell(line: String) -> void:
	var spell := Spellbook.spell_for(line)
	if spell == "" or not Save.learn(spell):
		return
	get_tree().create_timer(0.9).timeout.connect(func():
		if is_instance_valid(hud):
			hud.toast("NEW SPELL: %s" % spell.to_upper(), Pal.GOLD, 2.2)
			Sfx.play("page"))

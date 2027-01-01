class_name Decor
extends Node2D

## A level's props: the folder sign, the files with their git status, the GitHub address sign,
## the >_ post at the next gap, the local commit chain, and the goal (GitHub's cloud, or the
## local repo vault).

var level: Level
var _time := 0.0
## Companions react to the wizard's spells: "ok" (a cheer and a "!") or "error" (a "?").
var _react := ""
var _react_t := 0.0


func react(kind: String) -> void:
	_react = kind
	_react_t = 1.4


## Name plates sit in front of the ground (the terrain is drawn after this node), so they get a
## layer of their own just above it.
var _plates: Array = []
var _plate_layer: Node2D


## Where the panel helpers draw: this node, or (phones) the pinned-HUD layer above every world piece,
## so lift ropes and rafts never cross the git panel.
var _ci: CanvasItem = self
var _hud_layer: Node2D


func _draw_hud_layer() -> void:
	if level == null or level.repo == null or not Layout.portrait:
		return
	_ci = _hud_layer
	var def := level.def
	if def.has("url_sign"):
		_url_chip(GitRepo.REMOTE_URL)
	_repo_chain(def.repo_chain, level.repo.commits.size(), Pal.ORANGE, "LOCAL" if level.repo.branches.size() <= 1 else level.repo.head)
	_ci = self


func _ready() -> void:
	_hud_layer = Node2D.new()
	_hud_layer.z_index = 40
	_hud_layer.draw.connect(_draw_hud_layer)
	add_child(_hud_layer)
	_plate_layer = Node2D.new()
	_plate_layer.z_index = 2
	_plate_layer.draw.connect(_draw_plates)
	add_child(_plate_layer)


func _draw_plates() -> void:
	for p in _plates:
		var name: String = p[0]
		var tw := PixelFont.width(name)
		var plate := Rect2(p[1] - round(tw * 0.5) - 2, p[2] - 1, tw + 4, 9)
		_plate_layer.draw_rect(plate.grow(1), Color(Pal.INK, 0.5))
		_plate_layer.draw_rect(plate, Color(Color("1c1830"), 0.85))
		PixelFont.draw(_plate_layer, Vector2(plate.position.x + 2, p[2]), name, Pal.LILAC if name == "MIRA" else Pal.SKY_BLUE)
		if p.size() > 3:
			# A waiting friend: the branch they're still on, faded green, just under the name.
			var bw := PixelFont.width(p[3])
			var br := Rect2(p[1] - round(bw * 0.5) - 2, p[2] + 8, bw + 4, 9)
			_plate_layer.draw_rect(br.grow(1), Color(Pal.INK, 0.5))
			_plate_layer.draw_rect(br, Color(Color("102018"), 0.85))
			PixelFont.draw(_plate_layer, Vector2(br.position.x + 2, p[2] + 9), p[3], Color(Pal.GREEN, 0.9))


func _process(delta: float) -> void:
	_time += delta
	_record_trail()
	_tick_talk(delta)
	_react_t = maxf(0.0, _react_t - delta)
	queue_redraw()


func _draw() -> void:
	_last_signs = _signs_now
	_signs_now = []
	var repo := level.repo
	var def := level.def
	_sign(Vector2(6, level.islands()[0].position.y), "~/hello-world")
	if def.has("branch_board") and not _graph_joined():
		_branch_board(def.branch_board)
	for r in def.get("branch_clouds", []):
		_branch_cloud(r)
	if def.has("main_road"):
		_main_road(def.main_road)
	for sg in def.get("signs", []):
		_signpost(sg[0], sg[1])
	if def.has("url_sign"):
		_url_sign(def.url_sign)
	# Docs close together stack their names on two rows so the labels never run into each other.
	var names: Array = def.docs.keys()
	names.sort_custom(func(a, b): return def.docs[a].x < def.docs[b].x)
	# Each name takes the lowest of four rows where it doesn't touch the name before it.
	# Names near a screen edge slide in first, so the rows are packed where they're drawn.
	# A row is also skipped when the name would sit on the folder sign or the >_ waystone.
	var row_end := [-INF, -INF, -INF, -INF]
	var blocks := _label_blocks()
	for f in names:
		var at: Vector2 = def.docs[f]
		var half := PixelFont.width(f.get_file()) * 0.5
		var x := _clamp_to_view(at.x, half + 2, 20)
		_doc_x[f] = x
		var row := -1
		for k in 4:
			if x - half < float(row_end[k]) + 4.0:
				continue
			var r := Rect2(x - half - 2, at.y - 26 - 10.0 * k, half * 2 + 4, 10)
			var hit := false
			for b in blocks:
				if r.intersects(b):
					hit = true
			if not hit:
				row = k
				break
		if row < 0:
			row = 0
			while row < 2 and x - half < float(row_end[row]) + 4.0:
				row += 1
		_doc_lift[f] = 10.0 * row
		row_end[row] = x + half
	for f in def.docs:
		_doc(f, def.docs[f], repo)
	if level.show_terminal_prompt():
		var p := level.player.position + Vector2(0, -56 + round(sin(_time * 3.0) * 2.0))
		var text := "ENTER  >_" if not level.touch_mode else "TAP  >_"
		var w := PixelFont.width(text)
		_slate(Rect2(p - Vector2(w * 0.5 + 4, 3), Vector2(w + 8, 13)))
		draw_rect(Rect2(p + Vector2(-2, 10), Vector2(5, 1)), Color("0d0a14"))
		draw_rect(Rect2(p + Vector2(-1, 11), Vector2(3, 1)), Color("0d0a14"))
		draw_rect(Rect2(p + Vector2(0, 12), Vector2(1, 1)), Color("0d0a14"))
		PixelFont.draw_centered(self, p.x, p.y, text, Pal.GREEN)
	_station_marker()
	if Layout.portrait:
		_hud_layer.queue_redraw()
	else:
		_repo_chain(def.repo_chain, repo.commits.size(), Pal.ORANGE, "LOCAL" if repo.branches.size() <= 1 else repo.head)
	if def.goal_kind == "cloud":
		_cloud(def.cloud, def.goal_x, repo.is_pushed())
	else:
		_vault(level.islands()[def.goal_island], def.goal_x, level.next_step() == "", def.get("vault_label", "LOCAL REPO"))
	_goal_star()
	_followers.clear()
	_plates.clear()
	for f in def.get("friends", []):
		if f.size() > 3 and level.next_step() in f[3]:
			# Gone back to their own spot for these steps (chapter 4: Sam calls from the main road).
			_joined.erase(f[0])
			_away[f[0]] = true
			_friend(f[0], f[1])
		elif f.size() > 2:
			_companion(f[0], f[1], f[2])
		else:
			_friend(f[0], f[1])
	if def.get("guild", false):
		_familiar_spark()


## World rects that floating file names keep off: the folder sign's board and the next >_ waystone
## (with its TYPE HERE arrow when that shows).
func _label_blocks() -> Array:
	var out: Array = []
	var g := level.islands()[0].position.y
	out.append(Rect2(4, g - 46, PixelFont.width("~/hello-world") + 14, 15))
	var next := level.next_station()
	if next >= 0:
		var r: Rect2 = level.stand_rect(next)
		var at := Vector2(r.end.x - 9, r.position.y)
		out.append(Rect2(at.x - 9, at.y - 27, 20, 27))
		if not (level._station_here() >= next or absf(level.player.position.x - at.x) < 40.0):
			out.append(Rect2(at.x - 28, at.y - 54, 58, 27))
	return out


## The main road on the valley floor: a faint dashed line under the gap, showing where the main
## story runs while you're off on a side path.
func _main_road(r: Array) -> void:
	var y: float = r[2]
	var x: float = r[0]
	while x < r[1]:
		draw_rect(Rect2(x, y + 1, 6, 1), Color(Pal.GREEN, 0.35))
		x += 10
	PixelFont.draw_centered(self, (r[0] + r[1]) * 0.5, y + 6, "main", Color(Pal.GREEN, 0.5))


## A wooden signpost: its board centred over the spot.
func _signpost(at: Vector2, text: String) -> void:
	var w := PixelFont.width(text) + 12
	_board_sign(Rect2(round(at.x - w * 0.5), at.y - 46, w, 14), at.y, text)


## One look for every sign: a planked board with a bevel, iron nails and carved letters, standing on
## posts that always sit the same way under it (one in the middle, or one near each end when wide).
var _signs_now: Array[Rect2] = []
var _last_signs: Array[Rect2] = []


## Signs drawn last frame (speech bubbles keep off them).
func _sign_rects() -> Array[Rect2]:
	return _last_signs


func _board_sign(board: Rect2, ground: float, text: String) -> void:
	_signs_now.append(board)
	var posts: Array = [board.position.x + 7, board.end.x - 9] if board.size.x > 56 else [round(board.position.x + board.size.x * 0.5) - 1]
	for px in posts:
		var post := Rect2(px, board.end.y, 3, ground - board.end.y)
		draw_rect(post.grow(1), Pal.INK)
		draw_rect(post, Pal.WOOD_DARK)
		draw_rect(Rect2(post.position, Vector2(1, post.size.y)), Pal.WOOD)
		draw_rect(Rect2(post.position.x, post.position.y, 3, 2), Pal.shade(Pal.WOOD_DARK, 0.3))
		# A tuft of grass at its foot.
		draw_rect(Rect2(px - 2, ground - 2, 1, 2), Pal.LEAF)
		draw_rect(Rect2(px + 4, ground - 3, 1, 3), Pal.MOSS)
	# Drop shadow, ink rim, planks.
	draw_rect(Rect2(board.position + Vector2(1, 2), board.size), Color(Pal.INK, 0.5))
	draw_rect(board.grow(1), Pal.INK)
	draw_rect(board, Pal.WOOD)
	var mid: float = board.position.y + floor(board.size.y * 0.5)
	draw_rect(Rect2(board.position.x, mid, board.size.x, 1), Pal.WOOD_DARK)
	draw_rect(Rect2(board.position.x, board.position.y, board.size.x, 1), Pal.light(Pal.WOOD, 0.3))
	draw_rect(Rect2(board.position.x, mid + 1, board.size.x, 1), Pal.light(Pal.WOOD, 0.12))
	draw_rect(Rect2(board.position.x, board.end.y - 1, board.size.x, 1), Pal.shade(Pal.WOOD, 0.3))
	draw_rect(Rect2(board.end.x - 1, board.position.y, 1, board.size.y), Pal.shade(Pal.WOOD, 0.25))
	# Wood grain streaks, fixed per board.
	var h := int(board.position.x * 7.0 + board.size.x) 
	for i in int(board.size.x / 14.0):
		var gx: float = board.position.x + 4 + posmod(h * (i + 3) * 37, int(board.size.x) - 10)
		var gy: float = board.position.y + (3 if i % 2 == 0 else board.size.y - 4)
		draw_rect(Rect2(gx, gy, 4 + posmod(h + i * 5, 5), 1), Pal.shade(Pal.WOOD, 0.12))
	# Nails.
	for n in [Vector2(board.position.x + 2, board.position.y + 2), Vector2(board.end.x - 3, board.position.y + 2), Vector2(board.position.x + 2, board.end.y - 3), Vector2(board.end.x - 3, board.end.y - 3)]:
		draw_rect(Rect2(n, Vector2(1, 1)), Pal.STONE_LIGHT)
	# Carved letters: a light lip under dark grooves. When the board runs off the edge of the view,
	# the letters slide along it to stay readable, and go once too little of it is left to hold them.
	var tw := PixelFont.width(text)
	var tp := Vector2(round(board.position.x + (board.size.x - tw) * 0.5), board.position.y + round((board.size.y - 7) * 0.5))
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var vl := (inv * Vector2.ZERO).x + 3.0
	var vr := (inv * Vector2(get_viewport_rect().size.x, 0)).x - 3.0
	var room_l := maxf(board.position.x + 3.0, vl)
	var room_r := minf(board.end.x - 3.0, vr)
	if room_r - room_l < tw:
		# Only part of the board is on screen: show the part of the name that fits there (the start
		# when it runs off the right edge, the end off the left) instead of a blank plank.
		var n := int((room_r - room_l + 1.0) / PixelFont.ADVANCE)
		if n < 3:
			return
		text = (text.substr(0, n - 1).strip_edges() + ".") if board.end.x > vr else ("." + text.substr(text.length() - n + 1).strip_edges())
		tw = PixelFont.width(text)
	tp.x = round(clampf(tp.x, room_l, room_r - tw))
	PixelFont.draw(self, tp + Vector2(0, 1), text, Pal.light(Pal.WOOD, 0.35))
	PixelFont.draw(self, tp, text, Pal.SOIL)


## A companion waiting at camp: idle until the level's work is done, then cheering.
func _friend(name: String, x: float) -> void:
	var def := level.def
	var ground := 0.0
	for r in level.islands():
		if x >= r.position.x and x <= r.end.x:
			ground = r.position.y
	var happy := level.next_step() == ""
	var lag := 0.15 if name == "SAM" else 0.0
	var reacting := _react_t > lag
	var pose := "cheer" if (happy or (reacting and _react == "ok")) and int(_time * 3.0 + x) % 2 == 0 else ("idle" if int(_time * 1.5 + x) % 2 == 0 else "idle_b")
	var hop: float = -round(absf(sin(_time * 6.0 + x)) * 3.0) if happy else 0.0
	if reacting and _react == "ok" and _react_t > 0.9:
		hop = -round(sin((1.4 - _react_t) / 0.5 * PI) * 5.0)
	var facing_left := level.player.position.x < x
	if pose.begins_with("idle"):
		# Idle with a blink now and then; Sam blinks out of step with Mira.
		var cyc := fmod(_time + (1.7 if name == "SAM" else 0.0), 3.6)
		pose = "idle2" if cyc < 0.15 else ("idle0" if pose == "idle" else "idle3")
	Sprites.draw_char(self, name, pose, Vector2(x, ground + hop), facing_left)
	var tag_y := ground - 28 + hop - (8.0 if name == "SAM" else 0.0)
	_name_plate(name, x, ground)
	if not reacting and _nearest_friend() == name and absf(level.player.position.x - x) < 44.0 and absf(level.player.position.y - ground) < 40.0:
		_say_line(name, x, minf(tag_y, ground + hop - 36.0) - 4)
	if reacting:
		# A little speech bubble over their head.
		var mark := "!" if _react == "ok" else "?"
		var b := Rect2(x - 4, tag_y - 13, 9, 10)
		draw_rect(b.grow(1), Pal.INK)
		draw_rect(b, Pal.PAPER)
		draw_rect(Rect2(x - 1, b.end.y, 3, 2), Pal.PAPER)
		PixelFont.draw_centered(self, x + 1, b.position.y + 2, mark, Pal.ORANGE if _react == "ok" else Pal.NAVY)
	def = def


## A world x moved inside the camera's view, half_w pixels clear of either edge.
## Only when x itself is no more than reach pixels outside the view.
func _clamp_to_view(x: float, half_w: float, reach: float = INF) -> float:
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var vr := get_viewport_rect().size
	var l := (inv * Vector2.ZERO).x
	var r := (inv * Vector2(vr.x, 0)).x
	if r - l < half_w * 2.0 or x < l - reach or x > r + reach:
		return x
	return clampf(x, l + half_w, r - half_w)


## The star at the house door: faint until every step is done, then bright and bobbing.
func _goal_star() -> void:
	if level.star_taken:
		return
	var g := level.goal_point()
	var ready := level.next_step() == ""
	var tex := Sprites.star()
	var bob := round(sin(_time * 4.0) * 2.0) if ready else 0.0
	var at := g - tex.get_size() * 0.5 + Vector2(0, bob)
	if ready:
		var glow := 0.25 + 0.15 * sin(_time * 5.0)
		draw_rect(Rect2(g - Vector2(7, 7) + Vector2(0, bob), Vector2(14, 14)), Color(Pal.GOLD, glow))
		draw_texture(tex, at)
	else:
		draw_texture(tex, at, Color(1, 1, 1, 0.3))


var _doc_lift := {}
var _doc_x := {}


func _doc(f: String, at: Vector2, repo: GitRepo) -> void:
	var bob: float = round(sin(_time * 2.0 + at.x) * 1.5) - 3.0
	var lift: float = _doc_lift.get(f, 0.0)
	var state: String = repo.files.get(f, "gone")
	if state != "gone":
		# The scroll floats over the ground with a warm arcane glow and a shadow under it.
		var gc := Color("ffb84d") if state in ["modified", "untracked", "conflict"] else Color("38bdf8") if state == "staged" else Color("ffd76a")
		var pulse := 0.6 + 0.4 * sin(_time * 3.0 + at.x)
		var cen := at + Vector2(0, -6 + bob)
		_disc(cen, 9, Color(gc, 0.06 * pulse))
		_disc(cen, 6, Color(gc, 0.1 * pulse))
		_disc(cen, 4, Color(gc, 0.12 * pulse))
		var sw: float = 5.0 - bob * 0.5
		draw_rect(Rect2(at.x - sw, at.y - 1, sw * 2 + 1, 1), Color(0, 0, 0, 0.35))
		# A mote circling it.
		var ang := _time * 2.2 + at.x
		var mp := cen + Vector2(cos(ang) * 8.0, sin(ang) * 4.0)
		draw_rect(Rect2(mp.round(), Vector2.ONE), Color(gc.lightened(0.4), 0.8))
	draw_texture(Sprites.doc(), at + Vector2(-4, -11 + bob))
	var c := Pal.PAPER_SHADE
	var tag := ""
	# Keep the file name readable when the scroll sits right at the screen edge.
	var lx: float = _doc_x.get(f, at.x)
	if state == "gone":
		# Not in this branch's working tree.
		draw_rect(Rect2(at + Vector2(-5, -12 + bob), Vector2(11, 13)), Color(Pal.VOID, 0.7))
		PixelFont.draw_centered(self, lx, at.y - 24 - lift + bob, f.get_file(), Color(Pal.DUSK, 0.5), 1, Pal.INK)
		return
	if repo.initialized:
		match state:
			"modified":
				c = Pal.ORANGE
				tag = "M"
			"conflict":
				c = Pal.RED
				tag = "U"
			"untracked":
				c = Pal.RED
				tag = "?"
			"staged":
				c = Pal.GREEN
				tag = "A"
			"committed":
				c = Pal.SKY_BLUE if repo.is_pushed() else Pal.ORANGE
				tag = "*"
	PixelFont.draw_centered(self, lx, at.y - 24 - lift + bob, f.get_file(), c, 1, Pal.INK)
	if tag != "":
		var tb := Rect2(at + Vector2(4, -15 + bob), Vector2(7, 9))
		draw_rect(tb.grow(1), Pal.INK)
		draw_rect(tb, c.darkened(0.55))
		draw_rect(Rect2(tb.position, Vector2(tb.size.x, 1)), c.darkened(0.2))
		PixelFont.draw(self, tb.position + Vector2(1, 1), tag, c.lightened(0.3))


func _sign(at: Vector2, text: String) -> void:
	if Layout.portrait and _panel_screen.size.x > 0.0:
		# Phones: when the pinned git panel covers the folder sign, only its two posts poked out
		# below the panel. Leave the sign out while it's under there.
		var inv := get_viewport().get_canvas_transform().affine_inverse()
		var pr := Rect2(inv * _panel_screen.position, Vector2.ZERO).expand(inv * _panel_screen.end)
		var board := Rect2(at.x - 2, at.y - 46, PixelFont.width(text) + 12, 14)
		if pr.intersects(board) and board.intersection(pr).get_area() > board.get_area() * 0.4:
			return
	_board_sign(Rect2(at.x - 2, at.y - 46, PixelFont.width(text) + 12, 14), at.y, text)


## A hanging board with the GitHub repository's address, so the player can read and copy it.
func _url_sign(at: Vector2) -> void:
	var url := GitRepo.REMOTE_URL
	if Layout.portrait:
		return   # the pinned-HUD layer draws the one-line chip
	# On an upright phone the address is wider than the view: it hangs on two lines.
	var rows: Array = [url]
	if Layout.portrait and url.contains(".com/"):
		var cut := url.find(".com/") + 5
		rows = [url.substr(0, cut), url.substr(cut)]
	var w := 0.0
	for r in rows:
		w = maxf(w, PixelFont.width(r))
	w = maxf(w, PixelFont.width("YOUR GITHUB REPO")) + 12
	var board := Rect2(at.x, at.y, w, 16 + rows.size() * 10)
	# The hanging sign slides along its ropes so the whole address stays readable.
	board.position.x = round(_clamp_to_view(at.x + w * 0.5, w * 0.5 + 3, w) - w * 0.5)
	if Layout.portrait and _panel_screen.size.x > 0.0:
		# Out from under the git panel pinned at the top left of a phone screen: beside it when the
		# view has room, else hung lower.
		var inv := get_viewport().get_canvas_transform().affine_inverse()
		var pr := Rect2(inv * _panel_screen.position, Vector2.ZERO).expand(inv * _panel_screen.end).grow(3)
		if board.intersects(pr):
			var view_r := (inv * Vector2(get_viewport_rect().size.x - 3, 0)).x
			if pr.end.x + board.size.x <= view_r:
				board.position.x = pr.end.x
			else:
				board.position.y = pr.end.y
	board.position.x += round(sin(_time * 1.3) * 1.0)
	for x in [board.position.x + 10, board.end.x - 10]:
		draw_rect(Rect2(x, board.position.y - 40, 1, 40), Pal.STONE_LIGHT)
	_slate(board)
	PixelFont.draw(self, board.position + Vector2(6, 3), "YOUR GITHUB REPO", Pal.LILAC)
	for i in rows.size():
		PixelFont.draw(self, board.position + Vector2(6, 14 + i * 10), rows[i], Pal.WHITE)


## On an upright phone the address is a one-line chip under the git panel, pinned to the screen,
## instead of a big board over the scene. It shows only until the repo knows its GitHub address
## (remote added or cloned): after that the terminal has it and the chip would just be clutter.
func _url_chip(url: String) -> void:
	if level.repo.remotes.has("origin"):
		return
	var vw := get_viewport_rect().size.x
	var tag := "REPO"
	var room := vw - 8.0 - 12.0 - PixelFont.width_p(tag) - 6.0
	if PixelFont.width_p(url) > room:
		url = url.trim_prefix("https://")
	var w := 12.0 + PixelFont.width_p(tag) + 6.0 + PixelFont.width_p(url)
	var top := (_panel_screen.end.y + 4.0) if _panel_screen.size.x > 0.0 else 50.0
	var r := Rect2(4, round(top), w, 13)
	_ci.draw_set_transform_matrix(get_global_transform().affine_inverse() * get_viewport().get_canvas_transform().affine_inverse())
	_slate(r)
	PixelFont.draw_p(_ci, r.position + Vector2(6, 3), tag, Pal.LILAC)
	PixelFont.draw_p(_ci, r.position + Vector2(12 + PixelFont.width_p(tag), 3), url, Pal.WHITE)
	_ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## When a post needs more than one spell, a row of rune pips over the stone shows how many and which
## are done: filled for cast, a pulsing ring for the one to cast now, dim for the ones after.
func _step_pips(station: int, at: Vector2, _arrow_up: bool) -> void:
	var steps: Array = level.station_steps(station)
	if steps.size() < 2:
		return
	# A small column of rune pips hanging just right of the stone, over the gap (always clear air):
	# top to bottom in casting order.
	var n := steps.size()
	var x0: float = round(at.x + 11)
	var y0: float = at.y - 25
	draw_rect(Rect2(x0 - 2, y0 - 2, 9, n * 7 + 3), Color(Pal.INK, 0.75))
	draw_rect(Rect2(x0 - 2, y0 - 2, 9, 1), Pal.shade(Pal.GOLD, 0.2))
	var current := true
	for i in n:
		var done: bool = steps[i][1]
		var p := Rect2(x0, y0 + i * 7, 5, 5)
		if done:
			draw_rect(p, Pal.GREEN)
			draw_rect(Rect2(p.position, Vector2(5, 1)), Pal.light(Pal.GREEN, 0.4))
		elif current:
			current = false
			var a := 0.55 + 0.45 * sin(_time * 5.0)
			draw_rect(p, Pal.DARK)
			draw_rect(Rect2(p.position, Vector2(5, 1)), Color(Pal.YELLOW, a))
			draw_rect(Rect2(p.position.x, p.end.y - 1, 5, 1), Color(Pal.YELLOW, a))
			draw_rect(Rect2(p.position, Vector2(1, 5)), Color(Pal.YELLOW, a))
			draw_rect(Rect2(p.end.x - 1, p.position.y, 1, 5), Color(Pal.YELLOW, a))
		else:
			draw_rect(p, Pal.STONE_HI)


## The >_ post: a weathered rune headstone. An arched slab with a carved border on a stone footing,
## moss at its foot, a crack, and the >_ rune cut into its face, glowing green from inside.
func _tombstone(at: Vector2, pulse: float) -> void:
	# A carved waystone: a standing stone with a chipped, uneven top, runes cut down its edges that
	# glow with the spell, a sunken panel holding the >_ sigil, and a cairn of stones at its foot.
	var x: float = roundf(at.x)
	var g := at.y
	var top := g - 25
	# Half-widths left and right for each row, top to bottom: a slightly lopsided menhir.
	var rows := [[2, 3], [4, 5], [5, 6], [6, 7], [7, 7], [7, 8], [7, 8]]
	var h := 22
	var lit := Color("767080")
	var face := Color("5a5462")
	var shade := Color("3c3846")
	var deep := Color("2a2632")
	for row in h:
		var hw: Array = rows[row] if row < rows.size() else [7, 8]
		var l: float = x - hw[0]
		var r: float = x + hw[1]
		var y := top + row
		draw_rect(Rect2(l - 1, y - (1 if row == 0 else 0), r - l + 3, 1 + (1 if row == 0 else 0)), Pal.INK)
		draw_rect(Rect2(l, y, r - l + 1, 1), face)
		draw_rect(Rect2(l, y, 2, 1), lit)
		draw_rect(Rect2(r - 2, y, 3, 1), shade)
	# Strata lines across the stone.
	for sy in [top + 4, top + 19]:
		draw_rect(Rect2(x - 5, sy, 4, 1), shade)
		draw_rect(Rect2(x + 2, sy + 1, 4, 1), shade)
	# Sunken panel with the sigil.
	var panel := Rect2(x - 4, top + 6, 9, 9)
	draw_rect(panel, deep)
	draw_rect(Rect2(panel.position.x, panel.end.y, panel.size.x, 1), lit)
	draw_rect(Rect2(panel.end.x, panel.position.y, 1, panel.size.y), lit)
	var rune := Color(Pal.GREEN, 0.75 + 0.25 * pulse)
	draw_rect(panel.grow(2), Color(Pal.GREEN, 0.06 + 0.06 * pulse))
	var cx := panel.position.x + 1
	var cy := panel.position.y + 1
	for i in 3:
		draw_rect(Rect2(cx + i, cy + i, 1, 1), rune)
		draw_rect(Rect2(cx + i, cy + 4 - i, 1, 1), rune)
	if int(_time * 2.0) % 2 == 0:
		draw_rect(Rect2(cx + 4, cy + 5, 3, 1), rune)
	# Runes carved down both edges, lighting one after another.
	var glyphs := [[0, 0, 1, 3], [0, 1, 2, 1], [1, 0, 1, 2], [0, 2, 2, 1]]
	for i in 4:
		var on := fposmod(_time * 1.5 - i * 0.35, 4.0) < 1.2
		var gc := Color(Pal.GREEN, 0.4 + 0.5 * pulse) if on else deep
		var gl: Array = glyphs[i]
		draw_rect(Rect2(x - 6 + gl[0], top + 6 + i * 4 + gl[1], gl[2], gl[3]), gc)
		draw_rect(Rect2(x + 6 - gl[0], top + 6 + i * 4 + gl[1], gl[2], gl[3]), gc)
	# Chips and a crack.
	draw_rect(Rect2(x + 5, top + 2, 1, 2), Pal.INK)
	draw_rect(Rect2(x + 4, top + 4, 1, 2), Pal.INK)
	draw_rect(Rect2(x - 3, top + 1, 1, 1), lit)
	# Cairn: three rough stones at the foot, one with a small green crystal.
	var cairn := [[x - 10, 4, 3], [x + 8, 4, 3], [x - 7, 3, 2]]
	for c in cairn:
		var cr := Rect2(c[0], g - c[2], c[1], c[2])
		draw_rect(cr.grow(1), Pal.INK)
		draw_rect(cr, Color("4c4656"))
		draw_rect(Rect2(cr.position, Vector2(cr.size.x, 1)), Color("6a6478"))
	draw_rect(Rect2(x + 9, g - 6, 1, 3), Color(Pal.GREEN, 0.6 + 0.4 * pulse))
	draw_rect(Rect2(x + 10, g - 5, 1, 2), Color(Pal.GREEN.darkened(0.3), 0.8))
	draw_rect(Rect2(x - 8, g - 3, 17, 3), Color("3a3442"))
	draw_rect(Rect2(x - 8, g - 3, 17, 1), Color("4c4656"))
	# Moss and grass.
	draw_rect(Rect2(x - 7, g - 5, 3, 2), Pal.MOSS_DARK)
	draw_rect(Rect2(x - 7, g - 7, 2, 2), Pal.MOSS)
	draw_rect(Rect2(x + 5, top + 1, 2, 1), Pal.MOSS)
	draw_rect(Rect2(x - 11, g - 4, 1, 4), Pal.LEAF)
	draw_rect(Rect2(x + 12, g - 3, 1, 3), Pal.MOSS)


## (Unused since P preferred the tombstone.) A carved wooden lectern on a stone plinth with the spell book lying open on it,
## its pages glowing with a ">_" rune. Words typed here become spells.
func _lectern(at: Vector2, pulse: float) -> void:
	var x := at.x
	var g := at.y
	# Plinth.
	var plinth := Rect2(x - 7, g - 4, 15, 4)
	draw_rect(plinth.grow(1), Pal.INK)
	draw_rect(plinth, Pal.STONE_HI)
	draw_rect(Rect2(plinth.position, Vector2(plinth.size.x, 1)), Pal.STONE_TOP)
	draw_rect(Rect2(plinth.position.x + 1, plinth.end.y - 1, 4, 1), Pal.MOSS_DARK)
	# Carved pillar with a ring.
	var col := Rect2(x - 2, g - 16, 5, 12)
	draw_rect(col.grow(1), Pal.INK)
	draw_rect(col, Pal.WOOD_DARK)
	draw_rect(Rect2(col.position, Vector2(2, col.size.y)), Pal.WOOD)
	draw_rect(Rect2(col.position.x - 1, col.position.y + 5, 7, 2), Pal.INK)
	draw_rect(Rect2(col.position.x - 1, col.position.y + 5, 7, 1), Pal.GOLD)
	# Slanted desk: a wide wedge, higher at the back.
	for i in 4:
		var row := Rect2(x - 10 + i, g - 18 - i, 21 - i, 1)
		draw_rect(row.grow_individual(1, 0, 1, 0), Pal.INK)
		draw_rect(row, Pal.WOOD if i < 3 else Pal.light(Pal.WOOD, 0.25))
	draw_rect(Rect2(x - 11, g - 17, 23, 1), Pal.INK)
	# The open book: two pages with a spine, lying on the desk.
	var book := Rect2(x - 9, g - 27, 19, 7)
	draw_rect(Rect2(book.position.x - 1, book.end.y, book.size.x + 2, 1), Pal.RUST)
	draw_rect(book.grow(1), Pal.INK)
	draw_rect(book, Pal.PAPER)
	draw_rect(Rect2(book.position.x, book.position.y, book.size.x, 1), Color("fff3d6"))
	draw_rect(Rect2(x, book.position.y, 1, book.size.y), Pal.PAPER_SHADE.darkened(0.25))
	draw_rect(Rect2(book.position.x, book.end.y - 1, book.size.x, 1), Pal.PAPER_SHADE)
	# Faint lines on the left page, the glowing rune on the right.
	for ly in [2, 4]:
		draw_rect(Rect2(book.position.x + 2, book.position.y + ly, 6, 1), Color("c9b48a"))
	var rune := Color(Pal.GREEN, 0.7 + 0.3 * pulse)
	var rx := x + 2
	var ry := book.position.y + 1
	draw_rect(Rect2(rx, ry, 1, 1), rune)
	draw_rect(Rect2(rx + 1, ry + 1, 1, 1), rune)
	draw_rect(Rect2(rx + 2, ry + 2, 1, 1), rune)
	draw_rect(Rect2(rx + 1, ry + 3, 1, 1), rune)
	draw_rect(Rect2(rx, ry + 4, 1, 1), rune)
	if int(_time * 2.0) % 2 == 0:
		draw_rect(Rect2(rx + 4, ry + 4, 3, 1), rune)
	# Light spilling up off the page.
	draw_rect(Rect2(x - 7, book.position.y - 3, 15, 3), Color(Pal.GREEN, 0.07 + 0.08 * pulse))
	draw_rect(Rect2(x - 4, book.position.y - 6, 9, 3), Color(Pal.GREEN, 0.04 + 0.05 * pulse))


## A little terminal post at the edge of the gap the next command builds, with a glowing screen,
## and a bouncing arrow over it while the player still has to walk there.
func _station_marker() -> void:
	var next := level.next_station()
	if next < 0:
		return
	var r: Rect2 = level.stand_rect(next)
	var at := Vector2(r.end.x - 9, r.position.y)
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	# A summoning ring on the ground, its runes turning slowly.
	for i in 14:
		var a := _time * 0.8 + TAU * float(i) / 14.0
		var p := Vector2(at.x + 0.5 + cos(a) * 15.0, at.y - 4.0 + sin(a) * 3.0)
		var front := sin(a) > 0.0
		draw_rect(Rect2(p.round(), Vector2(1 if i % 2 else 2, 1)), Color(Pal.GREEN, (0.75 if front else 0.3) * (0.6 + 0.4 * pulse)))
	_tombstone(at, pulse)
	_step_pips(next, at, not (level._station_here() >= next or absf(level.player.position.x - at.x) < 40.0))
	var screen := Rect2(at.x - 8, at.y - 26, 18, 13)
	# Motes of light rising off it.
	for i in 3:
		var k := fposmod(_time * 0.6 + i * 0.33, 1.0)
		draw_rect(Rect2(at.x - 5 + i * 5, at.y - 24 - k * 16, 1, 1), Color(Pal.GREEN, 1.0 - k))
	if level._station_here() >= next or absf(level.player.position.x - at.x) < 40.0:
		return
	var bob := round(absf(sin(_time * 4.0)) * -4.0)
	var tip := Vector2(at.x + 1, screen.position.y - 4 + bob)
	for i in 4:
		draw_rect(Rect2(tip.x - i - 1, tip.y - i - 1, i * 2 + 3, 1), Pal.INK)
	for i in 3:
		draw_rect(Rect2(tip.x - i, tip.y - i - 1, i * 2 + 1, 1), Pal.GREEN)
	draw_rect(Rect2(tip.x - 2, tip.y - 9, 5, 5), Pal.INK)
	draw_rect(Rect2(tip.x - 1, tip.y - 9, 3, 5), Pal.GREEN)
	PixelFont.draw_centered(self, tip.x, tip.y - 20, "TYPE HERE", Pal.GREEN, 1, Pal.INK)


## A framed slate panel with a copper border and corner studs, shared by the world's git boards.
func _slate(r: Rect2) -> void:
	r.position = r.position.round()
	_ci.draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(Pal.INK, 0.6))
	_ci.draw_rect(r.grow(1), Color("0d0a14"))
	_ci.draw_rect(r, Color("1c1830", 0.9))
	_ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color("c9a25a"))
	_ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color("6a4a2a"))
	_ci.draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), Color("8a6a3a"))
	_ci.draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), Color("6a4a2a"))
	for c in [r.position, Vector2(r.end.x - 2, r.position.y), Vector2(r.position.x, r.end.y - 2), r.end - Vector2(2, 2)]:
		_ci.draw_rect(Rect2(c, Vector2(2, 2)), Color("e0b15a"))


## The branch board sits right next to the commit chain in some chapters: then both share one panel.
func _graph_joined() -> bool:
	var def := level.def
	# One git panel everywhere: a separate branch board far from the commits read as two HUDs.
	return def.has("branch_board")


## The commit graph: round commit nodes on a line in the branch's colour, a glowing HEAD badge on
## the newest one (with a dot when there is unsaved work), and, where the chapter has branches,
## the branch list beside it in the same panel.
var _panel_top := 0.0
## Where the pinned phone panel was drawn on screen last frame (so the GitHub sign can dodge it).
var _panel_screen := Rect2()
## Desktop: where the world git panel was drawn last frame (bubbles keep off it).
var _panel_world := Rect2()


func _repo_chain(at: Vector2, count: int, color: Color, label: String) -> void:
	var repo := level.repo
	var on_main := repo.head == GitRepo.BRANCH or repo.branches.size() <= 1
	var line_col := Color("4ade80") if on_main else Color("ffb84d")
	var names: Array = repo.branches.keys() if _graph_joined() else []
	var list_w := 0.0
	for n in names:
		list_w = maxf(list_w, PixelFont.width("* " + str(n)))
	if not names.is_empty():
		list_w = maxf(list_w, PixelFont.width("BRANCHES")) + 10.0
	var rows := 1 + names.size() + (1 if repo.merging() and not names.is_empty() else 0)
	var gw := maxf(54.0, PixelFont.width(label) + 8.0)
	var h := maxf(14.0 + 3 * 13.0, 14.0 + rows * 9.0)
	# On an upright phone the view is narrow: the branch list goes under the commits instead.
	# On a phone it is always that one compact row, so an early chapter's panel isn't mostly empty.
	var stacked: bool = Layout.portrait or bool(level.def.get("compact_panel", false))
	var panel := Rect2(at.x - 10, at.y - 6, gw + list_w, h)
	if stacked:
		# One row of commits beside the label, then the branch list.
		var row_w := PixelFont.width(label) + 8.0 + 3 * 12.0 + PixelFont.width("HEAD") + 16.0
		panel = Rect2(at.x - 10, at.y - 10, maxf(row_w, list_w + 6.0), 16.0 + rows * 9.0 + 6.0)
		if names.is_empty():
			panel.size.y = 15.0
	# Later chapters keep more than branches: tags, what's live, worktree rooms. One line for them.
	var extra := _repo_extras(repo)
	if extra != "":
		panel.size.x = maxf(panel.size.x, PixelFont.width(extra) + 10.0)
		panel.size.y += 10.0
	if level.def.get("compact_panel", false) and not Layout.portrait:
		# Anchored by its right end, so a long extras row grows back over the gap, not into the house.
		panel.position = Vector2(round(at.x - panel.size.x), round(at.y - panel.size.y))
	if not Layout.portrait and level.terminal.is_open:
		# Desktop with the scroll open: the world shrinks to a strip and the panel would sit on the
		# hero. The scroll's own header and the status panel say the same, so it steps aside.
		_ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	if not Layout.portrait:
		# Desktop: when the camera drops (the terminal opens) the panel slid up under the hearts and
		# the narrator, cut off at the top. Keep it below that band and inside the view's sides.
		var inv := get_viewport().get_canvas_transform().affine_inverse()
		var vtop := (inv * Vector2(0, maxf(24.0, level.hud._say_bottom + 4.0))).y
		var vl := (inv * Vector2(4, 0)).x
		var vr := (inv * Vector2(get_viewport_rect().size.x - 4, 0)).x
		if panel.end.x > vl and panel.position.x < vr:
			panel.position.y = maxf(panel.position.y, round(vtop))
			if panel.position.x < vl and panel.end.x > vl + panel.size.x * 0.5:
				panel.position.x = round(vl)
	_panel_world = panel if not Layout.portrait else Rect2()
	if Layout.portrait:
		# On an upright phone the panel is pinned to the screen, top left under the narrator's lines
		# (two or three, with the quest pill), at the screen's own pixel size: it never slides half
		# off the narrow view, never grows with the zoom, and never sits on a house or a friend.
		var want := maxf(50.0, level.hud._say_bottom + 5.0)
		_panel_top = want if _panel_top == 0.0 or want > _panel_top else lerpf(_panel_top, want, 0.05)
		panel.position = Vector2(4, round(_panel_top))
		_panel_screen = panel
		_ci.draw_set_transform_matrix(get_global_transform().affine_inverse() * get_viewport().get_canvas_transform().affine_inverse())
	_slate(panel)
	PixelFont.draw(_ci, panel.position + Vector2(5, 3), label, line_col)
	var dirty := false
	for f in repo.files:
		if str(repo.files[f]) != "committed":
			dirty = true
	var nx := panel.position.x + 9
	var head_i := clampi(count - 1, 0, 2)
	for i in 3:
		var p := Vector2(nx, panel.position.y + 18 + i * 12)
		if stacked:
			p = Vector2(panel.position.x + PixelFont.width(label) + 13 + i * 12, panel.position.y + 7)
			if i < 2:
				_ci.draw_rect(Rect2(p.x + 3, p.y, 9, 1), line_col if i + 1 < count else Color(line_col, 0.25))
		elif i < 2:
			_ci.draw_rect(Rect2(p.x - 0.0, p.y + 3, 1, 9), line_col if i + 1 < count else Color(line_col, 0.25))
		_disc(p, 4, Color("0d0a14"))
		if i < count:
			_disc(p, 3, line_col.darkened(0.25))
			_disc(p, 2, line_col)
			_ci.draw_rect(Rect2(p.x - 1, p.y - 2, 1, 1), Color(1, 1, 1, 0.7))
		else:
			_disc(p, 3, Color("3a3456"))
			_disc(p, 2, Color("1c1830"))
		if i == head_i and repo.initialized:
			var pulse := 0.5 + 0.5 * sin(_time * 3.0)
			var b := Rect2(p.x + 7, p.y - 4, PixelFont.width("HEAD") + 4, 9)
			if stacked:
				b.position.x = panel.position.x + PixelFont.width(label) + 13 + 2 * 12 + 7
			_ci.draw_rect(b.grow(1), Color(Color("38bdf8"), 0.25 + 0.2 * pulse))
			_ci.draw_rect(b, Color("0e3a52"))
			PixelFont.draw(_ci, b.position + Vector2(2, 1), "HEAD", Color("bdeeff"))
			if dirty:
				_disc(Vector2(b.end.x + 4, p.y), 2, Color("ffb84d"))
	if not names.is_empty():
		var lx := panel.position.x + gw
		var ly := panel.position.y + 3
		if stacked:
			lx = panel.position.x + 5
			ly = panel.position.y + 17
			_ci.draw_rect(Rect2(panel.position.x + 3, ly - 3, panel.size.x - 6, 1), Color("3a3456"))
		else:
			_ci.draw_rect(Rect2(lx - 4, panel.position.y + 3, 1, panel.size.y - 6), Color("3a3456"))
		PixelFont.draw(_ci, Vector2(lx, ly), "BRANCHES", Pal.DUSK)
		var y := ly + 10
		for n in names:
			var cur: bool = n == repo.head
			var nc := (Color("4ade80") if str(n) == GitRepo.BRANCH else Color("ffb84d")) if cur else Pal.PAPER_SHADE
			PixelFont.draw(_ci, Vector2(lx, y), ("* " if cur else "  ") + str(n), nc)
			y += 9
		if repo.merging():
			PixelFont.draw(_ci, Vector2(lx, y), "MERGING", Pal.RED)
	if extra != "":
		var ey := panel.end.y - 10.0
		_ci.draw_rect(Rect2(panel.position.x + 3, ey - 2, panel.size.x - 6, 1), Color("3a3456"))
		PixelFont.draw(_ci, Vector2(panel.position.x + 5, ey), extra, Color("ffd76a"))
	_ci.draw_set_transform_matrix(Transform2D.IDENTITY)


func _repo_extras(repo: GitRepo) -> String:
	var bits: Array = []
	if not repo.tags.is_empty():
		var t: Array = repo.tags.keys()
		bits.append("TAG " + str(t[t.size() - 1]) + (" +%d" % (t.size() - 1) if t.size() > 1 else ""))
	if repo.deployed != "":
		bits.append("LIVE " + repo.deployed)
	if repo.staging != "":
		bits.append("STAGING " + repo.staging)
	if not repo.worktrees.is_empty():
		bits.append("ROOMS %d" % repo.worktrees.size())
	if repo.minutes_cap > 0:
		bits.append("MINUTES %d/%d" % [repo.minutes_used, repo.minutes_cap])
	return "  ".join(bits)


## Level 1's goal: a stone vault for the local repository, lit once a commit is saved.
func _vault(island: Rect2, goal_x: float, saved: bool, title: String) -> void:
	var base := island.position.y
	var cx := goal_x + 22.0
	var body := Rect2(cx - 32, base - 32, 64, 32)
	var wood_d := Color("2e1f16")
	var wood := Color("4a3224")
	var wood_l := Color("6b4a32")
	var plaster := Color("5a5060")
	var plaster_l := Color("6c6274")
	# Halls, vaults and the realm are built of stone with a turret, so the goal matches its name.
	var stone := title.contains("HALL") or title.contains("VAULT") or title.contains("REALM")
	if stone:
		plaster = Color("4a4e64")
		plaster_l = Color("5e6278")
		wood_d = Color("2a2c3a")
		wood = Color("3e4054")
	var warm := Color("ffb84d")
	if stone:
		_turret(Rect2(body.position.x - 13, base - 46, 12, 46), saved)
	var glow := 0.75 + 0.25 * sin(_time * 7.0) * sin(_time * 3.1)
	# A warm pool of light on the ground once the tale is sealed.
	if saved:
		for i in 4:
			var w := 70.0 - i * 14.0
			draw_rect(Rect2(cx - w * 0.5, base - 1, w, 2), Color(warm, 0.08 + i * 0.03))
	# Walls: lime plaster in a dark timber frame.
	draw_rect(body.grow(1), Pal.INK)
	draw_rect(body, plaster)
	for y in range(int(body.position.y) + 2, int(body.end.y) - 6, 4):
		for x in range(int(body.position.x) + 2 + (y % 8), int(body.end.x) - 2, 9):
			draw_rect(Rect2(x, y, 2, 1), plaster_l)
	for x in [body.position.x, body.position.x + 15, body.end.x - 18, body.end.x - 3]:
		draw_rect(Rect2(x, body.position.y, 3, body.size.y), wood_d)
		draw_rect(Rect2(x, body.position.y, 1, body.size.y), wood)
	draw_rect(Rect2(body.position.x, body.position.y, body.size.x, 3), wood_d)
	draw_rect(Rect2(body.position.x, body.position.y + 13, body.size.x, 2), wood_d)
	draw_rect(Rect2(body.position.x, body.position.y + 13, body.size.x, 1), wood)
	# Cross braces in the side panels.
	for side in [[body.position.x + 3, 12.0], [body.end.x - 15, 12.0]]:
		for i in 10:
			var bx: float = side[0] + i * 1.2
			draw_rect(Rect2(round(bx), body.position.y + 3 + i, 2, 1), wood_d)
			draw_rect(Rect2(round(side[0] + side[1] - i * 1.2 - 2), body.position.y + 3 + i, 2, 1), wood_d)
	# Stone footing.
	var foot := Rect2(body.position.x - 2, body.end.y - 5, body.size.x + 4, 5)
	draw_rect(foot.grow(1), Pal.INK)
	draw_rect(foot, Color("3a3442"))
	for i in 9:
		var sx := foot.position.x + 1 + i * 7 + (i % 2) * 2
		draw_rect(Rect2(sx, foot.position.y + 1 + (i % 2), 5, 2), Color("4c4656"))
		draw_rect(Rect2(sx + 5, foot.position.y, 1, 5), Color("26222e"))
	# Windows with shutters and a flower box; lit gold once saved.
	for wx in [body.position.x + 4, body.end.x - 14]:
		var win := Rect2(wx, body.position.y + 17, 10, 9)
		draw_rect(win.grow(1), Pal.INK)
		var lit := Color(warm, 0.55 + 0.35 * glow) if saved else Color("1c2236")
		draw_rect(win, lit)
		draw_rect(Rect2(win.position.x + 4, win.position.y, 1, win.size.y), wood_d)
		draw_rect(Rect2(win.position.x, win.position.y + 4, win.size.x, 1), wood_d)
		if not saved:
			draw_rect(Rect2(win.position.x + 1, win.position.y + 1, 2, 1), Color("3a4466"))
		draw_rect(Rect2(win.position.x - 3, win.position.y - 1, 2, win.size.y + 2), wood)
		draw_rect(Rect2(win.end.x + 1, win.position.y - 1, 2, win.size.y + 2), wood)
		var box := Rect2(win.position.x - 1, win.end.y + 1, win.size.x + 2, 2)
		draw_rect(box, wood_d)
		for f in 4:
			draw_rect(Rect2(box.position.x + 1 + f * 3, box.position.y - 1, 1, 1), [Color("e24a6a"), Pal.YELLOW, Color("c9b6ff"), Color("e24a6a")][f])
			draw_rect(Rect2(box.position.x + 2 + f * 3, box.position.y - 1, 1, 1), Pal.LEAF)
	# The arched door, swung open on a gold-lit room with the chest once the tale is sealed.
	var door := Rect2(cx - 8, body.end.y - 19, 16, 19)
	draw_rect(Rect2(door.position.x - 2, door.position.y - 2, door.size.x + 4, door.size.y + 2), Color("3a3442"))
	draw_rect(Rect2(door.position.x - 1, door.position.y - 3, door.size.x + 2, 1), Color("3a3442"))
	draw_rect(door.grow(1), Pal.INK)
	draw_rect(Rect2(door.position.x + 2, door.position.y - 2, door.size.x - 4, 1), Pal.INK)
	draw_rect(Rect2(door.position.x + 1, door.position.y - 1, door.size.x - 2, 1), Pal.VOID)
	draw_rect(door, Color("120c0a"))
	if saved:
		draw_rect(door, Color(warm, 0.22 + 0.12 * glow))
		draw_rect(Rect2(door.position.x, door.end.y - 3, door.size.x, 3), Color(warm, 0.3))
	# Chest: iron bands, gold lock; the lid lifts and gold light spills out once saved.
	var chest := Rect2(cx - 6, door.end.y - 8, 12, 8)
	if saved:
		_disc(Vector2(cx, chest.position.y - 2), 5, Color(Pal.GOLD, 0.25 * glow))
		var lid := Rect2(chest.position.x, chest.position.y - 5, 12, 3)
		draw_rect(lid.grow(1), Pal.INK)
		draw_rect(lid, wood_l)
		draw_rect(Rect2(chest.position.x + 1, chest.position.y - 1, 10, 1), Pal.YELLOW)
	else:
		var lid := Rect2(chest.position.x, chest.position.y - 3, 12, 3)
		draw_rect(lid.grow(1), Pal.INK)
		draw_rect(lid, wood_l)
		draw_rect(Rect2(lid.position.x, lid.position.y, 12, 1), Color("8a6444"))
	draw_rect(chest.grow(1), Pal.INK)
	draw_rect(chest, Color("7a5234"))
	draw_rect(Rect2(chest.position.x, chest.end.y - 2, 12, 2), Color("5a3a24"))
	for bx in [chest.position.x + 2, chest.end.x - 3]:
		draw_rect(Rect2(bx, chest.position.y - (4 if saved else 3), 1, chest.size.y + (4 if saved else 3)), Color("8a8a9a"))
	draw_rect(Rect2(cx - 1, chest.position.y + 1, 2, 3), Pal.GOLD if saved else Color("8a7a5a"))
	# The door leaf, folded open against the wall when saved, else shut with planks and iron hinges.
	if saved:
		var leaf := Rect2(door.position.x - 6, door.position.y + 1, 5, door.size.y - 1)
		draw_rect(leaf.grow(1), Pal.INK)
		draw_rect(leaf, wood)
		draw_rect(Rect2(leaf.position.x + 2, leaf.position.y, 1, leaf.size.y), wood_d)
	else:
		draw_rect(Rect2(door.position.x + 1, door.position.y, door.size.x - 2, door.size.y), wood)
		for px in range(int(door.position.x) + 4, int(door.end.x) - 1, 4):
			draw_rect(Rect2(px, door.position.y, 1, door.size.y), wood_d)
		for hy in [door.position.y + 4, door.end.y - 6]:
			draw_rect(Rect2(door.position.x + 1, hy, 8, 2), Color("2a2a34"))
			draw_rect(Rect2(door.position.x + 1, hy, 8, 1), Color("6a6a7a"))
		draw_rect(Rect2(door.end.x - 4, door.position.y + 10, 2, 2), Pal.GOLD)
	# A lantern on an iron bracket beside the door, swaying a little, its light breathing.
	var arm := Vector2(door.end.x + 4, door.position.y - 1)
	draw_rect(Rect2(arm.x - 1, arm.y, 6, 1), Color("2a2a34"))
	var sway := round(sin(_time * 1.7) * 1.0)
	var lp := Vector2(arm.x + 4 + sway, arm.y + 4)
	draw_rect(Rect2(arm.x + 4, arm.y, 1, 3), Color("2a2a34"))
	_disc(lp + Vector2(0, 3), 7, Color(warm, 0.06 * glow))
	_disc(lp + Vector2(0, 3), 4, Color(warm, 0.12 * glow))
	draw_rect(Rect2(lp.x - 2, lp.y, 5, 7).grow(1), Pal.INK)
	draw_rect(Rect2(lp.x - 2, lp.y, 5, 7), Color("2a2a34"))
	draw_rect(Rect2(lp.x - 1, lp.y + 1, 3, 5), Color(Color("ffd76a"), 0.7 + 0.3 * glow))
	draw_rect(Rect2(lp.x - 1, lp.y - 1, 3, 1), Color("2a2a34"))
	# Steep shingled roof with overhanging eaves, a ridge cap and a patch of moss.
	var eave_y := body.position.y
	var rise := 24
	for i in rise:
		var half := 38.0 - i * (36.0 / rise)
		var y := eave_y - 1 - i
		var row := i / 3
		var col := Color("6a2f28") if row % 2 == 0 else Color("7a382c")
		draw_rect(Rect2(round(cx - half) - 1, y, round(half * 2) + 2, 1), Pal.INK)
		draw_rect(Rect2(round(cx - half), y, round(half * 2), 1), col)
		if i % 3 == 0:
			draw_rect(Rect2(round(cx - half), y, round(half * 2), 1), Color("4a1f1c"))
			for nx in range(int(cx - half) + 2 + (row % 2) * 3, int(cx + half) - 1, 6):
				draw_rect(Rect2(nx, y - 2, 1, 2), Color("4a1f1c"))
		elif i % 3 == 2:
			draw_rect(Rect2(round(cx - half), y, round(half), 1), Color(col.lightened(0.12)))
	draw_rect(Rect2(cx - 40, eave_y - 1, 80, 2), Pal.INK)
	draw_rect(Rect2(cx - 39, eave_y - 1, 78, 1), wood_d)
	draw_rect(Rect2(cx - 3, eave_y - rise - 2, 6, 2), Pal.INK)
	draw_rect(Rect2(cx - 2, eave_y - rise - 1, 4, 1), Color("8a4a36"))
	for m in [[cx - 26, eave_y - 4, 6], [cx + 9, eave_y - 13, 4], [cx - 12, eave_y - 18, 3]]:
		draw_rect(Rect2(m[0], m[1], m[2], 1), Pal.MOSS)
		draw_rect(Rect2(m[0] + 1, m[1] - 1, m[2] - 2, 1), Pal.LEAF)
	# Stone chimney on the right slope, with smoke drifting off.
	var ch := Rect2(cx + 15, eave_y - 22, 7, 14)
	draw_rect(ch.grow(1), Pal.INK)
	draw_rect(ch, Color("4c4656"))
	for yy in range(int(ch.position.y) + 3, int(ch.end.y), 4):
		draw_rect(Rect2(ch.position.x, yy, ch.size.x, 1), Color("3a3442"))
	draw_rect(Rect2(ch.position.x - 1, ch.position.y - 1, ch.size.x + 2, 2), Color("5e586a"))
	for k in 4:
		var t := fmod(_time * 0.35 + k * 0.25, 1.0)
		var sp := Vector2(ch.get_center().x + t * 10.0 + sin(t * 6.0 + k) * 2.0, ch.position.y - 3 - t * 22.0)
		_disc(sp.round(), int(1 + t * 3), Color(Color("b8b4c8"), 0.35 * (1.0 - t)))
	# The name board: a carved plank on two posts over the ridge, gold letters cut into it.
	var bw := maxf(54.0, PixelFont.width(title) + 14)
	var board := Rect2(round(cx - bw * 0.5), eave_y - rise - 16, bw, 12)
	for px in [board.position.x + 6, board.end.x - 8]:
		draw_rect(Rect2(px, board.end.y, 2, 6), Pal.INK)
		draw_rect(Rect2(px, board.end.y, 1, 6), wood)
	draw_rect(Rect2(board.position + Vector2(1, 2), board.size), Color(Pal.INK, 0.5))
	draw_rect(board.grow(1), Pal.INK)
	draw_rect(board, wood_d)
	var face := board.grow(-1)
	draw_rect(face, Color("8a5a32"))
	draw_rect(Rect2(face.position, Vector2(face.size.x, 1)), Color("b07a48"))
	for gy in [face.position.y + 3, face.position.y + 7]:
		draw_rect(Rect2(face.position.x + 2, gy, face.size.x * 0.3, 1), Color("7a4e2a"))
		draw_rect(Rect2(face.end.x - face.size.x * 0.25, gy + 1, face.size.x * 0.22, 1), Color("7a4e2a"))
	for n in [face.position + Vector2(1, 1), Vector2(face.end.x - 2, face.position.y + 1), Vector2(face.position.x + 1, face.end.y - 2), face.end - Vector2(2, 2)]:
		draw_rect(Rect2(n, Vector2.ONE), Color("d0c0a0"))
	PixelFont.draw_centered(self, cx + 1, face.position.y + 3, title, Color("3a2214"))
	PixelFont.draw_centered(self, cx, face.position.y + 2, title, Color("ffd76a") if saved else Color("f0d8a0"))


## A round stone turret beside a hall: coursed blocks, an arrow slit that lights up, a cone roof and a pennant.
func _turret(t: Rect2, lit: bool) -> void:
	draw_rect(t.grow(1), Pal.INK)
	draw_rect(t, Color("444860"))
	for y in range(int(t.position.y) + 2, int(t.end.y) - 1, 4):
		var off := 0 if (y / 4) % 2 == 0 else 3
		for x in range(int(t.position.x) + off, int(t.end.x) - 1, 6):
			draw_rect(Rect2(x, y, 4, 1), Color("565a74"))
	draw_rect(Rect2(t.position.x, t.position.y, 2, t.size.y), Color("363a4e"))
	var slit := Rect2(t.get_center().x - 1, t.position.y + 12, 2, 7)
	draw_rect(slit.grow(1), Pal.INK)
	draw_rect(slit, Color(Color("ffb84d"), 0.8) if lit else Color("1c2236"))
	for i in 12:
		var half := 8.0 - i * 0.66
		draw_rect(Rect2(round(t.get_center().x - half), t.position.y - 1 - i, round(half * 2.0), 1), Color("5a2a3a") if i % 3 else Color("7a3a4a"))
	var top := Vector2(t.get_center().x, t.position.y - 13)
	draw_rect(Rect2(top.x, top.y - 8, 1, 8), Color("2a2a34"))
	var wave := round(sin(_time * 4.0) * 1.0)
	draw_rect(Rect2(top.x + 1, top.y - 8, 5, 2), Pal.GOLD)
	draw_rect(Rect2(top.x + 6, top.y - 7 + wave, 2, 1), Pal.GOLD)


func _cloud(r: Rect2, goal_x: float, pushed: bool) -> void:
	var puffs := [[14, 6, 14], [40, 12, 18], [74, 8, 16], [108, 14, 20], [146, 8, 16], [176, 12, 14]]
	for p in puffs:
		_disc(Vector2(r.position.x + p[0], r.position.y + p[1]), p[2] + 1, Pal.INK)
	for p in puffs:
		_disc(Vector2(r.position.x + p[0], r.position.y + p[1]), p[2], Color("c8cbe0"))
	for p in puffs:
		_disc(Vector2(r.position.x + p[0] - 2, r.position.y + p[1] - 3), p[2] - 4, Pal.WHITE)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 2), Pal.INK)
	draw_rect(Rect2(r.position.x, r.position.y + 2, r.size.x, 2), Color("dfe3f0"))
	var base_y := r.position.y
	_guild_hall(Vector2(r.position.x + 144, base_y), pushed)
	_pennant(Vector2(r.position.x + 72, base_y), 44.0, pushed, "main", Pal.PURPLE)
	var n := level.repo.pushed_commits
	for i in 3:
		_commit_stone(Vector2(r.position.x + 20 + i * 14, base_y), i < n, Pal.PURPLE, i < 2)
	PixelFont.draw(self, Vector2(r.position.x + 14, base_y - 24), "origin", Color(Pal.DUSK, 0.9))


## GitHub on its cloud: a pale marble guild hall with steps, columns, a carved frieze and a
## pediment, its windows and doorway lit violet once your work has been sent up.
func _guild_hall(foot: Vector2, pushed: bool) -> void:
	var cx := foot.x
	var base := foot.y
	var marble := Color("b8b4cc")
	var marble_l := Color("d8d4e8")
	var marble_d := Color("7a7690")
	var violet := Color("b388ff")
	var glow := 0.75 + 0.25 * sin(_time * 2.3)
	if pushed:
		for i in 4:
			var w := 76.0 - i * 16.0
			draw_rect(Rect2(cx - w * 0.5, base - 1, w, 2), Color(violet, 0.1 + i * 0.04))
	# Three steps.
	for i in 3:
		var st := Rect2(cx - 34 + i * 3, base - 3 - i * 3, 68 - i * 6, 3)
		draw_rect(st.grow(1), Pal.INK)
		draw_rect(st, marble_d)
		draw_rect(Rect2(st.position, Vector2(st.size.x, 1)), marble)
	# Back wall and doorway.
	var wall := Rect2(cx - 26, base - 34, 52, 25)
	draw_rect(wall.grow(1), Pal.INK)
	draw_rect(wall, Color("5a5672"))
	for y in range(int(wall.position.y) + 4, int(wall.end.y), 5):
		draw_rect(Rect2(wall.position.x, y, wall.size.x, 1), Color("4c4864"))
	var door := Rect2(cx - 6, wall.end.y - 16, 12, 16)
	draw_rect(door.grow(1), Pal.INK)
	draw_rect(Rect2(door.position.x + 1, door.position.y - 2, door.size.x - 2, 2), Pal.INK)
	draw_rect(door, Color("16122a"))
	if pushed:
		draw_rect(door, Color(violet, 0.3 * glow))
		draw_rect(Rect2(door.position.x + 2, door.end.y - 2, door.size.x - 4, 2), Color(violet, 0.5))
	# Tall windows between the columns.
	for wx in [cx - 19, cx + 13]:
		var win := Rect2(wx, wall.position.y + 7, 6, 12)
		draw_rect(win.grow(1), Pal.INK)
		draw_rect(Rect2(win.position.x + 1, win.position.y - 2, 4, 2), Pal.INK)
		draw_rect(win, Color(violet, 0.45 + 0.35 * glow) if pushed else Color("1c1836"))
		draw_rect(Rect2(win.position.x + 2, win.position.y, 1, win.size.y), Color("2a2640"))
	# Four columns with capitals and bases.
	for colx in [cx - 26, cx - 12, cx + 9, cx + 23]:
		var c := Rect2(colx, wall.position.y + 2, 4, wall.size.y - 2)
		draw_rect(c.grow(1), Pal.INK)
		draw_rect(c, marble)
		draw_rect(Rect2(c.position.x, c.position.y, 1, c.size.y), marble_l)
		draw_rect(Rect2(c.end.x - 1, c.position.y, 1, c.size.y), marble_d)
		draw_rect(Rect2(c.position.x + 2, c.position.y, 1, c.size.y), Color(marble_d, 0.5))
		draw_rect(Rect2(c.position.x - 1, c.position.y - 1, 6, 2), marble_l)
		draw_rect(Rect2(c.position.x - 1, c.end.y - 1, 6, 2), marble_d)
	# Frieze with the carved name.
	var frieze := Rect2(cx - 32, wall.position.y - 9, 64, 9)
	draw_rect(frieze.grow(1), Pal.INK)
	draw_rect(frieze, marble)
	draw_rect(Rect2(frieze.position, Vector2(frieze.size.x, 1)), marble_l)
	draw_rect(Rect2(frieze.position.x, frieze.end.y - 1, frieze.size.x, 1), marble_d)
	PixelFont.draw_centered(self, cx, frieze.position.y + 1, "GITHUB", Color("3a3456"))
	# Pediment: a low marble triangle with a glowing branch sigil in the middle.
	var rise := 13
	for i in rise:
		var half := 36.0 - i * (34.0 / rise)
		var y := frieze.position.y - 1 - i
		draw_rect(Rect2(round(cx - half) - 1, y, round(half * 2) + 2, 1), Pal.INK)
		draw_rect(Rect2(round(cx - half), y, round(half * 2), 1), marble_l if i == 0 or i % 4 == 0 else marble)
	draw_rect(Rect2(cx - 34, frieze.position.y - 2, 68, 1), marble_l)
	var sg := Vector2(cx, frieze.position.y - 6)
	var sc := Color(violet, 0.6 + 0.4 * glow) if pushed else Color("6a6688")
	if pushed:
		_disc(sg, 5, Color(violet, 0.18 * glow))
	draw_rect(Rect2(sg.x - 3, sg.y - 3, 1, 6), sc)
	draw_rect(Rect2(sg.x - 3, sg.y - 1, 5, 1), sc)
	draw_rect(Rect2(sg.x + 2, sg.y - 1, 1, 1), sc)
	for n in [Vector2(sg.x - 3, sg.y - 4), Vector2(sg.x - 3, sg.y + 3), Vector2(sg.x + 3, sg.y - 1)]:
		draw_rect(Rect2(n - Vector2(1, 1), Vector2(3, 3)), Pal.INK)
		draw_rect(Rect2(n, Vector2.ONE), sc)
	# Acroteria: small gold finials on the corners and peak.
	for f in [Vector2(cx - 35, frieze.position.y - 3), Vector2(cx + 34, frieze.position.y - 3), Vector2(cx, frieze.position.y - rise - 2)]:
		draw_rect(Rect2(f - Vector2(1, 1), Vector2(3, 3)), Pal.INK)
		draw_rect(Rect2(f, Vector2(1, 1)), Pal.GOLD)


## A flagpole with a gold finial and a swallow-tailed pennant that rides up when raised.
func _pennant(foot: Vector2, height: float, up: bool, label: String, col: Color) -> void:
	var top := foot.y - height
	draw_rect(Rect2(foot.x - 1, top, 4, height), Pal.INK)
	draw_rect(Rect2(foot.x, top, 2, height), Color("6b4a32"))
	draw_rect(Rect2(foot.x, top, 1, height), Color("8a6444"))
	draw_rect(Rect2(foot.x - 2, foot.y - 3, 6, 3), Pal.INK)
	draw_rect(Rect2(foot.x - 1, foot.y - 2, 4, 2), Color("4c4656"))
	draw_rect(Rect2(foot.x - 1, top - 4, 4, 4), Pal.INK)
	draw_rect(Rect2(foot.x, top - 3, 2, 2), Pal.GOLD)
	var c := col if up else Pal.STONE_LIGHT
	var w := maxf(22.0, PixelFont.width(label) + 8)
	var fy := top + 2 if up else foot.y - 14
	var t := _time * 5.0
	# Near the right edge of the view the flag flies the other way, so its name stays readable.
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	if foot.x + w + 4.0 > view.end.x and foot.x - w - 4.0 > view.position.x:
		for i in int(w):
			var off2 := round(sin(t - i * 0.35) * (i / w) * 2.0)
			var xx := foot.x - 1 - i
			draw_rect(Rect2(xx, fy + off2 - 1, 1, 12), Pal.INK)
			if i > w - 5:
				var n2 := (i - (w - 5)) * 1.0
				draw_rect(Rect2(xx, fy + off2, 1, 4 - n2 * 0.6), c)
				draw_rect(Rect2(xx, fy + off2 + 6 + n2 * 0.6, 1, 4 - n2 * 0.6), c)
			else:
				draw_rect(Rect2(xx, fy + off2, 1, 10), c if i % 6 != 5 else c.darkened(0.15))
				draw_rect(Rect2(xx, fy + off2, 1, 1), c.lightened(0.25))
		PixelFont.draw(self, Vector2(foot.x - w + 2, fy + 2), label, Pal.WHITE if up else Pal.STONE_HI)
		return
	# The cloth in vertical strips, each a little behind the one before, so it ripples.
	for i in int(w):
		var off := round(sin(t - i * 0.35) * (i / w) * 2.0)
		var hgt := 10.0
		var tail := i > w - 5
		draw_rect(Rect2(foot.x + 2 + i, fy + off - 1, 1, hgt + 2), Pal.INK)
		if tail:
			# Swallowtail notch.
			var notch := (i - (w - 5)) * 1.0
			draw_rect(Rect2(foot.x + 2 + i, fy + off, 1, 4 - notch * 0.6), c)
			draw_rect(Rect2(foot.x + 2 + i, fy + off + 6 + notch * 0.6, 1, 4 - notch * 0.6), c)
		else:
			draw_rect(Rect2(foot.x + 2 + i, fy + off, 1, hgt), c if i % 6 != 5 else c.darkened(0.15))
			draw_rect(Rect2(foot.x + 2 + i, fy + off, 1, 1), c.lightened(0.25))
	PixelFont.draw(self, Vector2(foot.x + 4, fy + 2), label, Pal.WHITE if up else Pal.STONE_HI)


## A small rune stone standing for one commit on GitHub: dark until it holds a pushed commit.
func _commit_stone(foot: Vector2, lit: bool, col: Color, link: bool) -> void:
	var r := Rect2(foot.x - 3, foot.y - 10, 7, 10)
	if link:
		draw_rect(Rect2(r.end.x, foot.y - 6, 7, 1), Color(col, 0.6) if lit else Pal.NIGHT_2)
	draw_rect(r.grow(1), Pal.INK)
	draw_rect(Rect2(r.position.x + 1, r.position.y - 1, r.size.x - 2, 1), Pal.INK)
	draw_rect(r, Color("4c4656"))
	draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), Color("5e586a"))
	if lit:
		_disc(r.get_center(), 5, Color(col, 0.18 + 0.08 * sin(_time * 3.0 + foot.x)))
		draw_rect(Rect2(r.position.x + 2, r.position.y + 3, 3, 1), col)
		draw_rect(Rect2(r.position.x + 3, r.position.y + 2, 1, 5), col)
	else:
		draw_rect(Rect2(r.position.x + 3, r.position.y + 2, 1, 5), Color("3a3442"))


## A board listing the branches, the one you're on marked with *.
func _branch_board(at: Vector2) -> void:
	var repo := level.repo
	var names: Array = repo.branches.keys()
	var w := 66.0
	for n in names:
		w = maxf(w, PixelFont.width("* " + str(n)) + 10)
	var board := Rect2(at, Vector2(w, 14 + names.size() * 9 + (10 if repo.merging() else 0)))
	_slate(board)
	PixelFont.draw(self, board.position + Vector2(5, 3), "BRANCHES", Pal.DUSK)
	var y := board.position.y + 13
	for n in names:
		var on: bool = n == repo.head
		PixelFont.draw(self, Vector2(board.position.x + 5, y), ("* " if on else "  ") + str(n), Pal.GREEN if on else Pal.PAPER_SHADE)
		y += 9
	if repo.merging():
		PixelFont.draw(self, Vector2(board.position.x + 5, y + 1), "MERGING", Pal.RED)


## A small cloud on GitHub for a pushed branch, flying the branch's flag.
func _branch_cloud(r: Rect2) -> void:
	var puffs := [[12, 6, 12], [36, 11, 16], [64, 7, 14], [92, 12, 16], [116, 7, 12]]
	for p in puffs:
		_disc(Vector2(r.position.x + p[0], r.position.y + p[1]), p[2] + 1, Pal.INK)
	for p in puffs:
		_disc(Vector2(r.position.x + p[0], r.position.y + p[1]), p[2], Color("c8cbe0"))
	for p in puffs:
		_disc(Vector2(r.position.x + p[0] - 2, r.position.y + p[1] - 3), p[2] - 4, Pal.WHITE)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 2), Pal.INK)
	draw_rect(Rect2(r.position.x, r.position.y + 2, r.size.x, 2), Color("dfe3f0"))
	var repo := level.repo
	var branch := ""
	for b in repo.remote_branches:
		if b != GitRepo.BRANCH:
			branch = b
	var up := branch != ""
	_pennant(Vector2(r.position.x + 30, r.position.y), 40.0, up, branch if up else "?", Pal.TEAL)
	PixelFont.draw(self, Vector2(r.position.x + 44, r.position.y - 12), "origin/" + (branch if up else "..."), Color(Pal.DUSK, 0.9))


func _disc(center: Vector2, rad: int, c: Color) -> void:
	for dy in range(-rad, rad + 1):
		var half := int(sqrt(float(rad * rad - dy * dy)))
		_ci.draw_rect(Rect2(center.x - half, center.y + dy, half * 2 + 1, 1), c)


## What Mira and Sam say when you walk up to them, by chapter, then generic lines.
const CHAT := {
	4: {"MIRA": "There's a leap spell in the shrine up there!", "SAM": "Keep it out of main until we know it works."},
	5: {"MIRA": "My ladder's still only on my branch. Merge it in!", "SAM": "My bridge is on my own branch too."},
	6: {"MIRA": "The bridge is HIGH. I wrote it!", "SAM": "Low! It's low! ...Isn't it?"},
	7: {"MIRA": "Right at the river, not left!", "SAM": "Push it up and I'll read it."},
	8: {"MIRA": "Don't commit your secret key!", "SAM": "Nothing's committed yet. Restore it."},
	9: {"MIRA": "Oops. Everyone has my page already.", "SAM": "Don't tear it out. Revert it."},
	11: {"MIRA": "I pushed a ladder page last night!", "SAM": "Pull her page down first."},
	12: {"MIRA": "HELP! Up here, on my ladder!", "SAM": "Mira needs you! Stash your page."},
	10: {"MIRA": "That canyon was a dead end.", "SAM": "Never pushed them? Then reset."},
	13: {"MIRA": "Raise a banner over this moment!", "SAM": "The Library should see it too."},
	14: {"MIRA": "A herald tells every town.", "SAM": "Banner first, then the herald."},
	15: {"MIRA": "Beyond the portal, people wait.", "SAM": "Open it and send the release through."},
	17: {"MIRA": "The new spell went wrong out there!", "SAM": "Send the good version back, fast."},
	18: {"MIRA": "A key never goes in the journal.", "SAM": "My mistake. Put it on the ignore list."},
	20: {"MIRA": "One last fix, the whole road home.", "SAM": "Fix, raise, herald, portal. Go!"},
	16: {"MIRA": "The wardens test every spell.", "SAM": "Push again and they'll re-test it."},
	19: {"MIRA": "Only the bridge fix. Not my chaos!", "SAM": "Borrow one page. Just one."},
}
const CHAT_ANY := {"MIRA": "Commit it before the fog comes!", "SAM": "Every page counts, wizard."}


func _nearest_friend() -> String:
	var best := ""
	var bd := INF
	for f in level.def.get("friends", []):
		var d := absf(level.player.position.x - float(f[1]))
		if d < bd:
			bd = d
			best = f[0]
	return best


func _say_line(name: String, x: float, bottom: float) -> void:
	var sid := int(level.def.get("base_id", level.def.id))
	var line: String = CHAT.get(sid, {}).get(name, CHAT_ANY[name])
	if level.next_step() == "":
		# Done: the friends cheer with a hop; a bubble here would cover the house's sign.
		return
	if level.riding_mover():
		# Speech while you ride would hang in the shaft, over the lift and its plaque.
		return
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var rows := Hud._wrap_words(line, 18)
	var box := _bubble_box(rows, x, bottom)
	# Never over a raft or lift (or its rail and plaque), a sign, or the next post.
	for m in level.movers.values():
		var lane := Rect2(Vector2(minf(m.point_a.x, m.point_b.x), minf(m.point_a.y, m.point_b.y) - 22.0), Vector2(absf(m.point_a.x - m.point_b.x) + m.size.x, absf(m.point_a.y - m.point_b.y) + m.size.y + 30.0))
		if box.grow(2).intersects(lane):
			return
	# Keep the whole bubble on screen; the tail still points at the speaker.
	box.position.x = round(clampf(box.position.x, view.position.x + 3.0, maxf(view.position.x + 3.0, view.end.x - box.size.x - 3.0)))
	if Layout.portrait and _panel_screen.size.x > 0.0:
		# Phones: never over the narrator's lines or the git panel pinned under them. Beside the
		# panel (wrapped narrower if it must), else under it; if it would cover the speaker, say nothing.
		var inv := get_viewport().get_canvas_transform().affine_inverse()
		var pr := Rect2(inv * _panel_screen.position, Vector2.ZERO).expand(inv * _panel_screen.end).grow(2)
		if box.position.y < pr.position.y or box.intersects(pr):
			var room := int((view.end.x - pr.end.x - 3.0 - 8.0) / PixelFont.ADVANCE)
			if room >= 9:
				rows = Hud._wrap_words(line, mini(room, 18))
				box = _bubble_box(rows, x, bottom)
				box.position.x = round(pr.end.x + 1.0)
				box.position.y = maxf(box.position.y, round(pr.position.y))
			else:
				box.position.y = round(pr.end.y + 1.0)
		if box.end.y > bottom + 6.0:
			return
	# Off the folder sign: lifted above it, with a dotted trail down to the speaker. When there's
	# no room up there (a phone under a long narrator line), the bubble covers the sign instead:
	# a friend's line matters more than the folder name.
	var low := box
	for ob in _sign_rects():
		if box.grow(2).intersects(ob):
			box.position.y = round(ob.position.y - box.size.y - 4.0)
	var lifted_ok := box.position.y >= view.position.y + 2.0
	if lifted_ok and Layout.portrait and _panel_screen.size.x > 0.0:
		var inv2 := get_viewport().get_canvas_transform().affine_inverse()
		var pr2 := Rect2(inv2 * _panel_screen.position, Vector2.ZERO).expand(inv2 * _panel_screen.end)
		lifted_ok = not (box.intersects(pr2) or box.position.y < pr2.position.y)
	if lifted_ok and _panel_world.size.x > 0.0 and box.grow(2).intersects(_panel_world):
		lifted_ok = false
	if not lifted_ok:
		box = low
	x = clampf(x, box.position.x + 3.0, box.end.x - 4.0)
	var dy := box.end.y + 5.0
	while dy < bottom - 1.0:
		draw_rect(Rect2(x - 1, dy - 1, 3, 3), Pal.INK)
		draw_rect(Rect2(x, dy, 1, 1), Pal.PAPER)
		dy += 5.0
	draw_rect(box.grow(1), Pal.INK)
	draw_rect(box, Pal.PAPER)
	draw_rect(Rect2(x - 1, box.end.y, 3, 2), Pal.PAPER)
	draw_rect(Rect2(x - 1, box.end.y + 2, 1, 1), Pal.INK)
	for i in rows.size():
		PixelFont.draw(self, Vector2(box.position.x + 4, box.position.y + 2 + i * 9), rows[i], Pal.SOIL)


func _bubble_box(rows: Array, x: float, bottom: float) -> Rect2:
	var w := 0.0
	for r in rows:
		w = maxf(w, PixelFont.width(r))
	return Rect2(round(x - w * 0.5 - 4), bottom - rows.size() * 9 - 6, w + 8, rows.size() * 9 + 4)


## In the guild, the familiar floats at the wizard's shoulder: a spark of orange light.
var _fam := Vector2.ZERO


func _familiar_spark() -> void:
	var want := level.player.position + Vector2(-14.0 * level.player.facing, -30.0 + sin(_time * 2.5) * 3.0)
	_fam = want if _fam == Vector2.ZERO else _fam.lerp(want, 0.08)
	var at := _fam.round()
	_owl(at, level.player.facing < 0)


## The familiar: a little arcane owl with glowing eyes and beating wings, trailing motes
## (it used to be a plain spark beside the hand-drawn cast).
const OWL := [
	"..k.....k..",
	"..kk...kk..",
	"..kbbbbbk..",
	".kbwwbwwbk.",
	".kbeLbLebk.",
	".kbbbybbbk.",
	".kbffbffbk.",
	".kbfffffbk.",
	"..kbfffbk..",
	"...kbbbk...",
	"....y.y....",
]


func _owl(at: Vector2, left: bool) -> void:
	var cols := {"k": Pal.INK, "b": Color("3a6aa8"), "w": Color("cfe8ff"), "e": Color("38bdf8"),
		"L": Color("ffd76a"), "y": Color("ffb84d"), "f": Color("8ab8e8")}
	var o := at - Vector2(5, 6)
	# Glow and motes.
	_disc(at, 9, Color(Color("38bdf8"), 0.10 + 0.04 * sin(_time * 5.0)))
	for i in 3:
		var t := fmod(_time * 0.8 + i * 0.33, 1.0)
		draw_rect(Rect2(at.x + (6.0 if left else -6.0) * t * 2.0, at.y + 4 + t * 8.0, 1, 1), Color(Color("38bdf8"), 1.0 - t))
	var blink := fmod(_time, 3.1) < 0.12
	for y in OWL.size():
		var row: String = OWL[y]
		for x in row.length():
			var ch: String = row[x if not left else row.length() - 1 - x]
			if ch == ".":
				continue
			var c: Color = cols[ch]
			if blink and ch in ["L", "e"]:
				c = cols["b"]
			draw_rect(Rect2(o.x + x, o.y + y, 1, 1), c)
	# Wings beat: up, level, down.
	var f := int(_time * 10.0) % 4
	var wy: float = [-2.0, 0.0, 2.0, 0.0][f]
	for side in [-1, 1]:
		var wx: float = at.x + side * 6.0
		var r := Rect2(wx - (3.0 if side < 0 else 0.0), at.y - 1 + wy, 3, 4 - absf(wy) * 0.5)
		draw_rect(r.grow(1), Pal.INK)
		draw_rect(r, Color("5a8ac8"))



# --- Companions on their own branch (chapter 5) ----------------------------------------------
# A friend listed as [name, x, branch] waits faded beside their own work, tagged with their branch,
# until that branch is merged into main. Then they light up, join you, and follow your steps.
const TRAIL_STEP := 4.0    # trail points are this far apart, however fast frames come
const FOLLOW_GAP := 6       # trail points between one follower and the next (about 24 px)
var _trail: Array[Vector2] = []
var _trail_air: Array[bool] = []   # was that point recorded in mid-jump?
var _settle_t := 0.0
var _trail_paused := false
var _joined := {}           # name -> order they joined in
var _followers: Array = []


func _record_trail() -> void:
	if level == null or level.player == null:
		return
	var p := level.player.position
	# Riding a raft or lift: friends wait at the foot of it instead of walking up the air behind
	# you; when you step off they catch up in a puff.
	if level.riding_mover():
		_trail_paused = true
		return
	if _trail_paused and not _trail.is_empty() and p.distance_to(_trail[_trail.size() - 1]) > 20.0:
		_trail_paused = false
		_restart_trail(p)
		for f in _joined:
			level.fx.burst(p + Vector2(-14.0 * (int(_joined[f]) + 1) * level.player.facing, -10), Pal.LILAC if f == "MIRA" else Pal.SKY_BLUE, 10)
		return
	_trail_paused = false
	if _trail.is_empty() or p.distance_to(_trail[_trail.size() - 1]) > 64.0:
		_restart_trail(p)   # a respawn or a lift jump: start the trail afresh
		return
	var last := _trail[_trail.size() - 1]
	var air := not level.player.is_on_floor()
	while p.distance_to(last) >= TRAIL_STEP:
		last = last.move_toward(p, TRAIL_STEP)
		_trail.append(last)
		_trail_air.append(air)
	# You landed and stood still while a friend was half way through your jump: the trail only grows
	# as you move, so let it run on until they have landed too.
	if not air and _friend_in_air() and _time - _settle_t > 0.02:
		_settle_t = _time
		_trail.append(p)
		_trail_air.append(false)
	while _trail.size() > FOLLOW_GAP * 4 + 2:
		_trail.pop_front()
		_trail_air.pop_front()


func _restart_trail(p: Vector2) -> void:
	_trail = [p]
	_trail_air = [false]


func _friend_in_air() -> bool:
	for f in _joined:
		var i := _trail.size() - 1 - FOLLOW_GAP * (int(_joined[f]) + 1)
		if i >= 0 and _trail_air[i]:
			return true
	return false


func merged_in(branch: String) -> bool:
	var repo: GitRepo = level.repo
	return repo.branches.has(branch) and repo.branches.has("main") and repo.is_ancestor(repo.tip(branch), repo.tip("main"))


## Friends who walked back to their own spot for a while.
var _away := {}


## Companions: branch "" travels with you from the start; "@<branch>" waits on that branch's
## ground until you reach them; any other branch waits until it is merged into main.
func _companion_waits(name: String, x: float, branch: String) -> bool:
	if branch == "":
		return false
	if branch.begins_with("@"):
		if _joined.has(name):
			return false
		var p := level.player.position
		return not (absf(p.x - x) < 18.0 and absf(p.y - _ground_at(x)) < 8.0)
	return not merged_in(branch)


func _ground_at(x: float) -> float:
	var ground := 0.0
	for r in level.islands():
		if x >= r.position.x and x <= r.end.x:
			ground = r.position.y
	return ground


func _companion(name: String, x: float, branch: String) -> void:
	var col := Pal.LILAC if name == "MIRA" else Pal.SKY_BLUE
	if _companion_waits(name, x, branch):
		branch = branch.trim_prefix("@")
		_joined.erase(name)
		var ground := 0.0
		for r in level.islands():
			if x >= r.position.x and x <= r.end.x:
				ground = r.position.y
		# Still on their own path: faded, a little apart from your story, tagged with the branch.
		var pose := "idle0" if int(_time * 1.5 + x) % 2 == 0 else "idle3"
		Sprites.draw_char(self, name, pose, Vector2(x, ground), level.player.position.x < x, 1.0, Color(1, 1, 1, 0.5))
		# Name, and under it the branch their story is on, on a plate under their feet like the
		# travelling friends' (over their heads it piled onto the file names).
		var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
		if x > view.position.x - 4.0 and x < view.end.x + 4.0:
			var pw := maxf(PixelFont.width(name), PixelFont.width(branch)) * 0.5 + 4.0
			_plates.append([name, round(_clamp_to_view(x, pw, 8.0)), ground + 3.0, branch])
		_plate_layer.queue_redraw()
		if _nearest_friend() == name and absf(level.player.position.x - x) < 44.0 and absf(level.player.position.y - ground) < 40.0:
			_say_line(name, x, ground - 34.0)
		return
	if not _joined.has(name):
		_joined[name] = _joined.size()
		if branch != "" or _away.has(name):
			_away.erase(name)
			# Their story just became part of yours: a burst of light, and they fall in behind you.
			level.fx.burst(Vector2(x, level.player.position.y - 12), col, 24)
			level.hud.toast("%s JOINS YOU!" % name, col)
	var order: int = _joined[name]
	var i := _trail.size() - 1 - FOLLOW_GAP * (order + 1)
	var at: Vector2 = _trail[maxi(i, 0)] if not _trail.is_empty() else level.player.position
	var prev: Vector2 = _trail[maxi(i - 2, 0)] if _trail.size() > 2 else at
	var moving := at.distance_to(level.player.position) > 12.0 and i >= 0
	if not moving:
		# Caught up: stand a step behind you instead of on top of you.
		at = level.player.position + Vector2(-14.0 * (order + 1) * level.player.facing, 0)
		if level.def.goal_kind != "cloud" and absf(level.player.position.x - level.goal_point().x) < 50.0:
			# At the house they wait out front on the side you walked in from, not inside its walls
			# (and not off the right edge of a narrow phone view).
			var gx := level.goal_point().x
			var g: Rect2 = level.islands()[level.def.goal_island]
			var side := -1.0 if gx - 66.0 >= g.position.x + 4.0 else 1.0
			at = Vector2(gx + side * (44.0 + 18.0 * order), level.player.position.y)
		prev = at
	var happy := level.next_step() == ""
	var pose := "idle0" if int(_time * 1.5 + order) % 2 == 0 else "idle3"
	if moving and at.y < prev.y - 0.5:
		pose = "jump1"
	elif moving:
		pose = "run%d" % (int(_time * 11.0 + order * 2) % 6)
	elif happy and int(_time * 3.0 + order) % 2 == 0:
		pose = "cheer"
	var left := (at.x < prev.x) if moving else level.player.facing < 0
	Sprites.draw_char(self, name, pose, at.round(), left)
	var ty2 := at.y - 30.0
	_name_plate(name, at.x, at.y)
	if _talker() == name and absf(_clamp_to_view(at.x, 6.0) - at.x) < 1.0:
		# Only while the speaker is on screen: a bubble from someone you can't see reads as a bug.
		_say_line(name, at.x, ty2 - 4)


## A friend's name on a small dark plate just under their feet. Up over their heads the names piled
## onto file names and signs; the ground strip under them is always clear. Sam's plate sits a row
## lower than Mira's so the two never overlap when they walk close together.
func _name_plate(name: String, x: float, feet_y: float) -> void:
	var tw := PixelFont.width(name)
	var tx := round(_clamp_to_view(x, tw * 0.5 + 4.0, 8.0))
	_plates.append([name, tx, feet_y + 3.0 + (9.0 if name == "SAM" else 0.0)])
	_plate_layer.queue_redraw()


# --- Travelling companions talk ------------------------------------------------------------------
# Friends who walk with you from the start say their chapter's lines in turn once the title card is
# gone (chapter 6: they argue about the bridge right beside you), and again after you stand still a while.
const TALK_EACH := 3.6
var _talk_clock := -3.2
var _still_for := 0.0


func _talkers() -> Array:
	var out: Array = []
	for f in level.def.get("friends", []):
		if f.size() > 2 and str(f[2]) == "":
			out.append(f[0])
	return out


func _talker() -> String:
	var who := _talkers()
	if _talk_clock < 0.0 or level.next_step() == "" or level.terminal.is_open:
		return ""
	var k := int(_talk_clock / TALK_EACH)
	if k >= who.size() or fmod(_talk_clock, TALK_EACH) > TALK_EACH - 0.3:
		return ""
	return who[k]


func _tick_talk(delta: float) -> void:
	if level == null or level.player == null:
		return
	_talk_clock += delta
	var still := absf(level.player.velocity.x) < 1.0 and not (level.terminal.is_open and not level.terminal.docked)
	_still_for = _still_for + delta if still else 0.0
	if _still_for > 9.0 and _talk_clock > TALK_EACH * _talkers().size():
		_talk_clock = 0.0
		_still_for = 0.0

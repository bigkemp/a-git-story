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


func _process(delta: float) -> void:
	_time += delta
	_record_trail()
	_react_t = maxf(0.0, _react_t - delta)
	queue_redraw()


func _draw() -> void:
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
	# Each name takes the lowest of three rows where it doesn't touch the name before it.
	# Names near a screen edge slide in first, so the rows are packed where they're drawn.
	var row_end := [-INF, -INF, -INF]
	for f in names:
		var at: Vector2 = def.docs[f]
		var half := PixelFont.width(f) * 0.5
		var x := _clamp_to_view(at.x, half + 2, 20)
		_doc_x[f] = x
		var row := 0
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
		draw_rect(Rect2(p - Vector2(w * 0.5 + 4, 3), Vector2(w + 8, 13)), Pal.INK)
		draw_rect(Rect2(p - Vector2(w * 0.5 + 3, 2), Vector2(w + 6, 11)), Pal.STONE_HI)
		draw_rect(Rect2(p + Vector2(-2, 10), Vector2(4, 3)), Pal.INK)
		PixelFont.draw_centered(self, p.x, p.y, text, Pal.GREEN)
	_station_marker()
	_repo_chain(def.repo_chain, repo.commits.size(), Pal.ORANGE, "LOCAL" if repo.branches.size() <= 1 else repo.head)
	if def.goal_kind == "cloud":
		_cloud(def.cloud, def.goal_x, repo.is_pushed())
	else:
		_vault(level.islands()[def.goal_island], def.goal_x, level.next_step() == "", def.get("vault_label", "LOCAL REPO"))
	_goal_star()
	_followers.clear()
	for f in def.get("friends", []):
		if f.size() > 2:
			_companion(f[0], f[1], f[2])
		else:
			_friend(f[0], f[1])
	if def.get("guild", false):
		_familiar_spark()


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
func _board_sign(board: Rect2, ground: float, text: String) -> void:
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
	# Carved letters: a light lip under dark grooves.
	var tp := Vector2(round(board.position.x + (board.size.x - PixelFont.width(text)) * 0.5), board.position.y + round((board.size.y - 7) * 0.5))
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
	# A small dark plate so the name reads against a roof or a sign behind it.
	var tw := PixelFont.width(name)
	# Keep the name tag on screen even when its owner stands at the edge of the view.
	var tx := _clamp_to_view(x, tw * 0.5 + 4.0, 24.0)
	draw_rect(Rect2(round(tx - tw * 0.5) - 2, tag_y - 1, tw + 4, 9), Color(Pal.INK, 0.65))
	PixelFont.draw_centered(self, tx, tag_y, name, Pal.LILAC if name == "MIRA" else Pal.SKY_BLUE, 1, Pal.INK)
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
		PixelFont.draw_centered(self, lx, at.y - 24 - lift + bob, f, Color(Pal.DUSK, 0.5), 1, Pal.INK)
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
	PixelFont.draw_centered(self, lx, at.y - 24 - lift + bob, f, c, 1, Pal.INK)
	if tag != "":
		var tb := Rect2(at + Vector2(4, -15 + bob), Vector2(7, 9))
		draw_rect(tb.grow(1), Pal.INK)
		draw_rect(tb, c.darkened(0.55))
		draw_rect(Rect2(tb.position, Vector2(tb.size.x, 1)), c.darkened(0.2))
		PixelFont.draw(self, tb.position + Vector2(1, 1), tag, c.lightened(0.3))


func _sign(at: Vector2, text: String) -> void:
	_board_sign(Rect2(at.x - 2, at.y - 46, PixelFont.width(text) + 12, 14), at.y, text)


## A hanging board with the GitHub repository's address, so the player can read and copy it.
func _url_sign(at: Vector2) -> void:
	var url := GitRepo.REMOTE_URL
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
	board.position.x += round(sin(_time * 1.3) * 1.0)
	for x in [board.position.x + 10, board.end.x - 10]:
		draw_rect(Rect2(x, board.position.y - 40, 1, 40), Pal.STONE_LIGHT)
	_slate(board)
	PixelFont.draw(self, board.position + Vector2(6, 3), "YOUR GITHUB REPO", Pal.LILAC)
	for i in rows.size():
		PixelFont.draw(self, board.position + Vector2(6, 14 + i * 10), rows[i], Pal.WHITE)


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
	var x: float = roundf(at.x)
	var g := at.y
	# Footing slab.
	var foot := Rect2(x - 9, g - 3, 19, 3)
	draw_rect(foot.grow(1), Pal.INK)
	draw_rect(foot, Pal.STONE_HI)
	draw_rect(Rect2(foot.position, Vector2(foot.size.x, 1)), Pal.STONE_TOP)
	# The slab: 15 wide, 21 tall, its top a rounded arch. Rows are [inset, width] from the top.
	var w := 15
	var h := 21
	var left := x - 7
	var top := g - 3 - h
	var arch := [5, 3, 2, 1, 1, 0]
	var lit := Color("6a625a")
	var face := Color("57504a")
	var shade := Color("3e3833")
	for row in h:
		var inset: int = arch[row] if row < arch.size() else 0
		var y := top + row
		# Ink outline around each row, then the stone with a lit left side and a shaded right side.
		draw_rect(Rect2(left + inset - 1, y - (1 if row == 0 else 0), w - inset * 2 + 2, 1 + (1 if row == 0 else 0)), Pal.INK)
		draw_rect(Rect2(left + inset, y, w - inset * 2, 1), face)
		draw_rect(Rect2(left + inset, y, 2, 1), lit)
		draw_rect(Rect2(left + w - inset - 3, y, 3, 1), shade)
	draw_rect(Rect2(left + 5, top, w - 10, 1), Color("7a726a"))
	# Carved border inset two pixels, following the arch.
	var bc := Color("443e39")
	for row in range(2, h - 2):
		var inset2: int = (arch[row] if row < arch.size() else 0) + 2
		if row == 2 or (row < arch.size() + 2 and inset2 > (arch[row - 1] if row - 1 < arch.size() else 0) + 2):
			draw_rect(Rect2(left + inset2, top + row, w - inset2 * 2, 1), bc)
		draw_rect(Rect2(left + inset2, top + row, 1, 1), bc)
		draw_rect(Rect2(left + w - inset2 - 1, top + row, 1, 1), Color("6a625a"))
	draw_rect(Rect2(left + 2, top + h - 3, w - 4, 1), Color("6a625a"))
	# The glowing rune: a soft bloom, then ">" and a blinking "_" cut into the face.
	var rune := Color(Pal.GREEN, 0.75 + 0.25 * pulse)
	var cx := left + 4
	var cy := top + 6
	draw_rect(Rect2(cx - 1, cy - 1, 9, 9), Color(Pal.GREEN, 0.10 + 0.08 * pulse))
	for i in 3:
		draw_rect(Rect2(cx + i, cy + i, 1, 1), rune)
		draw_rect(Rect2(cx + i, cy + 4 - i, 1, 1), rune)
	if int(_time * 2.0) % 2 == 0:
		draw_rect(Rect2(cx + 4, cy + 5, 4, 1), rune)
	# Two short carved lines under the rune, like an epitaph worn smooth.
	draw_rect(Rect2(left + 4, top + 14, 7, 1), bc)
	draw_rect(Rect2(left + 5, top + 16, 5, 1), bc)
	# A crack from the shoulder and a chipped corner.
	draw_rect(Rect2(left + w - 4, top + 3, 1, 2), Pal.INK)
	draw_rect(Rect2(left + w - 5, top + 5, 1, 2), Pal.INK)
	draw_rect(Rect2(left + w - 4, top + 7, 1, 1), Pal.INK)
	draw_rect(Rect2(left + w - 2, g - 6, 1, 2), shade)
	# Moss and grass at its foot.
	draw_rect(Rect2(left, g - 5, 4, 2), Pal.MOSS_DARK)
	draw_rect(Rect2(left, g - 7, 2, 2), Pal.MOSS)
	draw_rect(Rect2(left + w - 4, g - 4, 3, 1), Pal.MOSS_DARK)
	draw_rect(Rect2(left - 2, g - 3, 1, 3), Pal.LEAF)
	draw_rect(Rect2(left + w + 1, g - 4, 1, 4), Pal.MOSS)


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
	draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(Pal.INK, 0.6))
	draw_rect(r.grow(1), Color("0d0a14"))
	draw_rect(r, Color("1c1830", 0.9))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color("c9a25a"))
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color("6a4a2a"))
	draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), Color("8a6a3a"))
	draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), Color("6a4a2a"))
	for c in [r.position, Vector2(r.end.x - 2, r.position.y), Vector2(r.position.x, r.end.y - 2), r.end - Vector2(2, 2)]:
		draw_rect(Rect2(c, Vector2(2, 2)), Color("e0b15a"))


## The branch board sits right next to the commit chain in some chapters: then both share one panel.
func _graph_joined() -> bool:
	var def := level.def
	return def.has("branch_board") and (def.branch_board as Vector2).distance_to(def.repo_chain) < 90.0


## The commit graph: round commit nodes on a line in the branch's colour, a glowing HEAD badge on
## the newest one (with a dot when there is unsaved work), and, where the chapter has branches,
## the branch list beside it in the same panel.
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
	var stacked := Layout.portrait and not names.is_empty()
	var panel := Rect2(at.x - 10, at.y - 6, gw + list_w, h)
	if stacked:
		# One row of commits beside the label, then the branch list.
		var row_w := PixelFont.width(label) + 8.0 + 3 * 12.0 + PixelFont.width("HEAD") + 16.0
		panel = Rect2(at.x - 10, at.y - 10, maxf(row_w, list_w + 6.0), 16.0 + rows * 9.0 + 6.0)
	if Layout.portrait:
		# Keep the panel under the narrator's two lines at the top of a phone screen.
		var top := (get_viewport().get_canvas_transform().affine_inverse() * Vector2(0, 50)).y
		panel.position.y = maxf(panel.position.y, top)
	_slate(panel)
	PixelFont.draw(self, panel.position + Vector2(5, 3), label, line_col)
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
				draw_rect(Rect2(p.x + 3, p.y, 9, 1), line_col if i + 1 < count else Color(line_col, 0.25))
		elif i < 2:
			draw_rect(Rect2(p.x - 0.0, p.y + 3, 1, 9), line_col if i + 1 < count else Color(line_col, 0.25))
		_disc(p, 4, Color("0d0a14"))
		if i < count:
			_disc(p, 3, line_col.darkened(0.25))
			_disc(p, 2, line_col)
			draw_rect(Rect2(p.x - 1, p.y - 2, 1, 1), Color(1, 1, 1, 0.7))
		else:
			_disc(p, 3, Color("3a3456"))
			_disc(p, 2, Color("1c1830"))
		if i == head_i and repo.initialized:
			var pulse := 0.5 + 0.5 * sin(_time * 3.0)
			var b := Rect2(p.x + 7, p.y - 4, PixelFont.width("HEAD") + 4, 9)
			if stacked:
				b.position.x = panel.position.x + PixelFont.width(label) + 13 + 2 * 12 + 7
			draw_rect(b.grow(1), Color(Color("38bdf8"), 0.25 + 0.2 * pulse))
			draw_rect(b, Color("0e3a52"))
			PixelFont.draw(self, b.position + Vector2(2, 1), "HEAD", Color("bdeeff"))
			if dirty:
				_disc(Vector2(b.end.x + 4, p.y), 2, Color("ffb84d"))
	if not names.is_empty():
		var lx := panel.position.x + gw
		var ly := panel.position.y + 3
		if stacked:
			lx = panel.position.x + 5
			ly = panel.position.y + 17
			draw_rect(Rect2(panel.position.x + 3, ly - 3, panel.size.x - 6, 1), Color("3a3456"))
		else:
			draw_rect(Rect2(lx - 4, panel.position.y + 3, 1, panel.size.y - 6), Color("3a3456"))
		PixelFont.draw(self, Vector2(lx, ly), "BRANCHES", Pal.DUSK)
		var y := ly + 10
		for n in names:
			var cur: bool = n == repo.head
			var nc := (Color("4ade80") if str(n) == GitRepo.BRANCH else Color("ffb84d")) if cur else Pal.PAPER_SHADE
			PixelFont.draw(self, Vector2(lx, y), ("* " if cur else "  ") + str(n), nc)
			y += 9
		if repo.merging():
			PixelFont.draw(self, Vector2(lx, y), "MERGING", Pal.RED)


## Level 1's goal: a stone vault for the local repository, lit once a commit is saved.
func _vault(island: Rect2, goal_x: float, saved: bool, title: String) -> void:
	var base := island.position.y
	var hall := Rect2(goal_x - 4, base - 36, 52, 36)
	draw_rect(hall.grow(1), Pal.INK)
	draw_rect(hall, Pal.STONE_HI)
	for y in range(int(hall.position.y) + 6, int(hall.end.y), 7):
		draw_rect(Rect2(hall.position.x, y, hall.size.x, 1), Pal.STONE)
	var door := Rect2(hall.position.x + 16, hall.end.y - 20, 20, 20)
	draw_rect(door.grow(1), Pal.INK)
	draw_rect(door, Pal.VOID)
	var chest := Rect2(door.position.x + 4, door.end.y - 9, 12, 9)
	draw_rect(chest.grow(1), Pal.INK)
	draw_rect(chest, Pal.WOOD)
	draw_rect(Rect2(chest.position.x, chest.position.y + 3, 12, 1), Pal.INK)
	draw_rect(Rect2(chest.position.x + 5, chest.position.y + 3, 2, 3), Pal.GOLD if saved else Pal.STONE_LIGHT)
	if saved:
		draw_rect(door, Color(Pal.GOLD, 0.25 + 0.15 * sin(_time * 4.0)))
	for i in 8:
		draw_rect(Rect2(hall.position.x - 4 + i * 3, hall.position.y - 2 - i, hall.size.x + 8 - i * 6, 1), Pal.INK if i == 7 else Pal.STONE_TOP)
	# The name board grows to fit long hall names like BRIDGE KEEP.
	var bw := maxf(hall.size.x + 8, PixelFont.width(title) + 10)
	var banner := Rect2(hall.get_center().x - bw * 0.5, hall.position.y - 24, bw, 11)
	draw_rect(banner.grow(1), Pal.INK)
	draw_rect(banner, Pal.PAPER)
	PixelFont.draw_centered(self, banner.get_center().x, banner.position.y + 2, title, Pal.SOIL)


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
	var hall := Rect2(r.position.x + 116, base_y - 34, 56, 34)
	draw_rect(hall.grow(1), Pal.INK)
	draw_rect(hall, Pal.NIGHT_1)
	draw_rect(Rect2(hall.position, Vector2(hall.size.x, 2)), Pal.NIGHT_2)
	for i in 3:
		draw_rect(Rect2(hall.position.x + 6 + i * 16, hall.position.y + 8, 8, 10), Pal.INK)
		draw_rect(Rect2(hall.position.x + 7 + i * 16, hall.position.y + 9, 6, 8), Pal.YELLOW if pushed else Pal.NIGHT_0)
	draw_rect(Rect2(hall.position.x + 22, hall.end.y - 12, 12, 12), Pal.INK)
	draw_rect(Rect2(hall.position.x + 23, hall.end.y - 11, 10, 11), Pal.WOOD_DARK)
	for i in 10:
		draw_rect(Rect2(hall.position.x - 4 + i * 3, hall.position.y - 2 - i, hall.size.x + 8 - i * 6, 1), Pal.INK if i == 9 else Pal.RUST)
	var banner := Rect2(hall.position.x - 6, hall.position.y - 26, hall.size.x + 12, 11)
	draw_rect(banner.grow(1), Pal.INK)
	draw_rect(banner, Pal.PAPER)
	PixelFont.draw_centered(self, banner.get_center().x, banner.position.y + 2, "GITHUB", Pal.SOIL)
	var pole := Vector2(r.position.x + 80, base_y)
	draw_rect(Rect2(pole.x, pole.y - 44, 2, 44), Pal.INK)
	draw_rect(Rect2(pole.x, pole.y - 44, 1, 44), Pal.STONE_TOP)
	var fy := pole.y - 42 if pushed else pole.y - 12
	var wave := round(sin(_time * 5.0))
	var flag := Rect2(pole.x + 2, fy, 22, 10)
	draw_rect(flag.grow(1), Pal.INK)
	draw_rect(flag, Pal.PURPLE if pushed else Pal.STONE_LIGHT)
	draw_rect(Rect2(flag.position.x + 16, flag.position.y + wave, 6, 10), Pal.PURPLE if pushed else Pal.STONE_LIGHT)
	PixelFont.draw(self, flag.position + Vector2(1, 1), "main", Pal.WHITE if pushed else Pal.STONE_HI)
	var n := level.repo.pushed_commits
	for i in 3:
		var p := Vector2(r.position.x + 20 + i * 14, base_y - 12)
		if i < 2:
			draw_rect(Rect2(p.x + 4, p.y + 3, 10, 1), Pal.SOIL)
		draw_rect(Rect2(p - Vector2(3, 0), Vector2(7, 7)), Pal.INK)
		draw_rect(Rect2(p - Vector2(2, -1), Vector2(5, 5)), Pal.PURPLE if i < n else Pal.NIGHT_2)
	PixelFont.draw(self, Vector2(r.position.x + 14, base_y - 24), "origin", Color(Pal.DUSK, 0.9))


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
	var pole := Vector2(r.position.x + 30, r.position.y)
	draw_rect(Rect2(pole.x, pole.y - 40, 2, 40), Pal.INK)
	draw_rect(Rect2(pole.x, pole.y - 40, 1, 40), Pal.STONE_TOP)
	var up := branch != ""
	var label := branch if up else "?"
	var fw := maxf(22.0, PixelFont.width(label) + 6)
	var fy := pole.y - 38 if up else pole.y - 12
	var flag := Rect2(pole.x + 2, fy, fw, 10)
	draw_rect(flag.grow(1), Pal.INK)
	draw_rect(flag, Pal.TEAL if up else Pal.STONE_LIGHT)
	PixelFont.draw(self, flag.position + Vector2(3, 1), label, Pal.INK if up else Pal.STONE_HI)
	PixelFont.draw(self, Vector2(r.position.x + 44, r.position.y - 12), "origin/" + (branch if up else "..."), Color(Pal.DUSK, 0.9))


func _disc(center: Vector2, rad: int, c: Color) -> void:
	for dy in range(-rad, rad + 1):
		var half := int(sqrt(float(rad * rad - dy * dy)))
		draw_rect(Rect2(center.x - half, center.y + dy, half * 2 + 1, 1), c)


## What Mira and Sam say when you walk up to them, by chapter, then generic lines.
const CHAT := {
	5: {"MIRA": "My ladder's still only on my path. Merge it in!", "SAM": "My bridge is on my own path too."},
	6: {"MIRA": "The bridge is HIGH. I wrote it!", "SAM": "Low! It's low! ...Isn't it?"},
	7: {"MIRA": "The council reads every proposal.", "SAM": "Fix the typo, then ask them."},
	8: {"MIRA": "Don't seal the secret map!", "SAM": "That scribble can still be unwritten."},
	9: {"MIRA": "Others read that page. Don't tear it out.", "SAM": "Write an honest undo instead."},
	11: {"MIRA": "I added a ladder up there last night!", "SAM": "Hear the Library's news first."},
	12: {"MIRA": "Sam needs help! Tuck your page away.", "SAM": "HELP! My ladder's broken!"},
	10: {"MIRA": "Those last two pages were cursed.", "SAM": "Never sent them? Then wind back time."},
	13: {"MIRA": "Raise a banner over this moment!", "SAM": "The Library should see it too."},
	14: {"MIRA": "A herald tells the whole realm.", "SAM": "Banner first, then the herald."},
	15: {"MIRA": "Beyond the portal, people wait.", "SAM": "Open it and send the release through."},
	17: {"MIRA": "The new spell went wrong out there!", "SAM": "Send the good version back, fast."},
	18: {"MIRA": "Never seal a key in the journal.", "SAM": "Tell the book to ignore it."},
	20: {"MIRA": "One last fix, the whole road home.", "SAM": "Fix, raise, herald, portal. Go!"},
	16: {"MIRA": "The wardens test every spell.", "SAM": "Push again and they'll re-test it."},
	19: {"MIRA": "Only the bridge fix. Not my chaos!", "SAM": "Borrow one page. Just one."},
}
const CHAT_ANY := {"MIRA": "Seal it before the fog comes!", "SAM": "Every page counts, wizard."}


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
	var rows := Hud._wrap_words(line, 18)
	var w := 0.0
	for r in rows:
		w = maxf(w, PixelFont.width(r))
	var box := Rect2(round(x - w * 0.5 - 4), bottom - rows.size() * 9 - 6, w + 8, rows.size() * 9 + 4)
	# Keep the whole bubble on screen; the tail still points at the speaker.
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	box.position.x = round(clampf(box.position.x, view.position.x + 3.0, maxf(view.position.x + 3.0, view.end.x - box.size.x - 3.0)))
	x = clampf(x, box.position.x + 3.0, box.end.x - 4.0)
	draw_rect(box.grow(1), Pal.INK)
	draw_rect(box, Pal.PAPER)
	draw_rect(Rect2(x - 1, box.end.y, 3, 2), Pal.PAPER)
	draw_rect(Rect2(x - 1, box.end.y + 2, 1, 1), Pal.INK)
	for i in rows.size():
		PixelFont.draw(self, Vector2(box.position.x + 4, box.position.y + 2 + i * 9), rows[i], Pal.SOIL)


## In the guild, the familiar floats at the wizard's shoulder: a spark of orange light.
var _fam := Vector2.ZERO


func _familiar_spark() -> void:
	var want := level.player.position + Vector2(-14.0 * level.player.facing, -30.0 + sin(_time * 2.5) * 3.0)
	_fam = want if _fam == Vector2.ZERO else _fam.lerp(want, 0.08)
	var at := _fam.round()
	Sprites.draw_char(self, "FAM", "f%d" % (int(_time * 6.0) % 4), at + Vector2(0, 8), level.player.facing < 0)



# --- Companions on their own branch (chapter 5) ----------------------------------------------
# A friend listed as [name, x, branch] waits faded beside their own work, tagged with their branch,
# until that branch is merged into main. Then they light up, join you, and follow your steps.
const TRAIL_STEP := 4.0    # trail points are this far apart, however fast frames come
const FOLLOW_GAP := 6       # trail points between one follower and the next (about 24 px)
var _trail: Array[Vector2] = []
var _joined := {}           # name -> order they joined in
var _followers: Array = []


func _record_trail() -> void:
	if level == null or level.player == null:
		return
	var p := level.player.position
	if _trail.is_empty() or p.distance_to(_trail[_trail.size() - 1]) > 64.0:
		_trail = [p]   # a respawn or a lift jump: start the trail afresh
		return
	var last := _trail[_trail.size() - 1]
	while p.distance_to(last) >= TRAIL_STEP:
		last = last.move_toward(p, TRAIL_STEP)
		_trail.append(last)
	while _trail.size() > FOLLOW_GAP * 4 + 2:
		_trail.pop_front()


func merged_in(branch: String) -> bool:
	var repo: GitRepo = level.repo
	return repo.branches.has(branch) and repo.branches.has("main") and repo.is_ancestor(repo.tip(branch), repo.tip("main"))


func _companion(name: String, x: float, branch: String) -> void:
	var col := Pal.LILAC if name == "MIRA" else Pal.SKY_BLUE
	if not merged_in(branch):
		_joined.erase(name)
		var ground := 0.0
		for r in level.islands():
			if x >= r.position.x and x <= r.end.x:
				ground = r.position.y
		# Still on their own path: faded, a little apart from your story, tagged with the branch.
		var pose := "idle0" if int(_time * 1.5 + x) % 2 == 0 else "idle3"
		Sprites.draw_char(self, name, pose, Vector2(x, ground), level.player.position.x < x, 1.0, Color(1, 1, 1, 0.5))
		# Name, and under it the branch their story is on.
		var ty := ground - 50.0
		var tw := maxf(PixelFont.width(name), PixelFont.width(branch))
		draw_rect(Rect2(round(x - tw * 0.5) - 2, ty - 1, tw + 4, 18), Color(Pal.INK, 0.65))
		PixelFont.draw_centered(self, x, ty, name, Color(col, 0.85), 1, Pal.INK)
		PixelFont.draw_centered(self, x, ty + 9, branch, Color(Pal.GREEN, 0.85), 1, Pal.INK)
		if _nearest_friend() == name and absf(level.player.position.x - x) < 44.0 and absf(level.player.position.y - ground) < 40.0:
			_say_line(name, x, ty - 4)
		return
	if not _joined.has(name):
		# Their story just became part of yours: a burst of light, and they fall in behind you.
		_joined[name] = _joined.size()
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
	var tw2 := PixelFont.width(name)
	var ty2 := at.y - 30.0 - 8.0 * order
	draw_rect(Rect2(round(at.x - tw2 * 0.5) - 2, ty2 - 1, tw2 + 4, 9), Color(Pal.INK, 0.5))
	PixelFont.draw_centered(self, at.x, ty2, name, col, 1, Pal.INK)

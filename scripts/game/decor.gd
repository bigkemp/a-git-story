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
	_react_t = maxf(0.0, _react_t - delta)
	queue_redraw()


func _draw() -> void:
	var repo := level.repo
	var def := level.def
	_sign(Vector2(6, level.islands()[0].position.y), "~/hello-world")
	if def.has("branch_board"):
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
	var last_end := -INF
	var lifted := false
	for f in names:
		var at: Vector2 = def.docs[f]
		var half := PixelFont.width(f) * 0.5
		lifted = (at.x - half < last_end + 4.0) and not lifted
		_doc_lift[f] = 10.0 if lifted else 0.0
		if not lifted:
			last_end = at.x + half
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
	for f in def.get("friends", []):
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


## A wooden arrow signpost.
func _signpost(at: Vector2, text: String) -> void:
	var w := PixelFont.width(text) + 8
	draw_rect(Rect2(at.x - 1, at.y - 34, 3, 34), Pal.INK)
	draw_rect(Rect2(at.x, at.y - 34, 1, 34), Pal.WOOD_DARK)
	var board := Rect2(at.x - w * 0.5, at.y - 44, w, 11)
	draw_rect(board.grow(1), Pal.INK)
	draw_rect(board, Pal.WOOD)
	draw_rect(Rect2(board.position, Vector2(board.size.x, 1)), Pal.GOLD)
	PixelFont.draw(self, board.position + Vector2(4, 2), text, Pal.SOIL)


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
	var tex := Sprites.friend(name, pose)
	var facing_left := level.player.position.x < x
	var spot := Rect2(Vector2(x + 6, ground - 16 + hop), Vector2(-12, 16)) if facing_left else Rect2(Vector2(x - 6, ground - 16 + hop), Vector2(12, 16))
	draw_texture_rect(tex, spot, false)
	Gear.draw(self, name, Vector2(x, ground + hop), 1.0, -1 if facing_left else 1, _time)
	var tag_y := ground - 28 + hop - (8.0 if name == "SAM" else 0.0)
	# A small dark plate so the name reads against a roof or a sign behind it.
	var tw := PixelFont.width(name)
	draw_rect(Rect2(round(x - tw * 0.5) - 2, tag_y - 1, tw + 4, 9), Color(Pal.INK, 0.65))
	PixelFont.draw_centered(self, x, tag_y, name, Pal.LILAC if name == "MIRA" else Pal.SKY_BLUE, 1, Pal.INK)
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


func _doc(f: String, at: Vector2, repo: GitRepo) -> void:
	var bob := round(sin(_time * 2.0 + at.x) * 1.0)
	var lift: float = _doc_lift.get(f, 0.0)
	draw_texture(Sprites.doc(), at + Vector2(-4, -11 + bob))
	var state: String = repo.files.get(f, "gone")
	var c := Pal.PAPER_SHADE
	var tag := ""
	if state == "gone":
		# Not in this branch's working tree.
		draw_rect(Rect2(at + Vector2(-5, -12 + bob), Vector2(11, 13)), Color(Pal.VOID, 0.7))
		PixelFont.draw_centered(self, at.x, at.y - 24 - lift + bob, f, Color(Pal.DUSK, 0.5), 1, Pal.INK)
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
	PixelFont.draw_centered(self, at.x, at.y - 24 - lift + bob, f, c, 1, Pal.INK)
	if tag != "":
		draw_rect(Rect2(at + Vector2(3, -14 + bob), Vector2(7, 9)), Pal.INK)
		PixelFont.draw(self, at + Vector2(4, -13 + bob), tag, c)


func _sign(at: Vector2, text: String) -> void:
	var w := PixelFont.width(text) + 8
	draw_rect(Rect2(at.x + 6, at.y - 34, 2, 34), Pal.INK)
	draw_rect(Rect2(at.x + 6, at.y - 34, 1, 34), Pal.WOOD_DARK)
	var board := Rect2(at.x - 2, at.y - 46, w, 13)
	draw_rect(board.grow(1), Pal.INK)
	draw_rect(board, Pal.WOOD)
	draw_rect(Rect2(board.position, Vector2(board.size.x, 1)), Pal.GOLD)
	PixelFont.draw(self, board.position + Vector2(4, 3), text, Pal.SOIL)


## A hanging board with the GitHub repository's address, so the player can read and copy it.
func _url_sign(at: Vector2) -> void:
	var url := GitRepo.REMOTE_URL
	var w := PixelFont.width(url) + 12
	var board := Rect2(at.x, at.y, w, 26)
	board.position.x += round(sin(_time * 1.3) * 1.0)
	for x in [board.position.x + 10, board.end.x - 10]:
		draw_rect(Rect2(x, board.position.y - 40, 1, 40), Pal.STONE_LIGHT)
	draw_rect(Rect2(board.position + Vector2(0, 3), board.size), Pal.INK)
	draw_rect(board.grow(1), Pal.INK)
	draw_rect(board, Pal.NIGHT_1)
	draw_rect(Rect2(board.position, Vector2(board.size.x, 1)), Pal.NIGHT_2)
	PixelFont.draw(self, board.position + Vector2(6, 3), "YOUR GITHUB REPO", Pal.LILAC)
	PixelFont.draw(self, board.position + Vector2(6, 14), url, Pal.WHITE)


## A little terminal post at the edge of the gap the next command builds, with a glowing screen,
## and a bouncing arrow over it while the player still has to walk there.
func _station_marker() -> void:
	var next := level.next_station()
	if next < 0:
		return
	var r: Rect2 = level.stand_rect(next)
	var at := Vector2(r.end.x - 9, r.position.y)
	# A rune stone: the place where words have power.
	var stone := Rect2(at.x - 7, at.y - 22, 15, 22)
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	draw_rect(stone.grow(5), Color(Pal.GREEN, 0.04 + 0.05 * pulse))
	draw_rect(stone.grow(2), Color(Pal.GREEN, 0.06 + 0.07 * pulse))
	# A summoning ring on the ground, its runes turning slowly.
	for i in 14:
		var a := _time * 0.8 + TAU * float(i) / 14.0
		var p := Vector2(at.x + 0.5 + cos(a) * 15.0, at.y - 4.0 + sin(a) * 3.0)
		var front := sin(a) > 0.0
		draw_rect(Rect2(p.round(), Vector2(1 if i % 2 else 2, 1)), Color(Pal.GREEN, (0.75 if front else 0.3) * (0.6 + 0.4 * pulse)))
	draw_rect(stone.grow(1), Pal.INK)
	draw_rect(stone, Pal.STONE_LIGHT)
	# Moss creeping up the stone's foot and a crack across its face.
	draw_rect(Rect2(stone.position.x, stone.end.y - 3, 5, 3), Pal.MOSS_DARK)
	draw_rect(Rect2(stone.position.x, stone.end.y - 5, 2, 2), Pal.MOSS)
	draw_rect(Rect2(stone.end.x - 4, stone.end.y - 2, 3, 2), Pal.MOSS_DARK)
	draw_rect(Rect2(stone.end.x - 5, stone.position.y + 3, 1, 3), Pal.STONE_HI)
	draw_rect(Rect2(stone.end.x - 4, stone.position.y + 6, 1, 2), Pal.STONE_HI)
	draw_rect(Rect2(stone.position.x, stone.position.y, 1, stone.size.y), Pal.STONE_TOP)
	draw_rect(Rect2(stone.end.x - 2, stone.position.y + 1, 2, stone.size.y - 1), Pal.STONE_HI)
	# Rounded top.
	draw_rect(Rect2(stone.position.x - 1, stone.position.y - 1, 2, 2), Color(0, 0, 0, 0))
	draw_rect(Rect2(stone.position.x + 2, stone.position.y - 3, stone.size.x - 4, 3), Pal.INK)
	draw_rect(Rect2(stone.position.x + 3, stone.position.y - 2, stone.size.x - 6, 2), Pal.STONE_LIGHT)
	var screen := Rect2(at.x - 8, at.y - 26, 18, 13)
	var rune := Color(Pal.GREEN, 0.6 + 0.4 * pulse)
	PixelFont.draw(self, Vector2(stone.position.x + 2, stone.position.y + 5), ">", rune)
	if int(_time * 2.0) % 2 == 0:
		draw_rect(Rect2(stone.position.x + 8, stone.position.y + 11, 4, 1), rune)
	draw_rect(Rect2(stone.position.x + 3, stone.position.y + 16, 9, 1), Color(Pal.GREEN, 0.3))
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


func _repo_chain(at: Vector2, count: int, color: Color, label: String) -> void:
	PixelFont.draw_centered(self, at.x, at.y - 2, label, Color(Pal.DUSK, 0.8))
	for i in 3:
		var p := at + Vector2(0, 12 + i * 14)
		if i < 2:
			draw_rect(Rect2(p.x, p.y + 4, 1, 10), Pal.SOIL)
		draw_rect(Rect2(p - Vector2(3, 0), Vector2(7, 7)), Pal.INK)
		draw_rect(Rect2(p - Vector2(2, -1), Vector2(5, 5)), color if i < count else Pal.DARK)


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
	var banner := Rect2(hall.position.x - 4, hall.position.y - 24, hall.size.x + 8, 11)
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
	var pole := Vector2(r.position.x + 92, base_y)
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
	var board := Rect2(at, Vector2(w, 14 + names.size() * 9))
	draw_rect(Rect2(board.position + Vector2(0, 2), board.size), Pal.INK)
	draw_rect(board.grow(1), Pal.INK)
	draw_rect(board, Color(Pal.SOIL, 0.9))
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
	5: {"MIRA": "My ladder tale is on its own path. Bring it home!", "SAM": "The bridge is mine. Merge it too!"},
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
	var c := Color("ff9a5c")
	draw_circle(at, 7, Color(c, 0.10))
	for i in 8:
		var ang := _time * 0.8 + TAU * float(i) / 8.0
		var tip := at + Vector2(cos(ang), sin(ang)) * (4.0 + sin(_time * 5.0 + i))
		draw_line(at, tip.round(), c, 1.0)
	draw_rect(Rect2(at.x - 1, at.y - 1, 3, 3), Pal.PAPER)

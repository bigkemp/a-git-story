class_name Decor
extends Node2D

## Level 1's props: the folder sign, the two files with their git status, the "open the terminal"
## nudge, the commit chain on the local-repo pillar, and GitHub's cloud with its flag.

var level: Level
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var repo := level.repo
	_sign(Vector2(6, 224), "~/hello-world")
	# The two files, standing on the ground with a status tag.
	for f in Level.DOC_SPOTS:
		var at: Vector2 = Level.DOC_SPOTS[f]
		var bob := round(sin(_time * 2.0 + at.x) * 1.0)
		draw_texture(Sprites.doc(), at + Vector2(-4, -11 + bob))
		var state: String = repo.files[f]
		var c := Pal.PAPER_SHADE
		var tag := ""
		if repo.initialized:
			match state:
				"untracked":
					c = Pal.RED
					tag = "?"
				"staged":
					c = Pal.GREEN
					tag = "A"
				"committed":
					c = Pal.SKY_BLUE if repo.is_pushed() else Pal.ORANGE
					tag = "*"
		var label: String = f
		PixelFont.draw_centered(self, at.x, at.y - 24 + bob, label, c, 1, Pal.INK)
		if tag != "":
			draw_rect(Rect2(at + Vector2(3, -14 + bob), Vector2(7, 9)), Pal.INK)
			PixelFont.draw(self, at + Vector2(4, -13 + bob), tag, c)
	# The nudge to open the terminal, until the player has.
	if level.show_terminal_prompt():
		var p := level.player.position + Vector2(0, -56 + round(sin(_time * 3.0) * 2.0))
		var text := "ENTER  >_" if not level.touch_mode else "TAP  >_"
		var w := PixelFont.width(text)
		draw_rect(Rect2(p - Vector2(w * 0.5 + 4, 3), Vector2(w + 8, 13)), Pal.INK)
		draw_rect(Rect2(p - Vector2(w * 0.5 + 3, 2), Vector2(w + 6, 11)), Pal.STONE_HI)
		draw_rect(Rect2(p + Vector2(-2, 10), Vector2(4, 3)), Pal.INK)
		PixelFont.draw_centered(self, p.x, p.y, text, Pal.GREEN)
	_station_marker()
	# The local repo pillar: one node per commit.
	_repo_chain(Vector2(864, 170), repo.commits.size(), Pal.ORANGE, "LOCAL")
	_cloud(repo.is_pushed())


func _sign(at: Vector2, text: String) -> void:
	var w := PixelFont.width(text) + 8
	draw_rect(Rect2(at.x + 6, at.y - 34, 2, 34), Pal.INK)
	draw_rect(Rect2(at.x + 6, at.y - 34, 1, 34), Pal.WOOD_DARK)
	var board := Rect2(at.x - 2, at.y - 46, w, 13)
	draw_rect(board.grow(1), Pal.INK)
	draw_rect(board, Pal.WOOD)
	draw_rect(Rect2(board.position, Vector2(board.size.x, 1)), Pal.GOLD)
	PixelFont.draw(self, board.position + Vector2(4, 3), text, Pal.SOIL)


func _repo_chain(at: Vector2, count: int, color: Color, label: String) -> void:
	PixelFont.draw_centered(self, at.x, at.y - 2, label, Color(Pal.DUSK, 0.8))
	for i in 3:
		var p := at + Vector2(0, 12 + i * 14)
		if i < 2:
			draw_rect(Rect2(p.x, p.y + 4, 1, 10), Pal.SOIL)
		var lit := i < count
		draw_rect(Rect2(p - Vector2(3, 0), Vector2(7, 7)), Pal.INK)
		draw_rect(Rect2(p - Vector2(2, -1), Vector2(5, 5)), color if lit else Pal.DARK)


func _cloud(pushed: bool) -> void:
	var r := Level.CLOUD
	# Puffy cloud body under the walkway.
	var puffs := [[r.position.x + 14, 70, 14], [r.position.x + 40, 76, 18], [r.position.x + 74, 72, 16], [r.position.x + 108, 78, 20], [r.position.x + 146, 72, 16], [r.position.x + 176, 76, 14]]
	for p in puffs:
		_disc(Vector2(p[0], p[1]), p[2] + 1, Pal.INK)
	for p in puffs:
		_disc(Vector2(p[0], p[1]), p[2], Color("c8cbe0"))
	for p in puffs:
		_disc(Vector2(p[0] - 2, p[1] - 3), p[2] - 4, Pal.WHITE)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 2), Pal.INK)
	draw_rect(Rect2(r.position.x, r.position.y + 2, r.size.x, 2), Color("dfe3f0"))
	# GitHub's house: a little hall with a banner.
	var hx := r.position.x + 116
	var base_y := r.position.y
	var hall := Rect2(hx, base_y - 34, 56, 34)
	draw_rect(hall.grow(1), Pal.INK)
	draw_rect(hall, Pal.NIGHT_1)
	draw_rect(Rect2(hall.position, Vector2(hall.size.x, 2)), Pal.NIGHT_2)
	for i in 3:
		draw_rect(Rect2(hall.position.x + 6 + i * 16, hall.position.y + 8, 8, 10), Pal.INK)
		var win := Pal.YELLOW if pushed else Pal.NIGHT_0
		draw_rect(Rect2(hall.position.x + 7 + i * 16, hall.position.y + 9, 6, 8), win)
	draw_rect(Rect2(hall.position.x + 22, hall.end.y - 12, 12, 12), Pal.INK)
	draw_rect(Rect2(hall.position.x + 23, hall.end.y - 11, 10, 11), Pal.WOOD_DARK)
	# Roof.
	for i in 10:
		draw_rect(Rect2(hall.position.x - 4 + i * 3, hall.position.y - 2 - i, hall.size.x + 8 - i * 6, 1), Pal.INK if i == 9 else Pal.RUST)
	# Banner.
	var banner := Rect2(hall.position.x - 6, hall.position.y - 26, hall.size.x + 12, 11)
	draw_rect(banner.grow(1), Pal.INK)
	draw_rect(banner, Pal.PAPER)
	PixelFont.draw_centered(self, banner.get_center().x, banner.position.y + 2, "GITHUB", Pal.SOIL)
	# Flag: lowered until the push lands, then it flies.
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
	# The remote's commit chain, filled in by the push.
	var n := level.repo.pushed_commits
	for i in 3:
		var p := Vector2(r.position.x + 20 + i * 14, base_y - 12)
		if i < 2:
			draw_rect(Rect2(p.x + 4, p.y + 3, 10, 1), Pal.SOIL)
		draw_rect(Rect2(p - Vector2(3, 0), Vector2(7, 7)), Pal.INK)
		draw_rect(Rect2(p - Vector2(2, -1), Vector2(5, 5)), Pal.PURPLE if i < n else Pal.NIGHT_2)
	PixelFont.draw(self, Vector2(r.position.x + 14, base_y - 24), "origin", Color(Pal.DUSK, 0.9))
	# A goal marker.
	if pushed:
		var gx := Level.GOAL_X
		var gy: float = base_y - 18 + round(sin(_time * 4.0) * 2.0)
		draw_texture(Sprites.star(), Vector2(gx - 3, gy))


func _disc(center: Vector2, rad: int, c: Color) -> void:
	for dy in range(-rad, rad + 1):
		var half := int(sqrt(float(rad * rad - dy * dy)))
		draw_rect(Rect2(center.x - half, center.y + dy, half * 2 + 1, 1), c)


## A little terminal post at the edge of the gap the next command builds.
func _station_marker() -> void:
	var repo := level.repo
	var next := -1
	if not repo.initialized:
		next = 0
	elif not level.pieces["remote"].built:
		next = 1
	elif not repo.untracked_files().is_empty() and repo.commits.is_empty():
		next = 2
	elif repo.commits.is_empty():
		next = 3
	elif not repo.is_pushed():
		next = 4
	if next < 0:
		return
	var r: Rect2 = Level.ISLANDS[next]
	var at := Vector2(r.end.x - 9, r.position.y)
	draw_rect(Rect2(at.x - 1, at.y - 14, 3, 14), Pal.INK)
	draw_rect(Rect2(at.x, at.y - 14, 1, 14), Pal.STONE_LIGHT)
	var screen := Rect2(at.x - 8, at.y - 26, 18, 13)
	draw_rect(screen.grow(1), Pal.INK)
	draw_rect(screen, Pal.SOIL)
	var lit := int(_time * 2.0) % 2 == 0
	PixelFont.draw(self, screen.position + Vector2(2, 2), ">", Pal.GREEN)
	if lit:
		draw_rect(Rect2(screen.position + Vector2(9, 8), Vector2(5, 1)), Pal.GREEN)

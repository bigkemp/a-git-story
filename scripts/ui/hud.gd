class_name Hud
extends Control

## The level's heads-up display: the goal at the top left, a live `git status` card at the top
## right, a key hint, and short toasts in the middle.

var repo: GitRepo
var goal := "PUSH TO GITHUB"
var level_name := "LEVEL 1 - FIRST PUSH"
var touch_mode := false
## Shown under the goal on levels that use GitHub, so the address is always in view.
var github_url := ""
var errors := 0
var elapsed := 0.0
var steps_done: Array = []  # labels of built steps, in order
var _toast := ""
var _toast_color := Pal.WHITE
var _toast_t := 0.0
var _toast_len := 1.0
var _time := 0.0
var _intro := 3.0
var pause_rect := Rect2()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func toast(text: String, color: Color = Pal.WHITE, duration: float = 1.6) -> void:
	_toast = text
	_toast_color = color
	_toast_t = duration
	_toast_len = duration


func _process(delta: float) -> void:
	size = get_viewport_rect().size
	_time += delta
	_toast_t -= delta
	_intro -= delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	_draw_goal()
	if not Layout.portrait:
		_draw_status(w)
	if not touch_mode and elapsed < 40.0:
		var hint := "ENTER: TERMINAL   ARROWS/WASD: MOVE   SPACE: JUMP"
		PixelFont.draw(self, Vector2(6, size.y - 11), hint, Color(Pal.PAPER, 0.55), 1, Pal.INK)
	# Intro card.
	if _intro > 0.0:
		var a := clampf(_intro, 0.0, 1.0)
		var cy := size.y * 0.36
		draw_rect(Rect2(0, cy - 4, w, 34), Color(Pal.INK, 0.75 * a))
		PixelFont.draw_title(self, w * 0.5, cy, level_name, Color(Pal.WHITE, a), Color(Pal.GOLD, a), 1 if Layout.portrait else 2)
		PixelFont.draw_centered(self, w * 0.5, cy + 20, "GOAL: " + goal, Color(Pal.GREEN, a), 1, Color(Pal.INK, a))
	if size.y > size.x and not Layout.portrait:
		PixelFont.draw_centered(self, w * 0.5, size.y * 0.5 + 60, "TURN YOUR PHONE SIDEWAYS FOR MORE ROOM", Pal.YELLOW, 1, Pal.INK)
	if _toast_t > 0.0:
		_draw_toast(w)


## A ribbon banner that drops in, holds, then fades: folded tails in a darker shade.
func _draw_toast(w: float) -> void:
	var age := _toast_len - _toast_t
	var a2 := clampf(_toast_t * 2.0, 0.0, 1.0)
	var drop := clampf(age * 8.0, 0.0, 1.0)
	var top := size.y * 0.18 if Layout.portrait else size.y * 0.24
	var ty := round(top - (1.0 - drop) * 10.0 - (1.0 - a2) * 4.0)
	var sc := 1 if Layout.portrait and PixelFont.width(_toast, 2) > w - 40 else 2
	var tw := PixelFont.width(_toast, sc)
	var h := 12 + 7 * sc
	var band := Rect2(round(w * 0.5 - tw * 0.5 - 10), ty - 5, tw + 20, h)
	var dark := Color(_toast_color.darkened(0.55), a2)
	var mid := Color(_toast_color.darkened(0.3), a2)
	var ink := Color(Pal.INK, a2)
	# Tails, tucked behind the band.
	for side in [-1, 1]:
		var tx := band.position.x - 10 if side < 0 else band.end.x + 2
		var tail := Rect2(tx, band.position.y + 4, 8, h)
		draw_rect(tail.grow(1), ink)
		draw_rect(tail, dark)
		var notch_x := tail.position.x if side < 0 else tail.end.x - 3
		draw_rect(Rect2(notch_x, tail.position.y + h * 0.5 - 2, 3, 4), ink)
	draw_rect(Rect2(band.position + Vector2(0, 2), band.size).grow(1), ink)
	draw_rect(band.grow(1), ink)
	draw_rect(band, mid)
	draw_rect(Rect2(band.position, Vector2(band.size.x, 2)), Color(_toast_color.lightened(0.2), a2))
	draw_rect(Rect2(band.position.x, band.end.y - 2, band.size.x, 2), dark)
	# A sparkle sweeping across as it lands.
	if age < 0.6:
		var sx := band.position.x + band.size.x * (age / 0.6)
		draw_rect(Rect2(round(sx), band.position.y + 2, 2, band.size.y - 4), Color(Pal.WHITE, 0.35 * a2))
	PixelFont.draw_centered(self, w * 0.5, ty + 1, _toast, Color(Pal.WHITE, a2), sc, ink)


func _draw_goal() -> void:
	var r := Rect2(4, 4, maxf(150.0, PixelFont.width(goal) + 42.0), 32)
	if Layout.portrait:
		r.size.x = size.x - 8 - (24 if touch_mode else 0)
	_panel(r)
	PixelFont.draw(self, r.position + Vector2(5, 4), "GOAL", Pal.DUSK)
	PixelFont.draw(self, r.position + Vector2(33, 4), goal, Pal.GREEN)
	# One pip per command built so far.
	var x := r.position.x + 5
	var y := r.position.y + 17
	var mins := int(elapsed) / 60
	var secs := int(elapsed) % 60
	PixelFont.draw(self, Vector2(x, y), "%d:%02d" % [mins, secs], Pal.PAPER_SHADE)
	x += 34
	for label in steps_done:
		var c: Color = Pal.COMMAND.get(label, Pal.WHITE)
		draw_rect(Rect2(x, y, 7, 7), Pal.INK)
		draw_rect(Rect2(x + 1, y + 1, 5, 5), c)
		x += 9
	if errors > 0:
		PixelFont.draw_right(self, r.end.x - 5, y, "ERR %d" % errors, Pal.RED)
	if github_url != "":
		var shown := github_url.trim_prefix("https://") if Layout.portrait else github_url
		var g := Rect2(4, r.end.y + 5, PixelFont.width(shown) + 54, 13)
		_panel(g)
		PixelFont.draw(self, g.position + Vector2(5, 3), "GITHUB", Pal.LILAC)
		PixelFont.draw(self, g.position + Vector2(47, 3), shown, Pal.WHITE)
	if touch_mode:
		pause_rect = Rect2(r.end.x + 4, r.position.y, 20, 18)
		_panel(pause_rect)
		draw_rect(Rect2(pause_rect.position + Vector2(7, 5), Vector2(2, 8)), Pal.PAPER)
		draw_rect(Rect2(pause_rect.position + Vector2(11, 5), Vector2(2, 8)), Pal.PAPER)


## The status card as a couple of short lines, for the docked terminal in portrait.
func status_lines() -> Array:
	if repo == null:
		return []
	var top: Array = []
	if not repo.initialized:
		top.append(["not a git repo", Pal.DUSK])
	else:
		top.append([repo.head, Pal.GREEN if repo.head == GitRepo.BRANCH else Pal.TEAL])
		top.append(["commits: %d" % repo.commits.size(), Pal.ORANGE if repo.commits.size() > 0 else Pal.DUSK])
		if github_url != "":
			top.append(["remote: " + (repo.remotes.keys()[0] if not repo.remotes.is_empty() else "-"), Pal.SKY_BLUE if not repo.remotes.is_empty() else Pal.DUSK])
		if repo.merging():
			top.append(["MERGING", Pal.RED])
		elif repo.is_pushed() and github_url != "":
			top.append(["PUSHED", Pal.PURPLE])
	var files_line: Array = []
	var states := repo.files
	for f in states:
		var st: String = states[f]
		var tag := "?"
		var c := Pal.RED
		if not repo.initialized:
			tag = ""
			c = Pal.PAPER_SHADE
		else:
			match st:
				"conflict":
					tag = "U"
				"modified":
					tag = "M"
					c = Pal.ORANGE
				"staged":
					tag = "A"
					c = Pal.GREEN
				"committed":
					tag = "*"
					c = Pal.SKY_BLUE if repo.is_pushed() else Pal.ORANGE
		files_line.append([(tag + " " + f) if tag != "" else f, c])
	return [top, files_line]


func _draw_status(w: float) -> void:
	if repo == null:
		return
	var states := repo.files
	var bw := PixelFont.width(repo.head) + 6
	var cw := maxf(120.0, 92.0 + bw)
	if repo.merging():
		cw = maxf(cw, PixelFont.width("MERGING " + repo.merge_branch) + 12)
	var r := Rect2(w - cw - 4, 4, cw, 40 + states.size() * 9 + (9 if repo.merging() else 0))
	_panel(r)
	var x := r.position.x + 5
	var y := r.position.y + 4
	PixelFont.draw(self, Vector2(x, y), "~/hello-world", Pal.LILAC)
	if repo.initialized:
		var bc := Pal.GREEN if repo.head == GitRepo.BRANCH else Pal.TEAL
		draw_rect(Rect2(r.end.x - bw - 4, y - 1, bw, 9), Pal.shade(bc, 0.5))
		PixelFont.draw(self, Vector2(r.end.x - bw - 1, y), repo.head, Pal.WHITE)
	y += 11
	if repo.merging():
		PixelFont.draw(self, Vector2(x, y), "MERGING " + repo.merge_branch, Pal.RED)
		y += 9
	for f in states:
		var state: String = states[f]
		var tag := "?"
		var c := Pal.RED
		if not repo.initialized:
			tag = " "
			c = Pal.PAPER_SHADE
		elif state == "conflict":
			tag = "U"
			c = Pal.RED
		elif state == "modified":
			tag = "M"
			c = Pal.ORANGE
		elif state == "staged":
			tag = "A"
			c = Pal.GREEN
		elif state == "committed":
			tag = "*"
			c = Pal.SKY_BLUE if repo.is_pushed() else Pal.ORANGE
		PixelFont.draw(self, Vector2(x, y), tag, c)
		PixelFont.draw(self, Vector2(x + 10, y), f, c if repo.initialized else Pal.PAPER_SHADE)
		y += 9
	y += 2
	if not repo.initialized:
		PixelFont.draw(self, Vector2(x, y), "not a git repo", Pal.DUSK)
		return
	var remote_text := "remote: -"
	var rc := Pal.DUSK
	if not repo.remotes.is_empty():
		var n: String = repo.remotes.keys()[0]
		remote_text = "remote: " + n
		rc = Pal.SKY_BLUE
	if github_url != "":
		PixelFont.draw(self, Vector2(x, y), remote_text, rc)
		y += 9
	var commit_text := "commits: %d" % repo.commits.size()
	PixelFont.draw(self, Vector2(x, y), commit_text, Pal.ORANGE if repo.commits.size() > 0 else Pal.DUSK)
	if repo.is_pushed():
		PixelFont.draw_right(self, r.end.x - 5, y, "PUSHED", Pal.PURPLE)


func _panel(r: Rect2) -> void:
	draw_rect(Rect2(r.position + Vector2(0, 2), r.size), Pal.INK)
	draw_rect(r.grow(1), Pal.INK)
	draw_rect(r, Color(Pal.SOIL, 0.92))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Pal.STONE_HI)

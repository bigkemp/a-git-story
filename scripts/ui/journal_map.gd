class_name JournalMap
extends Control

## The journal map: this level's repository drawn as a commit graph. Every sealed page is a
## dot, each branch gets its own lane, and the labels show where branches, the Sky Library's
## copies (origin/...) and banners (tags) point. Opened from the pause menu.

signal back

var repo: GitRepo
var _t := 0.0
var _back: PixelButton


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_back = PixelButton.new("BACK", Pal.ORANGE, 1)
	_back.pressed.connect(func(): back.emit())
	add_child(_back)
	_layout()
	get_viewport().size_changed.connect(_layout)
	_back.grab_focus.call_deferred()


func _layout() -> void:
	var vp := get_viewport_rect().size
	var h := 26.0 if Layout.portrait else 16.0
	_back.size = Vector2(80, h)
	_back.position = Vector2(round(vp.x * 0.5 - 40), round(vp.y - h - 8))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		back.emit()
		get_viewport().set_input_as_handled()


## Lane for each commit: main first, then other branches, then the Library's copies.
func lanes() -> Dictionary:
	var lane := {}
	var order: Array = []
	if repo.branches.has(GitRepo.BRANCH):
		order.append(["b", GitRepo.BRANCH])
	for b in repo.branches:
		if b != GitRepo.BRANCH:
			order.append(["b", b])
	for b in repo.remote_branches:
		order.append(["r", b])
	var next_lane := 0
	for o in order:
		var c: int = repo.tip(o[1]) if o[0] == "b" else int(repo.remote_branches[o[1]])
		var used := false
		while c > 0 and not lane.has(c):
			lane[c] = next_lane
			used = true
			var ps := repo.commit_parents(c)
			c = ps[0] if not ps.is_empty() else 0
		if used:
			next_lane += 1
	return lane


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(Pal.INK, 0.85))
	PixelFont.draw_title(self, vp.x * 0.5, 6, "JOURNAL MAP", Pal.WHITE, Pal.GOLD, 2)
	var box := Rect2(8, 30, vp.x - 16, _back.position.y - 38)
	draw_rect(box.grow(1), Pal.NIGHT_2)
	draw_rect(box, Color(Pal.NIGHT_1, 0.9))
	if repo == null or not repo.initialized or repo.objects.is_empty():
		PixelFont.draw_centered(self, box.get_center().x, box.get_center().y - 10, "NO PAGES SEALED YET", Pal.PAPER_SHADE)
		PixelFont.draw_centered(self, box.get_center().x, box.get_center().y + 2, "commit something to start the map", Pal.DUSK)
		_legend(box)
		return
	var lane := lanes()
	var ids: Array = lane.keys()
	ids.sort()
	var n := ids.size()
	var lanes_n := 1
	for c in ids:
		lanes_n = maxi(lanes_n, lane[c] + 1)
	# Portrait: time runs down the screen. Landscape: left to right.
	var down := Layout.portrait
	var along := (box.size.y - 40.0) if down else (box.size.x - 90.0)
	var step := clampf(along / maxf(1.0, n - 1), 8.0, 44.0 if down else 80.0)
	var across := 22.0
	var origin := box.position + (Vector2(34, 24) if down else Vector2(40, 64))
	if not down:
		# Centre a short history in the frame.
		origin.x = maxf(origin.x, box.get_center().x - step * (n - 1) * 0.5)
	var pos := {}
	for i in n:
		var c: int = ids[i]
		var a := i * step
		var b: float = lane[c] * across
		pos[c] = origin + (Vector2(b, a) if down else Vector2(a, b))
	# Lines from each page to its parents.
	for c in ids:
		for p in repo.commit_parents(c):
			if pos.has(p):
				var col: Color = _lane_col(lane[c])
				draw_line(pos[p], pos[c], Pal.INK, 4.0)
				draw_line(pos[p], pos[c], col, 2.0)
	# The pages themselves; the newest pulses gently.
	var head_tip := repo.tip(repo.head)
	for c in ids:
		var at: Vector2 = pos[c]
		var r := 4.0 if c != head_tip else 5.0 + sin(_t * 5.0)
		draw_circle(at, r + 1.5, Pal.INK)
		draw_circle(at, r, _lane_col(lane[c]) if not repo.cursed(c) else Pal.RED)
		draw_circle(at + Vector2(-1, -1), 1.2, Color(Pal.WHITE, 0.6))
		# The page's message under it, when there is room (landscape).
		var room := int(step / PixelFont.ADVANCE) - 1
		var msg := repo.commit_msg(c)
		if not down and room >= 6 and msg != "":
			if msg.length() > room:
				msg = msg.substr(0, room - 1) + "."
			PixelFont.draw_centered(self, at.x, at.y + 8, msg, Pal.PAPER_SHADE)
	# Labels: branch tips, origin copies, tags.
	var stacks := {}
	for b in repo.branches:
		var c := repo.tip(b)
		if pos.has(c):
			var name: String = ("> " if b == repo.head else "") + b
			_label(pos[c], name, Pal.TEAL if b != repo.head else Pal.GREEN, stacks, c, down)
	for b in repo.remote_branches:
		var c: int = repo.remote_branches[b]
		if pos.has(c):
			_label(pos[c], "origin/" + b, Pal.PURPLE, stacks, c, down)
	for t in repo.tags:
		var c: int = repo.tags[t]
		if pos.has(c):
			_label(pos[c], t, Pal.GOLD, stacks, c, down)
	_legend(box)


func _label(at: Vector2, text: String, col: Color, stacks: Dictionary, c: int, down: bool) -> void:
	var k: int = stacks.get(c, 0)
	stacks[c] = k + 1
	var p := at + (Vector2(9, -4 + k * 9) if down else Vector2(-PixelFont.width(text) * 0.5, -16 - k * 9))
	draw_rect(Rect2(p - Vector2(2, 1), Vector2(PixelFont.width(text) + 4, 9)), Color(Pal.INK, 0.85))
	PixelFont.draw(self, p, text, col)


func _legend(box: Rect2) -> void:
	var y := box.end.y - 30
	var x := box.position.x + 8
	PixelFont.draw(self, Vector2(x, y), "dot = a sealed page (commit)", Pal.DUSK)
	PixelFont.draw(self, Vector2(x, y + 10), "> = where you are", Pal.GREEN)
	PixelFont.draw(self, Vector2(x, y + 20), "origin/ = the Sky Library", Pal.PURPLE)


static func _lane_col(l: int) -> Color:
	return [Pal.ORANGE, Pal.TEAL, Pal.SKY_BLUE, Pal.LILAC, Pal.YELLOW][l % 5]

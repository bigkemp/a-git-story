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
	var box := Rect2(12, 32, vp.x - 24, _back.position.y - 42)
	_parchment(box)
	if repo == null or not repo.initialized or repo.objects.is_empty():
		PixelFont.draw_centered(self, box.get_center().x, box.get_center().y - 10, "NO PAGES SEALED YET", MAP_INK)
		PixelFont.draw_centered(self, box.get_center().x, box.get_center().y + 2, "commit something to start the map", MAP_FADED)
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
	var origin := box.position + (Vector2(26, 24) if down else Vector2(40, 64))
	# Centre a short history in the space above the legend.
	var free_top := box.position.y + (24.0 if down else 30.0)
	var free_bot := box.end.y - 44.0
	if down:
		origin.y = maxf(origin.y, round((free_top + free_bot) * 0.5 - step * (n - 1) * 0.5))
	else:
		origin.x = maxf(origin.x, box.get_center().x - step * (n - 1) * 0.5)
		origin.y = maxf(free_top + 20.0, round((free_top + free_bot) * 0.5 - across * (lanes_n - 1) * 0.5))
	var pos := {}
	for i in n:
		var c: int = ids[i]
		var a := i * step
		var b: float = lane[c] * across
		pos[c] = origin + (Vector2(b, a) if down else Vector2(a, b))
	_lanes_right = origin.x + (lanes_n - 1) * across
	# Lines from each page to its parents.
	for c in ids:
		for p in repo.commit_parents(c):
			if pos.has(p):
				var col: Color = _lane_col(maxi(lane[c], lane[p]))
				# Bend into the other lane over half a step, then run straight along it.
				var pts := PackedVector2Array([pos[p]])
				if lane[c] != lane[p]:
					var h := minf(step * 0.5, 14.0)
					var a: Vector2 = pos[p]
					var b: Vector2 = pos[c]
					if lane[c] > lane[p]:
						pts.append(Vector2(b.x, a.y + h) if down else Vector2(a.x + h, b.y))
					else:
						pts.append(Vector2(a.x, b.y - h) if down else Vector2(b.x - h, a.y))
				pts.append(pos[c])
				draw_polyline(pts, MAP_INK, 4.0)
				draw_polyline(pts, col, 2.0)
	# The pages themselves; the newest pulses gently.
	var head_tip := repo.tip(repo.head)
	for c in ids:
		var at: Vector2 = pos[c]
		var r := 4.0 if c != head_tip else 5.0 + sin(_t * 5.0)
		if c == head_tip:
			draw_circle(at, r + 4.0, Color(Color("38bdf8"), 0.25 + 0.1 * sin(_t * 5.0)))
		draw_circle(at, r + 1.5, MAP_INK)
		draw_circle(at, r, _lane_col(lane[c]) if not repo.cursed(c) else Pal.RED)
		draw_circle(at + Vector2(-1, -1), 1.2, Color(Pal.WHITE, 0.6))
		# The page's message under it, when there is room (landscape).
		var room := int(step / PixelFont.ADVANCE) - 1
		var msg := repo.commit_msg(c)
		if not down and room >= 6 and msg != "":
			if msg.length() > room:
				msg = msg.substr(0, room - 1) + "."
			PixelFont.draw_centered(self, at.x, at.y + 8, msg, MAP_INK)
	# Labels: branch tips, origin copies, tags.
	var stacks := {}
	_label_x = {}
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
	# Upright phones: each page's message on its row, right of its labels.
	if down:
		var lx := origin.x + (lanes_n - 1) * across
		for c in ids:
			var at: Vector2 = pos[c]
			var x: float = maxf(lx + 9.0, _label_x.get(c, 0.0) + 6.0) if _label_x.has(c) else lx + 9.0
			var room := int((box.end.x - 8.0 - x) / PixelFont.ADVANCE)
			var msg := repo.commit_msg(c)
			if room >= 4 and msg != "":
				if msg.length() > room:
					msg = msg.substr(0, room - 1) + "."
				PixelFont.draw(self, Vector2(x, at.y - 4), msg, MAP_INK)
	_legend(box)


var _label_x := {}
var _lanes_right := 0.0


func _label(at: Vector2, text: String, col: Color, stacks: Dictionary, c: int, down: bool) -> void:
	var k: int = stacks.get(c, 0)
	stacks[c] = k + 1
	var p := at + (Vector2(9, -4 + k * 9) if down else Vector2(-PixelFont.width(text) * 0.5, -16 - k * 9))
	if down:
		p.x = maxf(p.x, _lanes_right + 9.0)
	draw_rect(Rect2(p - Vector2(2, 1), Vector2(PixelFont.width(text) + 4, 9)), Color(Pal.INK, 0.85))
	PixelFont.draw(self, p, text, col)
	if k == 0:
		_label_x[c] = p.x + PixelFont.width(text) + 2


func _legend(box: Rect2) -> void:
	var y := box.end.y - 36
	var x := box.position.x + 8
	PixelFont.draw(self, Vector2(x, y), "dot = a sealed page (commit)", MAP_FADED)
	PixelFont.draw(self, Vector2(x, y + 10), "> = where you are", Color("2a7a4a"))
	PixelFont.draw(self, Vector2(x, y + 20), "origin/ = the Sky Library", Color("7a3a9a"))


static func _lane_col(l: int) -> Color:
	return [Color("d0662a"), Color("2a9a8a"), Color("2a78c0"), Color("8a5ac8"), Color("c09020")][l % 5]


const MAP_INK := Color("3b2716")
const MAP_FADED := Color("7a5e40")


## The map is drawn on an old parchment sheet held by two wooden rods, with burnt edges, faint
## grid lines and a compass rose in the corner.
func _parchment(box: Rect2) -> void:
	draw_rect(Rect2(box.position + Vector2(3, 4), box.size), Color(0, 0, 0, 0.5))
	draw_rect(box.grow(1), Color("2a1a10"))
	var bands := 8
	for i in bands:
		var y0: float = box.position.y + floor(box.size.y * i / bands)
		var y1: float = box.position.y + floor(box.size.y * (i + 1) / bands)
		var k := absf(i - (bands - 1) * 0.5) / ((bands - 1) * 0.5)
		draw_rect(Rect2(box.position.x, y0, box.size.x, y1 - y0), Color("ecdcb4").lerp(Color("d4bc8c"), k))
	# Faint survey grid.
	var gx := box.position.x + 12.0
	while gx < box.end.x - 4:
		draw_rect(Rect2(gx, box.position.y + 6, 1, box.size.y - 12), Color(MAP_FADED, 0.12))
		gx += 24.0
	var gy := box.position.y + 12.0
	while gy < box.end.y - 4:
		draw_rect(Rect2(box.position.x + 6, gy, box.size.x - 12, 1), Color(MAP_FADED, 0.12))
		gy += 24.0
	# Burnt, darker edges.
	for i in 4:
		var a := 0.22 - i * 0.05
		draw_rect(Rect2(box.position.x + i, box.position.y, 1, box.size.y), Color("8a5a30", a))
		draw_rect(Rect2(box.end.x - 1 - i, box.position.y, 1, box.size.y), Color("8a5a30", a))
	# Rods top and bottom.
	for ry in [box.position.y - 4, box.end.y - 2]:
		draw_rect(Rect2(box.position.x - 6, ry - 1, box.size.x + 12, 8), Color("1a110a"))
		draw_rect(Rect2(box.position.x - 5, ry, box.size.x + 10, 6), Color("7a5030"))
		draw_rect(Rect2(box.position.x - 5, ry, box.size.x + 10, 2), Color("b07a48"))
		draw_rect(Rect2(box.position.x - 5, ry + 5, box.size.x + 10, 1), Color("4a2e18"))
		for ex in [box.position.x - 9, box.end.x + 5]:
			draw_rect(Rect2(ex - 1, ry - 2, 6, 10), Color("1a110a"))
			draw_rect(Rect2(ex, ry - 1, 4, 8), Color("e0b15a"))
			draw_rect(Rect2(ex, ry - 1, 4, 2), Color("fff2c0"))
	# A little compass rose, top right.
	var cr := Vector2(box.end.x - 18, box.position.y + 24)
	draw_rect(Rect2(cr.x, cr.y - 8, 1, 17), Color(MAP_INK, 0.5))
	draw_rect(Rect2(cr.x - 8, cr.y, 17, 1), Color(MAP_INK, 0.5))
	draw_rect(Rect2(cr.x - 1, cr.y - 6, 3, 5), Color("a8402a", 0.8))
	draw_rect(Rect2(cr - Vector2(1, 1), Vector2(3, 3)), MAP_INK)
	PixelFont.draw(self, cr + Vector2(-2, -17), "N", Color(MAP_INK, 0.7))

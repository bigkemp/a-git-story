class_name Ghosts
extends Node2D

## The rest of the party, drawn as coloured shadows over your own world.
##
## Race: everyone runs the chapter in their own world. Rivals are flat glass silhouettes in their
## own colour (half see-through near you, fainter far away), and the bridges they have summoned
## show as ghost platforms striped in their builders' colours until you build your own.
## Co-op: one shared world, so only the wizards are shadows.
##
## Ten wizards stay readable: shadows on the same spot merge into one with a count, there are at
## most three name tags (the leader with a crown, the rivals just ahead and just behind you), and
## rivals off screen become arrows on the edge with their distance, three a side at most.

const NEAR_A := 0.55
const FAR_A := 0.2
const STACK_X := 7.0
const STACK_Y := 5.0

var level_id := 0
var level: Level
var _shown := {}
var _time := 0.0
var _bridges: Node2D
var _over: Node2D


func _ready() -> void:
	level = get_parent() as Level
	var sh := Shader.new()
	# Flat colour from the draw's modulate, keeping the sprite's own dark ink lines and eyes.
	sh.code = """shader_type canvas_item;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float lum = dot(t.rgb, vec3(0.3, 0.59, 0.11));
	vec3 c = lum < 0.16 ? vec3(0.05, 0.04, 0.08) : tint.rgb;
	COLOR = vec4(c, t.a * tint.a);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	material = mat
	_bridges = Node2D.new()
	_bridges.show_behind_parent = true
	_bridges.draw.connect(_draw_bridges)
	add_child(_bridges)
	_over = Node2D.new()
	_over.z_index = 2
	_over.draw.connect(_draw_over)
	add_child(_over)


func _process(delta: float) -> void:
	_time += delta
	if not Net.party_on():
		if not _shown.is_empty():
			_shown.clear()
			_redraw()
		return
	for id in Net.players:
		var p: Dictionary = Net.players[id]
		if int(p.get("level", -1)) != level_id:
			_shown.erase(id)
			continue
		var at: Vector2 = p.get("pos", Vector2.ZERO)
		# Smooth the 10 Hz updates so friends glide instead of hopping.
		_shown[id] = (_shown[id] as Vector2).lerp(at, minf(1.0, delta * 14.0)) if _shown.has(id) and (_shown[id] as Vector2).distance_to(at) < 80.0 else at
	for id in _shown.keys():
		if not Net.players.has(id):
			_shown.erase(id)
	_redraw()


func _redraw() -> void:
	queue_redraw()
	_bridges.queue_redraw()
	_over.queue_redraw()


func _me() -> Vector2:
	return level.player.position if level and is_instance_valid(level.player) else Vector2.ZERO


## The part of the world on screen (the level view only, not the docked terminal).
func _view() -> Rect2:
	var vp := get_viewport_rect().size
	var h := vp.y
	if level and level.backdrop:
		h -= level.backdrop.bottom_inset
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var a: Vector2 = inv * Vector2.ZERO
	var b: Vector2 = inv * Vector2(vp.x, h)
	return Rect2(a, b - a)


func _alpha(at: Vector2) -> float:
	return clampf(NEAR_A - at.distance_to(_me()) / 700.0, FAR_A, NEAR_A)


## 0..1 along the chapter, from the start to the door; 1 once through it.
func progress_of(at: Vector2, done: bool) -> float:
	if done:
		return 1.0
	if level == null:
		return 0.0
	var a: float = level.def.start.x
	var b: float = level.goal_point().x
	return clampf((at.x - a) / maxf(1.0, b - a), 0.0, 0.999)


func _my_progress() -> float:
	return progress_of(_me(), level != null and level._done)


## Party members in this chapter, best first: [id, progress].
func standings() -> Array:
	var out: Array = []
	for id in _shown:
		var p: Dictionary = Net.players[id]
		var pr := progress_of(_shown[id], bool(p.get("done", false)))
		pr += float((p.get("built", []) as Array).size()) * 0.0001
		out.append([id, pr])
	out.sort_custom(func(a, b): return a[1] > b[1])
	return out


func rank() -> int:
	var mine := _my_progress()
	if level:
		mine += float(level.built_ids().size()) * 0.0001
	var r := 1
	for s in standings():
		if s[1] > mine:
			r += 1
	return r


# --- Figures (drawn through the shadow shader) -------------------------------------------------

## Shadows standing on the same spot, merged: each group is an array of ids, nearest-last.
func _groups() -> Array:
	var ids := _shown.keys()
	ids.sort_custom(func(a, b): return (_shown[a] as Vector2).x < (_shown[b] as Vector2).x)
	var groups: Array = []
	for id in ids:
		var at: Vector2 = _shown[id]
		var last: Array = groups.back() if not groups.is_empty() else []
		if not last.is_empty() and absf((_shown[last[0]] as Vector2).x - at.x) < STACK_X and absf((_shown[last[0]] as Vector2).y - at.y) < STACK_Y:
			last.append(id)
		else:
			groups.append([id])
	return groups


func _draw() -> void:
	if _shown.is_empty():
		return
	var view := _view().grow(12)
	for g in _groups():
		var head: Vector2 = _shown[g[0]]
		if not view.has_point(head):
			continue
		# Up to three silhouettes fanned out behind each other, the rest is the count badge.
		var show: Array = g.slice(maxi(0, g.size() - 3))
		for j in show.size():
			var id = show[j]
			var p: Dictionary = Net.players[id]
			var back := show.size() - 1 - j
			var at: Vector2 = head + Vector2(-back * 2, -back)
			var flip := int(p.get("facing", 1)) < 0
			if str(p.get("pose", "")) == "dead":
				# Struck by blame: a little ash pile in their colour, and a cross above it.
				var col := Color(Net.color_of(id).darkened(0.5), _alpha(at) * 0.9)
				draw_rect(Rect2(at + Vector2(-6, -2), Vector2(12, 2)), col)
				draw_rect(Rect2(at + Vector2(-4, -4), Vector2(8, 2)), col)
				draw_rect(Rect2(at + Vector2(-2, -5), Vector2(4, 1)), col)
				PixelFont.draw_centered(self, at.x, at.y - 18, "X", Color(Pal.RED, _alpha(at)), 1, Color(Pal.INK, _alpha(at)))
				continue
			Sprites.draw_char(self, "", str(p.get("pose", "idle0")), at, flip, 1.0, Color(Net.color_of(id), _alpha(at)))


# --- Ghost bridges (race only) -----------------------------------------------------------------

func _draw_bridges() -> void:
	if Net.coop() or _shown.is_empty() or level == null:
		return
	for d in level.def.pieces:
		var mine: CodePiece = level.pieces.get(d.id)
		if mine == null or mine.built:
			continue
		var by: Array = []
		for id in _shown:
			if d.id in (Net.players[id].get("built", []) as Array):
				by.append(id)
		if by.is_empty():
			continue
		var cols: Array = []
		for id in by.slice(0, 4):
			cols.append(Net.color_of(id))
		var top := INF
		var cx := 0.0
		var span := 0.0
		for r: Rect2 in d.rects:
			_ghost_rect(r, cols)
			if r.position.y < top:
				top = r.position.y
			cx += r.get_center().x * r.size.x
			span += r.size.x
		if by.size() > 1 and span > 0.0:
			_badge(_bridges, cx / span, top - 10, "X%d" % by.size())


func _ghost_rect(r: Rect2, cols: Array) -> void:
	var x := r.position.x
	var i := 0
	while x < r.end.x - 0.5:
		var w := minf(6.0, r.end.x - x)
		_bridges.draw_rect(Rect2(x, r.position.y, w, r.size.y), Color(cols[i % cols.size()], 0.38))
		x += 6.0
		i += 1
	# Dashed rims, so a ghost reads as "not really there" even over a busy background.
	x = r.position.x
	i = 0
	while x < r.end.x - 0.5:
		var c: Color = cols[(i / 3) % cols.size()]
		_bridges.draw_rect(Rect2(x, r.position.y, minf(2.0, r.end.x - x), 1), Color(c, 0.95))
		_bridges.draw_rect(Rect2(x, r.end.y - 1, minf(2.0, r.end.x - x), 1), Color(c, 0.95))
		x += 4.0
		i += 1
	_bridges.draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), Color(cols[0], 0.95))
	_bridges.draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), Color(cols[cols.size() - 1], 0.95))


# --- Labels: counts, three name tags, edge arrows ----------------------------------------------

func _badge(ci: CanvasItem, x: float, y: float, text: String) -> void:
	var w := PixelFont.width(text) + 4
	ci.draw_rect(Rect2(round(x - w * 0.5), round(y), w, 9), Color(Pal.INK, 0.9))
	PixelFont.draw_centered(ci, round(x), round(y) + 1, text, Pal.WHITE)


func _tagged() -> Array:
	var st := standings()
	if st.is_empty():
		return []
	var mine := _my_progress()
	var out: Array = [st[0][0]]
	var ahead = null
	var behind = null
	for s in st:
		if s[1] > mine:
			ahead = s[0]
		elif behind == null:
			behind = s[0]
	for id in [ahead, behind]:
		if id != null and not id in out:
			out.append(id)
	return out


func _draw_over() -> void:
	if _shown.is_empty():
		return
	var view := _view()
	var me := _me()
	var st := standings()
	var leader = st[0][0] if not st.is_empty() else null
	var on_screen := {}
	for g in _groups():
		var head: Vector2 = _shown[g[0]]
		if not view.grow(10).has_point(head):
			continue
		for id in g:
			on_screen[id] = head
		if g.size() > 1:
			_badge(_over, head.x + 9, head.y - 26, str(g.size()))
		# Casting: three dots in their colour, like someone typing.
		var p: Dictionary = Net.players[g[g.size() - 1]]
		if (bool(p.get("typing", false)) or float(p.get("wait", 0.0)) > 0.3) and head.distance_to(me) < 160.0 and not bool(p.get("done", false)):
			var dots := int(_time * 3.0) % 3
			for k in 3:
				_over.draw_rect(Rect2(head.x - 4 + k * 3, head.y - 21, 2, 2), Net.color_of(g[g.size() - 1]) if k <= dots else Color(Pal.NIGHT_2, 0.8))
	# Name tags: leader (crown), just ahead of you, just behind you. Nudged up if they'd overlap.
	var placed: Array = []
	var ids := _tagged()
	ids.sort_custom(func(a, b): return (_shown[a] as Vector2).x < (_shown[b] as Vector2).x)
	for id in ids:
		if not on_screen.has(id):
			continue
		var at: Vector2 = on_screen[id]
		var crown: bool = id == leader and st.size() > 1
		var name := str(Net.players[id].get("name", "?")).to_upper()
		var w := PixelFont.width(name) + 4 + (7 if crown else 0)
		var ty := at.y - 37.0
		var moved := true
		while moved:
			moved = false
			for q in placed:
				if absf(q.x - at.x) < (w + q.z) * 0.5 + 2 and absf(q.y - ty) < 10:
					ty -= 11.0
					moved = true
		placed.append(Vector3(at.x, ty, w))
		var x0: float = roundf(at.x - w * 0.5)
		_over.draw_rect(Rect2(x0, round(ty), w, 10), Color(Pal.INK, 0.85))
		if crown:
			_over.draw_rect(Rect2(x0 + 2, round(ty) + 4, 5, 3), Pal.GOLD)
			for k in [0, 2, 4]:
				_over.draw_rect(Rect2(x0 + 2 + k, round(ty) + 2, 1, 2), Pal.GOLD)
		PixelFont.draw(_over, Vector2(x0 + 2 + (7 if crown else 0), round(ty) + 1), name, Net.color_of(id))
	# Off-screen rivals: chevrons on the edge with how far away they are.
	for side in [-1, 1]:
		var off: Array = []
		for id in _shown:
			var at: Vector2 = _shown[id]
			if (side < 0 and at.x < view.position.x - 4) or (side > 0 and at.x > view.end.x + 4):
				off.append(id)
		off.sort_custom(func(a, b): return absf((_shown[a] as Vector2).x - me.x) < absf((_shown[b] as Vector2).x - me.x))
		var y0 := clampf(me.y - 52.0, view.position.y + 30.0, view.end.y - 50.0)
		for j in mini(3, off.size()):
			var id = off[j]
			var c := Net.color_of(id)
			var y := y0 + j * 11
			var x := view.position.x + 2.0 if side < 0 else view.end.x - 7.0
			var pts := PackedVector2Array([Vector2(x, y + 4), Vector2(x + 5, y), Vector2(x + 5, y + 8)]) if side < 0 \
				else PackedVector2Array([Vector2(x + 5, y + 4), Vector2(x, y), Vector2(x, y + 8)])
			_over.draw_colored_polygon(pts, c)
			var m := "%dM" % roundi(absf((_shown[id] as Vector2).x - me.x) / 16.0)
			if side < 0:
				PixelFont.draw(_over, Vector2(x + 7, y), m, c, 1, Pal.INK)
			else:
				PixelFont.draw_right(_over, x - 2, y, m, c, 1, Pal.INK)
		if off.size() > 3:
			var t := "+%d" % (off.size() - 3)
			if side < 0:
				PixelFont.draw(_over, Vector2(view.position.x + 2, y0 + 34), t, Pal.WHITE, 1, Pal.INK)
			else:
				PixelFont.draw_right(_over, view.end.x - 2, y0 + 34, t, Pal.WHITE, 1, Pal.INK)


# --- The race strip, drawn by the HUD ----------------------------------------------------------

## Height the strip takes, or 0 when there's no race to show.
func strip_height() -> float:
	return 12.0 if Net.party_on() and not Net.coop() and not _shown.is_empty() else 0.0


## A thin bar: every wizard's dot along the chapter, posts as ticks, the door in gold, your rank.
func draw_strip(ci: CanvasItem, y: float, w: float) -> void:
	var label := "#%d/%d" % [rank(), _shown.size() + 1]
	var lw := PixelFont.width(label) + 6
	var x0 := 8.0
	var x1 := w - 8.0 - lw
	ci.draw_rect(Rect2(4, y, w - 8, 11), Color(Pal.INK, 0.72))
	var cy := y + 5.0
	ci.draw_rect(Rect2(x0, cy, x1 - x0, 1), Color(Pal.LILAC, 0.5))
	var px := func(f: float) -> float: return round(x0 + (x1 - x0) * f)
	if level:
		for i in level._stands.size():
			var s: Rect2 = level.stand_rect(i)
			var f := progress_of(Vector2(s.end.x - 8.0, 0), false)
			ci.draw_rect(Rect2(px.call(f), cy - 2, 1, 5), Color(Pal.PAPER_SHADE, 0.8))
	ci.draw_rect(Rect2(px.call(1.0) - 2, cy - 3, 4, 6), Pal.GOLD)
	for s in standings():
		var sx: float = px.call(minf(s[1], 1.0))
		ci.draw_rect(Rect2(sx - 1, cy - 1, 3, 3), Net.color_of(s[0]))
		if str(Net.players.get(s[0], {}).get("pose", "")) == "dead":
			PixelFont.draw_centered(ci, sx, cy + 3, "X", Pal.RED, 1, Pal.INK)
	var me: float = px.call(_my_progress())
	ci.draw_rect(Rect2(me - 2, cy - 2, 5, 5), Pal.INK)
	ci.draw_rect(Rect2(me - 1, cy - 1, 3, 3), Pal.WHITE)
	PixelFont.draw_right(ci, w - 7, y + 2, label, Pal.GOLD)

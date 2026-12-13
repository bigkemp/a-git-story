class_name Backdrop
extends Node2D

## Screen-space night sky behind the level: banded dusk, twinkling stars, a commit graph drawn as
## a constellation, and two rows of hills that drift with the camera.

var camera: Camera2D
## Used instead of a camera on menus: the sky drifts on its own.
var drift := 0.0
## Pixels at the bottom covered by the docked terminal in portrait, set by the level.
var bottom_inset := 0.0
## Screen y of the ground the player stands on (phones held upright): the hills sit on it,
## instead of hiding below the stone. 0 = use the bottom of the screen.
var horizon := 0.0
var _time := 0.0
var _stars: Array = []
var _graph: Array = []
var _clouds: Array = []
var _flies: Array = []
var _towers: Array = []
## Underground: a torchlit brick hall instead of the night sky (trials and riddles).
var dungeon := false
## The sky's mood, which changes as the story goes on: "" (dusk), "aurora", "storm", "dawn", "ember".
var mood := ""
var _last_strike := -1
var _drips: Array = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 70:
		_stars.append([Vector2(rng.randf_range(0, 900), rng.randf_range(0, 170)), rng.randf_range(0, TAU), rng.randi_range(0, 2)])
	for i in 6:
		_clouds.append([rng.randf_range(0, 900), rng.randf_range(50, 120), rng.randi_range(24, 56), rng.randf_range(2.0, 5.0)])
	for i in 14:
		_flies.append([rng.randf_range(0, 900), rng.randf_range(0, 1), rng.randf_range(0, TAU)])
	# A row of server towers on the middle ridge: x, width, height, LED seed.
	var x := 0.0
	while x < 1200.0:
		var w := rng.randi_range(3, 6) * 4
		_towers.append([x, w, rng.randi_range(14, 40), rng.randf() * 100.0])
		x += w + rng.randi_range(2, 7) * 4
	# A little branching commit graph, in sky coordinates.
	_graph = [
		[Vector2(60, 40), Vector2(100, 34)], [Vector2(100, 34), Vector2(140, 46)], [Vector2(140, 46), Vector2(180, 38)],
		[Vector2(100, 34), Vector2(130, 18)], [Vector2(130, 18), Vector2(170, 20)], [Vector2(170, 20), Vector2(180, 38)],
		[Vector2(180, 38), Vector2(220, 30)],
	]


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	if camera and Layout.portrait:
		vp.y -= bottom_inset
		if horizon > 0.0:
			vp.y = clampf(horizon + 34.0, vp.y * 0.45, vp.y)
	var cam := camera.get_screen_center_position() if camera else vp * 0.5 + Vector2(_time * drift, 0)
	if dungeon:
		_dungeon(vp, cam)
		return
	# Banded sky.
	var bands := [Pal.NIGHT_0, Color("221a3a"), Color("2a2044"), Color("33284c"), Pal.NIGHT_1, Color("4a3a62")]
	match mood:
		"aurora":
			bands = [Color("0c0f1e"), Color("111830"), Color("16203a"), Color("1c2944"), Color("22334e"), Color("2b3e58")]
		"storm":
			bands = [Color("14141c"), Color("1a1b24"), Color("20222c"), Color("262a34"), Color("2c313c"), Color("343a46")]
		"dawn":
			bands = [Color("2a2048"), Color("4a3060"), Color("7a4468"), Color("b0606a"), Color("d8886a"), Color("f0b878")]
		"ember":
			bands = [Color("1a0c14"), Color("2a1018"), Color("3e141c"), Color("5a1c1e"), Color("7a2a20"), Color("9a3c22")]
	# A smooth sky: many thin steps between the mood's colours, with a dithered seam on each.
	var steps := 24
	var step_h := vp.y / steps
	for i in steps:
		var t := float(i) / float(steps - 1) * float(bands.size() - 1)
		var k := mini(int(t), bands.size() - 2)
		var c: Color = (bands[k] as Color).lerp(bands[k + 1], t - k)
		var y0 := floorf(i * step_h)
		draw_rect(Rect2(0, y0, vp.x, ceilf(step_h) + 1), c)
		if i > 0:
			var prev: Color = (bands[mini(int(float(i - 1) / float(steps - 1) * float(bands.size() - 1)), bands.size() - 2)] as Color)
			for x in range(0, int(vp.x), 4):
				draw_rect(Rect2(x + (2 if (x / 4) % 2 else 0), y0, 1, 1), c.lerp(prev, 0.5))
	var star_k := clampf(vp.y * 0.72 / 170.0, 1.0, 3.0)
	# Stars, slow parallax.
	for s in _stars:
		var p: Vector2 = Vector2(s[0].x, s[0].y * star_k) - Vector2(cam.x * 0.05, 0)
		p.x = fposmod(p.x, vp.x + 20) - 10
		var tw := 0.5 + 0.5 * sin(_time * 1.5 + s[1])
		var c := Color(Pal.LILAC, 0.35 + 0.5 * tw)
		draw_rect(Rect2(p.round(), Vector2.ONE), c)
		if s[2] == 0 and tw > 0.8:
			draw_rect(Rect2(p.round() + Vector2(-1, 0), Vector2(3, 1)), Color(c, 0.5))
			draw_rect(Rect2(p.round() + Vector2(0, -1), Vector2(1, 3)), Color(c, 0.5))
	if mood != "storm":
		_shooting_stars(vp)
	# The commit-graph constellation.
	var off := Vector2(fposmod(-cam.x * 0.08 + 260, vp.x + 300) - 150, 10)
	for seg in _graph:
		_dotted(seg[0] + off, seg[1] + off, Color(Pal.NIGHT_2, 0.9))
	for seg in _graph:
		for p in seg:
			var q: Vector2 = (p + off).round()
			draw_rect(Rect2(q - Vector2(2, 2), Vector2(5, 5)), Color(Pal.NIGHT_2, 0.9))
			draw_rect(Rect2(q - Vector2(1, 1), Vector2(3, 3)), Color(Pal.LILAC, 0.7))
	# Moon (or a rising sun at dawn, a blood moon in the ember sky).
	# Below the band where the narrator's floating words run, so they never cross the bright disc.
	var moon := Vector2(vp.x * 0.64 - cam.x * 0.02, 74).round()
	if Layout.portrait:
		# Phones: the narrator's words fill the top of the view, so the moon sits lower, off to the side.
		moon = Vector2(vp.x - 22.0 - clampf(cam.x * 0.01, 0.0, 10.0), 62).round()
	if mood == "dawn":
		var sun := Vector2(vp.x * 0.7 - cam.x * 0.02, vp.y - 120).round()
		for r in [40, 30, 22]:
			_disc(sun, r, Color(1.0, 0.85, 0.5, 0.12))
		_disc(sun, 16, Color("ffd890"))
		_disc(sun, 13, Color("fff0c0"))
	elif mood == "ember":
		_disc(moon, 15, Color(0.9, 0.3, 0.2, 0.25))
		_disc(moon, 13, Color("c84a32"))
		_disc(moon + Vector2(4, -3), 9, Color("e0683e"))
	elif mood != "storm":
		_disc(moon, 14, Color("e8dcc0"))
		_disc(moon + Vector2(5, -3), 11, Color("f2ead2"))
		_disc(moon + Vector2(-5, 4), 3, Color("d9c9a8"))
	if mood == "aurora":
		_aurora(vp, cam)
	_dragon(vp)
	_forgetting(vp, cam)
	_fireflies(vp, cam)
	# Drifting clouds, very slow.
	for c in _clouds:
		var cx: float = fposmod(c[0] + _time * c[3] - cam.x * 0.04, vp.x + 120) - 60
		var cw: int = c[2]
		var cy: float = c[1] * vp.y / 272.0
		draw_rect(Rect2(round(cx), round(cy), cw, 4), Color(Pal.NIGHT_2, 0.35))
		draw_rect(Rect2(round(cx + cw * 0.2), round(cy - 3), round(cw * 0.5), 3), Color(Pal.NIGHT_2, 0.3))
		draw_rect(Rect2(round(cx + 4), round(cy + 4), cw - 8, 1), Color(Pal.NIGHT_0, 0.4))
	# Far hills, then a ridge of server towers with blinking lights, then the near hills.
	_hills(cam.x * 0.15, vp, vp.y - 96, 30, Pal.NIGHT_4, 97)
	_haze(vp.y - 92, 22, 0.16)
	_server_city(cam.x * 0.22, vp, vp.y - 74)
	_haze(vp.y - 70, 18, 0.2)
	_hills(cam.x * 0.3, vp, vp.y - 66, 22, Pal.NIGHT_3, 61)
	# Fireflies over the near hills.
	for f in _flies:
		var fx2: float = fposmod(f[0] - cam.x * 0.35 + sin(_time * 0.7 + f[2]) * 10.0, vp.x + 20) - 10
		var fy: float = vp.y - 40 - f[1] * 50.0 + sin(_time * 1.3 + f[2] * 2.0) * 4.0
		var on := 0.5 + 0.5 * sin(_time * 2.5 + f[2] * 3.0)
		if on > 0.3:
			draw_rect(Rect2(round(fx2), round(fy), 1, 1), Color(Pal.YELLOW, on))
	if mood == "storm":
		_storm(vp)
	elif mood == "ember":
		for f in _flies:
			var ax: float = fposmod(f[0] + sin(_time * 0.8 + f[2]) * 14.0 - cam.x * 0.2, vp.x + 20) - 10
			var ay: float = fmod(_time * 10.0 + f[1] * 300.0, vp.y)
			draw_rect(Rect2(round(ax), round(ay), 1, 1), Color(Pal.ORANGE, 0.5))
	# Mist at the bottom.
	draw_rect(Rect2(0, vp.y - 40, vp.x, 40), Color(Pal.NIGHT_3, 0.9))
	draw_rect(Rect2(0, vp.y - 20, vp.x, 20), Color(Pal.VOID, 0.9))
	draw_rect(Rect2(0, vp.y, vp.x, 4000), Pal.VOID)


## A soft band of blue atmospheric haze between two depth planes, thickest at its bottom, so the
## far layers sink back and the playable stone in front pops.
func _haze(top: float, h: int, a: float) -> void:
	var w := get_viewport_rect().size.x
	for i in h:
		var k := float(i) / h
		draw_rect(Rect2(0, round(top + i), w, 1), Color(Color("5a6aa8"), a * k * k))


## A far ridge of castles: towers with battlements, lit windows that flicker, and flags.
func _server_city(scroll: float, vp: Vector2, base: float) -> void:
	var span := 1200.0
	var wall := Color("262650")
	for t in _towers:
		var x: float = round(fposmod(t[0] - scroll, span) - 40.0)
		if x > vp.x or x + t[1] < 0:
			continue
		var w: int = t[1]
		var h: int = t[2]
		var top := base - h
		draw_rect(Rect2(x, top, w, vp.y - top), wall)
		draw_rect(Rect2(x, top, 1, vp.y - top), wall.lightened(0.12))
		draw_rect(Rect2(x + w - 1, top, 1, vp.y - top), wall.darkened(0.2))
		# Battlements.
		for i in range(0, w, 4):
			if (i / 4) % 2 == 0:
				draw_rect(Rect2(x + i, top - 3, 3, 3), wall)
		# Pointed roof on the tall ones, with a flag.
		if h > 30:
			for i in 6:
				draw_rect(Rect2(x + w * 0.5 - 6 + i, top - 4 - i * 2, 12 - i * 2, 2), Color("2e2e60"))
			var fx := x + w * 0.5
			draw_rect(Rect2(fx, top - 22, 1, 8), wall)
			var wave := int(_time * 3.0 + t[3]) % 2
			draw_rect(Rect2(fx + 1, top - 22, 5, 3 - wave), Pal.RUST)
		# Windows: warm, some flickering.
		var row := 0
		for y in range(int(top) + 6, int(base) + 6, 9):
			for i in range(int(w / 6)):
				var seed: float = t[3] + row * 7.0 + i * 3.0
				if fmod(seed, 3.0) < 1.2:
					continue
				var lit := sin(_time * (0.3 + fmod(seed, 0.9)) + seed) > -0.3
				draw_rect(Rect2(x + 2 + i * 6, y, 2, 3), Color(Pal.ORANGE if fmod(seed, 2.0) < 1.0 else Pal.YELLOW, 0.75 if lit else 0.15))
			row += 1


func _hills(scroll: float, vp: Vector2, base: float, amp: float, color: Color, period: float) -> void:
	var x := 0.0
	while x < vp.x + 4:
		var wx := x + scroll
		var h := amp * (0.55 + 0.25 * sin(wx / period) + 0.2 * sin(wx / (period * 0.37) + 1.3))
		# Little server-tower silhouettes poke out of the far row.
		if color == Pal.NIGHT_4 and int(wx / 4.0) % 37 == 0:
			h += 18
		var y := round(base - h)
		draw_rect(Rect2(x, y, 2, vp.y - y), color)
		# A moonlit rim along the ridge line.
		draw_rect(Rect2(x, y, 2, 1), color.lightened(0.18))
		# Pines on the near hills: little stacked triangles.
		if color == Pal.NIGHT_3 and int(wx / 2.0) % 23 == 0:
			var th := 8 + int(wx) % 5
			for k in th:
				var hw := int((k % 4) + k / 3)
				draw_rect(Rect2(x + 1 - hw, y - th + k, hw * 2 + 1, 1), color.darkened(0.15))
			draw_rect(Rect2(x + 1 - 1, y - th - 1, 1, 1), color.lightened(0.1))
		x += 2


func _dotted(a: Vector2, b: Vector2, c: Color) -> void:
	var n := int(a.distance_to(b) / 3.0)
	for i in n:
		var p := a.lerp(b, float(i) / n).round()
		draw_rect(Rect2(p, Vector2.ONE), c)


func _disc(center: Vector2, r: int, c: Color) -> void:
	for dy in range(-r, r + 1):
		var half := int(sqrt(float(r * r - dy * dy)))
		draw_rect(Rect2(center.x - half, center.y + dy, half * 2 + 1, 1), c)


## Now and then a dragon glides across the far sky, wings beating, a spark of fire at its snout.
const DRAGON_EVERY := 34.0
func _dragon(vp: Vector2) -> void:
	var t := fmod(_time + 11.0, DRAGON_EVERY)
	var span := 14.0
	if t > span:
		return
	var k := t / span
	var x := lerpf(vp.x + 30, -40, k)
	var y := 40.0 + sin(k * PI * 2.0) * 8.0 + vp.y * 0.05
	var col := Pal.INK
	var flap := sin(_time * 7.0)
	# Body: a long tapering shape with a curling tail, facing left.
	draw_rect(Rect2(x, y, 14, 3), col)
	draw_rect(Rect2(x - 4, y - 1, 5, 3), col)
	draw_rect(Rect2(x - 6, y, 3, 2), col)
	draw_rect(Rect2(x + 14, y + 1, 8, 2), col)
	draw_rect(Rect2(x + 22, y + 2, 5, 1), col)
	draw_rect(Rect2(x + 26, y + 1, 2, 1), col)
	draw_rect(Rect2(x - 2, y - 3, 1, 2), col)
	draw_rect(Rect2(x - 4, y - 2, 18, 1), Color(Pal.LILAC, 0.35))
	draw_rect(Rect2(x - 5, y, 1, 1), Pal.ORANGE)
	# Wings: up or down with the beat.
	var wy := -7.0 * flap
	# draw_primitive, not a polygon: mid-beat the wing is flat, which a polygon can't triangulate.
	draw_primitive(PackedVector2Array([Vector2(x + 3, y), Vector2(x + 11, y), Vector2(x + 13, y + wy - 3), Vector2(x + 6, y + wy)]), PackedColorArray([col, col, col, col]), PackedVector2Array())
	draw_primitive(PackedVector2Array([Vector2(x + 6, y + wy), Vector2(x + 13, y + wy - 3), Vector2(x + 17, y + wy * 0.6 - 1)]), PackedColorArray([col, col, col]), PackedVector2Array())
	# A puff of fire now and then.
	if fmod(_time, 3.0) < 0.5:
		var f := fmod(_time, 3.0) / 0.5
		draw_rect(Rect2(x - 9 - f * 6, y, 3, 2), Color(Pal.ORANGE, 1.0 - f))
		draw_rect(Rect2(x - 12 - f * 8, y - 1, 2, 2), Color(Pal.YELLOW, 0.8 - f * 0.8))


static func _hash(a: int, b: int) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)


## The dungeon hall: a far brick wall, nearer arches on pillars with torches, swaying chains,
## dripping water and a faint ember glow rising from the depths.
func _dungeon(vp: Vector2, cam: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vp + Vector2(0, 2000)), Color("120e1a"))
	# Far wall: bricks, slow parallax, each a slightly different stone.
	var sx := cam.x * 0.12
	var bw := 16.0
	var bh := 8.0
	var x0 := int(floor(sx / bw)) - 1
	for row in int(vp.y / bh) + 2:
		var off := (bw * 0.5) if row % 2 else 0.0
		for i in int(vp.x / bw) + 3:
			var bx := (x0 + i) * bw + off - sx
			var h := _hash(x0 + i, row)
			var c := Color("2a2236").lerp(Color("372d45"), h)
			if h > 0.93:
				c = Color("2a3a2e")  # moss
			draw_rect(Rect2(round(bx) + 1, row * bh + 1, bw - 1, bh - 1), c)
	# Darker vault near the top.
	for i in 6:
		draw_rect(Rect2(0, i * 6, vp.x, 6), Color(0.04, 0.03, 0.07, 0.6 - i * 0.1))
	# Arches on pillars, nearer.
	var ax := cam.x * 0.3
	var span := 150.0
	var a0 := int(floor(ax / span)) - 1
	for i in 5:
		var px := (a0 + i) * span - ax
		var top := vp.y * 0.28
		# The dark opening between pillars.
		var open := Rect2(px + 18, top + 22, span - 36, vp.y - top)
		draw_rect(open, Color("0b0812"))
		draw_circle(Vector2(open.get_center().x, open.position.y), open.size.x * 0.5, Color("0b0812"))
		# Pillar.
		draw_rect(Rect2(px - 2, top - 30, 22, vp.y), Pal.INK)
		draw_rect(Rect2(px, top - 30, 18, vp.y), Color("3e3450"))
		draw_rect(Rect2(px, top - 30, 3, vp.y), Color("51456a"))
		for k in 12:
			draw_rect(Rect2(px, top - 30 + k * 14, 18, 1), Color("2a2236"))
		# Torch on the pillar: bracket, flame, and a breathing pool of light.
		var tid := a0 + i
		var flick := 0.8 + 0.2 * sin(_time * 9.0 + tid * 1.7) + 0.1 * sin(_time * 23.0 + tid)
		var tc := Vector2(px + 9, top + 14)
		for r in [42.0, 30.0, 18.0]:
			draw_circle(tc, r * flick, Color(1.0, 0.55, 0.2, 0.05))
		draw_rect(Rect2(tc.x - 3, tc.y + 3, 6, 3), Pal.WOOD_DARK)
		draw_rect(Rect2(tc.x - 1, tc.y + 6, 2, 6), Pal.WOOD_DARK)
		var fh := round(5.0 * flick)
		draw_rect(Rect2(tc.x - 2, tc.y + 3 - fh, 4, fh), Pal.ORANGE)
		draw_rect(Rect2(tc.x - 1, tc.y + 4 - fh, 2, fh - 1), Pal.YELLOW)
		# A chain hanging in the arch, swaying.
		var cx := px + span * 0.5
		var sway := sin(_time * 1.2 + tid) * 3.0
		for k in 8:
			var t := k / 8.0
			var lx := cx + sway * t * t
			draw_rect(Rect2(round(lx) - (1 if k % 2 else 0), top + 22 + k * 5, 2 if k % 2 else 1, 4), Color("4a4058"))
	# Drips falling from the vault.
	if _drips.is_empty():
		for i in 8:
			_drips.append([randf_range(0, 900), randf_range(0, 3.0), randf_range(2.5, 4.0)])
	for d in _drips:
		var t: float = fmod(_time + d[1], d[2])
		var dx: float = fposmod(d[0] - cam.x * 0.3, vp.x + 40) - 20
		if t < 0.4:
			draw_rect(Rect2(round(dx), 2, 1, 2), Color(Pal.SKY_BLUE, t / 0.4 * 0.7))
		else:
			var y := 4.0 + (t - 0.4) * (t - 0.4) * 220.0
			if y < vp.y:
				draw_rect(Rect2(round(dx), round(y), 1, 2), Color(Pal.SKY_BLUE, 0.6))
	# Embers rising from the depths, and their glow.
	for i in 5:
		draw_rect(Rect2(0, vp.y - 50 + i * 10, vp.x, 10), Color(0.5, 0.15, 0.1, 0.05 + i * 0.04))
	for f in _flies:
		var ex: float = fposmod(f[0] - cam.x * 0.4 + sin(_time + f[2]) * 6.0, vp.x + 20) - 10
		var ey: float = vp.y - fmod(_time * 14.0 + f[1] * 200.0, 160.0)
		draw_rect(Rect2(round(ex), round(ey), 1, 1), Color(Pal.ORANGE, 0.4 + 0.4 * sin(_time * 3.0 + f[2])))
	draw_rect(Rect2(0, vp.y, vp.x, 2000), Pal.VOID)


## Green and violet curtains of light, slowly rippling.
func _aurora(vp: Vector2, cam: Vector2) -> void:
	for band in 2:
		var col := Color(0.3, 0.95, 0.6, 0.10) if band == 0 else Color(0.6, 0.4, 1.0, 0.08)
		var base := 30.0 + band * 22.0
		var x := 0.0
		while x < vp.x:
			var wx := x + cam.x * 0.03
			var y := base + sin(wx * 0.03 + _time * 0.5 + band) * 10.0 + sin(wx * 0.011 - _time * 0.3) * 8.0
			var h := 26.0 + sin(wx * 0.05 + _time) * 10.0
			draw_rect(Rect2(x, y, 3, h), col)
			draw_rect(Rect2(x, y, 3, 3), Color(col, col.a * 2.2))
			x += 3.0


## Slanting rain, and now and then a flash of lightning.
func _storm(vp: Vector2) -> void:
	for i in 70:
		var rx := fposmod(i * 53.0 - _time * 80.0, vp.x + 40)
		var ry := fposmod(i * 31.0 + _time * 260.0, vp.y)
		draw_line(Vector2(rx, ry), Vector2(rx - 3, ry + 7), Color(0.6, 0.7, 0.9, 0.35))
	var t := fmod(_time, 7.0)
	var strike := int(_time / 7.0)
	if camera and t < 0.12 and strike != _last_strike:
		_last_strike = strike
		Sfx.play("thunder", randf_range(0.85, 1.1))
	if t < 0.12 or (t > 0.2 and t < 0.27):
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.85, 0.85, 1.0, 0.18))
		var bx := vp.x * 0.3 + fmod(floor(_time / 7.0) * 97.0, vp.x * 0.5)
		var y := 0.0
		var x := bx
		while y < vp.y * 0.5:
			var nx := x + randf_range(-6, 6)
			draw_line(Vector2(x, y), Vector2(nx, y + 8), Color(1, 1, 0.9, 0.8), 1.0)
			x = nx
			y += 8.0


## Every few seconds a shooting star streaks down the sky: a bright head, a fading tail and a
## last glint where it burns out. Where and how steep come from the cycle number.
func _shooting_stars(vp: Vector2) -> void:
	for lane in 2:
		var every := 5.5 + lane * 3.1
		var t := _time + lane * 2.3
		var cycle := int(t / every)
		var age := fmod(t, every)
		var life := 0.9
		if age > life + 0.25:
			continue
		var start := Vector2(vp.x * (0.25 + 0.6 * _hash(cycle, lane)), 6 + 40 * _hash(lane, cycle))
		var dir := Vector2(-1.0, 0.35 + 0.3 * _hash(cycle + 7, lane)).normalized()
		var speed := 170.0 + 60.0 * _hash(cycle, lane + 3)
		var f := minf(age, life) / life
		var head := start + dir * speed * minf(age, life)
		if age <= life:
			for j in 16:
				var p := (head - dir * j * 2.2).round()
				var a := (1.0 - j / 16.0) * (1.0 - f * 0.6)
				draw_rect(Rect2(p, Vector2.ONE), Color(Pal.WHITE if j < 3 else Pal.ICE, a))
			draw_rect(Rect2(head.round() - Vector2(1, 0), Vector2(3, 1)), Color(Pal.WHITE, 0.9))
			draw_rect(Rect2(head.round() - Vector2(0, 1), Vector2(1, 3)), Color(Pal.WHITE, 0.9))
		else:
			var g := 1.0 - (age - life) / 0.25
			draw_rect(Rect2(head.round() - Vector2(2, 0), Vector2(5, 1)), Color(Pal.YELLOW, g))
			draw_rect(Rect2(head.round() - Vector2(0, 2), Vector2(1, 5)), Color(Pal.YELLOW, g))


## The Forgetting: a low grey fog that drifts along the far hills, never quite reaching you.
func _forgetting(vp: Vector2, cam: Vector2) -> void:
	var base := vp.y * 0.72
	for layer in 3:
		var y := base + layer * 10.0
		var a := 0.07 + layer * 0.025
		var speed := 6.0 + layer * 5.0
		var x := -fposmod(_time * speed + cam.x * (0.1 + layer * 0.05), 48.0) - 48.0
		while x < vp.x + 48.0:
			var h := 6.0 + 4.0 * sin(x * 0.07 + _time * 0.6 + layer)
			draw_rect(Rect2(x, y - h, 48, h * 2.0), Color(Pal.MIST.darkened(0.35), a))
			x += 24.0


## Fireflies drifting in the gaps between the islands, blinking slowly.
func _fireflies(vp: Vector2, cam: Vector2) -> void:
	if mood in ["storm", "ember"]:
		return
	for i in 14:
		var bx := fposmod(i * 97.0 - cam.x * 0.3 + sin(_time * 0.4 + i) * 20.0, vp.x + 40.0) - 20.0
		var by := vp.y * (0.55 + 0.35 * fposmod(i * 0.37, 1.0)) + sin(_time * 0.9 + i * 1.7) * 8.0
		var blink := 0.5 + 0.5 * sin(_time * (1.2 + (i % 4) * 0.3) + i * 2.1)
		if blink < 0.25:
			continue
		draw_rect(Rect2(Vector2(bx, by).round() - Vector2(1, 1), Vector2(3, 3)), Color(Pal.YELLOW, 0.12 * blink))
		draw_rect(Rect2(Vector2(bx, by).round(), Vector2.ONE), Color(Color("f6f0a0"), 0.85 * blink))

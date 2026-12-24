class_name Backdrop
extends Node2D

## Screen-space scenery behind the level: a dithered sky, twinkling stars, a commit graph drawn as
## a constellation, and painted ranges, towns and forests that drift with the camera at their own
## speeds. Each mood has its own set (painted by tools/art/make_world.py into assets/world/).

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
## Underground: a torchlit brick hall instead of the night sky (trials and riddles).
var dungeon := false
## The sky's mood, which changes as the story goes on: "" (dusk), "aurora", "storm", "dawn", "ember".
var mood := ""
var _last_strike := -1
var _drips: Array = []

const TILE := 640.0
const CLOUDS: Texture2D = preload("res://assets/world/clouds.png")
const MOON: Texture2D = preload("res://assets/world/moon.png")
const GLOW: Texture2D = preload("res://assets/world/glow.png")
const SKY: Shader = preload("res://scripts/art/sky.gdshader")
const BANDS := {
	"": ["15102c", "1f1740", "302354", "4b3068", "6e3f74", "96566f"],
	"aurora": ["070b1c", "0b1530", "102444", "173a58", "225468", "347476"],
	"storm": ["0e0f15", "161820", "20232d", "2c313c", "3b424e", "4c5560"],
	"dawn": ["2c2054", "563468", "94506e", "d0746a", "f0a070", "ffd694"],
	"ember": ["12080f", "260c15", "46141b", "722420", "a63e24", "d8682c"],
}
const DEEP := {"": "120f20", "aurora": "0b1523", "storm": "0c0d12", "dawn": "211632", "ember": "0e070b"}
var _sky: Node2D
var _air: Node2D            # additive glows: moonlight, lit windows, lava
var _far: Texture2D
var _far_lit: Texture2D
var _mid: Texture2D
var _mid_lit: Texture2D
var _near: Texture2D
var _near_lit: Texture2D
var _loaded := "none"
var _vp := Vector2.ZERO
var _cam := Vector2.ZERO


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 90:
		_stars.append([Vector2(rng.randf_range(0, 900), rng.randf_range(0, 170)), rng.randf_range(0, TAU), rng.randi_range(0, 2)])
	for i in 7:
		_clouds.append([rng.randf_range(0, 900), rng.randf_range(18, 96), rng.randi_range(0, 3), rng.randf_range(1.5, 4.5)])
	for i in 14:
		_flies.append([rng.randf_range(0, 900), rng.randf_range(0, 1), rng.randf_range(0, TAU)])
	# A little branching commit graph, in sky coordinates.
	_graph = [
		[Vector2(60, 40), Vector2(100, 34)], [Vector2(100, 34), Vector2(140, 46)], [Vector2(140, 46), Vector2(180, 38)],
		[Vector2(100, 34), Vector2(130, 18)], [Vector2(130, 18), Vector2(170, 20)], [Vector2(170, 20), Vector2(180, 38)],
		[Vector2(180, 38), Vector2(220, 30)],
	]
	_sky = Node2D.new()
	_sky.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = SKY
	_sky.material = m
	_sky.draw.connect(func(): _sky.draw_rect(Rect2(Vector2.ZERO, _vp), Color.WHITE))
	add_child(_sky)
	_air = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_air.material = add
	_air.draw.connect(_draw_air)
	add_child(_air)


## The painted layers of the current mood (or the dungeon's halls).
func _load_set() -> void:
	var key := "dungeon" if dungeon else ("dusk" if mood == "" else mood)
	if key == _loaded:
		return
	_loaded = key
	var get_tex := func(part: String) -> Texture2D:
		var path := "res://assets/world/%s_%s.png" % [key, part]
		return load(path) if ResourceLoader.exists(path) else null
	_far = get_tex.call("far")
	_far_lit = get_tex.call("far_lit")
	_mid = get_tex.call("mid")
	_mid_lit = get_tex.call("mid_lit")
	_near = get_tex.call("near")
	_near_lit = get_tex.call("near_lit")
	if not dungeon:
		var cols := PackedVector3Array()
		for c in BANDS[mood]:
			var k := Color(c)
			cols.append(Vector3(k.r, k.g, k.b))
		(_sky.material as ShaderMaterial).set_shader_parameter("bands", cols)
	_sky.visible = not dungeon


func _draw() -> void:
	_load_set()
	var vp := get_viewport_rect().size
	if camera and Layout.portrait:
		vp.y -= bottom_inset
		if horizon > 0.0:
			vp.y = clampf(horizon + 34.0, vp.y * 0.45, vp.y)
	var cam := camera.get_screen_center_position() if camera else vp * 0.5 + Vector2(_time * drift, 0)
	if vp != _vp:
		_vp = vp
		_sky.queue_redraw()
		(_sky.material as ShaderMaterial).set_shader_parameter("height", maxf(120.0, vp.y - 60.0))
	_cam = cam
	_air.queue_redraw()
	if dungeon:
		_dungeon(vp, cam)
		return
	var star_k := clampf(vp.y * 0.72 / 170.0, 1.0, 3.0)
	# Stars, slow parallax. They drown in the light of a dawn sky and the storm's cloud.
	var star_a := 0.35 if mood == "dawn" else 0.0 if mood == "storm" else 0.5 if mood == "ember" else 1.0
	if star_a > 0.0:
		for s in _stars:
			var p: Vector2 = Vector2(s[0].x, s[0].y * star_k) - Vector2(cam.x * 0.05, 0)
			p.x = fposmod(p.x, vp.x + 20) - 10
			var tw := 0.5 + 0.5 * sin(_time * 1.5 + s[1])
			var c := Color(Pal.LILAC, (0.35 + 0.5 * tw) * star_a)
			draw_rect(Rect2(p.round(), Vector2.ONE), c)
			if s[2] == 0 and tw > 0.8:
				draw_rect(Rect2(p.round() + Vector2(-1, 0), Vector2(3, 1)), Color(c, 0.5 * star_a))
				draw_rect(Rect2(p.round() + Vector2(0, -1), Vector2(1, 3)), Color(c, 0.5 * star_a))
		_shooting_stars(vp)
		# The commit-graph constellation.
		var off := Vector2(fposmod(-cam.x * 0.08 + 260, vp.x + 300) - 150, 10)
		for seg in _graph:
			_dotted(seg[0] + off, seg[1] + off, Color(Pal.LILAC, 0.3 * star_a))
		for seg in _graph:
			for p in seg:
				var q: Vector2 = (p + off).round()
				draw_rect(Rect2(q - Vector2(1, 1), Vector2(3, 3)), Color(Pal.LILAC, 0.6 * star_a))
	if mood == "dawn":
		# A rising sun, half behind the peaks.
		var sun := _sun(vp, cam)
		_disc(sun, 19, Color("ffd890"))
		_disc(sun, 16, Color("fff0c0"))
	elif mood != "storm":
		draw_texture(MOON, _moon(vp, cam) - Vector2(20, 20), Color("e8684a") if mood == "ember" else Color("d8f0ff") if mood == "aurora" else Color.WHITE)
	if mood == "aurora":
		_aurora(vp, cam)
	_dragon(vp)
	_draw_clouds(vp, cam)
	# The painted land, far to near, each sinking into a band of mist.
	_strip(self, _far, cam.x * 0.1, vp.y - 50.0)
	_forgetting(vp, cam)
	_strip(self, _mid, cam.x * 0.2, vp.y - 24.0)
	if mood == "storm":
		_lightning(vp)
	_strip(self, _near, cam.x * 0.34, vp.y)
	_fireflies(vp, cam)
	# Below the painted land (an upright phone looks down into the gaps): dark slopes into the fog.
	# Starts on the strip's own whole-pixel bottom row, or a line of sky shows through on phones.
	var deep := Color(DEEP[mood])
	var land_end := round(vp.y)
	for i in 8:
		draw_rect(Rect2(0, land_end + i * 14.0, vp.x, 14.0 if i < 7 else 4000.0), deep.darkened(i * 0.05))


## A layer that repeats sideways, standing with its bottom row on `bottom`.
func _strip(on: CanvasItem, tex: Texture2D, scroll: float, bottom: float, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var w := float(tex.get_width())
	var x := round(-fposmod(scroll, w))
	while x < _vp.x:
		on.draw_texture(tex, Vector2(x, round(bottom - tex.get_height())), tint)
		x += w


func _moon(vp: Vector2, cam: Vector2) -> Vector2:
	# Below the band where the narrator's floating words run, so they never cross the bright disc.
	if Layout.portrait:
		return Vector2(vp.x - 24.0 - clampf(cam.x * 0.01, 0.0, 10.0), 68).round()
	return Vector2(vp.x * 0.64 - cam.x * 0.02, 76).round()


func _sun(vp: Vector2, cam: Vector2) -> Vector2:
	return Vector2(vp.x * 0.7 - cam.x * 0.02, vp.y - 128).round()


## Light added on top of the paint: the moon's halo, windows, lava, and lightning's glare.
func _draw_air() -> void:
	var vp := _vp
	var cam := _cam
	var breathe := 0.85 + 0.15 * sin(_time * 1.3)
	if dungeon:
		_strip(_air, _far_lit, cam.x * 0.12, vp.y, Color(1, 1, 1, 0.25))
		for t in _torches:
			for r in [64.0, 34.0]:
				_glow(t[0], r * t[1], Color("ff8c3a"), 0.26)
		return
	if mood == "dawn":
		_glow(_sun(vp, cam), 150.0, Color("ffb060"), 0.5)
		_glow(_sun(vp, cam), 56.0, Color("fff0c0"), 0.4)
	elif mood != "storm":
		var mc := Color("ff5a3a") if mood == "ember" else Color("8ad8ff") if mood == "aurora" else Color("b8a8ff")
		_glow(_moon(vp, cam), 84.0, mc, 0.3 * breathe)
	_strip(_air, _far_lit, cam.x * 0.1, vp.y - 50.0, Color(1, 1, 1, 0.55 * breathe))
	_strip(_air, _near_lit, cam.x * 0.34, vp.y, Color(1, 1, 1, 0.6 * breathe))
	# The horizon's own light, pooled behind the hills.
	var hc: Color = {"": Color("7a4a8a"), "aurora": Color("2f8a86"), "storm": Color("38424e"), "dawn": Color("c86a50"), "ember": Color("a83818")}.get(mood, Color("7a4a8a"))
	for i in 5:
		_air.draw_rect(Rect2(0, vp.y - 78.0 + i * 9.0, vp.x, 9.0), Color(hc, 0.02 + 0.018 * i))
	if _glare > 0.0:
		_air.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.5, 0.56, 0.75, 0.42 * _glare))


func _glow(at: Vector2, r: float, c: Color, a: float) -> void:
	_air.draw_texture_rect(GLOW, Rect2((at - Vector2(r, r)).round(), Vector2(r, r) * 2.0), false, Color(c, a))


func _draw_clouds(vp: Vector2, cam: Vector2) -> void:
	var tint: Color = {"": Color("8a5a90"), "aurora": Color("4a7c92"), "storm": Color("4a515e"), "dawn": Color("ffc8a0"), "ember": Color("5a2420")}.get(mood, Color("8a5a90"))
	var heavy := mood == "storm"
	for i in _clouds.size():
		var c: Array = _clouds[i]
		var x: float = round(fposmod(c[0] + _time * c[3] * (3.0 if heavy else 1.0) - cam.x * 0.04, vp.x + 160.0) - 140.0)
		var y: float = round(c[1] * vp.y / 272.0 * (0.6 if heavy else 1.0))
		draw_texture_rect_region(CLOUDS, Rect2(x, y, 128, 36), Rect2(0, int(c[2]) * 36, 128, 36), Color(tint, 0.85 if heavy else 0.42))
		if heavy:
			# Storm cover: a second, darker bank above.
			draw_texture_rect_region(CLOUDS, Rect2(x - 50, y - 24, 192, 54), Rect2(0, ((int(c[2]) + 1) % 4) * 36, 128, 36), Color(tint.darkened(0.35), 0.9))


var _torches: Array = []   # [screen position, size] of the hall's torches this frame


## The dungeon: a far vaulted wall with moonlit windows, and nearer arches on torchlit pillars.
func _dungeon(vp: Vector2, cam: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vp + Vector2(0, 2000)), Color("0c0914"))
	_strip(self, _far, cam.x * 0.12, vp.y)
	if vp.y > 272.0:
		_strip(self, _far, cam.x * 0.12, vp.y - 272.0)
	draw_rect(Rect2(0, 0, vp.x, vp.y), Color(0.04, 0.03, 0.08, 0.3))
	if vp.y > 272.0:
		draw_rect(Rect2(0, 0, vp.x, vp.y - 272.0), Color("0c0914"))
	_strip(self, _near, cam.x * 0.3, vp.y)
	_torches.clear()
	var w := 176.0
	var x := -fposmod(cam.x * 0.3, w) - w
	var id := int(floor(cam.x * 0.3 / w)) - 1
	while x < vp.x + w:
		# A torch on each pillar (they stand where one arch meets the next).
		var tc := Vector2(round(x), vp.y - 272.0 + 122.0)
		var flick := 0.86 + 0.1 * sin(_time * 9.0 + id * 1.7) + 0.06 * sin(_time * 23.0 + id)
		_torches.append([tc, flick])
		draw_rect(Rect2(tc.x - 4, tc.y + 3, 8, 2), Pal.INK)
		draw_rect(Rect2(tc.x - 3, tc.y + 3, 6, 1), Color("8a8a9a"))
		draw_rect(Rect2(tc.x - 2, tc.y + 5, 4, 8), Pal.INK)
		draw_rect(Rect2(tc.x - 1, tc.y + 5, 2, 7), Pal.WOOD)
		Flame.draw(self, tc + Vector2(0, 3), _time + id * 1.3, 1.3)
		# A chain hanging in the arch, swaying.
		var sway := sin(_time * 1.2 + id) * 3.0
		for k in 11:
			var t := k / 10.0
			var lx := x + w * 0.5 + sway * t * t
			draw_rect(Rect2(round(lx) - (1 if k % 2 else 0), tc.y - 88.0 + k * 5, 2 if k % 2 else 1, 4), Color("4a4058"))
		x += w
		id += 1
	# Drips falling from the vault.
	if _drips.is_empty():
		for i in 8:
			_drips.append([randf_range(0, 900), randf_range(0, 3.0), randf_range(2.5, 4.0)])
	for d in _drips:
		var t: float = fmod(_time + d[1], d[2])
		var dx: float = fposmod(d[0] - cam.x * 0.3, vp.x + 40) - 20
		var y := 4.0 + maxf(0.0, t - 0.4) * maxf(0.0, t - 0.4) * 220.0
		if y < vp.y:
			draw_rect(Rect2(round(dx), round(y), 1, 2), Color(Pal.SKY_BLUE, 0.6 * minf(1.0, t / 0.4)))
	draw_rect(Rect2(0, vp.y, vp.x, 2000), Pal.VOID)


var _glare := 0.0


## Now and then lightning forks down behind the ruins and lights the whole sky.
func _lightning(vp: Vector2) -> void:
	var t := fmod(_time, 7.0)
	var strike := int(_time / 7.0)
	if camera and t < 0.12 and strike != _last_strike:
		_last_strike = strike
		Sfx.play("thunder", randf_range(0.85, 1.1))
	_glare = 1.0 if t < 0.1 else 0.75 if t > 0.18 and t < 0.24 else maxf(0.0, 0.5 - (t - 0.24) * 1.6) if t >= 0.24 else 0.2
	if t > 0.3:
		return
	var x := vp.x * (0.2 + 0.6 * _hash(strike, 3))
	var y := 0.0
	var k := 0
	var end := vp.y - 70.0
	while y < end:
		var nx := x + (_hash(strike, k) - 0.5) * 15.0
		_bolt(Vector2(x, y), Vector2(nx, y + 9.0), 1.0 - t * 2.0)
		if _hash(strike, k + 50) > 0.8:
			var bx := nx
			for j in 4:
				var bn := bx + (_hash(k, j + strike) - 0.2) * 10.0 * (1 if k % 2 else -1)
				_bolt(Vector2(bx, y + 9.0 + j * 6.0), Vector2(bn, y + 15.0 + j * 6.0), 0.6 - j * 0.12)
				bx = bn
		x = nx
		y += 9.0
		k += 1


func _bolt(a: Vector2, b: Vector2, k: float) -> void:
	var n := int(b.y - a.y)
	for i in n:
		var p := a.lerp(b, float(i) / n).round()
		draw_rect(Rect2(p - Vector2(1, 0), Vector2(3, 1)), Color(Color("7a9ce8"), 0.5 * k))
		draw_rect(Rect2(p, Vector2.ONE), Color(1, 1, 1, k))


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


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


## Curtains of light, slowly rippling: a bright hem, and rays fading upward from it.
func _aurora(vp: Vector2, cam: Vector2) -> void:
	for band in 3:
		var col: Color = [Color("4af0a0"), Color("48d8d0"), Color("9a78ff")][band]
		var base := 62.0 + band * 15.0 + (vp.y - 272.0) * 0.12
		var x := 0.0
		while x < vp.x:
			var wx := x + cam.x * 0.03 + band * 90.0
			var y := round(base + sin(wx * 0.021 + _time * 0.35 + band) * 13.0 + sin(wx * 0.008 - _time * 0.2) * 9.0)
			var ray := 0.5 + 0.5 * sin(wx * 0.16 + sin(wx * 0.05 + _time * 0.6) * 3.0 + band * 2.0)
			var h := 20.0 + ray * 30.0
			var fade := 0.55 + 0.45 * sin(wx * 0.013 + _time * 0.25 + band * 1.9)
			for k in 4:
				draw_rect(Rect2(x, y - h * (k + 1) / 4.0, 2, ceilf(h / 4.0)), Color(col, (0.17 - k * 0.04) * fade * (0.5 + 0.5 * ray)))
			draw_rect(Rect2(x, y, 2, 1), Color(col.lightened(0.4), 0.4 * fade))
			x += 2.0

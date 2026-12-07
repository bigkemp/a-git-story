class_name Campfire
extends Node2D

## The title screen's scene (P picked "Campfire", 2026-12-07): a night valley, a road climbing to
## a castle labelled origin with commits lighting up as a push travels along it, and a crackling
## fire. Only your own wizard sits at the fire; everyone who joins your party comes and sits around
## it too, robed in their party colour (up to 10).
##
## Drawn in the mock's own coordinates (480x272 on desktop, 240x520 on an upright phone) and
## stretched to the screen; the still parts are baked once into a texture.

const D := {"W": 480.0, "H": 272.0, "hor": 168.0, "ground": 234.0, "castle": Vector2(232, 116), "fire": Vector2(356, 233),
	"moon": Vector2(424, 42), "trees": [[8, 60], [22, 46], [466, 58], [452, 44], [182, 30], [198, 22]]}
const P := {"W": 240.0, "H": 520.0, "hor": 262.0, "ground": 334.0, "castle": Vector2(120, 196), "fire": Vector2(124, 333),
	"moon": Vector2(196, 132), "trees": [[6, 54], [20, 40], [234, 50], [220, 36]]}

var _t := 0.0
var _bg: ImageTexture
var _bg_key := ""
var _road: PackedVector2Array = []
var _stars: Array = []


func L() -> Dictionary:
	return P if Layout.portrait else D


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var l := L()
	var vp := get_viewport_rect().size
	# Keep the mock's width; stretch height on phones so the ground sits in the same place.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(vp.x / l.W, vp.y / l.H))
	_bake(l)
	draw_texture(_bg, Vector2.ZERO)
	_draw_stars(l)
	_draw_moon(l.moon, 9)
	_draw_castle(l.castle)
	PixelFont.draw_outlined(self, Vector2(l.castle.x - PixelFont.width("origin") * 0.5, l.castle.y - 38 + round(sin(_t / 0.6))), "origin", Color("7fe3c0"))
	_draw_push()
	_draw_party(l, true)
	_draw_fire(l.fire)
	_draw_party(l, false)
	draw_set_transform(Vector2.ZERO)


# --- Still background, baked once per layout ------------------------------------------------------

func _bake(l: Dictionary) -> void:
	var key := "p" if Layout.portrait else "d"
	if key == _bg_key:
		return
	_bg_key = key
	var w := int(l.W)
	var h := int(l.H)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hor: float = l.hor
	var ground: float = l.ground
	# Sky in dithered bands, violet at the top to dusky rose at the horizon.
	var cols := ["120e2a", "181336", "201844", "2b1d52", "3a2260", "4e2a68", "673370", "7e3d70"]
	var bh := (hor + 10.0) / cols.size()
	for i in cols.size():
		img.fill_rect(Rect2i(0, int(i * bh), w, int(ceil(bh)) + 1), Color(cols[i]))
	for i in range(1, cols.size()):
		var yy := int(i * bh)
		for r in 3:
			var x := r % 2
			while x < w:
				img.set_pixel(x, mini(h - 1, yy + r), Color(cols[i - 1]))
				x += 2 + r
	_ridge(img, hor - 6.0, 26.0, 1.3, Color("2e1f55"), [0.011, 0.027, 0.06])
	_ridge(img, hor + 10.0, 18.0, 4.1, Color("24194a"), [0.016, 0.04, 0.09])
	# The castle hill.
	var c: Vector2 = l.castle
	for x in w:
		var d := (x - c.x) / (w * 0.36)
		var top := c.y + 14.0 + d * d * 90.0 + sin(x * 0.09) * 1.5
		var y0 := int(round(minf(top, ground)))
		img.fill_rect(Rect2i(x, y0, 1, h - y0), Color("1d1640"))
	_ridge(img, ground - 14.0, 8.0, 2.2, Color("171233"), [0.02, 0.05, 0.11])
	img.fill_rect(Rect2i(0, int(ground), w, h - int(ground)), Color("120e28"))
	for x in w:
		img.fill_rect(Rect2i(x, int(ground), 1, 1 + (1 if (x * 7) % 3 == 0 else 0)), Color("1f2a3e"))
		if x % 3 == 0 and (x * 13) % 7 < 3:
			img.set_pixel(x, int(ground) - 1, Color("2c3b4e"))
	for tr in l.trees:
		_pine(img, int(tr[0]), int(ground) + 2, int(tr[1]), Color("0c0920") if tr[1] > 40 else Color("150f30"))
	# The road from the camp up to the castle gate.
	var f: Vector2 = l.fire
	var k := 1.0 if not Layout.portrait else 0.4
	var k2 := 1.0 if not Layout.portrait else 0.6
	var p0 := Vector2(f.x - 8, ground)
	var p3 := Vector2(c.x, c.y + 14)
	var c1 := Vector2(p0.x - 70 * k, p0.y - 10)
	var c2 := Vector2(p3.x + 70 * k2, p3.y + 34)
	_road = PackedVector2Array()
	for i in 121:
		var t := i / 120.0
		var u := 1.0 - t
		_road.append(p0 * u * u * u + c1 * 3 * u * u * t + c2 * 3 * u * t * t + p3 * t * t * t)
	for p in _road:
		var rw := maxi(1, int(round(3.0 * (p.y - c.y) / (ground - c.y))))
		img.fill_rect(Rect2i(int(round(p.x - rw * 0.5)), int(round(p.y)), rw, 1), Color("2f2652"))
	_bg = ImageTexture.create_from_image(img)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_stars.clear()
	for i in (110 if not Layout.portrait else 130):
		_stars.append([rng.randi_range(0, w - 1), rng.randi_range(0, int(hor) - 20), rng.randf(), rng.randf() * TAU])


func _ridge(img: Image, base: float, amp: float, seed: float, col: Color, f: Array) -> void:
	for x in img.get_width():
		var hh := base - amp * (0.55 * sin(x * f[0] + seed) + 0.3 * sin(x * f[1] + seed * 2.1) + 0.15 * sin(x * f[2] + seed * 3.7))
		var y0 := int(round(hh))
		img.fill_rect(Rect2i(x, y0, 1, img.get_height() - y0), col)


func _pine(img: Image, cx: int, base: int, h: int, col: Color) -> void:
	for j in h:
		var t := float(j) / h
		var hw := int(round((1.0 - t) * h * 0.34 * (1.0 - 0.35 * ((j % 5) / 5.0))))
		img.fill_rect(Rect2i(cx - hw, base - j, 2 * hw + 1, 1), col)


# --- Living parts ---------------------------------------------------------------------------------

func _draw_stars(l: Dictionary) -> void:
	for s in _stars:
		var tw := sin(_t / 0.7 + float(s[3]))
		var k: float = s[2]
		var col := Color.WHITE if k > 0.9 else Color("c8c4ff") if k > 0.55 else Color("8d8fbf")
		col.a = 1.0 if k > 0.9 else 0.55 + 0.45 * tw
		draw_rect(Rect2(s[0], s[1], 1, 1), col)
		if k > 0.97 and tw > 0.4:
			for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				draw_rect(Rect2(Vector2(s[0], s[1]) + o, Vector2.ONE), Color(1, 1, 1, 0.5))


func _disc(c: Vector2, r: int, col: Color) -> void:
	for j in range(-r, r + 1):
		var hw := int(round(sqrt(float(r * r - j * j))))
		draw_rect(Rect2(round(c.x) - hw, round(c.y) + j, 2 * hw + 1, 1), col)


func _glow(c: Vector2, r: float, col: Color, a: float, steps: int) -> void:
	for k in steps:
		_disc(c, int(round(r * (1.0 - float(k) / steps))), Color(col, a))


func _draw_moon(c: Vector2, r: int) -> void:
	_glow(c, r + 12, Color("ffecbe"), 0.035, 3)
	_disc(c, r, Color("f4ead0"))
	_disc(c + Vector2(3, -2), 3, Color("d9cba8"))
	_disc(c + Vector2(-4, 4), 2, Color("d9cba8"))
	draw_rect(Rect2(c.x - r + 3, c.y - 4, 1, 5), Color("fffaf0"))


func _draw_castle(c: Vector2) -> void:
	var s := Color("0f0b24")
	for r in [Rect2(c.x - 14, c.y, 28, 14), Rect2(c.x - 18, c.y - 8, 6, 22), Rect2(c.x + 12, c.y - 8, 6, 22), Rect2(c.x - 4, c.y - 16, 8, 16), Rect2(c.x, c.y - 24, 1, 8)]:
		draw_rect(r, s)
	for i in 3:
		draw_rect(Rect2(c.x - 18 + i * 2, c.y - 10, 1, 2), s)
		draw_rect(Rect2(c.x + 12 + i * 2, c.y - 10, 1, 2), s)
	for i in 4:
		draw_rect(Rect2(c.x - 4 + i * 2, c.y - 18, 1, 2), s)
	# A gold pennant flapping on the keep.
	var w := int(_t / 0.22) % 3
	draw_rect(Rect2(c.x + 1, c.y - 24, 4 + (1 if w == 1 else 0), 1), Pal.GOLD)
	draw_rect(Rect2(c.x + 1, c.y - 23, 3 + (1 if w == 2 else 0), 1), Pal.GOLD)
	draw_rect(Rect2(c.x + 1, c.y - 22, 2, 1), Pal.GOLD)
	var lit := [[-16, -4, 1], [14, -4, 2], [-1, -12, 3], [1, -12, 4], [-8, 4, 5], [7, 4, 6]]
	for p in lit:
		draw_rect(Rect2(c.x + p[0], c.y + p[1], 1, 2), Color("ffd080") if sin(_t / 0.5 + p[2]) > -0.7 else Color("c08a50"))
	draw_rect(Rect2(c.x - 2, c.y + 9, 4, 5), Color("ffb860"))
	_glow(c + Vector2(0, 2), 22, Color("ffc878"), 0.025, 3)


## Commits along the road light up gold as a push travels up to origin.
func _draw_push() -> void:
	if _road.is_empty():
		return
	var n := _road.size()
	var p := fmod(_t, 4.2) / 3.2
	var i := 6
	while i < n - 4:
		var at := _road[i].round()
		var done := p * n > i and p <= 1.0
		draw_rect(Rect2(at - Vector2(2, 2), Vector2(5, 5)), Color("140c1e"))
		draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), Color("ffd76a") if done else Color("5fe3c8"))
		i += 13
	if p <= 1.0:
		var h := _road[mini(n - 1, int(p * n))]
		_glow(h, 6, Color("ffd76a"), 0.18, 2)
		draw_rect(Rect2(h.round() - Vector2(1, 1), Vector2(2, 2)), Color("fff6d0"))


func _draw_fire(f: Vector2) -> void:
	_glow(f - Vector2(0, 6), 40, Color("ff8c3c"), 0.03, 4)
	_glow(f - Vector2(0, 4), 14, Color("ffaa50"), 0.05, 2)
	draw_rect(Rect2(f.x - 6, f.y - 2, 12, 2), Color("5a3020"))
	draw_rect(Rect2(f.x - 5, f.y - 1, 3, 1), Color("3a2018"))
	draw_rect(Rect2(f.x + 2, f.y - 1, 3, 1), Color("3a2018"))
	var cols := [Color("c8401e"), Color("ff7a2a"), Color("ffc94a"), Color("fff2b0")]
	var ms := _t * 1000.0
	for i in range(-4, 5):
		var h0 := (9.0 - absi(i) * 1.8) + sin(ms / 85.0 + i * 1.7) * 2.0 + sin(ms / 140.0 - i) * 1.2
		for k in cols.size():
			var h := int(round(h0 * (1.0 - k * 0.27)))
			if h <= 0 or absi(i) > 4 - k:
				continue
			draw_rect(Rect2(f.x + i, f.y - 2 - h, 1, h), cols[k])
	for i in 16:
		var life := fmod(_t + i * 0.37, 1.7) / 1.7
		var e := Vector2(f.x + sin(i * 12.9 + life * 5.0) * 5.0 * life, f.y - 8 - life * 40.0)
		draw_rect(Rect2(e.round(), Vector2.ONE), Color(Color("ffc060") if i % 3 else Color("ff7a3a"), 1.0 - life))


## Seats around the fire: yours first (right of the fire, facing it), then the party alternating
## left and right, each further out; every other seat sits a step back, behind the fire.
func seats(n: int) -> Array:
	var out: Array = []
	for i in n:
		var side := 1 if i % 2 == 0 else -1
		var ring := i / 2
		var dx := 24.0 + ring * 17.0
		var back := ring % 2 == 1
		out.append([Vector2(side * dx, -3.0 if back else 0.0), side, back, ring])
	return out


func _party() -> Array:
	# [name, colour or null for you, id]
	var out: Array = [[Net.my_name, null, 0]]
	if Net.party_on():
		var ids := Net.players.keys()
		ids.sort()
		for id in ids:
			if out.size() >= Net.MAX_PLAYERS:
				break
			out.append([str(Net.players[id].get("name", "?")), Net.color_of(id), id])
	return out


func _draw_party(l: Dictionary, behind: bool) -> void:
	var party := _party()
	var st := seats(party.size())
	var f: Vector2 = l.fire
	for i in party.size():
		var s: Array = st[i]
		if bool(s[2]) != behind:
			continue
		var feet := Vector2(f.x, l.ground) + (s[0] as Vector2)
		var face_left: bool = int(s[1]) > 0
		var cyc := fmod(_t + i * 0.7, 3.6)
		var pose := "idle2" if cyc < 0.15 else ("idle0" if int(_t * 1.4 + i) % 2 == 0 else "idle3")
		if party[i][1] == null:
			Sprites.draw_char(self, "", pose, feet, face_left)
		else:
			Sprites.draw_char_robed(self, pose, feet, party[i][1], face_left)
			if party.size() > 1:
				var name := str(party[i][0]).to_upper().substr(0, 8)
				var col: Color = party[i][1]
				PixelFont.draw_outlined(self, Vector2(round(feet.x - PixelFont.width(name) * 0.5), round(feet.y) + 5 + (int(s[3]) % 3) * 9), name, col)
		if party.size() > 1 and party[i][1] == null:
			PixelFont.draw_outlined(self, Vector2(round(feet.x - PixelFont.width("YOU") * 0.5), round(feet.y) + 5), "YOU", Pal.WHITE)

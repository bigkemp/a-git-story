class_name BlameDeath
extends Node2D

## "Struck by blame": the sky darkens, a jagged bolt hits the wizard with a white flash, the
## wizard goes charred with embers and smoke, then crumbles into a pile of ash. Placed at the
## wizard's feet in the world. t runs 0..1 over DURATION; the ash pile stays afterwards.

const DURATION := 2.0
var t := 0.0
var tint := Color.WHITE        # a rival's death in race is drawn in their colour
var strength := 1.0            # and at half strength
var label := "blame: line 1 -> you"
var who := ""
var _pts: Array = []           # [x, y, color, r]
var _clock := 0.0

static var _cache := {}


func _ready() -> void:
	z_index = 5
	_pts = pixels(who)


## The wizard's pixels around the feet, each with a random value for staggered effects.
static func pixels(w: String) -> Array:
	if _cache.has(w):
		return _cache[w]
	var out: Array = []
	var tex := Sprites.char_tex(w, "idle0")
	var img: Image = tex.get_image() if tex else null
	if img:
		var feet := Sprites.char_feet(w)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.5:
					var h := float((x * 73856093) ^ (y * 19349663)) * 0.0000001
					out.append([x - feet.x, y - feet.y, c, fposmod(sin(h) * 43758.5453, 1.0)])
	_cache[w] = out
	return out


static func _ease(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


## How dark the sky is (0..1) and how bright the flash is, for the HUD to draw over the screen.
func dark() -> float:
	if t >= 1.0:
		return 0.0
	return clampf(t / 0.1, 0.0, 1.0) if t < 0.6 else 1.0 - (t - 0.6) / 0.4


func flash() -> float:
	return 0.7 if t > 0.12 and t < 0.17 else 0.0


func _process(delta: float) -> void:
	_clock += delta
	t = minf(t + delta / DURATION, 1.2)
	queue_redraw()


func _draw() -> void:
	var a := strength
	# The bolt: a jagged white line from high above down to the wizard's head.
	if t > 0.12 and t < 0.3:
		var x := 8.0
		var y := -170.0
		var seed_ := int(_clock * 20.0)
		while y < -18.0:
			var nx := x + (fposmod(sin((y + seed_) * 12.9898) * 43758.5453, 1.0) - 0.5) * 8.0
			for i in 4:
				var bx: float = round(x + (nx - x) * i / 4.0) - 4
				draw_rect(Rect2(bx - 2, y + i, 6, 1), Color(0.7, 0.8, 1.0, a * 0.35))
				draw_rect(Rect2(bx, y + i, 2, 1), Color(1, 1, 1, a))
			x = nx
			y += 4.0
	for p in _pts:
		var px: float = p[0]
		var py: float = p[1]
		var c: Color = p[2]
		var r: float = p[3]
		if t < 0.12:
			draw_rect(Rect2(px, py, 1, 1), Color(c * tint, a))
			continue
		var k := _ease(clampf((t - 0.55 - r * 0.15) / 0.3, 0.0, 1.0))
		var tx := px * 1.6
		var ty: float = -1.0 - floor(r * 3.0 * (1.0 - absf(px) / 8.0))
		var col: Color
		if k > 0.0:
			col = Color("a8a0b4") if ty < -1.5 else Color("7a7088")
		elif r > 0.93:
			col = Color("ff9a3d") if int(_clock * 8.0 + r * 10.0) % 3 != 0 else Color("ffd080")
		else:
			col = Color("2a2030").lerp(c, 0.12)
		var fade := 1.0 - clampf((t - 0.92) / 0.08, 0.0, 1.0) * 0.15
		draw_rect(Rect2(round(px + (tx - px) * k), round(py + (ty - py) * k), 1, 1), Color(col * tint, a * fade))
	# Smoke rising off the charred wizard.
	if t > 0.2 and t < 0.75:
		for i in 4:
			var k := fposmod(_clock / 0.9 + i / 4.0, 1.0)
			draw_rect(Rect2(round(-3 + i * 2 + sin(k * 6.0 + i) * 2.0), round(-20 - k * 14), 2, 2), Color(Color("6a6080"), (1.0 - k) * a))


## How strongly the "blame: line 1 -> you" verdict shows (the HUD draws it, clear of signs).
func label_alpha() -> float:
	if t <= 0.3 or t >= 1.0 or label == "":
		return 0.0
	return clampf((t - 0.3) / 0.06, 0.0, 1.0) * (1.0 - clampf((t - 0.9) / 0.1, 0.0, 1.0))

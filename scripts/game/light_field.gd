class_name LightField
extends Node2D

## Every light in a level: torches, shrine candles, lit windows, the staff's crystal and the flash
## of a spell. The nearest ones light the island stone through its normal map (lit_stone.gdshader),
## and each also gets a soft additive halo in the air.

const MAX_LIGHTS := 14
const GLOW: Texture2D = preload("res://assets/world/glow.png")
const SHADER: Shader = preload("res://scripts/art/lit_stone.gdshader")
const NORMALS: Texture2D = preload("res://assets/world/stone_n.png")

var stone: ShaderMaterial
var _lamps: Array = []      # [pos, colour, radius, power, flicker phase (-1 = steady)]
var _live := {}             # id -> [pos, colour, radius, power], set every frame by its owner
var _flashes: Array = []    # [pos, colour, radius, power, life, max_life]
var _shown: Array = []      # what is lit this frame: [pos, colour, radius, power, halo]
var _time := 0.0


func _init() -> void:
	stone = ShaderMaterial.new()
	stone.shader = SHADER
	stone.set_shader_parameter("normals", NORMALS)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add
	z_index = 1


func lamp(at: Vector2, color: Color, radius: float, power: float = 1.0, flicker: bool = true) -> void:
	_lamps.append([at, color, radius, power, fposmod(at.x * 0.37, TAU) if flicker else -1.0])


## A light that moves or changes: call it whenever it does. Power 0 puts it out.
func hold(id: String, at: Vector2, color: Color, radius: float, power: float) -> void:
	if power <= 0.0:
		_live.erase(id)
	else:
		_live[id] = [at, color, radius, power]


func flash(at: Vector2, color: Color, radius: float = 90.0, power: float = 1.6, life: float = 0.5) -> void:
	_flashes.append([at, color, radius, power, life, life])
	if _flashes.size() > 10:
		_flashes.pop_front()


func _process(delta: float) -> void:
	_time += delta
	for f in _flashes:
		f[4] -= delta
	_flashes = _flashes.filter(func(f): return f[4] > 0.0)
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var mid := view.get_center()
	_shown.clear()
	for l in _lamps:
		if view.grow(l[2]).has_point(l[0]):
			var k := 1.0
			if l[4] >= 0.0:
				k = 0.86 + 0.09 * sin(_time * 9.0 + l[4]) + 0.07 * sin(_time * 23.0 + l[4] * 3.0)
			_shown.append([l[0], l[1], l[2], l[3] * k, 0.22])
	for id in _live:
		var l: Array = _live[id]
		if view.grow(l[2]).has_point(l[0]):
			_shown.append([l[0], l[1], l[2], l[3], 0.14])
	_shown.sort_custom(func(a, b): return absf(a[0].x - mid.x) < absf(b[0].x - mid.x))
	# Flashes always make the cut.
	for f in _flashes:
		var u: float = f[4] / f[5]
		_shown.push_front([f[0], f[1], f[2] * (1.25 - 0.25 * u), f[3] * u * u, 0.3])
	if _shown.size() > MAX_LIGHTS:
		_shown.resize(MAX_LIGHTS)
	var pos := PackedVector4Array()
	var col := PackedVector4Array()
	pos.resize(MAX_LIGHTS)
	col.resize(MAX_LIGHTS)
	for i in _shown.size():
		var l: Array = _shown[i]
		pos[i] = Vector4(l[0].x, l[0].y, l[2], l[3])
		col[i] = Vector4(l[1].r, l[1].g, l[1].b, 1.0)
	stone.set_shader_parameter("lights", pos)
	stone.set_shader_parameter("light_colors", col)
	stone.set_shader_parameter("light_count", _shown.size())
	queue_redraw()


func _draw() -> void:
	for l in _shown:
		var r: float = l[2] * 0.62
		draw_texture_rect(GLOW, Rect2((l[0] - Vector2(r, r)).round(), Vector2(r, r) * 2.0), false, Color(l[1], minf(1.0, l[3]) * l[4]))

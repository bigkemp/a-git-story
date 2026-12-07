class_name BestGhost
extends Node2D

## Dungeon trials: your own best run, replayed as a pale wizard to race against.
## Each sample is [time, position, facing, pose], taken ten times a second.

const EVERY := 0.1

var level_id := 0
## The run being recorded now.
var recording: Array = []
## The best run so far, replayed.
var _best: Array = []
var _t := 0.0
var _next_sample := 0.0


static func key(id: int) -> String:
	return "ghost_%d" % id


func _ready() -> void:
	_best = Save.get_flag(key(level_id), [])
	z_index = -1


## Called each physics tick while the trial runs.
func sample(t: float, p: Player) -> void:
	_t = t
	if t >= _next_sample:
		_next_sample = t + EVERY
		recording.append([snappedf(t, 0.01), p.position.round(), p.facing, p.pose_name])
	queue_redraw()


## On a new best time, the run just finished becomes the ghost.
func keep() -> void:
	Save.set_flag(key(level_id), recording)


func _draw() -> void:
	if _best.size() < 2:
		return
	var i := mini(int(_t / EVERY), _best.size() - 2)
	var a: Array = _best[i]
	var b: Array = _best[i + 1]
	var span := maxf(0.001, float(b[0]) - float(a[0]))
	var k := clampf((_t - float(a[0])) / span, 0.0, 1.0)
	var at: Vector2 = (a[1] as Vector2).lerp(b[1], k)
	var done := _t > float(_best[-1][0])
	var tex := Sprites.hero(str(a[3]), false, "")
	var flip := int(a[2]) < 0
	var r := Rect2(at + Vector2(6, -16), Vector2(-12, 16)) if flip else Rect2(at + Vector2(-6, -16), Vector2(12, 16))
	var alpha := 0.18 if done else 0.38
	draw_texture_rect(tex, r, false, Color(0.75, 0.9, 1.0, alpha))
	if not done:
		PixelFont.draw_centered(self, at.x, at.y - 25, "BEST", Color(Pal.ICE, 0.7), 1, Pal.INK)

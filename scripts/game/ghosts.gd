class_name Ghosts
extends Node2D

## Friends playing the same chapter online, drawn as tinted wizards with name tags. They walk
## through the same world but can't touch it: each wizard writes their own journal.

var level_id := 0
var _shown := {}


func _process(delta: float) -> void:
	if not Net.online():
		if not _shown.is_empty():
			_shown.clear()
			queue_redraw()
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
	queue_redraw()


func _draw() -> void:
	for id in _shown:
		var p: Dictionary = Net.players[id]
		var at: Vector2 = _shown[id]
		var tex := Sprites.hero(str(p.get("pose", "idle")), false, str(p.get("look", "")))
		var flip := int(p.get("facing", 1)) < 0
		var r := Rect2(at + Vector2(6, -16), Vector2(-12, 16)) if flip else Rect2(at + Vector2(-6, -16), Vector2(12, 16))
		draw_texture_rect(tex, r, false, Color(1, 1, 1, 0.8))
		var name := str(p.get("name", "?")).to_upper()
		var w := PixelFont.width(name)
		draw_rect(Rect2(at.x - w * 0.5 - 2, at.y - 27, w + 4, 9), Color(Pal.INK, 0.7))
		PixelFont.draw_centered(self, at.x, at.y - 26, name, Pal.GOLD)

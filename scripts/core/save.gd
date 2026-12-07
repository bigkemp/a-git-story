extends Node

## Best results per level, kept in user://save.cfg.

const PATH := "user://save.cfg"
var _cfg := ConfigFile.new()


func _ready() -> void:
	_cfg.load(PATH)


func best_stars(level: int) -> int:
	return int(_cfg.get_value("levels", "stars_%d" % level, 0))


func paths_done(level: int) -> Array:
	return _cfg.get_value("levels", "paths_%d" % level, [])


func record(level: int, stars: int, path: String) -> void:
	_cfg.set_value("levels", "stars_%d" % level, maxi(stars, best_stars(level)))
	var paths: Array = paths_done(level)
	if not path in paths:
		paths.append(path)
	_cfg.set_value("levels", "paths_%d" % level, paths)
	_cfg.save(PATH)


## Fastest finish in seconds (0 = never finished). Returns true when this run set a new record.
func best_time(level: int) -> float:
	return float(_cfg.get_value("levels", "time_%d" % level, 0.0))


func record_time(level: int, seconds: float) -> bool:
	var old := best_time(level)
	if old > 0.0 and seconds >= old:
		return false
	_cfg.set_value("levels", "time_%d" % level, seconds)
	_cfg.save(PATH)
	return old > 0.0


## Spells (spellbook entries) the player has cast at least once. True the first time.
func learn(spell: String) -> bool:
	if _cfg.get_value("spells", spell, false):
		return false
	_cfg.set_value("spells", spell, true)
	_cfg.save(PATH)
	return true


func knows(spell: String) -> bool:
	return _cfg.get_value("spells", spell, false)


func get_flag(key: String, default: Variant = 0) -> Variant:
	return _cfg.get_value("flags", key, default)


func set_flag(key: String, value: Variant) -> void:
	_cfg.set_value("flags", key, value)
	_cfg.save(PATH)

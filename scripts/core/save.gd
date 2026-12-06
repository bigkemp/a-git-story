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

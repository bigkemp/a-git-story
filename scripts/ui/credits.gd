class_name Credits
extends Control

## The end of the whole journey: every spell you learned rolls up the screen like a scroll,
## the wizard walks home along the bottom, and Mira and Sam follow.

signal done

const LINES := [
	["A GIT STORY", "title"],
	["", ""],
	["THE FOG HAS LIFTED", "head"],
	["the Forgetting is gone from the Realm of Repos", ""],
	["every page is sealed, every tale remembered", ""],
	["", ""],
	["THE FELLOWSHIP", "head"],
	["the Chronicler  -  keeper of the crystal", ""],
	["Mira  -  ranger of the side paths", ""],
	["Sam  -  smith of merges", ""],
	["and you, wizard of the scroll", ""],
	["", ""],
	["THE SPELLS YOU LEARNED", "head"],
	["git init  -  start a journal", ""],
	["git add  -  gather pages", ""],
	["git commit  -  seal them in ink", ""],
	["git remote add  -  find the Sky Library", ""],
	["git push  -  send your tale up", ""],
	["git clone  -  copy a journal from the Library", ""],
	["git switch -c  -  a side quest", ""],
	["git merge  -  bring the tale home", ""],
	["conflicts  -  when two tales disagree", ""],
	["gh pr create  -  ask the council", ""],
	["git restore  -  unwrite a careless edit", ""],
	["git revert  -  undo with an honest page", ""],
	["git reset  -  unwrite what never left home", ""],
	["git pull  -  hear the others' tales", ""],
	["git stash  -  put work aside", ""],
	["git tag  -  raise a banner", ""],
	["gh release create  -  herald a version", ""],
	["gh workflow run deploy  -  open the portal", ""],
	[".gitignore  -  keep secrets out", ""],
	["git cherry-pick  -  borrow one page", ""],
	["staging  -  the test realm first", ""],
	["gh secret set  -  keys in the vault", ""],
	["claude -w  -  the familiar's own room", ""],
	["commit first  -  a checkpoint for any mess", ""],
	["--fork-session  -  two futures, one merge", ""],
	["a pull request  -  even the familiar is reviewed", ""],
	["", ""],
	["MUSIC, ART, STORY AND CODE", "head"],
	["made with Godot, pixel by pixel", ""],
	["", ""],
	["THANK YOU FOR PLAYING", "head"],
	["Now go write your own story.", ""],
]

var _t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Sfx.music("title")
	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	var backdrop := Backdrop.new()
	backdrop.drift = 16.0
	backdrop.mood = "dawn"
	bg.add_child(backdrop)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) and _t > 2.0:
		done.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("pause"):
		done.emit()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(Pal.INK, 0.45))
	var y := vp.y + 10.0 - _t * 22.0
	for l in LINES:
		match l[1]:
			"title":
				# The same carved red block logo as the title screen, two words stacked.
				var c := 5 if Layout.portrait else 6
				for i in 2:
					var word: String = ["A GIT", "STORY"][i]
					BlockLogo.draw(self, word, Vector2(round(vp.x * 0.5 - BlockLogo.width(word, c) * 0.5), y + i * (5 * c + 8)), c, _t - i * 0.25, i * 3)
				y += 2 * (5 * c + 8) + 14
			"head":
				PixelFont.draw_centered(self, vp.x * 0.5, y, l[0], Pal.GOLD, 1, Pal.INK)
				y += 16
			_:
				# Phones are narrow: a long line breaks at its dash (or between words).
				for part in _fit(str(l[0]), vp.x - 8.0):
					var fade := clampf((vp.y - 48.0 - y) / 16.0, 0.0, 1.0)   # not over the walkers
					PixelFont.draw_centered(self, vp.x * 0.5, y, part, Color(Pal.PAPER, fade), 1, Color(Pal.INK, fade))
					y += 12
	if y < -20:
		_t = 0.0
	# The walk home along the bottom.
	var ground := vp.y - 8
	draw_rect(Rect2(0, ground, vp.x, 8), Pal.MOSS)
	var x := fmod(_t * 30.0, vp.x + 80) - 40
	var frame := "run%d" % (int(_t * 11.0) % 6)
	Sprites.draw_char(self, "", frame, Vector2(x + 6, ground))
	Sprites.draw_char(self, "MIRA", frame, Vector2(x - 16, ground))
	Sprites.draw_char(self, "SAM", frame, Vector2(x - 36, ground))
	Sprites.draw_char(self, "FAM", "f%d" % (int(_t * 6.0) % 4), Vector2(x - 6, ground - 20 + round(sin(_t * 3.0) * 2.0)))
	if _t > 2.0 and int(_t * 2.0) % 2 == 0:
		PixelFont.draw_right(self, vp.x - 4, 4, "TAP TO CONTINUE", Pal.YELLOW, 1, Pal.INK)


static func _fit(line: String, max_w: float) -> Array:
	if PixelFont.width(line) <= max_w:
		return [line]
	if "  -  " in line:
		var parts := line.split("  -  ", true, 1)
		return _fit(parts[0], max_w) + _fit(parts[1], max_w)
	var out: Array = []
	var cur := ""
	for word in line.split(" "):
		var next := word if cur == "" else cur + " " + word
		if PixelFont.width(next) > max_w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = next
	if cur != "":
		out.append(cur)
	return out

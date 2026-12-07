class_name Cutscene
extends Control

## A storybook page before each chapter: the chapter's title, a little pixel scene, and the
## narrator's opening lines typing out. Tap, click or press Enter to hurry the text, then again
## to begin. Chapter 0 is the epilogue after the last level.

signal done

var chapter := 1
var _time := 0.0
var _typed := 0.0
var _text := ""
var _backdrop: Backdrop

const CPS := 42.0
const EPILOGUE := [
	"Twenty chapters. One journal, safe in the Sky Library, shipped through the Portal, keeping a whole realm alive.",
	"Mira and Sam are already planning the next adventure. But that's another story...",
]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	_backdrop = Backdrop.new()
	_backdrop.drift = 8.0
	layer.add_child(_backdrop)
	var lines: Array = EPILOGUE if chapter == 0 else Story.intro(chapter)
	_text = "\n".join(lines)
	Sfx.play("page")
	Sfx.music("title")
	Sfx.stop_voice()
	var title := "Epilogue" if chapter == 0 else Story.chapter(chapter).replace(" - ", ". ").capitalize()
	Sfx.say(title + ". " + " ".join(lines))


func _process(delta: float) -> void:
	size = get_viewport_rect().size
	_time += delta
	var before := int(_typed)
	_typed = minf(_typed + delta * CPS, _text.length())
	if int(_typed) != before and int(_typed) % 3 == 0 and _typed < _text.length():
		Sfx.play("key", randf_range(1.2, 1.5))
	queue_redraw()


func _advance() -> void:
	if _time < 0.3:
		return
	if _typed < _text.length():
		_typed = _text.length()
	else:
		Sfx.play("page")
		Sfx.stop_voice()
		done.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("jump") or event.is_action_pressed("terminal"):
		_advance()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var vp := size
	var portrait := vp.y > vp.x
	var in_k := clampf(_time * 3.0, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, vp), Color(Pal.INK, 0.45 * in_k))
	# The book page.
	var pw := minf(vp.x - 12.0, 420.0)
	var ph := minf(vp.y - 12.0, 420.0 if portrait else 252.0)
	var page := Rect2(round(vp.x * 0.5 - pw * 0.5), round(vp.y * 0.5 - ph * 0.5 + (1.0 - in_k) * 16.0), pw, ph)
	draw_rect(Rect2(page.position + Vector2(3, 4), page.size), Color(Pal.INK, 0.6))
	draw_rect(page.grow(2), Pal.INK)
	draw_rect(page.grow(1), Pal.WOOD_DARK)
	draw_rect(page, Pal.PAPER)
	draw_rect(Rect2(page.position, Vector2(page.size.x, 2)), Pal.WHITE)
	draw_rect(Rect2(page.position.x, page.end.y - 3, page.size.x, 3), Pal.PAPER_SHADE)
	for c in [page.position, Vector2(page.end.x - 6, page.position.y), Vector2(page.position.x, page.end.y - 6), page.end - Vector2(6, 6)]:
		draw_rect(Rect2(c, Vector2(6, 6)), Pal.GOLD)
		draw_rect(Rect2(c + Vector2(2, 2), Vector2(2, 2)), Pal.WOOD_DARK)
	var cx := page.position.x + page.size.x * 0.5
	var y := page.position.y + 10
	var title := "EPILOGUE" if chapter == 0 else Story.chapter(chapter)
	var head := title.get_slice(" - ", 0)
	var name := title.get_slice(" - ", 1) if title.contains(" - ") else ""
	PixelFont.draw_centered(self, cx, y, head, Pal.RUST)
	y += 11
	var ts := 2 if PixelFont.width(name, 2) < page.size.x - 16 else 1
	if name != "":
		PixelFont.draw_centered(self, cx, y, name, Pal.SOIL, ts)
		y += 7 * ts + 8
	# The scene.
	var sw := minf(page.size.x - 20.0, 260.0)
	var scene := Rect2(round(cx - sw * 0.5), y, sw, 150.0 if Layout.portrait else 92.0)
	draw_rect(scene.grow(1), Pal.INK)
	if sw < 260.0:
		# Narrow phone pages: draw the scene at its full width, shrunk to fit.
		var k := sw / 260.0
		draw_set_transform(scene.position, 0.0, Vector2(k, k))
		_scene(Rect2(Vector2.ZERO, Vector2(260.0, scene.size.y / k)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		_scene(scene)
	y = scene.end.y + 10
	# The words.
	var chars := int((page.size.x - 20.0) / PixelFont.ADVANCE)
	var left := int(_typed)
	for para in _text.split("\n"):
		for row in _wrap(para, chars):
			if left <= 0:
				break
			var part: String = row.substr(0, mini(left, row.length()))
			PixelFont.draw(self, Vector2(page.position.x + 10, y), part, Pal.SOIL)
			left -= row.length() + 1
			y += 10
		y += 4
	# How far along the journey this page is: a pip per story chapter.
	if chapter >= 1 and chapter <= Levels.STORY and Layout.portrait:
		var py := page.end.y - 32
		var pip := 8.0
		var x0 := cx - Levels.STORY * pip * 0.5
		for i in Levels.STORY:
			var c: Color = Pal.RUST if i + 1 < chapter else (Pal.GOLD if i + 1 == chapter else Pal.PAPER_SHADE)
			draw_rect(Rect2(x0 + i * pip + 1, py, pip - 3, 5), Pal.WOOD_DARK)
			draw_rect(Rect2(x0 + i * pip + 2, py + 1, pip - 5, 3), c)
		PixelFont.draw_centered(self, cx, py - 11, "CHAPTER %d OF %d" % [chapter, Levels.STORY], Pal.RUST)
	if _typed >= _text.length() and int(_time * 2.5) % 2 == 0:
		var prompt := "TAP TO BEGIN" if chapter != 0 else "TAP TO CONTINUE"
		PixelFont.draw_centered(self, cx, page.end.y - 14, prompt, Pal.RUST)


static func _wrap(text: String, n: int) -> Array:
	var out: Array = []
	var line := ""
	for w in text.split(" "):
		if line.length() + w.length() + 1 > n and line != "":
			out.append(line)
			line = w
		else:
			line = w if line == "" else line + " " + w
	if line != "":
		out.append(line)
	return out


# --- The little scenes -------------------------------------------------------------------------

func _scene(r: Rect2) -> void:
	var night := chapter in [8, 11, 17, 20, 21, 33]
	draw_rect(r, Pal.NIGHT_0 if night else Color("33284c"))
	draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.45, r.size.x, r.size.y * 0.55), Pal.NIGHT_1 if not night else Color("221a3a"))
	for i in 14:
		var sx := r.position.x + fposmod(i * 37.0 + _time * 2.0, r.size.x)
		var sy := r.position.y + 4 + (i * 13) % 30
		draw_rect(Rect2(sx, sy, 1, 1), Color(Pal.LILAC, 0.4 + 0.4 * sin(_time * 2.0 + i)))
	var ground := r.end.y - 14
	draw_rect(Rect2(r.position.x, ground, r.size.x, 14), Pal.STONE)
	draw_rect(Rect2(r.position.x, ground, r.size.x, 3), Pal.MOSS)
	draw_rect(Rect2(r.position.x, ground, r.size.x, 1), Pal.LEAF)
	var mid := r.position.x + r.size.x * 0.5
	var bob := round(sin(_time * 3.0) * 1.5)
	match chapter:
		1:
			_hero(Vector2(mid - 30, ground), "", "idle")
			_book(Vector2(mid + 4, ground - 22 + bob))
			_sparkles(Vector2(mid + 16, ground - 26))
		2:
			_hero(Vector2(mid - 50, ground), "", "cheer")
			_cloud_house(Vector2(mid + 10, r.position.y + 14 + bob), "SKY LIBRARY")
			_dots(Vector2(mid - 44, ground - 20), Vector2(mid + 10, r.position.y + 40))
		3:
			_fire(Vector2(mid - 20, ground), 1.6)
			_hero(Vector2(mid + 30, ground), "", "idle")
			_cloud_house(Vector2(mid + 40, r.position.y + 6 + bob), "")
			_bubble(Vector2(mid + 30, ground - 22), "!")
		4:
			# The road forks: a side path climbs, the main road goes on to the friends.
			for i in 6:
				draw_rect(Rect2(mid - 40 + i * 14, ground - 4 - i * 7, 14, 4), Pal.TEAL)
			draw_rect(Rect2(mid - 70, ground - 2, r.size.x * 0.5 + 60, 2), Color(Pal.GREEN, 0.6))
			_hero(Vector2(mid + 40, ground - 42), "", "idle")
			_friend_at(Vector2(mid + 80, ground), "MIRA")
			_friend_at(Vector2(mid + 108, ground), "SAM")
			PixelFont.draw(self, Vector2(mid - 40, ground - 54), "?", Pal.YELLOW)
		5:
			_friend_at(Vector2(mid - 50, ground), "MIRA")
			_ladder(Vector2(mid - 70, ground))
			_hero(Vector2(mid, ground), "", "cheer")
			_friend_at(Vector2(mid + 50, ground), "SAM")
			draw_rect(Rect2(mid + 60, ground - 6, 30, 4), Pal.SKY_BLUE)
		6:
			_friend_at(Vector2(mid - 40, ground), "MIRA")
			_friend_at(Vector2(mid + 40, ground), "SAM", true)
			_page(Vector2(mid - 6, ground - 30 + bob), true)
			_bubble(Vector2(mid - 40, ground - 22), "HIGH")
			_bubble(Vector2(mid + 40, ground - 22), "LOW")
		7:
			_cloud_house(Vector2(mid - 10, r.position.y + 10), "COUNCIL")
			_hero(Vector2(mid - 70, ground), "", "idle")
			_page(Vector2(mid - 60, ground - 34 + bob), false)
			_friend_at(Vector2(mid + 70, ground), "SAM", true)
			_bubble(Vector2(mid + 70, ground - 22), "?")
		8:
			_fire(Vector2(mid, ground), 1.0)
			_hero(Vector2(mid - 30, ground), "", "idle")
			_page(Vector2(mid + 24, ground - 16), false, Pal.RED)
			_bubble(Vector2(mid - 30, ground - 22), "z")
		9:
			_cloud_house(Vector2(mid - 30, r.position.y + 8 + bob), "SKY LIBRARY")
			_page(Vector2(mid + 50, r.position.y + 24 + bob), false, Pal.RED)
			_hero(Vector2(mid - 40, ground), "", "idle")
			_bubble(Vector2(mid - 40, ground - 22), "!")
		10:
			draw_rect(Rect2(r.position.x, r.position.y + 20, 40, r.size.y - 34), Pal.STONE_HI)
			draw_rect(Rect2(r.end.x - 40, r.position.y + 20, 40, r.size.y - 34), Pal.STONE_HI)
			_hero(Vector2(mid, ground), "", "idle")
			_clock(Vector2(mid, r.position.y + 26), _time)
		11:
			_hero(Vector2(mid - 50, ground), "", "idle_b")
			_bubble(Vector2(mid - 50, ground - 22), "zZ")
			_cloud_house(Vector2(mid + 10, r.position.y + 10 + bob), "")
			_friend_at(Vector2(mid + 40, r.position.y + 34 + bob), "MIRA")
		12:
			_ladder(Vector2(mid + 40, ground))
			_friend_at(Vector2(mid + 60, ground), "SAM", true)
			_bubble(Vector2(mid + 60, ground - 22), "HELP!")
			_hero(Vector2(mid - 40, ground), "", "idle")
			_page(Vector2(mid - 30, ground - 34 + bob), false)
		13:
			_hero(Vector2(mid - 40, ground), "", "cheer")
			_flag(Vector2(mid + 20, ground), "v1.0", Pal.GOLD)
		14:
			_flag(Vector2(mid - 60, ground), "v1.1", Pal.GOLD)
			draw_rect(Rect2(mid + 10, r.position.y + 20, 24, ground - r.position.y - 20), Pal.STONE_HI)
			draw_rect(Rect2(mid + 6, r.position.y + 16, 32, 6), Pal.STONE_LIGHT)
			_friend_at(Vector2(mid + 22, r.position.y + 16), "SAM")
			_bubble(Vector2(mid + 50, r.position.y + 30), "HEAR YE!")
			_hero(Vector2(mid - 30, ground), "", "idle")
		15:
			_portal(Vector2(mid + 40, ground - 30), Pal.GREEN)
			_hero(Vector2(mid - 40, ground), "", "idle")
			_friend_at(Vector2(mid - 70, ground), "MIRA")
		16:
			_friend_at(Vector2(mid + 50, ground), "SAM", true)
			_friend_at(Vector2(mid + 80, ground), "MIRA", true)
			_page(Vector2(mid - 6, ground - 30 + bob), false, Pal.RED)
			_hero(Vector2(mid - 50, ground), "", "idle")
			_bubble(Vector2(mid + 50, ground - 22), "TESTS!")
		17:
			_portal(Vector2(mid + 30, ground - 30), Pal.RED)
			_fire(Vector2(mid + 70, ground), 0.8)
			_hero(Vector2(mid - 50, ground), "", "idle")
			_bubble(Vector2(mid - 50, ground - 22), "!!")
		18:
			_friend_at(Vector2(mid + 40, ground), "SAM", true)
			_hero(Vector2(mid - 40, ground), "", "idle")
			_key(Vector2(mid - 4, ground - 30 + bob))
			_bubble(Vector2(mid + 40, ground - 22), "OOPS")
		19:
			_friend_at(Vector2(mid - 60, ground), "MIRA")
			for i in 3:
				_page(Vector2(mid - 40 + i * 22, ground - 40 + (bob if i == 1 else 0)), false, Pal.GREEN if i == 1 else Pal.PURPLE)
			_hero(Vector2(mid + 60, ground), "", "cheer")
		20:
			_portal(Vector2(mid + 50, ground - 30), Pal.GREEN if int(_time) % 2 == 0 else Pal.RED)
			_friend_at(Vector2(mid - 70, ground), "MIRA")
			_friend_at(Vector2(mid - 45, ground), "SAM")
			_hero(Vector2(mid - 10, ground), "", "idle")
		21, 33:
			# The dungeon gate: a dark arch, torches either side, steps going down.
			var gx := mid - 22
			draw_rect(Rect2(gx - 2, ground - 60, 48, 60), Pal.INK)
			draw_rect(Rect2(gx, ground - 58, 44, 58), Pal.STONE)
			for row in 6:
				for col in 4:
					draw_rect(Rect2(gx + 1 + col * 11 + (5 if row % 2 else 0), ground - 57 + row * 10, 9, 8), Pal.STONE_LIGHT if (row + col) % 3 else Pal.STONE)
			draw_rect(Rect2(gx + 10, ground - 38, 24, 38), Pal.VOID)
			draw_circle(Vector2(gx + 22, ground - 38), 12, Pal.VOID)
			for st in 4:
				draw_rect(Rect2(gx + 12 + st * 2, ground - 8 + st * 2, 20 - st * 4, 2), Color(Pal.STONE_LIGHT, 0.5 - st * 0.1))
			_fire(Vector2(gx - 10, ground - 30), 0.7)
			_fire(Vector2(gx + 54, ground - 30), 0.7)
			draw_rect(Rect2(gx - 11, ground - 30, 2, 30), Pal.WOOD_DARK)
			draw_rect(Rect2(gx + 53, ground - 30, 2, 30), Pal.WOOD_DARK)
			if chapter == 33:
				# Riddle runes glow over the arch.
				for i in 5:
					var a := 0.4 + 0.6 * absf(sin(_time * 2.0 + i))
					draw_rect(Rect2(gx + 4 + i * 8, ground - 66, 5, 5), Color(Pal.LILAC, a))
			_hero(Vector2(mid - 60, ground), "", "idle")
			_friend_at(Vector2(mid + 60, ground), "MIRA", true)
		41, 42, 43, 44:
			# The academy: two portals, a small test realm and the great one.
			_portal(Vector2(mid - 10, ground - 30), Pal.TEAL)
			PixelFont.draw_centered(self, mid - 10, ground - 70, "STAGING", Pal.TEAL, 1, Pal.INK)
			_portal(Vector2(mid + 60, ground - 30), Pal.GREEN if int(_time) % 3 else Pal.GOLD)
			PixelFont.draw_centered(self, mid + 60, ground - 70, "PRODUCTION", Pal.GREEN, 1, Pal.INK)
			_hero(Vector2(mid - 70, ground), "", "idle")
			_friend_at(Vector2(mid - 50, ground), "SAM")
			if chapter >= 43:
				_key(Vector2(mid - 40, ground - 40 + bob))
		0:
			_cloud_house(Vector2(mid - 30, r.position.y + 6 + bob), "SKY LIBRARY")
			_friend_at(Vector2(mid - 40, ground), "MIRA")
			_hero(Vector2(mid, ground), "", "cheer")
			_friend_at(Vector2(mid + 40, ground), "SAM", true)
			_sparkles(Vector2(mid, ground - 30))


func _flag(foot: Vector2, label: String, c: Color) -> void:
	draw_rect(Rect2(foot.x, foot.y - 56, 2, 56), Pal.WOOD_DARK)
	var wave := round(sin(_time * 4.0) * 2.0)
	draw_rect(Rect2(foot.x + 2, foot.y - 56, 30, 16 + wave), Pal.INK)
	draw_rect(Rect2(foot.x + 2, foot.y - 55, 29, 14 + wave), c)
	PixelFont.draw(self, Vector2(foot.x + 5, foot.y - 51), label, Pal.INK)


func _portal(c: Vector2, col: Color) -> void:
	for i in 12:
		var a := _time * 2.0 + i * TAU / 12.0
		var p := c + Vector2(cos(a) * 16.0, sin(a) * 24.0)
		draw_rect(Rect2(p.round(), Vector2(3, 3)), col)
	draw_circle(c, 10, Color(col, 0.25 + 0.15 * sin(_time * 5.0)))
	draw_rect(Rect2(c.x - 20, c.y + 26, 40, 4), Pal.STONE_LIGHT)


func _key(at: Vector2) -> void:
	draw_circle(at, 5, Pal.INK)
	draw_circle(at, 4, Pal.GOLD)
	draw_rect(Rect2(at.x + 3, at.y - 1, 14, 3), Pal.GOLD)
	draw_rect(Rect2(at.x + 12, at.y + 2, 2, 4), Pal.GOLD)
	draw_rect(Rect2(at.x + 15, at.y + 2, 2, 3), Pal.GOLD)


func _hero(feet: Vector2, who: String, pose: String) -> void:
	var tex := Sprites.hero(pose, int(_time * 0.4) % 7 == 0, who)
	draw_texture_rect(tex, Rect2(feet + Vector2(-12, -32), Vector2(24, 32)), false)


func _friend_at(feet: Vector2, who: String, flip: bool = false) -> void:
	var pose := "idle" if int(_time * 1.5 + feet.x) % 2 == 0 else "idle_b"
	var tex := Sprites.friend(who, pose)
	var rect := Rect2(feet + Vector2(12, -32), Vector2(-24, 32)) if flip else Rect2(feet + Vector2(-12, -32), Vector2(24, 32))
	draw_texture_rect(tex, rect, false)
	PixelFont.draw_centered(self, feet.x, feet.y + 4, who, Pal.LILAC if who == "MIRA" else Pal.SKY_BLUE, 1, Pal.INK)


func _book(at: Vector2) -> void:
	draw_rect(Rect2(at - Vector2(1, 1), Vector2(30, 20)), Pal.INK)
	draw_rect(Rect2(at, Vector2(14, 18)), Pal.PAPER)
	draw_rect(Rect2(at + Vector2(14, 0), Vector2(14, 18)), Pal.PAPER_SHADE)
	draw_rect(Rect2(at + Vector2(13, 0), Vector2(2, 18)), Pal.WOOD_DARK)
	for i in 4:
		draw_rect(Rect2(at + Vector2(2, 3 + i * 4), Vector2(9, 1)), Pal.STONE_LIGHT)


func _page(at: Vector2, conflict: bool, ink: Color = Pal.STONE_LIGHT) -> void:
	draw_rect(Rect2(at - Vector2(1, 1), Vector2(14, 18)), Pal.INK)
	draw_rect(Rect2(at, Vector2(12, 16)), Pal.PAPER)
	for i in 3:
		var c := ink
		if conflict:
			c = Pal.RED if i == 0 else (Pal.GREEN if i == 2 else Pal.STONE_LIGHT)
		draw_rect(Rect2(at + Vector2(2, 3 + i * 4), Vector2(8, 1)), c)


func _cloud_house(at: Vector2, label: String) -> void:
	for i in 5:
		draw_circle(at + Vector2(i * 12 - 6, 30), 10, Pal.WHITE)
	draw_rect(Rect2(at + Vector2(4, 6), Vector2(36, 20)), Pal.INK)
	draw_rect(Rect2(at + Vector2(5, 7), Vector2(34, 18)), Pal.NIGHT_2)
	draw_rect(Rect2(at + Vector2(18, 15), Vector2(8, 10)), Pal.GOLD)
	for i in 3:
		draw_rect(Rect2(at + Vector2(2 + i * 2, 4 - i * 2), Vector2(40 - i * 4, 2)), Pal.RUST)
	if label != "":
		PixelFont.draw_centered(self, at.x + 22, at.y - 8, label, Pal.WHITE, 1, Pal.INK)


func _fire(feet: Vector2, s: float) -> void:
	draw_rect(Rect2(feet + Vector2(-10, -3), Vector2(20, 3)), Pal.WOOD_DARK)
	for i in 6:
		var h := (6.0 + 6.0 * absf(sin(_time * 7.0 + i * 1.7))) * s
		var x := feet.x - 8 + i * 3
		draw_rect(Rect2(x, feet.y - 3 - h, 3, h), Pal.ORANGE if i % 2 else Pal.RED)
		draw_rect(Rect2(x + 1, feet.y - 3 - h * 0.5, 1, h * 0.5), Pal.YELLOW)


func _ladder(feet: Vector2) -> void:
	draw_rect(Rect2(feet + Vector2(-6, -40), Vector2(2, 40)), Pal.GOLD)
	draw_rect(Rect2(feet + Vector2(4, -40), Vector2(2, 40)), Pal.GOLD)
	for i in 5:
		draw_rect(Rect2(feet + Vector2(-6, -36 + i * 8), Vector2(12, 1)), Pal.GOLD)


func _bubble(feet: Vector2, text: String) -> void:
	var w := PixelFont.width(text) + 6
	var b := Rect2(feet.x - w * 0.5, feet.y - 30, w, 11)
	draw_rect(b.grow(1), Pal.INK)
	draw_rect(b, Pal.WHITE)
	draw_rect(Rect2(feet.x - 1, b.end.y, 3, 2), Pal.WHITE)
	PixelFont.draw(self, b.position + Vector2(3, 2), text, Pal.INK)


func _sparkles(at: Vector2) -> void:
	for i in 5:
		var a := _time * 1.5 + i * TAU / 5.0
		var p := at + Vector2(cos(a), sin(a)) * 16.0
		draw_rect(Rect2(p.round(), Vector2(1, 1) * (2 if i % 2 else 1)), Pal.YELLOW)


func _dots(a: Vector2, b: Vector2) -> void:
	for i in 8:
		var k := fposmod(i / 8.0 + _time * 0.4, 1.0)
		draw_rect(Rect2(a.lerp(b, k).round(), Vector2(2, 2)), Pal.PURPLE)


func _clock(c: Vector2, t: float) -> void:
	draw_circle(c, 11, Pal.INK)
	draw_circle(c, 10, Pal.PAPER)
	var a := -t * 3.0
	draw_line(c, c + Vector2(cos(a), sin(a)) * 8.0, Pal.INK, 1.0)
	draw_line(c, c + Vector2(cos(a * 0.2), sin(a * 0.2)) * 5.0, Pal.RUST, 1.0)

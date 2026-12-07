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
## Subtitles show one paragraph at a time, moving on by themselves or with a tap.
var _paras: Array = []
var _para := 0
var _hold := 0.0
var _backdrop: Backdrop

const CPS := 42.0
## Seconds the big title card holds before it rises and the words begin.
const TITLE_HOLD := 1.8
## Before the very first chapter: the world, the curse, and who is telling the tale.
const PROLOGUE := [
	"Long ago, the Realm of Repos kept its history in journals. Every spell, every bridge, every tower was written down.",
	"Then came the Forgetting: a grey fog that swallows any work not sealed in ink. Whole kingdoms woke one morning with nothing.",
	"I am the Chronicler. From this crystal I watch, and I tell what I see. And today I see you, a young wizard with an empty journal.",
	"Learn the old spells, and nothing you make will ever be forgotten again.",
]
const EPILOGUE := [
	"Twenty chapters. One journal, safe in the Sky Library, shipped through the Portal, keeping a whole realm alive.",
	"The grey fog rolls back past the hills. Nothing you wrote will ever be forgotten again.",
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
	var lines: Array = PROLOGUE if chapter == -1 else (EPILOGUE if chapter == 0 else Story.intro(chapter))
	_paras = lines.duplicate()
	_text = str(_paras[0]) if not _paras.is_empty() else ""
	Sfx.play("page")
	Sfx.music("title")
	Sfx.stop_voice()
	var title := "Prologue. The Forgetting" if chapter == -1 else ("Epilogue" if chapter == 0 else Story.chapter(chapter).replace(" - ", ". ").capitalize())
	var spoken: String = title + ". " + " ".join(lines)
	Sfx.say(spoken)
	# The title card holds the screen first; the narration types in after it.
	_typed = -TITLE_HOLD * CPS
	# With a recorded clip, the words follow the voice: each paragraph is a span of the spoken text.
	_spoken = spoken
	_clip = Sfx.clip_length(spoken)
	if _clip > 0.0:
		var at := (title + ". ").length()
		_spans = []
		for l in lines:
			var n := str(l).length()
			_spans.append([at, at + n])
			at += n + 1


## Voice sync: the clip's length, and each paragraph's [start, end] in it, in seconds.
var _clip := 0.0
var _spans: Array = []
var _voice_t := 0.0
var _spoken := ""


func _synced() -> bool:
	return _clip > 0.0 and _para < _spans.size()


func _process(delta: float) -> void:
	size = get_viewport_rect().size
	_time += delta
	var before := int(_typed)
	if _synced():
		var pos := Sfx.voice_pos()
		_voice_t = pos if pos >= 0.0 else _voice_t + delta
		var sp: Array = _spans[_para]
		var said := Sfx.chars_at(_spoken, _voice_t, _clip)
		_typed = clampf(maxf(_typed, float(said - int(sp[0]))), _typed, _text.length())
		# The next paragraph starts when the voice reaches it.
		if _para < _paras.size() - 1 and said >= int(_spans[_para + 1][0]):
			_next_para()
		if int(_typed) != before and int(_typed) % 3 == 0 and _typed < _text.length():
			Sfx.play("key", randf_range(1.2, 1.5))
		queue_redraw()
		return
	_typed = minf(_typed + delta * CPS, _text.length())
	if int(_typed) != before and int(_typed) % 3 == 0 and _typed < _text.length():
		Sfx.play("key", randf_range(1.2, 1.5))
	if _typed >= _text.length():
		_hold += delta
		if _hold > 2.6 and _para < _paras.size() - 1:
			_next_para()
	queue_redraw()


func _next_para() -> void:
	_para += 1
	_text = str(_paras[_para])
	_typed = 0.0
	_hold = 0.0
	Sfx.play("page", 1.3)


func _advance() -> void:
	if _time < 0.3:
		return
	if _typed < _text.length():
		_typed = _text.length()
	elif _para < _paras.size() - 1:
		_next_para()
		if _synced():
			# Skip the voice ahead with the words.
			_voice_t = float(_spans[_para][0]) / maxf(1.0, float(_spoken.length())) * _clip
			Sfx.voice_seek(_voice_t)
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
	# A film, not a page: letterbox bars, the scene filling the screen with a slow push-in,
	# a big title card that rises into the top bar, then subtitles typing over a dark band.
	var vp := size
	var portrait := vp.y > vp.x
	draw_rect(Rect2(Vector2.ZERO, vp), Pal.INK)
	var bars := clampf(_time * 2.0, 0.0, 1.0)
	var bar_h := round((34.0 if portrait else 24.0) * bars)
	# The scene, scaled to the screen width, drifting slowly closer.
	var area := Rect2(0, bar_h, vp.x, (vp.y * 0.66 if portrait else vp.y) - bar_h * (1.0 if portrait else 2.0))
	var push := 1.0 + minf(_time, 14.0) * 0.006
	var k := vp.x / 260.0 * push
	var scene_h := area.size.y / k
	var off := Vector2(area.position.x - (vp.x * push - vp.x) * 0.5, area.position.y)
	draw_set_transform(off, 0.0, Vector2(k, k))
	_scene(Rect2(Vector2.ZERO, Vector2(260.0, scene_h)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Vignette: darker toward the edges of the scene.
	for i in 6:
		var a := 0.10 * (6 - i) / 6.0
		draw_rect(Rect2(area.position.x, area.position.y + i * 3, area.size.x, 3), Color(Pal.INK, a * 2.0))
		draw_rect(Rect2(area.position.x, area.end.y - (i + 1) * 3, area.size.x, 3), Color(Pal.INK, a * 2.0))
		draw_rect(Rect2(area.position.x + i * 3, area.position.y, 3, area.size.y), Color(Pal.INK, a))
		draw_rect(Rect2(area.end.x - (i + 1) * 3, area.position.y, 3, area.size.y), Color(Pal.INK, a))
	# Bars.
	draw_rect(Rect2(0, 0, vp.x, bar_h), Pal.INK)
	if not portrait:
		draw_rect(Rect2(0, vp.y - bar_h, vp.x, bar_h), Pal.INK)
	draw_rect(Rect2(0, bar_h, vp.x, 1), Color(Pal.GOLD, 0.35 * bars))
	if not portrait:
		draw_rect(Rect2(0, vp.y - bar_h - 1, vp.x, 1), Color(Pal.GOLD, 0.35 * bars))
	else:
		draw_rect(Rect2(0, area.end.y, vp.x, 1), Color(Pal.GOLD, 0.35 * bars))
	# Title card.
	var title := "PROLOGUE - THE FORGETTING" if chapter == -1 else ("EPILOGUE" if chapter == 0 else Story.chapter(chapter))
	var head := title.get_slice(" - ", 0)
	var name := title.get_slice(" - ", 1) if title.contains(" - ") else ""
	var cx := vp.x * 0.5
	var rise := clampf((_time - TITLE_HOLD) / 0.6, 0.0, 1.0)
	rise = rise * rise * (3.0 - 2.0 * rise)
	var card_alpha := clampf((_time - 0.3) * 2.5, 0.0, 1.0)
	var big := 3 if PixelFont.width(name, 3) < vp.x - 20 else 2
	if PixelFont.width(name, big) > vp.x - 12:
		big = 1
	var mid_y := area.position.y + area.size.y * 0.38
	if rise < 1.0:
		# Centre stage: a dark band, the chapter in gold, the name large, ornaments either side.
		var band := Rect2(0, mid_y - 18, vp.x, 26 + 7 * big)
		draw_rect(band, Color(Pal.INK, 0.65 * card_alpha * (1.0 - rise)))
		var ca := card_alpha * (1.0 - rise)
		var spread := minf(1.0, (_time - 0.3) * 1.6)
		var hw := PixelFont.width(head) * 0.5 + 8
		draw_rect(Rect2(cx - hw - 40 * spread, mid_y - 10, 40 * spread, 1), Color(Pal.GOLD, ca))
		draw_rect(Rect2(cx + hw, mid_y - 10, 40 * spread, 1), Color(Pal.GOLD, ca))
		_diamond(Vector2(cx - hw - 40 * spread - 3, mid_y - 10), Color(Pal.GOLD, ca))
		_diamond(Vector2(cx + hw + 40 * spread + 3, mid_y - 10), Color(Pal.GOLD, ca))
		PixelFont.draw_centered(self, cx, mid_y - 13, head, Color(Pal.GOLD, ca), 1, Color(Pal.INK, ca))
		if name != "":
			var shine := clampf((_time - 0.6) * 1.2, 0.0, 1.0)
			PixelFont.draw_title(self, cx, mid_y, name, Color(Pal.WHITE, ca), Color(Pal.GOLD.lerp(Pal.ORANGE, 1.0 - shine), ca), big)
	if rise > 0.0:
		# Up in the top bar, small.
		var ty := lerpf(mid_y, 4.0 if portrait else 3.0, rise)
		var label := head + ("  -  " + name if name != "" else "")
		if PixelFont.width(label) > vp.x - 8:
			label = name if name != "" else head
		PixelFont.draw_centered(self, cx, ty + (8 if portrait else 6), label, Color(Pal.GOLD, rise), 1, Pal.INK)
	# Subtitles.
	const FACE := 40.0
	var chars := int(((vp.x if portrait else round(vp.x * 0.6)) - 24.0 - FACE) / PixelFont.ADVANCE)
	var rows: Array = []
	for para in _text.split("\n"):
		rows.append_array(_wrap(para, chars))
		rows.append("")
	if not rows.is_empty():
		rows.pop_back()
	var line_h := 11.0
	var box_h := maxf(rows.size() * line_h + 14.0, 46.0)
	var box := Rect2(8, area.end.y + 10, vp.x - 16, box_h) if portrait else Rect2(8, bar_h + 8, round(vp.x * 0.6), box_h)
	var show_box := clampf((_typed + 4.0) / 4.0, 0.0, 1.0)
	if show_box > 0.0:
		draw_rect(box.grow(1), Color(Pal.INK, 0.85 * show_box))
		draw_rect(box, Color(Pal.NIGHT_1 if not portrait else Pal.VOID, 0.82 * show_box))
		draw_rect(Rect2(box.position.x, box.position.y, box.size.x, 1), Color(Pal.GOLD, 0.4 * show_box))
		# The narrator's seal in the corner.
		_diamond(Vector2(box.position.x + 1, box.position.y), Color(Pal.GOLD, show_box))
		_diamond(Vector2(box.end.x - 1, box.position.y), Color(Pal.GOLD, show_box))
	if show_box > 0.0:
		_chronicler(Vector2(box.position.x + 6, box.position.y + 6), show_box, _typed < _text.length())
	var left := int(_typed)
	var y := box.position.y + 8
	for row in rows:
		if left <= 0:
			break
		var part: String = row.substr(0, mini(left, row.length()))
		PixelFont.draw(self, Vector2(box.position.x + 8 + FACE, y), part, Pal.PAPER, 1, Pal.INK)
		left -= row.length() + (1 if row != "" else 0)
		y += line_h
	# Journey pips and the prompt.
	var foot: float = vp.y - 14 if portrait else vp.y - bar_h + 7
	if chapter >= 1 and chapter <= Levels.STORY and portrait:
		var py := foot - 22
		var pip := 9.0
		var x0 := cx - Levels.STORY * pip * 0.5
		for i in Levels.STORY:
			var c: Color = Pal.RUST if i + 1 < chapter else (Pal.GOLD if i + 1 == chapter else Pal.STONE)
			draw_rect(Rect2(x0 + i * pip + 1, py, pip - 3, 5), Pal.INK)
			draw_rect(Rect2(x0 + i * pip + 2, py + 1, pip - 5, 3), c)
		PixelFont.draw_centered(self, cx, py - 11, "CHAPTER %d OF %d" % [chapter, Levels.STORY], Pal.DUSK)
	if _paras.size() > 1 and show_box > 0.0:
		# Which paragraph of the page this is.
		for i in _paras.size():
			var dc := Pal.GOLD if i == _para else (Pal.STONE_LIGHT if i < _para else Pal.STONE)
			draw_rect(Rect2(box.end.x - 8 - (_paras.size() - 1 - i) * 6, box.end.y - 6, 3, 3), dc)
	if _typed >= _text.length() and _para == _paras.size() - 1 and int(_time * 2.5) % 2 == 0:
		var prompt := "TAP TO BEGIN" if chapter > 0 else "TAP TO CONTINUE"
		PixelFont.draw_centered(self, cx, foot, prompt, Pal.YELLOW, 1, Pal.INK)
	elif _time > 1.0 and not (_typed >= _text.length() and _para == _paras.size() - 1):
		PixelFont.draw_right(self, vp.x - 6, foot, "TAP: NEXT", Color(Pal.DUSK, 0.7))
	# Fade in from black.
	if _time < 0.6:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(Pal.INK, 1.0 - _time / 0.6))


func _diamond(c: Vector2, col: Color) -> void:
	draw_rect(Rect2(c.x - 1, c.y - 2, 3, 5), col)
	draw_rect(Rect2(c.x - 2, c.y - 1, 5, 3), col)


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
	# Sky: banded gradient, dusk-warm near the horizon.
	var top := Pal.NIGHT_0 if night else Color("2a2140")
	var low := Color("221a3a") if night else Color("5a3f5e")
	var bands := 10
	for i in bands:
		var t := i / float(bands - 1)
		draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.7 * i / bands, r.size.x, r.size.y * 0.7 / bands + 1), top.lerp(low, t * t))
	var horizon := r.position.y + r.size.y * 0.7
	# Stars that twinkle, a moon, and now and then a shooting star.
	for i in 40:
		var sx := r.position.x + fposmod(i * 61.7 + _time * 1.5, r.size.x)
		var sy := r.position.y + 3 + fposmod(i * 23.3, r.size.y * 0.55)
		var tw := 0.3 + 0.5 * (0.5 + 0.5 * sin(_time * (1.5 + i % 5) + i))
		draw_rect(Rect2(sx, sy, 1, 1), Color(Pal.LILAC if i % 3 else Pal.WHITE, tw))
	var moon := Vector2(r.position.x + r.size.x * 0.8, r.position.y + 18)
	draw_circle(moon, 9, Color(Pal.PAPER, 0.15))
	draw_circle(moon, 7, Pal.PAPER)
	draw_circle(moon + Vector2(2, -1), 2, Pal.PAPER_SHADE)
	draw_circle(moon + Vector2(-3, 2), 1.5, Pal.PAPER_SHADE)
	var shoot := fmod(_time, 4.5)
	if shoot < 0.7:
		var f := shoot / 0.7
		var head := Vector2(r.position.x + r.size.x * (0.15 + 0.5 * f), r.position.y + 8 + 22 * f)
		for j in 10:
			draw_rect(Rect2(head - Vector2(j * 2.2, j * 0.9), Vector2(1, 1)), Color(Pal.WHITE, (1.0 - j / 10.0) * (1.0 - f)))
	# Far mountains and a castle on the ridge, in two layers of haze.
	for layer in 2:
		var col := Color("3a2d55") if layer == 0 else Color("2c2244")
		if night:
			col = col.darkened(0.3)
		var base := horizon + layer * 6
		var drift := _time * (1.0 + layer * 2.0)
		var x := r.position.x - 40
		var w := 0
		while x < r.end.x + 40:
			var h := 10.0 + fposmod((w * 37 + layer * 11) * 1.7, 18.0) + layer * 4.0
			var bx := x - fposmod(drift, 40.0)
			draw_colored_polygon(PackedVector2Array([Vector2(bx, base), Vector2(bx + 22, base - h), Vector2(bx + 44, base)]), col)
			x += 30
			w += 1
		draw_rect(Rect2(r.position.x, base, r.size.x, r.end.y - base), col)
	var cx := r.position.x + r.size.x * 0.22
	var cy := horizon - 4
	var keep := Color("1f1830")
	draw_rect(Rect2(cx, cy - 14, 18, 14), keep)
	draw_rect(Rect2(cx - 4, cy - 20, 6, 20), keep)
	draw_rect(Rect2(cx + 16, cy - 22, 6, 22), keep)
	for t in [cx - 4, cx + 16]:
		draw_colored_polygon(PackedVector2Array([Vector2(t - 1, cy - 20 - (2 if t == cx + 16 else 0)), Vector2(t + 3, cy - 27 - (2 if t == cx + 16 else 0)), Vector2(t + 7, cy - 20 - (2 if t == cx + 16 else 0))]), keep)
	if int(_time * 2.0) % 5 != 0:
		draw_rect(Rect2(cx + 18, cy - 17, 1, 2), Pal.YELLOW)
	draw_rect(Rect2(cx + 7, cy - 9, 2, 2), Pal.ORANGE)
	# Ground: stone with a mossy lip and a few tufts.
	var ground := r.end.y - 14
	draw_rect(Rect2(r.position.x, ground, r.size.x, 14), Pal.STONE)
	for i in int(r.size.x / 12):
		draw_rect(Rect2(r.position.x + i * 12 + (i % 2) * 6, ground + 6 + (i % 3) * 2, 7, 1), Pal.STONE_HI)
	draw_rect(Rect2(r.position.x, ground, r.size.x, 3), Pal.MOSS)
	draw_rect(Rect2(r.position.x, ground, r.size.x, 1), Pal.LEAF)
	for i in int(r.size.x / 17):
		var gx := r.position.x + i * 17 + 5
		draw_rect(Rect2(gx, ground - 2, 1, 2), Pal.LEAF)
		draw_rect(Rect2(gx + 2, ground - 3, 1, 3), Pal.LEAF)
	# Fireflies drifting over the grass.
	for i in 6:
		var fx := r.position.x + fposmod(i * 47.0 + sin(_time * 0.7 + i) * 12.0, r.size.x)
		var fy := ground - 10 - 8 * sin(_time * 1.3 + i * 2.0)
		draw_rect(Rect2(fx, fy, 1, 1), Color(Pal.YELLOW, 0.4 + 0.4 * sin(_time * 4.0 + i)))
	var mid := r.position.x + r.size.x * 0.5
	var bob := round(sin(_time * 3.0) * 1.5)
	match chapter:
		-1:
			# The Chronicler's crystal, huge, and the grey Forgetting rolling in from the right,
			# eating pages that were never sealed.
			var orb := Vector2(mid, ground - 40)
			var pulse := 0.5 + 0.5 * sin(_time * 2.0)
			draw_circle(orb, 27, Color(Pal.PURPLE, 0.12 + 0.08 * pulse))
			draw_circle(orb, 21, Pal.INK)
			draw_circle(orb, 20, Pal.NAVY)
			draw_circle(orb, 17, Pal.PURPLE.lerp(Pal.SKY_BLUE, pulse))
			for k in 6:
				var ang := _time * 1.4 + k * TAU / 6.0
				draw_rect(Rect2(orb + Vector2(cos(ang), sin(ang) * 0.6) * 11.0, Vector2(2, 2)), Color(Pal.WHITE, 0.7))
			draw_rect(Rect2(orb + Vector2(-9, -11), Vector2(5, 2)), Color(Pal.WHITE, 0.6))
			draw_rect(Rect2(orb.x - 14, orb.y + 18, 28, 6), Pal.INK)
			draw_rect(Rect2(orb.x - 13, orb.y + 18, 26, 5), Pal.WOOD)
			draw_rect(Rect2(orb.x - 13, orb.y + 18, 26, 1), Pal.GOLD)
			draw_rect(Rect2(orb.x - 8, orb.y + 23, 16, ground - orb.y - 23), Pal.WOOD_DARK)
			var edge := r.end.x - 60.0 - sin(_time * 0.8) * 10.0
			for i in 18:
				var fy := r.position.y + r.size.y * 0.25 + i * (r.size.y * 0.75 / 18.0)
				var wob := sin(_time * 1.7 + i * 0.9) * 6.0
				draw_rect(Rect2(edge + wob, fy, r.end.x - edge - wob, r.size.y * 0.75 / 18.0 + 1), Color(Pal.MIST.darkened(0.5), 0.55))
			for i in 4:
				var px := edge - 18 + fposmod(i * 23.0 - _time * 6.0, 60.0)
				var fade := clampf((px - edge + 20) / 30.0, 0.0, 1.0)
				_page(Vector2(px, ground - 24 - (i % 2) * 10), false, Color(Pal.STONE_LIGHT, 1.0 - fade))
			_hero(Vector2(r.position.x + 40, ground), "", "idle")
			_book(Vector2(r.position.x + 52, ground - 14))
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
			_friend_at(Vector2(mid + 62, ground), "MIRA")
			_friend_at(Vector2(mid + 96, ground), "SAM")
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
		45, 46, 47, 48:
			# The guild: the familiar, a spark of orange light, and the rooms it works in.
			for d in 2:
				var dx := mid + 14 + d * 56
				draw_rect(Rect2(dx - 13, ground - 40, 26, 40), Pal.INK)
				draw_rect(Rect2(dx - 12, ground - 39, 24, 39), Pal.WOOD_DARK)
				draw_rect(Rect2(dx - 9, ground - 34, 18, 34), Color(Pal.ORANGE, 0.25 + 0.15 * sin(_time * 2.0 + d)))
				draw_rect(Rect2(dx + 5, ground - 18, 2, 2), Pal.GOLD)
				PixelFont.draw_centered(self, dx, ground - 50, "I" if d == 0 else "II", Pal.GOLD, 1, Pal.INK)
			_familiar(Vector2(mid - 20, ground - 34 + bob * 2.0))
			_hero(Vector2(mid - 60, ground), "", "idle")
			if chapter >= 47:
				_familiar(Vector2(mid + 70, ground - 52 + bob), 0.6)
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
			_cloud_house(Vector2((mid - 30) if size.y > size.x else (mid + 50), r.position.y + 26 + bob), "SKY LIBRARY")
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
	Gear.draw(self, who, feet, 2.0, -1 if flip else 1, _time)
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


## The Chronicler, who tells the tale: an old hooded sage lit from below by a crystal ball.
## 34x34, eyes glowing, the crystal brightening while the words are still coming.
func _chronicler(at: Vector2, a: float, talking: bool) -> void:
	var f := Rect2(at, Vector2(34, 34))
	draw_rect(f.grow(1), Color(Pal.GOLD, 0.6 * a))
	draw_rect(f, Color(Pal.INK, a))
	var glow := 0.5 + 0.5 * sin(_time * (8.0 if talking else 2.0))
	draw_rect(f.grow(-1), Color(Color("1a1030"), a))
	var c := f.position + Vector2(17, 0)
	var hood := Color("3a2a5a")
	var hood_d := Color("261a40")
	# Hood: a tall rounded cowl with a point.
	draw_rect(Rect2(c.x - 2, f.position.y + 3, 4, 3), Color(hood, a))
	draw_rect(Rect2(c.x - 6, f.position.y + 6, 12, 4), Color(hood, a))
	draw_rect(Rect2(c.x - 9, f.position.y + 10, 18, 18), Color(hood, a))
	draw_rect(Rect2(c.x - 11, f.position.y + 18, 22, 15), Color(hood_d, a))
	# Shadowed face, two glowing eyes.
	draw_rect(Rect2(c.x - 6, f.position.y + 12, 12, 10), Color(Pal.INK, a))
	var eye := Color(Pal.SKY_BLUE.lerp(Pal.WHITE, glow * 0.5), a)
	draw_rect(Rect2(c.x - 4, f.position.y + 15, 2, 1), eye)
	draw_rect(Rect2(c.x + 2, f.position.y + 15, 2, 1), eye)
	# Long white beard, moving a little while speaking.
	var jaw := 1.0 if talking and int(_time * 8.0) % 2 == 0 else 0.0
	draw_rect(Rect2(c.x - 4, f.position.y + 19 + jaw, 8, 6), Color(Pal.PAPER, a))
	draw_rect(Rect2(c.x - 3, f.position.y + 25 + jaw, 6, 3), Color(Pal.PAPER_SHADE, a))
	draw_rect(Rect2(c.x - 1, f.position.y + 28 + jaw, 2, 2), Color(Pal.PAPER_SHADE, a))
	draw_rect(Rect2(c.x - 3, f.position.y + 18, 6, 1), Color(Pal.PAPER, a))
	# The crystal ball in the hands, lighting everything from below.
	var orb := Vector2(c.x, f.end.y - 4)
	draw_circle(orb, 6, Color(Pal.SKY_BLUE, (0.15 + 0.15 * glow) * a))
	draw_circle(orb, 3.5, Color(Pal.SKY_BLUE.lerp(Pal.WHITE, glow * 0.6), a))
	draw_rect(Rect2(orb - Vector2(2, 2), Vector2(1, 1)), Color(Pal.WHITE, a))
	draw_rect(Rect2(c.x - 9, f.end.y - 3, 4, 2), Color(Pal.PAPER_SHADE, a))
	draw_rect(Rect2(c.x + 5, f.end.y - 3, 4, 2), Color(Pal.PAPER_SHADE, a))


## The familiar: a small spirit of orange light with eight soft rays, bobbing and turning.
func _familiar(at: Vector2, a: float = 1.0) -> void:
	var c := Color("ff9a5c")
	for r in [12, 8]:
		draw_circle(at, r, Color(c, 0.08 * a))
	for i in 8:
		var ang := _time * 0.6 + TAU * float(i) / 8.0
		var tip := at + Vector2(cos(ang), sin(ang)) * (7.0 + 1.5 * sin(_time * 4.0 + i))
		draw_line(at, tip.round(), Color(c, a), 2.0)
	draw_circle(at, 3, Color(Pal.PAPER, a))
	draw_rect(Rect2(at.x - 2, at.y - 1, 1, 1), Color(Pal.INK, a))
	draw_rect(Rect2(at.x + 1, at.y - 1, 1, 1), Color(Pal.INK, a))

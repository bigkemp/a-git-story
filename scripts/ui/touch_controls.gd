class_name TouchControls
extends Node2D

## Phone and tablet controls, made for thumbs rather than tiny buttons:
## - left half of the screen: a floating stick. Put a thumb down anywhere and slide left/right.
## - right half: touch anywhere to jump (hold for a higher jump).
## - a big ">_ TERMINAL" button at the bottom middle.
## They press the same input actions as the keyboard.

signal terminal_pressed

const DEAD := 7.0        # px of slide before the stick moves you
const REACH := 26.0      # the stick's base follows the thumb past this, so turning around is quick
const TERM_SIZE := Vector2(92, 26)

## Taps inside these are left alone (the HUD's pause button).
var blocked_rects: Array = []
## Pixels at the bottom covered by the docked terminal (portrait), set by the level.
var bottom_inset := 0.0
## The terminal button shows only while standing at a >_ post.
var show_terminal := true
var enabled := true
## While the docked scroll is open the hint rings stay hidden (the stick still works).
var quiet := false
var _stick_finger := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _jump_finger := -1
var _term_finger := -1
var _term_rect := Rect2()
var _time := 0.0
var _used := false
var _stick_jump := false
## Expanding rings where a thumb tapped to jump: [position, age].
var _ripples: Array = []


func _process(delta: float) -> void:
	_time += delta
	for r in _ripples:
		r[1] += delta
	_ripples = _ripples.filter(func(r): return r[1] < 0.35)
	var vp := get_viewport_rect().size
	_term_rect = Rect2(Vector2(round(vp.x * 0.5 - TERM_SIZE.x * 0.5), vp.y - TERM_SIZE.y - 6), TERM_SIZE)
	if Layout.portrait or not show_terminal:
		# Portrait docks the terminal below; elsewhere the button waits for a >_ post.
		_term_rect = Rect2(-1000, -1000, 0, 0)
	queue_redraw()


## Where thumbs control the player: the whole screen, or just the level view in portrait.
func _area() -> Rect2:
	var vp := get_viewport_rect().size
	if Layout.portrait:
		return Rect2(0, 0, vp.x, vp.y - bottom_inset)
	return Rect2(Vector2.ZERO, vp)


func set_moving_visible(v: bool) -> void:
	enabled = v
	visible = v
	if not v:
		_release_all()


func _release_all() -> void:
	_stick_finger = -1
	_jump_finger = -1
	_term_finger = -1
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("jump")


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	var vp := get_viewport_rect().size
	if event is InputEventScreenTouch:
		var i: int = event.index
		var p: Vector2 = event.position
		if event.pressed:
			for r in blocked_rects:
				if (r as Rect2).has_point(p):
					return
			if _term_rect.grow(4).has_point(p):
				_term_finger = i
				get_viewport().set_input_as_handled()
				return
			if not _area().has_point(p):
				return
			_used = true
			if p.x < vp.x * 0.5:
				if _stick_finger < 0:
					_stick_finger = i
					_stick_origin = p
					_stick_pos = p
			elif _jump_finger < 0:
				_jump_finger = i
				_ripples.append([p, 0.0])
				Input.action_press("jump")
			get_viewport().set_input_as_handled()
		else:
			if i == _term_finger:
				_term_finger = -1
				if _term_rect.grow(10).has_point(p):
					Sfx.play("click")
					terminal_pressed.emit()
			elif i == _stick_finger:
				_stick_finger = -1
				Input.action_release("move_left")
				Input.action_release("move_right")
				if _stick_jump:
					_stick_jump = false
					Input.action_release("jump")
			elif i == _jump_finger:
				_jump_finger = -1
				Input.action_release("jump")
	elif event is InputEventScreenDrag and event.index == _stick_finger:
		_stick_pos = event.position
		var dx := _stick_pos.x - _stick_origin.x
		if absf(dx) > REACH:
			_stick_origin.x = _stick_pos.x - signf(dx) * REACH
		_set_dir(dx)
		# Flick the stick thumb upward to jump too, so one thumb can run and jump.
		var dy := _stick_pos.y - _stick_origin.y
		if dy < -22.0 and not _stick_jump:
			_stick_jump = true
			Input.action_press("jump")
		elif dy > -10.0 and _stick_jump:
			_stick_jump = false
			Input.action_release("jump")
			_stick_origin.y = _stick_pos.y
		get_viewport().set_input_as_handled()


func _set_dir(dx: float) -> void:
	if dx < -DEAD:
		Input.action_release("move_right")
		Input.action_press("move_left")
	elif dx > DEAD:
		Input.action_release("move_left")
		Input.action_press("move_right")
	else:
		Input.action_release("move_left")
		Input.action_release("move_right")


func _draw() -> void:
	var vp := get_viewport_rect().size
	# The stick: where your thumb went down, and the knob following it.
	if _stick_finger >= 0:
		_ring(_stick_origin, REACH + 6, Color(Pal.PAPER, 0.25))
		var knob := _stick_origin + Vector2(clampf(_stick_pos.x - _stick_origin.x, -REACH, REACH), clampf(_stick_pos.y - _stick_origin.y, -REACH, 0.0))
		# Arrows on the base: the one you're pushing toward lights up.
		var dx := _stick_pos.x - _stick_origin.x
		for side in [-1, 1]:
			var lit: bool = signf(dx) == side and absf(dx) > DEAD
			var ax: float = _stick_origin.x + side * (REACH + 1)
			var col := Color(Pal.GOLD, 0.95) if lit else Color(Pal.PAPER, 0.3)
			for k in 4:
				draw_rect(Rect2(ax - side * k - (0 if side > 0 else 1), _stick_origin.y - k, 1, k * 2 + 1), col)
		var up_lit := _stick_jump
		for k in 4:
			draw_rect(Rect2(_stick_origin.x - k, _stick_origin.y - REACH - 1 + k, k * 2 + 1, 1), Color(Pal.GREEN, 0.95) if up_lit else Color(Pal.PAPER, 0.3))
		draw_line(_stick_origin, knob, Color(Pal.INK, 0.5), 3.0)
		_disc(knob, 12, Color(Pal.PAPER, 0.55))
		draw_circle(knob + Vector2(-3, -3), 3, Color(Pal.WHITE, 0.35))
	var ab := _area().end.y
	if _stick_finger < 0 and not quiet and (not _used or _time < 6.0):
		# Until the first touch: show where things are.
		var c := Vector2(58, ab - 40)
		_ring(c, 30, Color(Pal.PAPER, 0.18))
		PixelFont.draw_centered(self, c.x, c.y - 4, "< SLIDE ^", Color(Pal.PAPER, 0.6), 1, Pal.INK)
		var j := Vector2(vp.x - 58, ab - 40)
		_ring(j, 30, Color(Pal.GREEN, 0.25))
		PixelFont.draw_centered(self, j.x, j.y - 4, "TAP: JUMP", Color(Pal.GREEN, 0.75), 1, Pal.INK)
	for r in _ripples:
		var k: float = r[1] / 0.35
		draw_arc(r[0], 6.0 + k * 22.0, 0, TAU, 24, Color(Pal.GREEN, 0.7 * (1.0 - k)), 2.0)
	if _jump_finger >= 0:
		_disc(Vector2(vp.x - 58, ab - 40), 14, Color(Pal.GREEN, 0.35))
	if Layout.portrait or not show_terminal:
		return
	# Terminal button.
	var r := _term_rect
	var pressed := _term_finger >= 0
	draw_rect(Rect2(r.position + Vector2(0, 3), r.size), Pal.INK)
	draw_rect(r.grow(1), Pal.INK)
	var col := Pal.NIGHT_2.lightened(0.2) if pressed else Pal.NIGHT_2
	draw_rect(Rect2(r.position + Vector2(0, 1 if pressed else 0), r.size), Color(col, 0.92))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Pal.NIGHT_2.lightened(0.3))
	var pulse := 0.75 + 0.25 * sin(_time * 4.0)
	PixelFont.draw_centered(self, r.get_center().x, r.position.y + 9 + (1 if pressed else 0), ">_ TERMINAL", Color(Pal.GREEN, pulse))


func _ring(c: Vector2, rad: float, col: Color) -> void:
	draw_arc(c, rad, 0, TAU, 32, Pal.INK, 3.0)
	draw_arc(c, rad, 0, TAU, 32, col, 1.5)


func _disc(c: Vector2, rad: float, col: Color) -> void:
	draw_circle(c, rad + 1, Pal.INK)
	draw_circle(c, rad, col)

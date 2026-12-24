class_name Player
extends CharacterBody2D

## The developer. Small, quick, a little floaty: coyote time, jump buffering, and a shorter hop
## when jump is let go early.

signal landed
signal jumped
signal hard_landed

const RUN_SPEED := 108.0
const ACCEL := 900.0
const FRICTION := 1100.0
const GRAVITY := 900.0
const FALL_GRAVITY := 1020.0
const JUMP_VELOCITY := -292.0
const MAX_FALL := 360.0
const COYOTE := 0.09
const BUFFER := 0.12

var controls_enabled := true
## After the terminal closes (or a chapter starts) a key still held from before doesn't walk you
## off the ledge: movement waits until every direction key has been let go once.
var wait_release := true
var facing := 1
## The pose drawn this frame, shared with friends online.
var pose_name := "idle"
var _coyote := 0.0
var _buffer := 0.0
var _anim_time := 0.0
var _blink := 0.0
var _was_on_floor := true
var _squash := 0.0
var _cheer := 0.0
var sprite: Sprite2D
## Where dust goes; set by the level.
var fx: Fx
var lights: LightField
var _dust_t := 0.0
var _last_frame := -1
var _fall_speed := 0.0
var _flash := 0.0
var _shadow_y := 0.0
var _shadow_on := false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 4.0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(8, 13)
	shape.shape = rect
	shape.position = Vector2(0, -6.5)
	add_child(shape)
	# A cloak that streams behind the wizard, drawn under the sprite.
	_cloak = Node2D.new()
	_cloak.draw.connect(_draw_cloak)
	add_child(_cloak)
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.offset = -Sprites.char_feet("hero")
	sprite.texture = Sprites.hero("idle0")
	add_child(sprite)
	# Standing still for a while, the wizard opens their journal and reads (drawn over the sprite).
	_book = Node2D.new()
	_book.draw.connect(func():
		if _idle_t > 4.0 and _cheer <= 0.0 and sprite.visible:
			var bx := 2.0 * facing
			var flip := int(_idle_t * 0.8) % 4 == 0
			_book.draw_rect(Rect2(bx - 4, -9, 8, 5), Pal.INK)
			_book.draw_rect(Rect2(bx - 3, -8, 3, 3), Pal.PAPER)
			_book.draw_rect(Rect2(bx + 0, -8, 3, 3), Pal.PAPER_SHADE if flip else Pal.PAPER)
			_book.draw_rect(Rect2(bx - 3, -6, 6, 1), Pal.RUST))
	add_child(_book)
	# A staff with a glowing crystal, held on the front side.
	_staff = Node2D.new()
	_staff.draw.connect(_draw_staff)
	add_child(_staff)


func _physics_process(delta: float) -> void:
	var dir := 0.0
	var jump_pressed := false
	var jump_held := false
	if controls_enabled:
		dir = Input.get_axis("move_left", "move_right")
		if wait_release:
			if absf(dir) < 0.01 and not Input.is_action_pressed("jump"):
				wait_release = false
			dir = 0.0
		jump_pressed = Input.is_action_just_pressed("jump")
		jump_held = Input.is_action_pressed("jump")
	if is_on_floor():
		_coyote = COYOTE
	else:
		_coyote -= delta
	if jump_pressed:
		_buffer = BUFFER
	else:
		_buffer -= delta

	var g := GRAVITY if velocity.y < 0.0 and jump_held else FALL_GRAVITY
	if velocity.y < 0.0 and not jump_held:
		g = FALL_GRAVITY * 1.6
	velocity.y = minf(velocity.y + g * delta, MAX_FALL)

	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = JUMP_VELOCITY
		_takeoff_t = 0.07
		_buffer = 0.0
		_coyote = 0.0
		_squash = -1.0
		jumped.emit()
		Sfx.play("jump")
		if fx:
			fx.dust(position, 4, 0.0, 0.8)
		Input.vibrate_handheld(12)

	if absf(dir) > 0.01:
		velocity.x = move_toward(velocity.x, dir * RUN_SPEED, ACCEL * delta)
		facing = 1 if dir > 0.0 else -1
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

	var falling_at := velocity.y
	move_and_slide()

	var on_floor := is_on_floor()
	if not on_floor:
		_fall_speed = maxf(falling_at, 0.0)
	if on_floor and not _was_on_floor:
		var hard := clampf(_fall_speed / MAX_FALL, 0.3, 1.0)
		_squash = hard
		_land_t = 0.12
		landed.emit()
		Sfx.play("land")
		if fx:
			fx.dust(position, 2 + int(hard * 4.0), 0.0, 0.6 + hard)
		if hard > 0.7:
			Input.vibrate_handheld(25)
			hard_landed.emit()
	if on_floor and absf(velocity.x) > 40.0:
		var frame := int(_anim_time * 12.0) % 4
		if frame != _last_frame and (frame == 0 or frame == 2):
			Sfx.play("step", randf_range(0.85, 1.15))
		_last_frame = frame
	if on_floor and absf(velocity.x) > 60.0 and fx:
		_dust_t -= delta
		if _dust_t <= 0.0:
			_dust_t = 0.16
			fx.dust(position + Vector2(-facing * 3, 0), 1, -facing, 0.6)
	_update_shadow(on_floor)
	_was_on_floor = on_floor
	_animate(delta, on_floor)


var _idle_t := 0.0
var _land_t := 0.0
var _takeoff_t := 0.0
var _book: Node2D
var _cloak: Node2D
var _staff: Node2D
var _wave := 0.0
## The crystal glows in the colour of the last spell cast.
var crystal := Pal.SKY_BLUE


func _animate(delta: float, on_floor: bool) -> void:
	_anim_time += delta
	_idle_t = _idle_t + delta if on_floor and absf(velocity.x) < 1.0 else 0.0
	_book.queue_redraw()
	_wave += delta * (4.0 + absf(velocity.x) * 0.06)
	_cloak.position = sprite.position
	_staff.position = sprite.position
	_cloak.queue_redraw()
	_staff.queue_redraw()
	_blink -= delta
	if _blink < -3.0:
		_blink = 0.12
	# Pocket cast frames: idle0-3 (idle2 blinks), a 6-frame run, crouch before a jump, rise /
	# apex / fall in the air, a squash frame on landing, arms up to cheer or cast.
	_land_t -= delta
	_takeoff_t -= delta
	var cyc := fmod(_anim_time, 1.2)
	var pose := "idle0" if cyc < 0.42 else "idle1" if cyc < 0.6 else "idle3" if cyc < 1.02 else "idle1"
	if _blink > 0.0:
		pose = "idle2"
	if not on_floor:
		pose = "jump0" if _takeoff_t > 0.0 else "jump1" if velocity.y < -80.0 else "jump2" if velocity.y < 80.0 else "jump3"
	elif absf(velocity.x) > 10.0:
		pose = "run%d" % (int(_anim_time * 11.0) % 6)
	elif _land_t > 0.0:
		pose = "jump4"
	if _cheer > 0.0:
		_cheer -= delta
		pose = "cheer"
		sprite.position.y = -round(absf(sin((0.9 - _cheer) * 7.0)) * 6.0)
	else:
		sprite.position.y = 0.0
	pose_name = pose
	sprite.texture = Sprites.hero(pose)
	sprite.flip_h = facing < 0
	var feet := Sprites.char_feet("hero")
	sprite.offset = Vector2(-(Sprites.char_size("hero").x - feet.x) if facing < 0 else -feet.x, -feet.y)
	_beam = maxf(0.0, _beam - delta)
	if lights:
		var glow := 0.55 + 0.08 * sin(Time.get_ticks_msec() / 400.0) + (0.7 if _cheer > 0.0 or _beam > 0.0 else 0.0)
		lights.hold("staff", global_position + Vector2(STAFF_TIP.x * facing, STAFF_TIP.y), Color("5ac8ff").lerp(crystal, 0.35), 66.0, glow if sprite.visible and modulate.a > 0.5 else 0.0)
	var tip_w := global_position + sprite.position + Vector2(STAFF_TIP.x * facing, STAFF_TIP.y)
	if not on_floor and absf(velocity.y) > 40.0:
		_trail.push_front(tip_w)
	elif not _trail.is_empty():
		_trail.pop_back()
	if _trail.size() > 6:
		_trail.resize(6)
	_squash = move_toward(_squash, 0.0, delta * 6.0)
	# Stretch a little while rising or dropping fast.
	var stretch := 0.0 if on_floor else clampf(absf(velocity.y) / MAX_FALL, 0.0, 1.0) * 0.08
	var sx := 1.0 + 0.18 * _squash - stretch
	var sy := 1.0 - 0.18 * _squash + stretch
	sprite.scale = Vector2(sx, sy)
	if _flash > 0.0:
		_flash -= delta
		sprite.visible = int(_flash * 16.0) % 2 == 0
	else:
		sprite.visible = true
	queue_redraw()


## A soft shadow on the ground under the feet, shrinking with height.
func _update_shadow(on_floor: bool) -> void:
	if on_floor:
		_shadow_on = true
		_shadow_y = 0.0
		return
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 80), 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	_shadow_on = not hit.is_empty()
	if _shadow_on:
		_shadow_y = hit.position.y - global_position.y


func _draw() -> void:
	# The staff crystal's light: a soft pulsing cyan halo that also lights the ground underfoot.
	if sprite.visible:
		var g := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 400.0)
		var tip := sprite.position + Vector2(STAFF_TIP.x * facing, STAFF_TIP.y)
		for i in 3:
			var rad := 9 - i * 3
			for dy in range(-rad, rad + 1):
				var half := int(sqrt(float(rad * rad - dy * dy)))
				draw_rect(Rect2(round(tip.x) - half, round(tip.y) + dy, half * 2 + 1, 1), Color(Color("38bdf8"), 0.035 + 0.02 * g))
		# The crystal's light trails behind it through a jump.
		for i in range(1, _trail.size()):
			var q := to_local(_trail[i])
			var ta := 0.35 * (1.0 - float(i) / _trail.size())
			draw_rect(Rect2(q.round() - Vector2(1, 1), Vector2(3, 3)), Color(Color("38bdf8"), ta))
			draw_rect(Rect2(q.round(), Vector2(1, 1)), Color(Color("e0f6ff"), ta))
		if _beam > 0.0:
			_draw_beam(tip)
		if _shadow_on and _shadow_y < 40.0:
			var lw := 22.0
			draw_rect(Rect2(-lw * 0.5 + facing * 4.0, round(_shadow_y) - 1, lw, 1), Color(Color("38bdf8"), 0.12 * (1.0 - _shadow_y / 40.0)))
	if not _shadow_on:
		return
	var k := 1.0 - clampf(_shadow_y / 80.0, 0.0, 0.8)
	var w := round(10.0 * k)
	var y := round(_shadow_y)
	draw_rect(Rect2(-w * 0.5, y - 1, w, 2), Color(Pal.INK, 0.45 * k))
	draw_rect(Rect2(-w * 0.5 + 2, y - 2, maxf(w - 4, 1.0), 1), Color(Pal.INK, 0.3 * k))


## Blink for a moment after being put back on the last island.
func flash() -> void:
	_flash = 0.9


## A little hop with arms up, for picking up the goal star.
func cheer() -> void:
	_squash = -1.0
	_cheer = 0.9


## Arms up for a moment while a spell goes off.
func cast() -> void:
	_cheer = maxf(_cheer, 0.45)


var _beam := 0.0
var _trail: Array = []  # recent world positions of the staff crystal while airborne


## Opening the terminal: the staff goes up and a rune beam shoots from the crystal to the scroll.
func beam() -> void:
	_beam = 0.75
	cast()


func stop() -> void:
	velocity = Vector2.ZERO


## A beam of light from the crystal down to where the terminal opens, with rune squares running
## along it, fading out.
func _draw_beam(tip: Vector2) -> void:
	var vr := get_viewport_rect().size
	var bottom := Layout.game_h(vr.y) if Layout.portrait else vr.y
	var screen := get_global_transform_with_canvas().origin
	var target := to_local(get_canvas_transform().affine_inverse() * Vector2(screen.x + facing * 30.0, bottom))
	var a := clampf(_beam / 0.3, 0.0, 1.0)
	var grow := clampf((0.75 - _beam) / 0.15, 0.0, 1.0)
	var end := tip.lerp(target, grow)
	var d := end - tip
	var n := int(d.length() / 2.0)
	for i in n:
		var p := tip + d * (float(i) / maxf(1.0, n))
		draw_rect(Rect2(p.round() - Vector2(1, 0), Vector2(3, 1)), Color(Color("38bdf8"), 0.25 * a))
		draw_rect(Rect2(p.round(), Vector2(1, 1)), Color(Color("e0f6ff"), 0.7 * a))
	for k in 4:
		var u := fposmod(Time.get_ticks_msec() / 350.0 + k * 0.25, 1.0) * grow
		var rp := tip + (target - tip) * u
		draw_rect(Rect2(rp.round() - Vector2(2, 2), Vector2(5, 5)), Color(Color("38bdf8"), 0.5 * a))
		draw_rect(Rect2(rp.round() - Vector2(1, 1), Vector2(3, 3)), Color(Color("0e3a52"), a))
		draw_rect(Rect2(rp.round(), Vector2(1, 1)), Color(Color("e0f6ff"), a))
	# A flare on the crystal.
	draw_rect(Rect2(tip.round() - Vector2(4, 0), Vector2(9, 1)), Color(Color("e0f6ff"), 0.6 * a))
	draw_rect(Rect2(tip.round() - Vector2(0, 4), Vector2(1, 9)), Color(Color("e0f6ff"), 0.6 * a))


## Where the staff's crystal sits relative to the feet, facing right.
const STAFF_TIP := Vector2(6, -17)


func _draw_cloak() -> void:
	# The Pocket hero has the cape in the sprite itself.
	return
	if not sprite.visible:
		return
	var back := -float(facing)
	var speed := clampf(absf(velocity.x) / 90.0, 0.0, 1.0)
	var lift := clampf(-velocity.y / 200.0, -1.0, 1.0)
	var flap := sin(_wave) * (1.0 + speed)
	var shoulder := Vector2(back * 2.0, -11.0)
	var tail := shoulder + Vector2(back * (3.0 + speed * 5.0), 8.0 - speed * 3.0 + lift * 2.0 + flap)
	var mid := shoulder + Vector2(back * (2.0 + speed * 3.0), 4.0 + flap * 0.5)
	var c := Color("5a2a4a")
	var pts := PackedVector2Array([shoulder + Vector2(-back * 1.0, 0), mid + Vector2(back, 0), tail, tail + Vector2(-back * 3.0, 1.0), shoulder + Vector2(-back * 1.0, 8.0)])
	_cloak.draw_primitive(PackedVector2Array([pts[0], pts[1], pts[4]]), PackedColorArray([c, c, c]), PackedVector2Array())
	_cloak.draw_primitive(PackedVector2Array([pts[1], pts[2], pts[3], pts[4]]), PackedColorArray([c, c.darkened(0.25), c.darkened(0.25), c]), PackedVector2Array())
	_cloak.draw_line(tail, tail + Vector2(-back * 3.0, 1.0), Pal.GOLD, 1.0)


func _draw_staff() -> void:
	# ...and the staff too.
	return
	if not sprite.visible or (_idle_t > 4.0 and _cheer <= 0.0):
		return
	var f := float(facing)
	var x := f * 6.0
	var bob := round(sin(_wave * 0.5) * 0.5)
	var top := Vector2(x, -17 + bob)
	_staff.draw_rect(Rect2(x - 0.5, top.y + 2, 1, 15), Pal.INK)
	_staff.draw_rect(Rect2(x - 0.5 + f * 0.0, top.y + 3, 1, 13), Pal.WOOD)
	var g := 0.5 + 0.5 * sin(_wave * 0.8)
	_staff.draw_circle(top + Vector2(0, 1), 3.5, Color(crystal, 0.18 + 0.12 * g))
	_staff.draw_rect(Rect2(top + Vector2(-1.5, -0.5), Vector2(3, 3)), Pal.INK)
	_staff.draw_rect(Rect2(top + Vector2(-0.5, -0.5), Vector2(1, 3)), crystal)
	_staff.draw_rect(Rect2(top + Vector2(-1.5, 0.5), Vector2(3, 1)), crystal)
	_staff.draw_rect(Rect2(top + Vector2(-0.5, 0.5), Vector2(1, 1)), Color(Pal.WHITE, 0.6 + 0.4 * g))

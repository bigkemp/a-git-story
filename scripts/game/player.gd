class_name Player
extends CharacterBody2D

## The developer. Small, quick, a little floaty: coyote time, jump buffering, and a shorter hop
## when jump is let go early.

signal landed
signal jumped

const RUN_SPEED := 108.0
const ACCEL := 900.0
const FRICTION := 1100.0
const GRAVITY := 900.0
const FALL_GRAVITY := 1150.0
const JUMP_VELOCITY := -292.0
const MAX_FALL := 360.0
const COYOTE := 0.09
const BUFFER := 0.12

var controls_enabled := true
var facing := 1
var _coyote := 0.0
var _buffer := 0.0
var _anim_time := 0.0
var _blink := 0.0
var _was_on_floor := true
var _squash := 0.0
var _cheer := 0.0
var sprite: Sprite2D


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
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.offset = Vector2(-6, -15)
	sprite.texture = Sprites.hero("idle")
	add_child(sprite)


func _physics_process(delta: float) -> void:
	var dir := 0.0
	var jump_pressed := false
	var jump_held := false
	if controls_enabled:
		dir = Input.get_axis("move_left", "move_right")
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
		_buffer = 0.0
		_coyote = 0.0
		_squash = -1.0
		jumped.emit()
		Sfx.play("jump")

	if absf(dir) > 0.01:
		velocity.x = move_toward(velocity.x, dir * RUN_SPEED, ACCEL * delta)
		facing = 1 if dir > 0.0 else -1
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

	move_and_slide()

	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		_squash = 1.0
		landed.emit()
		Sfx.play("land")
	_was_on_floor = on_floor
	_animate(delta, on_floor)


func _animate(delta: float, on_floor: bool) -> void:
	_anim_time += delta
	_blink -= delta
	if _blink < -3.0:
		_blink = 0.12
	var pose := "idle"
	if not on_floor:
		pose = "jump"
	elif absf(velocity.x) > 10.0:
		pose = "run_a" if int(_anim_time * 10.0) % 2 == 0 else "run_b"
	if _cheer > 0.0:
		_cheer -= delta
		pose = "jump"
		sprite.position.y = -round(absf(sin((0.9 - _cheer) * 7.0)) * 6.0)
	else:
		sprite.position.y = 0.0
	sprite.texture = Sprites.hero(pose, _blink > 0.0)
	sprite.flip_h = facing < 0
	sprite.offset.x = -6
	_squash = move_toward(_squash, 0.0, delta * 6.0)
	var sx := 1.0 + 0.15 * _squash
	var sy := 1.0 - 0.15 * _squash
	sprite.scale = Vector2(sx, sy)


## A little hop with arms up, for picking up the goal star.
func cheer() -> void:
	_squash = -1.0
	_cheer = 0.9


func stop() -> void:
	velocity = Vector2.ZERO

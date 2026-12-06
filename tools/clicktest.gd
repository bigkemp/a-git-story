extends Node
var main: Node
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()
func _click(p: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = p
		e.global_position = p
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame
func _tap(p: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.pressed = pressed
		e.position = p
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame
func _run() -> void:
	main.start_level(1)
	await get_tree().create_timer(1.0).timeout
	var level: Level = main._screen
	level.terminal.open()
	await get_tree().create_timer(0.8).timeout
	var r: Rect2 = level.terminal._close_rect
	if "--pause" in OS.get_cmdline_user_args():
		r = level.hud.pause_rect
	print("close rect ", r, " vp ", get_viewport().get_visible_rect(), " win ", DisplayServer.window_get_size())
	# Convert canvas to window coords
	var xf := get_viewport().get_final_transform()
	var p := xf * r.get_center()
	print("click at window ", p)
	if "--tap" in OS.get_cmdline_user_args():
		await _tap(p)
	else:
		await _click(p)
	print("open after click: ", level.terminal.is_open, " paused: ", get_tree().paused, " pause layer: ", level._pause_layer != null)
	if level._pause_layer:
		await get_tree().create_timer(0.3).timeout
		var menu: Control = level._pause_layer.get_child(0)
		var b: Control = menu.get_child(0)
		var bp := xf * b.get_global_rect().get_center()
		if "--tap" in OS.get_cmdline_user_args():
			await _tap(bp)
		else:
			await _click(bp)
		print("after resume tap paused: ", get_tree().paused)
	get_tree().quit()

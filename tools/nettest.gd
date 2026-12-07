extends Node

## Two-instance check of the party code over LAN: --nettest=host or --nettest=join.
## Each starts chapter 1, walks right, and after a few seconds prints what it sees of the other.

var main: Node
var role := ""
var _t := 0.0
var _heard := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nettest="):
			role = a.split("=")[1]
	Net.said.connect(func(t): _heard = t)
	if role == "host":
		print("NETTEST host ok=", Net.host_lan())
		if "--coop" in OS.get_cmdline_user_args():
			Net.set_party_mode("coop")
	else:
		await get_tree().create_timer(1.0).timeout
		print("NETTEST join ok=", Net.join_lan("127.0.0.1"))
		return
	# The host starts a chapter once the friend is in; the friend should be summoned along.
	await get_tree().create_timer(2.0).timeout
	main.start_level(1)


func _process(delta: float) -> void:
	_t += delta
	var lv = main._screen
	if lv is Level and is_instance_valid(lv.player) and _t > 2.0 and _t < 4.0:
		Input.action_press("move_right")
	elif _t >= 4.0:
		Input.action_release("move_right")
	if _t > 4.5 and _t - delta <= 4.5 and role == "host" and lv is Level:
		lv._on_command("git init")
	if _t > 5.0 and _t - delta <= 5.0 and role == "host":
		Net.shout("finished THE TEST")
		Net.finish(1)
	if _t > 6.0 and _t - delta <= 6.0 and role == "join":
		Net.finish(1)
	if _t > 7.0:
		print("NETTEST ", role, " online=", Net.online(), " count=", Net.count(), " players=", Net.players, " heard=", _heard)
		var g = null
		for c in main._screen.get_children():
			if c is Ghosts:
				g = c
		print("NETTEST ", role, " script=", main._screen.get_script().resource_path, " mode=", Net.party_mode, " init built=", main._screen.pieces["init"].built if main._screen is Level else "?")
		print("NETTEST ", role, " ghosts shown=", g._shown if g else "none", " screen=", main._screen.get_class(), " level=", main.current_level, " place=", Net.place(1), " finishers=", Net.finishers)
		get_tree().quit()

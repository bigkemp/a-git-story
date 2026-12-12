extends Node

## Play together: up to 10 wizards, peer to peer, each solving their own journal but seeing each
## other in the same chapter, with a shout when someone reaches the goal.
##
## In the browser the link is WebRTC with no server: the host makes an invite code per friend,
## the friend pastes it and sends back an answer code, the host pastes that. On desktop builds the
## host can also open a LAN game (ENet) that others join by IP address.

signal changed
signal said(text: String)
## The host started a chapter: everyone in the party goes there too (a race).
signal summoned(level: int)
## The host closed the door and went to the map: friends now follow the host's menu.
signal party_started
## The host's menu changed (screen, map page, highlighted chapter).
signal host_ui_changed
## Co-op: a friend's spell worked in their world, so it is cast in everyone's.
signal coop_cast(level: int, who: String, line: String)
## Co-op: which try of the chapter the party is on; a party death moves everyone to the next.
var coop_epoch := 0

const MAX_PLAYERS := 10
const PORT := 24565
const STUN := {"iceServers": [{"urls": ["stun:stun.l.google.com:19302"]}]}
const COLORS := ["", "MIRA", "SAM"]
## Each wizard's shadow colour, by seat. They differ in lightness too, and names go with them.
const SHADES := [Color("ff5d5d"), Color("ffa63d"), Color("ffe45c"), Color("7be05a"), Color("3fe0d0"),
	Color("5b9bff"), Color("b77bff"), Color("ff7ad9"), Color("d9b48a"), Color("c8f0ff")]

## The host picks: "race" (everyone in their own world, rivals as coloured shadows) or "coop"
## (one shared world: any wizard's spell builds for the whole party).
var party_mode := "race"
## Pretend rivals for testing the shadows without a real party (--party-sim=N).
var sim_count := 0
var _sim_level := -1

var mode := ""  # "", "host", "client"
## How the party is linked: "room" (short number code through the page host's room service),
## "rtc" (long invite and answer codes, direct link), or "lan" (desktop, by IP address).
var transport := ""
## The party's 5-digit code, when linked through a room.
var code := ""
## A plain sentence about what went wrong, for the wizard to show in red. Cleared on each try.
var error := ""
var my_name := ""
## peer id -> {name, level, pos, pose, facing, look}
var players := {}
var status := ""
## WebRTC invites waiting for an answer: peer id -> WebRTCPeerConnection
var _pending := {}
var _rtc: WebRTCMultiplayerPeer
var _next_id := 2
var _send_t := 0.0
var _ice: Array = []
var _sdp := {}
var _code_cb: Callable
## level -> names in the order they reached the goal, for the party race.
var finishers := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var names := ["Ember", "Rowan", "Quill", "Sage", "Wren", "Thorn", "Lark", "Ash", "Fable", "Rune"]
	my_name = "%s%d" % [names[randi() % names.size()], randi() % 90 + 10]
	multiplayer.peer_connected.connect(func(id):
		status = "a wizard joined (%d here)" % (players.size() + 2)
		if mode == "host" and locked:
			# The party already started: the door is closed.
			if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
				(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id)
			return
		if mode == "host":
			_set_mode.rpc_id(id, party_mode)
		Sfx.play("door")
		changed.emit())
	multiplayer.peer_disconnected.connect(func(id):
		players.erase(id)
		status = "a wizard left"
		changed.emit())
	multiplayer.connected_to_server.connect(func():
		status = "connected!"
		Sfx.play("ok")
		changed.emit())
	multiplayer.connection_failed.connect(func():
		status = "could not connect"
		leave())


func online() -> bool:
	if transport == "room":
		return mode != "" and _room_in
	var p := multiplayer.multiplayer_peer
	return mode != "" and p != null and not (p is OfflineMultiplayerPeer) and p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func count() -> int:
	return players.size() + 1 if party_on() else 1


## Online, or showing pretend rivals.
func party_on() -> bool:
	return online() or sim_count > 0


func color_of(id: int) -> Color:
	return SHADES[posmod(id - 1, SHADES.size())]


func coop() -> bool:
	return party_mode == "coop" and party_on()


## Host: choose race or co-op for the whole party.
func set_party_mode(m: String) -> void:
	party_mode = m
	if transport == "room":
		_pres.m = m
	elif online() and mode == "host":
		_set_mode.rpc(m)
	changed.emit()


@rpc("authority", "reliable")
func _set_mode(m: String) -> void:
	party_mode = m if m in ["race", "coop"] else "race"
	changed.emit()


## Co-op: tell everyone a spell worked here, so it is cast in their worlds too.
func cast(level: int, line: String) -> void:
	if not (online() and party_mode == "coop"):
		return
	if transport == "room":
		_seq += 1
		var log: Array = _pres.get("c", [])
		log.append([_seq, level, line.substr(0, 120)])
		_pres.c = log.slice(maxi(0, log.size() - 6))
		return
	_cast.rpc(level, my_name, line)


@rpc("any_peer", "reliable")
func _cast(level: int, who: String, line: String) -> void:
	coop_cast.emit(level, who, line)


func webrtc_ok() -> bool:
	return ClassDB.class_exists("WebRTCPeerConnection") and (OS.has_feature("web") or WebRTCPeerConnection.new().initialize(STUN) == OK)


# --- LAN (desktop) -----------------------------------------------------------------------------

func host_lan() -> bool:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_PLAYERS - 1) != OK:
		status = "could not open port %d" % PORT
		return false
	multiplayer.multiplayer_peer = peer
	mode = "host"
	transport = "lan"
	var ips: Array = []
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."):
			ips.append(a)
	status = "hosting on your network. Others join with %s" % (" or ".join(ips) if not ips.is_empty() else "your IP address")
	changed.emit()
	return true


func join_lan(ip: String) -> bool:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip.strip_edges(), PORT) != OK:
		status = "could not reach %s" % ip
		return false
	multiplayer.multiplayer_peer = peer
	mode = "client"
	transport = "lan"
	status = "connecting to %s..." % ip
	changed.emit()
	return true


# --- WebRTC with invite codes ------------------------------------------------------------------

func host_rtc() -> void:
	_rtc = WebRTCMultiplayerPeer.new()
	_rtc.create_server()
	multiplayer.multiplayer_peer = _rtc
	mode = "host"
	transport = "rtc"
	status = "hosting. Make an invite for each friend (up to %d)." % (MAX_PLAYERS - 1)
	changed.emit()


## Host: a new invite code for the next friend. cb receives the code once it's ready.
func make_invite(cb: Callable) -> void:
	if mode != "host" or _rtc == null:
		host_rtc()
	if _next_id > MAX_PLAYERS:
		status = "the party is full (%d wizards)" % MAX_PLAYERS
		return
	var id := _next_id
	_next_id += 1
	var conn := _new_conn(func(code): cb.call(_pack({"id": id, "sdp": code.sdp, "ice": code.ice})))
	_pending[id] = conn
	_rtc.add_peer(conn, id)
	conn.create_offer()


## Friend: paste the host's invite; cb receives the answer code to send back.
func accept_invite(text: String, cb: Callable) -> bool:
	var d := _unpack(text)
	if d.is_empty() or not d.has("id"):
		status = "that invite code doesn't look right"
		return false
	_rtc = WebRTCMultiplayerPeer.new()
	_rtc.create_client(int(d.id))
	multiplayer.multiplayer_peer = _rtc
	mode = "client"
	transport = "rtc"
	var conn := _new_conn(func(code): cb.call(_pack({"id": d.id, "sdp": code.sdp, "ice": code.ice})))
	_rtc.add_peer(conn, 1)
	conn.set_remote_description("offer", d.sdp)
	for c in d.ice:
		conn.add_ice_candidate(c[0], int(c[1]), c[2])
	status = "answer code ready: send it back to the host"
	changed.emit()
	return true


## Host: paste a friend's answer to finish connecting them.
func accept_answer(text: String) -> bool:
	var d := _unpack(text)
	if d.is_empty() or not _pending.has(int(d.get("id", 0))):
		status = "that answer code doesn't match an invite"
		return false
	var conn: WebRTCPeerConnection = _pending[int(d.id)]
	conn.set_remote_description("answer", d.sdp)
	for c in d.ice:
		conn.add_ice_candidate(c[0], int(c[1]), c[2])
	_pending.erase(int(d.id))
	status = "connecting a friend..."
	changed.emit()
	return true


func _new_conn(done: Callable) -> WebRTCPeerConnection:
	var conn := WebRTCPeerConnection.new()
	conn.initialize(STUN)
	var info := {"sdp": "", "ice": []}
	conn.session_description_created.connect(func(type, sdp):
		conn.set_local_description(type, sdp)
		info.sdp = sdp)
	conn.ice_candidate_created.connect(func(media, index, name):
		info.ice.append([media, index, name]))
	# Wait for the network addresses to be gathered, then hand out one code with everything.
	get_tree().create_timer(2.5).timeout.connect(func(): done.call(info))
	return conn


func _pack(d: Dictionary) -> String:
	var raw := JSON.stringify(d).to_utf8_buffer()
	return "GIT:" + Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE)) + ":%d" % raw.size()


## A party code as people send it: maybe wrapped in a message or a link, broken across lines,
## with spaces, or URL-encoded. Returns just "GIT:<base64>:<size>", or the text as it was.
static func clean_code(text: String) -> String:
	var t := text.strip_edges()
	if t.contains("%3A") or t.contains("%2B") or t.contains("%2F"):
		t = t.uri_decode()
	var at := t.find("GIT:")
	if at < 0:
		return t
	t = t.substr(at)
	var out := ""
	var colons := 0
	for ch in t:
		if ch in [" ", "\n", "\r", "\t", "-"]:
			continue
		if ch == ":":
			colons += 1
			out += ch
			continue
		var ok := (ch >= "A" and ch <= "Z") or (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch in ["+", "/", "="]
		if not ok:
			if colons >= 2:
				break
			continue
		out += ch
	return out


func _unpack(text: String) -> Dictionary:
	var t := clean_code(text)
	if not t.begins_with("GIT:"):
		return {}
	var parts := t.split(":")
	if parts.size() < 3:
		return {}
	var raw := Marshalls.base64_to_raw(parts[1]).decompress(int(parts[2]), FileAccess.COMPRESSION_DEFLATE)
	var d = JSON.parse_string(raw.get_string_from_utf8())
	return d if d is Dictionary else {}


func leave() -> void:
	if transport == "room":
		_js("window.gitStoryRoom && window.gitStoryRoom.leave()")
	transport = ""
	code = ""
	_room_in = false
	_pres = {}
	_sent_pres = ""
	_seen = {}
	_label_seat = {}
	_room_t = 0.0
	_host_seen_t = 0.0
	_last_go = -1
	locked = false
	host_ui = {}
	_started_seen = false
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = ""
	players.clear()
	_pending.clear()
	_next_id = 2
	changed.emit()


# --- Sharing where everyone is -----------------------------------------------------------------

func _process(delta: float) -> void:
	if _rtc:
		_rtc.poll()
	if sim_count > 0:
		_sim(delta)
	if transport == "room":
		_room_tick(delta)
		return
	if not online():
		return
	_send_t -= delta
	if _send_t > 0.0:
		return
	_send_t = 0.1
	var st := _my_state()
	_state.rpc(my_name, st.level, st.pos, st.pose, st.facing, st.built, st.done, st.typing, st.strikes)


func _my_state() -> Dictionary:
	var level := -1
	var pos := Vector2.ZERO
	var pose := "idle"
	var facing := 1
	var built: Array = []
	var done := false
	var typing := false
	var strikes: Array = []
	var scr = get_tree().current_scene.get("_screen") if get_tree().current_scene else null
	if scr is Level and is_instance_valid(scr.player):
		level = scr.def.id
		pos = scr.player.position
		pose = scr.player.pose_name
		facing = scr.player.facing
		built = scr.built_ids()
		done = scr._done
		typing = scr.terminal.is_open
		strikes = scr.strike_state()
		if scr._dead:
			pose = "dead"
	return {"level": level, "pos": pos, "pose": pose, "facing": facing, "built": built, "done": done, "typing": typing, "strikes": strikes}


@rpc("any_peer", "unreliable")
func _state(name: String, level: int, pos: Vector2, pose: String, facing: int, built: Array = [], done: bool = false, typing: bool = false, strikes: Array = []) -> void:
	var id := multiplayer.get_remote_sender_id()
	var p: Dictionary = players.get(id, {"look": ["MIRA", "SAM"][id % 2]})
	p.name = name.substr(0, 12)
	p.level = level
	p.pos = pos
	p.pose = pose
	p.facing = facing
	p.built = built
	p.done = done
	p.typing = typing
	p.strikes = strikes
	if not players.has(id):
		players[id] = p
		changed.emit()
	players[id] = p


## Tell everyone something happened (reaching the goal).
func shout(text: String) -> void:
	if transport == "room" and online():
		_seq += 1
		_pres.sh = [_seq, (my_name + " " + text).substr(0, 120)]
	elif online():
		_shout.rpc(my_name + " " + text)


@rpc("any_peer", "reliable")
func _shout(text: String) -> void:
	said.emit(text)


## Host: bring the whole party into a chapter, starting the race fresh.
func summon(level: int) -> void:
	finishers.erase(level)
	if transport == "room" and mode == "host":
		_go_n += 1
		_pres.go = [level, _go_n]
	elif online() and mode == "host":
		_summon.rpc(level, party_mode)


@rpc("authority", "reliable")
func _summon(level: int, m: String = "") -> void:
	if m != "":
		party_mode = m
	finishers.erase(level)
	summoned.emit(level)


## Everyone: I reached the goal. Returns nothing; read place() afterwards.
func finish(level: int) -> void:
	if transport == "room" and online():
		_pres.fin = [level, _go_n if mode == "host" else _last_go]
	elif online():
		_finish.rpc(level, my_name)
	_finish(level, my_name)


@rpc("any_peer", "reliable")
func _finish(level: int, name: String) -> void:
	var list: Array = finishers.get(level, [])
	if not name in list:
		list.append(name)
	finishers[level] = list


## 1-based place in this chapter's race, or 0 if not online.
func place(level: int) -> int:
	if not online():
		return 0
	return (finishers.get(level, []) as Array).find(my_name) + 1


# --- Pretend rivals, for testing how a full party reads --------------------------------------

const SIM_NAMES := ["Ada", "Linus", "Grace", "Rowan", "Wren", "Kai", "Noor", "Theo", "Yuki"]


func start_sim(n: int) -> void:
	sim_count = clampi(n, 0, MAX_PLAYERS - 1)
	players.clear()
	_sim_level = -1
	# Seated at the title's campfire until a chapter starts.
	for i in sim_count:
		players[i + 2] = {"name": SIM_NAMES[i % SIM_NAMES.size()], "level": -1, "pos": Vector2.ZERO, "pose": "idle", "facing": 1, "built": [], "done": false}
	changed.emit()


## Each pretend wizard walks the level's ground, stops at the edge of every gap to "type" for a
## while, builds the piece there in their own world, and walks on. Some start ahead, a few
## together, so stacks, arrows and the race strip all show up.
func _sim(delta: float) -> void:
	var scr = get_tree().current_scene.get("_screen") if get_tree().current_scene else null
	if not (scr is Level) or not is_instance_valid(scr.player):
		return
	var lv: Level = scr
	if _sim_level != lv.def.id:
		_sim_level = lv.def.id
		players.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var span: float = lv.goal_point().x - lv.def.start.x
		for i in sim_count:
			var ahead := 0.0 if i < 3 else rng.randf_range(0.05, 0.75) * span
			players[i + 2] = {"name": SIM_NAMES[i % SIM_NAMES.size()], "level": lv.def.id, "pos": lv.def.start + Vector2(ahead, 0),
				"pose": "idle", "facing": 1, "built": [], "done": false, "look": "",
				"speed": rng.randf_range(34.0, 52.0), "wait": 0.0, "think": rng.randf_range(1.5, 4.0)}
	for id in players:
		var p: Dictionary = players[id]
		if p.done:
			continue
		var pos: Vector2 = p.pos
		if p.wait > 0.0:
			p.wait -= delta
			p.pose = "cheer" if p.wait < 0.4 else ("idle" if int(p.wait * 2.0) % 2 == 0 else "idle_b")
			continue
		# The next piece ahead that this wizard hasn't built.
		var nxt := ""
		var nx := INF
		for d in lv.def.pieces:
			if d.id in p.built or d.rects.is_empty():
				continue
			var r: Rect2 = d.rects[0]
			if r.position.x > pos.x - 4.0 and r.position.x < nx:
				nx = r.position.x
				nxt = d.id
		if nxt != "" and pos.x >= nx - 12.0:
			p.built.append(nxt)
			p.wait = p.think
			continue
		pos.x = minf(pos.x + p.speed * delta, nx - 12.0 if nxt != "" else lv.goal_point().x)
		pos.y = _sim_ground(lv, pos.x, p.built, pos.y)
		p.pose = "run%d" % (int(pos.x / 4.0) % 6)
		p.pos = pos
		if absf(pos.x - lv.goal_point().x) < 2.0:
			p.done = true
			p.pos = lv.goal_point() + Vector2(0, 12)
			p.pose = "cheer"


func _sim_ground(lv: Level, x: float, built: Array, y_was: float) -> float:
	var best := INF
	var tops: Array[Rect2] = []
	tops.append_array(lv.islands())
	for d in lv.def.pieces:
		if d.id in built:
			for r in d.rects:
				tops.append(r)
	for r in tops:
		if x >= r.position.x - 3.0 and x <= r.end.x + 3.0:
			# Prefer the surface nearest the one we were on (steps, bridges over ground).
			if absf(r.position.y - y_was) < absf(best - y_was):
				best = r.position.y
	return best if best < INF else y_was


# --- Rooms with a short number code (the page host's room service) ------------------------------
#
# Each wizard publishes one small state object ("presence") that everyone in the room sees: where
# they are, what they built, their spells and shouts (with sequence numbers, so each is used once).
# The host's object also carries the mode, the seat (colour) of each wizard and the chapter to go to.

var _room_in := false
## Host: the party has started, so no one new may join.
var locked := false
## Client: the host's menu as the host sees it: {"s": "title"|"map"|"level", "pg": page, "fc": level id}.
var host_ui := {}
var _ui_sent := {}
var _started_seen := false
var _room_t := 0.0
var _host_seen_t := 0.0
var _pres := {}
var _sent_pres := ""
var _me_label := ""
var _seq := 0
var _go_n := 0
var _last_go := -1
## label -> {"c": last spell seq used, "sh": last shout seq, "fin": last finish seen}
var _seen := {}
## label -> seat (1 is the host). The host decides; everyone else copies the host's list.
var _label_seat := {}


func _js(expr: String) -> Variant:
	if not OS.has_feature("web"):
		return null
	return JavaScriptBridge.eval(expr, true)


## Ask the page whether the room service is there. Call early; room_state() answers later.
func room_probe() -> void:
	_js("window.gitStoryRoom && window.gitStoryRoom.init()")


## Why the room service is or isn't there, in plain words, for the party screen.
func room_why() -> String:
	var v = _js("window.gitStoryRoom ? window.gitStoryRoom.why : 'no party bridge in this page'")
	return str(v) if v != null else "desktop build: no room service"


## "ready", "checking", "off" (no room service here: use the long codes), or "none".
func room_state() -> String:
	var v = _js("window.gitStoryRoom ? window.gitStoryRoom.state : 'off'")
	return str(v) if v != null else "off"


func host_room() -> void:
	leave()
	code = str(randi_range(10000, 99999))
	transport = "room"
	mode = "host"
	error = ""
	party_mode = party_mode if party_mode in ["race", "coop"] else "race"
	_pres = {"n": my_name, "h": 1, "m": party_mode, "seats": {}}
	_label_seat = {}
	_room_t = 0.0
	status = "opening your party..."
	_js("window.gitStoryRoom.join('%s', true)" % code)
	changed.emit()


func join_room(c: String) -> void:
	leave()
	code = c
	transport = "room"
	mode = "client"
	error = ""
	_pres = {"n": my_name}
	_room_t = 0.0
	_host_seen_t = 0.0
	status = "looking for party %s..." % c
	_js("window.gitStoryRoom.join('%s')" % c)
	changed.emit()


## Only digits, at most 5 of them, from whatever was typed or pasted.
static func clean_number(text: String) -> String:
	var out := ""
	for ch in text:
		if ch >= "0" and ch <= "9":
			out += ch
	return out.substr(0, 5)


func _fail(msg: String) -> void:
	leave()
	error = msg
	status = ""
	Sfx.play("error")
	changed.emit()


func _room_tick(delta: float) -> void:
	_room_t += delta
	var jerr := str(_js("window.gitStoryRoom.err") if OS.has_feature("web") else "")
	if jerr != "" and jerr != "<null>":
		match jerr:
			"code_taken":
				if mode == "host":
					# Someone else has that number: pick another.
					_js("window.gitStoryRoom.err = ''")
					host_room()
					return
			"no_party":
				_fail("No party with code %s. Check the numbers with your host, and that their party screen is still open." % code)
				return
			"service_down":
				_fail("Couldn't reach the party service. Check your connection and try again.")
				return
		match jerr:
			"not_granted", "not_permitted":
				_fail("The party relay turned you away (%s). Check your connection and open the game again." % jerr)
			"limit_reached":
				_fail("Too many parties are open right now. Try again in a minute.")
			_:
				_fail("Lost touch with the party service (%s). Check your connection and try again." % jerr)
		return
	var joined := bool(_js("window.gitStoryRoom.joined")) if OS.has_feature("web") else false
	if not joined:
		if _room_t > 12.0:
			_fail("Couldn't reach the party service. Check your connection and try again.")
		return
	_send_t -= delta
	if _send_t > 0.0:
		return
	_send_t = 0.1
	var info = JSON.parse_string(str(_js("window.gitStoryRoom.peers()")))
	if not (info is Dictionary):
		return
	_me_label = str(info.get("me", ""))
	var peers: Array = info.get("peers", [])
	var host_label := ""
	var host_p := {}
	for pr in peers:
		var pp = pr.get("s", {})
		if pp is Dictionary and int(pp.get("h", 0)) == 1 and mode == "client":
			host_label = str(pr.id)
			host_p = pp
	if mode == "host":
		_room_in = true
		# Seats in the order wizards arrive; the 11th and later get none (the party is full).
		var here := {}
		for pr in peers:
			here[str(pr.id)] = true
			if not _label_seat.has(str(pr.id)) and not locked:
				var used: Array = _label_seat.values()
				for seat in range(2, MAX_PLAYERS + 1):
					if not seat in used:
						_label_seat[str(pr.id)] = seat
						Sfx.play("door")
						status = "a wizard joined"
						break
		for l in _label_seat.keys():
			if not here.has(l):
				_label_seat.erase(l)
				status = "a wizard left"
		_pres.seats = _label_seat.duplicate()
		if status == "opening your party...":
			status = "party open"
	else:
		if host_label == "":
			_host_seen_t += 0.1
			if not _room_in and _host_seen_t > 8.0:
				_fail("No party with code %s. Check the numbers with your host, and that their party screen is still open." % code)
				return
			if _room_in and _host_seen_t > 3.0:
				status = "the host is away..."
			if _room_in and _host_seen_t > 30.0:
				_fail("The host left the party.")
				return
		else:
			_host_seen_t = 0.0
			if int(host_p.get("aw", 0)) == 1:
				status = "the host is away..."
			var seats = host_p.get("seats", {})
			_label_seat = seats if seats is Dictionary else {}
			_label_seat[host_label] = 1
			if not _label_seat.has(_me_label):
				if int(host_p.get("lk", 0)) == 1 and _room_t > 3.0:
					_fail("That party has already started. Ask the host to open a new one.")
					return
				if _room_t > 8.0:
					_fail("That party is full (%d wizards)." % MAX_PLAYERS)
					return
			elif not _room_in:
				_room_in = true
				status = "you're in %s's party" % str(host_p.get("n", "the host")).substr(0, 12)
				Sfx.play("ok")
			if _room_in and int(host_p.get("lk", 0)) == 1 and not _started_seen:
				_started_seen = true
				party_started.emit()
			if _room_in:
				_take_ui(host_p.get("ui", {}))
			var m := str(host_p.get("m", "race"))
			if m in ["race", "coop"] and m != party_mode:
				party_mode = m
			var go = host_p.get("go", null)
			if go is Array and go.size() == 2 and int(go[1]) != _last_go:
				var first := _last_go == -1
				_last_go = int(go[1])
				# Arriving while the host is mid-chapter: go there too. Otherwise only a new start.
				if not first or int(host_p.get("lv", -1)) == int(go[0]):
					finishers.erase(int(go[0]))
					summoned.emit(int(go[0]))
	# Everyone else's state.
	var before := players.size()
	var keep := {}
	for pr in peers:
		var label := str(pr.id)
		var pp = pr.get("s", {})
		if not (pp is Dictionary) or not _label_seat.has(label) or not pp.has("n"):
			continue
		var id := int(_label_seat[label])
		keep[id] = true
		var p: Dictionary = players.get(id, {"look": ""})
		p.name = str(pp.get("n", "?")).substr(0, 12)
		p.level = int(pp.get("lv", -1))
		p.pos = Vector2(float(pp.get("x", 0)), float(pp.get("y", 0)))
		p.pose = str(pp.get("p", "idle")).substr(0, 12)
		p.facing = -1 if int(pp.get("f", 1)) < 0 else 1
		var b = pp.get("b", [])
		p.built = b if b is Array else []
		p.done = bool(pp.get("d", false))
		p.typing = bool(pp.get("t", false))
		var k = pp.get("k", [])
		p.strikes = k if k is Array else []
		players[id] = p
		_hear(label, p.name, pp)
	for id in players.keys():
		if not keep.has(id):
			players.erase(id)
	if players.size() != before:
		changed.emit()
	# And ours.
	var st := _my_state()
	_pres.n = my_name
	_pres.lv = st.level
	_pres.x = int(st.pos.x)
	_pres.y = int(st.pos.y)
	_pres.p = st.pose
	_pres.f = st.facing
	_pres.b = st.built
	_pres.d = st.done
	_pres.t = st.typing
	_pres.k = st.strikes
	var js := JSON.stringify(_pres)
	if js != _sent_pres and js.length() < 3800:
		_sent_pres = js
		_js("window.gitStoryRoom.set(%s)" % JSON.stringify(js))


## Spells, shouts and finishes in a wizard's state, each used once (none from before we arrived).
func _hear(label: String, name: String, pp: Dictionary) -> void:
	var first := not _seen.has(label)
	var seen: Dictionary = _seen.get(label, {"c": -1, "sh": -1, "fin": ""})
	var log = pp.get("c", [])
	if log is Array:
		for e in log:
			if e is Array and e.size() == 3 and int(e[0]) > int(seen.c):
				seen.c = int(e[0])
				if not first and party_mode == "coop":
					coop_cast.emit(int(e[1]), name, str(e[2]))
	var sh = pp.get("sh", null)
	if sh is Array and sh.size() == 2 and int(sh[0]) > int(seen.sh):
		seen.sh = int(sh[0])
		if not first:
			said.emit(str(sh[1]))
	var fin = pp.get("fin", null)
	if fin is Array and fin.size() == 2 and str(fin) != str(seen.fin):
		seen.fin = str(fin)
		_finish(int(fin[0]), name)
	_seen[label] = seen


## A friend in someone else's party: they watch the host's menu and can only leave.
func follower() -> bool:
	return mode == "client" and online()


## Host: close the door and go to the chapter map together.
func start_party() -> void:
	locked = true
	if transport == "room":
		_pres.lk = 1
	elif online() and mode == "host":
		_start_rpc.rpc()
	party_started.emit()


@rpc("authority", "reliable")
func _start_rpc() -> void:
	_started_seen = true
	party_started.emit()


## Host: where the host is in the menus, so friends see the same.
func set_ui(screen: String, page: int = 0, focus: int = 0) -> void:
	if mode != "host":
		return
	var ui := {"s": screen, "pg": page, "fc": focus}
	if ui == _ui_sent:
		return
	_ui_sent = ui
	if transport == "room":
		_pres.ui = ui
	elif online():
		_ui_rpc.rpc(ui)


@rpc("authority", "reliable")
func _ui_rpc(ui: Dictionary) -> void:
	_take_ui(ui)


## The host pressed START (as host: we did).
func started() -> bool:
	return locked or _started_seen


func _take_ui(ui) -> void:
	if not (ui is Dictionary) or not ui.has("s"):
		return
	var clean := {"s": str(ui.get("s", "title")).substr(0, 8), "pg": int(ui.get("pg", 0)), "fc": int(ui.get("fc", 0))}
	if clean != host_ui:
		host_ui = clean
		host_ui_changed.emit()

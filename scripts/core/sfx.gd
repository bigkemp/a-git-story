extends Node

## Sound: effects and music composed by tools/make_audio.py (assets/audio/*.ogg), with small
## synthesised fallbacks; and the narrator's voice through the device's own text-to-speech.

const RATE := 22050
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var muted := false:
	set(v):
		muted = v
		_music.volume_db = -80.0 if v else MUSIC_DB
		if v:
			stop_voice()
var voice_on := true
## Little phone buzzes on landings, spells and fizzles (web: navigator.vibrate, Android/iOS where allowed).
var haptics := true
var _music: AudioStreamPlayer
var _music_name := ""
var _voice_id := ""
const MUSIC_DB := -14.0
## While the narrator speaks, music and effects step back so every word is clear.
const DUCK_MUSIC_DB := -12.0
const DUCK_SFX_DB := -7.0
const VOICE_DB := 4.0
var _music_bus := 0
var _sfx_bus := 0
var _duck := 0.0
var _voice_len := 0.0
const FILES := ["step", "jump", "land", "appear", "block", "key", "click", "ok", "error", "fall", "push", "win", "star", "page", "door", "hint", "thunder", "spell"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_bus = _make_bus("Music")
	_sfx_bus = _make_bus("Sfx")
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -10.0
		p.bus = "Sfx"
		add_child(p)
		_players.append(p)
	_streams["jump"] = _tone([[330, 0.03], [520, 0.05]], 0.5, "square")
	_streams["land"] = _tone([[110, 0.03]], 0.4, "noise")
	_streams["key"] = _tone([[1400, 0.012]], 0.18, "square")
	_streams["click"] = _tone([[880, 0.02], [1320, 0.03]], 0.35, "square")
	_streams["ok"] = _tone([[523, 0.06], [659, 0.06], [784, 0.10]], 0.45, "square")
	_streams["error"] = _tone([[196, 0.08], [147, 0.14]], 0.5, "saw")
	_streams["block"] = _tone([[660 , 0.025], [990, 0.02]], 0.3, "square")
	_streams["fall"] = _tone([[440, 0.06], [330, 0.06], [220, 0.06], [110, 0.12]], 0.4, "square")
	_streams["win"] = _tone([[523, 0.09], [659, 0.09], [784, 0.09], [1047, 0.25]], 0.5, "square")
	_streams["push"] = _tone([[262, 0.05], [392, 0.05], [523, 0.05], [784, 0.05], [1047, 0.12]], 0.45, "square")
	for f in FILES:
		var path := "res://assets/audio/sfx_%s.ogg" % f
		if ResourceLoader.exists(path):
			_streams[f] = load(path)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	_music.bus = "Music"
	add_child(_music)
	_pick_voice()


## Loops one of the music tracks: "title", "level" or "dungeon".
func music(name: String) -> void:
	if name == _music_name:
		return
	_music_name = name
	var path := "res://assets/audio/music_%s.ogg" % name
	if not ResourceLoader.exists(path):
		_music.stop()
		return
	var stream: AudioStreamOggVorbis = load(path)
	stream.loop = true
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -40.0, 0.4)
	tw.tween_callback(func():
		_music.stream = stream
		_music.play()
		_music.volume_db = -40.0)
	tw.tween_property(_music, "volume_db", -80.0 if muted else MUSIC_DB, 0.8)


var _voice_tries := 0
var _voice_next_ms := 0


func _pick_voice() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	# Browsers load their voices a moment after the page; ask again now and then, not every line.
	if _voice_tries >= 8 or Time.get_ticks_msec() < _voice_next_ms:
		return
	_voice_tries += 1
	_voice_next_ms = Time.get_ticks_msec() + 3000
	var voices := DisplayServer.tts_get_voices_for_language("en")
	# A deeper storyteller's voice if the device has one.
	for want in ["Daniel", "George", "Arthur", "Male", "UK", "GB"]:
		for v in DisplayServer.tts_get_voices():
			if str(v.get("name", "")).contains(want) and str(v.get("language", "")).begins_with("en"):
				_voice_id = v.id
				return
	if not voices.is_empty():
		_voice_id = voices[0]


## The narrator reads a line aloud (where the device can speak).
## Recorded narrator clips live in assets/voice/<key>.mp3, keyed by the line's text
## (tools/voice/lines.json lists them). Lines without a clip fall back to the device's voice.
static func voice_key(text: String) -> String:
	return text.md5_text().substr(0, 12)


var _narrator: AudioStreamPlayer


func say(text: String) -> void:
	if muted or not voice_on or text.is_empty():
		return
	var clip := "res://assets/voice/%s.mp3" % voice_key(text)
	if ResourceLoader.exists(clip):
		if _narrator == null:
			_narrator = AudioStreamPlayer.new()
			_narrator.volume_db = VOICE_DB
			add_child(_narrator)
		stop_voice()
		_narrator.stream = load(clip)
		_narrator.play()
		_voice_start = Time.get_ticks_usec()
		_voice_len = _narrator.stream.get_length()
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	if _voice_id == "":
		_pick_voice()
	if _voice_id == "":
		return
	DisplayServer.tts_speak(text, _voice_id, 70, 0.85, 0.95, 0, true)


## The recorded clip's length for this line, in seconds, or 0 when it won't be played from a clip.
func clip_length(text: String) -> float:
	if muted or not voice_on or text.is_empty():
		return 0.0
	var clip := "res://assets/voice/%s.mp3" % voice_key(text)
	if not ResourceLoader.exists(clip):
		return 0.0
	var s: AudioStream = load(clip)
	return s.get_length() if s else 0.0


## How many characters of this line have been spoken t seconds into its clip. Uses word timings
## from assets/voice/<key>.json when present ({"duration", "words": [{"text", "start", "end"}]}),
## otherwise paces evenly over the clip.
var _timing_cache := {}


func chars_at(text: String, t: float, clip_len: float) -> int:
	var key := voice_key(text)
	if not _timing_cache.has(key):
		_timing_cache[key] = _load_timings(text, key)
	var marks: Array = _timing_cache[key]
	if marks.is_empty():
		return int(clampf(t / maxf(clip_len, 0.1), 0.0, 1.0) * text.length())
	var shown := 0
	for m in marks:  # [char_start, char_end, start, end]
		if t >= float(m[3]):
			shown = int(m[1])
		elif t >= float(m[2]):
			var k := (t - float(m[2])) / maxf(float(m[3]) - float(m[2]), 0.01)
			shown = int(lerpf(float(m[0]), float(m[1]), k))
			break
		else:
			break
	return shown


func _load_timings(text: String, key: String) -> Array:
	var path := "res://assets/voice/%s.json" % key
	if not FileAccess.file_exists(path):
		return []
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or not data.has("words"):
		return []
	var out: Array = []
	var from := 0
	for w in data.words:
		var word := str(w.get("text", "")).strip_edges()
		if word == "":
			continue
		var at := text.find(word, from)
		if at < 0 or at - from > 40:
			continue
		out.append([at, at + word.length(), float(w.get("start", 0.0)), float(w.get("end", 0.0))])
		from = at + word.length()
	return out


## Where the playing clip is, in seconds, or -1 when no clip is playing.
var _voice_start := 0


func voice_pos() -> float:
	if _narrator == null or not _narrator.playing:
		return -1.0
	if OS.has_feature("web"):
		# Browsers play clips as Web Audio samples, where the player's own position isn't
		# reported (it stays near 0), so the words stalled. Count from when the clip started.
		return float(Time.get_ticks_usec() - _voice_start) / 1000000.0 - 0.05
	return _narrator.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()


func voice_seek(t: float) -> void:
	if _narrator and _narrator.playing:
		_narrator.seek(maxf(t, 0.0))
		_voice_start = Time.get_ticks_usec() - int(maxf(t, 0.0) * 1000000.0)


func _make_bus(name: String) -> int:
	var i := AudioServer.get_bus_index(name)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, name)
		AudioServer.set_bus_send(i, "Master")
	return i


## True while a line is being spoken, from a clip or the device's voice.
func speaking() -> bool:
	if _voice_len > 0.0 and float(Time.get_ticks_usec() - _voice_start) / 1000000.0 < _voice_len:
		return true
	return _tts_on


var _tts_on := false
var _tts_check := 0.0


func _process(delta: float) -> void:
	_tts_check -= delta
	if _tts_check <= 0.0:
		_tts_check = 0.25
		_tts_on = DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH) and DisplayServer.tts_is_speaking()
	var talking := (_voice_len > 0.0 and float(Time.get_ticks_usec() - _voice_start) / 1000000.0 < _voice_len) or _tts_on
	# Duck quickly when the narrator starts, come back up gently after.
	_duck = move_toward(_duck, 1.0 if talking else 0.0, delta * (6.0 if talking else 1.2))
	AudioServer.set_bus_volume_db(_music_bus, DUCK_MUSIC_DB * _duck)
	AudioServer.set_bus_volume_db(_sfx_bus, DUCK_SFX_DB * _duck)


func stop_voice() -> void:
	_voice_len = 0.0
	if _narrator:
		_narrator.stop()
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()


func play(name: String, pitch: float = 1.0) -> void:
	if muted or not _streams.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.pitch_scale = pitch
	p.volume_db = -9.0 if name in ["step", "key"] else (-12.0 if name == "thunder" else -5.0)
	p.play()


func _tone(notes: Array, volume: float, wave: String) -> AudioStreamWAV:
	var data := PackedByteArray()
	var phase := 0.0
	var seed_ := 12345
	for note in notes:
		var freq: float = note[0]
		var length: float = note[1]
		var count := int(length * RATE)
		for i in count:
			phase = fmod(phase + freq / RATE, 1.0)
			var v := 0.0
			match wave:
				"square":
					v = 1.0 if phase < 0.5 else -1.0
				"saw":
					v = phase * 2.0 - 1.0
				"noise":
					seed_ = (seed_ * 1103515245 + 12345) & 0x7fffffff
					v = float(seed_ % 2000) / 1000.0 - 1.0
			var env := 1.0 - float(i) / count * 0.6
			var s := int(clampf(v * volume * env, -1.0, 1.0) * 32000.0)
			data.append(s & 0xff)
			data.append((s >> 8) & 0xff)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A short buzz on touch devices. Silent on desktops, or when haptics or sound are off.
func buzz(ms: int) -> void:
	if not haptics or muted or not DisplayServer.is_touchscreen_available():
		return
	Input.vibrate_handheld(ms)

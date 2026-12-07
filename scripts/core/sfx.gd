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
const MUSIC_DB := -9.0
const FILES := ["step", "jump", "land", "appear", "block", "key", "click", "ok", "error", "fall", "push", "win", "star", "page", "door", "hint", "thunder", "spell"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -10.0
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
			_narrator.volume_db = 0.0
			add_child(_narrator)
		stop_voice()
		_narrator.stream = load(clip)
		_narrator.play()
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	if _voice_id == "":
		_pick_voice()
	if _voice_id == "":
		return
	DisplayServer.tts_speak(text, _voice_id, 70, 0.85, 0.95, 0, true)


func stop_voice() -> void:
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
	p.volume_db = -6.0 if name in ["step", "key"] else (-9.0 if name == "thunder" else -2.0)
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

extends Node

## Tiny chiptune sound effects synthesised at start-up, so the game ships no audio files.

const RATE := 22050
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var muted := false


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


func play(name: String, pitch: float = 1.0) -> void:
	if muted or not _streams.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.pitch_scale = pitch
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

extends SceneTree
## Writes every line the narrator can speak to tools/voice/lines.json as [{key, text}].
## A clip for a line goes in assets/voice/<key>.mp3 (see Sfx.voice_key).
func _init():
	var seen := {}
	var out: Array = []
	var add := func(t: String):
		if t != "" and not seen.has(t):
			seen[t] = true
			out.append({"key": Sfx_key(t), "text": t})
	add.call("The narrator is with you.")
	for id in Story.LINES:
		var e: Dictionary = Story.LINES[id]
		# The opening is spoken line by line at the start of the level (the dungeon has no narrator).
		if e.has("steps"):
			for t in e.get("intro", []):
				add.call(str(t))
		for st in e.get("steps", {}):
			for i in 2:   # the third text is the clue: printed in the terminal, never spoken
				add.call(str(e.steps[st][i]))
		add.call(str(e.get("win", "")))
	add.call("Blame lands on line 1: you.")
	var f := FileAccess.open("res://tools/voice/lines.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  "))
	print("lines: ", out.size())
	quit()

static func Sfx_key(t: String) -> String:
	return t.md5_text().substr(0, 12)

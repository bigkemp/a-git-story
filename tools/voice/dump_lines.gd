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
		var intro: Array = e.get("intro", [])
		if not intro.is_empty() or e.has("chapter"):
			var title: String = Story.chapter(id).replace(" - ", ". ").capitalize()
			add.call(title + ". " + " ".join(intro))
		for st in e.get("steps", {}):
			for t in e.steps[st]:
				add.call(str(t))
		add.call(str(e.get("win", "")))
	# The epilogue line is appended by hand (cutscene.gd needs the autoloads to compile).
	var f := FileAccess.open("res://tools/voice/lines.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  "))
	print("lines: ", out.size())
	quit()

static func Sfx_key(t: String) -> String:
	return t.md5_text().substr(0, 12)

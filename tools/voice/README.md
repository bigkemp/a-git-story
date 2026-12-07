# Narrator voice clips

- `lines.json` lists every narrator line as `{key, text}` (regenerate with
  `godot --headless --path . -s tools/voice/dump_lines.gd`, then add the epilogue line).
- Put a clip for each line at `assets/voice/<key>.mp3`. `Sfx.say` plays the clip when it exists
  and falls back to the device's text-to-speech otherwise.
- Voice used: ElevenLabs voice 6sFKzaJr574YWVu4UuJF.
- Sync: text follows the clip. Optional word timings in `assets/voice/<key>.json`
  (`{"duration": s, "words": [{"text", "start", "end"}]}`, as ElevenLabs returns them) make it
  word-accurate; without one, the text is paced evenly over the clip. Lines stay up until the clip ends.

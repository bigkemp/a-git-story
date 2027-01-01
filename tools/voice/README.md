# Narrator voice clips

- `lines.json` lists every line the narrator speaks as `{key, text}` (regenerate with
  `godot --headless --path . -s tools/voice/dump_lines.gd`).
- Put a clip for each line at `assets/voice/<key>.mp3`. `Sfx.say` plays the clip when it exists
  and falls back to the device's text-to-speech otherwise.
- Voices used: ElevenLabs JoYo65swyP8hH6fVMeTO (Old Wizard; chapters 1-20, 49, openings of 33-41) and
  6sFKzaJr574YWVu4UuJF (Cornelius; steps of 33-44).
- Sync: text follows the clip. Optional word timings in `assets/voice/<key>.json`
  (`{"duration": s, "words": [{"text", "start", "end"}]}`, as ElevenLabs returns them) make it
  word-accurate; without one, the text is paced evenly over the clip. Lines stay up until the clip ends.

# A Git Story: notes for Claude

D&D-themed pixel puzzle platformer that teaches git (and gh, deploys, AI worktrees). Godot 4.7.2,
GL Compatibility, 480x272 base viewport. The owner plays mostly the **web build on a phone in
portrait**, so check every UI change in both desktop and portrait.

## Where it runs

- Live site (the real one): https://bigkemp.github.io/a-git-story/ served from the `gh-pages`
  branch (built files only, plus `.nojekyll`). Pages redeploys about a minute after a push.
- `main` holds the source. There is also an older claude.ai artifact copy; multiplayer can't work
  there (artifact frames block WebRTC and outside WebSockets), so treat GitHub Pages as primary.

## Build, test, publish

    G=/path/to/Godot_v4.7.2-stable_linux.x86_64
    $G --headless --path . --import                     # after adding assets (may segfault at exit; re-run, delete .godot/imported/*-XXXXXX temp files)
    $G --headless -s tests/test_git_repo.gd              # unit checks for the fake git/gh engine
    bash tools/build_web.sh $G <out dir>                 # web export: index.wasm.gz + index.pck.gz + voice/*.mp3 (PACK=txt for the old base64 artifact form)
    bash tools/deploy_pages.sh $G                        # build + push to gh-pages

- `tools/web_shell.html` is the custom HTML shell: pixel loading screen (monotonic progress bar),
  boot error box, DOM paste/code boxes (`window.gitStory`), and the party transport
  (`window.gitStoryRoom`). Edit it, not the generated index.html.
- Screenshots: `xvfb-run -a $G --path . --resolution 412x892 -- --capture --only=N --touch --portrait`
  (or `960x544 ... --desktop`). `--resolution` must come before `--`. See `tools/capture.gd` for N:
  1..48 play a level with the bot, -3 party wizard, -8 spellbook, -14 title, -15 HUD + results screens.
  Shots land in `~/.local/share/godot/app_userdata/A Git Story/shots/`.
- Browser smoke tests: `tools/smoke/README.md`.
- Bump the version label in `scripts/ui/title_screen.gd` ("VERSION 0.xx - ...") with each release.

## Layout

- `scripts/main.gd`: screen flow (title, map, level, results, credits, party).
- `scripts/game/levels.gd`: all 49 levels. 1-20 story chapters (`STORY`), 21-32 dungeon trials
  (`TRIALS_FROM`, replays of 1-12 with par), 33-40 riddles (`RIDDLES_FROM`, spell budget,
  outcome steps), 41-44 deploy academy (`ACADEMY_FROM`), 45-48 GIT + AI (`GUILD_FROM`, `claude -w`,
  worktrees), 49 GitHub Actions (`ACTIONS_FROM`, workflows/runs/minutes). `_chain`, `_riddle`, `_academy` build the later ones.
- `scripts/game/story.gd`: every narrator line (chapter intros, per step [nudge, done, clue], win).
- `scripts/game/git_repo.gd`: the simulated git/gh/claude command engine.
- `scripts/game/level.gd`: gameplay, posts (>_), building bridges, narration triggers.
- `scripts/ui/`: hud (floating narrator text, no goal box/timer by request), terminal, title
  (campfire scene + block logo), spellbook (heavy tome), results (tome sized to content),
  party_screen (3-step wizard), touch_controls, pause_menu.
- `scripts/core/`: `net.gd` (party), `sfx.gd` (music/sfx/voice), `save.gd`.
- World art (backdrops, stone, turf, props) is painted by `tools/art/make_world.py` into `assets/world/`; signs, posts,
  houses and UI are drawn in code (`scripts/art/`, `decor.gd`), character sprites baked by `tools/chars/bake.js` into
  `assets/chars/` + `scripts/art/char_layout.gd`. Music/SFX rendered by `tools/make_audio.py`.

## Three strikes (v0.82)

- A wrong spell or a command the level refuses costs a heart (`level._strike`); `git status/log/help`,
  `hint`, `help`, `clear` are free (`_free_look`). 3 hearts top-left (`hud.set_lost`, `hud._heart`).
- Third miss: `BlameDeath` (`scripts/game/blame_death.gd`): dark sky, bolt, charred, ash; camera zooms in;
  HUD shows "BLAME: LINE 1 -> YOU" (`hud.blame`). Solo: chapter restarts (`request_restart`,
  `Level.rewound`). Co-op: shared party hearts summed from presence `strikes` [level, epoch, n, dead];
  `Net.coop_epoch` bumps on a rewind. Race: own hearts, 5 s "BACK IN n", back at the waystone; rivals
  show as an ash pile + X on their shadow and race strip.
- The capture bot sets `Level.strikes_off` (it makes deliberate mistakes) except `--only=-16`, which
  shoots the whole death sequence plus co-op and race cases.

## Remaster (v1.00)

- Scope: art, light, effects, audio and feel. Chapters, puzzles, narrator text and voice clips are untouched.
- `python3 tools/art/make_world.py [backdrops|island|slabs|lights|props]` (numpy + pillow) writes `assets/world/*.png`: value, then a
  short colour ramp, then 4x4 Bayer dither. Edit the script, not the PNGs; `--import` afterwards.
- Six biomes (dusk, aurora, storm, dawn, ember, dungeon), picked by `level._mood()`: each has its own
  parallax strips, stone atlas, props, ambient light, fog tint, weather and music track.
- `LightField` (`scripts/game/light_field.gd`): `lamp` (fixed), `hold(id, ...)` (moving, refresh each frame), `flash`. At most 14 lights
  reach `lit_stone.gdshader`, which lights the stone through the normal map (`stone_n`, blue channel = glow).
- `ivec2 & int` does not compile in Godot shaders (everything turns white): use `ivec2(mod(p, 4.0))`.
- Phones draw at the screen's own resolution (`CONTENT_SCALE_MODE_CANVAS_ITEMS` in `main.gd`). After 3 s under 40 fps the
  game drops to the old low-res mode for that session (`_slow`), or goes back to sharp if that didn't help (a capped 30 fps).
- Music: `tools/make_audio.py [music|sfx]`, 8 stereo tracks. Checked by numbers only (loop length, clashes, loudness).
- Friends no longer hang in mid-air when you jump and stand still (`decor._friend_in_air`).

## New story (v1.10)

- All narration of chapters 1-20 and 49, and the openings of 33-48, come from the rewrite P reviewed. Source with its history:
  project files `a-git-story/story/newscript.py`. Spine: you wake with no memory and two pages (README.md = who you are,
  map.md = the way home); the fog takes what isn't in the journal; the Library (GitHub) keeps a copy; Mira and Sam lost their memories
  too; the towns need your shield spell; at the end they walk you home.
- P's style: plain verbs (put/add), the line before a step says the command word in plain speech, the journal is a thing (it never
  knows or refuses), "Committed" not "Sealed", every action has a reason, win lines lead into the next chapter.
- `intro` = the opening, now spoken: `level._physics_process` puts it before the first clue (not after a rewind, not in the dungeon).
- Files are story pages: map.md, leap-spell.md, bridge.md, ladder.md, shield-spell.md, vault-key.txt, notes.md... no .js anywhere.
- Ch3 clones chapter 2's journal back (`setup.on_github` + `after_clone`), so only map.md is new. Ch4: Mira and Sam walk with you; Sam goes back
  and calls from the main road for the steps listed in the friend's 4th field. Ch7: left/right at the river. Ch10: canyon pages. Ch12: Mira is the one up the ladder.
- Steps and wins of 33-48 keep the old words ("seal", "ink") because only their openings were rewritten.
- Capture -24 `--ch=N` shoots a chapter's opening line by line. `--fast` with `--fixed-fps 60` skips drawing unsaved frames; -22/-23 take `--part=0..3`.

## Look notes (v0.83)

- Terminal = parchment scroll that unrolls between two wooden rods (`terminal._draw_parchment/_draw_rod`);
  output inks are dark (`KIND_COLORS`), words appear once it's fully open.
- >_ post = arched rune tombstone (`decor._tombstone`; P preferred it to the v0.83 lectern, still in `decor._lectern` unused); all signs share `decor._board_sign`
  (posts centred, or one near each end when wide). Cable pieces draw as rope bridges.
- `PixelFont` text cache rotates generations and redraws everything; dropping textures used to leave
  white boxes on buttons that hadn't redrawn (SHARE on results).
- Respawn point (`level._on_landed`) never moves to an island past the next >_ post
  (`_beyond_next_post`), so jumping ahead can't soft-lock you; a toast says the post is behind.
- Posts with 2-3 spells show a pip column right of the stone (`decor._step_pips`, `level.station_steps`).
  Capture -18 = ch4 skip-ahead + fall check.
- `player.wait_release`: after the terminal closes, held movement keys are ignored until let go.

## Playtest fixes (v0.87)

- Every step needs a >_ post: `level.station_of_step` falls back to the previous step's post (ch6's
  conflict steps had none, so there was no terminal at all). Capture -19 walks to the first post of
  ch6/8/12/18 and drops onto ch6's low bridge (`_over_file_bridge` pit check respawns you).
- Invisible walls at x=0 and x=world_w in every level.
- Ch4: the steps to jump.js are `"on": "commit"` pieces (level `_apply_build` builds pieces for
  commit/push too); `git add` alone only toasts STAGED.
- `GitRepo._merge_direction_hint`: merging from the wrong side ("git merge quest" while on quest,
  "git merge main" from a side branch) says which way merge goes.
- Ch5: friends listed as [name, x, branch] (`decor._companion`) wait faded with their branch name
  until it's merged into main, then join and follow your trail (`_trail`, spaced 4 px).

## Visual pass (v0.88)

- Chapter select = tavern quest board (`title_screen._draw_board/_draw_card`, `PixelButton.card`); locked = tied cord + padlock.
- Title: `BlockLogo` grain + gold rim, subtitle `_ribbon`, `campfire._draw_origin` (runestone sigil), `_draw_push` path
  stones lit by story progress, `_draw_clouds`; flat menu cursor is a HEAD node (`PixelButton._head`); CONTINUE's
  chapter name sits in a multi-line sub-card (`flat_sub` with `\n`, `flat_height`).
- HUD: 9x8 hearts with flash/shake, idle hint in a quest pill, keycap footer (`hud._draw_keys`), obsidian+copper
  `_panel`, status badges, branch tint off main (`_draw_branch_tint`). World: `decor._repo_chain` = one git graph
  panel (stacks in portrait), `_slate` panel, name tags clamped (`_clamp_to_view`), glowing floating file scrolls,
  brass label plaques + drawbridge chains on file bridges (`CodePiece._plaque/_draw_chains`, `chained`), cooler
  bevelled bricks and rippling banners (`terrain.gd`), staff crystal light (`player._draw`). Journal map on parchment.
- Capture -20 = title with a save at ch6 + the board.
- v0.89: opening the terminal raises the staff and shoots a rune beam to the scroll (`player.beam/_draw_beam`),
  the crystal leaves a light trail in jumps (`_trail`), blue haze between backdrop planes (`backdrop._haze`),
  title pines sway live (`campfire._draw_pines`) and mist drifts between ridges (`_draw_mist`). The hero sprite
  itself is still P's picked Pocket cast (26x32, 6-frame run, jump/land frames already existed).

## Multiplayer

- Up to 10 players, Race (everyone plays their own copy, rivals as coloured shadows) or Co-op
  (shared casts). Host picks only the mode; START locks the room; friends mirror the host's
  menu/map and can only LEAVE PARTY.
- Web transport: public MQTT-over-WebSocket brokers (hivemq, emqx, mosquitto), chosen by
  `code % 3`; tiny MQTT client in `tools/web_shell.html` (`_relayJoin`). Each player publishes a
  retained JSON state to `agitstory/v1/<5-digit code>/p/<id>` (empty last-will clears it),
  heartbeat 2 s, peers dropped after 9 s silence, auto-reconnect. The GDScript side (`net.gd`,
  transport "room") only sees `join/set/peers`. The backend is still named 'peer' in JS.
  Direct WebRTC/PeerJS was dropped: its free TURN relays are dead, so phones on different
  networks couldn't connect. Test locally with `?relay=ws%3A%2F%2F127.0.0.1%3A9001`.
- Desktop builds also have ENet LAN (port 24565) and the old long-code WebRTC path.

## Narrator voice

- Two voices since v1.10. Chapters 1-20, 49 and the openings of 33-41: ElevenLabs "Old Wizard" (JoYo65swyP8hH6fVMeTO), recorded
  2026-12-19, masters in project files `a-git-story/story/voice-oldwizard/`. Steps and wins of 33-44: still Cornelius. 53 lines
  (openings of 42-44, all of 45-48) have no clip and use the device voice.
- ElevenLabs voice 6sFKzaJr574YWVu4UuJF (Cornelius), model eleven_multilingual_v2.
  Clip for a line: `assets/voice/<md5(text)[:12]>.mp3` (64 kbps mono) + optional word timings
  `<key>.json` (estimate with `tools/voice/timing.py <mp3> "<text>" <key>`). No clip = device TTS.
- `tools/voice/lines.json` = all lines (regenerate: `$G --headless --path . -s tools/voice/dump_lines.gd`).
  `tools/voice/missing.json` = the 53 spoken lines with no clip yet. Clues are only printed, so they aren't listed. Changing any narrator text orphans its clip.
- `tools/voice/check_clips.py` transcribes every clip (pocketsphinx) to catch clips holding the
  wrong words. ASR is noisy on short lines; look for a neighbour line's words.
- Mix (`sfx.gd`): voice +4 dB, music -14 dB, sfx about -5 dB; music/sfx duck while the narrator
  talks. **Never create audio buses at runtime**: the web build goes silent (happened in v0.77).
- The narrator jumps to the newest line if the player outpaces it (`hud.narrate`).
- Web (v0.86): voice mp3s are NOT in the pck. build_web.sh writes `assets/voice/clips.txt` (keys with a clip)
  and copies the mp3s to `<out>/voice/`; `Sfx.prefetch` fetches a chapter's lines (`Story.spoken`) when it
  starts (main.start_level), hud holds a line up to 1.5 s for its clip. First load ~11.6 MB (was ~40 MB).
  Desktop builds still read `res://assets/voice/*.mp3` directly.

## Owner's preferences

- Theme D&D; the narrator's clue says the command word in plain speech, never the whole command (P, 2026-12-19; it used to only imply it).
- No prologue or long cutscenes (cutscenes off: `main.SHOW_CUTSCENES`); short blurbs on the map.
- No timer anywhere; no goal box; the GitHub URL only on the in-world sign.
- Wants things to just work on a real phone; don't ask many questions, ship and show screenshots.

## Open items

- Two real phones on different networks haven't been tested together on the MQTT relay yet.
- 53 narrator lines need clips (`tools/voice/missing.json`), and the steps of 33-44 are in the old voice.
- SHARE and haptics untested on a real phone.
- Dungeon trials still award 3 stars for beating a par time (owner said time doesn't matter; ask).
- v0.90 polish pass: file names, the hanging GitHub address sign and bridge plaques slide to stay on screen
  (`decor._doc_x` row packing on clamped x, `_url_sign` two lines in portrait, `CodePiece` label clamp in local
  coords, left-aligned when wider than the close-up), git panel kept under the narrator on phones, hall name boards
  grow to fit, `Levels.CHAIN_WINS` results titles for 13-20, "main" flag moved off the GitHub house,
  untaught commands (rebase/rm/mv/show) no longer promise "a later level".
- v0.91 new assets (P: "look at the house... scan and redesign"): goal house `decor._vault` = timber cottage (shingled
  roof, chimney smoke, lantern, windows lit + door open + chest lid up once saved, carved signboard on the ridge);
  GitHub = marble guild hall `decor._guild_hall`; flags = `_pennant` (rippling swallowtail), pushed commits =
  `_commit_stone`; friends stand beside the house (`level` friends x, left side when the island is short);
  tall pieces draw as iron portcullis gates (`CodePiece._is_gate/_draw_gate`); movers = log raft with a paper
  commit tag / iron lift deck on chains, brass label plaques (`mover.gd`); ENTER >_ prompt on a slate.
- v0.92: unbuilt/inactive pieces are spectral slabs (`CodePiece._spectral`, `Mover._spectral`: faint fill, rune
  corners, spark on top, motes); wall banners are heraldic (`terrain.PropLayer._banner`: rod + finials, gold trim,
  pointed tail + tassel, emblems tower/key/branch/star); >_ post = carved waystone (`decor._tombstone`: edge runes
  light in turn, sunken >_ panel, cairn). Check captures for "SCRIPT ERROR": a parse error in terrain.gd silently
  drops every island from the shots.
- v0.93 phone layout + staging (P: "very messy on mobile"; ch6+ order of things): in portrait the git panel is pinned
  to the screen top-left at 1x under the narrator/quest pill (`decor._repo_chain`, `_panel_top` from `hud._say_bottom`,
  branch list always joined), the GitHub sign dodges it (`_panel_screen`); toasts drop in low over the ground above the
  docked terminal (`hud.view_bottom`); file-bridge and conflict plaques hang under their deck and drop "(...)" when the
  view is too narrow (`CodePiece._fit_label`). Story chapters 6-20: Mira and Sam travel with you from the start
  (friends `[name, x, ""]`; `"@branch"` = waits there until you reach them) and say their `CHAT` lines in turn at the
  start and after ~9 s standing still (`decor._talker`). Later levels: friends stand left of the house (phone view).
  Ch12: Sam waits up his ladder; back:main and pop are cast at a new post on his ledge (before, switching back on the
  lower post removed the ladder and the house was unreachable). Ch8's "safe" wall moved left, clear of the friends.
- v0.94 phone declutter (P's ch7 phone shot: names on files, URL board over the scene, clipped sign): friend name
  tags sit on plates under their feet (`decor._name_plate`, own z layer `_plate_layer` above the terrain; Sam a row
  lower); file names take the lowest of 4 rows that misses the folder sign and the >_ waystone (`_label_blocks`);
  sign letters slide to the on-screen part of the board (`_board_sign`); on phones the GitHub board is a one-line
  `REPO` chip under the git panel, only until origin is set (`_url_chip`); git panel is always one compact row on
  phones; narrator on phones = solid slate + proportional letters (`PixelFont.width_p/draw_p`, `hud._wrap_px`);
  portrait camera holds the ground lower (`level._cam_lift` -36 with the terminal away). Capture -21 = chapter starts
  + walking to the ch7/ch2 posts.
- v0.95 audit fixes (P: "fix all" after the v0.93 audit): `git_repo` keeps `tracking` (origin/* as last fetched:
  behind/diverged status, real fetch), `deleted_tips`, `git rm --cached`, globs, real diff counts, `id_salt`. `level`:
  outcome checks at the goal (`_broken_outcome`: a cursed/old deploy etc. can't win), `_recovery_hint` for known
  traps, `_guard` stops deleting a branch with a pending merge, safety net opens any post once all steps are done,
  auto-hint at 2 and 5 errors, stars by hearts lost (time counts nowhere, trials too). Capture -22 replays 12 exploit
  scenarios ("exploits failing: 0"). Terminal chips: `terminal.solve_lines` (def.solution, not in riddles) give the
  next word first, `GIT_SUBS` + gh subcommands; output stays 1.5 s. Friends wait at a lift's foot
  (`level.riding_mover`), lift plaques hang under the deck, pennants flip at the view edge. `Levels.place_name`,
  `step_label`, 3 chain skylines (`shapes[id % 3]`), `TitleScreen.lock_text`, NEXT checks unlocks. Sfx keeps
  sound/voice/buzz in Save flags. Party: host away grace (web 'aw' flag, 30 s), no RESTART for co-op followers.
  Familiar = code-drawn owl (`decor._owl`), halls/vault/realm goals are stone with a turret, git panel extras row
  (tags, LIVE, STAGING, ROOMS). No narrator text changed (no new clips needed).
- v0.96 (P: "Remove the jump button, up already jumps"): touch controls have no right-half tap-to-jump zone any more.
  The floating stick starts under either thumb anywhere in the play area; slide up (`TouchControls.JUMP_UP`, 18 px)
  to jump, hold up for a higher jump. Hint ring bottom-left reads "< SLIDE >" with "^ UP: JUMP" above it.
  Keyboard (Space/Up/W/Z) and gamepad A still jump. Capture -11 now flicks the stick up.
- v0.98 (P: Actions-minutes email, 1,812 of 2,000 used; "teach me Actions"): chapter 49 "THE GOLEM FORGE", its own
  map page GITHUB ACTIONS (unlocks after ch12). Golems = workflows, orders scroll = `.github/workflows/*.yml`, coal =
  included minutes. Steps: add+commit ci.yml, push wakes run (`ran:ci`), `gh run list` (`runs_read`), `gh run view 9`
  shows a nightly macOS run counting x10 (`viewed:nightly`), `gh workflow disable nightly` (`wfoff:nightly`, an outcome).
  `GitRepo` tracks Actions only when setup has "minutes" (`actions_on`): `workflows`, `runs`, `minutes_used/cap`,
  `minute_cost` (macOS 10, Windows 2), `_actions_on_push`, `_run_cmd`, `_workflow_cmd`. Panel extras show MINUTES n/cap.
  Doc labels draw only the file name (`f.get_file()`); a page with fewer than 4 cards centres them on phones.
- v0.99 playtest fixes (P: "Play the game, fix bugs along the way"): ch49's posts for `gh run list/view` and
  `gh workflow disable` sat back on island 0 (stations had no `runs_read`/`viewed`/`wfoff`), so the next post was
  behind you on a real playthrough (the bot opens the terminal anywhere, so it never noticed). `GitRepo.phone_clean`
  (called by `terminal._on_submit`) turns phone-keyboard curly quotes, "--" auto-dashes, no-break spaces and a
  capital "Git"/"Gh" back to plain text. `git stash apply` counts like pop (`stash_pops`), `git checkout .` discards
  edits, and `level_hint` says `git push -u origin <branch>` when the branch has no upstream yet.
  Capture -23 = 32 other ways players solve chapters (flags, phone typing, riddles, academy, AI); it fails a case
  when a step's post isn't where the player stands (the normal bot opens the terminal from anywhere).

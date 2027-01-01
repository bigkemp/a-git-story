extends Node

## Plays every level by itself and saves screenshots to user://shots (or --shots=<dir>).
## Run: godot --path . -- --capture [--touch] [--shots=<dir>] [--only=<level>]

var main: Node
var out_dir := "user://shots"
var touch := false
var only := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
		if a.begins_with("--only="):
			only = int(a.substr(7))
	touch = "--touch" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func shot(name: String) -> void:
	if "--fast" in OS.get_cmdline_user_args():
		# --fast (run with --fixed-fps 60): frames nobody saves aren't drawn, only the 5 before each
		# shot. The narrator's text follows the real clock, so check its words without --fast.
		# Remove this if the game gets GPU particles.
		RenderingServer.render_loop_enabled = true
		for i in 5:
			await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var prefix := "touch_" if touch else ""
	img.save_png(out_dir.path_join(prefix + name + ".png"))
	print("shot ", prefix + name)
	if "--fast" in OS.get_cmdline_user_args():
		RenderingServer.render_loop_enabled = false


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func cmd(level: Level, line: String) -> void:
	level.terminal.open()
	for i in line.length():
		level.terminal._line.text = line.substr(0, i + 1)
		level.terminal._line.caret_column = i + 1
		await get_tree().process_frame
	level.terminal._on_submit(line)
	await wait(0.25)


func close(level: Level) -> void:
	level.terminal.close()
	await wait(0.9)


## Real key presses, so the terminal's focus handling is exercised too.
func type_keys(level: Level, line: String) -> void:
	level.terminal.open()
	await get_tree().process_frame
	for ch in line:
		var e := InputEventKey.new()
		e.pressed = true
		e.unicode = ch.unicode_at(0)
		e.keycode = KEY_SPACE if ch == " " else OS.find_keycode_from_string(ch.to_upper())
		Input.parse_input_event(e)
		var up := e.duplicate()
		up.pressed = false
		Input.parse_input_event(up)
		await get_tree().process_frame
	for pressed in [true, false]:
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.physical_keycode = KEY_ENTER
		enter.pressed = pressed
		Input.parse_input_event(enter)
		await get_tree().process_frame
	await wait(0.2)


func _run() -> void:
	Level.strikes_off = only != -16
	if "--fast" in OS.get_cmdline_user_args():
		RenderingServer.render_loop_enabled = false   # see shot()
	if only == -24:
		# -24 --ch=N: a chapter's opening as it is spoken, each line once it's fully on screen, then the
		# first clue. Prints how long the opening takes before that clue.
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--ch="):
				var id := int(a.substr(5))
				main.start_level(id)
				var lv: Level = main._screen
				var t0 := Time.get_ticks_msec()
				var lines: Array = Story.intro(id) + [Story.nudge(id, lv.next_step())]
				for i in lines.size():
					while lv.hud._say.is_empty() or lv.hud._say[0] != lines[i]:
						await get_tree().process_frame
					if i == lines.size() - 1:
						print("ch%d clue starts after %.1f s" % [id, (Time.get_ticks_msec() - t0) / 1000.0])
					await wait(lv.hud._say_len(lines[i]) - 0.6)
					await shot("O%d_%d" % [id, i])
		get_tree().quit()
		return
	if only == -21:
		# Phone clutter check: chapter starts with friends, file labels, signs and the git panel.
		for id in [7, 1, 2, 6, 9, 13]:
			main.start_level(id)
			await wait(3.0)
			await shot("PL%d_start" % id)
		# Walk up to chapter 7's first post (P's screenshot), then to chapter 2's.
		for id in [7, 2]:
			main.start_level(id)
			await wait(2.0)
			var lv: Level = main._screen
			var st := lv.next_station()
			var post_x := lv.stand_rect(st).end.x - 9 if st >= 0 else 200.0
			await _walk_to(lv, post_x - 30.0)
			await wait(1.5)
			await shot("PL%d_post" % id)
		get_tree().quit()
		return
	if only == -23:
		# -23: other ways real players solve a chapter (flags and forms the bot doesn't use). Each
		# must finish the chapter with no strikes and with the terminal opened only at a >_ post.
		var U := GitRepo.REMOTE_URL
		var alts := [
			["ch1 add -A", 1, ["git init", "git add -A", "git commit -m 'first'"]],
			["ch1 add both", 1, ["git init", "git add README.md map.md", "git commit -m first"]],
			["ch2 push origin main", 2, ["git remote add origin " + U, "git push origin main"]],
			["ch2 set-upstream", 2, ["git remote add origin " + U, "git push --set-upstream origin main"]],
			["ch3 clone, push origin main", 3, ["git clone " + U, "git add -A", "git commit -m x", "git push origin main"]],
			["ch4 checkout -b", 4, ["git checkout -b quest", "git add .", "git commit -m jump", "git checkout main", "git merge quest"]],
			["ch5 merge from main", 5, ["git merge ladder", "git merge bridge"]],
			["ch6 theirs + add .", 6, ["git merge raise-bridge", "git checkout --theirs bridge.md", "git add .", "git commit -m merged"]],
			["ch7 checkout -b, fill", 7, ["git checkout -b fix", "git add .", "git commit -m typo", "git push origin fix", "gh pr create --fill", "WAIT", "gh pr merge --merge"]],
			["ch8 reset + checkout --", 8, ["git reset vault-key.txt", "git checkout -- bridge.md"]],
			["ch9 revert --no-edit", 9, ["git revert --no-edit HEAD", "git push origin main"]],
			["ch11 pull origin main", 11, ["git pull origin main", "git push origin main"]],
			["ch11 fetch + merge", 11, ["git fetch", "git merge origin/main", "git push"]],
			["ch12 stash apply", 12, ["git stash push", "git checkout ladder", "git checkout main", "git stash apply"]],
			["ch13 annotated tag", 13, ["git tag -a v1.0 -m 'v1'", "git push --tags"]],
			["ch14 notes", 14, ["git tag v1.1", "git push origin v1.1", "gh release create v1.1 --notes x"]],
			["ch18 append", 18, ["echo .env >> .gitignore", "git add .gitignore", "git commit -m ignore"]],
			["ch20 checkout -b", 20, ["git checkout -b hotfix", "echo \"power = 9\" > shield-spell.md", "git commit -am fix", "git checkout main", "git merge hotfix", "git push origin main", "git tag v2.0.1", "git push --tags", "gh release create v2.0.1", "gh workflow run deploy"]],
			["ch46 checkout .", 46, ["git add -A", "git commit -m cp", "claude", "git checkout .", "git push origin main"]],
			["ch1 phone keyboard", 1, ["Git init", "git add .", "git commit -m \u201cfirst\u201d"]],
			["ch8 phone dash", 8, ["git restore \u2014staged vault-key.txt", "git restore bridge.md"]],
			["ch16 squash", 16, ["git push origin spell", "gh pr create --fill", "echo \"power = 9\" > shield-spell.md", "git commit -am lift", "git push origin spell", "WAIT", "gh pr merge --squash"]],
			["ch17 no list", 17, ["gh workflow run deploy -f version=v1.0"]],
			["ch33 checkout", 33, ["git checkout quest", "git add .", "git commit -m key"]],
			["ch34 revert no-edit", 34, ["git revert --no-edit HEAD~1", "git push origin main"]],
			["ch35 annotated", 35, ["git tag -a v1.0 HEAD~1 -m stable", "git push --tags"]],
			["ch38 fetch merge", 38, ["git fetch", "git merge origin/main", "git push origin main"]],
			["ch41 deploy.yml", 41, ["gh workflow run deploy.yml -f version=v1.1 -f env=staging", "gh workflow run deploy.yml -f version=v1.1 -f env=production"]],
			["ch43 secret body", 43, ["gh secret set DRAGON_KEY --body xyz", "gh workflow run deploy -f version=v1.1"]],
			["ch45 diff main", 45, ["claude -w lantern", "git diff main worktree-lantern", "git merge worktree-lantern", "git worktree remove .claude/worktrees/lantern"]],
			["ch48 --worktree", 48, ["claude --worktree scroll", "git push origin worktree-scroll", "gh pr create --head worktree-scroll --fill", "WAIT", "gh pr merge"]],
			["ch49 by file name", 49, ["git add .github/workflows/ci.yml", "git commit -m ci", "git push origin main", "gh run list", "gh run view 9", "gh workflow disable nightly.yml"]],
		]
		var bad := 0
		var part := -1
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--part="):
				part = int(a.substr(7))
		for k in alts.size():
			var s: Array = alts[k]
			if part >= 0 and k % 4 != part:
				continue
			main.start_level(s[1])
			await wait(1.5)
			var lv: Level = main._screen
			var notes := []
			for c in s[2]:
				if c == "WAIT":
					await wait(4.5)
					continue
				var st := lv.next_station()
				if st >= 0 and not lv.terminal.is_open:
					await _walk_to(lv, lv.stand_rect(st).end.x - 15.0)
					await wait(0.3)
				if not lv.terminal.is_open and not lv.near_post() and st >= 0:
					# Rafts and lifts the walker can't ride: stand at the post directly.
					var r: Rect2 = lv.stand_rect(st)
					lv.player.position = Vector2(r.end.x - 12.0, r.position.y)
					lv.player.velocity = Vector2.ZERO
					await wait(0.4)
				if not lv.terminal.is_open and not lv.near_post():
					notes.append("no post for '%s'" % c)
				var errs: int = lv.hud.errors
				await cmd(lv, c)
				if lv.hud.errors > errs:
					notes.append("'%s' refused: %s" % [c, lv.terminal.lines.slice(-3).map(func(l): return l[0])])
			await wait(0.8)
			await close(lv)
			var got := lv.next_step()
			if got != "":
				notes.append("next=[%s] %s" % [got, lv.level_hint()])
			else:
				await _walk_goal(lv)
				if not lv._done:
					lv.player.position = lv.goal_point() + Vector2(-4, 0)
					lv.player.velocity = Vector2.ZERO
				await wait(1.5)
				if not lv._done:
					notes.append("not done at goal")
			if not notes.is_empty():
				bad += 1
			print("alt %s: %s" % [s[0], "OK" if notes.is_empty() else "FAIL " + str(notes)])
		print("alts failing: %d" % bad)
		get_tree().quit()
		return
	if only == -22:
		# -22: exploit replay (v0.95 audit): spells cast in odd orders that used to trap the player or
		# let them win with broken work. Each line prints what the level thinks comes next.
		var sc := [
			["ch6 ours then commit", 6, ["git merge raise-bridge", "git checkout --ours bridge.md", "git add bridge.md", "git commit -m pick"], "fix"],
			["ch6 then repair", 6, ["git merge raise-bridge", "git checkout --ours bridge.md", "git add bridge.md", "git commit -m pick", "echo \"height = 4\" > bridge.md", "git add bridge.md", "git commit -m raise"], ""],
			["ch12 stash+pop on main", 12, ["git stash", "git stash pop"], "visit:ladder"],
			["ch12 commit instead of stash", 12, ["git commit -am wip", "git switch ladder"], "back:main"],
			["ch5 burn a branch", 5, ["git branch -D ladder"], "merge:ladder"],
			["ch46 seal the curse", 46, ["git add .", "git commit -m checkpoint", "claude", "git add .", "git commit -m curse"], "aiclean:main"],
			["ch46 claude first", 46, ["claude"], "grew:main"],
			["ch15 deploy old first", 15, ["gh workflow run deploy", "git tag v1.2", "git push origin v1.2", "gh release create v1.2"], "deploy"],
			["ch19 fix by hand", 19, ["echo \"height = 4\" > bridge.md", "git add .", "git commit -m mine"], "cherry"],
			["ch20 fix on main", 20, ["echo \"power = 9\" > shield-spell.md", "git add .", "git commit -m fix"], "switch"],
			["ch45 burn the worktree branch", 45, ["claude -w lantern", "git diff worktree-lantern", "git branch -D worktree-lantern"], "merge:worktree-lantern"],
			["ch11 reset to github", 11, ["git reset --hard origin/main"], "pull"],
		]
		var bad := 0
		var skip := 0
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--skip="):
				skip = int(a.substr(7))
		var quarter := -1   # --part=0..3: every fourth case, to run four at once
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--part="):
				quarter = int(a.substr(7))
		for k in range(skip, sc.size()):
			if quarter >= 0 and k % 4 != quarter:
				continue
			var s: Array = sc[k]
			main.start_level(s[1])
			await wait(1.5)
			var lv: Level = main._screen
			for c in s[2]:
				var st := lv.next_station()
				if st >= 0:
					await _walk_to(lv, lv.stand_rect(st).end.x - 15.0)
					await wait(0.2)
				await cmd(lv, c)
			await wait(0.6)
			var got := lv.next_step()
			var ok: bool = got == s[3]
			if not ok:
				bad += 1
			print("exploit %s: next=[%s] want=[%s] %s | %s" % [s[0], got, s[3], "OK" if ok else "FAIL", lv.level_hint()])
			await shot("X_%s" % str(s[0]).replace(" ", "_"))
		print("exploits failing: %d" % bad)
		get_tree().quit()
		return
	if only == -19:
		# Every chapter start: is there a >_ post to walk to, and does standing there offer the terminal?
		for id in [6, 8, 12, 18]:
			main.start_level(id)
			await wait(2.0)
			var lv: Level = main._screen
			var st := lv.next_station()
			var post_x := lv.stand_rect(st).end.x - 9 if st >= 0 else -1.0
			await _walk_to(lv, post_x - 6.0)
			await wait(0.6)
			print("post-check ch%d: station %d post_x %d near_post %s terminal %s" % [id, st, post_x, lv.near_post(), lv.terminal.is_open])
			await shot("PC%d" % id)
		# Chapter 6: drop onto the lowered bridge; you should land back on the ground, not get stuck.
		main.start_level(6)
		await wait(2.0)
		var l6: Level = main._screen
		l6.player.position = Vector2(260, 200)
		await wait(2.5)
		print("pit-check ch6: player at ", l6.player.position, " (stuck if y > 220)")
		await shot("PC6_pit")
		get_tree().quit()
		return
	if only == -18:
		# Soft-lock check: jump ahead to the goal island before the work is done, then fall.
		main.start_level(4)
		await wait(3.4)
		var lv: Level = main._screen
		await shot("S1_pips_start")
		lv.player.position = Vector2(700, 224)
		lv._on_landed()
		await wait(0.5)
		print("checkpoint after skipping ahead: ", lv._checkpoint)
		await shot("S2_too_far")
		lv.player.position = Vector2(600, 300)
		await wait(0.6)
		print("respawned at: ", lv.player.position)
		await shot("S3_respawned")
		get_tree().quit()
		return
	if only == -17:
		# Chapter 4 from the map, then Escape twice (report: starts at the post, walks off and dies).
		main.start_level(4)
		for i in 8:
			await wait(0.5)
			var lv: Level = main._screen
			print("t=%.1f pos=%s dead=%s strikes=%s term=%s" % [i * 0.5, lv.player.position, lv._dead, lv.strikes, lv.terminal.is_open])
		await shot("E1_ch4_start")
		for k in 2:
			for pressed in [true, false]:
				var e := InputEventKey.new()
				e.keycode = KEY_ESCAPE
				e.physical_keycode = KEY_ESCAPE
				e.pressed = pressed
				Input.parse_input_event(e)
				await get_tree().process_frame
			await wait(1.0)
			var lv2: Level = main._screen
			print("esc %d pos=%s dead=%s strikes=%s paused=%s" % [k, lv2.player.position, lv2._dead, lv2.strikes, get_tree().paused])
			await shot("E%d_after_esc" % (k + 2))
		get_tree().quit()
		return
	if only == -16:
		# Three strikes: hearts break, blame strikes, the chapter rewinds. Then co-op and race.
		var level := await _start(1)
		await cmd(level, "git status")
		await cmd(level, "git pish")
		await wait(0.3)
		await shot("D1_one_miss")
		await cmd(level, "git commit")
		await wait(0.9)
		await shot("D2_last_heart")
		await cmd(level, "git fly")
		await wait(0.35)
		await shot("D3_bolt")
		await wait(0.6)
		await shot("D4_charred")
		await wait(0.9)
		await shot("D5_ash")
		await wait(1.0)
		await shot("D6_rewinding")
		await wait(2.4)
		await shot("D7_restarted")
		# Co-op: one row of party hearts.
		Net.party_mode = "coop"
		Net.start_sim(3)
		main.start_level(2)
		await wait(3.4)
		level = main._screen
		var ids := Net.players.keys()
		Net.players[ids[0]]["strikes"] = [2, Net.coop_epoch, 1, 0]
		await wait(0.3)
		await shot("D8_coop_tag")
		Net.players[ids[1]]["strikes"] = [2, Net.coop_epoch, 1, 0]
		await wait(1.6)
		await shot("D9_coop_last")
		# Race: own strikes, a 5 s wait, back at the waystone; a fallen rival shows as ash.
		Net.party_mode = "race"
		Net.start_sim(4)
		main.start_level(3)
		await wait(3.4)
		level = main._screen
		await wait(1.5)
		var rid: int = Net.players.keys()[0]
		Net.players[rid]["pose"] = "dead"
		Net.players[rid]["done"] = true
		Net.players[rid]["pos"] = level.player.position + Vector2(30, 0)
		await wait(0.4)
		await shot("D10_rival_fell")
		for w in ["git pish", "git pash", "git posh"]:
			await cmd(level, w)
		await wait(3.2)
		await shot("D11_race_countdown")
		await wait(5.0)
		await shot("D12_race_back")
		get_tree().quit()
		return
	await wait(1.2)
	if (not touch and only == 0) or only == -1:
		await shot("01_title")
		(main._screen as TitleScreen)._show_levels()
		await wait(0.4)
		await shot("02_levels")
	if only == -15:
		# Results screens over a level, plus the trimmed HUD.
		main.start_level(2)
		await wait(4.0)
		await shot("R0_hud")
		var cases := [
			{"level": 1, "name": "FIRST COMMIT", "goal_kind": "local", "stars": 3, "time": 58.0, "commands": 3, "errors": 0, "commits": 1},
			{"level": 2, "name": "PUSH TO GITHUB", "stars": 1, "time": 80.0, "commands": 9, "errors": 4, "commits": 1, "place": 2, "party": 4},
			{"level": 35, "name": "THE RIGHT MOMENT", "stars": 2, "time": 80.0, "commands": 6, "errors": 1, "commits": 2, "spells": 6, "budget": 5},
		]
		for i in cases.size():
			main._on_finished(cases[i])
			await wait(2.0)
			await shot("R%d_results" % (i + 1))
			main._results_layer.queue_free()
			await wait(0.2)
		get_tree().quit()
		return
	if only == -20:
		# Title with a save part-way through the story: CONTINUE card, lit path stones.
		for i in range(1, 6):
			Save.record(i, 3, "")
		main.show_title()
		await wait(1.0)
		await shot("T_title_continue")
		(main._screen as TitleScreen)._show_levels()
		await wait(0.5)
		await shot("T_board_progress")
		get_tree().quit()
		return
	if only == -14:
		main.show_title()
		await wait(1.0)
		await shot("T_title")
		get_tree().quit()
		return
	if only == -7:
		main.start_level(1)
		await wait(6.0)
		await shot("Z_idle")
		get_tree().quit()
		return
	if only == -6:
		main.show_credits()
		await wait(8.0)
		await shot("Z_credits")
		get_tree().quit()
		return
	if only == -13:
		main.start_level(1)
		await wait(2.5)
		Input.action_press("move_right")
		await wait(0.5)
		await shot("Z_run")
		Input.action_press("jump")
		await wait(0.15)
		await shot("Z_jump")
		Input.action_release("jump")
		Input.action_release("move_right")
		await wait(1.0)
		await shot("Z_stand")
		get_tree().quit()
		return
	if only == -12:
		main.start_level(1)
		await wait(2.5)
		var lv: Level = main._screen
		var piece = lv.pieces.values()[0]
		lv.player.position = piece.position + Vector2(-30, -10) if piece.position != Vector2.ZERO else lv.player.position
		await wait(0.6)
		piece.build("git init")
		for n in 4:
			await wait(0.07)
			await shot("Z_build_%d" % n)
		await wait(4.0)
		await shot("Z_sky")
		get_tree().quit()
		return
	if only == -11:
		main.start_level(1)
		await wait(2.0)
		var vp: Vector2 = Vector2(DisplayServer.window_get_size())
		var t := InputEventScreenTouch.new()
		t.index = 0; t.pressed = true; t.position = Vector2(50, vp.y * 0.3)
		Input.parse_input_event(t)
		await wait(0.1)
		var d := InputEventScreenDrag.new()
		d.index = 0; d.position = Vector2(80, vp.y * 0.3 - 6)
		Input.parse_input_event(d)
		var u := InputEventScreenDrag.new()
		u.index = 0; u.position = Vector2(80, vp.y * 0.3 - 30)
		Input.parse_input_event(u)
		await wait(0.02)
		await shot("Z_touch0")
		await wait(0.1)
		await shot("Z_touch")
		get_tree().quit()
		return
	if only == -10:
		# The journal map mid-way through the hotfix chapter and the merge chapter.
		for lv in [20, 5]:
			main.start_level(lv)
			await wait(1.0)
			var l: Level = main._screen
			for c in (["git switch -c hotfix", "echo \"power = 9\" > shield-spell.md", "git add .", "git commit -m \"fix\"", "git switch main", "git merge hotfix", "git tag v2.0.1"] if lv == 20 else ["git merge ladder"]):
				l.repo.run(c)
			l._toggle_pause()
			await wait(0.3)
			l._pause_layer.get_child(0).journal_map.emit()
			await wait(0.6)
			await shot("Z_map_%d" % lv)
			l._toggle_pause()
		get_tree().quit()
		return
	if only == -9:
		main.start_level(5)
		await wait(1.0)
		var lv: Level = main._screen
		var f: Array = lv.def.friends[0]
		lv.player.position = Vector2(f[1] - 40, lv.player.position.y - 200)
		await wait(2.0)
		lv.player.position = Vector2(f[1] - 20, lv.player.position.y)
		await wait(1.0)
		await shot("Z_chat")
		lv.decor.react("ok")
		await wait(0.3)
		await shot("Z_react_ok")
		await wait(1.5)
		lv.decor.react("error")
		await wait(0.4)
		await shot("Z_react_err")
		get_tree().quit()
		return
	if only == -8:
		for i in range(1, 13):
			Save.record(i, 3, "")
		main.show_spellbook()
		await wait(0.12)
		await shot("Z_book_a")
		await wait(0.25)
		await shot("Z_book_b")
		await wait(1.0)
		await shot("Z_spellbook")
		(main._screen as Spellbook)._turn(1)
		await wait(0.12)
		await shot("Z_book_flip")
		await wait(1.2)
		await shot("Z_spellbook2")
		main.show_title()
		await wait(1.0)
		await shot("Z_title5")
		get_tree().quit()
		return
	if only == -5:
		main.start_level(1)
		await wait(1.5)
		(main._screen as Level)._toggle_pause()
		await wait(0.5)
		await shot("Z_pause")
		(main._screen as Level)._pause_layer.get_child(0).spellbook.emit()
		await wait(1.0)
		await shot("Z_pause_book")
		get_tree().quit()
		return
	if only == -4:
		main.show_title()
		var ts: TitleScreen = main._screen
		for pg in TitleScreen.PAGES.size():
			ts._page = pg
			ts._show_levels()
			await wait(0.6)
			await shot("S%d_page" % pg)
		get_tree().quit()
		return
	if only == -3:
		main.show_party()
		await wait(0.6)
		var ps := main._screen as PartyScreen
		await shot("P1_choose")
		ps._go("host_setup")
		await wait(0.4)
		await shot("P2_host_setup")
		ps._kind = "room"
		Net.code = "48213"
		Net.mode = "host"
		Net.transport = "room"
		Net._room_in = true
		Net.start_sim(4)
		ps._go("host_lobby")
		await wait(0.6)
		await shot("P3_host_lobby")
		Net.sim_count = 0
		Net.players.clear()
		Net.mode = ""
		Net.transport = ""
		ps._typed = "482"
		ps._go("join_code")
		await wait(0.4)
		await shot("P4_join_code")
		Net.error = "No party with code 48211. Check the numbers with your host, and that their party screen is still open."
		ps._typed = "48211"
		ps._build()
		await wait(0.3)
		await shot("P5_join_error")
		Net.error = ""
		Net.status = "you're in Rowan42's party"
		Net.start_sim(2)
		ps._step = "join_lobby"
		ps._build()
		await wait(0.4)
		await shot("P6_join_lobby")
		Net.players.clear()
		Net.sim_count = 0
		ps._kind = "rtc"
		Net.error = "That doesn't look like an invite. Ask the host to copy it again."
		ps._step = "join_code"
		ps._build()
		await wait(0.4)
		await shot("P7_rtc_join")
		get_tree().quit()
		return
	if only == -1 or only == -2:
		for ch in ([-1, 4, 33, 45, 0] if only == -2 else [1]):
			main.play_story(ch)
			await wait(1.2)
			await shot("C%d_title" % ch)
			await wait(6.0)
			await shot("C%d_cutscene" % ch)
		get_tree().quit()
		return
	if only == 0 or only == 1:
		await _level_1()
	if only == 0 or only == 2:
		await _level_2()
	if only == 0 or only == 3:
		await _level_3()
	if only == 0 or only == 4:
		await _level_4()
	if only == 0 or only == 5:
		await _level_5()
	if only == 0 or only == 6:
		await _level_6()
	if only == 0 or only == 7:
		await _level_7()
	if only == 0 or only == 8:
		await _level_8()
	if only == 0 or only == 9:
		await _level_9()
	if only == 0 or only == 10:
		await _level_10()
	if only == 0 or only == 11:
		await _level_11()
	if only == 0 or only == 12:
		await _level_12()
	for id in range(13, Levels.STORY + 1):
		if only == 0 or only == id:
			await _chain_level(id)
	# The dungeon trials replay chapters 1-12 with the same moves.
	if only == 0 or only >= Levels.TRIALS_FROM:
		_offset = Levels.TRIALS_FROM - 1
		var runs := [_level_1, _level_2, _level_3, _level_4, _level_5, _level_6, _level_7, _level_8, _level_9, _level_10, _level_11, _level_12]
		for i in 12:
			if only == 0 or only == Levels.TRIALS_FROM + i:
				await runs[i].call()
		_offset = 0
	for id in range(Levels.RIDDLES_FROM, Levels.COUNT + 1):  # riddles and the academy
		if only == 0 or only == id:
			await _chain_level(id)
	get_tree().quit()


## Chapters built with Levels._chain: walk to each island's post and type its group's commands.
func _chain_level(id: int) -> void:
	var level := await _start(id)
	var name := "L%d" % id
	await shot(name + "_a_start")
	var groups: Array = level.def.solution
	for i in groups.size():
		var r: Rect2 = level.def.islands[i]
		await _walk_to(level, r.end.x - 14.0)
		for c in groups[i]:
			if c == "WAIT":
				await wait(4.5)
			else:
				await cmd(level, c)
		await wait(0.5)
		await shot(name + "_b%d" % i)
		await close(level)
	await _walk_goal(level)
	await _finish(level, name + "_z")


var _offset := 0


func _start(id: int) -> Level:
	main.start_level(id + _offset)
	await wait(3.4)
	return main._screen


func _finish(level: Level, name: String) -> void:
	await wait(0.3)
	await shot(name + "_goal")
	await wait(0.4)
	await shot(name + "_star")
	await wait(4.6)
	print("level %d finished: %s" % [level.def.id, level._done])
	await shot(name + "_results")


func _level_1() -> void:
	var level := await _start(1)
	await shot("L1_a_start")
	await cmd(level, "git add .")
	await cmd(level, "git init")
	await cmd(level, "git add .")  # too far: has to be typed at the next post
	await close(level)
	await _walk_to(level, 320.0)
	await type_keys(level, "git add README.md")
	await type_keys(level, "git status")
	var got := level.terminal.lines.filter(func(l): return l[1] == "cmd").map(func(l): return l[0])
	print("typed by keys: add=", got.any(func(t): return t.ends_with("git add README.md")), " status=", got.any(func(t): return t.ends_with("git status")))
	await wait(0.6)
	level.terminal.open()
	level.terminal._line.text = "git "
	await wait(0.3)
	await shot("L1_b_terminal")
	level.terminal._line.text = ""
	await cmd(level, "git add map.md")
	await close(level)
	await _walk_to(level, 480.0)
	await cmd(level, "git commit -m \"first commit\"")
	await close(level)
	await shot("L1_c_raft")
	await _ride(level, level.movers["raft"], 700.0)
	await _walk_goal(level)
	await _finish(level, "L1_d")


func _level_2() -> void:
	var level := await _start(2)
	await shot("L2_a_start")
	await cmd(level, "git push")
	await cmd(level, "git remote add origin " + GitRepo.REMOTE_URL)
	await wait(0.5)
	await shot("L2_b_terminal")
	await close(level)
	await _walk_to(level, 330.0)
	await cmd(level, "git push -u origin main")
	await close(level)
	await shot("L2_c_lift")
	await _ride(level, level.movers["lift"], 440.0)
	await _walk_goal(level)
	await _finish(level, "L2_d")


func _level_3() -> void:
	var level := await _start(3)
	await shot("L3_a_start")
	await cmd(level, "git init")
	await cmd(level, "git clone " + GitRepo.REMOTE_URL)
	await close(level)
	await _walk_to(level, 360.0)
	await shot("L3_a2_rope_bridge")
	await _walk_to(level, 470.0)
	await cmd(level, "git add .")
	await close(level)
	await _walk_to(level, 640.0)
	await cmd(level, "git commit -m \"from a clone\"")
	await close(level)
	await shot("L3_b_raft")
	await _ride(level, level.movers["raft"], 850.0)
	await cmd(level, "git push")
	await close(level)
	await _ride(level, level.movers["lift"], 960.0)
	await _walk_goal(level)
	await _finish(level, "L3_c")


func _level_4() -> void:
	var level := await _start(4)
	await shot("L4_a_start")
	await _walk_to(level, 160.0)
	await cmd(level, "git commit -m \"jump\"")  # refused on main
	await cmd(level, "hint")
	await cmd(level, "hint")
	await cmd(level, "git branch quest")
	await cmd(level, "git switch quest")
	await close(level)
	await shot("L4_b_branch")
	await _walk_to(level, 380.0)
	await cmd(level, "git add leap-spell.md")
	await close(level)
	await shot("L4_b2_staged")   # staged only: no steps yet
	await cmd(level, "git commit -m \"found the jump spell\"")
	await close(level)
	await wait(0.8)
	await shot("L4_b3_committed")   # the commit lays the steps up to the spell
	await _walk_to(level, 530.0)
	await cmd(level, "git switch main")
	await shot("L4_c_main")
	await cmd(level, "git merge quest")
	await close(level)
	await shot("L4_c_merged")
	await _walk_goal(level)
	await _finish(level, "L4_d")


func _level_5() -> void:
	var level := await _start(5)
	await shot("L5_a_start")
	await cmd(level, "git switch ladder")
	await close(level)
	await shot("L5_b_ladder")
	await cmd(level, "git switch main")
	await close(level)
	await _walk_to(level, 120.0)
	await shot("L5_b2_waiting")   # Mira and Sam faded, on their own paths
	await cmd(level, "git merge ladder")
	await close(level)
	await wait(0.3)
	await shot("L5_c0_mira_joins")
	await _walk_to(level, 250.0)
	await shot("L5_c1_mira_follows")
	await cmd(level, "git merge bridge")
	await wait(0.4)
	await shot("L5_c_merged")
	await close(level)
	await _walk_to(level, 400.0)
	await shot("L5_c2_both_follow")
	await _walk_goal(level)
	await _finish(level, "L5_d")


func _level_6() -> void:
	var level := await _start(6)
	await shot("L6_a_start")
	await wait(3.6)
	await shot("L6_a2_argue")   # Mira and Sam argue about the bridge beside you
	await cmd(level, "git merge raise-bridge")
	await cmd(level, "cat bridge.md")
	await wait(0.4)
	await shot("L6_b_conflict")
	await cmd(level, "git checkout --theirs bridge.md")
	await close(level)
	await shot("L6_c_picked")
	await cmd(level, "git add bridge.md")
	await cmd(level, "git commit")
	await close(level)
	await shot("L6_d_fixed")
	await _walk_goal(level)
	await _finish(level, "L6_e")


func _level_7() -> void:
	var level := await _start(7)
	await shot("L7_a_start")
	await cmd(level, "git commit -am \"fix typo\"")  # refused on main
	await cmd(level, "git switch -c fix")
	await close(level)
	await _walk_to(level, 300.0)
	await cmd(level, "git add map.md")
	await close(level)
	await _walk_to(level, 460.0)
	await cmd(level, "git commit -m \"fix typo\"")
	await close(level)
	await _ride(level, level.movers["raft"], 620.0)
	await cmd(level, "git push -u origin fix")
	await wait(0.3)
	await shot("L7_b_push")
	await close(level)
	await _ride(level, level.movers["lift"], 740.0, "L7_b2_lift")
	await cmd(level, "gh pr create")
	await wait(0.3)
	await shot("L7_c_pr")
	await close(level)
	await wait(4.5)
	print("approved at ", level.player.position, " cam ", level.camera.get_screen_center_position())
	await shot("L7_d_approved")
	await cmd(level, "gh pr merge")
	await close(level)
	await _walk_goal(level)
	await _finish(level, "L7_e")


func _level_8() -> void:
	var level := await _start(8)
	await shot("L8_a_start")
	await cmd(level, "git status")
	await wait(0.3)
	await shot("L8_b_status")
	await cmd(level, "git restore --staged vault-key.txt")
	await cmd(level, "git restore bridge.md")
	await close(level)
	await shot("L8_c_fixed")
	await _walk_goal(level)
	await _finish(level, "L8_d")


func _level_9() -> void:
	var level := await _start(9)
	await shot("L9_a_start")
	await cmd(level, "git reset --hard HEAD~1")
	await cmd(level, "git push")  # rejected: behind GitHub
	await wait(0.3)
	await shot("L9_b_rejected")
	await cmd(level, "git reset --hard origin/main")
	await cmd(level, "git revert HEAD")
	await close(level)
	await shot("L9_c_reverted")
	await _walk_to(level, 360.0)
	await cmd(level, "git push")
	await close(level)
	await _ride(level, level.movers["lift"], 480.0)
	await _walk_goal(level)
	await _finish(level, "L9_d")


func _level_10() -> void:
	var level := await _start(10)
	await shot("L10_a_start")
	await cmd(level, "git log --oneline")
	await wait(0.3)
	await shot("L10_b_log")
	await cmd(level, "git reset --hard HEAD~2")
	await close(level)
	await shot("L10_c_reset")
	await _walk_goal(level)
	await _finish(level, "L10_d")


func _level_11() -> void:
	var level := await _start(11)
	await shot("L11_a_start")
	await cmd(level, "git push")  # rejected: Maya pushed first
	await wait(0.3)
	await shot("L11_b_rejected")
	await close(level)
	await _walk_to(level, 300.0)
	await cmd(level, "git pull")
	await close(level)
	await shot("L11_c_pulled")
	await _walk_to(level, 460.0)
	await cmd(level, "git push")
	await close(level)
	await _ride(level, level.movers["lift"], 580.0)
	await _walk_goal(level)
	await _finish(level, "L11_d")


func _level_12() -> void:
	var level := await _start(12)
	await shot("L12_a_start")
	await cmd(level, "git switch ladder")  # blocked by the edit
	await cmd(level, "git stash")
	await cmd(level, "git switch ladder")
	await close(level)
	await shot("L12_b_ladder")
	await _walk_to(level, 352.0)
	await wait(0.6)
	await shot("L12_b2_mira")   # Mira waits at the top of her ladder and joins once you reach him
	await _walk_to(level, 432.0)
	await cmd(level, "git switch main")
	await cmd(level, "git stash pop")
	await close(level)
	await shot("L12_c_back")
	await _walk_goal(level)
	await _finish(level, "L12_d")


func _walk_goal(level: Level) -> void:
	await _walk_to(level, level.goal_point().x - 4.0)
	await wait(0.3)


func _press(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


## Walks right (jumping up steps and small rises) until x is reached.
func _walk_to(level: Level, x: float) -> void:
	var p := level.player
	var stuck := 0.0
	var last_x := p.position.x
	var t := 0.0
	while p.position.x < x and t < 12.0 and not level._done:
		if level.terminal.is_open and not level.terminal.docked:
			level.terminal.close()
		_press("move_right", true)
		var dt := get_physics_process_delta_time()
		if p.is_on_wall() or (p.is_on_floor() and absf(p.position.x - last_x) < 0.2):
			stuck += dt
		else:
			stuck = 0.0
		if stuck > 0.05 and p.is_on_floor():
			_press("jump", true)
			await get_tree().physics_frame
			await get_tree().physics_frame
			_press("jump", false)
			stuck = 0.0
		last_x = p.position.x
		await get_tree().physics_frame
		t += dt
	_press("move_right", false)
	_press("jump", false)
	await wait(0.2)


## Waits for a raft or lift to be at its start, steps on, rides to its end, steps off to x.
func _ride(level: Level, mover: Mover, off_x: float, mid := "") -> void:
	while mover.position.distance_to(mover.point_a) > 1.0:
		await get_tree().physics_frame
	await _walk_to(level, mover.point_a.x + 14.0)
	await wait(0.1)
	var half := mover.point_a.distance_to(mover.point_b) * 0.5
	while mover.position.distance_to(mover.point_b) > 1.0:
		if mid != "" and mover.position.distance_to(mover.point_b) < half:
			await shot(mid)
			mid = ""
		await get_tree().physics_frame
	await wait(0.1)
	await _walk_to(level, off_x)
	print("rode to ", level.player.position)

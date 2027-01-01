class_name Levels
extends Object

## Level data. Each level lists its stone islands, the pieces that git commands build (and which
## build they answer to), where each command has to be typed (the island index, its "station"),
## the steps in order, and how it starts.
##
## Piece "on" keys: init, clone, remote, add:<file>. Mover "on" keys: commit, push.

const COUNT := 49
## The deploy academy: staging, secrets and a grand opening, after the story.
const ACADEMY_FROM := 41
## Git + AI, the familiar's guild: working with an AI coding helper (Claude Code) and git.
const GUILD_FROM := 45
## GitHub Actions, the clockwork forge: workflows, runs and the monthly minutes they burn.
const ACTIONS_FROM := 49
## The deep riddles: logic puzzles where only the result counts, with a spell budget.
const RIDDLES_FROM := 33
## Story chapters 1-20; the dungeon trials 21-32 replay chapters 1-12 against the clock.
const STORY := 20
const TRIALS_FROM := 21
const BOTTOM := 460.0
const URL := GitRepo.REMOTE_URL

## Levels planned after these, shown as locked cards.
const SOON := []

## The project's first commit, shared by the later levels' setups.
const FIRST := {"msg": "first commit", "files": GitRepo.DEFAULT_FILES}

## Blocked in the first three levels: branches come later.
const NO_BRANCHES := {
	"branch": "hint: branches come in level 4. Stay on main for now.",
	"switch": "hint: branches come in level 4. Stay on main for now.",
	"checkout": "hint: branches come in level 4. Stay on main for now.",
	"merge": "hint: merging comes in level 5.",
}


static func get_level(id: int) -> Dictionary:
	match id:
		2:
			return _first_push()
		3:
			return _clone_it()
		4:
			return _branch_out()
		5:
			return _merge()
		6:
			return _conflict()
		7:
			return _pull_request()
		8:
			return _undo()
		9:
			return _rollback()
		10:
			return _time_travel()
		11:
			return _behind()
		12:
			return _stash()
		13:
			return _banner()
		14:
			return _herald()
		15:
			return _portal()
		16:
			return _trials()
		17:
			return _cursed_release()
		18:
			return _secret_runes()
		19:
			return _borrowed_magic()
		20:
			return _hotfix()
	match id:
		33:
			return _wrong_room()
		34:
			return _two_wrongs()
		35:
			return _right_moment()
		36:
			return _council_of_three()
		37:
			return _leaked_key()
		38:
			return _crossed_paths()
		39:
			return _half_page()
		40:
			return _broken_realm()
		41:
			return _proving_grounds()
		42:
			return _caught_in_staging()
		43:
			return _dragons_key()
		44:
			return _grand_opening()
		45:
			return _familiar()
		46:
			return _checkpoints()
		47:
			return _two_futures()
		48:
			return _proposal()
		49:
			return _golems()
	if id >= TRIALS_FROM and id < TRIALS_FROM + 12:
		return _trial(id)
	return _first_commit()


## Dungeon trials: a story chapter again, in the dungeon, with no narrator help and a par time.
const PAR := [40, 45, 70, 70, 40, 60, 110, 45, 45, 30, 45, 70]


static func _trial(id: int) -> Dictionary:
	var n := id - TRIALS_FROM + 1
	var d := get_level(n).duplicate(true)
	d["id"] = id
	d["base_id"] = n
	d["dungeon"] = true
	d["par"] = float(PAR[n - 1])
	# Keep the chapter's own name: the header already says TRIAL n ("TRIAL 1  TRIAL 1" before).
	d["brief"] = "no narrator, no hints"
	d["welcome"] = [["THE DUNGEON  -  Trial %d" % n, "title"], ["", "out"], ["No narrator down here, and hint only gives riddles. Lose no hearts for 3 stars.", "out"]]
	return d


## What players call a level: "Chapter 7", "Dungeon trial 3", "Riddle 2", "Academy 1", "Git + AI 4".
static func place_name(lv: int) -> String:
	if lv >= ACTIONS_FROM:
		return "Actions %d" % (lv - ACTIONS_FROM + 1)
	if lv >= GUILD_FROM:
		return "Git + AI %d" % (lv - GUILD_FROM + 1)
	if lv >= ACADEMY_FROM:
		return "Academy %d" % (lv - ACADEMY_FROM + 1)
	if lv >= RIDDLES_FROM:
		return "Riddle %d" % (lv - RIDDLES_FROM + 1)
	if lv >= TRIALS_FROM:
		return "Dungeon trial %d" % (lv - TRIALS_FROM + 1)
	return "Chapter %d" % lv


## Bridge plaques name the spell a step needs, not its raw id ("push_tag" read like a bug).
## Riddle outcome steps ("synced:main") describe the result instead, so they don't give the answer.
const STEP_LABELS := {
	"tag": "git tag", "push_tag": "push the tag", "release": "gh release", "deploy": "deploy",
	"rollback": "roll back", "ignore": ".gitignore", "commit_clean": "clean commit", "cherry": "cherry-pick",
	"fix_bug": "lift the curse", "push_fix": "push the fix", "merge_fix": "merge the fix", "pr": "gh pr create",
	"pr_merge": "gh pr merge", "push": "git push", "switch": "new branch", "clean": "all sealed", "runs_read": "gh run list",
}


static func step_label(step: String) -> String:
	if STEP_LABELS.has(step):
		return STEP_LABELS[step]
	if step.contains(":"):
		var kind := step.get_slice(":", 0)
		var arg := step.get_slice(":", step.get_slice_count(":") - 1)
		var words := {"on": "on %s", "grew": "%s grew", "same": "%s unchanged", "file": "%s back", "nofile": "no %s",
			"uncursed": "%s uncursed", "kept": "%s kept", "synced": "%s synced", "tagat": "tag %s", "rtag": "tag %s sent",
			"neverfile": "%s never sealed", "dirty": "%s edited", "tagtip": "tag on %s", "live": "%s live",
			"staged": "%s staged", "tried": "%s tried", "released": "%s released", "secret": "secret %s",
			"aiwork": "familiar at work", "aifork": "a second future", "reviewed": "reviewed", "wtgone": "room cleared",
			"aiedit": "familiar's edit", "aiclean": "curse undone", "prfrom": "PR from %s",
			"ran": "%s ran", "viewed": "%s run read", "wfoff": "%s asleep"}
		if words.has(kind):
			var w: String = words[kind]
			return w % arg if w.contains("%s") else w
	return step.replace("_", " ")


## A chain of islands, one per group of steps; each group's last step bridges to the next island.
## groups: [[step, ...], ...]. The last island is the goal.
static func _chain(id: int, name: String, goal: String, brief: String, groups: Array, setup: Dictionary,
		stations: Dictionary, chips: Array, docs: Dictionary, colors: Array, vault := "KEEP") -> Dictionary:
	var islands: Array = []
	var pieces: Array = []
	var x := 0.0
	# Three skylines, so chain chapters don't all share one silhouette (never more than 16 px up).
	var shapes := [[224.0, 208.0, 192.0, 208.0, 192.0, 176.0], [208.0, 192.0, 208.0, 224.0, 208.0, 192.0], [224.0, 224.0, 208.0, 192.0, 192.0, 176.0]]
	var ys: Array = shapes[id % 3]
	var steps: Array = []
	for i in groups.size() + 1:
		var w := 176.0 if i == 0 else (112.0 if i < groups.size() else 208.0)
		var y: float = ys[i % ys.size()]
		islands.append(_island(x, y, w))
		if i < groups.size():
			var g: Array = groups[i]
			steps.append_array(g)
			var gap_x := x + w
			var c: Color = colors[i % colors.size()]
			pieces.append({"id": "bridge%d" % i, "while": {"step": g[g.size() - 1]}, "rects": [Rect2(gap_x, y, 96, 8)],
				"color": c, "style": "bridge", "label": step_label(str(g[g.size() - 1])), "layer": "path %d" % (i + 1)})
			x = gap_x + 96.0
		else:
			x += w
	var last: Rect2 = islands[islands.size() - 1]
	# Files rest on whichever island they lie over (the skyline varies by chapter).
	var placed := {}
	for f in docs:
		var at: Vector2 = docs[f]
		for r in islands:
			if at.x >= r.position.x and at.x <= r.end.x:
				at.y = r.position.y
		placed[f] = at
	docs = placed
	return {
		"id": id, "name": name, "goal": goal, "brief": brief, "sticky": true,
		"world_w": x, "start": Vector2(40, ys[0]), "github": setup.get("remote", false),
		"islands": islands, "docs": docs, "setup": setup, "pieces": pieces, "movers": [],
		"stations": stations, "steps": steps,
		"goal_island": islands.size() - 1, "goal_x": last.position.x + 100.0, "goal_kind": "vault", "vault_label": vault,
		# One compact row ending just short of the house (beside the goal, the tall panel sat on
		# the house's roof and sign); it reaches back over the last gap.
		"repo_chain": Vector2(last.position.x + 34.0, last.position.y - 66.0), "compact_panel": true,
		"chips": chips + ["status", "log", "hint"],
		"blocked": {},
		"welcome": [["A GIT STORY  -  %s" % place_name(id), "title"], ["Goal: " + goal, "out"], ["", "out"]],
		"win_title": CHAIN_WINS.get(id, "QUEST DONE!"),
	}


## The results banner for each island-chain chapter (13-20).
const CHAIN_WINS := {
	13: "BANNER RAISED!", 14: "RELEASE ANNOUNCED!", 15: "DEPLOYED!", 16: "TRIALS PASSED!",
	17: "ROLLED BACK!", 18: "SECRET KEPT!", 19: "FIX BORROWED!", 20: "HOTFIX SHIPPED!",
}


const SHIPPED := {"msg": "the first quest", "files": GitRepo.DEFAULT_FILES}


static func _banner() -> Dictionary:
	var d := _chain(13, "THE BANNER", "RAISE AND SEND v1.0", "tag, push a tag",
		[["tag"], ["push_tag"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED, {"msg": "the shield spell", "files": {"shield-spell.md": "power = 7\n"}}]},
		{"tag": 0, "push": 1, "push_tag": 1},
		["git", "tag", "v1.0", "push", "origin", "--tags"], {"README.md": Vector2(60, 224), "shield-spell.md": Vector2(125, 224)},
		[Pal.GOLD, Pal.PURPLE], "VERSION HALL")
	d["solution"] = [["git tag v1.0"], ["git push origin v1.0"]]
	return d


static func _herald() -> Dictionary:
	var d := _chain(14, "THE HERALD", "RELEASE v1.1", "tag, push, release",
		[["tag"], ["push_tag"], ["release"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED.merged({"tag": "v1.0"}), {"msg": "add a ladder", "files": {"ladder.md": "rungs = 5\n"}}]},
		{"tag": 0, "push": 1, "push_tag": 1, "gh": 2, "release": 2},
		["git", "gh", "tag", "v1.1", "push", "origin", "release", "create"], {"README.md": Vector2(80, 224), "ladder.md": Vector2(130, 224)},
		[Pal.GOLD, Pal.PURPLE, Pal.LILAC], "HERALD'S TOWER")
	d["solution"] = [["git tag v1.1"], ["git push origin --tags"], ["gh release create v1.1"]]
	return d


static func _portal() -> Dictionary:
	var d := _chain(15, "THE PORTAL", "DEPLOY v1.2 TO THE REALM", "release, deploy",
		[["tag", "push_tag"], ["release"], ["deploy"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED.merged({"tag": "v1.1", "deployed": true}), {"msg": "add a portal", "files": {"portal.md": "portal = open\n"}}]},
		{"tag": 0, "push": 0, "push_tag": 0, "release": 1, "gh": 1, "deploy": 2},
		["git", "gh", "tag", "v1.2", "push", "origin", "release", "create", "workflow", "run", "deploy"], {"README.md": Vector2(80, 224), "portal.md": Vector2(130, 224)},
		[Pal.GOLD, Pal.LILAC, Pal.GREEN], "THE REALM")
	d["solution"] = [["git tag v1.2", "git push origin v1.2"], ["gh release create v1.2"], ["gh workflow run deploy"]]
	return d


static func _trials() -> Dictionary:
	var d := _chain(16, "THE TRIALS", "PASS THE CHECKS, MERGE", "CI checks, fix, PR",
		[["push", "pr"], ["fix_bug", "push_fix"], ["pr_merge"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "protected": ["main"], "head": "spell",
			"history": [SHIPPED, {"branch": "spell", "from": "main", "msg": "a new spell", "files": {"shield-spell.md": "power = CURSE\n"}}]},
		{"push": 0, "pr": 0, "gh": 0, "add": 1, "commit": 1, "fix_bug": 1, "push_fix": 1, "pr_merge": 2},
		["git", "gh", "push", "-u", "origin", "spell", "pr", "create", "merge", "cat", "shield-spell.md", "add", "commit", "-m", "\"msg\""],
		{"shield-spell.md": Vector2(120, 224)}, [Pal.LILAC, Pal.GREEN, Pal.PURPLE], "COUNCIL HALL")
	d["stations"]["gh"] = 0
	d["solution"] = [["git push -u origin spell", "gh pr create"], ["cat shield-spell.md", "echo \"power = 9\" > shield-spell.md", "git add shield-spell.md", "git commit -m \"lift the curse\"", "git push"], ["WAIT", "gh pr merge"]]
	return d


static func _cursed_release() -> Dictionary:
	var d := _chain(17, "THE CURSED RELEASE", "PUT THE GOOD VERSION BACK", "roll back a deploy",
		[["rollback"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED.merged({"tag": "v1.0"}), {"msg": "a shiny new spell", "files": {"shield-spell.md": "power = CURSE\n"}, "tag": "v1.1", "deployed": true}]},
		{"gh": 0, "rollback": 0},
		["gh", "release", "list", "workflow", "run", "deploy", "-f", "version=v1.0", "run", "list"], {"shield-spell.md": Vector2(120, 224)},
		[Pal.GREEN], "THE REALM")
	d["solution"] = [["gh release list", "gh workflow run deploy -f version=v1.0"]]
	return d


static func _secret_runes() -> Dictionary:
	var d := _chain(18, "SECRET RUNES", "COMMIT WITHOUT THE SECRET", ".gitignore",
		[["ignore"], ["commit_clean"]],
		{"initialized": true, "history": [SHIPPED], "after": {".env": "PORTAL_KEY=hunter2\n", "shield-spell.md": "power = 7\n"}},
		{"add": 1, "commit": 1, "commit_clean": 1},
		["git", "echo", "\".env\"", ">", ".gitignore", "cat", "add", ".", "commit", "-m", "\"msg\""],
		{".env": Vector2(80, 224), "shield-spell.md": Vector2(130, 224)}, [Pal.GOLD, Pal.ORANGE], "VAULT")
	d["solution"] = [["echo \".env\" > .gitignore"], ["git add .", "git commit -m \"ignore secrets\""]]
	return d


static func _borrowed_magic() -> Dictionary:
	var d := _chain(19, "BORROWED MAGIC", "TAKE ONLY THE FIX", "cherry-pick",
		[["cherry"]],
		{"initialized": true, "history": [SHIPPED, {"msg": "a low bridge", "files": {"bridge.md": "height = 1\n"}},
			{"branch": "wild", "from": "main", "msg": "wild magic", "files": {"wild.md": "chaos!\n"}},
			{"branch": "wild", "msg": "fix the bridge height", "files": {"bridge.md": "height = 4\n"}},
			{"branch": "wild", "msg": "more wild magic", "files": {"wild.md": "chaos! chaos!\n"}}]},
		{"cherry-pick": 0, "cherry": 0},
		["git", "log", "--oneline", "--all", "cherry-pick", "wild~1", "show"], {"bridge.md": Vector2(120, 224)},
		[Pal.RED], "BRIDGE KEEP")
	d["solution"] = [["git log --oneline --all", "git cherry-pick wild~1"]]
	return d


static func _hotfix() -> Dictionary:
	var d := _chain(20, "THE HOTFIX", "FIX, RELEASE AND DEPLOY v2.0.1", "the whole journey",
		[["switch", "fix_bug"], ["merge_fix", "push"], ["tag", "push_tag"], ["release", "deploy"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED.merged({"tag": "v1.0"}), {"msg": "the great spell", "files": {"shield-spell.md": "power = CURSE\n"}, "tag": "v2.0", "deployed": true}]},
		{"switch": 0, "checkout": 0, "branch": 0, "add": 0, "commit": 0, "fix_bug": 0, "merge": 1, "merge_fix": 1, "push": 1, "tag": 2, "push_tag": 2, "gh": 3, "release": 3, "deploy": 3},
		["git", "gh", "switch", "-c", "hotfix", "main", "add", "commit", "merge", "push", "tag", "v2.0.1", "origin", "release", "create", "workflow", "run", "deploy", "-m", "\"msg\""],
		{"shield-spell.md": Vector2(120, 224)}, [Pal.TEAL, Pal.BLUE, Pal.GOLD, Pal.GREEN], "THE REALM")
	d["hotfix"] = true
	d["solution"] = [["git switch -c hotfix", "echo \"power = 9\" > shield-spell.md", "git add .", "git commit -m \"fix\""], ["git switch main", "git merge hotfix", "git push"], ["git tag v2.0.1", "git push origin v2.0.1"], ["gh release create v2.0.1", "gh workflow run deploy"]]
	return d


## Riddles live in the dungeon's dark, keep the narrator (who speaks only in riddles), and count
## spells: solving within the budget with no errors earns three stars.
static func _riddle(d: Dictionary, budget: int, labels: Array, hints: Dictionary) -> Dictionary:
	d["dark"] = true
	d["riddle"] = true
	d["max_cmds"] = budget
	d["hint_cmds"] = hints
	d["win_title"] = "RIDDLE SOLVED!"
	for i in labels.size():
		if i < d.pieces.size():
			d.pieces[i]["label"] = labels[i]
	return d


## Riddle 1: the ink spilled in the wrong book. The change belongs on quest; main stays as it was.
static func _wrong_room() -> Dictionary:
	var d := _chain(33, "THE WRONG ROOM", "THE NOTE BELONGS TO THE QUEST", "where do changes go?",
		[["on:quest"], ["grew:quest", "same:main", "clean"]],
		{"initialized": true, "history": [SHIPPED.merged({"files": {"README.md": GitRepo.DEFAULT_FILES["README.md"], "map.md": GitRepo.DEFAULT_FILES["map.md"], "notes.md": "- find the key\n"}}, true),
			{"branch": "quest", "from": "main", "msg": "begin the quest", "files": {"quest.md": "find the key\n"}}],
			"after": {"notes.md": "- find the key\n- the key is under the bridge\n"}},
		{"on": 0, "switch": 0, "checkout": 0, "stash": 0, "grew": 1, "same": 1, "clean": 1, "add": 1, "commit": 1},
		["git", "status", "switch", "quest", "add", "notes.md", "commit", "-m", "\"msg\"", "stash", "pop"],
		{"notes.md": Vector2(90, 224)}, [Pal.TEAL, Pal.ORANGE], "QUEST CAMP")
	d["solution"] = [["git switch quest"], ["git add notes.md", "git commit -m \"the key\""]]
	return _riddle(d, 3, ["THE QUEST ROOM", "NOTE SEALED"],
		{"on:quest": "git switch quest  (your unsealed note comes with you)", "grew:quest": "git add notes.md  then  git commit -m \"the key\"",
			"same:main": "main must keep its old pages: do your commit on quest", "clean": "seal everything: git add . then git commit"})


## Riddle 2: a curse hides between two good commits, and the Sky Library already has them all.
static func _two_wrongs() -> Dictionary:
	var d := _chain(34, "TWO WRONGS", "LIFT THE CURSE, KEEP THE TOWER", "undo the middle",
		[["uncursed:main", "file:main:tower.md", "kept:main"], ["synced:main"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED,
			{"msg": "a dark spell", "files": {"shield-spell.md": "power = CURSE\n"}},
			{"msg": "raise a tower", "files": {"tower.md": "floors = 5\n"}}]},
		{"uncursed": 0, "file": 0, "kept": 0, "revert": 0, "log": 0, "reset": 0, "synced": 1, "push": 1},
		["git", "log", "--oneline", "revert", "HEAD~1", "push"],
		{"shield-spell.md": Vector2(80, 224), "tower.md": Vector2(130, 224)}, [Pal.RED, Pal.PURPLE], "CLEANSED HALL")
	d["solution"] = [["git log --oneline", "git revert HEAD~1"], ["git push"]]
	return _riddle(d, 2, ["CURSE LIFTED", "THE LIBRARY AGREES"],
		{"uncursed:main": "undo only the dark spell, with a new commit: git revert HEAD~1", "file:main:tower.md": "the tower must stay: undo just the middle commit with git revert HEAD~1",
			"kept:main": "the Library already has these pages. Don't tear them out (no reset): git revert HEAD~1", "synced:main": "send it up: git push"})


## Riddle 3: name the right moment. The stable spell is one step back, not where you stand.
static func _right_moment() -> Dictionary:
	var d := _chain(35, "THE RIGHT MOMENT", "MARK v1.0 ON THE STABLE SPELL", "tag an older commit",
		[["tagat:v1.0:the stable spell"], ["rtag:v1.0"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED,
			{"msg": "the stable spell", "files": {"shield-spell.md": "power = 9\n"}},
			{"msg": "experimental chaos", "files": {"wild.md": "chaos!\n"}}]},
		{"tagat": 0, "tag": 0, "log": 0, "rtag": 1, "push": 1},
		["git", "log", "--oneline", "tag", "v1.0", "HEAD~1", "-d", "push", "origin"],
		{"shield-spell.md": Vector2(80, 224), "wild.md": Vector2(130, 224)}, [Pal.GOLD, Pal.PURPLE], "VERSION HALL")
	d["solution"] = [["git log --oneline", "git tag v1.0 HEAD~1"], ["git push origin v1.0"]]
	return _riddle(d, 2, ["v1.0 IN THE RIGHT PLACE", "THE BANNER FLIES"],
		{"tagat:v1.0:the stable spell": "tag the commit before HEAD: git tag v1.0 HEAD~1  (wrong one? git tag -d v1.0)", "rtag:v1.0": "send the tag up: git push origin v1.0"})


## Riddle 4: three gifts on the wild branch, two of them chaos. Take only what main needs.
static func _council_of_three() -> Dictionary:
	var d := _chain(36, "THE COUNCIL OF THREE", "TAKE THE FIX AND THE LANTERN ONLY", "pick commits by hand",
		[["cherry", "file:main:lantern.md"], ["on:main", "nofile:main:wild.md"]],
		{"initialized": true, "history": [SHIPPED, {"msg": "a low bridge", "files": {"bridge.md": "height = 1\n"}},
			{"branch": "wild", "from": "main", "msg": "wild magic", "files": {"wild.md": "chaos!\n"}},
			{"branch": "wild", "msg": "fix the bridge height", "files": {"bridge.md": "height = 4\n"}},
			{"branch": "wild", "msg": "hang a lantern", "files": {"lantern.md": "light = true\n"}},
			{"branch": "wild", "msg": "more wild magic", "files": {"wild.md": "chaos! chaos!\n"}}]},
		{"cherry": 0, "cherry-pick": 0, "file": 0, "log": 0, "on": 1, "nofile": 1, "switch": 1},
		["git", "log", "--oneline", "--all", "cherry-pick", "wild~1", "wild~2", "show"],
		{"bridge.md": Vector2(120, 224)}, [Pal.RED, Pal.TEAL], "COUNCIL HALL")
	d["solution"] = [["git log --oneline --all", "git cherry-pick wild~2", "git cherry-pick wild~1"], ["git status"]]
	return _riddle(d, 2, ["TWO GIFTS TAKEN", "NO CHAOS"],
		{"cherry": "copy the bridge fix: git cherry-pick wild~2", "file:main:lantern.md": "now the lantern: git cherry-pick wild~1",
			"on:main": "stay on main: git switch main", "nofile:main:wild.md": "main must not hold wild.md. Undo what brought it (git reset --hard HEAD~1 if it was the last pick)"})


## Riddle 5: a secret key slipped into a page that never left this computer. Unwrite the page
## (it isn't in the Library, so that's allowed), hide the key, and seal the spell again.
static func _leaked_key() -> Dictionary:
	var d := _chain(37, "THE LEAKED KEY", "NO KEY ANYWHERE IN HISTORY", "unwrite an unpushed commit",
		[["neverfile:main:.env", "file:main:shield-spell.md"], ["ignore", "synced:main"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED],
			"local": [{"msg": "a spell and its key", "files": {"shield-spell.md": "power = 7\n", ".env": "DRAGON_KEY=hunter2\n"}}]},
		{"neverfile": 0, "file": 0, "reset": 0, "add": 0, "commit": 0, "log": 0, "ignore": 1, "synced": 1, "push": 1},
		["git", "log", "--oneline", "reset", "HEAD~1", "echo", "\".env\"", ">", ".gitignore", "add", ".", "commit", "-m", "\"msg\"", "push"],
		{"shield-spell.md": Vector2(80, 224), ".env": Vector2(130, 224)}, [Pal.RED, Pal.GOLD], "SAFE VAULT")
	d["solution"] = [["git log --oneline", "git reset HEAD~1", "echo \".env\" > .gitignore", "git add .", "git commit -m \"the spell\""], ["git push"]]
	return _riddle(d, 5, ["KEY GONE FROM HISTORY", "SAFE IN THE LIBRARY"],
		{"neverfile:main:.env": "that commit isn't pushed, so unwrite it and keep the files: git reset HEAD~1. Then echo \".env\" > .gitignore, git add ., git commit -m \"the spell\"",
			"file:main:shield-spell.md": "seal shield-spell.md again without the key: echo \".env\" > .gitignore, git add ., git commit -m \"the spell\"",
			"ignore": "make sure .gitignore lists .env: echo \".env\" > .gitignore", "synced:main": "send it up: git push"})


## Riddle 6: you and Sam both wrote a page since you last met. Bring both stories together.
static func _crossed_paths() -> Dictionary:
	var d := _chain(38, "CROSSED PATHS", "BOTH PAGES, IN THE LIBRARY", "diverged branches",
		[["file:main:sams-map.md", "file:main:lantern.md"], ["synced:main"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED],
			"local": [{"msg": "hang a lantern", "files": {"lantern.md": "light = true\n"}}],
			"remote_ahead": [{"msg": "Sam draws a map", "files": {"sams-map.md": "x = 3\n"}}]},
		{"file": 0, "pull": 0, "fetch": 0, "merge": 0, "log": 0, "synced": 1, "push": 1},
		["git", "pull", "push", "status", "log", "--oneline"],
		{"lantern.md": Vector2(100, 224)}, [Pal.TEAL, Pal.PURPLE], "MEETING HALL")
	d["solution"] = [["git pull"], ["git push"]]
	return _riddle(d, 2, ["TWO TALES, ONE BOOK", "THE LIBRARY AGREES"],
		{"file:main:sams-map.md": "Sam's page is only in the Library. Bring it down and join it to yours: git pull", "file:main:lantern.md": "git pull keeps your lantern too",
			"synced:main": "now the Library can take yours: git push"})


## Riddle 7: one page is half written. Seal only the finished one and send it, leaving the draft.
static func _half_page() -> Dictionary:
	var d := _chain(39, "THE HALF-WRITTEN PAGE", "SEND THE FIX, KEEP THE DRAFT", "stage only what's ready",
		[["file:main:fix.md", "dirty:notes.md"], ["synced:main"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED.merged({"files": {"README.md": GitRepo.DEFAULT_FILES["README.md"], "map.md": GitRepo.DEFAULT_FILES["map.md"], "notes.md": "- ideas\n"}}, true)],
			"after": {"notes.md": "- ideas\n- half a thought about drag", "fix.md": "bridge = 4\n"}},
		{"file": 0, "dirty": 0, "add": 0, "commit": 0, "restore": 0, "synced": 1, "push": 1},
		["git", "status", "add", "fix.md", "commit", "-m", "\"msg\"", "push", "diff"],
		{"notes.md": Vector2(80, 224), "fix.md": Vector2(130, 224)}, [Pal.GREEN, Pal.PURPLE], "SCRIBE'S DESK")
	d["solution"] = [["git status", "git add fix.md", "git commit -m \"fix the bridge\""], ["git push"]]
	return _riddle(d, 3, ["ONLY THE FIX", "SENT"],
		{"file:main:fix.md": "stage just the one file: git add fix.md, then git commit -m \"fix the bridge\"", "dirty:notes.md": "notes.md must stay unsealed. Don't add it (if you did: git restore --staged notes.md before committing)",
			"synced:main": "git push"})


## Riddle 8: the realm burns. Bring back the last good version, then fix forward and ship v2.1.
static func _broken_realm() -> Dictionary:
	var d := _chain(40, "THE BROKEN REALM", "SAVE THE REALM, THEN SHIP v2.1", "rollback, revert, release",
		[["rollback"], ["uncursed:main", "synced:main"], ["tagtip:v2.1", "rtag:v2.1"], ["live:v2.1"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED.merged({"tag": "v1.0"}),
			{"msg": "the great spell", "files": {"shield-spell.md": "power = CURSE\n"}, "tag": "v2.0", "deployed": true}]},
		{"rollback": 0, "gh": 0, "release": 3, "workflow": 0, "uncursed": 1, "revert": 1, "synced": 1, "push": 1, "log": 1, "tagtip": 2, "tag": 2, "rtag": 2, "live": 3},
		["git", "gh", "workflow", "run", "deploy", "-f", "version=v1.0", "revert", "HEAD", "push", "tag", "v2.1", "origin", "release", "create", "version=v2.1"],
		{"shield-spell.md": Vector2(120, 224)}, [Pal.GREEN, Pal.RED, Pal.GOLD, Pal.SKY_BLUE], "THE REALM")
	d["solution"] = [["gh workflow run deploy -f version=v1.0"], ["git revert HEAD", "git push"], ["git tag v2.1", "git push origin v2.1"], ["gh release create v2.1", "gh workflow run deploy -f version=v2.1"]]
	return _riddle(d, 7, ["THE REALM BREATHES", "CURSE UNWRITTEN", "v2.1 RAISED", "v2.1 LIVE"],
		{"rollback": "put the last good version back live: gh workflow run deploy -f version=v1.0", "uncursed:main": "undo the cursed page with a new one: git revert HEAD",
			"synced:main": "git push", "tagtip:v2.1": "git tag v2.1", "rtag:v2.1": "git push origin v2.1",
			"live:v2.1": "gh release create v2.1, then gh workflow run deploy -f version=v2.1"})


## Academy levels keep the narrator and the open sky; gh commands work from any post.
static func _academy(d: Dictionary, labels: Array, hints: Dictionary) -> Dictionary:
	d["academy"] = true
	d["hint_cmds"] = hints
	d["win_title"] = "THE REALM IS LIVE!"
	for i in labels.size():
		if i < d.pieces.size():
			d.pieces[i]["label"] = labels[i]
	return d


const BRIDGE_V11 := {"msg": "the sky bridge", "files": {"bridge.md": "height = 4\n"}, "tag": "v1.1"}


## Academy 1: production is protected. Prove a version on staging, then promote it.
static func _proving_grounds() -> Dictionary:
	var d := _chain(41, "THE PROVING GROUNDS", "v1.1: STAGING, THEN PRODUCTION", "staging before production",
		[["staged:v1.1"], ["live:v1.1"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "gate_staging": true,
			"history": [SHIPPED.merged({"tag": "v1.0", "deployed": true}), BRIDGE_V11]},
		{"staged": 0, "live": 1},
		["gh", "workflow", "run", "deploy", "-f", "version=v1.1", "env=staging", "env=production", "release", "list"],
		{"bridge.md": Vector2(120, 224)}, [Pal.TEAL, Pal.GREEN], "THE REALM")
	d["solution"] = [["gh workflow run deploy -f version=v1.1 -f env=staging"], ["gh workflow run deploy -f version=v1.1 -f env=production"]]
	return _academy(d, ["v1.1 ON STAGING", "v1.1 IN PRODUCTION"],
		{"staged:v1.1": "try it in the test realm first: gh workflow run deploy -f version=v1.1 -f env=staging",
			"live:v1.1": "now promote it: gh workflow run deploy -f version=v1.1 -f env=production"})


## Academy 2: the new version is cursed. Staging catches it; fix forward and ship v1.2.
static func _caught_in_staging() -> Dictionary:
	var d := _chain(42, "CAUGHT IN STAGING", "SHIP A HEALTHY v1.2", "staging catches bugs",
		[["tried:v1.1"], ["uncursed:main", "synced:main"], ["rtag:v1.2", "released:v1.2"], ["staged:v1.2", "live:v1.2"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "gate_staging": true,
			"history": [SHIPPED.merged({"tag": "v1.0", "deployed": true}), {"msg": "a risky spell", "files": {"shield-spell.md": "power = CURSE\n"}, "tag": "v1.1"}]},
		{"tried": 0, "uncursed": 1, "revert": 1, "synced": 1, "push": 1, "rtag": 2, "tag": 2, "released": 2, "release": 2, "staged": 3, "live": 3},
		["git", "gh", "workflow", "run", "deploy", "-f", "version=v1.1", "env=staging", "revert", "HEAD", "push", "tag", "v1.2", "origin", "release", "create", "version=v1.2", "env=production"],
		{"shield-spell.md": Vector2(120, 224)}, [Pal.RED, Pal.ORANGE, Pal.GOLD, Pal.GREEN], "THE REALM")
	d["solution"] = [["gh workflow run deploy -f version=v1.1 -f env=staging"], ["git revert HEAD", "git push"], ["git tag v1.2", "git push origin v1.2", "gh release create v1.2"],
		["gh workflow run deploy -f version=v1.2 -f env=staging", "gh workflow run deploy -f version=v1.2 -f env=production"]]
	return _academy(d, ["STAGING CAUGHT IT", "CURSE UNWRITTEN", "v1.2 RELEASED", "v1.2 LIVE"],
		{"tried:v1.1": "test v1.1 in the test realm: gh workflow run deploy -f version=v1.1 -f env=staging", "uncursed:main": "undo the risky spell: git revert HEAD",
			"synced:main": "git push", "rtag:v1.2": "git tag v1.2, then git push origin v1.2", "released:v1.2": "gh release create v1.2",
			"staged:v1.2": "gh workflow run deploy -f version=v1.2 -f env=staging", "live:v1.2": "gh workflow run deploy -f version=v1.2 -f env=production"})


## Academy 3: the deploy needs a key. Keys live in GitHub's secrets, never in the journal.
static func _dragons_key() -> Dictionary:
	var d := _chain(43, "THE DRAGON'S KEY", "DEPLOY v1.1 WITH ITS SECRET KEY", "repository secrets",
		[["secret:DRAGON_KEY"], ["live:v1.1"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "needs_secret": "DRAGON_KEY",
			"history": [SHIPPED.merged({"tag": "v1.0", "deployed": true}), BRIDGE_V11]},
		{"secret": 0, "live": 1},
		["gh", "secret", "set", "DRAGON_KEY", "list", "workflow", "run", "deploy", "-f", "version=v1.1"],
		{"bridge.md": Vector2(120, 224)}, [Pal.GOLD, Pal.GREEN], "THE REALM")
	d["solution"] = [["gh secret set DRAGON_KEY"], ["gh workflow run deploy -f version=v1.1"]]
	return _academy(d, ["KEY IN THE VAULT", "v1.1 LIVE"],
		{"secret:DRAGON_KEY": "store the key on GitHub: gh secret set DRAGON_KEY", "live:v1.1": "gh workflow run deploy -f version=v1.1"})


## Academy 4: the grand opening. Everything at once: version, release, key, staging, production.
static func _grand_opening() -> Dictionary:
	var d := _chain(44, "THE GRAND OPENING", "OPEN THE REALM WITH v2.0", "the whole deploy",
		[["rtag:v2.0"], ["released:v2.0", "secret:DRAGON_KEY"], ["staged:v2.0"], ["live:v2.0"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "gate_staging": true, "needs_secret": "DRAGON_KEY",
			"history": [SHIPPED.merged({"tag": "v1.0", "deployed": true}), {"msg": "the great hall", "files": {"hall.md": "doors = open\n"}}]},
		{"rtag": 0, "tag": 0, "push": 0, "released": 1, "release": 1, "secret": 1, "staged": 2, "live": 3},
		["git", "gh", "tag", "v2.0", "push", "origin", "release", "create", "secret", "set", "DRAGON_KEY", "workflow", "run", "deploy", "-f", "version=v2.0", "env=staging", "env=production"],
		{"hall.md": Vector2(120, 224)}, [Pal.GOLD, Pal.LILAC, Pal.TEAL, Pal.GREEN], "GRAND HALL")
	d["solution"] = [["git tag v2.0", "git push origin v2.0"], ["gh release create v2.0", "gh secret set DRAGON_KEY"],
		["gh workflow run deploy -f version=v2.0 -f env=staging"], ["gh workflow run deploy -f version=v2.0 -f env=production"]]
	return _academy(d, ["v2.0 RAISED", "HERALDED, KEY SET", "PROVEN ON STAGING", "THE REALM OPENS"],
		{"rtag:v2.0": "git tag v2.0, then git push origin v2.0", "released:v2.0": "gh release create v2.0", "secret:DRAGON_KEY": "gh secret set DRAGON_KEY",
			"staged:v2.0": "gh workflow run deploy -f version=v2.0 -f env=staging", "live:v2.0": "gh workflow run deploy -f version=v2.0 -f env=production"})


static func _island(x: float, y: float, w: float) -> Rect2:
	return Rect2(x, y, w, BOTTOM - y)


## Level 1: everything stays on this computer.
static func _first_commit() -> Dictionary:
	return {
		"id": 1, "name": "FIRST COMMIT", "goal": "SAVE YOUR FIRST COMMIT", "brief": "init, add, commit",
		"world_w": 816.0, "start": Vector2(40, 224), "github": false,
		"islands": [_island(0, 224, 176), _island(272, 208, 64), _island(432, 144, 64), _island(640, 144, 176)],
		"docs": {"README.md": Vector2(92, 224), "map.md": Vector2(148, 224)},
		"pieces": [
			{"id": "init", "on": "init", "rects": [Rect2(176, 224, 96, 8)], "color": Pal.GREEN, "style": "bridge", "label": "git init"},
			{"id": "README.md", "on": "add:README.md", "rects": [Rect2(336, 192, 24, 8), Rect2(360, 176, 24, 8)], "color": Pal.YELLOW, "style": "steps", "label": "README.md"},
			{"id": "map.md", "on": "add:map.md", "rects": [Rect2(384, 160, 24, 8), Rect2(408, 144, 24, 8)], "color": Pal.YELLOW, "style": "steps", "label": "map.md"},
		],
		"movers": [
			{"id": "raft", "on": "commit", "a": Vector2(496, 144), "b": Vector2(584, 144), "size": Vector2(56, 12), "color": Pal.ORANGE, "kind": "raft", "speed": 40.0, "wait": 0.8, "label": "git commit"},
		],
		"stations": {"init": 0, "add": 1, "commit": 2},
		"steps": ["init", "add", "commit"],
		"goal_island": 3, "goal_x": 760.0, "goal_kind": "vault",
		"repo_chain": Vector2(668, 170),
		"blocked": {
			"remote": "hint: no GitHub in this chapter. Everything stays on your computer for now.",
			"push": "hint: no GitHub in this chapter. Pushing comes in chapter 2.",
			"clone": "hint: no GitHub in this chapter. Start a repository here with git init.",
		}.merged(NO_BRANCHES),
		"welcome": [
			["A GIT STORY  -  Chapter 1: First Commit", "title"],
			["", "out"],
			["Your folder ~/hello-world has two loose pages: README.md and map.md.", "out"],
			["Goal: save them in a commit, a snapshot git keeps for you.", "out"],
			["Stand by the >_ post at the edge of each gap: the right command", "out"],
			["there builds the next piece. Type help for commands, hint if stuck.", "hint"],
		],
	}


## Level 2: the local repo exists and has a commit; connect it to GitHub and push.
static func _first_push() -> Dictionary:
	return {
		"id": 2, "name": "FIRST PUSH", "goal": "PUSH TO GITHUB", "brief": "remote, push",
		"world_w": 592.0, "start": Vector2(40, 224), "github": true,
		"islands": [_island(0, 224, 176), _island(288, 208, 64)],
		"docs": {"README.md": Vector2(92, 224), "map.md": Vector2(148, 224)},
		"setup": {"initialized": true, "history": [FIRST]},
		"pieces": [
			{"id": "remote", "on": "remote", "rects": [Rect2(176, 224, 112, 8)], "color": Pal.SKY_BLUE, "style": "cable", "label": "git remote add"},
		],
		"movers": [
			{"id": "lift", "on": "push", "a": Vector2(352, 208), "b": Vector2(352, 80), "size": Vector2(48, 8), "color": Pal.PURPLE, "kind": "lift", "speed": 40.0, "wait": 1.0, "label": "git push"},
		],
		"cloud": Rect2(400, 80, 192, 12),
		"url_sign": Vector2(60, 118),
		"stations": {"remote": 0, "push": 1},
		"steps": ["remote", "push"],
		"goal_island": -1, "goal_x": 520.0, "goal_kind": "cloud",
		"repo_chain": Vector2(320, 234),
		"blocked": {
			"clone": "hint: your repository is already here. Connect it to GitHub with git remote add.",
		}.merged(NO_BRANCHES),
		"welcome": [
			["A GIT STORY  -  Chapter 2: First Push", "title"],
			["", "out"],
			["~/hello-world is a git repository with one commit.", "out"],
			["On GitHub you made an empty repository. Its address is:", "out"],
			["    " + URL, "ok"],
			["Goal: tell git where GitHub is, then push your commit up.", "out"],
			["Type help for commands, hint if stuck.", "hint"],
		],
	}


## Level 3: the local journal is gone: clone it back from GitHub, then add, commit and push the new map.
static func _clone_it() -> Dictionary:
	return {
		"id": 3, "name": "CLONE IT", "goal": "PUSH FROM A CLONE", "brief": "clone, add, commit, push",
		"world_w": 1136.0, "start": Vector2(40, 224), "github": true,
		"islands": [_island(0, 224, 176), _island(272, 208, 48), _island(432, 208, 64), _island(592, 144, 64), _island(832, 144, 64)],
		"docs": {"README.md": Vector2(92, 224), "map.md": Vector2(148, 224)},
		# The fog took the folder; the Library still has chapter 2's journal. Cloning brings it back, and the
		# shortcut you drew this morning is the one change on top.
		"setup": {"on_github": [FIRST], "after_clone": {"map.md": GitRepo.DEFAULT_FILES["map.md"] + "Shortcut: over the low hill.\n"}},
		"pieces": [
			{"id": "clone_a", "on": "clone", "rects": [Rect2(176, 224, 96, 8)], "color": Pal.ICE, "style": "bridge", "label": "git clone"},
			{"id": "clone_b", "on": "clone", "rects": [Rect2(320, 208, 112, 8)], "color": Pal.ICE, "style": "cable", "label": ""},
			{"id": "map.md", "on": "add:map.md", "rects": [Rect2(496, 192, 24, 8), Rect2(520, 176, 24, 8), Rect2(544, 160, 24, 8), Rect2(568, 144, 24, 8)], "color": Pal.YELLOW, "style": "steps", "label": "map.md"},
		],
		"movers": [
			{"id": "raft", "on": "commit", "a": Vector2(656, 144), "b": Vector2(776, 144), "size": Vector2(56, 12), "color": Pal.ORANGE, "kind": "raft", "speed": 46.0, "wait": 0.8, "label": "git commit"},
			{"id": "lift", "on": "push", "a": Vector2(896, 144), "b": Vector2(896, 64), "size": Vector2(48, 8), "color": Pal.PURPLE, "kind": "lift", "speed": 34.0, "wait": 1.0, "label": "git push"},
		],
		"cloud": Rect2(944, 64, 192, 12),
		"url_sign": Vector2(60, 118),
		"stations": {"clone": 0, "add": 2, "commit": 3, "push": 4},
		"steps": ["clone", "add", "commit", "push"],
		"goal_island": -1, "goal_x": 1060.0, "goal_kind": "cloud",
		"repo_chain": Vector2(864, 170),
		"blocked": {
			"init": "hint: this chapter starts from GitHub. Copy the repo down with git clone <url>.",
		}.merged(NO_BRANCHES),
		"welcome": [
			["A GIT STORY  -  Chapter 3: Clone It", "title"],
			["", "out"],
			["Your folder is gone, but GitHub still has your repository:", "out"],
			["    " + URL, "ok"],
			["git clone brings it all back, with the remote already set up.", "out"],
			["Then add, commit and push your new map.md.", "out"],
			["Type help for commands, hint if stuck.", "hint"],
		],
	}


## Level 4: a side quest. The branch is a path that splits up toward the cliffs (solid only while
## you're on a branch); Mira hands you leap-spell.md at the shrine, you commit it, step back onto main,
## and merging drops a path down past the cliff to the road home.
static func _branch_out() -> Dictionary:
	return {
		"id": 4, "name": "SIDE QUEST", "goal": "QUEST ON A BRANCH, MERGE HOME", "brief": "branch, switch, merge",
		"win_title": "SIDE QUEST MERGED!",
		"world_w": 880.0, "start": Vector2(40, 224), "github": false, "sticky": true,
		"islands": [_island(0, 224, 176), _island(272, 144, 128), _island(464, 112, 80), _island(656, 224, 224)],
		"docs": {"README.md": Vector2(70, 224), "map.md": Vector2(128, 224), "leap-spell.md": Vector2(336, 144)},
		"setup": {"initialized": true, "history": [FIRST], "after": {"leap-spell.md": "leap = 2\n"}},
		"pieces": [
			{"id": "branch", "on": "branch", "while": {"head_not": "main"}, "rects": [Rect2(176, 208, 24, 8), Rect2(200, 192, 24, 8), Rect2(224, 176, 24, 8), Rect2(248, 160, 24, 8)], "color": Pal.TEAL, "style": "steps", "label": "side quest", "layer": "the side quest path"},
			{"id": "leap-spell.md", "on": "commit", "while": {"head_not": "main"}, "rects": [Rect2(400, 136, 24, 8), Rect2(424, 128, 24, 8), Rect2(448, 120, 16, 8)], "color": Pal.ORANGE, "style": "steps", "label": "git commit"},
			{"id": "merge", "while": {"head": "main", "file": "leap-spell.md"}, "rects": [Rect2(544, 128, 24, 8), Rect2(568, 144, 24, 8), Rect2(592, 160, 24, 8), Rect2(616, 176, 24, 8), Rect2(640, 192, 16, 8)], "color": Pal.BLUE, "style": "steps", "label": "past the cliff", "layer": "where the quest is merged"},
		],
		"movers": [],
		"stations": {"branch": 0, "switch": 0, "checkout": 0, "add": 1, "commit": 1, "return": 2, "merge": 2, "merge_side": 2},
		"steps": ["branch", "switch", "add", "commit", "return", "merge_side"],
		"commit_off": "main",
		"goal_island": 3, "goal_x": 776.0, "goal_kind": "vault", "vault_label": "ROAD HOME",
		# Both follow you up to the shrine; then Sam goes back down and calls you from the main road
		# (the steps in the 4th field), and rejoins once the branch is merged.
		"friends": [["MIRA", 26.0, ""], ["SAM", 150.0, "", ["return", "merge_side"]]],
		"signs": [[Vector2(132, 224), "SHRINE PATH"], [Vector2(672, 224), "MAIN ROAD"]],
		"main_road": [176.0, 656.0, 224.0],
		"repo_chain": Vector2(668, 100),
		"branch_board": Vector2(8, 100),
		"chips": ["git", "branch", "switch", "-c", "quest", "main", "add", "commit", "merge", "-m", "leap-spell.md", "\"msg\"", "status", "log", "hint"],
		"blocked": {
			"remote": "hint: no Sky Library in this chapter. Everything stays in your journal.",
			"push": "hint: no Sky Library in this chapter. Everything stays in your journal.",
			"clone": "hint: your journal is already here.",
		},
		"welcome": [
			["A GIT STORY  -  Chapter 4: A Side Quest", "title"],
			["", "out"],
			["Mira's spell might not work, so it gets a branch of its own.", "out"],
			["Goal: commit leap-spell.md on a branch, then merge it into main.", "out"],
		],
	}


## Level 5: two branches each built half the way. Merge both into main to have the ladder and the
## bridge at once.
static func _merge() -> Dictionary:
	return {
		"id": 5, "name": "MERGE", "goal": "LADDER + BRIDGE ON MAIN", "brief": "bring branches together",
		"win_title": "BRANCHES MERGED!",
		"world_w": 720.0, "start": Vector2(40, 224), "github": false,
		"islands": [_island(0, 224, 208), _island(320, 128, 64), _island(544, 128, 176)],
		"docs": {"ladder.md": Vector2(108, 224), "bridge.md": Vector2(176, 224)},
		"setup": {"initialized": true, "history": [
			FIRST,
			{"branch": "ladder", "from": "main", "msg": "add a ladder", "files": {"ladder.md": "rungs = 5\n"}},
			{"branch": "bridge", "from": "main", "msg": "add a bridge", "files": {"bridge.md": "planks = 16\n"}},
		]},
		"pieces": [
			{"id": "ladder", "while": {"file": "ladder.md"}, "rects": [Rect2(208, 208, 24, 8), Rect2(232, 192, 24, 8), Rect2(256, 176, 24, 8), Rect2(280, 160, 24, 8), Rect2(304, 144, 16, 8)], "color": Pal.GOLD, "style": "steps", "label": "ladder.md", "layer": "ladder.md"},
			{"id": "bridge", "while": {"file": "bridge.md"}, "rects": [Rect2(384, 128, 160, 8)], "color": Pal.SKY_BLUE, "style": "bridge", "label": "bridge.md", "layer": "bridge.md"},
		],
		"movers": [],
		"stations": {"merge": 0, "switch": 0, "checkout": 0},
		"steps": ["merge:ladder", "merge:bridge"],
		"goal_island": 2, "goal_x": 610.0, "goal_kind": "vault", "vault_label": "RELEASE",
		# Each waits by their own work until their branch is merged into main, then follows you.
		"friends": [["MIRA", 136.0, "ladder"], ["SAM", 198.0, "bridge"]],
		"repo_chain": Vector2(200, 60),
		"branch_board": Vector2(8, 100),
		"chips": ["git", "merge", "ladder", "bridge", "switch", "main", "branch", "log", "--oneline", "status", "hint"],
		"blocked": {
			"remote": "hint: no GitHub in this chapter.",
			"push": "hint: no GitHub in this chapter.",
			"clone": "hint: your repository is already here.",
		},
		"welcome": [
			["A GIT STORY  -  Chapter 5: Merge", "title"],
			["", "out"],
			["Mira's ladder is on the branch 'ladder', Sam's bridge on 'bridge'.", "out"],
			["You only see a branch's work while you're on it. Try git switch ladder.", "out"],
			["Goal: bring both into main, so the ladder and the bridge are there together.", "out"],
			["git merge <branch> brings a branch into the one you're on.", "hint"],
		],
	}


## Level 6: main lowered the bridge while a branch raised it. Merging stops on a conflict; pick
## the side that reaches the goal, mark it fixed, and commit the merge.
static func _conflict() -> Dictionary:
	return {
		"id": 6, "name": "CONFLICT", "goal": "FIX THE MERGE CONFLICT", "brief": "fix a clash",
		"win_title": "CONFLICT FIXED!",
		"world_w": 528.0, "start": Vector2(40, 176), "github": false,
		"islands": [_island(0, 176, 176), _island(352, 176, 176)],
		"docs": {"bridge.md": Vector2(120, 176)},
		"setup": {"initialized": true, "history": [
			{"msg": "add the bridge", "files": {"README.md": GitRepo.DEFAULT_FILES["README.md"], "bridge.md": "height = 2\n"}},
			{"branch": "raise-bridge", "from": "main", "msg": "raise the bridge", "files": {"bridge.md": "height = 4\n"}},
			{"branch": "main", "msg": "lower the bridge", "files": {"bridge.md": "height = 1\n"}},
		]},
		"pieces": [],
		"movers": [],
		"file_bridges": [{"file": "bridge.md", "x": 176.0, "w": 176.0, "y0": 256.0, "dy": 20.0, "target": 4}],
		"merge_branch": "raise-bridge",
		"stations": {"merge": 0, "checkout": 0, "restore": 0, "add": 0, "commit": 0},
		"steps": ["conflict", "fix", "mark", "commit_merge"],
		"goal_island": 1, "goal_x": 420.0, "goal_kind": "vault", "vault_label": "MAIN",
		"repo_chain": Vector2(20, 60),
		"branch_board": Vector2(60, 60),
		"chips": ["git", "merge", "raise-bridge", "cat", "bridge.md", "checkout", "--ours", "--theirs", "add", "commit", "status", "--abort", "hint"],
		"blocked": {
			"remote": "hint: no GitHub in this chapter.",
			"push": "hint: no GitHub in this chapter.",
			"clone": "hint: your repository is already here.",
		},
		"welcome": [
			["A GIT STORY  -  Chapter 6: Conflict", "title"],
			["", "out"],
			["bridge.md sets the bridge's height. On main, Sam lowered it to 1;", "out"],
			["on the branch 'raise-bridge', Mira raised it to 4.", "out"],
			["Goal: merge raise-bridge into main and keep the height that reaches the far side.", "out"],
			["When git can't choose, it's a conflict: you pick. cat bridge.md shows both.", "hint"],
		],
	}


## Level 7: main on GitHub is protected, so the fix goes in through a pull request.
static func _pull_request() -> Dictionary:
	return {
		"id": 7, "name": "PULL REQUEST", "goal": "MERGE A PULL REQUEST", "brief": "branch, push, PR",
		"win_title": "PULL REQUEST MERGED!",
		"world_w": 1128.0, "start": Vector2(40, 224), "github": true,
		"islands": [_island(0, 224, 176), _island(272, 208, 64), _island(432, 176, 64), _island(592, 176, 64)],
		"docs": {"README.md": Vector2(92, 224), "map.md": Vector2(148, 224)},
		"setup": {"initialized": true, "remote": true, "pushed": ["main"], "protected": ["main"],
			"history": [{"msg": "first commit", "files": {"README.md": GitRepo.DEFAULT_FILES["README.md"], "map.md": "# The way home\nFollow the road. Turn left at the river.\n"}}],
			"after": {"map.md": GitRepo.DEFAULT_FILES["map.md"]}},
		"pieces": [
			{"id": "branch", "on": "branch", "while": {"head_not": "main"}, "rects": [Rect2(176, 224, 96, 8)], "color": Pal.TEAL, "style": "bridge", "label": "your branch", "layer": "on a branch only"},
			{"id": "map.md", "on": "add:map.md", "rects": [Rect2(336, 192, 24, 8), Rect2(360, 176, 72, 8)], "color": Pal.YELLOW, "style": "steps", "label": "map.md"},
			{"id": "pr", "on": "pr_merge", "rects": [Rect2(832, 64, 96, 8)], "color": Pal.PURPLE, "style": "cable", "label": "PR merged", "pr_ghost": true},
		],
		"movers": [
			{"id": "raft", "on": "commit", "a": Vector2(496, 176), "b": Vector2(536, 176), "size": Vector2(56, 12), "color": Pal.ORANGE, "kind": "raft", "speed": 34.0, "wait": 0.8, "label": "git commit"},
			{"id": "lift", "on": "push", "a": Vector2(656, 176), "b": Vector2(656, 64), "size": Vector2(48, 8), "color": Pal.PURPLE, "kind": "lift", "speed": 40.0, "wait": 1.0, "label": "git push"},
		],
		"branch_clouds": [Rect2(704, 64, 128, 12)],
		"cloud": Rect2(928, 64, 192, 12),
		"url_sign": Vector2(60, 118),
		"stations": {"switch": 0, "branch": 0, "checkout": 0, "add": 1, "commit": 2, "push": 3, "gh": 4, "pr": 4, "pr_merge": 4},
		"steps": ["switch", "add", "commit", "push", "pr", "pr_merge"],
		"commit_off": "main",
		"goal_island": -1, "goal_x": 1060.0, "goal_kind": "cloud",
		"repo_chain": Vector2(620, 202),
		"chips": ["git", "gh", "pr", "create", "merge", "switch", "-c", "fix", "add", ".", "commit", "-m", "\"msg\"", "push", "-u", "origin", "status", "hint"],
		"blocked": {
			"clone": "hint: your clone is already here.",
			"init": "hint: your clone is already here.",
		},
		"welcome": [
			["A GIT STORY  -  Chapter 7: Pull Request", "title"],
			["", "out"],
			["You fixed a mistake in map.md (git diff shows it). Your team's main on", "out"],
			["GitHub is protected: nobody pushes to it directly.", "out"],
			["Goal: commit the fix on a branch, push the branch, open a pull request,", "out"],
			["and merge it once it's approved. gh is GitHub's command line tool.", "hint"],
		],
	}


const NO_GITHUB := {
	"remote": "hint: no GitHub in this chapter.",
	"push": "hint: no GitHub in this chapter.",
	"clone": "hint: your repository is already here.",
	"pull": "hint: no GitHub in this chapter.",
}


## Level 8: two mistakes not saved yet: a bad edit on disk, and a secret staged by accident.
static func _undo() -> Dictionary:
	return {
		"id": 8, "name": "UNDO", "goal": "UNDO TWO MISTAKES", "brief": "restore, unstage",
		"win_title": "MISTAKES UNDONE!",
		"world_w": 512.0, "start": Vector2(40, 176), "github": false,
		"islands": [_island(0, 176, 176), _island(336, 176, 176)],
		"docs": {"bridge.md": Vector2(76, 176), "vault-key.txt": Vector2(146, 176)},
		"setup": {"initialized": true, "history": [{"msg": "add the bridge", "files": {"README.md": GitRepo.DEFAULT_FILES["README.md"], "bridge.md": "height = 4\n"}}],
			"after": {"bridge.md": "height = 0  // trying something\n", "vault-key.txt": "key = hunter2\n"}, "staged": ["vault-key.txt"]},
		"pieces": [
			{"id": "wall", "while": {"staged": "vault-key.txt"}, "rects": [Rect2(350, 96, 16, 80)], "color": Pal.RED, "style": "bridge", "label": "", "layer": "safe"},
		],
		"movers": [],
		"file_bridges": [{"file": "bridge.md", "x": 176.0, "w": 160.0, "y0": 256.0, "dy": 20.0, "target": 4, "source": "working"}],
		"secrets": ["vault-key.txt"],
		"stations": {"restore": 0, "reset": 0, "checkout": 0},
		"steps": ["unstage", "restore"],
		"goal_island": 1, "goal_x": 430.0, "goal_kind": "vault", "vault_label": "MAIN",
		"repo_chain": Vector2(20, 60),
		"chips": ["git", "status", "restore", "--staged", "vault-key.txt", "bridge.md", "diff", "cat", "hint"],
		"blocked": NO_GITHUB.merged({
			"commit": "hint: no commit needed here: just undo the two mistakes (see git status).",
		}),
		"welcome": [
			["A GIT STORY  -  Chapter 8: Undo", "title"],
			["", "out"],
			["You were trying things in bridge.md and broke the bridge.", "out"],
			["And you staged vault-key.txt by accident. A key must never get committed!", "out"],
			["Goal: throw away the bridge.md edit and unstage vault-key.txt.", "out"],
			["git status tells you how to undo each one.", "hint"],
		],
	}


## Level 9: a bad commit is already on GitHub. Undo it with a new commit (revert), then push.
static func _rollback() -> Dictionary:
	return {
		"id": 9, "name": "ROLLBACK", "goal": "ROLL BACK A PUSHED COMMIT", "brief": "revert, push",
		"win_title": "ROLLED BACK!",
		"world_w": 640.0, "start": Vector2(40, 176), "github": true,
		"islands": [_island(0, 176, 176), _island(336, 176, 64)],
		"docs": {"bridge.md": Vector2(120, 176)},
		"setup": {"initialized": true, "remote": true, "no_force": ["main"], "history": [
			{"msg": "add the bridge", "files": {"README.md": GitRepo.DEFAULT_FILES["README.md"], "bridge.md": "height = 4\n"}},
			{"msg": "make the bridge faster", "files": {"bridge.md": "height = 0  // faster!\n"}},
		], "pushed": ["main"]},
		"pieces": [],
		"movers": [
			{"id": "lift", "on": "push", "a": Vector2(400, 176), "b": Vector2(400, 64), "size": Vector2(48, 8), "color": Pal.PURPLE, "kind": "lift", "speed": 40.0, "wait": 1.0, "label": "git push"},
		],
		"file_bridges": [{"file": "bridge.md", "x": 176.0, "w": 160.0, "y0": 256.0, "dy": 20.0, "target": 4}],
		"cloud": Rect2(448, 64, 192, 12),
		"stations": {"revert": 0, "reset": 0, "push": 1},
		"steps": ["revert", "push"],
		"goal_island": -1, "goal_x": 560.0, "goal_kind": "cloud",
		"repo_chain": Vector2(20, 60),
		"chips": ["git", "log", "--oneline", "revert", "HEAD", "reset", "--hard", "push", "status", "hint"],
		"blocked": {"clone": "hint: your clone is already here.", "init": "hint: your clone is already here."},
		"welcome": [
			["A GIT STORY  -  Chapter 9: Rollback", "title"],
			["", "out"],
			["Last night Mira pushed 'make the bridge faster'. It broke the bridge,", "out"],
			["and the whole team already has that commit.", "out"],
			["Goal: undo it on GitHub without rewriting history that others have.", "out"],
			["git revert makes a new commit that undoes an old one.", "hint"],
		],
	}


## Level 10: two local experiments broke the bridge. They were never pushed: reset them away.
static func _time_travel() -> Dictionary:
	return {
		"id": 10, "name": "TIME TRAVEL", "goal": "GO BACK TWO COMMITS", "brief": "log, reset",
		"win_title": "BACK IN TIME!",
		"world_w": 528.0, "start": Vector2(40, 176), "github": false,
		"islands": [_island(0, 176, 176), _island(352, 176, 176)],
		"docs": {"bridge.md": Vector2(120, 176)},
		"setup": {"initialized": true, "history": [
			{"msg": "add the bridge", "files": {"README.md": GitRepo.DEFAULT_FILES["README.md"], "bridge.md": "height = 4\n"}},
			{"msg": "explore the canyon", "files": {"canyon.md": "a dark path\n", "bridge.md": "height = 2\n"}},
			{"msg": "deeper into the canyon", "files": {"canyon.md": "a dark path\na dead end\n", "bridge.md": "height = 1\n"}},
		]},
		"pieces": [],
		"movers": [],
		"file_bridges": [{"file": "bridge.md", "x": 176.0, "w": 176.0, "y0": 256.0, "dy": 20.0, "target": 4}],
		"stations": {"reset": 0, "revert": 0, "checkout": 0},
		"steps": ["reset"],
		"goal_island": 1, "goal_x": 420.0, "goal_kind": "vault", "vault_label": "MAIN",
		"repo_chain": Vector2(20, 60),
		"chips": ["git", "log", "--oneline", "reset", "--hard", "HEAD~1", "HEAD~2", "status", "hint"],
		"blocked": NO_GITHUB,
		"welcome": [
			["A GIT STORY  -  Chapter 10: Time Travel", "title"],
			["", "out"],
			["Your last two commits explore a dead end, and the bridge got worse.", "out"],
			["You never pushed them, so nobody else has them.", "out"],
			["Goal: move main back to before the canyon.", "out"],
			["git log --oneline lists commits. git reset --hard moves you back.", "hint"],
		],
	}


## Level 11: a teammate pushed first, so your push is rejected. Pull their work, then push.
static func _behind() -> Dictionary:
	return {
		"id": 11, "name": "BEHIND", "goal": "PULL, THEN PUSH", "brief": "pull, push",
		"win_title": "IN SYNC!",
		"world_w": 736.0, "start": Vector2(40, 224), "github": true,
		"islands": [_island(0, 224, 176), _island(272, 224, 64), _island(432, 144, 64)],
		"docs": {"bridge.md": Vector2(96, 224), "ladder.md": Vector2(150, 224)},
		"setup": {"initialized": true, "remote": true, "pushed": ["main"], "history": [FIRST],
			"local": [{"msg": "add a bridge", "files": {"bridge.md": "planks = 9\n"}}],
			"remote_ahead": [{"msg": "add a ladder (mira)", "files": {"ladder.md": "rungs = 4\n"}}]},
		"pieces": [
			{"id": "bridge", "while": {"file": "bridge.md"}, "rects": [Rect2(176, 224, 96, 8)], "color": Pal.SKY_BLUE, "style": "bridge", "label": "bridge.md", "layer": "bridge.md"},
			{"id": "ladder", "while": {"file": "ladder.md"}, "rects": [Rect2(336, 208, 24, 8), Rect2(360, 192, 24, 8), Rect2(384, 176, 24, 8), Rect2(408, 160, 24, 8)], "color": Pal.GOLD, "style": "steps", "label": "ladder.md", "layer": "ladder.md"},
		],
		"movers": [
			{"id": "lift", "on": "push", "a": Vector2(496, 144), "b": Vector2(496, 64), "size": Vector2(48, 8), "color": Pal.PURPLE, "kind": "lift", "speed": 40.0, "wait": 1.0, "label": "git push"},
		],
		"cloud": Rect2(544, 64, 192, 12),
		"stations": {"pull": 1, "merge": 1, "push": 2},
		"steps": ["pull", "push"],
		"goal_island": -1, "goal_x": 650.0, "goal_kind": "cloud",
		"repo_chain": Vector2(20, 60),
		"chips": ["git", "push", "pull", "status", "log", "--oneline", "hint"],
		"blocked": {"clone": "hint: your clone is already here.", "init": "hint: your clone is already here.",
			"reset": "hint: no need to turn back time: your page is good. GitHub just has a newer one: bring it in with git pull."},
		"welcome": [
			["A GIT STORY  -  Chapter 11: Behind", "title"],
			["", "out"],
			["You committed a bridge. Meanwhile Mira pushed a ladder to GitHub.", "out"],
			["Your clone doesn't have her commit yet.", "out"],
			["Goal: get your bridge onto GitHub. (Try git push and see what happens.)", "out"],
			["git pull brings GitHub's new commits down and merges them in.", "hint"],
		],
	}


## Level 12: an unfinished edit blocks switching. Stash it, climb the ladder branch, come back,
## and get the work back.
static func _stash() -> Dictionary:
	return {
		"id": 12, "name": "STASH", "goal": "PARK WORK, COME BACK", "brief": "stash, switch, pop",
		"win_title": "WORK RESTORED!",
		"world_w": 640.0, "start": Vector2(40, 224), "github": false,
		# Up the ladder: Mira's ledge with a >_ post (you switch back to main up there, or the ladder
		# would vanish under you), then on along the ledge to the house.
		"islands": [_island(0, 224, 208), _island(320, 128, 128), _island(448, 128, 192)],
		"docs": {"notes.md": Vector2(110, 224), "ladder.md": Vector2(170, 224)},
		"setup": {"initialized": true, "history": [
			{"msg": "first commit", "files": {"README.md": GitRepo.DEFAULT_FILES["README.md"], "notes.md": "- mend the lantern\n"}},
			{"branch": "ladder", "from": "main", "msg": "add a ladder", "files": {"ladder.md": "rungs = 5\n", "notes.md": "- mend the lantern\n- oil the ladder\n"}},
		], "after": {"notes.md": "- mend the lantern\n- ask the towns ab"}},
		"pieces": [
			{"id": "ladder", "while": {"file": "ladder.md"}, "rects": [Rect2(208, 208, 24, 8), Rect2(232, 192, 24, 8), Rect2(256, 176, 24, 8), Rect2(280, 160, 24, 8), Rect2(304, 144, 16, 8)], "color": Pal.GOLD, "style": "steps", "label": "ladder.md", "layer": "ladder.md"},
		],
		"movers": [],
		"stations": {"stash": 0, "visit": 0, "back": 1, "pop": 1},
		"steps": ["stash", "visit:ladder", "back:main", "pop"],
		"goal_island": 2, "goal_x": 540.0, "goal_kind": "vault", "vault_label": "MAIN",
		# Sam is with you; Mira shouts for help from the top of her ladder and joins you once you reach her.
		"friends": [["SAM", 26.0, ""], ["MIRA", 352.0, "@ladder"]],
		"repo_chain": Vector2(150, 60),
		"branch_board": Vector2(8, 100),
		"chips": ["git", "stash", "pop", "list", "switch", "ladder", "main", "status", "hint"],
		"blocked": NO_GITHUB,
		"welcome": [
			["A GIT STORY  -  Chapter 12: Stash", "title"],
			["", "out"],
			["You're halfway through notes.md, not ready to commit.", "out"],
			["Mira's ladder is on the 'ladder' branch, but git won't switch while", "out"],
			["your edit is in the way. Goal: park the edit, climb, come back to main,", "out"],
			["and get your edit back. git stash parks it; git stash pop brings it back.", "hint"],
		],
	}


# --- Git + AI: the familiar's guild ---------------------------------------------------------------

## Guild levels keep the narrator; the familiar (Claude Code) works for you, git keeps you safe.
static func _guild(d: Dictionary, labels: Array, hints: Dictionary) -> Dictionary:
	d = _academy(d, labels, hints)
	d["guild"] = true
	d["win_title"] = "THE FAMILIAR IS TAMED!"
	return d


## Guild 1: the familiar works in a room of its own (a worktree), you read its work, then bring it home.
static func _familiar() -> Dictionary:
	var d := _chain(45, "THE FAMILIAR'S ROOM", "LET THE AI WORK APART, THEN MERGE", "claude -w, diff, merge",
		[["aiwork:lantern"], ["reviewed:worktree-lantern"], ["merge:worktree-lantern"], ["wtgone:lantern"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED],
			"ai_tasks": {"lantern": {"msg": "a lantern for the dark path", "files": {"lantern.md": "light = on\n"}}}},
		{"aiwork": 0, "claude": 0, "reviewed": 1, "diff": 1, "merge": 2, "wtgone": 3, "worktree": 3},
		["claude", "-w", "lantern", "git", "diff", "worktree-lantern", "merge", "worktree", "remove", ".claude/worktrees/lantern", "list"],
		{"map.md": Vector2(120, 224)}, [Pal.ORANGE, Pal.SKY_BLUE, Pal.BLUE, Pal.DUSK], "THE GUILD")
	d["solution"] = [["claude -w lantern"], ["git diff worktree-lantern"], ["git merge worktree-lantern"], ["git worktree remove .claude/worktrees/lantern"]]
	return _guild(d, ["THE FAMILIAR WORKS", "WORK REVIEWED", "LANTERN MERGED", "ROOM CLOSED"],
		{"aiwork:lantern": "start Claude Code in its own worktree: claude -w lantern",
			"reviewed:worktree-lantern": "read what it wrote before you trust it: git diff worktree-lantern",
			"merge:worktree-lantern": "bring its branch home: git merge worktree-lantern",
			"wtgone:lantern": "tidy up its room (the branch stays): git worktree remove .claude/worktrees/lantern"})


## Guild 2: commit a checkpoint before you let the familiar loose in your folder, so its mess is easy to undo.
static func _checkpoints() -> Dictionary:
	var d := _chain(46, "CHECKPOINTS", "SAVE FIRST, THEN UNDO THE AI'S MESS", "commit, claude, restore",
		[["grew:main"], ["aiedit:main"], ["aiclean:main"], ["synced:main"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED], "after": {"map.md": GitRepo.DEFAULT_FILES["map.md"] + "From the mill, go north.\n"},
			"ai_edit": {"map.md": "path = CURSE\n", "README.md": "name = CURSE\n"}},
		{"grew": 0, "add": 0, "commit": 0, "aiedit": 1, "claude": 1, "aiclean": 2, "restore": 2, "synced": 3, "push": 3},
		["git", "add", ".", "commit", "-m", "\"checkpoint\"", "claude", "diff", "restore", "push"],
		{"map.md": Vector2(120, 224)}, [Pal.ORANGE, Pal.RED, Pal.TEAL, Pal.PURPLE], "THE GUILD")
	d["solution"] = [["git add .", "git commit -m \"checkpoint\""], ["claude"], ["git diff", "git restore ."], ["git push"]]
	return _guild(d, ["CHECKPOINT SEALED", "THE FAMILIAR MEDDLES", "MESS UNDONE", "SAFE IN THE LIBRARY"],
		{"grew:main": "save your own work first, as a checkpoint: git add . then git commit -m \"checkpoint\"",
			"aiedit:main": "now let the familiar work right here: claude",
			"aiclean:main": "it cursed your files! Look with git diff, then throw it all away: git restore .",
			"synced:main": "your checkpoint is safe. Send it up: git push"})


## Guild 3: fork the session to try a second idea in its own worktree, then merge only the one that works.
static func _two_futures() -> Dictionary:
	var d := _chain(47, "TWO FUTURES", "TRY TWO IDEAS, KEEP THE GOOD ONE", "fork a session, merge the winner",
		[["aiwork:ladder"], ["aifork:bridge"], ["reviewed:worktree-bridge"], ["merge:worktree-bridge", "uncursed:main"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "history": [SHIPPED],
			"ai_tasks": {"ladder": {"msg": "a ladder up the cliff", "files": {"way.md": "climb = CURSE\n"}},
				"bridge": {"msg": "a bridge across the gorge", "files": {"way.md": "cross = bridge\n"}}}},
		{"aiwork": 0, "claude": 0, "aifork": 1, "reviewed": 2, "diff": 2, "merge": 3, "uncursed": 3},
		["claude", "-w", "ladder", "bridge", "--continue", "--fork-session", "git", "diff", "worktree-ladder", "worktree-bridge", "merge"],
		{"map.md": Vector2(120, 224)}, [Pal.ORANGE, Pal.LILAC, Pal.SKY_BLUE, Pal.BLUE], "THE GUILD")
	d["solution"] = [["claude -w ladder"], ["claude --continue --fork-session -w bridge"], ["git diff worktree-ladder", "git diff worktree-bridge"], ["git merge worktree-bridge"]]
	return _guild(d, ["FIRST FUTURE", "A FORKED FUTURE", "FUTURES COMPARED", "THE GOOD ONE KEPT"],
		{"aiwork:ladder": "ask the familiar for one idea in its own room: claude -w ladder",
			"aifork:bridge": "fork that session to try another idea in another room: claude --continue --fork-session -w bridge",
			"reviewed:worktree-bridge": "compare them: git diff worktree-ladder, then git diff worktree-bridge",
			"merge:worktree-bridge": "keep the one without the curse: git merge worktree-bridge",
			"uncursed:main": "main is cursed! Undo the bad merge: git reset --hard HEAD~1, then git merge worktree-bridge"})


## Guild 4: the familiar's work goes up as a pull request, so the council (and the checks) review it.
static func _proposal() -> Dictionary:
	var d := _chain(48, "THE FAMILIAR'S PROPOSAL", "AI WORK GOES THROUGH A PULL REQUEST", "claude -w, push, gh pr",
		[["aiwork:scroll"], ["synced:worktree-scroll"], ["prfrom:worktree-scroll"], ["pr_merge"]],
		{"initialized": true, "remote": true, "pushed": ["main"], "protected": ["main"], "history": [SHIPPED],
			"ai_tasks": {"scroll": {"msg": "mend the torn scroll", "files": {"scroll.md": "# the whole tale\n"}}}},
		{"aiwork": 0, "claude": 0, "synced": 1, "push": 1, "prfrom": 2, "gh": 2, "pr_merge": 3},
		["claude", "-w", "scroll", "git", "push", "-u", "origin", "worktree-scroll", "gh", "pr", "create", "--head", "merge", "1"],
		{"map.md": Vector2(120, 224)}, [Pal.ORANGE, Pal.PURPLE, Pal.LILAC, Pal.GOLD], "THE GUILD")
	d["solution"] = [["claude -w scroll"], ["git push -u origin worktree-scroll"], ["gh pr create --head worktree-scroll"], ["WAIT", "gh pr merge 1"]]
	return _guild(d, ["THE SCROLL MENDED", "SENT TO THE LIBRARY", "PROPOSED", "THE COUNCIL AGREES"],
		{"aiwork:scroll": "let the familiar mend it in its own room: claude -w scroll",
			"synced:worktree-scroll": "send its branch to GitHub: git push -u origin worktree-scroll",
			"prfrom:worktree-scroll": "ask for review: gh pr create --head worktree-scroll",
			"pr_merge": "wait for the checks and an approval, then: gh pr merge 1"})



# --- GitHub Actions: the clockwork forge ---------------------------------------------------------

## The orders the player writes: test on every push, on a Linux runner (1 minute counts as 1).
const CI_YML := "on: push\njobs:\n  test:\n    runs-on: ubuntu-latest\n    steps:\n      - run: npm test\n"
## The leak: a nightly job on a macOS runner (each minute counts about ten times).
const NIGHTLY_YML := "on:\n  schedule:\n    - cron: '0 3 * * *'\njobs:\n  polish:\n    runs-on: macos-latest\n    steps:\n      - run: npm run polish\n"


## Actions 1: write a workflow, push it, read the runs, find what eats the minutes, stop it.
## The minutes start where P's own account was (1,812 of 2,000) when P asked for this chapter.
static func _golems() -> Dictionary:
	var nightly := []
	for i in 9:
		nightly.append({"wf": "nightly", "title": "nightly polish", "event": "schedule", "branch": "main", "os": "macos-latest", "mins": 12 + (i % 3), "ok": true})
	var d := _chain(49, "THE GOLEM FORGE", "WAKE A GOLEM, STOP THE MINUTE LEAK", "workflows, runs, minutes",
		[["grew:main", "ran:ci"], ["runs_read"], ["viewed:nightly"], ["wfoff:nightly"]],
		{"initialized": true, "remote": true, "pushed": ["main"],
			"history": [SHIPPED, {"msg": "a nightly polish", "files": {".github/workflows/nightly.yml": NIGHTLY_YML}}],
			"after": {".github/workflows/ci.yml": CI_YML},
			"minutes": [1812, 2000], "runs": nightly},
		{"grew": 0, "add": 0, "commit": 0, "ran": 0, "push": 0, "runs_read": 1, "viewed": 2, "wfoff": 3},
		["git", "gh", "add", ".", "commit", "-m", "\"add ci\"", "push", "run", "list", "view", "9", "workflow", "disable", "nightly"],
		{"ci.yml": Vector2(110, 224)}, [Pal.ORANGE, Pal.GOLD, Pal.RUST, Pal.TEAL], "THE FORGE")
	# The file sits in .github/workflows/, but its label only has room for the name.
	d["docs"] = {".github/workflows/ci.yml": d.docs["ci.yml"]}
	d["actions"] = true
	d["solution"] = [["git add .", "git commit -m \"add ci\"", "git push"], ["gh run list"], ["gh run view 9"], ["gh workflow disable nightly"]]
	d = _academy(d, ["THE GOLEM WAKES", "THE LEDGER READ", "THE LEAK FOUND", "THE LEAK STOPPED"],
		{"grew:main": "seal the orders scroll: git add . then git commit -m \"add ci\"",
			"ran:ci": "send it to GitHub; the push wakes the workflow: git push",
			"runs_read": "list the workflow runs: gh run list",
			"viewed:nightly": "open one of the nightly runs to see its cost: gh run view 9",
			"wfoff:nightly": "stop the scheduled workflow (its file stays): gh workflow disable nightly"})
	d["win_title"] = "THE GOLEMS OBEY!"
	return d

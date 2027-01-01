extends SceneTree

## Run: godot --headless -s tests/test_git_repo.gd

var failures := 0
var checks := 0
const FIRSTC := {"msg": "first", "files": {"README.md": "r\n"}}


func _init() -> void:
	_init_path()
	_clone_path()
	_mistakes()
	_tokenize()
	_branches()
	_three_way()
	_conflict()
	_pull_request()
	_undo()
	_deploy_academy()
	_merge_direction()
	_actions()
	_playtest_v099()
	_clone_back()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("FAIL: ", what)


func kinds(r: Dictionary) -> Array:
	return r.builds.map(func(b): return b.kind)


func _init_path() -> void:
	var g := GitRepo.new()
	expect(not g.run("git add .").ok, "add before init fails")
	expect(kinds(g.run("git init")) == ["init"], "init builds")
	expect(kinds(g.run("git init")) == [], "second init builds nothing")
	expect(kinds(g.run("git remote add origin https://github.com/you/hello-world.git")) == ["remote"], "remote builds")
	expect(not g.run("git commit -m \"x\"").ok, "commit with nothing staged fails")
	var r := g.run("git add README.md")
	expect(kinds(r) == ["add"] and r.builds[0].files == ["README.md"], "add one file")
	r = g.run("git add .")
	expect(r.builds[0].files == ["map.md"], "add . stages the rest")
	expect(not g.run("git commit").ok, "commit without -m explains")
	expect(kinds(g.run("git commit -m \"first commit\"")) == ["commit"], "commit builds")
	expect(not g.run("git push").ok, "push without upstream fails")
	expect(not g.run("git push origin master").ok, "push master fails")
	expect(kinds(g.run("git push -u origin main")) == ["push"], "push builds")
	expect(g.is_pushed(), "pushed")
	expect(g.run("git push").ok, "push after -u works")
	expect(g.run("git status").ok and g.run("git log").ok, "status/log ok")


func _clone_path() -> void:
	var g := GitRepo.new()
	expect(not g.run("git clone https://github.com/someone/else.git").ok, "wrong clone url fails")
	expect(kinds(g.run("git clone https://github.com/you/hello-world")) == ["clone"], "clone builds")
	expect(kinds(g.run("git add -A")) == ["add"], "add -A")
	expect(kinds(g.run("git commit -m 'hi'")) == ["commit"], "commit single quotes")
	expect(kinds(g.run("git push")) == ["push"], "plain push after clone")
	var g2 := GitRepo.new()
	g2.run("git init")
	expect(not g2.run("git clone https://github.com/you/hello-world.git").ok, "clone after init refused")


func _mistakes() -> void:
	var g := GitRepo.new()
	expect(not g.run("gti init").ok, "typo command")
	expect(not g.run("git inti").ok, "typo subcommand")
	g.run("git init")
	expect(kinds(g.run("git remote add origin https://github.com/you/wrong.git")) == ["remote_bad"], "bad url glitches")
	expect(g.hint().contains("set-url"), "hint points at a bad remote")
	expect(kinds(g.run("git remote set-url origin git@github.com:you/hello-world.git")) == ["remote"], "set-url fixes")
	expect(not g.run("git add readme.md").ok, "case sensitive file")
	g.run("git add .")
	g.run("git commit -m ok")
	expect(not g.run("git push upstream main").ok, "unknown remote")
	expect(g.run("help").ok and g.run("hint").ok and g.run("clear").clear, "shell builtins")


func _tokenize() -> void:
	expect(GitRepo.tokenize("git commit -m \"a b\"") == ["git", "commit", "-m", "a b"], "quotes")
	expect(GitRepo.tokenize("  git   add  . ") == ["git", "add", "."], "spaces")


func _branches() -> void:
	var g := GitRepo.new()
	g.setup({"initialized": true, "history": [{"msg": "first commit", "files": GitRepo.DEFAULT_FILES}], "after": {"leap-spell.md": "jump()\n"}})
	expect(g.files["leap-spell.md"] == "untracked" and g.files["map.md"] == "committed", "setup states")
	expect(kinds(g.run("git switch -c feature")) == ["branch", "switch"], "switch -c builds branch and switch")
	expect(g.head == "feature", "on feature")
	g.run("git add leap-spell.md")
	expect(kinds(g.run("git commit -m \"add jump\"")) == ["commit"], "commit on feature")
	expect(g.head_tree().has("leap-spell.md"), "feature has leap-spell.md")
	expect(kinds(g.run("git switch main")) == ["switch"], "back to main")
	expect(not g.working.has("leap-spell.md"), "switching to main removes leap-spell.md")
	expect(g.commits.size() == 1, "main still has one commit")
	expect(kinds(g.run("git merge feature")) == ["merge"], "fast-forward merge")
	expect(g.working.has("leap-spell.md") and g.commits.size() == 2, "main has the feature")
	expect(kinds(g.run("git branch -d feature")) == ["branch_deleted"], "delete merged branch")
	expect(not g.run("git switch nope").ok, "switch to missing branch fails")


func _three_way() -> void:
	var g := GitRepo.new()
	g.setup({"initialized": true, "history": [
		{"msg": "first", "files": GitRepo.DEFAULT_FILES},
		{"branch": "ladder", "from": "main", "msg": "ladder", "files": {"ladder.md": "l\n"}},
		{"branch": "bridge", "from": "main", "msg": "bridge", "files": {"bridge.md": "b\n"}},
	]})
	var r := g.run("git merge ladder")
	expect(r.builds[0].ff, "first merge fast-forwards")
	r = g.run("git merge bridge")
	expect(kinds(r) == ["merge"] and not r.builds[0].ff, "second merge makes a merge commit")
	expect(g.head_tree().has("ladder.md") and g.head_tree().has("bridge.md"), "both files on main")
	expect(g.commit_parents(g.tip("main")).size() == 2, "merge commit has two parents")
	expect(g.run("git merge bridge").lines[0][0] == "Already up to date.", "already merged")


func _conflict() -> void:
	var g := GitRepo.new()
	g.setup({"initialized": true, "history": [
		{"msg": "add bridge", "files": {"bridge.md": "height = 2\n"}},
		{"branch": "raise", "from": "main", "msg": "raise", "files": {"bridge.md": "height = 4\n"}},
		{"branch": "main", "msg": "lower", "files": {"bridge.md": "height = 1\n"}},
	]})
	var r := g.run("git merge raise")
	expect(kinds(r) == ["conflict"] and g.merging(), "conflict")
	expect(g.files["bridge.md"] == "conflict", "file in conflict")
	expect(not g.run("git commit -m x").ok, "can't commit with conflicts")
	expect(not g.run("git add bridge.md").ok, "can't add with markers")
	expect(not g.run("git switch raise").ok, "can't switch while merging")
	expect(kinds(g.run("git merge --abort")) == ["merge_abort"] and not g.merging(), "abort")
	g.run("git merge raise")
	g.run("git checkout --theirs bridge.md")
	expect(g.working["bridge.md"] == "height = 4\n", "theirs picked")
	expect(kinds(g.run("git add bridge.md")) == ["add"], "add marks fixed")
	r = g.run("git commit")
	expect(kinds(r) == ["commit"] and r.builds[0].merge, "merge commit without -m")
	expect(g.head_tree()["bridge.md"] == "height = 4\n", "committed height 4")
	g.run("echo height = 3 > bridge.md")
	expect(g.files["bridge.md"] == "modified", "echo edits")


func _pull_request() -> void:
	var g := GitRepo.new()
	g.setup({"initialized": true, "remote": true, "pushed": ["main"], "protected": ["main"],
		"history": [{"msg": "first", "files": GitRepo.DEFAULT_FILES}], "after": {"map.md": "fixed\n"}})
	g.run("git commit -am \"fix\"")
	expect(not g.run("git push").ok, "protected main rejects push")
	var g2 := GitRepo.new()
	g2.setup({"initialized": true, "remote": true, "pushed": ["main"], "protected": ["main"],
		"history": [{"msg": "first", "files": GitRepo.DEFAULT_FILES}], "after": {"map.md": "fixed\n"}})
	expect(not g2.run("gh pr create").ok, "no PR from main")
	g2.run("git switch -c fix")
	g2.run("git add .")
	g2.run("git commit -m \"fix typo\"")
	expect(not g2.run("gh pr create").ok, "PR needs a pushed branch")
	expect(kinds(g2.run("git push -u origin fix")) == ["push"], "push branch")
	expect(kinds(g2.run("gh pr create")) == ["pr_open"], "PR opened")
	expect(not g2.run("gh pr merge").ok, "not mergeable before review")
	g2.pr_checks_pass(1)
	g2.pr_approve(1)
	expect(kinds(g2.run("gh pr merge --merge")) == ["pr_merge"], "PR merged")
	expect(g2.history(g2.remote_branches["main"]).size() == 3, "GitHub main has the merge")


func _undo() -> void:
	# restore and restore --staged
	var g := GitRepo.new()
	g.setup({"initialized": true, "history": [{"msg": "bridge", "files": {"bridge.md": "height = 4\n"}}],
		"after": {"bridge.md": "height = 0\n", "vault-key.txt": "hunter2\n"}})
	g.run("git add vault-key.txt")
	expect(g.files["vault-key.txt"] == "staged", "secret staged")
	expect(kinds(g.run("git restore --staged vault-key.txt")) == ["unstage"] and g.files["vault-key.txt"] == "untracked", "unstaged")
	g.run("git restore bridge.md")
	expect(g.working["bridge.md"] == "height = 4\n", "restore discards the edit")
	# revert
	var r := GitRepo.new()
	r.setup({"initialized": true, "remote": true, "pushed": ["main"], "no_force": ["main"], "history": [
		{"msg": "add bridge", "files": {"bridge.md": "height = 4\n"}},
		{"msg": "speed it up", "files": {"bridge.md": "height = 0\n"}}]})
	r.remote_branches["main"] = r.tip("main")
	expect(kinds(r.run("git revert HEAD")).has("revert"), "revert builds")
	expect(r.head_tree()["bridge.md"] == "height = 4\n" and r.commits.size() == 3, "revert adds an undo commit")
	expect(kinds(r.run("git push")) == ["push"], "push after revert")
	# reset then push is rejected; force is refused
	var s := GitRepo.new()
	s.setup({"initialized": true, "remote": true, "pushed": ["main"], "no_force": ["main"], "history": [
		{"msg": "add bridge", "files": {"bridge.md": "height = 4\n"}},
		{"msg": "speed it up", "files": {"bridge.md": "height = 0\n"}}]})
	expect(kinds(s.run("git reset --hard HEAD~1")) == ["reset"] and s.working["bridge.md"] == "height = 4\n", "reset --hard")
	expect(not s.run("git push").ok, "push after reset is rejected")
	expect(not s.run("git push --force").ok, "force push refused")
	expect(s.resolve("origin/main") > 0 and s.run("git reset --hard origin/main").ok, "reset to origin/main")
	# pull
	var p := GitRepo.new()
	p.setup({"initialized": true, "remote": true, "pushed": ["main"], "history": [FIRSTC],
		"remote_ahead": [{"msg": "add ladder", "files": {"ladder.md": "l\n"}}]})
	p.run("echo b > bridge.md")
	p.run("git add bridge.md")
	p.run("git commit -m bridge")
	expect(not p.run("git push").ok, "push rejected when behind")
	expect(kinds(p.run("git pull")) == ["merge"], "pull merges")
	expect(p.head_tree().has("ladder.md") and p.head_tree().has("bridge.md"), "both after pull")
	expect(kinds(p.run("git push")) == ["push"], "push after pull")
	# stash
	var t := GitRepo.new()
	t.setup({"initialized": true, "history": [
		{"msg": "first", "files": {"notes.md": "speed = 1\n"}},
		{"branch": "ladder", "from": "main", "msg": "ladder", "files": {"ladder.md": "l\n", "notes.md": "speed = 2\n"}}],
		"after": {"notes.md": "speed = 9 // wip\n"}})
	expect(not t.run("git switch ladder").ok, "switch blocked by local changes")
	expect(kinds(t.run("git stash")) == ["stash"] and t.working["notes.md"] == "speed = 1\n", "stash saves")
	expect(t.run("git switch ladder").ok and t.run("git switch main").ok, "switch after stash")
	expect(kinds(t.run("git stash pop")) == ["stash_pop"] and t.working["notes.md"] == "speed = 9 // wip\n", "pop brings it back")



func _deploy_academy() -> void:
	var d := GitRepo.new()
	d.setup({"initialized": true, "remote": true, "pushed": ["main"], "gate_staging": true, "needs_secret": "DRAGON_KEY",
		"history": [{"msg": "first", "files": {"a.js": "a\n"}, "tag": "v1.0", "deployed": true},
			{"msg": "cursed", "files": {"s.js": "power = CURSE\n"}, "tag": "v1.1"}]})
	expect(not d.run("gh workflow run deploy -f version=v1.1").ok, "deploy needs the secret")
	expect(d.run("gh secret set DRAGON_KEY").ok and "DRAGON_KEY" in d.secrets, "secret set")
	expect(not d.run("gh workflow run deploy -f version=v1.1 -f env=production").ok, "production gated on staging")
	var r := d.run("gh workflow run deploy -f version=v1.1 -f env=staging")
	expect(r.ok and d.staging == "v1.1" and d.deployed == "v1.0", "staging takes it, production untouched")
	expect(not d.run("gh workflow run deploy -f version=v1.1 -f env=production").ok, "a cursed staging version can't be promoted")
	expect(not d.run("gh workflow run deploy -f version=v1 -f env=moon").ok, "unknown environment")


func _merge_direction() -> void:
	var g := GitRepo.new()
	g.setup({"initialized": true, "history": [FIRSTC], "after": {"leap-spell.md": "x\n"}})
	g.run("git switch -c quest")
	g.run("git add leap-spell.md")
	g.run("git commit -m \"j\"")
	var said := func(r: Dictionary) -> String: return " ".join(r.lines.map(func(l): return str(l[0])))
	expect("git switch main" in said.call(g.run("git merge quest")), "merging a branch into itself says to switch first")
	expect("git switch main" in said.call(g.run("git merge main")), "merging main into the side branch says which way merge goes")
	expect("git switch main" in said.call(g.run("git merge")), "bare merge on a side branch says to switch first")
	g.run("git switch main")
	expect(not "hint" in said.call(g.run("git merge quest")), "the right merge gets no direction hint")


func _actions() -> void:
	var lv := Levels.get_level(Levels.ACTIONS_FROM)
	var a := GitRepo.new()
	a.setup(lv.setup)
	expect(a.minutes_used == 1812 and a.minutes_cap == 2000, "minutes meter starts where P's account was")
	expect(a.workflows.has("nightly") and not a.workflows.has("ci"), "only pushed workflows are known")
	expect(a.runs.size() == 9 and a.runs[8].id == 9, "nine nightly runs, numbered")
	a.run("git add .")
	a.run("git commit -m \"add ci\"")
	expect(a.runs.size() == 9, "a commit wakes no golem")
	var r := a.run("git push")
	expect(r.ok and a.runs.size() == 10 and a.runs[9].wf == "ci" and a.runs[9].event == "push", "push runs ci")
	expect("actions" in kinds(r) and a.minutes_used == 1813, "a Linux minute counts once")
	expect(a.run("git push").ok and a.runs.size() == 10, "nothing new pushed, no run")
	r = a.run("gh run list")
	expect(r.ok and a.runs_listed and r.lines.size() >= 9, "run list")
	expect(not a.run("gh run view 99").ok, "unknown run id")
	r = a.run("gh run view 9")
	expect(r.ok and "nightly" in a.runs_viewed and str(r.lines).contains("x10"), "macOS run shows the 10x cost")
	expect(not a.run("gh workflow disable moon").ok, "unknown workflow")
	expect(a.run("gh workflow disable nightly").ok and not a.workflows.nightly.active, "disable nightly")
	expect(a.run("gh workflow enable nightly").ok and a.workflows.nightly.active, "enable it again")
	var plain := GitRepo.new()
	plain.setup({"initialized": true, "remote": true, "pushed": ["main"], "history": [FIRSTC], "after": {"b.js": "b\n"}})
	plain.run("git add .")
	plain.run("git commit -m b")
	expect(plain.run("git push").lines.size() > 0 and plain.runs.is_empty(), "other levels track no runs")


## v1.10 chapter 3: the folder is gone, and a clone brings chapter 2's journal back with new work on top.
func _clone_back() -> void:
	var g := GitRepo.new()
	g.setup({"on_github": [{"msg": "first commit", "files": GitRepo.DEFAULT_FILES}], "after_clone": {"map.md": "new map\n"}})
	expect(not g.initialized and g.working.is_empty() and g.commits.is_empty() and g.is_pushed(), "nothing here, a commit on GitHub")
	expect(g.copy().run("git clone " + GitRepo.REMOTE_URL).ok, "a copy can clone too")
	expect(kinds(g.run("git clone " + GitRepo.REMOTE_URL)) == ["clone"], "clone")
	expect(g.files == {"README.md": "committed", "map.md": "modified"}, "only the map is new")
	expect(kinds(g.run("git add .")) == ["add"] and g.run("git commit -m map").ok and g.run("git push").ok, "add, commit, push")
	expect(g.remote_branches["main"] == g.tip("main") and g.commits.size() == 2, "GitHub has both commits")


## v0.99 playtest: forms real players type.
func _playtest_v099() -> void:
	var g := GitRepo.new()
	g.setup({"initialized": true, "history": [{"msg": "bridge", "files": {"bridge.md": "height = 4\n"}}],
		"after": {"bridge.md": "height = 0\n"}})
	expect(g.run("git checkout .").ok and g.working["bridge.md"] == "height = 4\n", "git checkout . discards edits")
	g.run("echo \"height = 2\" > bridge.md")
	g.run("git stash")
	expect(g.run("git stash apply").ok and g.stash_pops == 1 and g.stash_stack.size() == 1, "stash apply brings work back and keeps the entry")
	expect(GitRepo.phone_clean("Git commit -m \u201cfirst\u201d") == "git commit -m \"first\"", "curly quotes and capital Git")
	expect(GitRepo.phone_clean("git restore \u2014staged a") == "git restore --staged a", "dash back to --")

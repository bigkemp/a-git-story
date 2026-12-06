extends SceneTree

## Run: godot --headless -s tests/test_git_repo.gd

var failures := 0
var checks := 0


func _init() -> void:
	_init_path()
	_clone_path()
	_mistakes()
	_tokenize()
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
	expect(r.builds[0].files == ["app.js"], "add . stages the rest")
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

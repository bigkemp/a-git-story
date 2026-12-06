class_name GitRepo
extends RefCounted

## A tiny, honest model of one local git repository and its empty remote on GitHub.
## `run(line)` takes what the player typed and answers the way real git would (same errors,
## same hints where they help), plus a list of "builds": the things that happened that the
## level turns into platforms.
##
## Result: {ok: bool, lines: Array[[text, kind]], builds: Array[Dictionary], clear: bool}
## kind is one of "out", "err", "hint", "ok", "cmd".

const PROJECT := "hello-world"
const REMOTE_URL := "https://github.com/you/hello-world.git"
const BRANCH := "main"
const KNOWN_SUBCOMMANDS := ["init", "clone", "remote", "add", "commit", "push", "status", "log", "help", "branch", "checkout", "switch", "merge", "pull", "fetch", "reset", "restore", "rebase", "diff", "stash", "config", "rm", "mv", "tag", "revert"]
const LATER_LEVELS := ["branch", "checkout", "switch", "merge", "pull", "fetch", "reset", "restore", "rebase", "stash", "revert", "tag", "diff", "rm", "mv"]

var initialized := false
var cloned := false
## remote name -> url
var remotes := {}
## file -> "untracked" | "staged" | "committed"
var files := {"README.md": "untracked", "app.js": "untracked"}
var commits: Array[String] = []
var pushed_commits := 0
var upstream := ""
## Which remote URL actually exists (the player's GitHub repo).
var remote_url := REMOTE_URL

var _out: Array = []


## A copy of the repository's state, to try a command without changing anything.
func copy() -> GitRepo:
	var g := GitRepo.new()
	g.initialized = initialized
	g.cloned = cloned
	g.remotes = remotes.duplicate()
	g.files = files.duplicate()
	g.commits = commits.duplicate()
	g.pushed_commits = pushed_commits
	g.upstream = upstream
	return g
var _builds: Array = []


func run(line: String) -> Dictionary:
	_out = []
	_builds = []
	var result := {"ok": true, "clear": false}
	var args := tokenize(line.strip_edges())
	if args.is_empty():
		pass
	elif args[0] == "git":
		result.ok = _git(args.slice(1))
	else:
		match args[0]:
			"help":
				_help()
			"clear", "cls":
				result.clear = true
			"ls", "dir":
				_ls(args.slice(1))
			"pwd":
				_say("/home/you/%s" % PROJECT)
			"cd":
				_say("You're already where you need to be: ~/%s" % PROJECT, "hint")
			"hint":
				_say(hint(), "hint")
			"cat":
				_cat(args.slice(1))
			"echo":
				_say(" ".join(args.slice(1)))
			"whoami":
				_say("you")
			"sudo":
				_say("Nice try. Git doesn't need root here.", "hint")
				result.ok = false
			_:
				if args[0].to_lower() == "git":
					_say("bash: %s: command not found" % args[0], "err")
					_say("(commands are case sensitive: try 'git')", "hint")
				else:
					_say("bash: %s: command not found" % args[0], "err")
					var near := _closest(args[0], ["git"])
					if near != "":
						_say("did you mean 'git'?", "hint")
				result.ok = false
	result.lines = _out
	result.builds = _builds
	return result


## Splits a command line into words, honouring single and double quotes.
static func tokenize(line: String) -> Array[String]:
	var words: Array[String] = []
	var current := ""
	var quote := ""
	var has_word := false
	for ch in line:
		if quote != "":
			if ch == quote:
				quote = ""
			else:
				current += ch
		elif ch == "\"" or ch == "'":
			quote = ch
			has_word = true
		elif ch == " " or ch == "\t":
			if has_word:
				words.append(current)
				current = ""
				has_word = false
		else:
			current += ch
			has_word = true
	if has_word:
		words.append(current)
	return words


func is_pushed() -> bool:
	return pushed_commits > 0


func staged_files() -> Array:
	return files.keys().filter(func(f): return files[f] == "staged")


func untracked_files() -> Array:
	return files.keys().filter(func(f): return files[f] == "untracked")


## The next thing to try, worded as a nudge rather than the answer.
func hint() -> String:
	if not initialized:
		return "hint: this folder isn't a git repository yet. Start one with git init, or copy your empty GitHub repo down with git clone <url>."
	if remotes.is_empty():
		return "hint: git doesn't know where GitHub is. Give it a remote: git remote add origin <url>"
	if not _has_good_remote():
		var n: String = remotes.keys()[0]
		return "hint: remote '%s' points to %s, which isn't your GitHub repo. Fix it: git remote set-url %s %s" % [n, remotes[n], n, REMOTE_URL]
	if not untracked_files().is_empty() and commits.is_empty():
		return "hint: git only saves files you stage. Stage them with git add <file>, or all at once with git add ."
	if commits.is_empty():
		return "hint: staged files are waiting. Save a snapshot with git commit -m \"your message\""
	if not is_pushed():
		return "hint: your commit is only on this computer. Send it up with git push -u origin main"
	return "hint: you pushed! Walk to the cloud."


func _git(args: Array) -> bool:
	if args.is_empty() or args[0] in ["help", "--help", "-h"]:
		_say("usage: git <command> [<args>]")
		_help()
		return true
	var sub: String = args[0]
	var rest: Array = args.slice(1)
	if sub == "--version" or sub == "version":
		_say("git version 2.47.0 (a git story)")
		return true
	if not sub in KNOWN_SUBCOMMANDS:
		_say("git: '%s' is not a git command. See 'git --help'." % sub, "err")
		var near := _closest(sub, ["init", "clone", "remote", "add", "commit", "push", "status", "log"])
		if near != "":
			_say("")
			_say("The most similar command is")
			_say("        %s" % near)
		return false
	if sub in LATER_LEVELS:
		_say("'git %s' is a real command, but this level doesn't need it." % sub, "hint")
		_say("You'll meet it in a later level.", "hint")
		return true
	match sub:
		"init":
			return _git_init(rest)
		"clone":
			return _clone(rest)
		"config":
			_say("(git config is already set up for you: user.name=you)", "hint")
			return true
	if not initialized:
		_not_a_repo()
		return false
	match sub:
		"remote":
			return _remote(rest)
		"add":
			return _add(rest)
		"commit":
			return _commit(rest)
		"push":
			return _push(rest)
		"status":
			_status()
			return true
		"log":
			return _log()
	return true


func _git_init(_args: Array) -> bool:
	if initialized:
		_say("Reinitialized existing Git repository in /home/you/%s/.git/" % PROJECT)
		return true
	initialized = true
	_say("Initialized empty Git repository in /home/you/%s/.git/" % PROJECT, "ok")
	_builds.append({"kind": "init"})
	return true


func _clone(args: Array) -> bool:
	var positional := args.filter(func(a): return not str(a).begins_with("-"))
	if positional.is_empty():
		_say("fatal: You must specify a repository to clone.", "err")
		_say("")
		_say("usage: git clone <repo> [<dir>]")
		return false
	if initialized:
		_say("fatal: destination path '%s' already exists and is not an empty directory." % PROJECT, "err")
		_say("hint: cloning is the other way to start. You already began with git init here.", "hint")
		return false
	var url: String = positional[0]
	if not _url_matches(url):
		_say("Cloning into '%s'..." % _repo_name(url))
		_say("remote: Repository not found.", "err")
		_say("fatal: repository '%s' not found" % url, "err")
		_say("hint: your GitHub repo lives at %s" % REMOTE_URL, "hint")
		return false
	initialized = true
	cloned = true
	remotes["origin"] = url
	upstream = "origin/" + BRANCH
	_say("Cloning into '%s'..." % PROJECT)
	_say("warning: You appear to have cloned an empty repository.", "hint")
	_say("(origin is set up and main tracks origin/main)", "ok")
	_builds.append({"kind": "clone"})
	return true


func _remote(args: Array) -> bool:
	if args.is_empty():
		for name in remotes:
			_say(name)
		return true
	if args[0] == "-v" or args[0] == "--verbose":
		for name in remotes:
			_say("%s\t%s (fetch)" % [name, remotes[name]])
			_say("%s\t%s (push)" % [name, remotes[name]])
		return true
	match args[0]:
		"add":
			if args.size() < 3:
				_say("usage: git remote add <name> <url>", "err")
				return false
			var name: String = args[1]
			var url: String = args[2]
			if remotes.has(name):
				_say("error: remote %s already exists." % name, "err")
				return false
			remotes[name] = url
			_remote_check(url)
			return true
		"set-url":
			if args.size() < 3:
				_say("usage: git remote set-url <name> <newurl>", "err")
				return false
			if not remotes.has(args[1]):
				_say("error: No such remote '%s'" % args[1], "err")
				return false
			remotes[args[1]] = args[2]
			_remote_check(args[2])
			return true
		"remove", "rm":
			if args.size() < 2 or not remotes.has(args[1]):
				_say("error: No such remote: '%s'" % (args[1] if args.size() > 1 else ""), "err")
				return false
			remotes.erase(args[1])
			if upstream.begins_with(args[1] + "/"):
				upstream = ""
			_builds.append({"kind": "remote_removed", "any_left": _has_good_remote()})
			return true
	_say("error: unknown subcommand: '%s'" % args[0], "err")
	_say("usage: git remote add <name> <url>")
	return false


func _remote_check(url: String) -> void:
	if _url_matches(url):
		_builds.append({"kind": "remote"})
	else:
		# Real git takes any URL without complaint; the bridge just can't find the other side.
		_say("hint: git saved that address, but no repository lives there.", "hint")
		_say("hint: your GitHub repo is %s" % REMOTE_URL, "hint")
		_say("hint: fix it with git remote set-url <name> <url>", "hint")
		_builds.append({"kind": "remote_bad"})


func _has_good_remote() -> bool:
	for n in remotes:
		if _url_matches(remotes[n]):
			return true
	return false


func _add(args: Array) -> bool:
	if args.is_empty():
		_say("Nothing specified, nothing added.")
		_say("hint: Maybe you wanted to say 'git add .'?", "hint")
		return false
	var targets: Array = []
	for a in args:
		if a in [".", "-A", "--all", "*", ":/"]:
			for f in files:
				if not f in targets:
					targets.append(f)
		elif str(a).begins_with("-"):
			continue
		elif files.has(a):
			if not a in targets:
				targets.append(a)
		else:
			_say("fatal: pathspec '%s' did not match any files" % a, "err")
			if _closest(a, files.keys()) != "":
				_say("hint: the files here are README.md and app.js (names are case sensitive)", "hint")
			return false
	var newly: Array = []
	for f in targets:
		if files[f] == "untracked":
			files[f] = "staged"
			newly.append(f)
	if not newly.is_empty():
		_say("(staged: %s)" % ", ".join(newly), "ok")
		_builds.append({"kind": "add", "files": newly})
	return true


func _commit(args: Array) -> bool:
	var message := ""
	var has_m := false
	var i := 0
	while i < args.size():
		var a: String = args[i]
		if a == "-m" or a == "--message" or a == "-am":
			has_m = true
			if i + 1 >= args.size():
				_say("error: switch `m' requires a value", "err")
				return false
			message = args[i + 1]
			i += 2
			continue
		if a.begins_with("-m") and a.length() > 2:
			has_m = true
			message = a.substr(2)
		elif a.begins_with("--message="):
			has_m = true
			message = a.substr(10)
		i += 1
	if staged_files().is_empty():
		_say("On branch %s" % BRANCH)
		if commits.is_empty():
			_say("")
			_say("Initial commit")
		_say("")
		if not untracked_files().is_empty():
			_say("nothing added to commit but untracked files present (use \"git add\" to track)", "err")
		else:
			_say("nothing to commit, working tree clean")
		return false
	if not has_m:
		_say("hint: there's no text editor in this world.", "hint")
		_say("hint: write the message inline: git commit -m \"your message\"", "hint")
		return false
	if message.strip_edges().is_empty():
		_say("Aborting commit due to empty commit message.", "err")
		return false
	var staged := staged_files()
	for f in staged:
		files[f] = "committed"
	var root := " (root-commit)" if commits.is_empty() else ""
	commits.append(message)
	_say("[%s%s %s] %s" % [BRANCH, root, short_hash(commits.size()), message], "ok")
	_say(" %d file%s changed, %d insertions(+)" % [staged.size(), "" if staged.size() == 1 else "s", staged.size() * 12])
	_builds.append({"kind": "commit", "count": commits.size(), "message": message})
	return true


func _push(args: Array) -> bool:
	var set_upstream := false
	var positional: Array = []
	for a in args:
		if a in ["-u", "--set-upstream"]:
			set_upstream = true
		elif a in ["-f", "--force"]:
			continue
		elif str(a).begins_with("-"):
			continue
		else:
			positional.append(a)
	var remote_name := ""
	var branch := BRANCH
	if positional.is_empty():
		if remotes.is_empty():
			_say("fatal: No configured push destination.", "err")
			_say("Either specify the URL from the command-line or configure a remote repository using")
			_say("")
			_say("    git remote add <name> <url>")
			return false
		if upstream == "":
			_say("fatal: The current branch %s has no upstream branch." % BRANCH, "err")
			_say("To push the current branch and set the remote as upstream, use")
			_say("")
			_say("    git push --set-upstream %s %s" % [remotes.keys()[0], BRANCH])
			return false
		remote_name = upstream.get_slice("/", 0)
	else:
		remote_name = positional[0]
		if positional.size() > 1:
			branch = positional[1]
	if not remotes.has(remote_name):
		_say("fatal: '%s' does not appear to be a git repository" % remote_name, "err")
		_say("fatal: Could not read from remote repository.", "err")
		if not remotes.is_empty():
			_say("hint: your remotes are: %s (see git remote -v)" % ", ".join(remotes.keys()), "hint")
		return false
	if branch.contains(":"):
		branch = branch.get_slice(":", 0)
	if branch != BRANCH or commits.is_empty():
		_say("error: src refspec %s does not match any" % branch, "err")
		_say("error: failed to push some refs to '%s'" % remotes[remote_name], "err")
		if branch == "master":
			_say("hint: this repo's branch is called main, not master.", "hint")
		elif commits.is_empty():
			_say("hint: there's nothing to push yet. Make a commit first.", "hint")
		return false
	if not _url_matches(remotes[remote_name]):
		_say("remote: Repository not found.", "err")
		_say("fatal: repository '%s' not found" % remotes[remote_name], "err")
		_say("hint: check the address with git remote -v", "hint")
		return false
	if pushed_commits == commits.size():
		_say("Everything up-to-date")
		if set_upstream:
			upstream = "%s/%s" % [remote_name, BRANCH]
		return true
	var objects := commits.size() * 3 + 2
	_say("Enumerating objects: %d, done." % objects)
	_say("Writing objects: 100%% (%d/%d), done." % [objects, objects])
	_say("To %s" % remotes[remote_name])
	if pushed_commits == 0:
		_say(" * [new branch]      %s -> %s" % [BRANCH, BRANCH], "ok")
	else:
		_say("   %s..%s  %s -> %s" % [short_hash(pushed_commits), short_hash(commits.size()), BRANCH, BRANCH], "ok")
	if set_upstream:
		upstream = "%s/%s" % [remote_name, BRANCH]
		_say("branch '%s' set up to track '%s/%s'." % [BRANCH, remote_name, BRANCH])
	pushed_commits = commits.size()
	_builds.append({"kind": "push"})
	return true


func _status() -> void:
	_say("On branch %s" % BRANCH)
	if upstream != "" and is_pushed():
		_say("Your branch is up to date with '%s'." % upstream)
	elif upstream != "" and commits.size() > pushed_commits:
		_say("Your branch is ahead of '%s' by %d commit(s)." % [upstream, commits.size() - pushed_commits])
		_say("  (use \"git push\" to publish your local commits)")
	if commits.is_empty():
		_say("")
		_say("No commits yet")
	var staged := staged_files()
	var untracked := untracked_files()
	if not staged.is_empty():
		_say("")
		_say("Changes to be committed:")
		for f in staged:
			_say("        new file:   %s" % f, "ok")
	if not untracked.is_empty():
		_say("")
		_say("Untracked files:")
		_say("  (use \"git add <file>...\" to include in what will be committed)")
		for f in untracked:
			_say("        %s" % f, "err")
	if staged.is_empty() and untracked.is_empty():
		_say("")
		_say("nothing to commit, working tree clean")


func _log() -> bool:
	if commits.is_empty():
		_say("fatal: your current branch '%s' does not have any commits yet" % BRANCH, "err")
		return false
	for i in range(commits.size() - 1, -1, -1):
		var refs := "HEAD -> %s" % BRANCH
		if i + 1 == pushed_commits and not remotes.is_empty():
			refs += ", origin/%s" % BRANCH
		_say("commit %s (%s)" % [short_hash(i + 1), refs] if i == commits.size() - 1 else "commit %s" % short_hash(i + 1), "hint")
		_say("    %s" % commits[i])
	return true


func _ls(args: Array) -> void:
	var show_all := args.has("-a") or args.has("-la") or args.has("-al")
	var names: Array = []
	if show_all:
		names.append_array([".", ".."])
		if initialized:
			names.append(".git")
	names.append_array(files.keys())
	_say("  ".join(names))


func _cat(args: Array) -> void:
	if args.is_empty():
		return
	match args[0]:
		"README.md":
			_say("# hello-world")
			_say("My first project on GitHub.")
		"app.js":
			_say("console.log(\"Hello, world!\");")
		_:
			_say("cat: %s: No such file or directory" % args[0], "err")


func _help() -> void:
	_say("Commands this level understands:", "hint")
	_say("  git init                      start a repository here")
	_say("  git clone <url>               copy a repository from GitHub")
	_say("  git remote add <name> <url>   remember where GitHub is")
	_say("  git add <file> | git add .    stage files for the next commit")
	_say("  git commit -m \"<message>\"     save a snapshot of staged files")
	_say("  git push [-u] <remote> <branch>  upload commits")
	_say("  git status | git log | git remote -v")
	_say("  ls   cat <file>   clear   hint")


func _not_a_repo() -> void:
	_say("fatal: not a git repository (or any of the parent directories): .git", "err")


func _url_matches(url: String) -> bool:
	var u := url.strip_edges().to_lower().trim_suffix("/").trim_suffix(".git")
	return u in [
		"https://github.com/you/hello-world",
		"http://github.com/you/hello-world",
		"github.com/you/hello-world",
		"git@github.com:you/hello-world",
		"ssh://git@github.com/you/hello-world",
	]


func _repo_name(url: String) -> String:
	return url.trim_suffix("/").get_file().trim_suffix(".git")


static func short_hash(n: int) -> String:
	# Stable, hash-looking ids for commit n.
	return ("%07x" % ((n * 2654435761 + 0x5a17c3) & 0xfffffff)).substr(0, 7)


func _say(text: String, kind: String = "out") -> void:
	_out.append([text, kind])


## The candidate within edit distance 2 of `word`, or "".
static func _closest(word: String, candidates: Array) -> String:
	var best := ""
	var best_d := 3
	for c in candidates:
		var d := _distance(word.to_lower(), str(c).to_lower())
		if d < best_d and d > 0:
			best_d = d
			best = c
	return best


static func _distance(a: String, b: String) -> int:
	var prev: Array = range(b.length() + 1)
	for i in a.length():
		var cur: Array = [i + 1]
		for j in b.length():
			var cost := 0 if a[i] == b[j] else 1
			cur.append(mini(mini(cur[j] + 1, prev[j + 1] + 1), prev[j] + cost))
		prev = cur
	return prev[b.length()]

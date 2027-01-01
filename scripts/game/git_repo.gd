class_name GitRepo
extends RefCounted

## A small, honest model of one local git repository and its remote on GitHub: commits with
## parents and file trees, branches, the index, the working tree, merges (fast-forward, three-way
## and conflicts), pushes, and GitHub pull requests through the gh CLI.
## `run(line)` takes what the player typed and answers the way real git would (same errors,
## same hints where they help), plus a list of "builds": the things that happened that the
## level turns into platforms.
##
## Result: {ok: bool, lines: Array[[text, kind]], builds: Array[Dictionary], clear: bool}
## kind is one of "out", "err", "hint", "ok", "cmd".

const PROJECT := "hello-world"
const REMOTE_URL := "https://github.com/you/hello-world.git"
const BRANCH := "main"
const KNOWN_SUBCOMMANDS := ["init", "clone", "remote", "add", "commit", "push", "status", "log", "help", "branch", "checkout", "switch", "merge", "pull", "fetch", "reset", "restore", "rebase", "diff", "stash", "config", "rm", "mv", "tag", "revert", "cherry-pick", "show", "worktree"]
const LATER_LEVELS := ["rebase", "mv", "show", "reflog", "blame", "bisect", "clean", "describe", "grep", "shortlog", "notes", "submodule", "sparse-checkout", "archive", "gc", "am", "apply", "format-patch", "range-diff", "whatchanged", "citool", "gui", "instaweb", "maintenance", "bundle", "rerere", "fsck", "prune", "ls-files", "ls-tree", "cat-file", "rev-parse", "rev-list", "for-each-ref", "symbolic-ref", "update-ref", "hash-object", "switch-branch"]
const MARKER := "<<<<<<<"
const DEFAULT_FILES := {
	"README.md": "# Who you are\nA wizard who writes things down.\n",
	"map.md": "# The way home\nFollow the road. Turn right at the river.\n",
}

var initialized := false
var cloned := false
## remote name -> url
var remotes := {}
## Commit objects: id n is objects[n - 1] = {msg, parents: Array[int], tree: {file: content}}.
var objects: Array = []
## branch name -> tip commit id (0: no commits yet)
var branches := {BRANCH: 0}
var head := BRANCH
var _previous_branch := ""
## The staging area and the files on disk: {file: content}.
var index := {}
var working := {}
## On GitHub: branch -> tip commit id, and which branches only take changes through a PR.
var remote_branches := {}
## What this computer last heard from GitHub: refs/remotes/origin/<branch>. Only fetch, pull,
## push and clone move it, so origin/main can be stale until you fetch.
var tracking := {}
var protected: Array = []
## branch -> "origin/<branch>"
var upstreams := {}
## Merge in progress: the commit being merged in, its branch name, files still in conflict
## ({file: {ours, theirs}}), and the state before the merge for --abort.
var merge_head := 0
var merge_branch := ""
var unmerged := {}
var _pre_merge := {}
## GitHub pull requests: {num, head, base, title, state: open|merged, checks: pending|pass, approved}
var prs: Array = []
## Branches GitHub refuses a force push to.
var no_force: Array = []
## git stash: newest first, each {working, index, msg} holding only the files that changed.
var stash_stack: Array = []
var stash_pops := 0
var remote_url := REMOTE_URL
## Releases and deploys: tag -> commit id (local and on GitHub), GitHub releases (tag names),
## and the realm's live version ("" until the first deploy) with each deploy's tag.
var tags := {}
var remote_tags := {}
var releases: Array = []
var deployed := ""
var deploys: Array = []
## The test realm: deploys go here first when the production realm is protected.
var staging := ""
var staging_deploys: Array = []
## Production only takes a version that is already live and healthy on staging.
var gate_staging := false
## Repository secrets the deploy needs (names), and the ones set so far.
var needs_secret := ""
var secrets: Array = []
## Git + AI: worktrees ({path: branch}), work the familiar (Claude Code) was asked to do, and what it did.
var worktrees := {}
## Branches you deleted, and the commit each pointed at.
var deleted_tips := {}
var ai_tasks := {}
var ai_edit := {}
var ai_sessions: Array = []
var ai_forks: Array = []
var ai_edits := 0
var reviewed: Array = []
## GitHub Actions: workflows by name ({file, active}), their runs (newest last) and the monthly
## minutes meter. Only levels that set "minutes" track them (pushes elsewhere wake no golems).
var actions_on := false
var workflows := {}
var runs: Array = []
var minutes_used := 0
var minutes_cap := 0
var runs_listed := false
var runs_viewed: Array = []
## A file containing this word is "cursed": CI checks fail and the deployed realm breaks.
const BUG := "CURSE"

var _out: Array = []
var _builds: Array = []

## Commits reachable from HEAD, oldest first.
var commits: Array:
	get:
		return history(tip(head))

## Commits on GitHub's main.
var pushed_commits: int:
	get:
		return history(remote_branches.get(BRANCH, 0)).size()

var upstream: String:
	get:
		return upstreams.get(head, "")
	set(value):
		if value == "":
			upstreams.erase(head)
		else:
			upstreams[head] = value

## {file: state} for every file on disk or staged, with state one of
## untracked | staged | modified | committed | conflict.
var files: Dictionary:
	get:
		var out := {}
		var tree := head_tree()
		var names: Array = working.keys()
		for f in index:
			if not f in names:
				names.append(f)
		for f in names:
			if unmerged.has(f):
				out[f] = "conflict"
			elif not index.has(f):
				out[f] = "untracked"
			elif index[f] != tree.get(f):
				out[f] = "staged"
			elif working.get(f) != index[f]:
				out[f] = "modified"
			else:
				out[f] = "committed"
		return out


func _init() -> void:
	working = DEFAULT_FILES.duplicate()


## A copy of the repository's state, to try a command without changing anything.
func copy() -> GitRepo:
	var g := GitRepo.new()
	g.initialized = initialized
	g.cloned = cloned
	g.remotes = remotes.duplicate()
	g.objects = objects.duplicate(true)
	g.branches = branches.duplicate()
	g.head = head
	g._previous_branch = _previous_branch
	g.index = index.duplicate()
	g.working = working.duplicate()
	g.after_clone = after_clone.duplicate()
	g.remote_branches = remote_branches.duplicate()
	g.tracking = tracking.duplicate()
	g.deleted_tips = deleted_tips.duplicate()
	g.protected = protected.duplicate()
	g.upstreams = upstreams.duplicate()
	g.merge_head = merge_head
	g.merge_branch = merge_branch
	g.unmerged = unmerged.duplicate(true)
	g._pre_merge = _pre_merge.duplicate(true)
	g.prs = prs.duplicate(true)
	g.no_force = no_force.duplicate()
	g.stash_stack = stash_stack.duplicate(true)
	g.stash_pops = stash_pops
	g.tags = tags.duplicate()
	g.remote_tags = remote_tags.duplicate()
	g.releases = releases.duplicate()
	g.deployed = deployed
	g.deploys = deploys.duplicate()
	g.staging = staging
	g.staging_deploys = staging_deploys.duplicate()
	g.gate_staging = gate_staging
	g.needs_secret = needs_secret
	g.secrets = secrets.duplicate()
	g.worktrees = worktrees.duplicate()
	g.ai_tasks = ai_tasks.duplicate(true)
	g.ai_edit = ai_edit.duplicate()
	g.ai_sessions = ai_sessions.duplicate()
	g.ai_forks = ai_forks.duplicate()
	g.ai_edits = ai_edits
	g.reviewed = reviewed.duplicate()
	g.actions_on = actions_on
	g.workflows = workflows.duplicate(true)
	g.runs = runs.duplicate(true)
	g.minutes_used = minutes_used
	g.minutes_cap = minutes_cap
	g.runs_listed = runs_listed
	g.runs_viewed = runs_viewed.duplicate()
	return g


## Builds a starting state for a level. Keys (all optional):
##  initialized, working {file: content}, history [{branch, from, msg, files {file: content|null}}],
##  head, remote (origin set up), pushed [branches], protected [branches], after {file: content}.
## What appears in the folder on top of a clone: work done since the last push (chapter 3).
var after_clone := {}


func setup(s: Dictionary) -> void:
	id_salt = (str(s.get("history", [])).hash() & 0xfff) if s.has("history") else 0
	if s.has("working"):
		working = s.working.duplicate()
	if s.has("on_github"):
		# No journal here at all, but GitHub has one: its commits arrive with git clone.
		id_salt = str(s.on_github).hash() & 0xfff
		working = {}
		after_clone = s.get("after_clone", {}).duplicate()
		var up := 0
		var up_tree := {}
		for c in s.on_github:
			up_tree.merge(c.files, true)
			up = _new_commit(c.msg, [up] if up > 0 else [], up_tree.duplicate())
		remote_branches[BRANCH] = up
	if not s.get("initialized", false):
		return
	initialized = true
	for c in s.get("history", []):
		var b: String = c.get("branch", BRANCH)
		if not branches.has(b):
			branches[b] = branches[c.get("from", BRANCH)]
		var tree: Dictionary = _tree_of(branches[b]).duplicate()
		for f in c.files:
			if c.files[f] == null:
				tree.erase(f)
			else:
				tree[f] = c.files[f]
		branches[b] = _new_commit(c.msg, [branches[b]] if branches[b] > 0 else [], tree)
		# A shipped version: tagged, on GitHub, released, and maybe live.
		if c.has("tag"):
			tags[c.tag] = branches[b]
			remote_tags[c.tag] = branches[b]
			releases.append(c.tag)
			if c.get("deployed", false):
				deployed = c.tag
				deploys.append(c.tag)
	# Commits made after the last push: on this computer only.
	for b in s.get("pushed", []):
		remote_branches[b] = branches[b]
		tracking[b] = branches[b]
	for c in s.get("local", []):
		var lb: String = c.get("branch", BRANCH)
		var ltree: Dictionary = _tree_of(branches[lb]).duplicate()
		for f in c.files:
			ltree[f] = c.files[f]
		branches[lb] = _new_commit(c.msg, [branches[lb]], ltree)
	ai_tasks = s.get("ai_tasks", {}).duplicate(true)
	ai_edit = s.get("ai_edit", {}).duplicate()
	gate_staging = s.get("gate_staging", false)
	needs_secret = s.get("needs_secret", "")
	for r in s.get("releases", []):
		if not r in releases:
			releases.append(r)
	head = s.get("head", BRANCH)
	var tree2 := head_tree()
	index = tree2.duplicate()
	working = tree2.duplicate()
	if s.get("remote", false):
		remotes["origin"] = REMOTE_URL
	for b in s.get("pushed", []):
		upstreams[b] = "origin/" + b
	protected = s.get("protected", []).duplicate()
	no_force = s.get("no_force", []).duplicate()
	# Work a teammate pushed that this clone hasn't seen yet.
	for c in s.get("remote_ahead", []):
		var rb: String = c.get("branch", BRANCH)
		var rt: int = remote_branches.get(rb, 0)
		var rtree: Dictionary = _tree_of(rt).duplicate()
		for f in c.files:
			if c.files[f] == null:
				rtree.erase(f)
			else:
				rtree[f] = c.files[f]
		remote_branches[rb] = _new_commit(c.msg, [rt] if rt > 0 else [], rtree)
	for f in s.get("after", {}):
		working[f] = s.after[f]
	if s.has("minutes"):
		actions_on = true
		minutes_used = int(s.minutes[0])
		minutes_cap = int(s.minutes[1])
		_find_workflows()
		for r in s.get("runs", []):
			var run: Dictionary = r.duplicate()
			run["id"] = runs.size() + 1
			runs.append(run)
	for f in s.get("staged", []):
		index[f] = working[f]


func run(line: String) -> Dictionary:
	_out = []
	_builds = []
	var result := {"ok": true, "clear": false}
	var args := tokenize(line.strip_edges())
	if args.is_empty():
		pass
	elif args[0] == "git":
		var was: Dictionary = remote_branches.duplicate()
		result.ok = _git(args.slice(1))
		if result.ok and actions_on and args.size() > 1 and args[1] == "push" and remote_branches != was:
			_actions_on_push(was)
	elif args[0] == "gh":
		result.ok = _gh(args.slice(1))
	elif args[0] == "claude":
		result.ok = _claude(args.slice(1))
	elif args[0].begins_with("/"):
		_say("%s is typed inside a Claude Code session, not in the shell." % args[0], "hint")
		if args[0] in ["/rewind", "/undo"]:
			_say("/rewind undoes the familiar's edits within a session. For history that lasts, commit with git.", "hint")
		elif args[0] == "/branch":
			_say("/branch forks the session. From the shell: claude --continue --fork-session", "hint")
		result.ok = false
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
				result.ok = _cat(args.slice(1))
			"echo":
				result.ok = _echo(args.slice(1))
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
					var near := _closest(args[0], ["git", "gh"])
					if near != "":
						_say("did you mean '%s'?" % near, "hint")
				result.ok = false
	result.lines = _out
	result.builds = _builds
	return result


## Phone keyboards "help": curly quotes, "--" turned into a dash, a capital first letter, no-break
## spaces. Real shells would choke on those too, but here they'd cost a heart for nothing.
static func phone_clean(text: String) -> String:
	var t := text
	for pair in [["\u201c", "\""], ["\u201d", "\""], ["\u201e", "\""], ["\u2018", "'"], ["\u2019", "'"],
			["\u2014", "--"], ["\u2013", "--"], ["\u00a0", " "]]:
		t = t.replace(pair[0], pair[1])
	var lead := t.strip_edges(true, false)
	for w in ["Git ", "Gh ", "GIT ", "GH ", "Claude "]:
		if lead.begins_with(w):
			t = w.to_lower() + lead.substr(w.length())
			break
	return t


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


# --- Commit graph -------------------------------------------------------------------------------

func tip(branch: String) -> int:
	return branches.get(branch, 0)


func _tree_of(id: int) -> Dictionary:
	return objects[id - 1].tree if id > 0 else {}


func head_tree() -> Dictionary:
	return _tree_of(tip(head))


func branch_tree(branch: String) -> Dictionary:
	return _tree_of(tip(branch))


func commit_msg(id: int) -> String:
	return objects[id - 1].msg if id > 0 else ""


func commit_parents(id: int) -> Array:
	return objects[id - 1].parents if id > 0 else []


func _new_commit(msg: String, parents: Array, tree: Dictionary) -> int:
	objects.append({"msg": msg, "parents": parents.duplicate(), "tree": tree.duplicate()})
	return objects.size()


## Every commit reachable from id, as a set.
func ancestors(id: int) -> Dictionary:
	var seen := {}
	var stack := [id] if id > 0 else []
	while not stack.is_empty():
		var c: int = stack.pop_back()
		if seen.has(c):
			continue
		seen[c] = true
		for p in commit_parents(c):
			stack.append(p)
	return seen


## Commits reachable from id, oldest first.
func history(id: int) -> Array:
	var ids: Array = ancestors(id).keys()
	ids.sort()
	return ids


func is_ancestor(a: int, b: int) -> bool:
	return a == 0 or ancestors(b).has(a)


func _merge_base(a: int, b: int) -> int:
	var aa := ancestors(a)
	var best := 0
	for c in ancestors(b):
		if aa.has(c) and c > best:
			best = c
	return best


func is_pushed() -> bool:
	for b in remote_branches:
		if remote_branches[b] > 0:
			return true
	return false


func staged_files() -> Array:
	var f := files
	return f.keys().filter(func(k): return f[k] == "staged")


## Tracked files taken out of the next commit (git rm, git rm --cached).
func staged_removals() -> Array:
	var tree := head_tree()
	return tree.keys().filter(func(f): return not index.has(f))


func untracked_files() -> Array:
	var f := files
	return f.keys().filter(func(k): return f[k] == "untracked" and not is_ignored(k))


## Listed in .gitignore (one name per line)?
func is_ignored(f: String) -> bool:
	var gi = working.get(".gitignore")
	if gi == null:
		return false
	for line in str(gi).split("\n"):
		var l := line.strip_edges()
		if l != "" and (l == f or (l.begins_with("*") and f.ends_with(l.substr(1)))):
			return true
	return false


## origin/<b> as this computer knows it (falls back to GitHub's for refs it never tracked).
func origin_tip(b: String) -> int:
	return int(tracking.get(b, remote_branches.get(b, 0)))


func has_origin(b: String) -> bool:
	return tracking.has(b) or remote_branches.has(b)


func _origin_names() -> Array:
	var out: Array = tracking.keys()
	for b in remote_branches:
		if not b in out:
			out.append(b)
	return out


## [lines added, lines removed] between two versions of a file (null = no file).
static func line_delta(old, new) -> Array:
	var a: Array = [] if old == null else Array(str(old).strip_edges().split("\n"))
	var b: Array = [] if new == null else Array(str(new).strip_edges().split("\n"))
	var left: Array = a.duplicate()
	var added := 0
	for l in b:
		var k := left.find(l)
		if k >= 0:
			left.remove_at(k)
		else:
			added += 1
	return [added, left.size()]


static func _stat_line(f: String, old, new) -> String:
	var d := line_delta(old, new)
	return " %s | %d %s%s" % [f, d[0] + d[1], "+".repeat(mini(d[0], 12)), "-".repeat(mini(d[1], 12))]


## Diff lines for one file: removed lines, added lines, and unchanged ones as context.
func _say_file_diff(f: String, old, new) -> void:
	_say("diff --git a/%s b/%s" % [f, f], "hint")
	var a: Array = [] if old == null else Array(str(old).strip_edges().split("\n"))
	var b: Array = [] if new == null else Array(str(new).strip_edges().split("\n"))
	for l in a:
		if not l in b:
			_say("-" + l, "err")
	for l in b:
		if l in a:
			_say(" " + l)
		else:
			_say("+" + l, "ok")


## Does this commit's snapshot carry the curse (a bug)?
func cursed(id: int) -> bool:
	for v in _tree_of(id).values():
		if str(v).contains(BUG):
			return true
	return false


func modified_files() -> Array:
	var f := files
	return f.keys().filter(func(k): return f[k] == "modified")


func merging() -> bool:
	return merge_head > 0


static func has_markers(content) -> bool:
	return content is String and (content as String).contains(MARKER)


## The next thing to try, worded as a nudge rather than the answer.
func hint() -> String:
	if not initialized:
		return "hint: this folder isn't a git repository yet. Start one with git init, or copy your empty GitHub repo down with git clone <url>."
	if merging():
		if not unmerged.is_empty():
			return "hint: finish the merge. Pick a side for each file in conflict: git checkout --ours <file> or --theirs <file>, then git add it."
		return "hint: conflicts are fixed. Finish the merge with git commit"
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


# --- git ----------------------------------------------------------------------------------------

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
	if not sub in KNOWN_SUBCOMMANDS and not sub in LATER_LEVELS:
		_say("git: '%s' is not a git command. See 'git --help'." % sub, "err")
		var near := _closest(sub, ["init", "clone", "remote", "add", "commit", "push", "status", "log", "branch", "switch", "checkout", "merge", "restore"])
		if near != "":
			_say("")
			_say("The most similar command is")
			_say("        %s" % near)
		return false
	if sub in LATER_LEVELS:
		_say("'git %s' is a real command, but this tale doesn't use it." % sub, "hint")
		_say("Type 'hint' to see what this step needs.", "hint")
		return true
	match sub:
		"tag":
			return _tag(rest)
		"cherry-pick":
			return _cherry_pick(rest)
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
			return _log(rest)
		"branch":
			return _branch(rest)
		"switch":
			return _switch(rest)
		"checkout":
			return _checkout(rest)
		"restore":
			return _restore(rest)
		"merge":
			return _merge(rest)
		"diff":
			return _diff_args(rest)
		"worktree":
			return _worktree(rest)
		"revert":
			return _revert(rest)
		"reset":
			return _reset(rest)
		"pull":
			return _pull(rest)
		"fetch":
			return _fetch(args.slice(1))
		"stash":
			return _stash(rest)
		"rm":
			return _rm(rest)
	return true


## git rm <file> (gone from disk and the next commit) / git rm --cached <file> (kept on disk,
## no longer tracked: how a sealed secret leaves the journal).
func _rm(args: Array) -> bool:
	var cached := "--cached" in args
	var files_in: Array = args.filter(func(a): return not str(a).begins_with("-"))
	if files_in.is_empty():
		_say("usage: git rm [--cached] <file>", "err")
		return false
	for f in files_in:
		if not index.has(f):
			_say("fatal: pathspec '%s' did not match any files" % f, "err")
			if working.has(f):
				_say("hint: %s isn't tracked, so there's nothing to remove from git." % f, "hint")
			return false
	for f in files_in:
		index.erase(f)
		if not cached:
			working.erase(f)
		_say("rm '%s'" % f)
	if cached:
		_say("(still on disk, no longer tracked: commit to seal that)", "hint")
	_builds.append({"kind": "rm", "files": files_in, "cached": cached})
	return true


## A commit named the ways git accepts: HEAD, HEAD~2, HEAD^, a branch, origin/<branch>, a hash.
## Returns 0 for "no such commit".
func resolve(rev: String) -> int:
	var base := rev
	var back := 0
	var tilde := rev.find("~")
	if tilde >= 0:
		base = rev.substr(0, tilde)
		var n := rev.substr(tilde + 1)
		back = int(n) if n.is_valid_int() else 1
	else:
		while base.ends_with("^"):
			base = base.trim_suffix("^")
			back += 1
	var id := 0
	if base == "HEAD" or base == "@":
		id = tip(head)
	elif branches.has(base):
		id = tip(base)
	elif base.begins_with("origin/") and has_origin(base.substr(7)):
		id = origin_tip(base.substr(7))
	elif base.length() >= 4:
		for i in range(1, objects.size() + 1):
			if short_hash(i).begins_with(base.to_lower()):
				id = i
				break
	for k in back:
		var ps := commit_parents(id)
		if ps.is_empty():
			return 0
		id = ps[0]
	return id


func _local_changes() -> Array:
	var out: Array = []
	var f := files
	for k in f:
		if f[k] in ["staged", "modified", "conflict"]:
			out.append(k)
	return out


func _revert(args: Array) -> bool:
	var positional: Array = args.filter(func(a): return not str(a).begins_with("-"))
	if positional.is_empty():
		_say("usage: git revert <commit>", "err")
		_say("hint: to undo the last commit: git revert HEAD", "hint")
		return false
	if merging():
		_say("error: Reverting is not possible because you have unmerged files.", "err")
		return false
	var id := resolve(positional[0])
	if id == 0:
		_say("fatal: bad revision '%s'" % positional[0], "err")
		return false
	if not ancestors(tip(head)).has(id):
		_say("error: commit %s is not on this branch" % short_hash(id), "err")
		return false
	var ps := commit_parents(id)
	if ps.size() > 1:
		_say("error: commit %s is a merge but no -m option was given." % short_hash(id), "err")
		return false
	var before := _tree_of(ps[0]) if not ps.is_empty() else {}
	var after := _tree_of(id)
	var now := head_tree()
	var changes := _local_changes()
	var touched: Array = []
	for f in _all_names([before, after]):
		if before.get(f) != after.get(f):
			touched.append(f)
	for f in touched:
		if f in changes:
			_say("error: your local changes would be overwritten by revert.", "err")
			_say("hint: commit your changes or stash them to proceed.", "hint")
			return false
	var tree := now.duplicate()
	for f in touched:
		if now.get(f) != after.get(f):
			_say("error: could not revert %s... %s" % [short_hash(id), commit_msg(id)], "err")
			_say("hint: %s changed again after that commit, so git can't undo it on its own." % f, "hint")
			return false
		if before.has(f):
			tree[f] = before[f]
		else:
			tree.erase(f)
	for f in touched:
		_set_file(f, tree.get(f))
	var msg := "Revert \"%s\"" % commit_msg(id)
	var nid := _new_commit(msg, [tip(head)], tree)
	branches[head] = nid
	_say("(no editor in this world: using git's revert message)", "hint")
	_say("[%s %s] %s" % [head, short_hash(nid), msg], "ok")
	_say(" %d file%s changed" % [touched.size(), "" if touched.size() == 1 else "s"])
	_builds.append({"kind": "commit", "count": commits.size(), "id": nid, "message": msg, "branch": head, "merge": false})
	_builds.append({"kind": "revert", "id": nid})
	return true


func _reset(args: Array) -> bool:
	var mode := "mixed"
	var positional: Array = []
	for a in args:
		match a:
			"--hard":
				mode = "hard"
			"--soft":
				mode = "soft"
			"--mixed":
				mode = "mixed"
			"--":
				pass
			_:
				if not str(a).begins_with("-"):
					positional.append(a)
	# git reset <file>: unstage it.
	if not positional.is_empty() and _known_file(positional[0]) and resolve(positional[0]) == 0:
		return _restore_paths(positional, "", true)
	var target := "HEAD" if positional.is_empty() else str(positional[0])
	var id := resolve(target)
	if id == 0:
		_say("fatal: ambiguous argument '%s': unknown revision or path not in the working tree." % target, "err")
		if target.begins_with("HEAD~"):
			_say("hint: this branch doesn't have that many commits (see git log --oneline)", "hint")
		return false
	var tree := _tree_of(id)
	var old_tree := head_tree()
	branches[head] = id
	merge_head = 0
	merge_branch = ""
	unmerged = {}
	_pre_merge = {}
	if mode == "soft":
		pass
	elif mode == "mixed":
		index = tree.duplicate()
		var changed: Array = []
		for f in _all_names([working, tree]):
			if working.has(f) and tree.has(f) and working.get(f) != tree.get(f):
				changed.append(f)
		if not changed.is_empty():
			_say("Unstaged changes after reset:")
			for f in changed:
				_say("M\t%s" % f)
		var loose: Array = _all_names([working]).filter(func(f): return old_tree.has(f) and not tree.has(f))
		if not loose.is_empty():
			_say("(%s no longer tracked: they're untracked files now)" % ", ".join(loose), "hint")
	else:
		# --hard: tracked files go back to the commit; untracked files stay.
		for f in _all_names([old_tree, tree, index]):
			_set_file(f, tree.get(f))
		_say("HEAD is now at %s %s" % [short_hash(id), commit_msg(id)], "ok")
	_builds.append({"kind": "reset", "mode": mode, "id": id})
	return true


## git fetch: hear what GitHub has without touching your branches.
func _fetch(_args: Array) -> bool:
	if remotes.is_empty():
		_say("fatal: 'origin' does not appear to be a git repository", "err")
		return false
	var news: Array = []
	for b in remote_branches:
		var old := int(tracking.get(b, 0))
		var now := int(remote_branches[b])
		if old != now:
			news.append([b, old, now])
		tracking[b] = now
	_say("From github.com:you/%s" % PROJECT)
	if news.is_empty():
		_say("(nothing new: origin's branches are as you last saw them)", "hint")
	for n in news:
		if int(n[1]) == 0:
			_say(" * [new branch]      %s -> origin/%s" % [n[0], n[0]], "ok")
		else:
			_say("   %s..%s  %s -> origin/%s" % [short_hash(n[1]), short_hash(n[2]), n[0], n[0]], "ok")
	if not news.is_empty():
		_say("(your own branches didn't move: merge origin/<branch> or git pull to bring the pages in)", "hint")
	_builds.append({"kind": "fetch"})
	return true


func _pull(args: Array) -> bool:
	if remotes.is_empty():
		_say("fatal: No remote repository specified.  Please, specify either a URL or a", "err")
		_say("remote name from which new revisions should be fetched.", "err")
		return false
	var positional: Array = args.filter(func(a): return not str(a).begins_with("-"))
	var branch := ""
	if positional.size() >= 2:
		branch = positional[1]
	elif upstream != "":
		branch = upstream.get_slice("/", 1)
	else:
		_say("There is no tracking information for the current branch.", "err")
		_say("Please specify which branch you want to merge with.")
		_say("    git pull origin %s" % head)
		return false
	if not remote_branches.has(branch):
		_say("fatal: couldn't find remote ref %s" % branch, "err")
		return false
	var theirs: int = remote_branches[branch]
	tracking[branch] = theirs
	_say("From github.com:you/%s" % PROJECT)
	if "--rebase" in args or "-r" in args:
		_say("(this tale doesn't replay commits: git pull merges here, even with --rebase)", "hint")
	_say(" * branch            %s     -> FETCH_HEAD" % branch)
	if is_ancestor(theirs, tip(head)):
		_say("Already up to date.")
		return true
	if not is_ancestor(tip(head), theirs):
		_say("(pull.rebase is false here, so git pull merges)", "hint")
	return _merge_id(theirs, "origin/" + branch, false, "Merge branch '%s' of github.com:you/%s" % [branch, PROJECT])


func _stash(args: Array) -> bool:
	var sub: String = args[0] if not args.is_empty() else "push"
	match sub:
		"push", "save", "-u":
			var changed: Array = _local_changes()
			if changed.is_empty():
				_say("No local changes to save")
				return true
			var tree := head_tree()
			var entry := {"working": {}, "index": {}, "msg": "WIP on %s: %s %s" % [head, short_hash(tip(head)), commit_msg(tip(head))]}
			for f in changed:
				entry.working[f] = working.get(f)
				entry.index[f] = index.get(f)
				_set_file(f, tree.get(f))
			stash_stack.push_front(entry)
			_say("Saved working directory and index state %s" % entry.msg, "ok")
			_builds.append({"kind": "stash"})
			return true
		"list":
			for i in stash_stack.size():
				_say("stash@{%d}: %s" % [i, stash_stack[i].msg])
			return true
		"pop", "apply":
			if stash_stack.is_empty():
				_say("error: No stash entries found.", "err")
				return false
			var entry2: Dictionary = stash_stack[0]
			var blocked: Array = []
			for f in entry2.working:
				if f in _local_changes():
					blocked.append(f)
			if not blocked.is_empty():
				_say("error: Your local changes to the following files would be overwritten by merge:", "err")
				for f in blocked:
					_say("        %s" % f, "err")
				_say("Please commit your changes or stash them before you merge.", "err")
				return false
			for f in entry2.working:
				if entry2.working[f] == null:
					working.erase(f)
				else:
					working[f] = entry2.working[f]
				if entry2.index[f] != head_tree().get(f) and entry2.index[f] != null:
					index[f] = entry2.index[f]
			_say("On branch %s" % head)
			_say("Changes not staged for commit:")
			for f in entry2.working:
				_say("        modified:   %s" % f, "err")
			# Brought back either way (apply just keeps the entry in the list too).
			stash_pops += 1
			if sub == "pop":
				stash_stack.pop_front()
				_say("Dropped refs/stash@{0}", "ok")
			_builds.append({"kind": "stash_pop"})
			return true
		"drop", "clear":
			if stash_stack.is_empty():
				_say("error: No stash entries found.", "err")
				return false
			stash_stack.pop_front()
			_say("Dropped refs/stash@{0}")
			return true
	_say("error: unknown subcommand: %s" % sub, "err")
	_say("usage: git stash [push | pop | list | drop]")
	return false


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
	if positional.size() > 1:
		_say("hint: in this tale you clone right into your camp. Leave out the folder name: git clone %s" % url, "hint")
		return false
	if not _url_matches(url):
		_say("Cloning into '%s'..." % _repo_name(url))
		_say("remote: Repository not found.", "err")
		_say("fatal: repository '%s' not found" % url, "err")
		_say("hint: your GitHub repo lives at %s" % REMOTE_URL, "hint")
		return false
	initialized = true
	cloned = true
	remotes["origin"] = url
	tracking = remote_branches.duplicate()
	upstreams[BRANCH] = "origin/" + BRANCH
	_say("Cloning into '%s'..." % PROJECT)
	if remote_branches.has(BRANCH):
		branches[BRANCH] = remote_branches[BRANCH]
		index = head_tree().duplicate()
		working = index.duplicate()
		working.merge(after_clone, true)
	if remote_branches.is_empty():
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
			for b in upstreams.keys():
				if str(upstreams[b]).begins_with(args[1] + "/"):
					upstreams.erase(b)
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
	var known: Array = working.keys()
	for f in index:
		if not f in known:
			known.append(f)
	var targets: Array = []
	for a in args:
		if a in [".", "-A", "--all", "*", ":/"]:
			for f in known:
				if not f in targets and not (is_ignored(f) and not index.has(f)):
					targets.append(f)
		elif str(a).begins_with("-"):
			continue
		elif str(a).contains("*") or str(a).contains("?"):
			var hit := false
			for f in known:
				if str(f).match(a) and not f in targets and not (is_ignored(f) and not index.has(f)):
					targets.append(f)
					hit = true
			if not hit:
				_say("fatal: pathspec '%s' did not match any files" % a, "err")
				return false
		elif a in known:
			if is_ignored(a) and not index.has(a) and not "-f" in args:
				_say("The following paths are ignored by one of your .gitignore files:", "err")
				_say(a, "err")
				_say("hint: Use -f if you really want to add them.", "hint")
				return false
			if not a in targets:
				targets.append(a)
		else:
			_say("fatal: pathspec '%s' did not match any files" % a, "err")
			if _closest(a, known) != "":
				_say("hint: the files here are %s (names are case sensitive)" % ", ".join(known), "hint")
			return false
	# The game won't let a file with conflict markers be marked as fixed (git would, and you'd
	# commit the markers).
	for f in targets:
		if has_markers(working.get(f)):
			_say("hint: %s still has conflict markers (<<<<<<< ======= >>>>>>>) in it." % f, "hint")
			_say("hint: pick a side first: git checkout --ours %s  or  git checkout --theirs %s" % [f, f], "hint")
			return false
	var newly: Array = []
	var before := files
	for f in targets:
		var was: String = before.get(f, "")
		if not working.has(f):
			if index.has(f):
				index.erase(f)
				newly.append(f)
			continue
		if index.get(f) != working[f] or was == "conflict":
			index[f] = working[f]
			newly.append(f)
		if unmerged.has(f):
			unmerged.erase(f)
	if not newly.is_empty():
		_say("(staged: %s)" % ", ".join(newly), "ok")
		_builds.append({"kind": "add", "files": newly})
	return true


func _commit(args: Array) -> bool:
	var message := ""
	var has_m := false
	var all := false
	var i := 0
	while i < args.size():
		var a: String = args[i]
		if a == "-m" or a == "--message" or a == "-am":
			has_m = true
			all = all or a == "-am"
			if i + 1 >= args.size():
				_say("error: switch `m' requires a value", "err")
				return false
			if message == "":
				message = args[i + 1]
			i += 2
			continue
		if a == "-a" or a == "--all":
			all = true
		elif a == "--no-edit":
			pass
		elif a.begins_with("-m") and a.length() > 2:
			has_m = true
			message = a.substr(2)
		elif a.begins_with("--message="):
			has_m = true
			message = a.substr(10)
		i += 1
	if merging() and not unmerged.is_empty():
		_say("error: Committing is not possible because you have unmerged files.", "err")
		_say("hint: Fix them up in the work tree, and then use 'git add <file>'", "hint")
		_say("hint: as appropriate to mark resolution and make a commit.", "hint")
		_say("fatal: Exiting because of an unresolved conflict.", "err")
		return false
	if all:
		for f in modified_files():
			index[f] = working[f]
	var staged := staged_files()
	staged.append_array(staged_removals())
	if staged.is_empty() and not merging():
		_say("On branch %s" % head)
		if commits.is_empty():
			_say("")
			_say("Initial commit")
		_say("")
		if not untracked_files().is_empty() or not modified_files().is_empty():
			_say("nothing added to commit but untracked files present (use \"git add\" to track)", "err")
		else:
			_say("nothing to commit, working tree clean")
		return false
	if not has_m:
		if merging():
			# git would open an editor with this message ready; there's no editor here.
			message = "Merge branch '%s'" % merge_branch
			_say("(no editor in this world: using git's merge message)", "hint")
		else:
			_say("hint: there's no text editor in this world.", "hint")
			_say("hint: write the message inline: git commit -m \"your message\"", "hint")
			return false
	if message.strip_edges().is_empty():
		_say("Aborting commit due to empty commit message.", "err")
		return false
	var parents: Array = []
	if tip(head) > 0:
		parents.append(tip(head))
	var was_merge := merging()
	if was_merge:
		parents.append(merge_head)
	var root := " (root-commit)" if parents.is_empty() else ""
	var id := _new_commit(message, parents, index)
	branches[head] = id
	var count := staged.size()
	merge_head = 0
	merge_branch = ""
	unmerged = {}
	_pre_merge = {}
	_say("[%s%s %s] %s" % [head, root, short_hash(id), message], "ok")
	if count > 0:
		var ins := 0
		var dels := 0
		var prev := _tree_of(parents[0]) if not parents.is_empty() else {}
		for f in staged:
			var d := line_delta(prev.get(f), index.get(f))
			ins += d[0]
			dels += d[1]
		var stat := " %d file%s changed" % [count, "" if count == 1 else "s"]
		if ins > 0:
			stat += ", %d insertion%s(+)" % [ins, "" if ins == 1 else "s"]
		if dels > 0:
			stat += ", %d deletion%s(-)" % [dels, "" if dels == 1 else "s"]
		_say(stat)
	_builds.append({"kind": "commit", "count": commits.size(), "id": id, "message": message, "branch": head, "merge": was_merge})
	return true


func _push(args: Array) -> bool:
	var set_upstream := false
	var force := false
	var positional: Array = []
	for a in args:
		if a in ["-u", "--set-upstream"]:
			set_upstream = true
		elif a in ["-f", "--force", "--force-with-lease"]:
			force = true
		elif str(a).begins_with("-"):
			continue
		else:
			positional.append(a)
	if "--tags" in args or (positional.size() > 1 and tags.has(positional[1])):
		return _push_tags(positional, "--tags" in args)
	var remote_name := ""
	var branch := head
	if positional.is_empty():
		if remotes.is_empty():
			_say("fatal: No configured push destination.", "err")
			_say("Either specify the URL from the command-line or configure a remote repository using")
			_say("")
			_say("    git remote add <name> <url>")
			return false
		if upstream == "":
			_say("fatal: The current branch %s has no upstream branch." % head, "err")
			_say("To push the current branch and set the remote as upstream, use")
			_say("")
			_say("    git push --set-upstream %s %s" % [remotes.keys()[0], head])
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
	if branch == "HEAD":
		branch = head
	var url: String = remotes[remote_name]
	if not branches.has(branch) or tip(branch) == 0:
		_say("error: src refspec %s does not match any" % branch, "err")
		_say("error: failed to push some refs to '%s'" % url, "err")
		if branch == "master":
			_say("hint: this repo's branch is called main, not master.", "hint")
		elif tip(head) == 0:
			_say("hint: there's nothing to push yet. Make a commit first.", "hint")
		else:
			_say("hint: your branches are: %s (see git branch)" % ", ".join(branches.keys()), "hint")
		return false
	if not _url_matches(url):
		_say("remote: Repository not found.", "err")
		_say("fatal: repository '%s' not found" % url, "err")
		_say("hint: check the address with git remote -v", "hint")
		return false
	var local_tip := tip(branch)
	var remote_tip: int = remote_branches.get(branch, 0)
	if remote_tip == local_tip:
		tracking[branch] = local_tip
		_say("Everything up-to-date")
		if set_upstream:
			upstreams[branch] = "%s/%s" % [remote_name, branch]
		return true
	if not is_ancestor(remote_tip, local_tip) and force:
		if branch in no_force or branch in protected:
			_say("remote: error: GH006: Protected branch update failed for refs/heads/%s." % branch, "err")
			_say("remote: error: Cannot force-push to this branch", "err")
			_say("To %s" % url)
			_say(" ! [remote rejected] %s -> %s (protected branch hook declined)" % [branch, branch], "err")
			_say("hint: others already have those commits. Undo with a new commit instead: git revert", "hint")
			return false
		_say("To %s" % url)
		_say(" + %s...%s %s -> %s (forced update)" % [short_hash(remote_tip), short_hash(local_tip), branch, branch], "ok")
		remote_branches[branch] = local_tip
		tracking[branch] = local_tip
		_builds.append({"kind": "push", "branch": branch})
		return true
	if not is_ancestor(remote_tip, local_tip) and is_ancestor(local_tip, remote_tip):
		_say("To %s" % url)
		_say(" ! [rejected]        %s -> %s (non-fast-forward)" % [branch, branch], "err")
		_say("error: failed to push some refs to '%s'" % url, "err")
		_say("hint: Updates were rejected because the tip of your current branch is behind", "hint")
		_say("hint: its remote counterpart. If you meant to undo a pushed commit, use git revert.", "hint")
		return false
	if not is_ancestor(remote_tip, local_tip):
		_say("To %s" % url)
		_say(" ! [rejected]        %s -> %s (fetch first)" % [branch, branch], "err")
		_say("error: failed to push some refs to '%s'" % url, "err")
		_say("hint: Updates were rejected because the remote contains work that you do not", "hint")
		_say("hint: have locally. Integrate the remote changes (e.g. 'git pull ...') before pushing again.", "hint")
		return false
	var objects_n := history(local_tip).size() * 3 + 2
	_say("Enumerating objects: %d, done." % objects_n)
	_say("Writing objects: 100%% (%d/%d), done." % [objects_n, objects_n])
	if branch in protected:
		_say("remote: error: GH006: Protected branch update failed for refs/heads/%s." % branch, "err")
		_say("remote: error: Changes must be made through a pull request.", "err")
		_say("To %s" % url)
		_say(" ! [remote rejected] %s -> %s (protected branch hook declined)" % [branch, branch], "err")
		_say("error: failed to push some refs to '%s'" % url, "err")
		_say("hint: push your own branch instead, then open a pull request.", "hint")
		return false
	if branch != BRANCH and remote_tip == 0:
		_say("remote:")
		_say("remote: Create a pull request for '%s' on GitHub by visiting:" % branch)
		_say("remote:      https://github.com/you/%s/pull/new/%s" % [PROJECT, branch])
		_say("remote:")
	_say("To %s" % url)
	if remote_tip == 0:
		_say(" * [new branch]      %s -> %s" % [branch, branch], "ok")
	else:
		_say("   %s..%s  %s -> %s" % [short_hash(remote_tip), short_hash(local_tip), branch, branch], "ok")
	if set_upstream:
		upstreams[branch] = "%s/%s" % [remote_name, branch]
		_say("branch '%s' set up to track '%s/%s'." % [branch, remote_name, branch])
	remote_branches[branch] = local_tip
	tracking[branch] = local_tip
	_builds.append({"kind": "push", "branch": branch})
	return true


func _status() -> void:
	_say("On branch %s" % head)
	var up := upstream
	if up != "":
		var rb: String = up.get_slice("/", 1)
		var rt: int = origin_tip(rb)
		if rt > 0 or is_pushed():
			var ahead := history(tip(head)).size() - history(rt).size()
			if tip(head) == rt:
				_say("Your branch is up to date with '%s'." % up)
			elif is_ancestor(tip(head), rt):
				var behind := history(rt).size() - history(tip(head)).size()
				_say("Your branch is behind '%s' by %d commit%s, and can be fast-forwarded." % [up, behind, "" if behind == 1 else "s"])
				_say("  (use \"git pull\" to update your local branch)")
			elif not is_ancestor(rt, tip(head)):
				_say("Your branch and '%s' have diverged." % up)
				_say("  (use \"git pull\" to merge the remote branch into yours)")
			elif ahead > 0:
				_say("Your branch is ahead of '%s' by %d commit%s." % [up, ahead, "" if ahead == 1 else "s"])
				_say("  (use \"git push\" to publish your local commits)")
	if commits.is_empty():
		_say("")
		_say("No commits yet")
	var state := files
	var tree := head_tree()
	if merging():
		if not unmerged.is_empty():
			_say("You have unmerged paths.")
			_say("  (fix conflicts and run \"git commit\")")
			_say("  (use \"git merge --abort\" to abort the merge)")
		else:
			_say("All conflicts fixed but you are still merging.")
			_say("  (use \"git commit\" to conclude merge)")
	var staged := state.keys().filter(func(f): return state[f] == "staged")
	if not staged.is_empty():
		_say("")
		_say("Changes to be committed:")
		_say("  (use \"git restore --staged <file>...\" to unstage)")
		for f in staged:
			_say("        %s   %s" % ["modified:" if tree.has(f) else "new file:", f], "ok")
	for f in staged_removals():
		if staged.is_empty():
			_say("")
			_say("Changes to be committed:")
		staged.append(f)
		_say("        deleted:    %s" % f, "ok")
	if not unmerged.is_empty():
		_say("")
		_say("Unmerged paths:")
		_say("  (use \"git add <file>...\" to mark resolution)")
		for f in unmerged:
			_say("        both modified:   %s" % f, "err")
	var modified := state.keys().filter(func(f): return state[f] == "modified")
	if not modified.is_empty():
		_say("")
		_say("Changes not staged for commit:")
		_say("  (use \"git add <file>...\" to update what will be committed)")
		_say("  (use \"git restore <file>...\" to discard changes in working directory)")
		for f in modified:
			_say("        modified:   %s" % f, "err")
	var untracked := state.keys().filter(func(f): return state[f] == "untracked")
	if not untracked.is_empty():
		_say("")
		_say("Untracked files:")
		_say("  (use \"git add <file>...\" to include in what will be committed)")
		for f in untracked:
			_say("        %s" % f, "err")
	if staged.is_empty() and untracked.is_empty() and modified.is_empty() and unmerged.is_empty() and not merging():
		_say("")
		_say("nothing to commit, working tree clean")


func _refs_at(id: int) -> String:
	var refs: Array = []
	for b in branches:
		if branches[b] == id:
			refs.append("HEAD -> " + b if b == head else b)
	for b in _origin_names():
		if origin_tip(b) == id:
			refs.append("origin/" + b)
	# HEAD -> first.
	refs.sort_custom(func(a, b): return str(a).begins_with("HEAD") and not str(b).begins_with("HEAD"))
	return "" if refs.is_empty() else " (%s)" % ", ".join(refs)


func _log(args: Array) -> bool:
	var oneline := "--oneline" in args
	var start := tip(head)
	var which := head
	var all := "--all" in args
	for a in args:
		if not str(a).begins_with("-"):
			if branches.has(a):
				start = tip(a)
				which = a
			elif a.begins_with("origin/") and has_origin(a.substr(7)):
				start = origin_tip(a.substr(7))
				which = a
			else:
				_say("fatal: ambiguous argument '%s': unknown revision or path not in the working tree." % a, "err")
				return false
	if start == 0 and not all:
		_say("fatal: your current branch '%s' does not have any commits yet" % which, "err")
		return false
	var ids := history(start)
	if all:
		var seen := {}
		for b in branches:
			for c in history(branches[b]):
				seen[c] = true
		ids = seen.keys()
		ids.sort()
	for k in range(ids.size() - 1, -1, -1):
		var id: int = ids[k]
		var msg := commit_msg(id)
		if oneline:
			_say("%s%s %s" % [short_hash(id), _refs_at(id), msg], "hint")
			continue
		_say("commit %s%s" % [short_hash(id), _refs_at(id)], "hint")
		var ps := commit_parents(id)
		if ps.size() > 1:
			_say("Merge: %s %s" % [short_hash(ps[0]), short_hash(ps[1])])
		_say("    %s" % msg)
	return true


# --- Branches -----------------------------------------------------------------------------------

func _branch(args: Array) -> bool:
	var positional: Array = args.filter(func(a): return not str(a).begins_with("-"))
	var flags: Array = args.filter(func(a): return str(a).begins_with("-"))
	if positional.is_empty() or "--list" in flags:
		for b in branches:
			_say(("* " if b == head else "  ") + b, "ok" if b == head else "out")
		if "-a" in flags or "-r" in flags:
			for b in remote_branches:
				_say("  remotes/origin/" + b, "err")
		return true
	if "-d" in flags or "-D" in flags or "--delete" in flags:
		var name: String = positional[0]
		if not branches.has(name):
			_say("error: branch '%s' not found" % name, "err")
			return false
		if name == head:
			_say("error: cannot delete branch '%s' used by worktree at '/home/you/%s'" % [name, PROJECT], "err")
			return false
		for wp in worktrees:
			if worktrees[wp] == name:
				_say("error: cannot delete branch '%s' used by worktree at '/home/you/%s/%s'" % [name, PROJECT, wp], "err")
				_say("hint: remove the worktree first: git worktree remove %s" % wp, "hint")
				return false
		if not ("-D" in flags) and not is_ancestor(tip(name), tip(head)):
			_say("error: the branch '%s' is not fully merged." % name, "err")
			_say("hint: If you are sure you want to delete it, run 'git branch -D %s'" % name, "hint")
			return false
		_say("Deleted branch %s (was %s)." % [name, short_hash(tip(name))])
		deleted_tips[name] = tip(name)
		branches.erase(name)
		upstreams.erase(name)
		_builds.append({"kind": "branch_deleted", "name": name})
		return true
	if "-m" in flags or "-M" in flags:
		var old := head if positional.size() == 1 else str(positional[0])
		var new_name: String = positional[positional.size() - 1]
		if not branches.has(old):
			_say("error: refname refs/heads/%s not found" % old, "err")
			return false
		branches[new_name] = branches[old]
		branches.erase(old)
		if head == old:
			head = new_name
		return true
	return _create_branch(positional[0])


func _create_branch(name: String) -> bool:
	if tip(head) == 0:
		_say("fatal: not a valid object name: '%s'" % head, "err")
		_say("hint: make a commit first. A branch has to start from a commit.", "hint")
		return false
	if branches.has(name):
		_say("fatal: a branch named '%s' already exists" % name, "err")
		return false
	if not _valid_branch_name(name):
		_say("fatal: '%s' is not a valid branch name" % name, "err")
		return false
	branches[name] = tip(head)
	_builds.append({"kind": "branch", "name": name})
	return true


static func _valid_branch_name(name: String) -> bool:
	if name.is_empty() or name.begins_with("-") or name.ends_with("/") or name.ends_with(".") or name.contains(".."):
		return false
	for ch in ["~", "^", ":", "?", "*", "[", "\\", " "]:
		if name.contains(ch):
			return false
	return true


func _switch(args: Array) -> bool:
	if args.is_empty():
		_say("fatal: missing branch or commit argument", "err")
		return false
	var create := ""
	var target := ""
	var i := 0
	while i < args.size():
		var a: String = args[i]
		if a in ["-c", "-C", "--create"]:
			if i + 1 >= args.size():
				_say("error: switch `c' requires a value", "err")
				return false
			create = args[i + 1]
			i += 2
			continue
		if not a.begins_with("-") or a == "-":
			target = a
		i += 1
	if create != "":
		return _switch_new(create, "switch")
	return _switch_to(target, "switch")


func _switch_new(name: String, how: String) -> bool:
	if merging():
		_say("fatal: cannot switch branch while merging", "err")
		_say("Consider \"git merge --quit\" or \"git worktree add\".")
		return false
	if not _create_branch(name):
		return false
	_previous_branch = head
	head = name
	_say("Switched to a new branch '%s'" % name, "ok")
	_builds.append({"kind": "switch", "branch": name, "how": how})
	return true


func _switch_to(target: String, how: String) -> bool:
	if target == "-":
		if _previous_branch == "":
			_say("fatal: invalid reference: @{-1}", "err")
			return false
		target = _previous_branch
	if not branches.has(target):
		if remote_branches.has(target):
			# git switch <name> makes a local branch from origin/<name> when there's one.
			branches[target] = remote_branches[target]
			upstreams[target] = "origin/" + target
			_say("branch '%s' set up to track 'origin/%s'." % [target, target])
		else:
			if how == "switch":
				_say("fatal: invalid reference: %s" % target, "err")
			else:
				_say("error: pathspec '%s' did not match any file(s) known to git" % target, "err")
			var near := _closest(target, branches.keys())
			if near != "":
				_say("hint: did you mean %s? (see git branch)" % near, "hint")
			else:
				_say("hint: make it first with git %s" % ("switch -c " + target if how == "switch" else "checkout -b " + target), "hint")
			return false
	if target == head:
		_say("Already on '%s'" % head)
		return true
	if merging():
		_say("error: you need to resolve your current index first", "err")
		for f in unmerged:
			_say("%s: needs merge" % f, "err")
		return false
	var old_tree := head_tree()
	var new_tree := branch_tree(target)
	var blocked: Array = []
	for f in _all_names([working, index, old_tree, new_tree]):
		if old_tree.get(f) == new_tree.get(f):
			continue
		var dirty: bool = working.get(f) != old_tree.get(f) or index.get(f) != old_tree.get(f)
		if dirty and working.get(f) != new_tree.get(f):
			blocked.append(f)
	if not blocked.is_empty():
		_say("error: Your local changes to the following files would be overwritten by checkout:", "err")
		for f in blocked:
			_say("        %s" % f, "err")
		_say("Please commit your changes or stash them before you switch branches.", "err")
		_say("Aborting", "err")
		return false
	for f in _all_names([old_tree, new_tree]):
		if old_tree.get(f) == new_tree.get(f):
			continue
		if new_tree.has(f):
			working[f] = new_tree[f]
			index[f] = new_tree[f]
		else:
			working.erase(f)
			index.erase(f)
	_previous_branch = head
	head = target
	_say("Switched to branch '%s'" % target, "ok")
	var up := upstream
	if up != "" and origin_tip(target) == tip(target):
		_say("Your branch is up to date with '%s'." % up)
	_builds.append({"kind": "switch", "branch": target, "how": how})
	return true


static func _all_names(trees: Array) -> Array:
	var names: Array = []
	for t in trees:
		for f in t:
			if not f in names:
				names.append(f)
	return names


func _checkout(args: Array) -> bool:
	if args.is_empty():
		_say("(nothing to check out: name a branch or a file)", "hint")
		return true
	if args[0] in ["-b", "-B"]:
		if args.size() < 2:
			_say("error: switch `b' requires a value", "err")
			return false
		return _switch_new(args[1], "checkout")
	var side := ""
	var paths: Array = []
	var after_dashes := false
	for a in args:
		if a == "--":
			after_dashes = true
		elif a in ["--ours", "--theirs"] and not after_dashes:
			side = a.substr(2)
		elif not str(a).begins_with("-") or after_dashes:
			paths.append(a)
	if side == "" and paths.size() == 1 and paths[0] != "." and not after_dashes and (branches.has(paths[0]) or remote_branches.has(paths[0]) or not _known_file(paths[0])):
		return _switch_to(paths[0], "checkout")
	return _restore_paths(paths, side, false)


func _restore(args: Array) -> bool:
	var side := ""
	var staged := false
	var paths: Array = []
	for a in args:
		if a in ["--ours", "--theirs"]:
			side = a.substr(2)
		elif a in ["--staged", "-S"]:
			staged = true
		elif not str(a).begins_with("-"):
			paths.append(a)
	if paths.is_empty():
		_say("fatal: you must specify path(s) to restore", "err")
		return false
	return _restore_paths(paths, side, staged)


func _known_file(f: String) -> bool:
	return working.has(f) or index.has(f) or head_tree().has(f)


## checkout/restore of files: discard changes, unstage, or pick a side of a conflict.
func _restore_paths(paths: Array, side: String, staged: bool) -> bool:
	if paths.size() == 1 and paths[0] == ".":
		paths = _all_names([working, index])
	for f in paths:
		if not _known_file(f):
			_say("error: pathspec '%s' did not match any file(s) known to git" % f, "err")
			return false
	for f in paths:
		if side != "":
			if not unmerged.has(f):
				_say("error: path '%s' does not have %s version" % [f, "our" if side == "ours" else "their"], "err")
				if not merging():
					_say("hint: --ours and --theirs are for picking a side during a merge conflict.", "hint")
				return false
			working[f] = unmerged[f][side]
			var who := head if side == "ours" else merge_branch
			_say("(%s now has the %s version, from %s)" % [f, side, who], "ok")
			_say("hint: mark it fixed with git add %s" % f, "hint")
			_builds.append({"kind": "edit", "file": f, "side": side})
		elif staged:
			var t := head_tree()
			if t.has(f):
				index[f] = t[f]
			else:
				index.erase(f)
			_builds.append({"kind": "unstage", "file": f})
		else:
			if unmerged.has(f):
				_say("error: path '%s' is unmerged" % f, "err")
				_say("hint: pick a side with --ours or --theirs", "hint")
				return false
			if index.has(f):
				working[f] = index[f]
				_builds.append({"kind": "edit", "file": f})
	return true


func _merge(args: Array) -> bool:
	if "--abort" in args:
		if not merging():
			_say("fatal: There is no merge to abort (MERGE_HEAD missing).", "err")
			return false
		working = _pre_merge.working.duplicate()
		index = _pre_merge.index.duplicate()
		merge_head = 0
		merge_branch = ""
		unmerged = {}
		_pre_merge = {}
		_say("(merge aborted: everything is back the way it was)", "ok")
		_builds.append({"kind": "merge_abort"})
		return true
	if "--continue" in args:
		return _commit([])
	var no_ff := "--no-ff" in args
	var positional: Array = args.filter(func(a): return not str(a).begins_with("-"))
	if positional.is_empty():
		_say("fatal: No remote for the current branch.", "err")
		_say("hint: name the branch to bring in: git merge <branch>", "hint")
		_merge_direction_hint(head)
		return false
	if merging():
		_say("error: Merging is not possible because you have unmerged files.", "err")
		_say("hint: Fix them up in the work tree, and then use 'git add <file>'", "hint")
		_say("fatal: Exiting because of an unresolved conflict.", "err")
		return false
	var name: String = positional[0]
	var theirs_id := 0
	if branches.has(name):
		theirs_id = tip(name)
	elif name.begins_with("origin/") and has_origin(name.substr(7)):
		theirs_id = origin_tip(name.substr(7))
	else:
		_say("merge: %s - not something we can merge" % name, "err")
		var near := _closest(name, branches.keys())
		if near != "":
			_say("")
			_say("Did you mean this?")
			_say("        %s" % near)
		return false
	return _merge_id(theirs_id, name, no_ff, "Merge branch '%s'" % name)


func _merge_id(theirs_id: int, name: String, no_ff: bool, merge_msg: String) -> bool:
	var ours_id := tip(head)
	if is_ancestor(theirs_id, ours_id):
		_say("Already up to date.")
		_merge_direction_hint(name)
		return true
	var ours := head_tree()
	var theirs := _tree_of(theirs_id)
	var base := _tree_of(_merge_base(ours_id, theirs_id))
	# Local changes in the way?
	var in_the_way: Array = []
	for f in _all_names([ours, theirs]):
		if ours.get(f) != theirs.get(f) and (working.get(f) != ours.get(f) or index.get(f) != ours.get(f)):
			in_the_way.append(f)
	if not in_the_way.is_empty():
		_say("error: Your local changes to the following files would be overwritten by merge:", "err")
		for f in in_the_way:
			_say("        %s" % f, "err")
		_say("Please commit your changes or stash them before you merge.", "err")
		_say("Aborting", "err")
		return false
	var changed: Array = []
	for f in _all_names([ours, theirs]):
		if ours.get(f) != theirs.get(f):
			changed.append(f)
	if is_ancestor(ours_id, theirs_id) and not no_ff:
		_say("Updating %s..%s" % [short_hash(ours_id), short_hash(theirs_id)])
		_say("Fast-forward", "ok")
		for f in changed:
			_say(_stat_line(f, ours.get(f), theirs.get(f)))
		_say(" %d file%s changed" % [changed.size(), "" if changed.size() == 1 else "s"])
		for f in changed:
			_set_file(f, theirs.get(f))
		branches[head] = theirs_id
		_builds.append({"kind": "merge", "branch": name, "ff": true})
		return true
	_pre_merge = {"working": working.duplicate(), "index": index.duplicate()}
	var conflicts: Array = []
	for f in _all_names([base, ours, theirs]):
		var b = base.get(f)
		var o = ours.get(f)
		var t = theirs.get(f)
		if o == t or t == b:
			continue
		if o == b:
			_set_file(f, t)
			continue
		# Both sides changed it differently.
		_say("Auto-merging %s" % f)
		_say("CONFLICT (content): Merge conflict in %s" % f, "err")
		var oc: String = o if o != null else ""
		var tc: String = t if t != null else ""
		working[f] = "%s HEAD\n%s=======\n%s>>>>>>> %s\n" % [MARKER, oc, tc, name]
		unmerged[f] = {"ours": oc, "theirs": tc}
		conflicts.append(f)
	merge_head = theirs_id
	merge_branch = name
	if not conflicts.is_empty():
		_say("Automatic merge failed; fix conflicts and then commit the result.", "err")
		_builds.append({"kind": "conflict", "branch": name, "files": conflicts})
		return true
	# A clean three-way merge makes a merge commit; git would open an editor for its message.
	_say("(no editor in this world: using git's merge message)", "hint")
	_say("Merge made by the 'ort' strategy.", "ok")
	for f in changed:
		if ours.get(f) != index.get(f):
			_say(_stat_line(f, ours.get(f), index.get(f)))
	var id := _new_commit(merge_msg, [ours_id, theirs_id], index)
	branches[head] = id
	merge_head = 0
	merge_branch = ""
	_pre_merge = {}
	_builds.append({"kind": "merge", "branch": name, "ff": false})
	return true


func _set_file(f: String, content) -> void:
	if content == null:
		working.erase(f)
		index.erase(f)
	else:
		working[f] = content
		index[f] = content


func _diff() -> void:
	for f in working:
		if index.has(f) and index[f] != working[f]:
			_say_file_diff(f, index[f], working[f])


# --- GitHub CLI ---------------------------------------------------------------------------------

func _gh(args: Array) -> bool:
	if args.is_empty() or args[0] in ["help", "--help"]:
		_say("Work seamlessly with GitHub from the command line.")
		_say("  gh pr create      open a pull request for this branch")
		_say("  gh pr status | gh pr view | gh pr checks")
		_say("  gh pr merge       merge an approved pull request")
		_say("  gh release create | list    gh workflow run deploy | list")
		_say("  gh run list | view <n>      gh secret set | list")
		_say("  gh workflow list | view | disable | enable <name>")
		return true
	if args[0] == "auth":
		_say("github.com")
		_say("  Logged in to github.com account you", "ok")
		return true
	if args[0] == "repo":
		_say("you/%s" % PROJECT, "hint")
		_say(REMOTE_URL.trim_suffix(".git"))
		return true
	if args[0] == "release":
		return _release(args.slice(1))
	if args[0] == "workflow":
		return _workflow(args.slice(1))
	if args[0] == "secret":
		if args.size() > 1 and args[1] == "set" and args.size() > 2:
			var name := str(args[2]).to_upper()
			if not ("--body" in args or "-b" in args or "<" in args):
				_say("? Paste your secret: ********  (no prompts here: the value was taken for you)", "hint")
				_say("(next time: gh secret set %s --body <value>)" % name, "hint")
			if not name in secrets:
				secrets.append(name)
			_say("✓ Set Actions secret %s for you/%s" % [name, PROJECT], "ok")
			_builds.append({"kind": "secret", "name": name})
			return true
		if args.size() > 1 and args[1] == "list":
			for n in secrets:
				_say("%s  Updated just now" % n, "hint")
			if secrets.is_empty():
				_say("no secrets found")
			return true
		_say("usage: gh secret set <NAME>  |  gh secret list", "err")
		return false
	if args[0] == "run" and actions_on:
		return _run_cmd(args.slice(1))
	if args[0] == "run" and args.size() > 1 and args[1] in ["watch", "view"]:
		if deploys.is_empty():
			_say("no runs found", "err")
			return false
		_say("✓ deploy  %s  completed" % deploys[deploys.size() - 1], "ok")
		return true
	if args[0] == "run" and args.size() > 1 and args[1] == "list":
		for d in deploys:
			_say("✓ deploy  %s" % d, "hint")
		return true
	if args[0] != "pr":
		_say("unknown command \"%s\" for \"gh\"" % args[0], "err")
		return false
	if not initialized or not _has_good_remote():
		_say("failed to determine base repo: no git remotes found", "err")
		return false
	var sub: String = args[1] if args.size() > 1 else ""
	var rest: Array = args.slice(2)
	match sub:
		"create":
			return _pr_create(rest)
		"merge":
			return _pr_merge(rest)
		"list":
			var open := prs.filter(func(p): return p.state == "open")
			if open.is_empty():
				_say("no open pull requests in you/%s" % PROJECT)
			for p in open:
				_say("#%d  %s  %s" % [p.num, p.title, p.head], "hint")
			return true
		"status", "view", "checks":
			var p := _pr_for(rest)
			if p.is_empty():
				_say("no pull requests found for branch \"%s\"" % head, "err")
				return false
			_say("#%d %s  [%s -> %s]  %s" % [p.num, p.title, p.head, p.base, p.state.to_upper()], "hint")
			_say("  checks: %s" % ("all passed" if p.checks == "pass" else "running..."), "ok" if p.checks == "pass" else "out")
			_say("  review: %s" % ("approved" if p.approved else "waiting for a reviewer"), "ok" if p.approved else "out")
			return true
	_say("unknown command \"%s\" for \"gh pr\"" % sub, "err")
	_say("hint: try gh pr create, gh pr status, gh pr merge", "hint")
	return false


func _pr_for(args: Array) -> Dictionary:
	for a in args:
		if str(a).is_valid_int():
			for p in prs:
				if p.num == int(a):
					return p
	for i in range(prs.size() - 1, -1, -1):
		if prs[i].head == head:
			return prs[i]
	# From main, with a PR opened for another branch (say, the familiar's): the newest open one.
	for i in range(prs.size() - 1, -1, -1):
		if prs[i].state == "open":
			return prs[i]
	return {}


func _pr_create(args: Array) -> bool:
	var pr_head := ""
	var title := ""
	var base := BRANCH
	var i := 0
	while i < args.size():
		var a: String = args[i]
		if a in ["--title", "-t"] and i + 1 < args.size():
			title = args[i + 1]
			i += 1
		elif a in ["--base", "-B"] and i + 1 < args.size():
			base = args[i + 1]
			i += 1
		elif a in ["--head", "-H"] and i + 1 < args.size():
			pr_head = args[i + 1]
			i += 1
		i += 1
	var hb := pr_head if pr_head != "" else head
	if hb == base:
		_say("must be on a branch named differently than \"%s\"" % base, "err")
		_say("hint: make your changes on a branch: git switch -c <name>", "hint")
		return false
	var rt: int = remote_branches.get(hb, 0)
	if rt == 0:
		if pr_head != "":
			_say("aborted: branch %s isn't on GitHub yet" % hb, "err")
		else:
			_say("aborted: you must first push the current branch to a remote, or use the --head flag", "err")
		_say("hint: git push -u origin %s" % hb, "hint")
		return false
	if is_ancestor(rt, remote_branches.get(base, 0)):
		_say("pull request create failed: GraphQL: No commits between %s and %s" % [base, hb], "err")
		return false
	for p in prs:
		if p.head == hb and p.state == "open":
			_say("a pull request for branch \"%s\" into branch \"%s\" already exists:" % [hb, base], "err")
			_say("https://github.com/you/%s/pull/%d" % [PROJECT, p.num])
			return false
	if title == "":
		# gh asks questions here; with no prompts, it fills them from your commit like --fill.
		title = commit_msg(rt)
		_say("(no prompts here: the title comes from your commit, like --fill)", "hint")
	var num := prs.size() + 1
	prs.append({"num": num, "head": hb, "base": base, "title": title, "state": "open", "checks": "pending", "approved": false})
	_say("")
	_say("Creating pull request for %s into %s in you/%s" % [hb, base, PROJECT])
	_say("")
	_say("https://github.com/you/%s/pull/%d" % [PROJECT, num], "ok")
	_builds.append({"kind": "pr_open", "num": num})
	return true


## GitHub's side: checks finish, then a reviewer approves.
## The PR's checks finish: they fail when the branch on GitHub carries the curse.
func pr_checks_pass(num: int) -> void:
	for p in prs:
		if p.num == num:
			p.checks = "fail" if cursed(remote_branches.get(p.head, 0)) else "pass"


func pr_approve(num: int) -> void:
	for p in prs:
		if p.num == num:
			p.approved = true


func _pr_merge(args: Array) -> bool:
	var p := _pr_for(args)
	if p.is_empty():
		_say("no pull requests found for branch \"%s\"" % head, "err")
		_say("hint: open one first with gh pr create", "hint")
		return false
	if p.state == "merged":
		_say("! Pull request you/%s#%d was already merged" % [PROJECT, p.num], "err")
		return false
	if p.checks != "pass" or not p.approved:
		if "--auto" in args:
			_say("✓ Pull request you/%s#%d will be merged when its checks pass and it's approved" % [PROJECT, p.num], "ok")
			_say("(this tale still wants you to merge it yourself once it's green: gh pr merge)", "hint")
			return true
		_say("X Pull request you/%s#%d is not mergeable: the base branch policy prohibits the merge." % [PROJECT, p.num], "err")
		_say("To have the pull request merged after all the requirements have been met, add the `--auto` flag.")
		_say("hint: wait for the checks and a reviewer's approval (gh pr status)", "hint")
		return false
	var base_tip: int = remote_branches.get(p.base, 0)
	var head_tip: int = remote_branches.get(p.head, 0)
	var id := _new_commit("Merge pull request #%d from you/%s" % [p.num, p.head], [base_tip, head_tip], _tree_of(head_tip))
	remote_branches[p.base] = id
	p.state = "merged"
	_say("Merged pull request you/%s#%d (%s)" % [PROJECT, p.num, p.title], "ok")
	if "-d" in args or "--delete-branch" in args:
		var old: String = p.head
		remote_branches.erase(old)
		if head == old and branches.has(p.base):
			head = p.base
			for f in _all_names([_tree_of(tip(old)), _tree_of(id)]):
				_set_file(f, _tree_of(id).get(f))
			branches[p.base] = id
			_say("Deleted branch %s and switched to branch %s" % [old, p.base], "ok")
		branches.erase(old)
	_builds.append({"kind": "pr_merge", "num": p.num})
	return true


# --- Shell --------------------------------------------------------------------------------------

func _ls(args: Array) -> void:
	var show_all := args.has("-a") or args.has("-la") or args.has("-al")
	var names: Array = []
	if show_all:
		names.append_array([".", ".."])
		if initialized:
			names.append(".git")
	names.append_array(working.keys())
	_say("  ".join(names))


func _cat(args: Array) -> bool:
	if args.is_empty():
		return true
	var f: String = args[0]
	if not working.has(f):
		_say("cat: %s: No such file or directory" % f, "err")
		return false
	for l in str(working[f]).trim_suffix("\n").split("\n"):
		var kind := "out"
		if l.begins_with("<<<<<<<") or l.begins_with(">>>>>>>") or l == "=======":
			kind = "err"
		_say(l, kind)
	return true


## echo text > file (or >> to add a line): the one way to edit a file in this world.
func _echo(args: Array) -> bool:
	var at := -1
	var append := false
	var target := ""
	for i in args.size():
		var a: String = args[i]
		if a == ">" or a == ">>":
			at = i
			append = a == ">>"
			target = args[i + 1] if i + 1 < args.size() else ""
			break
		if a.begins_with(">>") or a.begins_with(">"):
			at = i
			append = a.begins_with(">>")
			target = a.trim_prefix(">>").trim_prefix(">")
			break
	if at < 0:
		_say(" ".join(args))
		return true
	if target == "":
		_say("bash: syntax error near unexpected token `newline'", "err")
		return false
	var text := " ".join(args.slice(0, at)) + "\n"
	if append and working.has(target):
		working[target] = str(working[target]) + text
	else:
		working[target] = text
	_builds.append({"kind": "edit", "file": target})
	return true


func _help() -> void:
	_say("Commands:", "hint")
	_say("  git init | git clone <url>        start a repository")
	_say("  git remote add <name> <url>       remember where GitHub is")
	_say("  git add <file> | git add .        stage files for the next commit")
	_say("  git commit -m \"<message>\"         save a snapshot of staged files")
	_say("  git push [-u] <remote> <branch>   upload commits")
	_say("  git branch [<name>]               list or make branches")
	_say("  git switch [-c] <branch>          move to a branch")
	_say("  git merge <branch>                bring a branch into this one")
	_say("  git checkout --ours|--theirs <f>  pick a side in a conflict")
	_say("  git restore [--staged] <file>     undo an edit / unstage a file")
	_say("  git revert <commit>               a new commit that undoes one")
	_say("  git reset [--hard] <commit>       move the branch back (unpushed work only)")
	_say("  git fetch | git pull              hear / bring in GitHub's new commits")
	_say("  git stash | git stash pop         park work, bring it back")
	_say("  git tag <name> | git push origin <tag>   name a commit, send the tag")
	_say("  git cherry-pick <commit>          copy one commit onto this branch")
	_say("  git rm [--cached] <file>          stop tracking a file")
	_say("  git worktree list|add|remove      extra checkouts of the repo")
	_say("  gh pr create | gh pr merge        pull requests on GitHub")
	_say("  gh release create <tag>           announce a version")
	_say("  gh workflow run deploy -f version=<tag> [-f env=staging]")
	_say("  gh secret set <NAME> --body <v>   keys for the workflow")
	_say("  gh run list | gh run view <n>     GitHub Actions runs")
	_say("  gh workflow list|disable <name>   workflows (.github/workflows/)")
	_say("  claude [-w <name>]                the familiar (AI) at work")
	_say("  git status | git log | git diff | git remote -v")
	_say("  ls   cat <file>   echo <text> > <file>   clear   hint")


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


## Mixed into commit ids so each tale's history gets its own ids (set from the level's setup).
static var id_salt := 0


static func short_hash(n: int) -> String:
	# Stable, hash-looking ids for commit n.
	return ("%07x" % (((n + id_salt) * 2654435761 + 0x5a17c3) & 0xfffffff)).substr(0, 7)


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


# --- Tags, releases, deploys, cherry-pick -------------------------------------------------------

func _tag(args: Array) -> bool:
	if not initialized:
		_not_a_repo()
		return false
	var names: Array = []
	var delete := false
	var skip_next := false
	for i in args.size():
		var a: String = args[i]
		if skip_next:
			skip_next = false
			continue
		if a in ["-m", "--message"]:
			skip_next = true
		elif a in ["-d", "--delete"]:
			delete = true
		elif a.begins_with("-"):
			continue
		else:
			names.append(a)
	if names.is_empty():
		var all: Array = tags.keys()
		all.sort()
		for t in all:
			_say(t)
		return true
	var name: String = names[0]
	if delete:
		if not tags.has(name):
			_say("error: tag '%s' not found." % name, "err")
			return false
		_say("Deleted tag '%s' (was %s)" % [name, short_hash(tags[name])])
		tags.erase(name)
		return true
	if tags.has(name):
		_say("fatal: tag '%s' already exists" % name, "err")
		_say("hint: versions only go up. Try the next number.", "hint")
		return false
	var at := tip(head)
	if names.size() > 1:
		at = resolve(names[1])
	if at == 0:
		_say("fatal: Failed to resolve 'HEAD' as a valid ref.", "err")
		_say("hint: make a commit before you tag it.", "hint")
		return false
	tags[name] = at
	_say("(tagged %s as %s)" % [short_hash(at), name], "ok")
	_builds.append({"kind": "tag", "tag": name})
	return true


func _push_tags(positional: Array, all: bool) -> bool:
	var remote_name: String = positional[0] if not positional.is_empty() else (remotes.keys()[0] if not remotes.is_empty() else "")
	if not remotes.has(remote_name):
		_say("fatal: '%s' does not appear to be a git repository" % remote_name, "err")
		return false
	var url: String = remotes[remote_name]
	var send: Array = tags.keys() if all else [positional[1]]
	var sent := false
	_say("To %s" % url)
	for t in send:
		if remote_tags.get(t, 0) == tags[t]:
			continue
		remote_tags[t] = tags[t]
		_say(" * [new tag]         %s -> %s" % [t, t], "ok")
		sent = true
	if not sent:
		_say("Everything up-to-date")
		return true
	_builds.append({"kind": "push_tag"})
	return true


func _cherry_pick(args: Array) -> bool:
	if args.is_empty():
		_say("usage: git cherry-pick <commit>", "err")
		return false
	var id := resolve(args[0])
	if id == 0:
		_say("fatal: bad revision '%s'" % args[0], "err")
		_say("hint: name a commit by its hash (git log --oneline --all) or a branch.", "hint")
		return false
	if is_ancestor(id, tip(head)):
		_say("The previous cherry-pick is now empty: that commit is already here.", "hint")
		return false
	var parents := commit_parents(id)
	var base: Dictionary = _tree_of(parents[0]) if not parents.is_empty() else {}
	var theirs: Dictionary = _tree_of(id)
	var tree: Dictionary = head_tree().duplicate()
	for f in theirs:
		if base.get(f) != theirs[f]:
			tree[f] = theirs[f]
	for f in base:
		if not theirs.has(f):
			tree.erase(f)
	var nid := _new_commit(commit_msg(id), [tip(head)], tree)
	branches[head] = nid
	for f in tree:
		working[f] = tree[f]
		index[f] = tree[f]
	_say("[%s %s] %s" % [head, short_hash(nid), commit_msg(id)], "ok")
	_builds.append({"kind": "cherry", "id": nid})
	return true


func _release(args: Array) -> bool:
	var sub: String = args[0] if not args.is_empty() else ""
	if sub == "list":
		if releases.is_empty():
			_say("no releases found")
		for r in releases:
			_say("%s  %s" % [r, "Latest" if r == releases[releases.size() - 1] else ""], "hint")
		return true
	if sub == "delete":
		_say("(the herald won't unsay a release in this tale: make a new one instead)", "hint")
		return false
	if sub == "view":
		for r in releases:
			if args.size() < 2 or r == args[1]:
				_say("%s  published" % r, "hint")
		return true
	if sub != "create":
		_say("usage: gh release create <tag> [--notes \"...\"]  |  gh release list", "err")
		return false
	var tag: String = args[1] if args.size() > 1 and not str(args[1]).begins_with("-") else ""
	if tag == "":
		_say("could not create: no tag name given", "err")
		_say("hint: gh release create <tag>", "hint")
		return false
	if not remote_tags.has(tag):
		_say("release failed: tag %s isn't on GitHub" % tag, "err")
		if tags.has(tag):
			_say("hint: the tag is only on your computer. Send it up first: git push origin %s" % tag, "hint")
		else:
			_say("hint: make the tag first (git tag %s), then push it." % tag, "hint")
		return false
	if tag in releases:
		_say("a release with the same tag name already exists: %s" % tag, "err")
		return false
	releases.append(tag)
	_say("https://github.com/you/%s/releases/tag/%s" % [PROJECT, tag], "ok")
	_builds.append({"kind": "release", "tag": tag})
	return true


## gh workflow run deploy [-f version=<tag>]: ships a release to the realm.
func _workflow(args: Array) -> bool:
	if actions_on and (args.is_empty() or args[0] in ["list", "view", "disable", "enable"]):
		return _workflow_cmd(args)
	if args.is_empty() or args[0] == "list":
		_say("deploy        active   deploy.yml", "hint")
		_say("tests         active   tests.yml", "hint")
		return true
	if args[0] != "run" or args.size() < 2 or not str(args[1]).begins_with("deploy"):
		_say("usage: gh workflow run deploy [-f version=<tag>]", "err")
		return false
	var version := ""
	var env := "production"
	for i in args.size():
		if args[i] in ["-f", "-F", "--field"] and i + 1 < args.size() and str(args[i + 1]).begins_with("version="):
			version = str(args[i + 1]).get_slice("=", 1)
		if args[i] == "--ref" and i + 1 < args.size() and str(args[i + 1]) in releases:
			version = str(args[i + 1])
		if args[i] in ["-f", "-F", "--field"] and i + 1 < args.size() and str(args[i + 1]).begins_with("env="):
			env = str(args[i + 1]).get_slice("=", 1)
	if not env in ["production", "staging"]:
		_say("could not deploy: no environment named %s (try staging or production)" % env, "err")
		return false
	if version == "":
		if releases.is_empty():
			_say("could not deploy: there are no releases yet", "err")
			_say("hint: make a release first: gh release create <tag>", "hint")
			return false
		version = releases[releases.size() - 1]
	if not version in releases:
		_say("could not deploy: no release named %s" % version, "err")
		_say("hint: releases: %s" % (", ".join(releases) if not releases.is_empty() else "none yet"), "hint")
		return false
	if needs_secret != "" and not needs_secret in secrets:
		_say("✓ Created workflow_dispatch event for deploy.yml at %s" % version, "ok")
		_say("deploy: building %s... X failed: secret %s is not set" % [version, needs_secret], "err")
		_say("hint: the realm needs its key. Store it on GitHub, never in the code: gh secret set %s" % needs_secret, "hint")
		return false
	if env == "production" and gate_staging and (staging != version or cursed(remote_tags[version])):
		_say("could not deploy: production is protected.", "err")
		_say("hint: %s must be live and healthy on staging first: gh workflow run deploy -f version=%s -f env=staging" % [version, version], "hint")
		return false
	var bad := cursed(remote_tags[version])
	if env == "staging":
		staging = version
		staging_deploys.append(version)
		_say("✓ Created workflow_dispatch event for deploy.yml at %s (staging)" % version, "ok")
		_say("deploy: %s is on staging, the test realm." % version)
		if bad:
			_say("staging: the test realm reports errors! %s is cursed. Good thing it isn't production." % version, "err")
		else:
			_say("staging: %s is healthy. Safe to promote to production." % version, "ok")
		_builds.append({"kind": "deploy", "version": version, "ok": not bad, "env": "staging"})
		return true
	deployed = version
	deploys.append(version)
	_say("✓ Created workflow_dispatch event for deploy.yml at %s" % version, "ok")
	_say("deploy: building %s... shipping to the realm..." % version)
	if bad:
		_say("deploy: LIVE, but the realm reports errors! %s is cursed." % version, "err")
	else:
		_say("deploy: %s is live. The realm is healthy." % version, "ok")
	_builds.append({"kind": "deploy", "version": version, "ok": not bad})
	return true


func deploy_healthy() -> bool:
	return deployed != "" and remote_tags.has(deployed) and not cursed(remote_tags[deployed])


# --- Git + AI: Claude Code and worktrees ---------------------------------------------------------

const WT_DIR := ".claude/worktrees/"


## claude [-w <name>] [--continue|-c] [--resume|-r] [--fork-session] ["prompt"]
## The familiar works in its own worktree (on branch worktree-<name>) or right in your folder.
func _claude(args: Array) -> bool:
	var name := ""
	var fork := false
	var cont := false
	var i := 0
	while i < args.size():
		var a: String = args[i]
		if a in ["-w", "--worktree"]:
			if i + 1 < args.size() and not str(args[i + 1]).begins_with("-"):
				name = args[i + 1]
				i += 1
			else:
				name = "bright-running-fox"
		elif a in ["-c", "--continue", "-r", "--resume"]:
			cont = true
		elif a == "--fork-session":
			fork = true
		elif a in ["-v", "--version"]:
			_say("2.1 (Claude Code)")
			return true
		elif a in ["-h", "--help"]:
			_say("usage: claude [-w <name>] [-c] [--fork-session] [prompt]")
			_say("  -w, --worktree <name>   work in .claude/worktrees/<name> on branch worktree-<name>")
			_say("  -c, --continue          continue the last conversation")
			_say("  --fork-session          with -c or -r: start a new session from it, the old one stays")
			return true
		i += 1
	if not initialized:
		_say("Error: Can only use --worktree in a git repository" if name != "" else "(the familiar needs a journal to work in: git init first)", "err")
		return false
	if fork and not cont:
		_say("Error: --fork-session can only be used with --continue or --resume", "err")
		return false
	if cont and ai_sessions.is_empty():
		_say("No conversation found to continue", "err")
		_say("hint: start one first: claude -w <name>", "hint")
		return false
	if cont and not fork and name == "":
		_say("(the familiar picks up where it left off. Nothing new was asked.)", "hint")
		return true
	_say("* Claude Code" + ("  (forked from the last session)" if fork else ""), "ok")
	if name == "":
		if fork:
			_say("hint: a fork in the same folder would edit your files. Give it its own worktree: -w <name>", "hint")
			return false
		if ai_edit.is_empty():
			_say("> The familiar looks around. Nothing to do here.", "out")
			ai_sessions.append("")
			return true
		for f in ai_edit:
			working[f] = ai_edit[f]
			_say("  Edited %s" % f, "out")
		ai_edits += 1
		ai_sessions.append("")
		_say("> Done. I changed your files but committed nothing.", "out")
		_say("hint: read what it did with git diff. Keep it with git add + commit, or undo it with git restore .", "hint")
		_builds.append({"kind": "ai", "where": ""})
		return true
	var path := WT_DIR + name
	var br := "worktree-" + name
	if worktrees.has(path):
		_say("(reopening the worktree at %s, branch %s)" % [path, br], "hint")
		return true
	if branches.has(br):
		_say("fatal: a branch named '%s' already exists" % br, "err")
		return false
	branches[br] = tip(BRANCH)
	worktrees[path] = br
	_say("Created worktree at %s on branch %s" % [path, br], "out")
	var task: Dictionary = ai_tasks.get(name, {})
	if task.is_empty():
		_say("> The familiar waits in its room. (No quest for '%s' in this chapter.)" % name, "hint")
	else:
		var tree := _tree_of(tip(br)).duplicate()
		for f in task.files:
			tree[f] = task.files[f]
			_say("  Edited %s" % f, "out")
		branches[br] = _new_commit(task.msg, [tip(br)], tree)
		_say("  Committed on %s: %s" % [br, task.msg], "out")
		_say("> Done. Your own folder was never touched.", "out")
	ai_sessions.append(name)
	if fork:
		ai_forks.append(name)
	_say("hint: review it: git diff %s" % br, "hint")
	_builds.append({"kind": "ai", "where": br})
	return true


func _worktree(args: Array) -> bool:
	var sub: String = args[0] if not args.is_empty() else "list"
	var rest: Array = args.slice(1)
	match sub:
		"list":
			_say("/home/you/%s  %s [%s]" % [PROJECT, short_hash(tip(head)), head])
			for p in worktrees:
				_say("/home/you/%s/%s  %s [%s]" % [PROJECT, p, short_hash(tip(worktrees[p])), worktrees[p]])
			return true
		"add":
			var newb := ""
			var pos: Array = []
			var i := 0
			while i < rest.size():
				if rest[i] in ["-b", "-B"] and i + 1 < rest.size():
					newb = rest[i + 1]
					i += 1
				elif not str(rest[i]).begins_with("-"):
					pos.append(rest[i])
				i += 1
			if pos.is_empty():
				_say("usage: git worktree add <path> [-b <new-branch>] [<branch>]", "err")
				return false
			var path: String = str(pos[0]).trim_prefix("./")
			if worktrees.has(path):
				_say("fatal: '%s' already exists" % path, "err")
				return false
			var br: String = newb if newb != "" else (pos[1] if pos.size() > 1 else path.get_file())
			if newb != "":
				if branches.has(newb):
					_say("fatal: a branch named '%s' already exists" % newb, "err")
					return false
				branches[newb] = tip(head)
			elif not branches.has(br):
				branches[br] = tip(head)
			elif br == head or worktrees.values().has(br):
				_say("fatal: '%s' is already used by a worktree" % br, "err")
				return false
			worktrees[path] = br
			_say("Preparing worktree (checking out '%s')" % br)
			_say("HEAD is now at %s %s" % [short_hash(tip(br)), commit_msg(tip(br))])
			_builds.append({"kind": "worktree", "where": br})
			return true
		"remove", "prune":
			if sub == "prune":
				return true
			var target := ""
			for a in rest:
				if not str(a).begins_with("-"):
					target = str(a).trim_prefix("./").trim_suffix("/")
			var found := ""
			for p in worktrees:
				if p == target or p.get_file() == target or (target != "" and p.ends_with("/" + target)):
					found = p
			if found == "":
				_say("fatal: '%s' is not a working tree" % target, "err")
				if not worktrees.is_empty():
					_say("hint: see them with git worktree list", "hint")
				return false
			var gone: String = worktrees[found]
			worktrees.erase(found)
			_say("(removed %s. The branch %s stays, with all its commits.)" % [found, gone], "ok")
			_builds.append({"kind": "worktree_remove", "where": gone})
			return true
	_say("usage: git worktree (add | list | remove | prune)", "err")
	return false


## git diff, or git diff <branch> / git diff main..<branch> / git diff main <branch>: what changes.
func _diff_args(args: Array) -> bool:
	var pos: Array = args.filter(func(a): return not str(a).begins_with("-"))
	if pos.is_empty():
		_diff()
		return true
	var a_rev := head
	var b_rev: String = pos[0]
	if b_rev.contains(".."):
		a_rev = b_rev.get_slice("..", 0).trim_suffix(".")
		b_rev = b_rev.get_slice("..", 1).trim_prefix(".")
		if a_rev == "":
			a_rev = head
	elif pos.size() > 1:
		a_rev = pos[0]
		b_rev = pos[1]
	var a_id := resolve(a_rev)
	var b_id := resolve(b_rev)
	if a_id == 0 or b_id == 0:
		_say("fatal: ambiguous argument '%s': unknown revision" % (a_rev if a_id == 0 else b_rev), "err")
		return false
	var ta := _tree_of(a_id)
	var tb := _tree_of(b_id)
	var any := false
	for f in _all_names([ta, tb]):
		if ta.get(f) == tb.get(f):
			continue
		any = true
		_say_file_diff(f, ta.get(f), tb.get(f))
	if not any:
		_say("(no differences)", "hint")
	elif cursed(b_id) and not cursed(a_id):
		_say("hint: careful, %s carries the curse. Don't merge it." % b_rev, "hint")
	if branches.has(b_rev) and not b_rev in reviewed:
		reviewed.append(b_rev)
	return true


## Merging pulls another branch INTO the one you stand on. When someone tries it from the branch
## that has the work (chapter 4: "git merge sidequest" while on sidequest), say which way it goes.
func _merge_direction_hint(name: String) -> void:
	if not branches.has(head):
		return
	if name != head:
		# "git merge main" from the side branch: main has nothing new for it.
		if branches.has(name) and tip(name) != tip(head) and is_ancestor(tip(name), tip(head)):
			_say("hint: %s has nothing new for %s. A merge brings the named branch into the one you're on." % [name, head], "hint")
			_say("hint: to bring %s into %s instead: git switch %s, then git merge %s" % [head, name, name, head], "hint")
		return
	var target := ""
	for b in (["main"] + branches.keys()):
		if b != head and branches.has(b) and not is_ancestor(tip(head), tip(b)):
			target = b
			break
	if target == "":
		return
	_say("hint: you're on %s. A merge brings another branch into the one you're on." % head, "hint")
	_say("hint: to bring %s into %s, go there first: git switch %s, then git merge %s" % [head, target, target, head], "hint")


# --- GitHub Actions: workflows, runs and minutes ------------------------------------------------

const WF_DIR := ".github/workflows/"


## A workflow file's name without folder or .yml ("ci" for .github/workflows/ci.yml).
static func wf_name(f: String) -> String:
	return f.trim_prefix(WF_DIR).trim_suffix(".yml").trim_suffix(".yaml")


static func _wf_os(content) -> String:
	for l in str(content).split("\n"):
		if "runs-on:" in l:
			return l.get_slice(":", 1).strip_edges()
	return "ubuntu-latest"


## How many included minutes one minute on this runner uses up (macOS ~10x Linux, Windows ~2x).
static func minute_cost(os: String) -> int:
	if os.begins_with("macos"):
		return 10
	if os.begins_with("windows"):
		return 2
	return 1


## GitHub only reads workflows that are on GitHub: register any new file in .github/workflows/.
func _find_workflows() -> void:
	for b in remote_branches:
		var tree := _tree_of(remote_branches[b])
		for f in tree:
			if str(f).begins_with(WF_DIR) and not workflows.has(wf_name(f)):
				workflows[wf_name(f)] = {"file": f, "active": true}


func _actions_on_push(was: Dictionary) -> void:
	_find_workflows()
	for b in remote_branches:
		if remote_branches[b] == was.get(b, -1):
			continue
		var tree := _tree_of(remote_branches[b])
		for n in workflows:
			var w: Dictionary = workflows[n]
			var content = tree.get(w.file)
			if content == null or not w.active or not "push" in str(content).get_slice("jobs:", 0):
				continue
			var os := _wf_os(content)
			var mins := 1
			var run := {"id": runs.size() + 1, "wf": n, "title": commit_msg(remote_branches[b]), "event": "push",
				"branch": b, "os": os, "mins": mins, "ok": not cursed(remote_branches[b])}
			runs.append(run)
			minutes_used += mins * minute_cost(os)
			_say("remote: GitHub Actions: this push woke workflow %s (run %d on %s)" % [n, run.id, os], "ok")
			_builds.append({"kind": "actions", "run": run.id})


func _minutes_line() -> String:
	return "Actions minutes this month: %d of %d used (%d%%)" % [minutes_used, minutes_cap, int(100.0 * minutes_used / maxf(1.0, minutes_cap))]


func _run_cmd(args: Array) -> bool:
	var sub: String = args[0] if not args.is_empty() else ""
	if sub == "list" or sub == "ls":
		var only := ""
		for i in args.size():
			if args[i] in ["-w", "--workflow"] and i + 1 < args.size():
				only = wf_name(str(args[i + 1]))
		var shown := runs.filter(func(r): return only == "" or r.wf == only)
		if shown.is_empty():
			_say("no runs found")
			return true
		_say("ID  WORKFLOW EVENT    ON    TIME", "hint")
		for k in mini(8, shown.size()):
			var r: Dictionary = shown[shown.size() - 1 - k]
			_say("%-3s %-8s %-8s %-5s %dm %s" % [str(r.id), r.wf, r.event, str(r.os).get_slice("-", 0), r.mins, "ok" if r.ok else "FAILED"], "ok" if r.ok else "err")
		if shown.size() > 8:
			_say("... and %d older runs" % (shown.size() - 8))
		if not runs_listed:
			runs_listed = true
			_builds.append({"kind": "actions"})
		return true
	if sub in ["view", "watch"]:
		if runs.is_empty():
			_say("no runs found", "err")
			return false
		var r: Dictionary = runs[runs.size() - 1]
		if args.size() > 1 and not str(args[1]).begins_with("-"):
			var want := str(args[1]).trim_prefix("#")
			var hit := runs.filter(func(x): return str(x.id) == want)
			if hit.is_empty():
				_say("could not find any workflow run with ID %s" % want, "err")
				_say("hint: gh run list shows each run's ID", "hint")
				return false
			r = hit[0]
		var cost := minute_cost(r.os)
		_say("%s %s  run %d  (%s, %s)" % ["✓" if r.ok else "X", r.wf, r.id, r.event, r.title], "ok" if r.ok else "err")
		_say("  job on %s: %s in %dm" % [r.os, "passed" if r.ok else "failed", r.mins])
		if cost > 1:
			_say("  %d min on %s counts as %d included minutes (x%d)" % [r.mins, str(r.os).get_slice("-", 0), r.mins * cost, cost], "err")
		else:
			_say("  %d min on Linux counts as %d included minute%s" % [r.mins, r.mins, "" if r.mins == 1 else "s"])
		if r.event == "schedule":
			_say("  woken by a schedule (cron), not by anyone's push", "hint")
		_say("  " + _minutes_line(), "hint")
		if not r.wf in runs_viewed:
			runs_viewed.append(r.wf)
			_builds.append({"kind": "actions"})
		return true
	if sub in ["cancel", "rerun", "delete"]:
		_say("no run is in progress to %s here. Every run in the list has finished." % sub, "hint")
		return false
	_say("usage: gh run list | gh run view <id>", "err")
	return false


func _workflow_cmd(args: Array) -> bool:
	_find_workflows()
	var sub: String = args[0] if not args.is_empty() else "list"
	if sub == "list":
		if workflows.is_empty():
			_say("no workflows found (they live in .github/workflows/ on GitHub)")
			return true
		for n in workflows:
			_say("%-9s %-14s %s" % [n, "active" if workflows[n].active else "disabled_manually", workflows[n].file], "hint")
		return true
	if args.size() < 2:
		_say("usage: gh workflow %s <name>" % sub, "err")
		return false
	var n := wf_name(str(args[1]))
	if not workflows.has(n):
		_say("could not find any workflows named %s" % n, "err")
		var known := ", ".join(workflows.keys())
		_say("hint: workflows on GitHub: %s" % (known if known != "" else "none yet: push a file in .github/workflows/"), "hint")
		return false
	var w: Dictionary = workflows[n]
	match sub:
		"view":
			var mine := runs.filter(func(r): return r.wf == n)
			_say("%s - %s  (%s)" % [n, w.file, "active" if w.active else "disabled"], "hint")
			_say("Total runs %d" % mine.size())
			var tree := _tree_of(remote_branches.get(BRANCH, 0))
			for l in str(tree.get(w.file, "")).strip_edges().split("\n"):
				_say("  " + l)
			return true
		"disable":
			if not w.active:
				_say("workflow %s is already disabled" % n, "hint")
				return true
			w.active = false
			_say("✓ Disabled %s" % n, "ok")
			_say("its file stays in the repo; it just won't run until: gh workflow enable %s" % n, "hint")
			_builds.append({"kind": "actions", "off": n})
			return true
		"enable":
			if w.active:
				_say("workflow %s is already enabled" % n, "hint")
				return true
			w.active = true
			_say("✓ Enabled %s" % n, "ok")
			_builds.append({"kind": "actions", "on": n})
			return true
	return false

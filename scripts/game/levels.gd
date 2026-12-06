class_name Levels
extends Object

## Level data. Each level lists its stone islands, the pieces that git commands build (and which
## build they answer to), where each command has to be typed (the island index, its "station"),
## the steps in order, and how it starts.
##
## Piece "on" keys: init, clone, remote, add:<file>. Mover "on" keys: commit, push.

const COUNT := 3
const BOTTOM := 460.0
const URL := GitRepo.REMOTE_URL

## The planned order after these, shown as locked cards: branching, merging, conflicts, PRs.
const SOON := [
	[4, "BRANCH OUT", "branch, switch"],
	[5, "MERGE", "bring a branch back into main"],
	[6, "CONFLICT", "fix a clash between branches"],
	[7, "PULL REQUEST", "push a branch, open a PR"],
]


static func get_level(id: int) -> Dictionary:
	match id:
		2:
			return _first_push()
		3:
			return _clone_it()
	return _first_commit()


static func _island(x: float, y: float, w: float) -> Rect2:
	return Rect2(x, y, w, BOTTOM - y)


## Level 1: everything stays on this computer.
static func _first_commit() -> Dictionary:
	return {
		"id": 1, "name": "FIRST COMMIT", "goal": "SAVE YOUR FIRST COMMIT", "brief": "init, add, commit",
		"world_w": 816.0, "start": Vector2(40, 224), "github": false,
		"islands": [_island(0, 224, 176), _island(272, 208, 64), _island(432, 144, 64), _island(640, 144, 176)],
		"docs": {"README.md": Vector2(92, 224), "app.js": Vector2(148, 224)},
		"pieces": [
			{"id": "init", "on": "init", "rects": [Rect2(176, 224, 96, 8)], "color": Pal.GREEN, "style": "bridge", "label": "git init"},
			{"id": "README.md", "on": "add:README.md", "rects": [Rect2(336, 192, 24, 8), Rect2(360, 176, 24, 8)], "color": Pal.YELLOW, "style": "steps", "label": "README.md"},
			{"id": "app.js", "on": "add:app.js", "rects": [Rect2(384, 160, 24, 8), Rect2(408, 144, 24, 8)], "color": Pal.YELLOW, "style": "steps", "label": "app.js"},
		],
		"movers": [
			{"id": "raft", "on": "commit", "a": Vector2(496, 144), "b": Vector2(584, 144), "size": Vector2(56, 12), "color": Pal.ORANGE, "kind": "raft", "speed": 40.0, "wait": 0.8, "label": "git commit"},
		],
		"stations": {"init": 0, "add": 1, "commit": 2},
		"steps": ["init", "add", "commit"],
		"goal_island": 3, "goal_x": 760.0, "goal_kind": "vault",
		"repo_chain": Vector2(668, 170),
		"blocked": {
			"remote": "hint: no GitHub in this level. Everything stays on your computer for now.",
			"push": "hint: no GitHub in this level. Pushing comes in level 2.",
			"clone": "hint: no GitHub in this level. Start a repository here with git init.",
		},
		"welcome": [
			["A GIT STORY  -  Level 1: First Commit", "title"],
			["", "out"],
			["Your project ~/hello-world has two files: README.md and app.js.", "out"],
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
		"docs": {"README.md": Vector2(92, 224), "app.js": Vector2(148, 224)},
		"setup": {"initialized": true, "commits": ["first commit"], "committed": true},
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
		},
		"welcome": [
			["A GIT STORY  -  Level 2: First Push", "title"],
			["", "out"],
			["~/hello-world is a git repository with one commit.", "out"],
			["On GitHub you made an empty repository. Its address is:", "out"],
			["    " + URL, "ok"],
			["Goal: tell git where GitHub is, then push your commit up.", "out"],
			["Type help for commands, hint if stuck.", "hint"],
		],
	}


## Level 3: start from GitHub instead: clone the empty repo, then add, commit, push.
static func _clone_it() -> Dictionary:
	return {
		"id": 3, "name": "CLONE IT", "goal": "PUSH FROM A CLONE", "brief": "clone, add, commit, push",
		"world_w": 1136.0, "start": Vector2(40, 224), "github": true,
		"islands": [_island(0, 224, 176), _island(272, 208, 48), _island(432, 208, 64), _island(592, 144, 64), _island(832, 144, 64)],
		"docs": {"README.md": Vector2(92, 224), "app.js": Vector2(148, 224)},
		"pieces": [
			{"id": "clone_a", "on": "clone", "rects": [Rect2(176, 224, 96, 8)], "color": Pal.ICE, "style": "bridge", "label": "git clone"},
			{"id": "clone_b", "on": "clone", "rects": [Rect2(320, 208, 112, 8)], "color": Pal.ICE, "style": "cable", "label": ""},
			{"id": "README.md", "on": "add:README.md", "rects": [Rect2(496, 192, 24, 8), Rect2(520, 176, 24, 8)], "color": Pal.YELLOW, "style": "steps", "label": "README.md"},
			{"id": "app.js", "on": "add:app.js", "rects": [Rect2(544, 160, 24, 8), Rect2(568, 144, 24, 8)], "color": Pal.YELLOW, "style": "steps", "label": "app.js"},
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
			"init": "hint: this level starts from GitHub. Copy the repo down with git clone <url>.",
		},
		"welcome": [
			["A GIT STORY  -  Level 3: Clone It", "title"],
			["", "out"],
			["This time, start from GitHub. Your empty repository is at:", "out"],
			["    " + URL, "ok"],
			["git clone copies it down with the remote already set up, so you", "out"],
			["skip init and remote. Then add, commit and push as before.", "out"],
			["Type help for commands, hint if stuck.", "hint"],
		],
	}

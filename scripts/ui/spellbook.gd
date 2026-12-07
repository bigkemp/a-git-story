class_name Spellbook
extends Control

## The wizard's spellbook: every command the story has taught so far, each with its
## adventure name and what it really does. Spells from chapters not yet won stay sealed.

signal back

## [chapter that teaches it, spell, adventure name, what it really does]
const SPELLS := [
	[1, "git init", "Start a journal", "Makes this folder a git repository."],
	[1, "git add", "Gather pages", "Stages changes for the next commit."],
	[1, "git commit -m", "Seal them in ink", "Saves the staged changes as a snapshot."],
	[1, "git status", "Read the journal", "Shows what changed and what is staged."],
	[2, "git remote add", "Find the Sky Library", "Links your repo to one on GitHub."],
	[2, "git push", "Send your tale up", "Uploads your commits to the remote."],
	[3, "git clone", "Copy a whole journal", "Downloads a repo with all its history."],
	[4, "git switch -c", "Begin a side quest", "Creates a branch and moves onto it."],
	[5, "git merge", "Bring the tale home", "Joins another branch into this one."],
	[6, "conflict", "Two tales disagree", "Edit the file, then add and commit it."],
	[7, "gh pr create", "Ask the council", "Opens a pull request for review."],
	[8, "git restore", "Unwrite a careless edit", "Throws away changes not yet committed."],
	[9, "git revert", "An honest undo page", "A new commit that undoes an old one."],
	[10, "git reset", "Unwrite unsent pages", "Moves the branch back. Only for unpushed work."],
	[11, "git pull", "Hear the others' tales", "Fetches and merges the remote's new commits."],
	[12, "git stash", "Put work aside", "Shelves changes; git stash pop brings them back."],
	[13, "git tag", "Raise a banner", "Names a commit, like v1.0."],
	[14, "gh release create", "Send the herald", "Publishes a GitHub release for a tag."],
	[15, "gh workflow run deploy", "Open the portal", "Runs the deploy workflow to ship it."],
	[16, "gh pr merge", "The council agrees", "Merges a pull request once checks pass."],
	[17, "deploy -f version=", "Roll back the realm", "Redeploys an older, healthy version."],
	[18, ".gitignore", "Keep secrets out", "Files listed there are never committed."],
	[19, "git cherry-pick", "Borrow one page", "Copies one commit onto your branch."],
	[20, "hotfix branch", "Mend it fast", "Branch, fix, merge, tag, release, deploy."],
	[41, "-f env=staging", "The test realm first", "Deploy to staging before production."],
	[43, "gh secret set", "Keys in the vault", "Stores a secret the workflow can read."],
	[45, "claude -w", "The familiar's room", "Runs Claude Code in its own git worktree and branch."],
	[45, "git worktree", "Rooms of the journal", "Extra checkouts of one repo: list, add, remove."],
	[46, "git restore .", "Back to the checkpoint", "Throws away every uncommitted change, AI ones too."],
	[47, "--fork-session", "Two futures", "With claude -c: a new session from the old one's memory."],
]

## Opened over a paused level: no backdrop of its own, a darker veil instead.
var overlay := false
var _page := 0
## 0 closed .. 1 open. The cover swings open on arrival and shut again on BACK.
var _open := -0.35
var _closing := false
var _flip := 0.0
var _flip_dir := 1
var _t := 0.0
var _buttons: Array[PixelButton] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not overlay:
		var bg := CanvasLayer.new()
		bg.layer = -10
		add_child(bg)
		var backdrop := Backdrop.new()
		backdrop.drift = 8.0
		backdrop.mood = "dawn"
		bg.add_child(backdrop)
	for spec in [["<", Pal.GOLD, -1], ["BACK", Pal.ORANGE, 0], [">", Pal.GOLD, 1]]:
		var b := PixelButton.new(spec[0], spec[1], 1)
		var dir: int = spec[2]
		b.pressed.connect(func():
			if dir == 0:
				_close()
			else:
				_turn(dir))
		add_child(b)
		_buttons.append(b)
	_layout()
	get_viewport().size_changed.connect(_layout)
	_buttons[1].grab_focus.call_deferred()
	Save.set_flag("spells_seen", learned_count())


static func learned_count() -> int:
	return SPELLS.filter(known).size()


## True when spells were learned since the book was last opened.
static func has_new() -> bool:
	return learned_count() > int(Save.get_flag("spells_seen", 0))


func per_page() -> int:
	return 8


func pages() -> int:
	return int(ceil(SPELLS.size() / float(per_page())))


func _close() -> void:
	if not _closing:
		_closing = true
		Sfx.play("page", 0.8)


func _turn(dir: int) -> void:
	if _open < 1.0 or _closing:
		return
	_flip = 1.0
	_flip_dir = dir
	_page = (_page + dir + pages()) % pages()
	Sfx.play("page")
	_t = 0.0


static func known(spell: Array) -> bool:
	return Save.best_stars(int(spell[0])) > 0 or Save.knows(spell[1])


## Which spellbook entry a command that just worked belongs to, or "".
static func spell_for(line: String) -> String:
	var l := line.strip_edges()
	if ".gitignore" in l:
		return ".gitignore"
	if "env=staging" in l:
		return "-f env=staging"
	if "version=" in l and "deploy" in l:
		return "deploy -f version="
	if "--fork-session" in l:
		return "--fork-session"
	if l.begins_with("claude") and ("-w" in l or "--worktree" in l):
		return "claude -w"
	if l == "git restore .":
		return "git restore ."
	for s in SPELLS:
		var name: String = s[1]
		if not (name.begins_with("git ") or name.begins_with("gh ")):
			continue
		var key := name.trim_suffix(" -m").trim_suffix(" -c")
		if l == key or l.begins_with(key + " "):
			return name
	return ""


func _layout() -> void:
	var vp := get_viewport_rect().size
	var h := 26.0 if Layout.portrait else 16.0
	var y := vp.y - h - 8.0
	var sizes := [Vector2(h + 10, h), Vector2(80, h), Vector2(h + 10, h)]
	var xs := [vp.x * 0.5 - 40 - 8 - sizes[0].x, vp.x * 0.5 - 40, vp.x * 0.5 + 48]
	for i in 3:
		_buttons[i].size = sizes[i]
		_buttons[i].position = Vector2(round(xs[i]), round(y))


func _process(delta: float) -> void:
	_t += delta
	_flip = maxf(0.0, _flip - delta * 3.2)
	if _closing:
		_open -= delta * 2.8
		if _open <= 0.0:
			_open = 0.0
			_closing = false
			back.emit()
	else:
		var was := _open
		_open = minf(1.0, _open + delta * 1.8)
		if was < 0.3 and _open >= 0.3:
			Sfx.play("page", 1.1)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		_close()
	elif event.is_action_pressed("ui_left"):
		_turn(-1)
	elif event.is_action_pressed("ui_right"):
		_turn(1)
	else:
		return
	get_viewport().set_input_as_handled()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(Pal.INK, 0.8 if overlay else 0.35))
	# The open book.
	var bottom := _buttons[0].position.y - 6.0
	var book := Rect2(8, 30, vp.x - 16, bottom - 30)
	draw_rect(book.grow(2), Pal.INK)
	draw_rect(Rect2(book.position + Vector2(0, 3), book.size), Pal.WOOD_DARK)
	draw_rect(book, Pal.PAPER)
	draw_rect(Rect2(book.position, Vector2(book.size.x, 2)), Pal.WHITE)
	draw_rect(Rect2(book.position.x, book.end.y - 3, book.size.x, 3), Pal.PAPER_SHADE)
	var learned := learned_count()
	PixelFont.draw_title(self, vp.x * 0.5, 6, "SPELLBOOK", Pal.WHITE, Pal.GOLD, 2)
	PixelFont.draw_centered(self, vp.x * 0.5, book.position.y + 4, "%d OF %d SPELLS LEARNED   PAGE %d/%d" % [learned, SPELLS.size(), _page + 1, pages()], Pal.WOOD_DARK)
	var cols := 1 if Layout.portrait else 2
	var rows := per_page() / cols
	var col_w := book.size.x / cols
	if cols == 2:
		# The spine down the middle of an open book.
		draw_rect(Rect2(book.get_center().x - 1, book.position.y + 12, 2, book.size.y - 14), Pal.PAPER_SHADE.darkened(0.15))
	var row_h := (book.size.y - 18.0) / rows
	var first := _page * per_page()
	for i in range(first, mini(first + per_page(), SPELLS.size())):
		var k := i - first
		var s: Array = SPELLS[i]
		var y := book.position.y + 16.0 + (k % rows) * row_h
		var left := book.position.x + (k / rows) * col_w
		var slide := clampf((_t - k * 0.05) * 6.0, 0.0, 1.0)
		var x := left + 8 + (1.0 - slide) * 12.0
		var a := slide
		if known(s):
			var col: Color = Pal.COMMAND.get(_kind(s[1]), Pal.PURPLE)
			draw_rect(Rect2(x - 4, y + 1, 2, row_h - 6), Color(col, a))
			PixelFont.draw(self, Vector2(x, y), s[1], Color(Pal.INK, a))
			PixelFont.draw(self, Vector2(x, y + 9), String(s[2]).to_upper(), Color(col.darkened(0.35), a))
			_wrap(x, y + 18, s[3], left + col_w - x - 6, Color(Pal.WOOD_DARK, a))
		else:
			draw_texture(Sprites.lock(), Vector2(x, y), Color(1, 1, 1, a * 0.7))
			PixelFont.draw(self, Vector2(x + 10, y), "~ SEALED ~", Color(Pal.STONE_LIGHT, a))
			var where := "WIN CHAPTER %d TO LEARN IT" % s[0] if int(s[0]) <= Levels.STORY else "FOUND IN THE ACADEMY"
			PixelFont.draw(self, Vector2(x, y + 9), where, Color(Pal.STONE_LIGHT, a * 0.8))
		if k % rows < rows - 1:
			draw_rect(Rect2(left + 6, y + row_h - 4, col_w - 12, 1), Color(Pal.PAPER_SHADE.darkened(0.1), 0.8))
	_draw_cover_and_flip(book)


## The leather cover, swinging on its left hinge, and a page turning over the spine.
func _draw_cover_and_flip(book: Rect2) -> void:
	if _flip > 0.0:
		var f := 1.0 - _flip
		var spine := book.get_center().x
		var half := book.size.x * 0.5
		var w := absf(cos(f * PI)) * half
		var right_side := (f < 0.5) == (_flip_dir > 0)
		var x := spine if right_side else spine - w
		var sheet := Rect2(x, book.position.y + 1, w, book.size.y - 2)
		draw_rect(sheet, Pal.PAPER.lerp(Pal.PAPER_SHADE, 0.5 + 0.5 * sin(f * PI)))
		draw_rect(Rect2(sheet.end.x - 1 if right_side else sheet.position.x, sheet.position.y, 1, sheet.size.y), Color(Pal.WOOD_DARK, 0.6))
		for k in 6:
			draw_rect(Rect2(sheet.position.x + 4, sheet.position.y + 14 + k * 18, maxf(0.0, w - 10), 1), Color(Pal.STONE_LIGHT, 0.35))
	if _open >= 1.0:
		return
	var o := _open
	# The closed book rests a moment, then the cover swings open on its hinge.
	var swing := clampf((o - 0.3) / 0.7, 0.0, 1.0)
	swing = swing * swing * (3.0 - 2.0 * swing)
	var arrive := 1.0
	var cw := book.size.x * (1.0 - swing)
	if cw < 1.0:
		return
	var cover := Rect2(book.position.x - 2, book.position.y - 2, cw + 4, book.size.y + 4)
	draw_rect(cover.grow(1), Color(Pal.INK, arrive))
	draw_rect(cover, Color("5a2a2a").lerp(Color("3a1a1e"), swing))
	# Tooling: a gold border, corner studs and the emblem.
	var g := Color(Pal.GOLD, arrive * (1.0 - swing * 0.6))
	var inner := cover.grow(-5)
	if inner.size.x > 4:
		draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1)), g)
		draw_rect(Rect2(inner.position.x, inner.end.y - 1, inner.size.x, 1), g)
		draw_rect(Rect2(inner.position, Vector2(1, inner.size.y)), g)
		draw_rect(Rect2(inner.end.x - 1, inner.position.y, 1, inner.size.y), g)
	if cw > book.size.x * 0.5:
		var c := cover.get_center()
		for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			draw_rect(Rect2(c + d * Vector2(cover.size.x * 0.5 - 9, cover.size.y * 0.5 - 9) - Vector2(2, 2), Vector2(4, 4)), g)
		draw_circle(c, 16, Color(Pal.INK, arrive))
		draw_circle(c, 14, g)
		draw_circle(c, 11, Color("5a2a2a"))
		PixelFont.draw_centered(self, c.x, c.y - 4, ">_", g)
		PixelFont.draw_centered(self, c.x, c.y + 22, "SPELLBOOK", g, 1, Pal.INK)
	# The hinge.
	draw_rect(Rect2(cover.position.x, cover.position.y, 3, cover.size.y), Color(Pal.INK, 0.5 * arrive))


## One line of plain meaning, wrapped to two lines if needed.
func _wrap(x: float, y: float, text: String, width: float, col: Color) -> void:
	var words := text.split(" ")
	var line := ""
	var lines: Array[String] = []
	for w in words:
		var tryl := w if line == "" else line + " " + w
		if PixelFont.width(tryl) > width and line != "":
			lines.append(line)
			line = w
		else:
			line = tryl
	lines.append(line)
	for j in mini(lines.size(), 2):
		PixelFont.draw(self, Vector2(x, y + j * 8), lines[j], col)


static func _kind(spell: String) -> String:
	for k in ["init", "add", "commit", "remote", "push", "clone", "switch", "merge", "pull", "stash", "tag", "revert", "reset", "restore"]:
		if k in spell:
			return k
	return "pr" if spell.begins_with("gh") else ""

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
	[1, "git log", "Read past entries", "Lists the commits; --oneline makes it short."],
	[2, "git remote add", "Find the Sky Library", "Links your repo to one on GitHub."],
	[2, "git push", "Send your tale up", "Uploads your commits to the remote."],
	[3, "git clone", "Copy a whole journal", "Downloads a repo with all its history."],
	[4, "git switch -c", "Begin a side quest", "Creates a branch and moves onto it."],
	[5, "git merge", "Bring the tale home", "Joins another branch into this one."],
	[5, "git branch -d", "Close a finished quest", "Deletes a branch that is already merged."],
	[6, "conflict", "Two tales disagree", "Edit the file, then add and commit it."],
	[6, "git checkout --ours", "Keep your own page", "In a conflict, takes your side of a file (--theirs: theirs)."],
	[7, "gh pr create", "Ask the council", "Opens a pull request for review."],
	[8, "git restore", "Unwrite a careless edit", "Throws away changes not yet committed."],
	[8, "git diff", "Compare the pages", "Shows exactly which lines changed."],
	[9, "git revert", "An honest undo page", "A new commit that undoes an old one."],
	[10, "git reset", "Unwrite unsent pages", "Moves the branch back. Only for unpushed work."],
	[11, "git pull", "Hear the others' tales", "Fetches and merges the remote's new commits."],
	[11, "git fetch", "Listen without joining", "Downloads new commits without merging them."],
	[12, "git stash", "Put work aside", "Shelves changes; git stash pop brings them back."],
	[13, "git tag", "Raise a banner", "Names a commit, like v1.0."],
	[14, "gh release create", "Send the herald", "Publishes a GitHub release for a tag."],
	[15, "gh workflow run deploy", "Open the portal", "Runs the deploy workflow to ship it."],
	[16, "gh pr merge", "The council agrees", "Merges a pull request once checks pass."],
	[17, "deploy -f version=", "Roll back the realm", "Redeploys an older, healthy version."],
	[18, ".gitignore", "Keep secrets out", "Files listed there are never committed."],
	[18, "git rm --cached", "Untrack a secret", "Stops tracking a file but keeps it on disk."],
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


const LEATHER := Color("5a2a2a")
const LEATHER_DARK := Color("3a1a1e")
const LEATHER_HI := Color("7a3a34")
const PARCH := Color("ead9b0")
const PARCH_EDGE := Color("cdb584")
const INK_BROWN := Color("3a2418")


## Where the book sits: the leather cover, and one page (phone) or two (desktop).
func _geom() -> Dictionary:
	var vp := get_viewport_rect().size
	var bottom := _buttons[0].position.y - 12.0
	var top := 26.0
	var cover := Rect2(6, top, vp.x - 12, bottom - top)
	if not Layout.portrait:
		cover = Rect2(round(vp.x * 0.5 - minf(vp.x - 12, 452) * 0.5), top, minf(vp.x - 12, 452), bottom - top)
	var g := {"vp": vp, "cover": cover}
	if Layout.portrait:
		# One page, bound on the left.
		g.spine = cover.position.x + 10.0
		g.pages = [Rect2(cover.position.x + 14, cover.position.y + 7, cover.size.x - 28, cover.size.y - 24)]
	else:
		var cx := round(cover.get_center().x)
		g.spine = cx
		var pw := cover.size.x * 0.5 - 16.0
		g.pages = [Rect2(cx - pw - 1, cover.position.y + 7, pw, cover.size.y - 24), Rect2(cx + 1, cover.position.y + 7, pw, cover.size.y - 24)]
	return g


func _draw() -> void:
	var g := _geom()
	var vp: Vector2 = g.vp
	draw_rect(Rect2(Vector2.ZERO, vp), Color(Pal.INK, 0.82 if overlay else 0.45))
	var cover: Rect2 = g.cover
	PixelFont.draw_title(self, vp.x * 0.5, 6, "SPELLBOOK", Pal.WHITE, Pal.GOLD, 2)
	# A heavy book: shadow, the lower board's thick edge, then the leather cover with worn
	# gold tooling, scuffs and brass corner guards.
	_round(Rect2(cover.position + Vector2(4, 8), cover.size), 5, Color(Pal.INK, 0.55))
	_round(Rect2(cover.position + Vector2(0, 4), cover.size).grow(1), 5, Pal.INK)
	_round(Rect2(cover.position + Vector2(0, 4), cover.size), 5, LEATHER_DARK.darkened(0.3))
	_round(cover.grow(1), 5, Pal.INK)
	_round(cover, 5, LEATHER)
	for i in int(cover.size.y / 4):
		var gx := cover.position.x + 4 + (i * 53 % 23)
		draw_rect(Rect2(gx, cover.position.y + 3 + i * 4, cover.size.x - 8 - (i * 29 % 30), 1), Color(LEATHER_HI, 0.18 + (i % 3) * 0.05))
	# Scuffs where hands have held it: worn, paler leather along the edges.
	for k in 14:
		var h := k * 7919 % 1000
		var along := h / 1000.0
		var on_top := k % 2 == 0
		var wx: float = cover.position.x + 8 + along * (cover.size.x - 24)
		var wy: float = (cover.position.y + 1 if on_top else cover.end.y - 3)
		draw_rect(Rect2(wx, wy, 4 + h % 9, 2), Color(LEATHER_HI.lightened(0.15), 0.45))
	for k in 6:
		var h := k * 4271 % 1000
		var wy: float = cover.position.y + 12 + h / 1000.0 * (cover.size.y - 30)
		draw_rect(Rect2(cover.position.x + 1, wy, 2, 3 + h % 6), Color(LEATHER_HI.lightened(0.15), 0.4))
		draw_rect(Rect2(cover.end.x - 3, wy + 9, 2, 3 + h % 5), Color(LEATHER_HI.lightened(0.15), 0.4))
	draw_rect(Rect2(cover.position.x + 5, cover.position.y, cover.size.x - 10, 1), LEATHER_HI)
	draw_rect(Rect2(cover.position.x + 5, cover.end.y - 2, cover.size.x - 10, 2), LEATHER_DARK)
	# Gold tooling, rubbed away in places.
	var tool := cover.grow(-3)
	var tx := tool.position.x + 8
	while tx < tool.end.x - 8:
		var seg := 6 + int(tx) * 13 % 11
		var worn := int(tx) * 31 % 7 == 0
		if not worn:
			draw_rect(Rect2(tx, tool.position.y, minf(seg, tool.end.x - 8 - tx), 1), Color(Pal.GOLD, 0.5))
			draw_rect(Rect2(tx, tool.end.y - 1, minf(seg, tool.end.x - 8 - tx), 1), Color(Pal.GOLD, 0.45))
		tx += seg + 1
	# Brass corner guards, rounded, their shine worn to the metal underneath.
	for ci in 4:
		var right := ci % 2 == 1
		var bottom := ci >= 2
		var corner := Vector2(cover.end.x - 11 if right else cover.position.x - 1, cover.end.y - 11 if bottom else cover.position.y - 1)
		var cg := Rect2(corner, Vector2(12, 12))
		_round(cg.grow(1), 4, Pal.INK)
		_round(cg, 4, Color("8a6a2e"))
		var inner := Vector2(corner.x + (0 if right else 6), corner.y + (0 if bottom else 6))
		draw_rect(Rect2(inner, Vector2(6, 6)), LEATHER)
		draw_rect(Rect2(corner + Vector2(2, 2) if not (right or bottom) else corner + Vector2(right if 1 else 0, 0) + Vector2(3, 2), Vector2(3, 1)), Color("e8c56a"))
		draw_rect(Rect2(corner + Vector2(5, 5), Vector2(2, 2)), Pal.INK)
		draw_rect(Rect2(corner + Vector2(5, 5), Vector2(1, 1)), Color("e8c56a"))
	var pages: Array = g.pages
	var spine: float = g.spine
	if Layout.portrait:
		# The binding: a raised spine with stitching and bands.
		draw_rect(Rect2(cover.position.x + 3, cover.position.y + 4, 9, cover.size.y - 8), LEATHER_DARK)
		draw_rect(Rect2(cover.position.x + 11, cover.position.y + 4, 1, cover.size.y - 8), Pal.INK)
		for band in 4:
			var by := cover.position.y + 20 + band * (cover.size.y - 40) / 3.0
			draw_rect(Rect2(cover.position.x + 3, by, 9, 3), Pal.INK)
			draw_rect(Rect2(cover.position.x + 3, by, 9, 1), LEATHER_HI)
		var sy := cover.position.y + 14.0
		while sy < cover.end.y - 14.0:
			draw_rect(Rect2(cover.position.x + 6, sy, 3, 1), Color(Pal.GOLD, 0.5))
			sy += 8.0
	# The page block: a thick stack of sheets showing at the outer edges and the foot.
	var depth := 8
	for i in pages.size():
		var pg: Rect2 = pages[i]
		var outer_left := i == 0 and pages.size() == 2
		var dir := -1.0 if outer_left else 1.0
		var block := Rect2(pg.position + Vector2(dir * depth if outer_left else 0.0, 0), pg.size + Vector2(depth, depth))
		if outer_left:
			block.position.x = pg.position.x - depth
		_round(block.grow(1), 3, Pal.INK)
		_round(block, 3, PARCH_EDGE)
		# Sheet lines along the foot and the outer side.
		for k in depth:
			var c := PARCH_EDGE.darkened(0.28) if k % 2 == 0 else PARCH_EDGE.lightened(0.12)
			draw_rect(Rect2(block.position.x + 3, pg.end.y + k, block.size.x - 6, 1), c)
			var sx: float = pg.position.x - 1 - k if outer_left else pg.end.x + k
			draw_rect(Rect2(sx, pg.position.y + 3, 1, block.size.y - 6), c)
		# Grime where thumbs turn the pages.
		var tx2: float = block.position.x + 2 if outer_left else block.end.x - 8
		draw_rect(Rect2(tx2, block.end.y - 10, 6, 8), Color(INK_BROWN, 0.12))
	for i in pages.size():
		_draw_page(pages[i], i, pages.size(), spine)
	if pages.size() == 2:
		# The fold: a dark crease where the pages meet the binding.
		var p0: Rect2 = pages[0]
		draw_rect(Rect2(spine - 1, p0.position.y - 1, 2, p0.size.y + depth + 2), INK_BROWN)
		draw_rect(Rect2(spine - 3, p0.end.y + depth, 6, 4), LEATHER_DARK)
	# A ribbon bookmark hanging out of the foot.
	# It lies in the fold and only its tail shows below the pages.
	var rx: float = spine + 3.0 if pages.size() == 2 else (pages[-1] as Rect2).position.x + 6.0
	var ry0: float = (pages[-1] as Rect2).end.y + 4
	var ry1: float = cover.end.y + 12
	draw_rect(Rect2(rx - 1, ry0, 6, ry1 - ry0), Pal.INK)
	draw_rect(Rect2(rx, ry0, 4, ry1 - ry0), Pal.RED.darkened(0.15))
	draw_rect(Rect2(rx, ry0, 1, ry1 - ry0), Pal.RED.lightened(0.2))
	draw_colored_polygon(PackedVector2Array([Vector2(rx, ry1), Vector2(rx + 2, ry1 - 3), Vector2(rx + 4, ry1)]), Pal.INK)
	_draw_cover_and_flip(g)


## One parchment page: shading into the gutter, a running head, four or eight spells, a folio.
func _draw_page(pg: Rect2, index: int, count: int, spine: float) -> void:
	# Thick vellum: rounded corners, a firm bevelled edge rather than a floppy sheet.
	_round(pg.grow(1), 3, Pal.INK)
	_round(pg, 3, PARCH)
	draw_rect(Rect2(pg.position.x + 3, pg.position.y + 1, pg.size.x - 6, 1), Color("f6e9c8"))
	draw_rect(Rect2(pg.position.x + 3, pg.end.y - 2, pg.size.x - 6, 1), PARCH_EDGE)
	draw_rect(Rect2(pg.position.x + 1, pg.position.y + 3, 1, pg.size.y - 6), Color("f2e2bd") if index == 0 or count == 1 else PARCH_EDGE)
	draw_rect(Rect2(pg.end.x - 2, pg.position.y + 3, 1, pg.size.y - 6), PARCH_EDGE if index == 0 and count == 2 else Color("f2e2bd"))
	# Age: a faint ring stain on one page, a darker water mark at the foot of the other.
	var seed_ := index + _page * 2
	if seed_ % 3 == 0:
		var rc := Vector2(pg.position.x + pg.size.x * (0.62 + 0.1 * (seed_ % 2)), pg.position.y + pg.size.y * 0.55)
		draw_arc(rc, 11.0, 0.3, TAU - 0.6, 24, Color("b8955f", 0.35), 1.0)
		draw_arc(rc, 10.0, 1.0, TAU - 1.4, 20, Color("b8955f", 0.2), 1.0)
	else:
		draw_rect(Rect2(pg.position.x + 6, pg.end.y - 9, pg.size.x * 0.4, 6), Color("c9ab78", 0.25))
		draw_rect(Rect2(pg.position.x + 10, pg.end.y - 11, pg.size.x * 0.25, 2), Color("c9ab78", 0.18))
	# Light falls from the outside; the paper darkens as it curves into the binding.
	var toward_left := index == 1 or count == 1
	for band in 5:
		var w := 3.0
		var x: float = pg.position.x + band * w if toward_left else pg.end.x - (band + 1) * w
		draw_rect(Rect2(x, pg.position.y, w, pg.size.y), Color(INK_BROWN, 0.16 - band * 0.03))
	# Foxing: a few soft age spots, fixed per page.
	for k in 5:
		var h := (index * 7 + k * 13 + _page * 5) % 97
		var spot := Vector2(pg.position.x + 10 + (h * 31 % int(maxf(pg.size.x - 20, 1))), pg.position.y + 14 + (h * 17 % int(maxf(pg.size.y - 28, 1))))
		draw_rect(Rect2(spot, Vector2(2 + h % 3, 1 + h % 2)), Color(PARCH_EDGE, 0.5))
	draw_rect(Rect2(pg.position.x, pg.end.y - 1, pg.size.x, 1), Color(PARCH_EDGE, 0.9))
	# Running head.
	var cx := pg.position.x + pg.size.x * 0.5
	var head := "SPELLS OF THE ROAD" if index == 0 else "%d OF %d LEARNED" % [learned_count(), SPELLS.size()]
	if count == 1:
		head = "%d OF %d SPELLS LEARNED" % [learned_count(), SPELLS.size()]
	PixelFont.draw_centered(self, cx, pg.position.y + 4, head, Color(INK_BROWN, 0.7))
	var hw := PixelFont.width(head) * 0.5 + 6
	for side in [-1, 1]:
		var lx: float = cx + side * hw
		draw_rect(Rect2(minf(lx, lx + side * 14), pg.position.y + 8, 14, 1), Color(Pal.GOLD.darkened(0.3), 0.8))
	# Spells.
	var per := per_page() / count
	var first := _page * per_page() + index * per
	var top := pg.position.y + 17.0
	var row_h := (pg.size.y - 30.0) / per
	for k in per:
		var i := first + k
		if i >= SPELLS.size():
			break
		var sp: Array = SPELLS[i]
		var y := top + k * row_h
		var slide := clampf((_t - k * 0.05 - index * 0.12) * 6.0, 0.0, 1.0)
		var a := slide
		var x := pg.position.x + 14 + (1.0 - slide) * 6.0
		var right := pg.end.x - 8
		if known(sp):
			var col: Color = Pal.COMMAND.get(_kind(sp[1]), Pal.PURPLE)
			# A little rune gem beside each spell.
			draw_rect(Rect2(x - 9, y + 1, 5, 5), Color(Pal.INK, a))
			draw_rect(Rect2(x - 8, y + 2, 3, 3), Color(col, a))
			draw_rect(Rect2(x - 8, y + 2, 1, 1), Color(Pal.WHITE, 0.7 * a))
			PixelFont.draw(self, Vector2(x, y), sp[1], Color(INK_BROWN, a))
			PixelFont.draw(self, Vector2(x, y + 9), String(sp[2]).to_upper(), Color(col.darkened(0.45), a))
			_wrap(x, y + 18, sp[3], right - x, Color(Color("6b4a32"), a))
		else:
			draw_texture(Sprites.lock(), Vector2(x - 10, y), Color(1, 1, 1, a * 0.6))
			PixelFont.draw(self, Vector2(x, y), "~ sealed ~", Color(PARCH_EDGE.darkened(0.25), a))
			var where := "WIN CHAPTER %d TO LEARN IT" % sp[0] if int(sp[0]) <= Levels.STORY else "FOUND IN THE ACADEMY"
			PixelFont.draw(self, Vector2(x, y + 9), where, Color(PARCH_EDGE.darkened(0.2), a * 0.9))
		if k < per - 1 and i + 1 < SPELLS.size():
			# A small flourish between entries.
			var fy := y + row_h - 4
			draw_rect(Rect2(cx - 18, fy, 14, 1), Color(PARCH_EDGE, 0.9))
			draw_rect(Rect2(cx + 4, fy, 14, 1), Color(PARCH_EDGE, 0.9))
			draw_rect(Rect2(cx - 1, fy - 1, 2, 3), Color(Pal.GOLD.darkened(0.3), 0.8))
	# A dog-eared corner, folded down long ago.
	if (index == count - 1) and _page % 2 == 0:
		var e := Vector2(pg.end.x, pg.position.y)
		draw_colored_polygon(PackedVector2Array([e + Vector2(-9, -1), e + Vector2(1, -1), e + Vector2(1, 9)]), Color(Pal.INK, 0.85 if overlay else 0.5))
		draw_colored_polygon(PackedVector2Array([e + Vector2(-9, 0), e + Vector2(0, 9), e + Vector2(-9, 9)]), PARCH_EDGE)
		draw_line(e + Vector2(-9, 0), e + Vector2(0, 9), INK_BROWN, 1.0)
	# Folio at the outer foot.
	var folio := str(_page * count + index + 1)
	var fx: float = pg.position.x + 8 if (count == 2 and index == 0) else pg.end.x - 8 - PixelFont.width(folio)
	PixelFont.draw(self, Vector2(fx, pg.end.y - 11), folio, Color(INK_BROWN, 0.6))


## A filled rectangle with pixel-rounded corners of radius r.
func _round(rect: Rect2, r: int, col: Color) -> void:
	r = mini(r, int(minf(rect.size.x, rect.size.y) * 0.5))
	if r <= 0:
		draw_rect(rect, col)
		return
	draw_rect(Rect2(rect.position.x, rect.position.y + r, rect.size.x, rect.size.y - r * 2), col)
	for k in r:
		# Inset of row k from the corner, on a quarter circle.
		var dy := r - k - 0.5
		var inset := float(r) - sqrt(maxf(0.0, float(r * r) - dy * dy))
		inset = round(inset)
		draw_rect(Rect2(rect.position.x + inset, rect.position.y + k, rect.size.x - inset * 2, 1), col)
		draw_rect(Rect2(rect.position.x + inset, rect.end.y - 1 - k, rect.size.x - inset * 2, 1), col)


## The leather cover, swinging on its hinge, and a page turning over the spine.
func _draw_cover_and_flip(g: Dictionary) -> void:
	var pages: Array = g.pages
	var cover: Rect2 = g.cover
	if _flip > 0.0:
		var f := 1.0 - _flip
		var spine: float = g.spine
		var pg: Rect2 = pages[-1]
		var half := pg.size.x
		var w := absf(cos(f * PI)) * half
		var right_side := (f < 0.5) == (_flip_dir > 0) or pages.size() == 1
		var x := spine if right_side else spine - w
		var sheet := Rect2(x, pg.position.y - 1, w, pg.size.y + 2)
		draw_rect(sheet.grow(1), Pal.INK)
		draw_rect(sheet, PARCH.lerp(PARCH_EDGE, 0.3 + 0.5 * sin(f * PI)))
		for k in 7:
			draw_rect(Rect2(sheet.position.x + 5, sheet.position.y + 16 + k * 16, maxf(0.0, w - 12), 1), Color(PARCH_EDGE.darkened(0.1), 0.5))
	if _open >= 1.0:
		return
	var swing := clampf((_open - 0.3) / 0.7, 0.0, 1.0)
	swing = swing * swing * (3.0 - 2.0 * swing)
	# The front cover lies over the right-hand page (or the single page) and swings open to the left.
	var hinge: float = g.spine
	var span: float = cover.end.x - hinge
	var cw := span * (1.0 - swing)
	if cw < 1.0:
		return
	var c := Rect2(hinge, cover.position.y - 1, cw, cover.size.y + 2)
	draw_rect(c.grow(1), Pal.INK)
	draw_rect(c, LEATHER.lerp(LEATHER_DARK, swing))
	var gl := Color(Pal.GOLD, 1.0 - swing * 0.6)
	var inner := c.grow(-5)
	if inner.size.x > 4:
		for r in [Rect2(inner.position, Vector2(inner.size.x, 1)), Rect2(inner.position.x, inner.end.y - 1, inner.size.x, 1), Rect2(inner.position, Vector2(1, inner.size.y)), Rect2(inner.end.x - 1, inner.position.y, 1, inner.size.y)]:
			draw_rect(r, gl)
	if cw > span * 0.6:
		var ce := c.get_center()
		draw_circle(ce, 16, Pal.INK)
		draw_circle(ce, 14, gl)
		draw_circle(ce, 11, LEATHER)
		PixelFont.draw_centered(self, ce.x, ce.y - 4, ">_", gl)
		PixelFont.draw_centered(self, ce.x, ce.y + 22, "SPELLBOOK", gl, 1, Pal.INK)
	draw_rect(Rect2(c.position.x, c.position.y, 3, c.size.y), Color(Pal.INK, 0.5))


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

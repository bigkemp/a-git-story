class_name BlockLogo
extends Object

## The big title logo (P's style reference, 2026-12-07): huge chunky block letters in warm red,
## each letter a slab leaning its own way, with a deep dark extrusion, an ink outline, a hot top
## edge and a slit across the middle so they read as carved blocks. Our own letterforms, built on a
## 4x5 grid of square cells.

const GLYPHS := {
	"A": [".###.", "##.##", "#####", "##.##", "##.##"],
	"G": ["#####", "##...", "##.##", "##.##", "#####"],
	"I": ["##", "##", "##", "##", "##"],
	"T": ["####", ".##.", ".##.", ".##.", ".##."],
	"S": ["#####", "##...", "#####", "...##", "#####"],
	"O": ["#####", "##.##", "##.##", "##.##", "#####"],
	"R": ["####.", "##.##", "####.", "##.##", "##.##"],
	"Y": ["##.##", "##.##", "#####", ".###.", ".###."],
	" ": ["..", "..", "..", "..", ".."],
}

const FACE := Color("d8392b")
const FACE_HI := Color("ff7a4a")
const FACE_LO := Color("a82a24")
const SLIT := Color("6e1420")
const DEPTH := Color("4a0f22")
const DEPTH_HI := Color("6b1830")
const INK := Color("12060e")
const GRAIN := Color("c0342a")
const FLECK := Color("e04a38")
const RIM := Color("ffc070")
## Each letter leans a little (pixels of shift per cell row) and sits a little up or down.
const LEAN := [1, -1, 0, 1, -1, 1, 0, -1]
const HOP := [0, -2, 1, -1, 2, 0, -2, 1]


static func width(word: String, c: int) -> int:
	var w := 0
	for ch in word:
		w += (GLYPHS.get(ch, GLYPHS[" "])[0] as String).length() * c + c
	return w - c


static func height(c: int) -> int:
	return 5 * c


## Draws the word with its top-left at `at`. `t` animates a gleam across the faces.
static func draw(ci: CanvasItem, word: String, at: Vector2, c: int, t: float = 0.0, seed: int = 0) -> void:
	var depth := maxi(3, c / 2)
	var letters: Array = []
	var x := at.x
	for i in word.length():
		var g: Array = GLYPHS.get(word[i], GLYPHS[" "])
		var k := i + seed
		letters.append([g, Vector2(x, at.y + HOP[k % HOP.size()]), LEAN[k % LEAN.size()]])
		x += (g[0] as String).length() * c + c
	# Back to front: extrusion of every letter, outline, then faces, so letters never cut into
	# each other's faces.
	for pass_i in 3:
		for L in letters:
			var g: Array = L[0]
			var o: Vector2 = L[1]
			var lean: int = L[2]
			for r in g.size():
				var row: String = g[r]
				for q in row.length():
					if row[q] != "#":
						continue
					var cell := Rect2(o.x + q * c, o.y + r * c, c, c)
					var k := lean * 0.14
					var mid := o.y + 2.5 * c
					match pass_i:
						0:
							for d in range(depth, 0, -1):
								_quad(ci, Rect2(cell.position + Vector2(d, d), cell.size), k, mid + d, INK if d == depth else (DEPTH_HI if d == 1 else DEPTH))
						1:
							_quad(ci, cell.grow(1), k, mid, INK)
						2:
							var above := r > 0 and q < (g[r - 1] as String).length() and (g[r - 1] as String)[q] == "#"
							var below := r < g.size() - 1 and (g[r + 1] as String)[q] == "#"
							var left := q > 0 and row[q - 1] == "#"
							_quad(ci, cell, k, mid, FACE)
							if not above:
								_quad(ci, Rect2(cell.position, Vector2(c, maxi(1, c / 4))), k, mid, FACE_HI)
							if not left:
								_quad(ci, Rect2(cell.position, Vector2(1, c)), k, mid, FACE_HI)
							var right := q < row.length() - 1 and row[q + 1] == "#"
							if not below:
								_quad(ci, Rect2(cell.position.x, cell.end.y - maxi(1, c / 5), c, maxi(1, c / 5)), k, mid, FACE_LO)
							if not right:
								_quad(ci, Rect2(cell.end.x - 1, cell.position.y, 1, c), k, mid, FACE_LO)
							# Carved grain: a few darker chips and pale flecks in every block.
							var hsh := (int(o.x) * 31 + r * 17 + q * 13) % 97
							for gi in 2:
								var gx := (hsh * (gi + 3) + gi * 7) % maxi(1, c - 2) + 1
								var gy := (hsh * (gi + 5) + gi * 11) % maxi(1, c - 2) + 1
								_quad(ci, Rect2(cell.position + Vector2(gx, gy), Vector2(1 + (gi % 2), 1)), k, mid, GRAIN if gi == 0 else FLECK)
							# Warm rim light: a gold top edge on the top of each letter.
							if not above:
								_quad(ci, Rect2(cell.position + Vector2(1, 0), Vector2(c - 2, 1)), k, mid, RIM)
							# The carved slit between the second and third rows.
							if r == 2 and above:
								_quad(ci, Rect2(cell.position.x, cell.position.y, c, 1), k, mid, SLIT)


## A rectangle sheared sideways about pivot_y (k pixels across per pixel down), pixel-snapped.
static func _quad(ci: CanvasItem, r: Rect2, k: float, pivot_y: float, col: Color) -> void:
	var s0 := round((pivot_y - r.position.y) * k)
	var s1 := round((pivot_y - r.end.y) * k)
	if s0 == s1:
		ci.draw_rect(Rect2(r.position + Vector2(s0, 0), r.size), col)
		return
	# Draw in horizontal strips so edges step in whole pixels, like the rest of the art.
	var y := r.position.y
	while y < r.end.y:
		var sh := round((pivot_y - (y + 0.5)) * k)
		var y2 := y + 1.0
		while y2 < r.end.y and round((pivot_y - (y2 + 0.5)) * k) == sh:
			y2 += 1.0
		ci.draw_rect(Rect2(r.position.x + sh, y, r.size.x, y2 - y), col)
		y = y2

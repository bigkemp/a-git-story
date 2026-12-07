class_name Pal
extends Object

## The colours, taken from Pixelbound's art/palette.txt so the two games read as siblings.

const INK := Color("0c0a09")
const VOID := Color("140f0d")
const SOIL := Color("1c1613")
const DARK := Color("241c18")
const STONE := Color("2a2420")
const STONE_HI := Color("3a312c")
const STONE_LIGHT := Color("4a4744")
const STONE_TOP := Color("5c534c")
const WOOD := Color("8d6b4a")
const WOOD_DARK := Color("6e5a3a")
const PAPER := Color("e7d7b1")
const PAPER_SHADE := Color("d9c9a8")
const WHITE := Color("f2f2f2")
const GOLD := Color("e0b15a")
const ORANGE := Color("e07a3d")
const RUST := Color("c4522a")
const RED := Color("e24a4a")
const YELLOW := Color("f0c14a")
const GREEN := Color("3ecf8e")
const MOSS := Color("3f6b55")
const MOSS_DARK := Color("2c4a3e")
const LEAF := Color("5a8f6e")
const SKY_BLUE := Color("7ec8ff")
const BLUE := Color("3d8bfd")
const NAVY := Color("2a4a6a")
const ICE := Color("a8d8f0")
const PURPLE := Color("d27bff")
const LILAC := Color("c9b6ff")
const DUSK := Color("8d8fbf")
const NIGHT_0 := Color("1c1630")
const NIGHT_1 := Color("3b3052")
const NIGHT_2 := Color("5a4a7a")
const NIGHT_3 := Color("1e1e3a")
const NIGHT_4 := Color("2e2e5a")
const NIGHT_5 := Color("4a4a80")
const MIST := Color("d7efe8")
const TEAL := Color("4fd1c5")

## One colour per git command, used for its blocks, its terminal echo and its HUD tag.
const COMMAND := {
	"init": GREEN,
	"remote": SKY_BLUE,
	"clone": ICE,
	"add": YELLOW,
	"commit": ORANGE,
	"push": PURPLE,
	"branch": TEAL,
	"switch": TEAL,
	"checkout": TEAL,
	"merge": BLUE,
	"conflict": RED,
	"fix": GOLD,
	"pr": LILAC,
	"gh": LILAC,
	"pr_merge": PURPLE,
	"ai": Color("ff9a5c"),
	"worktree": TEAL,
	"worktree_remove": DUSK,
}


static func shade(c: Color, amount: float = 0.28) -> Color:
	return c.darkened(amount)


static func light(c: Color, amount: float = 0.35) -> Color:
	return c.lightened(amount)

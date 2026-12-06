class_name Layout
extends Object

## Screen layout shared by every screen. On a phone held upright the game switches to portrait:
## a narrower base resolution (so the pixel art and text come out bigger), the level on top and
## the terminal docked underneath.

const LANDSCAPE := Vector2i(480, 272)
const PORTRAIT_W := 240

static var portrait := false


## Height of the level view at the top in portrait; the docked terminal gets the rest.
static func game_h(viewport_h: float) -> float:
	return clampf(round(viewport_h * 0.56), 240.0, 320.0)

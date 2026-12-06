# A Git Story

An original puzzle platformer about git, built in Godot 4.7 (GL Compatibility). The level's path
is missing pieces; typing the right git commands into the in-game terminal builds them.

Visual style follows Pixelbound (Tower Ascention Clone): 480x272 pixel art, integer scaled on
desktop, its warm-dark palette, chunky inked sprites and a 5x8 pixel font (with lowercase for commands).

## Run

Open the folder in Godot 4.7 and press Play, or:

    godot --path .

Touch controls show automatically on phones, tablets and touch screens. Force them with
`godot --path . -- --touch`.

## Controls

- Move: arrows / A D. Jump: Space / W / Up. Terminal: Enter (or T). Pause: Esc.
- In the terminal: Up/Down for history, Tab completes, Esc closes.
- Touch: left/right/jump buttons, the >_ button opens the terminal, which has tappable word chips
  and a KEYS chip for the phone keyboard.

## Level 1: First Push (goal: Push to GitHub)

| Command | What it builds |
| --- | --- |
| `git init` | bridge over the first gap |
| `git remote add origin <url>` | cable bridge over the second gap |
| `git clone <url>` | both bridges at once (the shortcut path) |
| `git add <file>` / `git add .` | two steps per file (README.md, app.js) |
| `git commit -m "msg"` | a raft that ferries you over the pit |
| `git push -u origin main` | the lift up to GitHub's cloud |

The terminal answers like real git: `fatal: not a git repository`, `nothing added to commit`,
`The current branch main has no upstream branch`, `src refspec master does not match any`, typo
suggestions, and so on. `git status`, `git log`, `git remote -v`, `ls`, `cat`, `help` and `hint` work.
Falling resets you to the last island ("HEAD RESET"). Stars: 3 for no errors, 2 for 3 or fewer.

## Layout

- `scripts/game/git_repo.gd`: the git model and command interpreter (no engine nodes; tested).
- `scripts/game/level.gd`: level 1 geometry and how each command's result becomes a platform.
- `scripts/ui/terminal.gd`, `hud.gd`, `touch_controls.gd`, `title_screen.gd`, `results_screen.gd`.
- `scripts/art/`: palette and pixel sprites written as character grids; `scripts/ui/pixel_font.gd`.
- `scripts/core/sfx.gd`: chiptune sound effects synthesised at start-up (no audio files).

## Checks

    godot --headless -s tests/test_git_repo.gd          # git model, 30 checks
    godot --path . -- --capture --shots=/tmp/shots      # bot plays level 1, saves screenshots
    godot --path . -- --capture --clone --shots=...     # same, clone path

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

## Levels

Order: local first, then remote, then clone, then branching, merging, conflicts and pull
requests. Each level unlocks after the one before. Each command only builds when typed at its >_
post at the edge of its gap.

| Level | Goal | Commands |
| --- | --- | --- |
| 1 First Commit | Save your first commit (local only) | `git init`, `git add`, `git commit -m` |
| 2 First Push | Push to GitHub | `git remote add origin <url>`, `git push -u origin main` |
| 3 Clone It | Push from a clone | `git clone <url>`, `git add`, `git commit`, `git push` |
| 4 Branch Out | Commit on a new branch (main stays untouched) | `git branch`, `git switch` (or `switch -c`) |
| 5 Merge | Get the ladder and the bridge onto main | `git merge ladder` (fast-forward), `git merge bridge` (merge commit) |
| 6 Conflict | Fix a merge conflict | `git merge`, `cat`, `git checkout --theirs`, `git add`, `git commit` |
| 7 Pull Request | Merge a fix into protected main | `git switch -c`, `git push -u origin <branch>`, `gh pr create`, `gh pr merge` |
| 8 Undo | Throw away a bad edit, unstage a secret | `git restore <file>`, `git restore --staged <file>` |
| 9 Rollback | Undo a commit that's already on GitHub | `git revert HEAD`, `git push` (force push is refused) |
| 10 Time Travel | Drop two unpushed commits | `git log --oneline`, `git reset --hard HEAD~2` |
| 11 Behind | Push after a teammate pushed first | `git push` (rejected), `git pull`, `git push` |
| 12 Stash | Park unfinished work, switch, come back | `git stash`, `git switch`, `git stash pop` |

Branch levels use layers: a piece on a branch is only solid while that branch (or the file it
needs) is checked out, so `git switch main` makes branch-only platforms fade to outlines.

The GitHub address is on a sign in levels 2 and 3 and on the HUD. The terminal answers like real
git (same errors and hints). `git status`, `git log`, `git remote -v`, `ls`, `cat`, `help` and `hint`
work. Falling resets you to the last island. Stars: 3 for no errors, 2 for 3 or fewer.

Level data lives in `scripts/game/levels.gd`.

## Layout

- `scripts/game/git_repo.gd`: the git model and command interpreter (no engine nodes; tested).
- `scripts/game/level.gd`: builds a level from its data and turns each command's result into platforms.
- `scripts/ui/terminal.gd`, `hud.gd`, `touch_controls.gd`, `title_screen.gd`, `results_screen.gd`.
- `scripts/art/`: palette and pixel sprites written as character grids; `scripts/ui/pixel_font.gd`.
- `scripts/core/sfx.gd`: chiptune sound effects synthesised at start-up (no audio files).

## Checks

    godot --headless -s tests/test_git_repo.gd          # git model, 30 checks
    godot --path . -- --capture --shots=/tmp/shots      # bot plays all levels, saves screenshots
    tools/build_web.sh <godot> <out dir>                # web build packed for the artifact host

class_name Story
extends Object

## The narrator. One continuous tale across the levels: your journal (the repository) starts in
## a quiet valley, goes up to the Sky Library (GitHub), survives a disaster, gains companions
## (Mira and Sam), side quests (branches), quarrels (conflicts), a council (pull requests) and
## mistakes that can be unwritten.
##
## The narrator hints at what to do in story words and never names the command. Each step has:
##   [nudge before it, line once it's done, a clearer clue for the second "hint"]
## The third "hint" gives the real command (Level.level_hint). Lines are plain data so they can
## be voiced later.

const LINES := {
	1: {
		"chapter": "CHAPTER 1 - THE EMPTY JOURNAL",
		"intro": [
			"Every adventure begins with a story. Yours begins in this little valley.",
			"But a story nobody writes down is soon forgotten.",
		],
		"steps": {
			"init": [
				"First, you need a journal. Start one for this place at the post ahead.",
				"A fresh journal, bound and ready. From now on, this place has a memory.",
				"Your journal is a repository. You want to initialize one.",
			],
			"add": [
				"Gather the pages you want to keep: README.md and app.js. Into the satchel!",
				"Pages gathered. Nothing is written in ink yet, but you know what to keep.",
				"Putting pages aside to be saved is called staging. You add them.",
			],
			"commit": [
				"Now seal those pages into the journal, with a few words about this moment.",
				"Sealed in ink. Whatever happens now, this moment can always be found again.",
				"Sealing staged pages with a message is a commit.",
			],
		},
		"win": "Chapter one, written. But one journal in one valley is a fragile thing...",
	},
	2: {
		"chapter": "CHAPTER 2 - THE SKY LIBRARY",
		"intro": [
			"Above the hills floats the Sky Library, where tales are kept safe for everyone.",
			"Its address is written on the sign. Your journal doesn't know the way yet.",
		],
		"steps": {
			"remote": [
				"Teach your journal the way to the Library. Call that place 'origin'.",
				"The journal now remembers the road to the sky.",
				"A far-away copy of your journal is a remote. Add one named origin.",
			],
			"push": [
				"Now send your sealed chapters up the road, to the Library's main shelf.",
				"Your chapters rise into the clouds. Safe, even if the valley floods.",
				"Sending commits up to a remote is a push. To origin, branch main.",
			],
		},
		"win": "Your story lives in the Sky Library now. Just in time, as it turns out...",
	},
	3: {
		"chapter": "CHAPTER 3 - FROM THE ASHES",
		"intro": [
			"A spark, a gust, and your camp burned down. The journal with it.",
			"But you sent a copy to the Sky Library. Ask for it back.",
		],
		"steps": {
			"clone": [
				"Ask the Library for a full copy of your journal, with every page and the road home.",
				"Everything came back: the pages, the history, even the road to the sky.",
				"Copying a whole repository down from its address is a clone.",
			],
			"add": [
				"While camp was burning, you remembered a better line for app.js. Gather it.",
				"The new page is in your satchel.",
				"Stage the changed file again: add it.",
			],
			"commit": [
				"Seal it. A new camp deserves a new chapter.",
				"Sealed. The story goes on as if nothing happened.",
				"Seal staged changes with a message: commit.",
			],
			"push": [
				"Send the new chapter up, so the Library has it too.",
				"The Library has every chapter again. Lesson learned: always send copies up.",
				"Send your commit to origin: push.",
			],
		},
		"win": "Your story survived the fire. Word spreads, and travellers come to read it.",
	},
	4: {
		"chapter": "CHAPTER 4 - A SIDE QUEST",
		"intro": [
			"Two travellers join you: Mira and Sam. They make camp further down the main road.",
			"Mira says there's a legendary jump spell up on the cliffs. A side quest!",
			"Side quests can go wrong, so don't scribble them into the main story.",
		],
		"steps": {
			"branch": [
				"Fork off a new path from the main story, and give your side quest a name.",
				"A new path splits away from the main road, up toward the cliffs.",
				"A separate line of the story is a branch. Create one with a name.",
			],
			"switch": [
				"A path is no use if you don't walk it. Step onto your side quest.",
				"You're on the side quest now. The path to the cliffs is solid under your feet.",
				"Moving onto a branch is a switch.",
			],
			"add": [
				"You found the jump spell, jump.js! Note this adventure down in your satchel.",
				"Noted. Every deed of this quest goes in the satchel.",
				"Stage the new file: add jump.js.",
			],
			"commit": [
				"Seal the tale of your quest into the side story, with a few words.",
				"Sealed. The side story has its own chapter now, and the main story is untouched.",
				"Seal it on this branch: commit with a message.",
			],
			"return": [
				"Mira and Sam are waiting down the main road. Step back onto the main story.",
				"Back on the main story. Your quest isn't part of it... yet.",
				"Go back to the main branch: switch to main.",
			],
			"merge_side": [
				"Your friends want to hear about your adventures. Bring your side quest into the main story.",
				"The two stories become one. A path drops down to your friends' camp!",
				"Joining a branch into the one you're on is a merge. Merge your side quest.",
			],
		},
		"win": "Mira cheers. Sam takes notes. The jump spell belongs to everyone now.",
	},
	5: {
		"chapter": "CHAPTER 5 - TWO RETURNING HEROES",
		"intro": [
			"Mira and Sam went on side quests of their own, and came back with a ladder and a bridge.",
			"Their tales live on their own paths. The main story hasn't heard them yet.",
		],
		"steps": {
			"merge:ladder": [
				"Bring Mira's ladder tale into the main story.",
				"The ladder joins the main story.",
				"Merge the ladder branch into main.",
			],
			"merge:bridge": [
				"And now Sam's bridge tale.",
				"Two side stories, one main story. Nothing was lost.",
				"Merge the bridge branch into main.",
			],
		},
		"win": "The camp grows. More travellers will mean more stories... and more arguments.",
	},
	6: {
		"chapter": "CHAPTER 6 - TWO TELLERS, ONE PAGE",
		"intro": [
			"Trouble. Mira wrote that the bridge is high. Sam wrote, on the same page, that it's low.",
			"Mira's version waits on her side path, raise-bridge.",
		],
		"steps": {
			"conflict": [
				"Try to bring Mira's tale into the main story, and see what happens.",
				"The journal stops. Both versions sit on one page, marked with arrows. Read it.",
				"Merge raise-bridge into main. It will stop on a conflict.",
			],
			"fix": [
				"Only one version can be true. Keep the one that reaches the far cliff.",
				"One version kept. The arrows are gone.",
				"Keep one side of the conflict: checkout --ours or --theirs on bridge.js.",
			],
			"mark": [
				"Tell the journal the page is settled: put it back in the satchel.",
				"Settled.",
				"Stage the fixed file to mark it resolved: add it.",
			],
			"commit_merge": [
				"Seal the merge, and the quarrel is over.",
				"Sealed. Nobody's work was lost, only one choice made.",
				"Finish the merge with a commit.",
			],
		},
		"win": "Mira and Sam shake hands. Then they decide the camp needs some rules.",
	},
	7: {
		"chapter": "CHAPTER 7 - THE COUNCIL",
		"intro": [
			"The Sky Library formed a council. Nobody writes on its main shelf directly anymore.",
			"A tale must be proposed, read and approved. And app.js has a typo to fix.",
		],
		"steps": {
			"switch": [
				"Start a side path for your fix, and step onto it.",
				"On your own path. The main shelf is safe from you.",
				"Create and switch to a new branch in one go.",
			],
			"add": [
				"Fix the typo is done for you. Gather the changed page.",
				"Gathered.",
				"Stage app.js: add it.",
			],
			"commit": [
				"Seal the fix.",
				"Sealed on your path.",
				"Commit with a message.",
			],
			"push": [
				"Send your path up to the Library, so the council can read it.",
				"Your path flies its own flag in the clouds.",
				"Push your branch to origin.",
			],
			"pr": [
				"Ask the council to bring your path into the main shelf.",
				"Your request is posted. Sam reads every word...",
				"Open a pull request: gh pr ...",
			],
			"pr_merge": [
				"Approved! Now let the council bring it in.",
				"The council merges your path. The gate to the library opens.",
				"Merge the approved pull request: gh pr ...",
			],
		},
		"win": "The council approves of you. But even good writers make mistakes...",
	},
	8: {
		"chapter": "CHAPTER 8 - A LATE NIGHT",
		"intro": [
			"Late night by the fire. Too late. You slipped the secret map, passwords.txt, into the satchel.",
			"And you scribbled over the bridge page. Luckily, nothing is sealed yet.",
		],
		"steps": {
			"unstage": [
				"Take the secret map back out of the satchel before anything gets sealed.",
				"The map is out. Nobody will ever read it in the journal.",
				"Unstage it: restore with --staged.",
			],
			"restore": [
				"Now wipe your scribbles off the bridge page, back to how it was sealed.",
				"The bridge page is as it was. Breathe.",
				"Throw away unsaved edits to a file: restore it.",
			],
		},
		"win": "Before the ink dries, every mistake can be taken back. Tomorrow won't be so easy.",
	},
	9: {
		"chapter": "CHAPTER 9 - A WRONG PAGE IN THE LIBRARY",
		"intro": [
			"Morning. Yesterday's last chapter broke the bridge, and it's already in the Sky Library.",
			"Others have read it. Tearing the page out would confuse every copy of the story.",
		],
		"steps": {
			"revert": [
				"Don't tear pages out. Write a new page that undoes the wrong one.",
				"A new page, undoing the old. The story stays honest.",
				"Undo a commit with a new commit: revert the latest one (HEAD).",
			],
			"push": [
				"Send the correction up to the Library.",
				"Every copy of the story can take the fix without a fight.",
				"Push it.",
			],
		},
		"win": "Shared pages are never torn out, only corrected. Now, about those private ones...",
	},
	10: {
		"chapter": "CHAPTER 10 - TURNING BACK TIME",
		"intro": [
			"You spent two chapters exploring a dead-end canyon. You never sent them to the Library.",
			"Nobody else has read them. On private pages, you may turn back time.",
		],
		"steps": {
			"reset": [
				"Look back over your chapters, then return the journal to how it was two chapters ago.",
				"The canyon never happened. The bridge is whole again.",
				"Move the branch back two commits: reset --hard to HEAD~2. log shows them.",
			],
		},
		"win": "Rewrite private history freely. But you weren't the only one writing last night...",
	},
	11: {
		"chapter": "CHAPTER 11 - NEWS FROM ABOVE",
		"intro": [
			"While you slept, Mira added a ladder chapter to the Sky Library.",
			"You wrote a bridge chapter of your own. If you send yours now, the Library will refuse.",
		],
		"steps": {
			"pull": [
				"Before sending, hear the news. Bring the Library's new chapters into your journal.",
				"Mira's chapter flows in and joins yours.",
				"Fetch and merge what's on GitHub: pull.",
			],
			"push": [
				"Now your journal is ahead. Send it up.",
				"Accepted. Both chapters are on the shelf.",
				"Push now.",
			],
		},
		"win": "Listen before you speak. Teams write while you sleep.",
	},
	12: {
		"chapter": "CHAPTER 12 - A CALL FOR HELP",
		"intro": [
			"Halfway through a page, you hear Sam shout: the ladder on his path is broken!",
			"Your page isn't ready to seal. And the journal won't let you leave with loose ink.",
		],
		"steps": {
			"stash": [
				"Hide your half-written page in a secret pocket, so your hands are free.",
				"Tucked away. Your desk is clean.",
				"Put unfinished work aside without committing: stash it.",
			],
			"visit:ladder": [
				"Go to Sam. Step onto his ladder path.",
				"On Sam's path. Have a look, then head home.",
				"Switch to the ladder branch.",
			],
			"back:main": [
				"All is well with the ladder. Return to your own story.",
				"Back home. Now, where did you put that page?",
				"Switch back to main.",
			],
			"pop": [
				"Take your half-written page out of the secret pocket.",
				"Right where you left it.",
				"Bring stashed work back: stash pop.",
			],
		},
		"win": "Your journal is full of companions, quarrels, mistakes and fixes. The end... of the beginning.",
	},
}


static func chapter(level: int) -> String:
	return LINES.get(level, {}).get("chapter", "")


static func intro(level: int) -> Array:
	return LINES.get(level, {}).get("intro", [])


static func _step(level: int, step: String) -> Array:
	return LINES.get(level, {}).get("steps", {}).get(step, ["", "", ""])


static func nudge(level: int, step: String) -> String:
	return _step(level, step)[0]


static func done(level: int, step: String) -> String:
	return _step(level, step)[1]


static func clue(level: int, step: String) -> String:
	return _step(level, step)[2]


static func win(level: int) -> String:
	return LINES.get(level, {}).get("win", "")

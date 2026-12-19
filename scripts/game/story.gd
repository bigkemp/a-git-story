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
			"Far off, the grey fog of the Forgetting drifts along the hills. It only takes what was never written down.",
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
			"The Forgetting came with the smoke and swallowed every loose page. Only what was sealed and sent above survived.",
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
			"Out on the side paths the fog is thin. Bring their tales home before it thickens.",
		],
		"steps": {
			"merge:ladder": [
				"While you chased the jump spell, Mira and Sam went on quests of their own. Mira came back with a ladder, Sam with a bridge, but both tales still live on their own paths. Bring Mira's ladder into the main story first.",
				"Mira's tale is part of the main story now. Her ladder stands, and Mira joins you.",
				"Mira's quest is the ladder branch. Standing on main, merge ladder.",
			],
			"merge:bridge": [
				"Sam's bridge is still only in Sam's tale. Bring that story home too.",
				"Sam joins you too. Two friends' adventures, one main story, and nothing was lost.",
				"Sam's quest is the bridge branch. Standing on main, merge bridge.",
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
			"The fog creeps close to the fire tonight. Loose pages and careless scribbles are exactly what it hungers for.",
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
			"Pages that were never sent are only yours. Even the Forgetting can't tell if you undo them.",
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
			"Leave loose ink behind and the fog will have it. Tuck it away safely first.",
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
		"win": "Your journal is full of companions, quarrels, mistakes and fixes. But the realm is calling...",
	},
	13: {
		"chapter": "CHAPTER 13 - THE BANNER",
		"intro": [
			"The realm wants to use your journal's magic. But which version? Pages keep changing.",
			"Heroes mark the moments that matter with a banner, a name that never moves.",
		],
		"steps": {
			"tag": [
				"Raise a banner on this exact page. Call it v1.0.",
				"The banner flies. v1.0 will always mean this page.",
				"A named marker on a commit is a tag. Tag it v1.0.",
			],
			"push_tag": [
				"Banners don't travel on their own. Send it up to the Sky Library.",
				"v1.0 flies over the Sky Library too.",
				"Tags need their own push: push origin v1.0, or --tags.",
			],
		},
		"win": "Now anyone can ask for v1.0 by name. Next, the realm must hear about it.",
	},
	14: {
		"chapter": "CHAPTER 14 - THE HERALD",
		"intro": [
			"A banner on a page is quiet. A release is a herald shouting it from the tower.",
			"You added a ladder since v1.0. Time for v1.1.",
		],
		"steps": {
			"tag": ["Raise the next banner: v1.1.", "v1.1 is raised.", "Tag the commit v1.1."],
			"push_tag": ["Send the banner up to the Library.", "The banner reached the clouds.", "Push the tag to origin."],
			"release": [
				"Now send the herald: announce v1.1 to the whole realm from the Library.",
				"The herald's horn rings. v1.1 is released!",
				"A release is made with gh: gh release create, with the tag's name.",
			],
		},
		"win": "Everyone knows v1.1 exists. But knowing about a spell isn't the same as casting it...",
	},
	15: {
		"chapter": "CHAPTER 15 - THE PORTAL",
		"intro": [
			"Beyond the Library stands the Portal. Whatever goes through it becomes real in the realm.",
			"Mira built a portal spell. Tag it, release it, and open the way.",
		],
		"steps": {
			"tag": ["Mark this page as v1.2.", "Marked.", "Tag v1.2."],
			"push_tag": ["Send the banner up.", "It flies over the Library.", "Push the tag."],
			"release": ["Have the herald announce v1.2.", "Announced.", "gh release create v1.2."],
			"deploy": [
				"Now the big moment: send the latest release through the Portal, into the realm.",
				"The Portal flares. v1.2 is live, and the realm is healthy!",
				"Shipping is a deploy: run the deploy workflow with gh workflow run.",
			],
		},
		"win": "Your work is out in the world. Real people use it now. That changes everything...",
	},
	16: {
		"chapter": "CHAPTER 16 - THE TRIALS",
		"intro": [
			"The Council added trial wardens: every proposal is tested before anyone reads it.",
			"Your new spell waits on its own path. Propose it, and see what the wardens say.",
		],
		"steps": {
			"push": ["Send your spell's path up to the Library.", "Your path is in the clouds.", "Push your branch with -u."],
			"pr": ["Ask the Council to take your spell.", "Proposed. The wardens begin their trials...", "Open a pull request."],
			"fix_bug": [
				"The wardens found a curse inside spell.js! Read it, rewrite it without the curse, and seal it.",
				"The curse is gone from your path.",
				"Overwrite spell.js (echo \"power = 9\" > spell.js), add it and commit.",
			],
			"push_fix": ["Send the fix up so the wardens can test again.", "The trials run again...", "Push again."],
			"pr_merge": ["The trials passed and Sam approved. Let the Council take it.", "Merged. The wardens nod.", "Merge the PR with gh."],
		},
		"win": "Tests catch curses before they reach the realm. Usually.",
	},
	17: {
		"chapter": "CHAPTER 17 - THE CURSED RELEASE",
		"intro": [
			"Usually. Last night v1.1 went through the Portal, and it was cursed. The realm is breaking.",
			"No time to find the bug. First, make the realm safe again.",
			"The Chronicler's crystal flickers. Somewhere a cursed version is feeding the fog.",
		],
		"steps": {
			"rollback": [
				"Look at the herald's list of releases, and send the last good one back through the Portal.",
				"v1.0 is live again. The realm breathes. Now you can hunt the curse calmly.",
				"Deploy an older release: gh workflow run deploy -f version=...",
			],
		},
		"win": "Rolling back buys time. Fixing it properly comes next.",
	},
	18: {
		"chapter": "CHAPTER 18 - SECRET RUNES",
		"intro": [
			"Sam left the dragon key in a rune file, .env. If it reaches the Library, any thief can read it.",
			"Your journal needs a list of things it must never record.",
		],
		"steps": {
			"ignore": [
				"Write .env on the journal's list of forbidden things.",
				"The journal will pretend .env doesn't exist.",
				"That list is the file .gitignore. Write .env into it with echo.",
			],
			"commit_clean": [
				"Now gather everything and seal it. The secret will stay behind.",
				"Sealed, and the dragon key is nowhere in the journal.",
				"add . then commit. Ignored files are skipped.",
			],
		},
		"win": "Secrets stay in your pocket, never in the journal.",
	},
	19: {
		"chapter": "CHAPTER 19 - BORROWED MAGIC",
		"intro": [
			"On the wild path, Mira wrote chaos spells... and one good fix: the right bridge height.",
			"You want that one page. Not the chaos.",
		],
		"steps": {
			"cherry": [
				"Find the page that fixes the bridge on the wild path, and copy only that page into your story.",
				"Just the fix, nothing wild. The bridge rises.",
				"Copy one commit onto your branch: cherry-pick its hash. log --all shows it.",
			],
		},
		"win": "Take the good, leave the chaos.",
	},
	20: {
		"chapter": "CHAPTER 20 - THE HOTFIX",
		"intro": [
			"v2.0 is live and cursed, and this time there's no good version to roll back to.",
			"Everything you've learned, in one night: fix it, ship it, save the realm.",
			"The fog is thicker than ever. One night, one fix, and the whole realm remembers you.",
		],
		"steps": {
			"switch": ["Start an urgent side path for the fix.", "On the fix path.", "switch -c hotfix."],
			"fix_bug": ["Rewrite spell.js without the curse, and seal it.", "Fixed and sealed.", "echo a clean spell.js, add, commit."],
			"merge_fix": ["Bring the fix back into the main story.", "Main is clean again.", "switch main, merge hotfix."],
			"push": ["Send the main story up to the Library.", "The Library has the fix.", "Push main."],
			"tag": ["Raise a banner for the fix: v2.0.1.", "v2.0.1 raised.", "Tag v2.0.1."],
			"push_tag": ["Send the banner up.", "It flies.", "Push the tag."],
			"release": ["Herald, announce v2.0.1!", "Announced.", "gh release create v2.0.1."],
			"deploy": ["Through the Portal. Save the realm.", "The curse lifts. The realm is whole!", "gh workflow run deploy."],
		},
		"win": "From an empty journal to saving a realm. You are a true keeper of the code.",
	},
	21: {
		"chapter": "THE DUNGEON",
		"intro": [
			"Below the castle lies a dungeon where every tale you've lived is told again, faster.",
			"No narrator follows you down there. Only the clock, and your memory.",
		],
	},
	33: {
		"chapter": "RIDDLE 1 - THE WRONG ROOM",
		"intro": [
			"Deeper still, the riddles wait. Here only the ending counts, and every spell you cast is counted.",
			"Looking around is free. Changing things is not.",
		],
		"steps": {
			"on:quest": [
				"You scribbled a secret in the main book, but it belongs to the quest. Your unsealed ink travels with you, if you go now.",
				"In the quest room, and the ink came along.",
				"Unsealed changes follow you when you change branch, if nothing clashes.",
			],
			"grew:quest": ["Seal the note here, in the quest's pages.", "Sealed in the quest.", "Stage the note and commit it on this branch."],
			"same:main": ["The main book must stay exactly as it was.", "Main untouched.", "Don't commit on main."],
			"clean": ["Leave no loose ink behind.", "Not a drop left.", "Nothing staged or modified should remain."],
		},
		"win": "The note found its room, and the main tale never knew.",
	},
	34: {
		"chapter": "RIDDLE 2 - TWO WRONGS",
		"intro": [
			"A curse hides between two good pages, and the Sky Library already holds all three.",
		],
		"steps": {
			"uncursed:main": [
				"Unwrite the curse, but only the curse. And the Library forbids tearing out pages it holds.",
				"The curse is gone.",
				"Undo one commit from the middle with a new commit. Count back from HEAD.",
			],
			"file:main:tower.js": ["The tower must still stand.", "The tower stands.", "Undo only the curse commit, not the tower."],
			"kept:main": ["No page torn out.", "History kept whole.", "Don't reset: revert."],
			"synced:main": ["Now let the Library hear of it.", "The Library agrees.", "Push."],
		},
		"win": "Two wrongs undone by one honest page.",
	},
	35: {
		"chapter": "RIDDLE 3 - THE RIGHT MOMENT",
		"intro": [
			"The bards want a banner for v1.0. But the newest page is chaos.",
		],
		"steps": {
			"tagat:v1.0:the stable spell": [
				"Raise the banner where the stable spell was written, one page before where you stand.",
				"The banner flies over the stable spell.",
				"A tag can point at any commit: name it after the tag. One before HEAD.",
			],
			"rtag:v1.0": ["Send the banner up to the Library.", "Everyone can see it.", "Push that tag to origin."],
		},
		"win": "A version is a promise. You made it about the right moment.",
	},
	36: {
		"chapter": "RIDDLE 4 - THE COUNCIL OF THREE",
		"intro": [
			"On the wild path lie four pages: two of chaos, one bridge fix, one lantern.",
			"The council wants the fix and the lantern. Nothing else.",
		],
		"steps": {
			"cherry": [
				"Copy the bridge fix into main. Read the wild path's pages first, and count back carefully.",
				"The bridge rises, and no chaos came with it.",
				"cherry-pick a single commit. wild~2 is two before wild's tip.",
			],
			"file:main:lantern.js": ["Now the lantern, alone.", "The lantern glows.", "cherry-pick the commit one before wild's tip."],
			"on:main": ["Stay with the main story.", "Main holds them both.", "Be on main."],
			"nofile:main:wild.js": ["Not a trace of chaos.", "Clean.", "wild.js must not be on main."],
		},
		"win": "The council is pleased. You have solved every riddle of the deep.",
	},
	37: {
		"chapter": "RIDDLE 5 - THE LEAKED KEY",
		"intro": ["A dragon key slipped into your last page. That page never left this valley... yet."],
		"steps": {
			"neverfile:main:.env": [
				"No page in all your history may hold the key. The last page hasn't flown to the Library, so you may unwrite it, keeping its ink on the desk.",
				"The page is unwritten. Its words lie loose on your desk.",
				"Move main back one commit but keep the files: reset (not --hard).",
			],
			"file:main:spell.js": ["Seal the spell again, but tell the journal never to look at the key.", "The spell is sealed, the key hidden.", "Write .env into .gitignore, then add and commit."],
			"ignore": ["The journal must know to ignore the key forever.", "The key is invisible to the journal.", ".gitignore must list .env."],
			"synced:main": ["Now the Library may have the spell.", "Safe in the Library.", "Push."],
		},
		"win": "A secret caught before it flew. The best kind of mistake.",
	},
	38: {
		"chapter": "RIDDLE 6 - CROSSED PATHS",
		"intro": ["You wrote a page here. Sam wrote one up in the Library. Neither has seen the other's."],
		"steps": {
			"file:main:map.js": [
				"The Library won't take your page until you've read Sam's. Bring Sam's tale down and weave it into yours.",
				"Both tales are woven together.",
				"Fetch and merge in one move: pull.",
			],
			"file:main:lantern.js": ["Your lantern must stay.", "The lantern still glows.", "Pulling keeps your commit."],
			"synced:main": ["Now send the woven tale up.", "The Library agrees.", "Push."],
		},
		"win": "Two paths crossed, and the story grew from both.",
	},
	39: {
		"chapter": "RIDDLE 7 - THE HALF-WRITTEN PAGE",
		"intro": ["The bridge fix is ready. Your notes are half a thought. Only one is fit to send."],
		"steps": {
			"file:main:fix.js": [
				"Gather only the finished page into the satchel, and seal it.",
				"Only the fix is sealed.",
				"Stage one file by name, then commit.",
			],
			"dirty:notes.md": ["Your half-written notes must stay unsealed, still on your desk.", "The draft waits for another day.", "Don't stage notes.md."],
			"synced:main": ["Send the fix up.", "Sent, and the draft stays home.", "Push."],
		},
		"win": "Send what's ready, keep what isn't. A scribe's best habit.",
	},
	40: {
		"chapter": "RIDDLE 8 - THE BROKEN REALM",
		"intro": ["v2.0 is live, and cursed. The realm burns. v1.0 still waits in the Library."],
		"steps": {
			"rollback": ["First, stop the fire: put the last good version back in the realm.", "v1.0 is live. The realm breathes.", "Run the deploy workflow with version=v1.0."],
			"uncursed:main": ["Now unwrite the cursed page, with a new honest page.", "The curse is undone.", "Revert HEAD."],
			"synced:main": ["Let the Library hear of it.", "The Library agrees.", "Push."],
			"tagtip:v2.1": ["Raise a new banner, v2.1, where you stand.", "v2.1 flies.", "Tag v2.1."],
			"rtag:v2.1": ["Send the banner up.", "Everyone sees v2.1.", "Push the tag."],
			"live:v2.1": ["Herald it, and send it to the realm.", "v2.1 is live and healthy.", "Release create v2.1, then deploy version=v2.1."],
		},
		"win": "Every riddle of the deep, solved. The realm is safe, and so is your history.",
	},
	41: {
		"chapter": "ACADEMY 1 - THE PROVING GROUNDS",
		"intro": [
			"The realm is saved, and the keepers have built an academy for deploying well.",
			"Lesson one: there are two realms. A small test realm called staging, and the real one, production.",
		],
		"steps": {
			"staged:v1.1": [
				"Send v1.1 through the small portal first, into the test realm, and watch it live there.",
				"v1.1 runs well in the test realm.",
				"Run the deploy workflow with version=v1.1 and env=staging.",
			],
			"live:v1.1": ["Proven. Now open the great portal to the real realm.", "v1.1 lives in production.", "Deploy v1.1 with env=production."],
		},
		"win": "Test realm first, real realm second. That's how keepers sleep at night.",
	},
	42: {
		"chapter": "ACADEMY 2 - CAUGHT IN STAGING",
		"intro": ["v1.1 is ready, they say. Its spell looks risky. Good thing there's a test realm."],
		"steps": {
			"tried:v1.1": ["Try v1.1 in the test realm and see what happens.", "The test realm burns, and the real one never felt a thing.", "Deploy v1.1 to staging."],
			"uncursed:main": ["Unwrite the risky spell with an honest new page.", "The curse is gone from the journal.", "Revert HEAD."],
			"synced:main": ["Send it to the Library.", "The Library has the fix.", "Push."],
			"rtag:v1.2": ["Raise a new banner, v1.2, and send it up.", "v1.2 flies.", "Tag v1.2 and push the tag."],
			"released:v1.2": ["Herald v1.2.", "v1.2 is announced.", "Create a release for v1.2."],
			"staged:v1.2": ["Prove v1.2 in the test realm.", "Healthy in staging.", "Deploy v1.2 to staging."],
			"live:v1.2": ["Promote it.", "v1.2 lives in production.", "Deploy v1.2 to production."],
		},
		"win": "Staging caught the curse before anyone else could. That's its whole job.",
	},
	43: {
		"chapter": "ACADEMY 3 - THE DRAGON'S KEY",
		"intro": [
			"The realm's gate needs a dragon key to open. The key must never be written in the journal.",
			"GitHub keeps a vault for keys like this, where only the deploy can read them.",
		],
		"steps": {
			"secret:DRAGON_KEY": [
				"Place the dragon key in the Library's sealed vault, not in any page.",
				"The key is sealed in the vault. No page will ever show it.",
				"Set a repository secret named DRAGON_KEY with gh secret set.",
			],
			"live:v1.1": ["Now the deploy can unlock the gate. Send v1.1.", "v1.1 is live, and the key never left the vault.", "Deploy v1.1."],
		},
		"win": "Keys in the vault, spells in the journal. Never mix the two.",
	},
	44: {
		"chapter": "ACADEMY 4 - THE GRAND OPENING",
		"intro": ["Tonight the great hall opens. Everything you've learned, in order, with the whole realm watching."],
		"steps": {
			"rtag:v2.0": ["Raise the v2.0 banner and send it up.", "v2.0 flies over the Library.", "Tag v2.0, push the tag."],
			"released:v2.0": ["Herald v2.0.", "Announced.", "Create the v2.0 release."],
			"secret:DRAGON_KEY": ["The gate needs its key in the vault.", "Key sealed.", "gh secret set DRAGON_KEY."],
			"staged:v2.0": ["Prove it in the test realm.", "Staging is healthy.", "Deploy v2.0 to staging."],
			"live:v2.0": ["Open the great hall.", "The realm is open!", "Deploy v2.0 to production."],
		},
		"win": "From an empty journal to a realm you can ship to safely. You are a keeper of releases now.",
	},
	45: {
		"chapter": "GIT + AI 1 - THE FAMILIAR'S ROOM",
		"intro": [
			"The keepers have a new helper: a familiar, a spirit that writes spells as fast as you can ask for them.",
			"It is quick, and it is sometimes wrong. So it never works in your journal. It gets a room of its own.",
		],
		"steps": {
			"aiwork:lantern": [
				"Summon the familiar into a room of its own, and ask it for a lantern.",
				"In its own room, on its own branch, the familiar wrote a lantern. Your pages are untouched.",
				"Run claude with -w lantern: a worktree named lantern, on branch worktree-lantern.",
			],
			"reviewed:worktree-lantern": [
				"Never trust a spell you haven't read. See what changed in its room.",
				"One new page: a lantern. No curse. It looks good.",
				"git diff worktree-lantern.",
			],
			"merge:worktree-lantern": ["Bring the familiar's work home to your main tale.", "The lantern lights the main path.", "Merge worktree-lantern."],
			"wtgone:lantern": ["Close the familiar's room. Its branch stays in the journal.", "The room is gone, the lantern stays.", "git worktree remove .claude/worktrees/lantern."],
		},
		"win": "A room of its own, then your review, then a merge. That's how you work with a familiar.",
	},
	46: {
		"chapter": "GIT + AI 2 - CHECKPOINTS",
		"intro": [
			"You've drawn a new map, and it isn't sealed yet. The familiar wants to help, right here in your folder.",
			"Seal your own work first. A sealed page is a place you can always come back to.",
		],
		"steps": {
			"grew:main": ["Seal your map as a checkpoint before anyone else touches it.", "Checkpoint sealed. Whatever happens next, this page is safe.", "Add everything, then commit with a message like checkpoint."],
			"aiedit:main": ["Now let the familiar work, right here in your folder.", "It worked fast. Maybe too fast.", "Run claude with no worktree."],
			"aiclean:main": [
				"Read what it changed. If it's wrong, throw it all back to your checkpoint.",
				"Every cursed line is gone. Your checkpoint was waiting.",
				"git diff shows the curse. git restore . throws away everything since the checkpoint.",
			],
			"synced:main": ["Send your checkpoint to the Library.", "Safe on GitHub too.", "Push."],
		},
		"win": "Commit before you let the familiar loose. A checkpoint turns any mess into one undo.",
	},
	47: {
		"chapter": "GIT + AI 3 - TWO FUTURES",
		"intro": [
			"The gorge has no way across. There are two ideas: a ladder, or a bridge.",
			"You don't have to choose blind. Fork the familiar's thought, and let each idea grow in its own room.",
		],
		"steps": {
			"aiwork:ladder": ["Ask the familiar for the first idea, in a room of its own.", "A ladder, in room ladder.", "claude -w ladder."],
			"aifork:bridge": [
				"Fork its thought: the same memory, a new path, a second room.",
				"The forked familiar built a bridge in room bridge. The first one still has its ladder.",
				"claude --continue --fork-session -w bridge.",
			],
			"reviewed:worktree-bridge": ["Compare the two futures before you pick.", "The ladder carries a curse. The bridge is sound.", "git diff each branch: worktree-ladder, then worktree-bridge."],
			"merge:worktree-bridge": ["Bring home only the good future.", "The bridge joins the main tale.", "Merge worktree-bridge."],
			"uncursed:main": ["The curse came home with it. Undo that merge.", "The tale is clean again.", "git reset --hard HEAD~1, then merge the bridge."],
		},
		"win": "Two futures, two rooms, one merge. Forking costs nothing. Merging the wrong one costs a lot.",
	},
	48: {
		"chapter": "GIT + AI 4 - THE FAMILIAR'S PROPOSAL",
		"intro": [
			"The main tale is guarded now. Nobody writes in it directly, not you, and not your familiar.",
			"The familiar's work goes to the council as a proposal, and the wardens test it like anyone else's.",
		],
		"steps": {
			"aiwork:scroll": ["Let the familiar mend the torn scroll, in its own room.", "Mended, on branch worktree-scroll.", "claude -w scroll."],
			"synced:worktree-scroll": ["Send its branch up to the Library.", "The familiar's branch is on GitHub.", "git push -u origin worktree-scroll."],
			"prfrom:worktree-scroll": ["Propose it to the council.", "Proposal opened. The wardens are testing it.", "gh pr create --head worktree-scroll."],
			"pr_merge": ["When the wardens pass it and the council approves, merge it.", "The familiar's work joins the tale, reviewed like everyone's.", "gh pr merge 1."],
		},
		"win": "Your familiar writes fast, git keeps it honest, and the council reviews it all. You are a guild master now.",
	},
	49: {
		"chapter": "ACTIONS 1 - THE GOLEM FORGE",
		"intro": [
			"Under the Library sleeps a forge of clockwork golems. Give them a scroll of orders and they work for you, every time new pages arrive.",
			"But each minute a golem works burns coal from the forge's monthly ration. This month's coal is almost gone, and nobody knows where it went.",
		],
		"steps": {
			"grew:main": [
				"Your orders scroll is written, in the folder where golems look for orders. Seal it into your journal.",
				"The orders are sealed. The golems can't read them yet: they only read what is in the Library.",
				"Add the new file in .github/workflows (git add . works), then commit.",
			],
			"ran:ci": [
				"Send your pages to the Library. Your orders say: wake whenever new pages arrive.",
				"The pages arrived, a golem woke and ran your tests. That was one run of your workflow, and it cost one minute.",
				"Push. Your workflow runs on every push.",
			],
			"runs_read": [
				"Ask the forge for its ledger: every time a golem woke, and how long it worked.",
				"Look at all those runs. Most are the nightly golem, waking on its own every night at three.",
				"gh run list shows the recent workflow runs.",
			],
			"viewed:nightly": [
				"Open one of the nightly golem's runs and see what it really costs.",
				"Twelve minutes on a macOS forge, and each of those counts like ten. That is where the coal goes.",
				"gh run view with the number of a nightly run, like gh run view 9.",
			],
			"wfoff:nightly": [
				"Put the nightly golem to sleep. Its orders stay in the journal; it just stops waking.",
				"The nightly golem sleeps. Your coal will last until the new moon.",
				"gh workflow disable nightly.",
			],
		},
		"win": "Orders in a scroll, a golem for every run, and a ration of minutes. Watch which golems wake, and how often.",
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


## Every line the narrator speaks in this chapter, in the order they come (step nudges and
## dones, then the win). The web build fetches these clips when the chapter starts.
static func spoken(level: int) -> Array:
	var out: Array = []
	var steps: Dictionary = LINES.get(level, {}).get("steps", {})
	for st in steps:
		for i in 2:
			var t := str(steps[st][i])
			if t != "" and not t in out:
				out.append(t)
	var w := win(level)
	if w != "":
		out.append(w)
	return out

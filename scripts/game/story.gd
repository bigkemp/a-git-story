class_name Story
extends Object

## The narrator. One continuous tale across the levels: you wake remembering nothing, holding two
## pages (README.md = who you are, map.md = the way home), and a fog takes whatever isn't in your
## journal (the repository). The Library (GitHub) keeps a copy; Mira and Sam, who lost their memories
## too, work on branches of their own; the towns need your shield spell; and at the end they walk you home.
##
## The line before a step says the command word in plain speech (add, commit, push), never the whole
## command, and why you do it. Each step has:
##   [nudge before it, line once it's done, a clearer clue for the second "hint"]
## The third "hint" gives the real command (Level.level_hint). "intro" is the chapter's opening,
## spoken as floating lines when the level starts. Spoken text is keyed to its clip by md5, so any
## edit here orphans the recording (see tools/voice/README.md).

const LINES := {
	1: {
		"chapter": "CHAPTER 1 - THE EMPTY JOURNAL",
		"intro": [
			"You wake in a quiet valley. You remember nothing, but you hold two pages in your own handwriting.",
			"A grey fog is rolling in. Whatever it touches is forgotten.",
			"Only pages kept in a journal are safe from it, and you don't have a journal yet.",
		],
		"steps": {
			"init": [
				"The glowing stones are waystones: spells only work beside one. Go to the first, and initialize a new journal.",
				"An empty journal appears in your hands, and a bridge with it. In this valley, what goes into your journal becomes real.",
				"A journal is a repository, a folder git watches. You initialize one here.",
			],
			"add": [
				"Put both pages in your journal. Add README.md, which says who you are, and map.md, which shows the way home.",
				"Steps rise as the pages go in. But the pages are only loose inside the cover, and the fog could still pull them out.",
				"Putting pages in, ready to be committed, is staging. You add them.",
			],
			"commit": [
				"To seal the loose pages, commit them to your journal, with a few words about today.",
				"Committed. The pages are part of your journal for good, and the fog can't take them. A raft wakes to carry you on.",
				"Sealing the staged pages, with a message, is a commit.",
			],
		},
		"win": "Your pages are safe from the fog, for now. But one journal, in one place, is easy to lose...",
	},
	2: {
		"chapter": "CHAPTER 2 - THE SKY LIBRARY",
		"intro": [
			"A journal can be lost. High above the clouds, a Library keeps journals safe from the fog.",
			"The sign shows the way.",
		],
		"steps": {
			"remote": [
				"The Library is a remote place, and no road leads there yet. Add a road from your journal to the Library, and name it origin.",
				"A rope bridge stretches across. The road named origin now leads from your journal to the Library.",
				"A far-away copy of your journal is a remote. Add one named origin, with the Library's address.",
			],
			"push": [
				"Ride the lift, then push your committed pages up the road to the Library.",
				"Your pages fly into the clouds. If the fog comes, your journal will be safe.",
				"Sending sealed pages up to a remote is a push. To origin, on main.",
			],
		},
		"win": "The Library has a copy of your journal now. If the fog ever takes yours, you can get all of it back...",
	},
	3: {
		"chapter": "CHAPTER 3 - OUT OF THE FOG",
		"intro": [
			"In the night, the fog rolled through your camp and swallowed your journal.",
			"Good thing you saved a copy in the Library in the clouds.",
		],
		"steps": {
			"clone": [
				"Clone your journal from the Library: every page, every commit, and the road named origin.",
				"It all came back: the pages, the bridge, and the road.",
				"Copying a whole repository down from its address is a clone.",
			],
			"add": [
				"This morning you found a shortcut and drew it on map.md. The journal still holds the old map. Add the new map.md to it.",
				"The new map is in your journal, ready to be committed.",
				"Stage the changed page again: add it.",
			],
			"commit": [
				"Commit the new map to your journal, with a few words about the shortcut.",
				"Committed. The raft carries you on, as if the fog never came.",
				"Seal staged changes with a message: commit.",
			],
			"push": [
				"Push the updated map up to the Library, so the fog can't claim it again.",
				"The Library has the new map. Whatever the fog takes down here, you can get back.",
				"Send your commit to origin: push.",
			],
		},
		"win": "Your journal is safe from the fog once again. Far away, two strangers appear on the horizon...",
	},
	4: {
		"chapter": "CHAPTER 4 - A SIDE QUEST",
		"intro": [
			"Two travellers reach your camp: Mira, quick and bold, and Sam, steady and careful. The fog took their memories too, and they ask to keep their pages in your journal.",
			"The road home ends at a cliff. Mira has heard of a leap spell in a shrine up the hill.",
		],
		"steps": {
			"branch": [
				"Mira's spell might be fake, so keep it away from main, the main story of your journal. Start a branch, a side path, and give it a name.",
				"Your branch is drawn. Nothing changes until you step onto it.",
				"A separate line of the story is a branch. Create one with a name.",
			],
			"switch": [
				"Now switch to your branch. Mira and Sam will follow.",
				"Steps climb toward the shrine. Whatever you write here stays on this branch.",
				"Moving onto a branch is a switch.",
			],
			"add": [
				"At the shrine, Mira hands you the leap spell. Add leap-spell.md to your journal.",
				"The spell is in your journal, but loose. Nothing rises until it's committed.",
				"Stage the new page: add leap-spell.md.",
			],
			"commit": [
				"Commit the spell, with a few words about where you found it.",
				"Committed. Steps rise toward the ridge. The leap spell is on your branch only; main doesn't have it yet.",
				"Seal it on this path: commit with a message.",
			],
			"return": [
				"Sam calls from the main road: the cliff is still there. Switch back to main.",
				"Back on main, and the side path fades. The leap spell stayed behind on your branch.",
				"Go back to the main branch: switch to main.",
			],
			"merge_side": [
				"The spell worked, so it belongs in the main story. Merge your branch into main.",
				"Two stories become one. The leap spell is in main now, and a path drops down past the cliff.",
				"Joining a branch into the one you're on is a merge. Merge your side quest.",
			],
		},
		"win": "The leap spell is real, and it's in main for good. Mira and Sam have branches of their own to show you...",
	},
	5: {
		"chapter": "CHAPTER 5 - TWO RETURNING HEROES",
		"intro": [
			"While you were at the shrine, Mira and Sam each worked on a branch of their own.",
			"Mira built a ladder, Sam a bridge. Neither is in main yet, and the road home needs both.",
		],
		"steps": {
			"merge:ladder": [
				"Merge Mira's ladder branch into main. Switch to it first, if you want to see what she built.",
				"Mira's ladder stands on the main road now, and she falls in beside you.",
				"Merge the ladder branch into main.",
			],
			"merge:bridge": [
				"Now Sam's. Merge his bridge branch into main too.",
				"The bridge spans the gorge, and Sam joins you. Their work is in main, and nothing was lost.",
				"Merge the bridge branch into main.",
			],
		},
		"win": "The road is open. But what happens when two friends change the same page?...",
	},
	6: {
		"chapter": "CHAPTER 6 - TWO TELLERS, ONE PAGE",
		"intro": [
			"Sam and Mira both changed bridge.md. On main, Sam lowered the bridge to save rope. On her branch, raise-bridge, Mira raised it.",
			"One page, two different heights.",
		],
		"steps": {
			"conflict": [
				"Try to merge Mira's branch, raise-bridge, into main, and see what happens.",
				"The merge stopped halfway: a conflict. Both heights are on one page now, marked with arrows. Read the page to see them.",
				"Merge raise-bridge into main. It will stop on a conflict.",
			],
			"fix": [
				"Only one height can stay: ours, from main, or theirs, from Mira's branch. Keep the one that reaches the far cliff.",
				"One height kept. The arrows are gone, and the bridge settles.",
				"Keep one side of the conflict: checkout --ours or --theirs on bridge.md.",
			],
			"mark": [
				"The page is fixed. Add it to your journal again, to mark the conflict as settled.",
				"Settled, and ready to be committed.",
				"Stage the fixed page to mark it resolved: add it.",
			],
			"commit_merge": [
				"Commit, to finish the merge.",
				"Committed. Nobody's work was lost; one choice was made.",
				"Finish the merge with a commit.",
			],
		},
		"win": "Mira and Sam shake hands, and agree on one thing: from now on, someone reads every change before it goes into main...",
	},
	7: {
		"chapter": "CHAPTER 7 - THE COUNCIL",
		"intro": [
			"The new rule: nothing goes into main until the others have read it. The Library enforces it.",
			"And your map has a mistake: it says left at the river, not right.",
		],
		"steps": {
			"switch": [
				"Create a new branch for the fix, and switch to it in one move.",
				"You're on your own branch. Whatever you write here can't hurt main.",
				"Create and switch to a new branch in one go.",
			],
			"add": [
				"You've fixed the map. Add map.md to your journal.",
				"It's in the journal, ready to be committed.",
				"Stage map.md: add it.",
			],
			"commit": [
				"Commit the fix.",
				"Committed on your branch. The raft carries you on.",
				"Commit with a message.",
			],
			"push": [
				"Push your branch up to the Library, so the others can read it.",
				"Your branch waits in the Library now, where the others can read it.",
				"Push your branch to origin.",
			],
			"pr": [
				"Now make a request: ask the others to pull your branch into main.",
				"Request posted. Sam reads every word...",
				"Open a pull request: gh pr ...",
			],
			"pr_merge": [
				"Sam approved your request! Now merge it into main.",
				"Your fix is in main, and the Library's gate opens.",
				"Merge the approved pull request: gh pr ...",
			],
		},
		"win": "The rule works. But even careful writers make mistakes, usually late at night...",
	},
	8: {
		"chapter": "CHAPTER 8 - A LATE NIGHT",
		"intro": [
			"Late at night, by mistake, you added your secret key, vault-key.txt, to the journal, and scribbled over bridge.md.",
			"Luckily, nothing is committed yet.",
		],
		"steps": {
			"unstage": [
				"The key is staged: added, but not committed. Restore it out of the journal before it's too late.",
				"The key is out, and the red wall fades. It was never committed, so the journal never kept it.",
				"Unstage it: restore with --staged.",
			],
			"restore": [
				"Now restore bridge.md to how it was last committed, and your scribbles are gone.",
				"The page is as it was, and the bridge rises again.",
				"Throw away unsaved edits to a page: restore it.",
			],
		},
		"win": "Before a commit, any mistake can be taken back. But what if the mistake is already in the Library?...",
	},
	9: {
		"chapter": "CHAPTER 9 - A WRONG PAGE IN THE LIBRARY",
		"intro": [
			"Last night Mira tried to make the bridge faster, and pushed the page straight up to the Library.",
			"The bridge broke, and the others already have that page.",
		],
		"steps": {
			"revert": [
				"Don't tear the page out: the others already have it. Revert it instead, with a new commit that undoes the last one.",
				"A new commit undoes the old one, and the bridge rises. Nothing was hidden from the story.",
				"Undo a commit with a new commit: revert the latest one (HEAD).",
			],
			"push": [
				"Push the correction up to the Library.",
				"The Library has the correction, and everyone can take it without trouble.",
				"Push it.",
			],
		},
		"win": "Pages the others already have are never torn out, only reverted. Pages nobody has seen are another matter...",
	},
	10: {
		"chapter": "CHAPTER 10 - TURNING BACK TIME",
		"intro": [
			"You committed two pages about a dead-end canyon, and the bridge got worse with each.",
			"You never pushed them. Nobody else has seen them.",
		],
		"steps": {
			"reset": [
				"Look through your journal's log, then reset it to how it was two commits ago.",
				"The canyon pages are gone, and the bridge stands whole again.",
				"Move the branch back two commits: reset --hard to HEAD~2. log shows them.",
			],
		},
		"win": "Commits nobody has seen can be reset. But you weren't the only one writing last night...",
	},
	11: {
		"chapter": "CHAPTER 11 - NEWS FROM ABOVE",
		"intro": [
			"While you slept, Mira pushed a ladder page up to the Library.",
			"You wrote a bridge page of your own. Push it now, and the Library will turn it away: your journal is missing her page.",
		],
		"steps": {
			"pull": [
				"First get what you're missing. Pull the Library's new pages down into your journal.",
				"Mira's ladder page comes down and joins yours.",
				"Fetch and merge what's on GitHub: pull.",
			],
			"push": [
				"Now your journal has both pages. Push it up.",
				"Accepted. Both pages are in the Library.",
				"Push now.",
			],
		},
		"win": "Pull before you push: your friends write while you sleep. And sometimes they need you in the middle of a page...",
	},
	12: {
		"chapter": "CHAPTER 12 - A CALL FOR HELP",
		"intro": [
			"Halfway through a page, you hear Mira shout from her ladder path. She needs help.",
		],
		"steps": {
			"stash": [
				"Your page isn't ready to commit, and you can't switch branches with a half-written page. Stash it behind the back cover for now.",
				"Stashed. Nothing is loose, and you're free to go.",
				"Put unfinished work aside without committing: stash it.",
			],
			"visit:ladder": [
				"Go to Mira. Switch to her ladder branch.",
				"The ladder holds; she only needed a hand at the top. Climb, then head home.",
				"Switch to the ladder branch.",
			],
			"back:main": [
				"All is well. Switch back to main.",
				"Back on main. Now, where did you put that page?",
				"Switch back to main.",
			],
			"pop": [
				"Your half-written page is still in the stash. Pop it back out.",
				"Right where you left it.",
				"Bring stashed work back: stash pop.",
			],
		},
		"win": "Friends, quarrels, mistakes and fixes, and the road home is clear. But far away, towns are losing to the fog...",
	},
	13: {
		"chapter": "CHAPTER 13 - THE BANNER",
		"intro": [
			"Towns beyond the valley are losing to the fog. They've heard your journal's shield spell holds it back.",
			"But your pages keep changing. Which version should they trust?",
		],
		"steps": {
			"tag": [
				"Tag this exact commit with a banner, a name that never moves: v1.0.",
				"The banner flies. v1.0 will always mean this commit.",
				"A named marker on a commit is a tag. Tag it v1.0.",
			],
			"push_tag": [
				"Banners don't go up with your pages. Push the v1.0 tag to the Library by name.",
				"v1.0 flies over the Library. Any town can ask for it by name.",
				"Tags need their own push: push origin v1.0, or --tags.",
			],
		},
		"win": "The towns can ask for v1.0 by name. Next, they need to hear about it.",
	},
	14: {
		"chapter": "CHAPTER 14 - THE HERALD",
		"intro": [
			"A banner is silent. To announce a version to every town, you send a herald with a release.",
			"Mira's ladder was added after v1.0, so it's time for v1.1.",
		],
		"steps": {
			"tag": [
				"Tag this commit with the next banner: v1.1.",
				"v1.1 is raised.",
				"Tag the commit v1.1.",
			],
			"push_tag": [
				"Push the banner up to the Library.",
				"It flies over the clouds.",
				"Push the tag to origin.",
			],
			"release": [
				"Now send the herald: release v1.1 to every town.",
				"The herald's horn rings across the hills. v1.1 is released!",
				"A release is made with gh: gh release create, with the tag's name.",
			],
		},
		"win": "Every town knows v1.1 exists. But hearing about a spell isn't the same as casting it...",
	},
	15: {
		"chapter": "CHAPTER 15 - THE PORTAL",
		"intro": [
			"Beyond the Library stands a Portal. Whatever version goes through it becomes real in every town.",
			"Sam just finished the page that opens it.",
		],
		"steps": {
			"tag": [
				"Tag this commit as v1.2.",
				"Tagged.",
				"Tag v1.2.",
			],
			"push_tag": [
				"Push the banner up.",
				"It flies over the Library.",
				"Push the tag.",
			],
			"release": [
				"Have the herald release v1.2.",
				"Released.",
				"gh release create v1.2.",
			],
			"deploy": [
				"Now the big moment: deploy v1.2 through the Portal.",
				"The Portal flares. v1.2 is live, and the fog pulls back from the towns!",
				"Shipping is a deploy: run the deploy workflow with gh workflow run.",
			],
		},
		"win": "The towns rely on your journal now. One cursed page could hurt them all, so every change should be tested first...",
	},
	16: {
		"chapter": "CHAPTER 16 - THE TRIALS",
		"intro": [
			"The towns rely on you now, so Wardens test every request before anyone reads it.",
			"Mira wrote a stronger shield spell against the fog, on her own branch.",
		],
		"steps": {
			"push": [
				"Push Mira's branch up to the Library.",
				"Her branch is in the Library.",
				"Push your branch with -u.",
			],
			"pr": [
				"Make a request to pull her spell into main.",
				"Requested. The Wardens begin their tests...",
				"Open a pull request.",
			],
			"fix_bug": [
				"The Wardens found a curse inside shield-spell.md! Read it, rewrite it without the curse, then add and commit it.",
				"The curse is gone from the page.",
				"Overwrite shield-spell.md (echo \"power = 9\" > shield-spell.md), add it and commit.",
			],
			"push_fix": [
				"Push the fix up, so the Wardens can test again.",
				"The tests run again...",
				"Push again.",
			],
			"pr_merge": [
				"The tests passed and Sam approved. Merge the request.",
				"Merged. The Wardens nod.",
				"Merge the PR with gh.",
			],
		},
		"win": "The Wardens catch curses before they reach the towns. Usually.",
	},
	17: {
		"chapter": "CHAPTER 17 - THE CURSED RELEASE",
		"intro": [
			"Last night's v1.1 went through the Portal with a curse in it. Fog pours into the towns.",
			"No time to hunt the curse. Make the towns safe first.",
		],
		"steps": {
			"rollback": [
				"Read the herald's list of releases, and deploy the last good one through the Portal again.",
				"v1.0 is live again. The shield holds, and the fog pulls back. Now you can hunt the curse calmly.",
				"Deploy an older release: gh workflow run deploy -f version=...",
			],
		},
		"win": "Going back bought you time. But in the rush, Sam left something dangerous lying around...",
	},
	18: {
		"chapter": "CHAPTER 18 - SECRET RUNES",
		"intro": [
			"Sam left the Portal's key in a file called .env. If it reaches the Library, any thief could use the Portal.",
		],
		"steps": {
			"ignore": [
				"Every journal has an ignore list: files that must never go in. Write .env on it.",
				".env is on the list. It can't be added to the journal any more, even by mistake.",
				"That list is the file .gitignore. Write .env into it with echo.",
			],
			"commit_clean": [
				"Now add everything to the journal and commit it. The key stays out.",
				"Committed, and the key is nowhere in the journal.",
				"add . then commit. Ignored files are skipped.",
			],
		},
		"win": "Keys stay with you, never in the journal. Meanwhile, Mira's wild branch has one page worth keeping...",
	},
	19: {
		"chapter": "CHAPTER 19 - BORROWED MAGIC",
		"intro": [
			"On her wild branch, Mira wrote pages of chaos, and one good fix for the bridge.",
			"You want only the fix.",
		],
		"steps": {
			"cherry": [
				"Find the bridge fix in the log of her wild branch, and cherry-pick only that commit onto main.",
				"Just the fix, nothing wild. The bridge rises.",
				"Copy one commit onto your branch: cherry-pick its hash. log --all shows it.",
			],
		},
		"win": "You took the good and left the chaos. Just in time: bad news is coming through the Portal...",
	},
	20: {
		"chapter": "CHAPTER 20 - THE HOTFIX",
		"intro": [
			"v2.0 went through the Portal with a curse in it, and there's no good version to go back to.",
			"One night to fix it, ship it, and save the towns.",
		],
		"steps": {
			"switch": [
				"Create an urgent branch for the fix, and switch to it.",
				"You're on the fix branch.",
				"switch -c hotfix.",
			],
			"fix_bug": [
				"Rewrite the shield spell without the curse, then add and commit it.",
				"Fixed and committed.",
				"echo a clean shield-spell.md, add, commit.",
			],
			"merge_fix": [
				"Switch back to main, and merge the fix into it.",
				"main is clean again.",
				"switch main, merge hotfix.",
			],
			"push": [
				"Push main up to the Library.",
				"The Library has the fix.",
				"Push main.",
			],
			"tag": [
				"Tag the fix with a banner: v2.0.1.",
				"v2.0.1 is raised.",
				"Tag v2.0.1.",
			],
			"push_tag": [
				"Push the banner up.",
				"It flies.",
				"Push the tag.",
			],
			"release": [
				"Herald, release v2.0.1!",
				"Released.",
				"gh release create v2.0.1.",
			],
			"deploy": [
				"Now deploy it through the Portal, and save the towns.",
				"The shield blazes, and the fog rolls back past the hills. Every town is safe!",
				"gh workflow run deploy.",
			],
		},
		"win": "From two loose pages to towns that remember. Mira and Sam walk you home.",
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
			"Below the Library lies the Deep Archive, where the first Keepers left riddles. Here only the ending counts, and every spell you cast is counted.",
		],
		"steps": {
			"on:quest": [
				"You scribbled a secret in the main book, but it belongs to the quest. Your unsealed ink travels with you, if you go now.",
				"In the quest room, and the ink came along.",
				"Unsealed changes follow you when you change branch, if nothing clashes.",
			],
			"grew:quest": [
				"Seal the note here, in the quest's pages.",
				"Sealed in the quest.",
				"Stage the note and commit it on this branch.",
			],
			"same:main": [
				"The main book must stay exactly as it was.",
				"Main untouched.",
				"Don't commit on main.",
			],
			"clean": [
				"Leave no loose ink behind.",
				"Not a drop left.",
				"Nothing staged or modified should remain.",
			],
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
			"file:main:tower.md": [
				"The tower must still stand.",
				"The tower stands.",
				"Undo only the curse commit, not the tower.",
			],
			"kept:main": [
				"No page torn out.",
				"History kept whole.",
				"Don't reset: revert.",
			],
			"synced:main": [
				"Now let the Library hear of it.",
				"The Library agrees.",
				"Push.",
			],
		},
		"win": "Two wrongs undone by one honest page.",
	},
	35: {
		"chapter": "RIDDLE 3 - THE RIGHT MOMENT",
		"intro": [
			"The towns want a banner for v1.0. But the newest page is chaos.",
		],
		"steps": {
			"tagat:v1.0:the stable spell": [
				"Raise the banner where the stable spell was written, one page before where you stand.",
				"The banner flies over the stable spell.",
				"A tag can point at any commit: name it after the tag. One before HEAD.",
			],
			"rtag:v1.0": [
				"Send the banner up to the Library.",
				"Everyone can see it.",
				"Push that tag to origin.",
			],
		},
		"win": "A version is a promise. You made it about the right moment.",
	},
	36: {
		"chapter": "RIDDLE 4 - THE COUNCIL OF THREE",
		"intro": [
			"On Mira's wild path lie four pages: two of chaos, one bridge fix, one lantern. The council wants the fix and the lantern.",
		],
		"steps": {
			"cherry": [
				"Copy the bridge fix into main. Read the wild path's pages first, and count back carefully.",
				"The bridge rises, and no chaos came with it.",
				"cherry-pick a single commit. wild~2 is two before wild's tip.",
			],
			"file:main:lantern.md": [
				"Now the lantern, alone.",
				"The lantern glows.",
				"cherry-pick the commit one before wild's tip.",
			],
			"on:main": [
				"Stay with the main story.",
				"Main holds them both.",
				"Be on main.",
			],
			"nofile:main:wild.md": [
				"Not a trace of chaos.",
				"Clean.",
				"wild.md must not be on main.",
			],
		},
		"win": "The council is pleased. You have solved every riddle of the deep.",
	},
	37: {
		"chapter": "RIDDLE 5 - THE LEAKED KEY",
		"intro": [
			"A dragon key slipped into your last page. That page never left this valley... yet.",
		],
		"steps": {
			"neverfile:main:.env": [
				"No page in all your history may hold the key. The last page hasn't flown to the Library, so you may unwrite it, keeping its ink on the desk.",
				"The page is unwritten. Its words lie loose on your desk.",
				"Move main back one commit but keep the files: reset (not --hard).",
			],
			"file:main:shield-spell.md": [
				"Seal the spell again, but tell the journal never to look at the key.",
				"The spell is sealed, the key hidden.",
				"Write .env into .gitignore, then add and commit.",
			],
			"ignore": [
				"The journal must know to ignore the key forever.",
				"The key is invisible to the journal.",
				".gitignore must list .env.",
			],
			"synced:main": [
				"Now the Library may have the spell.",
				"Safe in the Library.",
				"Push.",
			],
		},
		"win": "A secret caught before it flew. The best kind of mistake.",
	},
	38: {
		"chapter": "RIDDLE 6 - CROSSED PATHS",
		"intro": [
			"You wrote a page here. Sam wrote one up in the Library. Neither has seen the other's.",
		],
		"steps": {
			"file:main:sams-map.md": [
				"The Library won't take your page until you've read Sam's. Bring Sam's tale down and weave it into yours.",
				"Both tales are woven together.",
				"Fetch and merge in one move: pull.",
			],
			"file:main:lantern.md": [
				"Your lantern must stay.",
				"The lantern still glows.",
				"Pulling keeps your commit.",
			],
			"synced:main": [
				"Now send the woven tale up.",
				"The Library agrees.",
				"Push.",
			],
		},
		"win": "Two paths crossed, and the story grew from both.",
	},
	39: {
		"chapter": "RIDDLE 7 - THE HALF-WRITTEN PAGE",
		"intro": [
			"The bridge fix is ready. Your notes are half a thought. Only one is fit to send.",
		],
		"steps": {
			"file:main:fix.md": [
				"Gather only the finished page into the satchel, and seal it.",
				"Only the fix is sealed.",
				"Stage one file by name, then commit.",
			],
			"dirty:notes.md": [
				"Your half-written notes must stay unsealed, still on your desk.",
				"The draft waits for another day.",
				"Don't stage notes.md.",
			],
			"synced:main": [
				"Send the fix up.",
				"Sent, and the draft stays home.",
				"Push.",
			],
		},
		"win": "Send what's ready, keep what isn't. A scribe's best habit.",
	},
	40: {
		"chapter": "RIDDLE 8 - THE BROKEN REALM",
		"intro": [
			"v2.0 is live, and cursed. The fog pours into the towns. v1.0 still waits in the Library.",
		],
		"steps": {
			"rollback": [
				"First, stop the fire: put the last good version back in the realm.",
				"v1.0 is live. The realm breathes.",
				"Run the deploy workflow with version=v1.0.",
			],
			"uncursed:main": [
				"Now unwrite the cursed page, with a new honest page.",
				"The curse is undone.",
				"Revert HEAD.",
			],
			"synced:main": [
				"Let the Library hear of it.",
				"The Library agrees.",
				"Push.",
			],
			"tagtip:v2.1": [
				"Raise a new banner, v2.1, where you stand.",
				"v2.1 flies.",
				"Tag v2.1.",
			],
			"rtag:v2.1": [
				"Send the banner up.",
				"Everyone sees v2.1.",
				"Push the tag.",
			],
			"live:v2.1": [
				"Herald it, and send it to the realm.",
				"v2.1 is live and healthy.",
				"Release create v2.1, then deploy version=v2.1.",
			],
		},
		"win": "Every riddle of the Deep, solved. The realm is safe, and so is your history.",
	},
	41: {
		"chapter": "ACADEMY 1 - THE PROVING GROUNDS",
		"intro": [
			"With the realm saved, Sam opens an academy for Portal Keepers.",
			"Lesson one: there are two realms. A small test town called staging, and the real one, production.",
		],
		"steps": {
			"staged:v1.1": [
				"Send v1.1 through the small portal first, into the test realm, and watch it live there.",
				"v1.1 runs well in the test realm.",
				"Run the deploy workflow with version=v1.1 and env=staging.",
			],
			"live:v1.1": [
				"Proven. Now open the great portal to the real realm.",
				"v1.1 lives in production.",
				"Deploy v1.1 with env=production.",
			],
		},
		"win": "Test realm first, real realm second. That's how keepers sleep at night.",
	},
	42: {
		"chapter": "ACADEMY 2 - CAUGHT IN STAGING",
		"intro": [
			"v1.1 is ready, they say. Its spell looks risky. Good thing there's a test realm.",
		],
		"steps": {
			"tried:v1.1": [
				"Try v1.1 in the test realm and see what happens.",
				"The test realm burns, and the real one never felt a thing.",
				"Deploy v1.1 to staging.",
			],
			"uncursed:main": [
				"Unwrite the risky spell with an honest new page.",
				"The curse is gone from the journal.",
				"Revert HEAD.",
			],
			"synced:main": [
				"Send it to the Library.",
				"The Library has the fix.",
				"Push.",
			],
			"rtag:v1.2": [
				"Raise a new banner, v1.2, and send it up.",
				"v1.2 flies.",
				"Tag v1.2 and push the tag.",
			],
			"released:v1.2": [
				"Herald v1.2.",
				"v1.2 is announced.",
				"Create a release for v1.2.",
			],
			"staged:v1.2": [
				"Prove v1.2 in the test realm.",
				"Healthy in staging.",
				"Deploy v1.2 to staging.",
			],
			"live:v1.2": [
				"Promote it.",
				"v1.2 lives in production.",
				"Deploy v1.2 to production.",
			],
		},
		"win": "Staging caught the curse before anyone else could. That's its whole job.",
	},
	43: {
		"chapter": "ACADEMY 3 - THE DRAGON'S KEY",
		"intro": [
			"The realm's gate needs a dragon key, and the key must never be written in the journal.",
			"The Library keeps a vault for keys like this, where only the Portal can read them.",
		],
		"steps": {
			"secret:DRAGON_KEY": [
				"Place the dragon key in the Library's sealed vault, not in any page.",
				"The key is sealed in the vault. No page will ever show it.",
				"Set a repository secret named DRAGON_KEY with gh secret set.",
			],
			"live:v1.1": [
				"Now the deploy can unlock the gate. Send v1.1.",
				"v1.1 is live, and the key never left the vault.",
				"Deploy v1.1.",
			],
		},
		"win": "Keys in the vault, spells in the journal. Never mix the two.",
	},
	44: {
		"chapter": "ACADEMY 4 - THE GRAND OPENING",
		"intro": [
			"Tonight the great hall opens. Everything you've learned, in order, with the whole realm watching.",
		],
		"steps": {
			"rtag:v2.0": [
				"Raise the v2.0 banner and send it up.",
				"v2.0 flies over the Library.",
				"Tag v2.0, push the tag.",
			],
			"released:v2.0": [
				"Herald v2.0.",
				"Announced.",
				"Create the v2.0 release.",
			],
			"secret:DRAGON_KEY": [
				"The gate needs its key in the vault.",
				"Key sealed.",
				"gh secret set DRAGON_KEY.",
			],
			"staged:v2.0": [
				"Prove it in the test realm.",
				"Staging is healthy.",
				"Deploy v2.0 to staging.",
			],
			"live:v2.0": [
				"Open the great hall.",
				"The realm is open!",
				"Deploy v2.0 to production.",
			],
		},
		"win": "From an empty journal to a realm you can ship to safely. Sam hands you the Academy's seal.",
	},
	45: {
		"chapter": "GIT + AI 1 - THE FAMILIAR'S ROOM",
		"intro": [
			"Mira has found a familiar: a spirit that writes pages as fast as you can ask.",
			"It is quick, and sometimes wrong, so it never writes in your journal. It gets a room of its own.",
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
			"merge:worktree-lantern": [
				"Bring the familiar's work home to your main tale.",
				"The lantern lights the main path.",
				"Merge worktree-lantern.",
			],
			"wtgone:lantern": [
				"Close the familiar's room. Its branch stays in the journal.",
				"The room is gone, the lantern stays.",
				"git worktree remove .claude/worktrees/lantern.",
			],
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
			"grew:main": [
				"Seal your map as a checkpoint before anyone else touches it.",
				"Checkpoint sealed. Whatever happens next, this page is safe.",
				"Add everything, then commit with a message like checkpoint.",
			],
			"aiedit:main": [
				"Now let the familiar work, right here in your folder.",
				"It worked fast. Maybe too fast.",
				"Run claude with no worktree.",
			],
			"aiclean:main": [
				"Read what it changed. If it's wrong, throw it all back to your checkpoint.",
				"Every cursed line is gone. Your checkpoint was waiting.",
				"git diff shows the curse. git restore . throws away everything since the checkpoint.",
			],
			"synced:main": [
				"Send your checkpoint to the Library.",
				"Safe on GitHub too.",
				"Push.",
			],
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
			"aiwork:ladder": [
				"Ask the familiar for the first idea, in a room of its own.",
				"A ladder, in room ladder.",
				"claude -w ladder.",
			],
			"aifork:bridge": [
				"Fork its thought: the same memory, a new path, a second room.",
				"The forked familiar built a bridge in room bridge. The first one still has its ladder.",
				"claude --continue --fork-session -w bridge.",
			],
			"reviewed:worktree-bridge": [
				"Compare the two futures before you pick.",
				"The ladder carries a curse. The bridge is sound.",
				"git diff each branch: worktree-ladder, then worktree-bridge.",
			],
			"merge:worktree-bridge": [
				"Bring home only the good future.",
				"The bridge joins the main tale.",
				"Merge worktree-bridge.",
			],
			"uncursed:main": [
				"The curse came home with it. Undo that merge.",
				"The tale is clean again.",
				"git reset --hard HEAD~1, then merge the bridge.",
			],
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
			"aiwork:scroll": [
				"Let the familiar mend the torn scroll, in its own room.",
				"Mended, on branch worktree-scroll.",
				"claude -w scroll.",
			],
			"synced:worktree-scroll": [
				"Send its branch up to the Library.",
				"The familiar's branch is on GitHub.",
				"git push -u origin worktree-scroll.",
			],
			"prfrom:worktree-scroll": [
				"Propose it to the council.",
				"Proposal opened. The wardens are testing it.",
				"gh pr create --head worktree-scroll.",
			],
			"pr_merge": [
				"When the wardens pass it and the council approves, merge it.",
				"The familiar's work joins the tale, reviewed like everyone's.",
				"gh pr merge 1.",
			],
		},
		"win": "Your familiar writes fast, git keeps it honest, and the council reviews it all. You are a guild master now.",
	},
	49: {
		"chapter": "ACTIONS 1 - THE GOLEM FORGE",
		"intro": [
			"Under the Library sleeps a forge of golems. Give them written orders, and they work each time new pages arrive.",
			"Every minute they work burns coal from a monthly ration, and this month's coal is almost gone.",
		],
		"steps": {
			"grew:main": [
				"Your orders scroll is written, in the folder where golems look for orders. Add it to your journal and commit it.",
				"Committed. The golems can't read it yet: they only read what's in the Library.",
				"Add the new file in .github/workflows (git add . works), then commit.",
			],
			"ran:ci": [
				"Push your pages up. Your orders say: wake whenever new pages arrive.",
				"The pages arrived, and a golem woke and ran your tests. That was one run, and it cost a minute of coal.",
				"Push. Your workflow runs on every push.",
			],
			"runs_read": [
				"Ask the forge for its list of runs: every time a golem woke, and how long it worked.",
				"Look at all those runs. Most are the nightly golem, waking on its own every night at three.",
				"gh run list shows the recent workflow runs.",
			],
			"viewed:nightly": [
				"View one of the nightly golem's runs, and see what it really costs.",
				"Twelve minutes on a macOS forge, and each of those burns like ten. That's where the coal goes.",
				"gh run view with the number of a nightly run, like gh run view 9.",
			],
			"wfoff:nightly": [
				"Disable the nightly golem. Its orders stay in the journal; it just stops waking.",
				"The nightly golem sleeps. Your coal will last the month.",
				"gh workflow disable nightly.",
			],
		},
		"win": "Orders in a scroll, a golem for every run, and a ration of coal. Watch which golems wake, and how often.",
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


## Every line the narrator speaks in this chapter, in the order they come (the opening, step nudges
## and dones, then the win). The web build fetches these clips when the chapter starts.
static func spoken(level: int) -> Array:
	var out: Array = intro(level).duplicate()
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

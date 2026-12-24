# Handoff: brainstorm a new indie game

Written 2026-12-24. `~` is the user's home folder.

## What the next session is

A **pure brainstorm** for a new indie game. Nothing is decided: genre, camera, engine, scope and platform are all open.

- **Do not build, scaffold or write code.** The user asked for "a complete brainstorming".
- **It does not need to be about action.** ("no need to focus on action")
- The user wants to start by looking at references: **Ghost of Tsushima**, "or some game like only" (words unclear), and indie games of the kind a YouTuber they wrote as **"smity"** plays.
- "smity" is not identified. It may be SMii7Y, who is known for funny multiplayer sessions, but that is a guess: **ask**. The answer matters, because such games are often co-op, physics-driven, chaotic and fun to watch, which is nearly the opposite of Ghost of Tsushima.
- The old project, "Beneath the Held Sea", is now an **experiment and a reference**. Work on it has stopped. Do not continue it unless asked.

## Good first questions (one at a time)

1. Who is "smity", and which two or three videos or games made you want to play?
2. What do you like in Ghost of Tsushima: the look, the wind that guides you, exploring, the duels, the mood?
3. Which part of Beneath the Held Sea was fun, and when did it get boring? (Asked before, never answered.)
4. Alone or with friends? Who should enjoy it, and how long is one sitting?
5. What is the goal: learn, release on itch.io or Steam, or show it to a developer? How much time is there?

## What the experiment was

A 3D action-adventure in Godot 4.8 (GDScript, Compatibility renderer), at `E:\Projects\Exp-Game\new-exp`. The hero, Kit, runs, climbs, swings on a hook, fights and rewinds time on a dried seabed under a frozen wave.

| What | Where |
|---|---|
| Rules, numbers, file table, tests | `docs/systems.md` |
| World plan, guidance, free models | `docs/world.md` |
| Story, places, bosses, endings | `docs/lore.md`, `docs/lore-more.md` |
| Licences of models and motion | `game/models/LICENCES.md` |
| Gameplay video, 84 s (recorded before the last stamina change) | `~/Videos/held-sea-gameplay.mp4`, `held-sea-gameplay-small.mp4` |
| Version from before this session's work | `~/Documents/new-exp-before-2026-12-24` |

State: playable, with a village, forest, hanging shipwrecks and an arena. The full test set passed (95 parts, 893 checks) on the working copy of the final version; after the last five files were copied into the real project, only the stamina and fight groups were run again there. **Nothing in `new-exp` is committed**: it is untracked in the user's git repository. There is no boss and no ending; those exist only in the documents.

## The verdict that matters

After playing the finished version, the user said (cleaned up): **good, but not good enough; fun to some extent, but not something people would enjoy.**

The reasons below are the previous agent's reading, **not confirmed by the user**:

- Cards are mostly small percentages, so a new one is hardly felt.
- Four kinds of enemy and one sword: fights soon repeat.
- Nothing to play towards: waves without a boss or an ending.
- A lot of work went into look, story, tests and polish before anyone had checked that the central activity was fun. No outside person has played it.

## Lessons for the new idea

1. **Find the fun first.** One activity, plain blocks, a few days. Go on only if the user wants to play it again.
2. **Test on people early.** Automatic tests prove that it works, not that it is enjoyable. Watch two or three friends play without helping them.
3. **Choose a small scope.** One strong idea that can be explained in a sentence, rather than fighting plus climbing plus cards plus rewind plus story.
4. **Explain everything in play.** The user's complaints were about unclear things: what rewind does, how to use broth, no visible parry button, platforms without a purpose.
5. **Movement must look natural.** Hand-made animation was rejected as puppet-like. Recorded human motion fixed most of it.
6. **Check speed early.** Lag came from detailed collision shapes; simpler shapes or Jolt physics solve it.

## What can be done (proven here)

- Building a full 3D game in Godot from code, with Blender models made by script.
- Fitting free CC0 human motion (Quaternius Universal Animation Library 1 and 2, in `~/Downloads`) to an own character: `art/library.py`, `art/motion.py`.
- Cutscenes, lessons, saving, enemies that adapt to the player's habits (`game/scripts/adapt.gd`), wind-like guidance (`current.gd`).
- Headless tests with a scripted player (`game/tests/`), and filming gameplay off screen (`game/tests/reel.sh`).
- About 77 to 136 frames a second in the wrecks on the user's GTX 1650. Treat that card as the target hardware.

Not tried: multiplayer, phone, web, export, a store page, a playtest with strangers. Online co-op would be new ground and much more work; say so if the ideas go that way.

## Suggested shape of the session

1. Clear up the references, with a web search for current games of that kind. Look at why each is fun, not only how it looks.
2. Offer 5 to 8 very different ideas, one sentence each, several without fighting. Judge each by: fun in the first 30 seconds, fun to watch, small enough to finish, something new.
3. Let the user pick or mix two or three, and go deeper on those.
4. End with a one-page concept and the smallest prototype that would prove the fun. Stop there and ask before building.

## How the user likes to work

- Short, plain messages, often with typing slips; check the meaning when it is unclear. Answer in plain words, with a recommendation.
- Wants to see and play things, and to be told when something is ready.
- Values web references, Blender, and the game skills. Agents only when the user asks for them.
- Taking pictures: silent and off screen.
- Git: commit only when asked, and never add Claude or co-author lines. Other standing rules are in `~/.claude/CLAUDE.md`.

## Suggested skills

Call these with the Skill tool:

- `superpowers:brainstorming`: first, and for the whole session. Skip its step that leads into an implementation plan until the user agrees.
- `router`: only if it helps to find the right game skill once a direction exists.
- `prototype-fast`: for judging what the smallest proof of fun would be (planning only).
- `game-jam`: for keeping the scope small.
- `game-docs`: for the one-page concept at the end.
- `watch:watch`: if the user shares a gameplay video or a YouTube link.
- Genre skills once a direction appears, such as `puzzle`, `roguelike`, `survival-crafting`, `card-game`, `platformer`, `level-design`, `dialogue-systems`; `godot-multiplayer` if co-op comes up.

# Collapsing Tower: game concept and prototype design

Date: 2026-12-23
Status: draft for review
"Collapsing Tower" is a working title.

## 1. The game in one sentence

Fight down a giant tower by cutting the floor out from under the horde and dropping it onto the next one.

| | |
|---|---|
| Genre | 3D third-person action roguelike with large hordes |
| Players | Single-player |
| Platform | Windows PC on Steam first |
| Price | $7.99 to $9.99 |
| One full run | About 45 minutes |
| Whole game | 15 to 25 hours, through characters, unlocks and harder tiers |
| Look | Simple, chunky, low-poly shapes with strong colours |

## 2. Why this game

- **The genre sells at this price.** Megabonk ($9.99) has 60,178 English-language Steam reviews. Vital Shell ($5.99, solo developer) has 1,830. Both use simple retro graphics.
- **The twist looks open.** Searches on 2026-12-23 found no 3D horde game built around collapsing the floor. VOID/BREAKER has destructible levels but is a shooter. These were quick searches, so repeat them before opening a Steam page.
- **It reads in a five-second clip.** A slab drops with hundreds of enemies on it and lands on hundreds more.
- **It suits a solo programmer.** The appeal comes from systems and scale, not story, animation or realistic art.

**The realistic odds:** only about 3% of 2025 Steam releases reached 1,000 reviews, and the horde genre is crowded. This is why the prototype comes first and has a clear stop rule (section 6).

## 3. Core rules

### The floor
- Each floor is a grid of square tiles held up by a few unbreakable **pillars**.
- The player's **smash** cracks nearby tiles. A cracked tile falls after a short, visible delay.
- **Any group of tiles no longer connected to a pillar falls as one slab.** This is the central skill: rather than breaking every tile, you cut around the horde and drop the whole section.

### The enemies
- Enemies chase the player and walk around holes, so an old hole is not a free trap. You have to drop the ground they are standing on.
- An enemy that falls dies on landing and crushes enemies beneath it. Falling slabs crush too.

### The player
- Moves: run, jump, dash and smash. There are no normal weapons.
- Enemy contact costs health. Falling does not, but you land among whatever is below.
- Smashing while falling makes a heavy landing that clears space around you.

### Why the rules balance each other
- Every enemy you drop thins the next floor's horde. Falling early leaves the next floor at full strength.
- Your score is how many enemies you dropped. In the full game, drops also pay for upgrades, so diving to the bottom leaves you weak. A quick simulation showed a diving player can escape the prototype in about 4 seconds, so this needs close watching.
- Every cut removes space you need for dodging.
- Pillars are safe ground, so they must not become camping spots. After a time limit the pillars fail and the whole floor falls. The limit is 90 seconds in the prototype and about 2.5 minutes in the full game, where floors are larger and more varied.

### A typical floor
1. Land, and clear a little space.
2. Pull the horde towards one section.
3. Cut most of the way around it while dodging.
4. Make the last cut, get clear, and watch it drop.
5. Follow it down.

## 4. Full game (only if the prototype passes)

- **Runs:** 15 floors in 3 sections of 5. Each section has its own look and ends in a boss floor. That is 12 normal floors at up to 2.5 minutes, 3 bosses at about 3 minutes, and about 5 minutes choosing upgrades: roughly 45 minutes.
- **Bosses:** beaten by dropping things on them.
- **Save between floors:** a 45-minute run needs a way to stop and continue later.
- **Upgrades between floors:** cracks that spread, exploding rubble, heavier slams, slabs you can ride, tiles you can rebuild.
- **Enemies, about 8 types:** for example heavy ones that crack tiles, flyers that ignore the floor, and builders that repair it.
- **Between runs:** unlock characters, new upgrades and harder tiers of the tower.
- **After winning:** an endless mode that keeps going down until you die.

### Playable characters

Six at launch: one available from the start and five to unlock. Each one **cuts the floor differently**, so a new character changes how you play and not just your stats. Names and roles are placeholders until the setting is chosen.

| Character | How they break the floor | Strength | Weakness |
|---|---|---|---|
| **The Wrecker** (starter) | Hammer smash cracks a circle | Simple and reliable | Slow to cut long lines |
| **The Cutter** | Dashing slices a thin line | Fastest at freeing big slabs | Weak against enemies up close |
| **The Bomber** | Plants charges, then sets them off together | Prepares huge drops | Must plan ahead |
| **The Driller** | Bores through and pops up elsewhere | Best escape | Small holes |
| **The Heavy** | Every hard landing cracks tiles | Strong when falling between floors | Slow, and breaks their own footing |
| **The Mason** | Rebuilds tiles as well as breaking them | Controls where the horde walks | Lowest damage |

To keep this affordable for one developer, all six share one skeleton and one set of basic animations. Each gets a distinct outline, colour and tool, plus one unique move.

### Demo

The free Steam demo is a polished slice of the full game, made after the prototype passes: the first section (5 floors and its boss, about 15 minutes a run), 2 characters and a small set of upgrades.

**Left out on purpose:** multiplayer, story, free-form destruction, crafting, consoles and mobile.

## 5. Prototype

This is a private test build, not the demo and not something to sell. It lasts a few minutes per attempt.

**The question it must answer: is cutting the floor out from under a horde fun enough that strangers want another go?**

### Included
- 3 stacked floors, each 30 x 30 tiles, with 4 pillars
- 1 enemy type
- 1 character, the Wrecker, as a plain capsule
- Run, jump, dash, smash and heavy landing
- Slab collapse, crushing, health, death and instant restart
- A kill counter for each drop, and a total score with your best
- Camera shake, a brief slow-down on big drops, and basic sound
- Plain cubes and capsules only

### Not included
Other characters, upgrades, bosses, menus, saving, final art and music. If the Wrecker passes, the Cutter is the next character to build, because it tests whether different cutting styles really feel different.

The earlier Domino Horde idea is not a separate prototype. Its chain reaction can return later as the spreading-cracks upgrade.

### Engine: Godot with C#
- **Rendering:** Godot's MultiMesh draws thousands of copies in a single draw call. Enemy movement can be animated on the graphics card instead of with bones.
- **Language:** C# is usually faster than Godot's own language when code makes few calls into the engine, which is how the crowd code will be built.
- **Fit:** it is free and open source, and its projects are text files, which works well with AI-assisted coding.
- **Alternative:** Unity can also do this and is the fallback if Godot misses the performance target.

### Parts

| Part | Job | Depends on |
|---|---|---|
| `FloorGrid` | Tile states, cracks, and finding slabs cut off from pillars | Nothing |
| `CrowdSim` | Position, movement, falling and crushing for all enemies | `FloorGrid` |
| `Player` | Movement, smash, health | `FloorGrid`, `CrowdSim` |
| `Run` | Spawning, the 90-second timer, restart | All of the above |
| `View` | Drawing, camera, effects, sound | Reads the others and changes nothing |

`FloorGrid` and `CrowdSim` are plain C# with no engine code, so they can be tested without running the game.

### How it stays fast
- Enemies are entries in arrays, not separate engine objects with physics bodies.
- Enemies follow one shared direction map per floor, rather than each finding its own path.
- Enemies only check neighbours in nearby grid cells.
- A falling slab moves as one unit.
- Tiles share one MultiMesh and enemies share another. Anything on a floor above the player is left out of the list.

**Target:** 2,000 active enemies at 60 FPS, 1080p, on a GTX 1650 with a Ryzen 5 5600H (this development PC).

### Tests
- A cut-off section falls, and a section still joined to a pillar does not.
- Breaking the same tile twice does nothing extra.
- Enemies above a fallen tile fall, and those beside it do not.
- An enemy landing on others crushes them, and each kill counts once.
- Pillars failing drops the whole floor.

## 6. Build order and stop rules

| Step | Build | Continue if |
|---|---|---|
| 1 | Crowd test: 2,000 enemies chasing on one floor | It meets the performance target |
| 2 | One floor with smash and slab collapse | Dropping a crowd feels good with plain shapes |
| 3 | Three stacked floors, health and restart | A full run works from start to finish |
| 4 | Playtest with 10 people who aren't friends or family | At least 6 start another run without being asked |

If step 1 fails, optimize once, then try 1,000 enemies, then consider Unity. If step 4 fails, make one round of changes and test again. If it fails twice, stop and return to the idea list.

The 6-in-10 threshold is a judgment call, not an industry figure.

## 7. Main risks

| Risk | Response |
|---|---|
| Collapses block the camera or confuse the player | Test in step 2. Pull the camera up on big drops and fade floors above the player |
| Cutting is slow or fiddly | Tune smash size and crack delay first |
| Players just run and jump down | Score, and later upgrades, come only from drops. Check this in step 3, and if it isn't enough, let survivors jump down after the player |
| Falling feels weak | Focus on impact: sound, shake, slow-down and the drop counter |
| It gets lost among horde games | Show a slab drop in the first seconds of every trailer |

## 8. Selling it

- Open the Steam page once a clip looks good, well before launch, to collect wishlists.
- Release the demo described in section 4 and join one Steam Next Fest shortly before launch.
- Epic is a possible second store. It gives developers 100% of the first $1 million per product each year, but it has far less third-party spending than Steam.
- **AI use:** Steam does not require disclosure of AI coding tools. It does for AI-made content that players see, such as art, audio and text. The plan is AI for code, and human-made or licensed art and sound.

## 9. Still to decide

These don't block the prototype:
- Time available per week and a budget for art and sound
- Theme and setting (who is in the tower, and why?), which also decides who the characters are
- Final name

## Sources

- [Genre and success-rate data for 2025](https://howtomarketagame.com/2026/01/27/what-the-hell-happened-in-2025/)
- [State of horde games in 2026, with Vital Shell](https://howtomarketagame.com/2026/05/19/2026-state-of-bullet-heavens-how-vital-shell-succeeded/)
- Steam pages, read 2026-12-23: [Megabonk](https://store.steampowered.com/app/3405340/), [Vital Shell](https://store.steampowered.com/app/3741860/), [VOID/BREAKER](https://store.steampowered.com/app/2615540/VOIDBREAKER/)
- [Steam's AI disclosure rules](https://www.pcgamer.com/software/ai/steam-updates-ai-disclosure-form-to-specify-that-its-focused-on-ai-generated-content-that-is-consumed-by-players-not-efficiency-tools-used-behind-the-scenes/)
- [Epic Games Store 2025 review](https://store.epicgames.com/news/epic-games-store-2025-year-in-review)
- [Godot MultiMesh](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html), [animating thousands of objects](https://docs.godotengine.org/en/stable/tutorials/performance/vertex_animation/animating_thousands_of_fish.html), [language speed](https://docs.godotengine.org/en/stable/about/faq.html)

# Systems and level design

This file owns numbers, controls, rules and level layout. `lore.md` owns names and story.

**Every number is a starting value to tune by playing**, unless marked as a rule. Distances are metres, times are seconds. "M1" and "M2" are milestones 1 and 2. **Glint** is XP.

## 1. Core loop

| Scale | What the player does |
|---|---|
| 10 seconds | Read a tell, dodge or parry, strike back. Or read a gap, jump, dash, catch the ledge. |
| 1 minute | Clear a fight or a climb. Rewind one mistake. Collect glint. |
| 10 minutes | Cross an area, find a secret or two, reach a rest station, usually gain a card. |
| One session (30-45 min) | Finish two or three areas, or the boss. Trade finds in Longberth. |
| One biome | Learn one tool (the hook in biome 1), use it in a puzzle, then need it for the boss. |

## 2. Movement

### Moves

| Move | Input | Starting values | Milestone |
|---|---|---|---|
| Run | WASD or arrows. The course is set by the view at the moment the keys change; turning the mouse afterwards only looks around (menu switch: "Mouse also steers the run") | 6.5 m/s, full speed in 0.10, stop in 0.08, air control 65% of ground acceleration | M1 |
| Sprint | Keep Shift held after the roll | 9.0 m/s, 14 stamina a second | M1 |
| Jump | Space, hold for height | Height 2.2, apex at 0.40. Releasing early halves upward speed | M1 |
| Coyote time | automatic | 0.10 (6 ticks) | M1 |
| Jump buffer | automatic | 0.133 (8 ticks) | M1 |
| Roll | Shift or C | Ground: 4.6 m in 0.56, low enough for a 1.05 m gap, invulnerable for the first 0.36. Air: a somersault, 4.5 m in 0.35, no falling during it, once per airtime, invulnerable for 0.24. 22 stamina | M1 |
| Ledge grab | automatic when falling and facing the edge | Edge up to 2.1 above the feet and 0.6 from body centre. Space climbs (0.62), S drops | M1 |
| Roll | C, or automatic when landing from over 4 m while moving | 4.6 m in 0.56, capsule under 1.0 high, invulnerable for the first 0.36. Fits a 1.05 tunnel | M1 |
| Swim | WASD in water deeper than 1.18 | Crawl 3.1 m/s on the surface, breaststroke below it. C dives, Space rises, Shift gives a kick. The sword is put away | M1 |
| Rewind | R, hold | Section 5 | M1 |
| Hook | F | Range 14, target within 20° of screen centre, pull speed 18 m/s, 8 m/s upward hop on arrival. Targets hook points and enemies | M1 in the arena; found by the player in M2 |
| Wall run | Jump into a marked wall at under 45° | 0.90 long, 7.0 m/s, roughly level. Same wall not reusable until landing | Built (`kit/wall.gd`) |
| Wall jump | Space during wall run, or up to .12 s after it | 9.5 m/s up, 4.6 along and 4.6 away from the wall | Built |

Every "dash" in the gap tables below is the roll in the air. It covers the same 4.5 m.

**Stamina** is 100. Costs: light blow 8 (also in the air and out of the sheath), heavy blow 20, roll 22, parry 16, rope 15, kick under water 15, sprint 14 a second. It returns at 34 a second after 0.55 without effort. A parry that meets its blow gives 30 back and ends being winded, so good timing pays for the next blows. Cards change the costs (`effort`) and the return (`breath`). Any strength left is enough to start a move; at zero Kit is winded and can do none of these until 20 is back.

### Gravity

Rise gravity: `2 × 2.2 / 0.40² = 27.5 m/s²`. Launch speed: `27.5 × 0.40 = 11.0 m/s`. Fall gravity is 1.6 times rise: `44 m/s²`. Maximum fall speed is 25 m/s, or 0.42 m per tick at 60 Hz, so floors must be at least 0.5 thick.

Apply half of each tick's gravity before the move and half after. The usual full step would lose about `11 / 60 / 2 = 0.09 m` of height.

### Maximum reach

Time to fall from height h is `√(2h / 44)`.

| Case | Arithmetic | Maximum |
|---|---|---|
| Airtime, flat ground | 0.40 + √(4.4/44) = 0.40 + 0.316 | 0.716 s |
| Gap, jump | 0.716 × 6.5 | **4.66 m** |
| Gap, jump + dash | 4.66 + 4.5 (falling pauses during a dash) | **9.16 m** |
| Airtime to a ledge grab | 0.40 + √(2 × 4.3/44) = 0.40 + 0.442 | 0.842 s |
| Gap, jump + ledge grab | 0.842 × 6.5 + 0.6 | **6.07 m** |
| Gap, jump + dash + ledge grab | 6.07 + 4.5 | **10.57 m** |
| Height, landing on feet | jump height | **2.2 m** |
| Height, ledge grab | 2.2 + 2.1 | **4.3 m** |
| Wall run crossing | reach the wall 0.40 × 6.5 = 2.6; run 0.90 × 7.0 = 6.3; wall jump 0.619 × 4.6 along the wall = 2.8 | **11.7 m** |

Coyote time is extra forgiveness and is not counted.

### Limits for level building

The slowest card build runs at 0.857 speed (section 7), and required jumps must be comfortable for it. Cards never reduce jump height, dash distance or wall-run speed.

| Obstacle | Required route, at most | Slowest build can reach | Secrets, at most |
|---|---|---|---|
| Jump gap | 3.2 | 0.716 × 5.57 = 3.99 | 4.2 |
| Jump + dash gap | 6.4 | 3.99 + 4.5 = 8.49 | 8.2 |
| Jump + ledge gap | 4.2 | 0.842 × 5.57 + 0.6 = 5.29 | 5.4 |
| Step up, on feet | 1.6 | 2.2 | 2.0 |
| Ledge height | 3.6 | 4.3 | 4.0 |
| Wall run crossing | 8.0 | 2.2 + 6.3 + 2.4 = 10.9 | 10.0 |
| Hook distance | 11 | 14 (no card reduces range) | 13 |

A slow build needs a dash for the largest secret jumps.

**Hook gates (rule).** The one area before the hook holds enough glint for only one card. The best card for skipping ahead is the extra jump. Its longest reach is `(0.842 + 0.619) × 6.5 + 0.6 + 4.5 = 14.6 m` and its highest is `2.2 + 1.64 + 2.1 = 5.94 m`. Anything that must stop a player without the hook is at least **16 m wide or 8 m high**, with no ledges or runnable walls.

This arithmetic is for planning. Before building M2, measure the real controller in Godot and update the table.

## 3. Camera

| Setting | Value |
|---|---|
| Pivot | 1.5 above the feet, smoothing rate 12; vertical rate drops to 5 during a jump so the view does not bob |
| Distance and field of view | 4.5 m, 70°. Boss arena 7 m |
| Pitch | 60° looking down to 35° looking up |
| Sensitivity | 0.0022 radians per pixel (0.126°), slider 0.25x to 3x, invert Y option |
| Collision | `SpringArm3D` with a 0.25 m sphere, world layer only, hero excluded |
| Lock-on | Middle mouse. Nearest to screen centre within 18 m. Breaks at 22 m or after 1.5 s without line of sight |

- **Mouse:** read `screen_relative`, not `relative`, so sensitivity does not change with window size.
- **Collision response:** move in at once, ease out at rate 6. The arm moves its children directly, so its child is a plain marker that the camera follows.
- **Lock-on:** the camera keeps hero and target in view, turning at rate 8. The hero faces the target and strafes. A mouse flick changes target.
- **No automatic turning** outside lock-on. It fights the player's aim in free 3D platforming.
- **Jump help:** a blob shadow is always drawn straight below the hero, because depth is hard to judge.
- **Web:** browsers only allow mouse capture from inside an input event, so it starts on a click on "Play". If capture is lost, the game pauses.
- **Respawns** cut directly instead of flying across the level.

## 4. Combat

### Hero attacks (starting cutlass)

| Attack | Input | Damage | Guard damage | Total time | Hit starts at | Notes |
|---|---|---|---|---|---|---|
| Light 1 | Left mouse | 10 | 5 | 0.40 | 0.12 | Steps forward 0.6 |
| Light 2 | Left mouse | 10 | 5 | 0.40 | 0.12 | |
| Light 3 | Left mouse | 16 | 10 | 0.55 | 0.18 | Knocks back 1.5 |
| Heavy | Right mouse | 28 | 30 | 1.00 | 0.45 | Interrupts Oilskin and Bilge Urchin wind-ups |
| Air attack | Left mouse in air | 14 | 5 | 0.45 | 0.10 | Hangs for 0.15; once per airtime |

A full light combo is 36 damage in 1.35 s, or 27 per second. Heavy is 28 per second but commits the hero for longer. Attack presses are buffered for 0.20. A roll cancels an attack before its hit starts or after it ends.

### Defence and feedback

| Rule | Value |
|---|---|
| Parry | Q, V or the mouse's side button, 16 stamina, when the sign over an enemy is gold. A press up to 0.15 too early still counts. Window by the rank of the place: 0.36, 0.36, 0.28, 0.20, 0.15 for ranks 0 to 4. Against rank 0 the sword also stays up from the gold sign to the blow (2.4 at most). Over after 0.45 if nothing comes; a roll leads out of it sooner. A melee parry throws the enemy back and staggers it for 1.5; a parried spine flies back for 14 damage |
| Stagger | A staggered enemy takes 1.5x damage, more with After You. Does not apply to the boss |
| After being hit | 0.80 invulnerable, 0.30 without control |
| Enemy hit duration (rule) | Any attack meant to be dashed is active for 0.12 or less, so one roll (0.36 invulnerable) covers it |
| Crowd limit (rule) | At most 2 enemies attack at once; the others circle |
| Hit-stop | Light 0.04, third light 0.07, heavy 0.10, parry 0.12 |
| Camera shake | Heavy, parry and being hit only; slider down to zero |

Hit-stop freezes only the attacker and the target. Changing `Engine.time_scale` would also disturb rewind recording and platforms.

### Health and damage

| Unit | Role | Health | Attack damage | Glint | Hits to defeat (no cards) |
|---|---|---|---|---|---|
| Kit | hero | 100 | see above | - | - |
| Oilskin (Drowned Sailor) | grunt | 60 | 12 | 10 | 5 light or 3 heavy |
| Doorman | shielded | 90, guard 40 | 16 | 20 | 2 heavy to break guard, then 3 staggered heavy |
| Bilge Urchin | ranged | 36 | 10 per volley | 14 | 3 light or 2 heavy |
| Kiteray | flyer | 36 | 12 | 12 | 3 light or 2 heavy |
| Lampback | boss | parts, section 6 | 18-30 | 200 | - |

Kelp Broth (1) heals 40 and takes 1.2 to drink. Kit carries 3 portions, refilled at rest stations; a won fight in the muster basin gives one back. A press that cannot work says why and costs nothing.

### Weapons as data

One resource, `WeaponData`, holds a model, a list of light attacks, one heavy and one air attack. Each attack stores: clip name, damage, guard damage, total time, hit start and end, hitbox size and offset, step distance, hit-stop. `player_combat.gd` reads only this resource.

- **Heavy sword:** two slow light attacks, high guard damage, large hitbox.
- **Dual swords:** five short attacks with small steps.
- **Long sword:** three attacks with a long, narrow hitbox.

Each needs one `.tres` file and its clips. Only the cutlass is built now.

## 5. Rewind

Kit gets the rewind at the bridge in the forest (section 9). Hold R to run Kit backward along their own path at twice normal speed; release to stop. A full 3 s rewind takes 1.5 s of real time.

| Setting | Value |
|---|---|
| Length | Up to 3.0 s of past |
| Charges | 3. One charge buys one full length, not one press: letting go and pressing again within 1.5 s goes on with the same charge. After a full length the next charge waits 0.8 s, so hammering R cannot spend them all. With less than 0.5 s to take back nothing happens and nothing is spent |
| Empty | The clocks shake, a sound and a line of text say so. Kit's health does not change |
| Recharge | One charge per 30 s. All refill at a rest station. A Glint Vial restores one |
| After rewinding | 0.5 invulnerable |
| On a killing blow | Time stops for 1.5 s. Press R if a charge is left, otherwise Kit dies. This may start a new charge at once |

### What changes

| Thing | During rewind | Afterwards |
|---|---|---|
| Kit's position, facing, velocity, animation | Runs backward | Continues from the chosen moment |
| Kit's health | Runs backward | The higher of current and past health, so rewinding never cancels healing |
| Broth used, charges, cooldowns | Not rewound | Stay spent |
| Moving platforms and cut kelp | Run backward by the same time | Continue forward. Kelp stays cut and rises again |
| Enemies and their health | Frozen | Stay where they are, with damage kept |
| Projectiles | Frozen | Removed |
| Water, switches, doors, broken objects | Frozen | Stay as they are |
| Pickups, glint, cards, saves | Not rewound | Kept |

The rule taught to players: **"You go back. What you did stays done."** Platforms go back only so that Kit does not reappear in empty air.

### Implementation

1. Every physics tick, `rewind.gd` stores position, facing, velocity, health, clip name and clip time in a ring buffer. The longest carded rewind needs `5.86 s × 60 = 352` entries for one character.
2. Each moving platform's position is a function of one number, its own clock. No platform history is stored.
3. While R is held, the scene tree is paused, which stops physics, enemies, animations and particles together. The rewind node uses process mode Always. It steps back two entries per tick, sets Kit's transform, calls `AnimationPlayer.seek(time, true)` and subtracts the same time from each platform clock.
4. On release, unpause and call `reset_physics_interpolation()` on everything moved. Physics queries do not work while paused, so the first tick after unpausing checks whether Kit's capsule is inside something, such as an enemy or a closed door. If it is, move Kit to the nearest earlier clear entry.
5. Respawning or changing area clears the buffer.

Kit uses a plain `AnimationPlayer` with cross-fades, not an `AnimationTree`, because one clip and one time are easy to record and seek. **Prototype rewind first in M1:** setting transforms while paused with physics interpolation on is untested.

## 6. Enemies and boss

Common states: `idle → chase → windup → attack → recover`, plus `hurt`, `stagger`, `dead` and `return` (walk home if Kit is over 20 m away). Biome 1 enemies steer straight toward Kit and stop at ledges. Arenas have no mazes, so no navigation mesh is needed.

| Enemy | Tell | Attack | Counter | State differences |
|---|---|---|---|---|
| Oilskin (grunt) | Raises pin and leans back, 0.60 | Wide swing, reach 1.8 | Step out, parry, or interrupt with heavy | none |
| Doorman (shielded) | Pulls the door back, 0.80 | Slam, reach 2.2, then 1.0 recovery with the door at its side | Hit it while it recovers; two heavies break guard; parry | adds `guard`: blocks a 120° front arc, turns at 215° per second, spins if someone stays behind it |
| Bilge Urchin (ranged) | Swells and gurgles, 0.90, thin aim line | Line of 3 spines at 12 m/s, range 16, every 3 s | Sidestep, use cover, parry back, or close in | no `chase` or `return`; stays put, except to roll aside (see Adaptive enemies) |
| Kiteray (flyer) | Stops circling and folds wings, 0.70 | Dive at 16 m/s along a line that leads a runner by 85% | Change direction after the wings fold, roll, or parry; then hit it while it lies grounded for 1.5 | adds `circle` at 4 m height, `grounded`. In the arena it follows Kit anywhere within 70 m |

### Boss: Lampback

Arena: a crater 36 m across, solid floor, six rocks. A rest station stands just outside.

**Phase 1: legs.** Two front legs, 120 health each. A leg can only be hurt while its claw is stuck.

| Attack | Tell | Response |
|---|---|---|
| Claw slam, 30 | Claw lifts high, circle on the ground, 0.9 | Leave the circle. The claw sticks for 3.0: **strike the joint** |
| Low sweep, 18 | Claw drags backward with a scraping sound, 0.7 | Jump over it |
| Shuffle charge, 24 | Eyes drop, all legs brace, 1.0 | Dash sideways |

When both legs break, Lampback kneels and the lowest hook point lights up.

**Phase 2: climb the tower.** It is 18 m high with two window tiers and a gallery rail, joined by hook points 7-8 m apart. At each tier a soft limb sticks out of a broken window (80 health, exposed for 4.0, hidden for 5.0). Breaking it opens the next hook point.

| Danger | Tell | Response |
|---|---|---|
| Thrash, throws off anyone in the open | Tower groans and dust falls, 1.2 | Hang from a ledge or stand in a window frame |
| Beam, 10 and half speed for 2.0 | Lit band moves round the tower every 8 | Wait inside a window frame |

**Phase 3: lamp room.** A round room 12 m across. The floor tilts 12° with each step Lampback takes. Three brass clamps hold the Lamp, 90 health each. A clamp's cover opens for 3.5 when the floor tilts toward it.

| Attack | Tell | Response |
|---|---|---|
| Claw through a window, 24 | Glass cracks and that window darkens, 0.8 | Move away or parry |
| Lamp flare, 20 | Lamp whitens and hums, 1.2 | Stand behind a pillar |

The third clamp frees the Lamp and Lampback escapes.

**Falling.** There is no pit and no fall damage. Broken limbs, clamps and opened hook points stay as they are, so climbing back takes about 10 s. Rewind can undo the fall. After death the fight restarts from phase 1, under 20 s from the station.

**Fight length.** A 3 s opening allows about 80 light damage. Without cards a leg needs two openings; a limb or clamp needs one or two. The target is 4-5 minutes including mistakes. Extra damage does not carry to the next part, and only one leg is exposed per slam, so there are always at least 7 openings. At about 14, 20 and 12 s per cycle this takes at least `2 × 14 + 2 × 20 + 3 × 12 = 104 s`, whatever the build.

### Special attacks

A red sign, a red patch on the ground, and no parry. First after 4 to 7 s, then every 8 to 12 s, a little sooner at higher tiers. Each counts towards the limit of two attackers.

| Enemy | Special | Warning | Damage | How to beat it |
|---|---|---|---|---|
| Drowned Sailor | Leap: jumps 3.5 to 7.5 m and brings the cutlass down | 0.85 + 0.54 in the air | 20 | Leave the patch, or roll as it lands |
| Doorman | Charge: 10 m/s behind the door for 0.85 s | 0.95 | 22 | Step aside; if it hits a wall it is staggered |
| Doorman | Spin, against someone behind it | 0.55 | 14 | Roll out |
| Bilge Urchin | Burst: throws out all spines, 3.3 m | 0.80 | 16 | Step back; do not stand next to it |
| Kiteray | Slam: hangs overhead and drops, 3.4 m | 0.95 | 18 | Leave the patch, or jump the wave; it then lies there for 2.1 s |

Every enemy shows its health over its head; the Doorman also shows its guard.

### Bodies with weight

`scripts/flesh.gd` puts a point on each main joint of Kit, the sailor, the shark and the ray. The clip pulls the points; they lag, swing past and settle, and a blow pushes the ones it lands on. At death the pull stops and the same points become the ragdoll. The two walking enemies also stand on their own feet: except when running straight ahead, a foot stays where it was put and takes a step once the body has left it behind.

The sailor, shark and ray are CC0 models by Quaternius (`game/models/LICENCES.md`).

### What enemies know, and how they get to Kit

Shared by all kinds (`enemy.gd`, checked by `tests/run.sh brain`):

- **Noticing.** 13 m ahead within 65 degrees to each side, or 4 m in any direction; nothing solid in between for sight. It takes .3 s, half that within 6 m. Checked every .12 s.
- **Losing.** It follows up to 20 m while it sees Kit. Out of sight, it goes to where it last saw Kit, looks round for 3 s and goes home. After 8 s without a sign it gives up anywhere.
- **Called by a bell** (`called`): always knows where Kit is and follows at any distance. Everyone in the arena is called.
- **Rank.** Each place gives its enemies one (`World.rank`), shown before the name; see Adaptive enemies.
- **The way.** Straight if that is free, else round on a navigation mesh made from the solid things of the place (`World.navigate`). Stuck for .5 s: takes the path for 2.5 s. A place with walking enemies calls `navigate(self)` before `populate()`.
- **Walls** stop blows and special attacks, and none is started without a free line.

### Adaptive enemies

`scripts/adapt.gd` remembers Kit's last 12 or so moves and turns repeated ones into habits. Enemies answer habits; health, damage and wind-up times never change.

How well an enemy does this is its **tier**: its rank, and one more from Kit's level 6 on, 4 at most. **Rank 0 never adapts, whatever Kit's level.** Ranks: Longberth and the forest 0, the wrecks 1 and the topmost ship 2, the muster basin 1 to 4 from watch to watch.

| Tier | Name | Counter chance, at most | Moves needed to see a habit | Share of moves that must match | Pause between attacks | Second counter after an unbeaten one |
|---|---|---|---|---|---|---|
| 0 | - | 0, fixed pattern | - | - | listed | - |
| 1 | Wary | 30% | 6 | 90% | 7% shorter | - |
| 2 | Seasoned | 45% | 5 | 80% | 14% shorter | - |
| 3 | Veteran | 60% | 4 | 72% | 21% shorter | 35% |
| 4 | Dread | 70% | 4 | 65% | 28% shorter | 60% |

The name goes by rank. An enemy only knows what Kit did since it noticed Kit; tier 4 knows the earlier moves too. The higher the tier, the less regular the pauses and feints. In a group of tier 4 one presses while the others wait where Kit usually dodges to, and strike after the roll, or after 4 s.

| Counter | Habit | Sign | Answer |
|---|---|---|---|
| Brace | light spam, air attacks, opening with the hook | guard goes up for 1 s | heavy, or wait |
| Evade | heavy spam | hops or rolls away, then strikes | light |
| Feint | parrying everything | swing stops 0.6 s, then a second glint | hit it while it stops, or wait for the glint |
| Late | dodging as soon as the wind-up starts | holds the raised blow | same as feint |
| Lead | always dodging to one side | aims to that side | dodge the other way, or stand still |
| Lunge | keeping away | coils, then leaps 3 to 6 m | step aside |

Oilskin has all six; Doorman all but lead; Bilge Urchin and Kiteray have brace, evade, feint and lead. An Urchin can therefore roll about 2 m aside.

Fairness rules: enemies never read input; they react only to finished moves or ones in view for 0.25 s; one counter at a time, then a rest; every counter leaves an opening; a beaten counter is tried less; ringing the bell for a new fight forgets half; rewound moves are forgotten.

## 7. Cards and levels

At each level-up the game pauses and shows 3 different cards below their caps. The player picks 1; it is permanent and cannot be skipped. The offer is saved, so reloading does not change it.

- **Hook cards 5 and 9 are never offered before Dorrit's Hook is found.** Enough cards remain, so there are always three to show. In the M1 arena Kit has the hook, so all fifteen appear. Rewind cards wait until Kit has the rewind. The three offered are of three different kinds while that is possible.
- The first offer always includes Hold the Door, for the first memory scene in the lore.

**n** is the number of copies.

Every card costs something. The everyday ones (1-5) cost little, the strong ones a lot.

| # | Card | Type | Benefit per copy | Drawback per copy | Cap | At cap |
|---|---|---|---|---|---|---|
| 1 | Hold the Door | Defence | Damage taken x0.95 | Breath returns x0.96 | 4 | x0.815 / x0.849 |
| 2 | Fishwife's Arm | Attack | Damage dealt x1.10 | Damage taken x1.02 | 4 | x1.464 / x1.082 |
| 3 | Late for the Boat | Movement | Run speed x1.04 | Damage dealt x0.98 | 4 | x1.170, 7.6 m/s / x0.922 |
| 4 | Shared Flask | Healing | Broth heals x1.15 | Drinking takes x1.12 | 4 | 70 health / 1.9 s |
| 5 | Rigger's Reach | Hook | Hook range x1.10 | Hook wait on enemies x1.08 | 3 | 18.6 m / x1.26 |
| 6 | The Last Word | Attack | Damage dealt x1.25 | Damage taken x1.20 | 3 | x1.953 / x1.728 |
| 7 | Borrowed Armour | Defence | Damage taken x0.85 | Speed x0.95, breath x0.90 | 3 | x0.614 / x0.857, x0.729 |
| 8 | Barefoot on the Roofs | Movement | +1 air jump (1.64 m) | Max health x0.88 | 2 | 2 jumps / x0.774 |
| 9 | Cut the Line | Hook | Pull speed x1.20; hooking an enemy deals 12 (x1.25 per further copy) | Hook wait on enemies x1.35 (base 2.0) | 3 | 31 m/s, 18.8 / 4.9 s |
| 10 | The Surgeon's Hour | Healing | A landed hit heals 2 (x1.4 per further copy), at most once per second | Broth heals x0.75 | 3 | 3.9 / x0.42 |
| 11 | Don't Look Back | Rewind | Rewind length x1.25 | Each charge costs 8 health (x1.25 per further copy, never below 1 left) | 3 | 5.86 s / 12.5 |
| 12 | One More Hand | Rewind | Each defeated enemy returns 0.25 charge (x1.4 per further copy) | Recharge time x1.45 | 3 | 0.49 / 91 s |
| 13 | After You | Attack | Staggered enemies take +0.45 | Damage dealt x0.92 | 2 | 2.4x / x0.846 |
| 14 | No Luggage | Movement | Effort costs x0.75 | Damage dealt x0.92 | 2 | x0.563 / x0.846 |
| 15 | Second Helping | Defence | Max health x1.20 | Breath returns x0.85 | 2 | 144 / x0.723 |

Different cards that change the same value multiply together. Air jumps and After You add. Hook points have no cooldown, so cards 5 and 9 cannot break a climb.

The caps allow 45 cards, so level 46 is the maximum.

### No build becomes unwinnable or trivial

`tests/run.sh cards` goes through every possible hand (162,000 that touch the judged numbers) and checks:

| Limit | Worst or best hand |
|---|---|
| Nobody dies to one blow of 40 raw from full health. **Rule for all biomes: no single attack deals more** | 2.6 health left |
| Never slower than x0.857, for which section 2 sizes every required gap | x0.857 |
| Damage taken never below half | x0.500 |
| Damage dealt never below x0.65 | x0.66 |
| Breath never returns slower than x0.4 | x0.45 |
| Damage dealt below x2.9 | x2.86 |
| Health divided by damage taken below 290 | 288 |

No card reduces jump height, roll distance, hook range or rewind length. The boss's part-by-part openings (section 6) keep strong attack hands from ending the fight at once.

### Glint curve

The next level costs `60 + 30 × (level − 1)`.

| Reach level | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|
| Total glint | 60 | 150 | 270 | 420 | 600 | 810 | 1,050 |

Each placed enemy gives glint **once per save**, even though it returns when Kit rests. This stops farming and keeps the level predictable.

| Area | Oilskin | Doorman | Urchin | Kiteray | From enemies | Secrets at 12 | Other | Running total |
|---|---|---|---|---|---|---|---|---|
| Forest edge | 8 | 0 | 2 | 0 | 108 | 3 = 36 | - | 144 |
| Hanging wrecks | 5 | 0 | 4 | 5 | 166 | 3 = 36 | - | 346 |
| Tide shrine | 4 | 2 | 0 | 2 | 104 | 2 = 24 | 60 | 534 |
| Lighthouse approach | 6 | 4 | 4 | 3 | 232 | 2 = 24 | - | 790 |
| Lampback | - | - | - | - | - | - | 200 | 990 |

**Expected: level 6 (5 cards) at the boss, level 7 (6 cards) after it.** Both need about 77% of the available glint. Level 7 is also the maximum. A player who skips everything can still win, because the boss was sized without cards.

## 8. Puzzles

### Tide shrine: the water stays, you go back

Pulling a lever (0.5 s) fills a basin, which then drains by itself. Rewinding returns Kit but leaves the basin full. Time is paused while rewinding, so nothing drains.

Basins lie 9 m below a balcony. The way down is a drop; the way back is 60 m of stairs, about 9 s. Rewinding removes that trip.

| Step | Room | Solution |
|---|---|---|
| 1. Learn | One basin. Its door is on the balcony and stays open for 4 s | Drop, fill, rewind, walk through |
| 2. Practise | Two basins, left and right, each draining in 7 s. The balcony door needs both | Drop, fill, rewind; other side; rewind, exit |
| 3. Combine | Three basins, each draining in 9 s. One is a plain drop, one is reached with the hook, one is guarded by a Doorman | Defeat the guard, then fill, rewind, fill, rewind, fill. The sluice gate locks open once all three are full |

Failure in any room means walking up the stairs and trying again. Defeated enemies stay defeated.

**Does it work with the starting rewind?** Yes:

- **Length.** Fall 9 m in `√(18/44) = 0.64`; run up to 4.5 m at the slowest speed, 0.81; lever 0.5. Total 1.95 s of the 3.0 s rewind, which leaves about 1 s to react.
- **Charges.** Steps 2 and 3 need two each and Kit starts with three. A recharge spring on each balcony refills them for free, so nobody can get stuck.
- **Drain time in step 3.** From the first fill: 1 to react, 2 for the second trip, 1 to react, 2 for the third trip = 6 s, inside 9 s.
- **No bypass.** With the fastest build dashing constantly, the stairs take about 5.6 s. Step 3 on foot needs `2 × (5.6 + 2) = 15.2 s`, step 2 needs 13.2 s and step 1 needs 5.6 s, all too slow. Two extra air jumps reach `2.2 + 3.28 + 2.1 = 7.58 m`, below the 9 m balcony. No hook point may face the balcony from below.

### Two smaller types

1. **Kelp lifts (forest and wrecks).** Cutting a stalk at its root makes it rise 6 m in 3 s, carrying whatever stands on it. A new stalk is ready after 8 s, so a missed ride is never permanent. First: ride one. Second: cut one to lift a crate off a path. Third: cut one, then reach its top by another route.
2. **Lens lines (approach).** Turn fallen Lamp lenses in 45° steps to carry light to a brass receiver, which opens a door. First: one lens. Second: two lenses around an obstacle. The light also slows Kit, so the route must avoid it.

## 9. Biome 1, area by area

Times are estimates for a first run, to be checked by playtests.

| Area | Size | Teaches | Enemies | Rest stations | Time |
|---|---|---|---|---|---|
| Longberth (hub) | 45 x 35, three decks | Move, camera, jump, talk | none | Constance's bell | 8 min |
| Forest edge | 180 long, 15-30 wide | Combat, dash, ledge grab, kelp lift, rewind, first card | 10 | 1 at the end | 12 min |
| Hanging wrecks | 50 x 40, 45 high | Hook, wall run, Kiterays | 14 | 2: base and middle | 18 min |
| Tide shrine | 40 x 40, four rooms | Rewind puzzle, Doorman | 8 | 1 at the entrance | 15 min |
| Lighthouse approach | 150 long, 12-20 wide | Beam and cover; combining everything | 17 | 1 before the crater | 14 min |
| Lampback | 36 across | - | boss | uses the previous one | 8 min with retries |

Total: about **75 minutes**, or 95 with every secret.

**Longberth.** Hammock, market deck, Osk, hull breach. Jump practice is a stack of crates to a visible loft. The wave and the missing lighthouse are visible from the exit.

**Forest edge.** A path between kelp trunks, marked with yellow rope.
1. One Oilskin alone in a clearing.
2. A shallow ditch: 3.0 m jump, then 5.5 m with a dash. Falling costs a short walk.
3. First kelp lift, then a 3.4 m ledge.
4. A bridge that breaks harmlessly and prompts rewind.
5. Three Oilskins, then two with a Bilge Urchin. The first card arrives around here.
6. Two Oilskins and a Bilge Urchin, then the station.
- *Secrets:* a shard behind the first lift; a letter on a 4.0 m ledge; a letter under the broken bridge.

*Built (`scripts/forest.gd`), 207 m long.* Until Kit has the rewind the bridge always gives way, and a scene follows: a hand holds Kit in the air, and the player takes the fall back. Differences from the list above: the secrets are only the letter (in a boot under the bridge) so far; the shard and the 4.0 m ledge are not built. The bridge gives way .85 s after the first step: a run falls short, a sprint catches the far edge, and a path below leads up on both sides. Each fight won is an invisible checkpoint. Kit has no rope here or in the village (`World.rope`), and no rope cards are offered.

- **Line bell:** saves and allows travel; it heals nothing. The **tea** in the Office camp beside it heals, refills and brings beaten enemies back once Kit has gone 54 m away.
- **The current** (`scripts/current.gd`): threads of water always drift a little way along the route ahead of Kit. They run strong for 7 s after the hand bell, and by themselves after 20 s without progress. Hidden in fights.
- **Hand bell (G):** every 3 s. The next rope post on `World.route()` answers: sound from its direction after 1.15 s, kelp leans that way, the post glints. "Say where bells answer" in the pause menu adds words.
- **Mister Lowe's coat:** the first sailor wears it. Told first to Mister Lowe or to Constance, the letter in the pocket goes to that one, and both and Pim have new lines (Constance also a second chair).

**Hanging wrecks.** A spiral up through hanging ships. Decks below catch most falls.
1. Dorrit's Hook is in the lowest ship. The first hook point is 6 m away over a safe deck.
2. Three hook points in a chain, 8, 9 and 10 m apart.
3. First Kiterays on a wide deck.
4. Middle station, with a dropped rope as a shortcut to the base.
5. Wall runs of 6 m and then 8 m along two hulls, over a net.
6. Bilge Urchins cover a hook crossing; then the captain's cabin and the view from the top deck.
- *Secrets:* a shard after a 10 m wall run; a letter in a hull below the route; the Grey Glove in the cabin.

*Built (`scripts/wrecks.gd`), up to 32 m high.* Differences from the list above: the last fight is split over the third ship, the ship below the last rings and the top ship; the shard, the 10 m wall run and tilting a wreck are not built. The way: Dorrit's hook in the mast of the lowest ship, one ring to its cabin, three rings to the second ship (camp, bell, a reel that lets down three rings as a shortcut), two wall runs, two rings to the top ship, and the cabin's roof with the view of Dunmarrow Light. Letters: kettle, bookmark, crow's nest; glove and Dorrit's log in the cabin. Taking the hook plays a short scene; then the ring to use shines and the first five throws are prompted. Ringing Dorrit's bell lights the rings on the way. Two hanging stages with lanterns break up the chain of rings. The rope stays with Kit everywhere from then on. A collider in the group `wallrun` can be run along.

![The hanging wrecks](pictures/hanging-wrecks.png)

**Tide shrine.** The entrance has one Doorman alone, so flanking is learned safely. Then the three rooms, with a fight between rooms 2 and 3. The sluice gate opens the lighthouse road and a shortcut to the entrance.
- *Secrets:* a shard behind room 2, needing a third rewind; a letter reached by hook above the wall of names.

**Lighthouse approach.** The beam sweeps the trench every 10 s. It does no damage here, but halves Kit's speed for 2.0 and draws nearby enemies. Rocks give cover at most 9 m apart, which is 1.6 s at the slowest speed. Four fights: Oilskins; Doormen with Bilge Urchins behind; Kiterays over a hook crossing; all four types. Two lens puzzles sit between them. A calm stretch and the station come before the crater.
- *Secrets:* a letter in the Office camp; a Glint Vial behind the second lens puzzle.

## 10. Items, stations, death and saving

### Items

| Item | Use | Amount |
|---|---|---|
| Dorrit's Hook | Unlocks the hook, hook points and hook cards | 1, wrecks |
| The Slow Watch | Shows rewind charges on the HUD | 1, from Osk |
| Sluice Key | Unlocks shrine room 3 | 1, dropped after the fight before room 3 |
| Half Ticket 4471 | Story; owned from the start | 1 |
| Kelp Broth | Heals 40, key 1 | 3 portions, refilled at stations |
| Glint Vial | Restores one rewind charge, key 2 | Carry 3; 1 as a secret, others in crates |
| Bell Shard | 3 shards, taken to Constance, add one broth portion | 3 |
| Caught Letter | Trade one to Hesper to redraw the next card offer once | 5 |
| Grey Glove | Story secret | 1 |

There is no money. Trades use found items.

### Rest stations

The village station is **Constance's bell**. Out in the field Kit uses **line bells**: small ship's bells hung from posts along Dorrit's yellow rope. Kit rings one, and far off Constance's bell answers. *This is an addition that `lore.md` needs.*

In the muster basin the bell only calls the next watch. It heals nothing; a won fight gives back one broth.

Resting restores health, broth and charges, brings back defeated enemies (not the boss, nor enemies inside shrine puzzle rooms), and saves. Invisible checkpoints before hard jumps store only a respawn position.

- **Falling:** what counts is falling more than 5 m below the last safe footing to a place that is not meant to be dropped to. There are 0.8 s to take it back with R. After that Kit is back on the last safe footing, facing the way on, minus 15 health, and a line says so. A fall never kills; health stops at 1. A safe footing is level, still, dry, 0.9 m from any edge, with no attacker within 5 m.
- **Death:** return to the last station with full health. Glint, cards, items, opened gates and solved puzzles are all kept.

### Save format

One autosave at `user://save.json`, written at stations, on level-up, when an item is collected and when a gate opens.

| Field | Type | Content |
|---|---|---|
| `version` | int | 1 |
| `station` | string | id of last station |
| `level`, `glint` | int | |
| `cards` | dictionary | card id to number of copies |
| `offer` | list | three card ids if a choice is waiting |
| `items` | dictionary | item id to count |
| `flags` | list | opened gates, secrets, solved puzzles, dialogue |
| `glint_paid` | list | ids of enemies that have given glint |
| `play_time` | float | seconds |

Write to a temporary file, keep the old save as `.bak`, then rename. If the main file cannot be read, load `.bak`. Convert numbers with `int()` after loading, because Godot's JSON returns floats. Mouse speed, mouse steering, bell captions and sound are kept in `user://settings.cfg`. On the web, `user://` is kept in the browser's IndexedDB and is lost in private windows, so warn the player if `OS.is_userfs_persistent()` is false.

## 11. Animations

**E** is essential, **O** is optional. Clips play in place and code does the movement. Idle, run, sprint, jump, fall, landings, roll, blows, being hurt and dying come from recorded people (Quaternius' CC0 animation libraries, fitted to Kit by `art/library.py` and `art/motion.py`); the rest are ours. `art/check_motion.py` checks feet, arms and timing. Looping clips have names ending in `-loop`, so Godot imports them as loops.

### Hero

| Group | Clips |
|---|---|
| Ground | `idle-loop` E, `run-loop` E, `strafe_l-loop` E, `strafe_r-loop` E, `back-loop` E, `run_stop` O, `turn` O |
| Jump | `jump_start` E, `rise-loop` E, `apex` E, `fall-loop` E, `land_soft` E, `land_run` E, `land_hard` O |
| Movement | `dash` E, `ledge_hang-loop` E, `ledge_climb` E, `air_jump` E, `hook_throw` E, `hook_pull-loop` E |
| M2 movement | `wallrun_l-loop` E, `wallrun_r-loop` E, `wall_jump` O (use `air_jump`) |
| Combat | `light1` E, `light2` E, `light3` E, `heavy` E, `air_attack` E, `parry` E, `parry_success` O, `hurt` E, `die` E |
| Other | `drink` E, `use` E, `rest` O, `talk` O, `card` O |

### A full jump

| Clip | Length | When it plays |
|---|---|---|
| `jump_start` | 0.10 | From the tick the jump fires. **The body leaves the ground at once**; the crouch is only visual, so input never feels late |
| `rise-loop` | until 3 m/s | Legs tucked, arms low |
| `apex` | 0.18 | Vertical speed between 3 and -3 m/s; blends rise into fall |
| `fall-loop` | until landing | Hands below the shoulders, knees bent; restless in a long fall. Near the ground the legs reach for it |
| `land_soft` | 0.20 | Landing without movement input; any input cancels it |
| `land_run` | 0.15 | Landing while moving; keeps full speed and joins `run-loop` |
| `land_hard` | 0.35 | Falls over 6 m; visual only |

Cross-fades are 0.06-0.10. A landing squash of 8% and a dust puff are done in code.

### Enemies

| Unit | Essential | Optional |
|---|---|---|
| Oilskin | idle, walk, windup, swing, hurt, stagger, die | crabs scattering |
| Doorman | idle, walk, windup, slam, guard hit, stagger, die | door breaking apart |
| Bilge Urchin | idle, swell, fire, hurt, die | look around |
| Kiteray | fly, fold, dive, grounded, hurt, die | recover flap |
| Lampback | idle, walk, slam, stuck, sweep, charge, leg break, kneel, thrash, limb out and in, escape | eye reactions |

The earlier `climb` prototype already has a hero with similar clips (`run`, `strafe_l`, `jump`, `fall`, `land`, `dodge`, `swing1-3`, `hurt`, `die`). The script that builds them, `art/concept/build_characters.py`, is a useful starting point.

## 12. Technical structure

| File | Purpose |
|---|---|
| `project.godot` | Compatibility renderer, 60 Hz physics, physics interpolation, input map |
| `scripts/game.gd` (autoload) | Progress, glint and levels, save and load |
| `scripts/sound.gd` (autoload) | Sounds and music |
| `scripts/player.gd` | Kit: running, jumping, rolling, stamina, being hurt; hands over to the abilities |
| `scripts/kit/*.gd` | One file per ability: `ledge`, `hook`, `swim`, `sword` (all numbers of the blows), `rewind` |
| `scripts/film.gd`, `scripts/opening.gd`, `scripts/gifts.gd` | Scenes: the base, the opening, and how Kit gets the sword, the rewind and the hook. All can be skipped and still give the ability (`Game.owns`) |
| `scripts/lesson.gd`, `scripts/net_float.gd` | One lesson at a time where it is first needed; Marrin's net float to practise on |
| `scripts/current.gd` | The water that shows the way |
| `scripts/adapt.gd` | Kit's habits and what enemies do about them |
| `scripts/body.gd`, `scripts/flesh.gd` | Playing and blending the clips; weight and ragdoll |
| `scripts/world.gd` | What every level offers: effects, sounds, spawning, targets, ground, sky, plants, bells and travel. Each place extends it |
| `scripts/arena.gd` (`main.tscn`), `scripts/longberth.gd` (`longberth.tscn`), `scripts/forest.gd` (`forest.tscn`), `scripts/wrecks.gd` (`wrecks.tscn`) | The places; listed in `Game.PLACES` |
| `scripts/wild.gd` | What the forest and the wrecks share: groups of enemies that wake when Kit is near, the way back after a death or a fall, bells, read lines |
| `scripts/kit/wall.gd` | Wall run and the leap off it |
| `scripts/start.gd` (`start.tscn`) | First scene: opens the place where the player last was |
| `scripts/villager.gd` | Somebody who lives in Longberth: clip, turning, looking at Kit, lines |
| `scripts/shape.gd` | Posts, barrels, cloth and ropes joined into one mesh |
| `scenes/camera.tscn`, `scripts/camera.gd` | Orbit, collision, lock-on, shake |
| `scripts/weapon_data.gd`, `data/cutlass.tres` | Weapon resource and the starting weapon |
| `scripts/cards.gd` | The cards as a table, and a function returning each final value |
| `scripts/enemy.gd` | Number tables of all enemies, shared states, health, stagger, glint |
| `scripts/enemies/*.gd` | Four enemies; each script holds only its differences. `walker.gd` is shared by all on two legs. A new enemy: a row in `KIND`, a model, a file here |
| `scenes/spine.tscn`, `scripts/spine.gd` | Projectile |
| `scenes/lampback.tscn`, `scripts/lampback.gd` (M2) | Boss phases and parts |
| `scripts/mover.gd`, `lift.gd`, `bridge.gd` | Platform, kelp lift, breaking bridge: each driven by its own clock, so the rewind works on them (group "mover") |
| `scripts/kit/call.gd` | The hand bell |
| `scripts/basin.gd`, `lens.gd`, `gate.gd`, `beam.gd` (M2) | Puzzle pieces and the sweeping beam |
| `scripts/station.gd`, `pickup.gd`, `checkpoint.gd` | Rest, collect, respawn |
| `scripts/dialogue.gd`, `data/dialogue.json` (M2) | Shows lines from `lore.md` |
| `scenes/hud.tscn`, `card_pick.tscn`, `menu.tscn`, one script each | Interface |
| later: `forest`, `wrecks`, `shrine`, `approach`, `crater` | Levels, each a script that extends `World` |
| `tests/run.gd`, `run.sh` | Headless checks in groups: `tests/run.sh [group ...]` |
| `tests/adapt.gd` | Scripted players against the adaptive enemies |
| `tests/shots.gd` | Pictures and frame rates |
| `tests/perf.gd` | What a tick costs |
| `tests/reel.gd`, `reel.sh` | A scripted player films movement, fights and the climb |

Moving platforms are `AnimatableBody3D`. `CharacterBody3D` already carries the hero on them, so their speed must not be added again. Only one area is loaded at a time.

### Performance budgets

These are targets. Measured on 2026-12-24 with a GTX 1650, 1600 x 900: Longberth 109 frames a second, forest 64 to 160, wrecks 77 to 136 (91 with 14 enemies), muster basin 74 to 100. Triangles are over the target in all places but the frame rate holds.

- **Physics runs on Jolt** (`project.godot`). With Godot's older engine the ships' many-cornered hulls cost 26 ms a tick with eight enemies, and the frame rate fell to 4.
- An enemy fighting costs about 0.5 ms a tick. Unaware ones more than 25 m off move their limbs every other tick (`Enemy.FAR`).
- `tests/perf.tscn -- <place> <enemies>` prints what a tick costs and which part of it; `tests/shots.gd` has the frame rates (`villagefps`, `forestfps`, `wrecksfps`, `basinfps`).

| Item | PC and web | Android phone |
|---|---|---|
| Frame rate | 60 | 60, minimum 30 |
| Visible triangles | 200,000 | 100,000 |
| Draw calls | 250 | 120 |
| Hero / enemy / boss triangles | 60,000 / 2,500 / 15,000 | hero 15,000 (a lighter copy, still to be made), others the same |
| Active enemies | 8 | 6 |
| Directional light | 1 with shadows | 1 without shadows |
| Other lights in view | 4, no shadows | 2, no shadows |
| Texture memory | 128 MB | 64 MB |
| Web download | 60 MB | - |

- The Compatibility renderer adds drawing passes for shadowed lights beyond the first directional one, so only the sun casts shadows. Other glow uses bright materials.
- Use one 256 x 256 palette texture and about 5 materials: solid, glowing, water, kelp and see-through.
- Draw repeated kelp and coral with `MultiMeshInstance3D`. Fog hides the far end of each area.
- Export for the web without threads first. That works on ordinary HTTPS hosting, but Godot warns of more performance and audio problems, so test sound early.

## 13. Milestones

### M1: movement and combat arena

- [ ] Run, jump, coyote time, buffer. *Verify: headless test measures 2.2 m height and 4.66 m gap, within 5%.*
- [ ] Dash and ledge grab. *Verify: 9.0 m gap between flat pads (no grabbable edges) and 4.2 m ledge succeed; 9.6 m and 4.6 m fail.*
- [ ] Hook, for testing. *Verify: reaches a point at 13.5 m, ignores one at 14.5 m, and a chain of three works.*
- [ ] Camera with collision and lock-on. *Verify: walk the arena edge and a narrow corridor; the view never passes through a wall.*
- [ ] Rewind. *Verify: 20 rewinds each while running, falling, on a moving platform and after a killing blow; Kit is never stuck and the view never jumps.*
- [ ] Cutlass attacks, parry, hit-stop. *Verify: measured damage and timing match section 4.*
- [ ] Four enemies with simple models. *Verify: each can be beaten without being hit, using its listed counter.*
- [ ] Card choice with all fifteen cards. *Verify: test applies every cap and compares with section 7; without the hook, 1,000 offers contain no hook card.*
- [ ] Hero with all essential M1 clips. *Verify: record a jump and see rise, apex, fall and landing as separate poses.*
- [ ] Save and load. *Verify: round trip passes, and a damaged file falls back to `.bak`.*
- [ ] Runs in a browser. *Verify: export, play 5 minutes in Chrome and record the frame rate.*

### M2: complete biome 1

- [x] Wall run and wall jump. *`tests/run.sh wallrun wrecks`: 6 m level, 8 m with a 4.6 m rise.* The 10.0 m course is not built.
- [ ] Plain-block version of all six areas before final art. *Verify: play from start to boss and time each area against section 9.*
- [ ] Reach check. *Verify: list every required gap against section 2; repeat the route with 3 Borrowed Armour.*
- [ ] Hook gates. *Verify: try to skip them with one Barefoot on the Roofs.*
- [ ] Tide shrine. *Verify: solvable with the slowest build and basic rewind; not solvable by stairs or air jumps; never stuck at zero charges.*
- [ ] Kelp and lens puzzles. *Verify: each can be retried without reloading.*
- [ ] Beam and cover. *Verify: the slowest build crosses every stretch between two sweeps.*
- [ ] Lampback. *Verify: beaten with no cards, with the frail build and with the strongest attack build; the last takes at least 104 s.*
- [ ] Glint. *Verify: collecting everything gives 990 and level 7; resting and repeating fights gives none.*
- [ ] Items, stations, dialogue, opening and ending. *Verify: quit and reload at every station.*
- [ ] Final art and sound. *Verify: measure section 12 budgets in the busiest view of each area.*
- [ ] Outside playtest. *Verify: someone new finishes unaided; note every place they stop for over a minute.*

### Left out until later

- Biomes 2-5, other characters, and heavy, dual and long swords
- Touch controls, Android export and gamepad
- Swinging on a rope: the hook pulls in a straight line for now
- Sprint, swimming, crouch and stealth
- Weapon upgrades: cards are the only growth in strength, so Marrin has none to sell yet
- Rewinding enemies or chosen objects
- Map screen, difficulty settings and several save slots
- Giving cards back, which the story needs in biome 5. Storing copies by card already allows it

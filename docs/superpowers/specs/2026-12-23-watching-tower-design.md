# The Watching Tower: game concept and first version

Date: 2026-12-23
Status: first version built in `climb/`. See [how to play](../../../climb/README.md)
"The Watching Tower" is a working title. This is a new game, separate from Collapsing Tower.

![The tower from outside](../../../art/concept/tower-outside.png)

## 1. The game in one sentence

Climb a magic tower that watches how you solve each floor, then rebuilds itself around you.

| | |
|---|---|
| Genre | 3D exploration and puzzle adventure with some combat |
| View | Third person, so you see your character move. V switches to first person for close work |
| Players | Single-player |
| Platform | Windows PC first |
| Look | Chunky, low-detail shapes, dark stone, strong coloured light |
| Inspiration | The floor-by-floor tests of Tower of God and the mechanical puzzles of The House of Da Vinci. All names, characters and story are our own |

## 2. Core rules

### Three ways through every floor

| Way | Colour | What you do |
|---|---|---|
| **Mind** | Teal | Work out the mechanism |
| **Might** | Orange | Fight what guards the floor |
| **Heart** | Rose | Win over, help or trick someone |

Any of the three opens the way up. None is the "good" one, and you can switch halfway through.

### How the tower reacts
The tower counts which way you finish each floor. It then does two things:

1. **Normal floors mirror you.** Your most-used way becomes deeper and pays better. A thinker finds an extra layer in the mechanism, and a fighter meets a tougher enemy.
2. **Guardian floors challenge you.** The Guardian tests your least-used way. You can still win in your own style, but it is harder.

Ties go to the way used most recently for mirroring, and to the way used longest ago, or never, for the challenge. If two ways have never been used, the Guardian lets the player choose between them.

### The player can always see it
- A mark on the player's hand takes the colour of their strongest way.
- Doors, lights and banners on the next floor change colour to match.
- Characters mention what you actually did, such as "You broke the sentinel. We heard it from up here."
- Before a Guardian fight, scales show your balance openly.

### Magic
Finishing the first floor grants one gift, based on how you did it:
- **Sight** (Mind): see which parts of a room are connected.
- **Force** (Might): push and break heavy things.
- **Echo** (Heart): hear what happened in a place.

A gift makes its own way easier. No route ever requires one, so nobody gets stuck.

## 3. The first version: a hall and three floors

![Cutaway of the floors](../../../art/concept/tower-cutaway.png)

### Ground: the Threshold
![The Threshold](../../../art/concept/floor-0-threshold.png)

A safe hall with the Keeper, who explains the climb. Three doors show the three ways, and a brass dial records your choices. You return here between floors. Nothing here can hurt you.

### Floor 1: the Orrery
![The Orrery](../../../art/concept/floor-1-orrery.png)

A giant model of the planets powers the lift, and it has stopped. This floor teaches all three ways.
- **Mind:** turn the rings until the planets line up with clues around the room.
- **Might:** defeat the brass sentinel and use its core to power the lift.
- **Heart:** the caretaker stopped the machine on purpose. Find out why, and they will start it for you.

### Floor 2: the Sunken Library
![The Sunken Library](../../../art/concept/floor-2-sunken-library.png)

The stairs are under water. This is the first floor that mirrors you.
- **Mind:** use three wheels to move water between sections.
- **Might:** clear the ink beasts blocking the drain.
- **Heart:** return a lost book to the librarian's ghost, or persuade them you already have.

The way you used on Floor 1 gets one extra stage and a better reward here.

### Floor 3: the Guardian's Scales
![The Guardian's Scales](../../../art/concept/floor-3-guardian.png)

The Guardian weighs your climb. The heavy pan is the way you rely on, and the light one is the way you avoid. The trial offered is the light one:
- **Mind:** balance the scales using weights.
- **Might:** break the Guardian's guard.
- **Heart:** answer for a choice you made earlier.

Refuse, and you face your own way at a harder setting.

### Above
The upper floors are loose blocks that have not settled yet, because the tower builds them from what you do. In the first version, the Crown is the ending: the blocks settle in the colours of your climb.

## 4. Not in the first version

- More floors, weapons, levels or an inventory. Collectable cards were added at the user's request
- Voice acting and multiplayer
- AI-written rooms or conversations. Handmade rooms with simple rules are more reliable and easier to test
- Phones. The controls could suit touch later

## 5. How it would be built

Godot with C#, in its own project folder. As in Collapsing Tower, the rules are kept apart from the drawing so they can be tested quickly.

| Part | Job | Depends on |
|---|---|---|
| `Climb` | Remembers how each floor was finished; picks what to mirror and what to challenge | Nothing |
| `Puzzles`, `Foe`, `Talk`, `Story` | Puzzles, enemy decisions, conversations and writing | `Climb` |
| `SaveData` | Stores and loads the climb between floors | `Climb` |
| `Game`, `Hero`, `Room`, `Hud`, `Sound` | Player movement, rooms, menus, drawing, sound | The parts above |

**If a save file is damaged:** say so, keep the damaged file, and offer a new climb.

### Tests
- Each floor can be finished by each of the three ways, without any gift.
- Every puzzle has a solution from every position the player can reach.
- The mirror and challenge choices are right for every combination of earlier floors, including ties.
- Saving and loading gives back the same climb.

### The Blender models
`art/concept/build_tower.py` makes the concept tower. `art/concept/build_assets.py` turns it into the game's rooms, items and item cards. `art/concept/build_characters.py` makes the characters, their skeletons and animations. 1 unit equals 1 metre.

## 6. Build order and stop rules

The user asked for the whole version at once, so steps 1, 2, 3 and 5 were built together. Step 4, testing with people, has not been done.

| Step | Build | Continue if |
|---|---|---|
| 1 | Floor 1 with plain shapes, all three ways | Each way is enjoyable by itself |
| 2 | Floor 2, changing with the player's choice | Players notice the change without being told |
| 3 | The hall, the Guardian and saving | A full climb works from start to finish |
| 4 | Test with 10 people who aren't friends or family | At least 6 say, unprompted, that the tower reacted to them, and all three ways get used |
| 5 | Final art from the Blender models | |

The 6-in-10 threshold is a judgment call.

## 7. Main risks

| Risk | Response |
|---|---|
| Three ways per floor means three times the work | Keep floors small. All three ways share one room. Prove Floor 1 first |
| Combat feels weak beside the puzzles | One enemy type per floor. If step 1 shows it is poor, make Might about breaking and forcing things, not fighting |
| Players never notice the tower adapting | Colour, dialogue and the scales all show it. Checked in step 2 |
| The challenge feels like punishment | It is announced, and the player's own way always stays open |
| Too close to Tower of God | Use only the general idea of a tower with tests |

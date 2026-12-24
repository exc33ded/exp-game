# The Watching Tower

A third-person climb through a magic tower that remembers how you play and changes to match.

![Title screen](../docs/screenshots/watching-tower-title.png)

## Play

Double-click `play.cmd`. It builds the game and starts it. You need the .NET 10 SDK and Godot 4.8 (.NET version) installed with winget.

A full climb is an entrance, a hall, three floors and the Crown at the top.

## Controls

| Key | Action |
|---|---|
| W A S D, mouse | Move and look |
| X | Switch between walking and jogging |
| Hold Shift | Run |
| Tap Shift | Dodge |
| Space / Ctrl | Jump / crouch |
| E | Use, talk, pick up |
| Left click | Strike. Every third blow is heavy |
| Right click | Ward. Raise it just before a blow to stagger the enemy |
| Q | Use your gift |
| F | Drink an ember draught to heal |
| V | Switch between third and first person |
| Tab / Esc | Cards / pause |

## Three ways up

Every floor opens in any of three ways, and you can switch partway through.

| Floor | Mind | Might | Heart |
|---|---|---|---|
| 1. The Orrery | Turn the wheels until each planet stands over the number of stars on its wall chart | Wake and beat the sentinel, then set its core in the machine | Talk to Wren, then search the room |
| 2. The Sunken Library | Pour water between the glasses until it meets the glowing rings | Clear the ink beasts | Find Isaura's book, or bluff |
| 3. The Guardian's Scales | Level the scales with the weights | Break the Weigher's guard | Answer truthfully about your climb |

**How it reacts:** the way you finish Floor 1 becomes harder on Floor 2 and gives a better reward. On Floor 3 the Weigher tests the way you have avoided. You can refuse and use your own way, but it is harder. The hall, your mark, what people say and the ending change too.

There are 17 cards to find. You keep them between climbs, and no single climb finds them all.

Progress saves when you change rooms, finish a floor or pick something up. If you leave partway through a floor, you restart it from the hall.

## Tests

```
dotnet run --project climb-tests
climb-tests/playtest.sh
```

The first checks the rules. The second (Git Bash) plays seven full climbs with real key and mouse events and takes about a minute.

## Where things are

| Path | What |
|---|---|
| `core/` | Rules, puzzles, enemies' decisions and all the writing. No Godot code |
| `*.cs` | Player, rooms, menus and sound |
| `models/`, `cards/` | Made in Blender. `art/concept/build_characters.py` makes the characters, `build_assets.py` the rooms and items |

## Animations

![Run, jump, fall, backward, sidestep, strikes, ward and crouch](../docs/screenshots/watching-tower-moves.png)

Each one is a named clip in `art/concept/build_characters.py`. `Hero.Animate` picks the movement clip and `HeroBody.cs` layers actions on top, so the climber can strike while running.

| When | Clip |
|---|---|
| Standing, walking, jogging, running | `idle`, `walk`, `jog`, `run` |
| Going backward, slow or fast | `backwalk`, `back` |
| Sidestepping | `strafe_l`, `strafe_r` |
| Jumping | `jump`, then `fall`, then `land` |
| Crouching, still or moving | `crouch`, `sneak` |
| Dodging | `dodge` |
| Fighting | `swing1`, `swing2`, `swing3`, `ward`, `hurt`, `die` |
| Using, drinking, using a gift | `use`, `drink`, `cast` |

People have `idle` and `talk`. Enemies have `idle`, `walk`, `sleep`, `wind`, `hit`, `slamwind`, `slam`, `stagger` and `die`.

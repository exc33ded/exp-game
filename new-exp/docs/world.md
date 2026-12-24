# World plan: Longberth, biome 1 and finding the way

Status: agreed on 2026-12-23. **Built: Longberth, version A**, the **forest edge** (`scripts/forest.gd`), the **hanging wrecks** (`scripts/wrecks.gd`) and travel between bells. Behind the hanging wrecks lies the muster basin (`scripts/arena.gd`), a drowned harbour with the fighting ring, until the tide shrine exists. The rest is a plan. `lore.md` owns names, `systems.md` owns numbers.

## Shape: large connected zones, not one seamless world

One zone per biome, loaded whole, joined by short passages that hide the loading. Biome 1 is 384 x 384 m: 59 s to cross at a run, about 48 s with sprints. Something worth a look every 40 to 60 m. A seamless world would add streaming, saving and testing work without adding anything to do.

The first stretch, up to the hook, is guided. After it, side pockets around the wrecks open; shrine, lighthouse road and boss stay in order.

## Finding the way: "ring, and the line answers"

- G (built, `scripts/kit/call.gd`): Kit rings a hand bell. The next bell on the route answers from its true direction, the kelp bends that way for 3 s, and the next yellow rope post glints. No arrow, no minimap.
- The current (built, `scripts/current.gd`): threads of water drift along the way ahead of Kit, stronger after the bell and when Kit gets nowhere for 20 s.
- The answer follows the rope posts (a small hand-placed graph), so it never points through a cliff.
- The Held Sea stands on one side only: facing it is onward, behind is home. The hanging wrecks are the landmark in the middle.
- Secrets within 40 m chime faintly. A caption ("Bell: ahead, left") can be switched on.
- Travel between bells already rung (built, T at a bell goes to the next one; no chart yet), chosen on Osk's paper chart at a bell.

**Edges.** Towards the wave Kit slows over the last 24 m, then a free rewind pulls them back. Elsewhere coral cliffs of 8 m or more without ledges. Invisible walls only behind those.

**Gates.** Hook: upper wrecks and the shrine's third room. Sluice gate: the lighthouse road. Lampback: the next biome. Difficulty is fixed per area.

## Longberth: three decks inside the *Patient Margaret*, 48 x 21 m

Built in `scripts/longberth.gd`: the hull, decks and furniture come from code, the hull houses, the outer wreck and the people from the free packs. The way out takes 14 s without stopping. The lighthouse is not shown: in the story it has just walked off, and Hesper points at the gap. A new game opens with a film of about a minute and has no sword: ropes close the breach until Marrin has given Kit the sword and broth. Beside her fire hangs a net float that teaches blows, roll and parry without hurting. Not built: Bell Shards, Caught Letters, weapon upgrades, versions B-D, evening light.

| Spot | Who | For |
|---|---|---|
| Bowsprit hammock (top) | Kit | Start; view over the village |
| Bell deck (top) | Constance | Rest, save, Bell Shards |
| Lamp-reader's cabin (top) | Hesper | Caught Letters; telescope at the next goal |
| Market deck (middle) | Osk, 4-6 villagers | News; the sign-out book |
| Marrin's fire (middle) | Marrin | The sword, broth, the practice float, story |
| Dorrit's berth (middle) | empty | Her things and the yellow rope |
| Pim's loft (up the crates) | Pim | Jump practice |
| Hull breach (bottom) | - | Way out; frames the wave |

Four fixed versions of the village, chosen by one number from the saved story: A start (one drip, full market), B hook found (buckets out), C shrine solved (stalls packed), D Lampback beaten (the wave hangs lower). People stand in one place per version; no daily schedules. Two lights, day and evening, switched by resting. The drip replaces weather.

## Events in biome 1

| # | Event | Uses | Cost |
|---|---|---|---|
| 1 (built) | The first Oilskin wears a neighbour's coat; a villager knows it | fight, dialogue | S |
| 2 | A crate tied to a kelp stalk: cut it and ride up | kelp lift | S |
| 3 (built) | A bridge gives way and teaches the rewind | rewind | S |
| 4 (built) | Ring a line bell, Constance answers | rest, direction | S |
| 5 | A Doorman guards an empty doorway and minds only those who come near | guard, special | S |
| 6 | Kiterays circle a mast; their lines mark a hook route | hook | M |
| 7 | A gull hangs still where the beam passed | beam | S |
| 8 (built) | A tidy camp of the Office, tea still warm | letter | S |
| 9 | Cutting two stalks tilts a hanging wreck: a shortcut | kelp lift | L |
| 10 | The wave slips after the boss; everything flies overhead | set piece | M |

First 1-5, 7, 8; 9 last. New events pay no glint, because the glint total is fixed.

Plants, rocks, corals and wreck ribs come from our own kit, `game/models/nature.glb` (`art/build_nature.py`; what it is modelled on: `art/reference.md`).

## Free models to build it from (all CC0 on the page linked, read 2026-12-23; what is used is in `game/models/LICENCES.md`)

| For | Pack | To change |
|---|---|---|
| Hull, hull houses, docks, wrecks | [Pirate Kit, Quaternius](https://quaternius.com/packs/piratekit.html) | grey-teal wood, no red stripes, tilt, breaches |
| Stairs, balconies, walls | [Medieval Village MegaKit, Quaternius](https://quaternius.itch.io/medieval-village-megakit) | driftwood tint, few roofs |
| Stalls, barrels, ropes, lanterns | [Fantasy Props MegaKit, Quaternius](https://quaternius.itch.io/fantasy-props-megakit) | teal and coral cloth, salt |
| Shrine | [Modular Ruins, Quaternius](https://quaternius.com/packs/ultimatemodularruins.html) (no glTF; convert) | no ivy, tide line, brass pipes |
| Lighthouse far away | [Light House, MaverickFX](https://poly.pizza/m/KRebJXIRb8) | no stripes, cracks, crust |
| Rocks, sea grass | [Stylized Nature MegaKit, Quaternius](https://quaternius.itch.io/stylized-nature-megakit) | recolour, no leafy trees |
| Villagers | [Base Characters](https://quaternius.itch.io/universal-base-characters), [Outfits](https://quaternius.itch.io/modular-character-outfits-fantasy), [Animations](https://quaternius.itch.io/universal-animation-library), Quaternius | muted dyes, 3-5k triangles; check which clips are free |

To make ourselves: tall kelp, corals and barnacles, the walkable hull inside, basins and sluice gate, the wall of names, Lampback's lighthouse shell, Pim.

Eleven full ships would be 227,000 triangles, more than the whole budget: 2-3 close ones, reduced copies for the rest.

## Build order

1. One hull house, one villager and the lighthouse next to Kit in the teal light. *Check: scale and style fit.*
2. Grey-box zone (`scripts/zone.gd`, extends `World`) with the wave on one side, wrecks and cliffs. *Check: crossing takes 59 s, +-5%.*
3. Ring and answer (`scripts/kit/call.gd`). *Check: right direction from 20 random spots.*
4. Edges. *Check: 50 attempts a side, no escape, Kit never stuck.*
5. ~~Longberth version A~~ built. *Check still open: a new player finds the way out unaided.*
6. Save, bells, travel, gates; then art and frame rate per 64 m chunk. Streaming only if the frame rate demands it.

## Open choices

- Time in the village before the first way out: about 2.5 minutes here, 8 in `systems.md`.

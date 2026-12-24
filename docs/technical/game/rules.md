---
covers: [game/core/*.cs, tests/*.cs]
---
# Game rules

Plain C# with no Godot code, so everything here is tested from the command line.

- **`FloorGrid`**: one 30 x 30 floor. `Smash` cracks tiles, and `Update` drops them after `CrackDelay`, along with every tile no longer joined to a pillar. Tiles join by their sides, not corners.
- **`CrowdSim`**: all enemies, stored in arrays. Enemies walk straight at the player when no hole is in the way, and otherwise follow one shared direction map around it. Falling enemies die on landing and crush those underneath.
- **`Player`**: run, jump, dash, smash and slam. A slam is a smash pressed in the air, and it shoves enemies away on landing.
- **`Run`**: one attempt with three floors, falling slabs, the 90-second pillar timer, and the ending. Only the floor the player is on advances.

`tests/Program.cs` runs every public static method, without parameters, in classes whose names end in `Tests`.

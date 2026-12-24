---
covers: [game/Main.cs, game/Feedback.cs, game/main.tscn, game/project.godot, game/CollapsingTower.csproj, game/NuGet.config]
---
# Godot view

`game/Main.cs` reads the current `Run`, draws it, and passes input to it. It holds no game rules.

- **Drawing:** tiles share one MultiMesh and enemies share another. Both lists are refilled every frame, leaving out floors above the player.
- **Effects:** `game/Feedback.cs` watches the run and adds slow motion, camera shake and lift, sounds made in code, and the on-screen text. Its tuning values are at the top of the file.
- **Speed test:** starting with `-- --bench` puts 2,000 enemies on each floor, runs for about 23 seconds, prints frame times and quits. It passes when the slowest 1% of frames stay within 16.7 ms.
- **Packages:** `game/NuGet.config` points this project at nuget.org, so it builds even when the PC has no package source set up.

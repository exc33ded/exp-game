# Architecture

## Overview
A single-player Godot game split in two: plain C# rules, and a thin Godot layer that draws them. There is no server, database or network.

## Diagram
```mermaid
flowchart LR
    input[Keyboard and mouse] --> view[Godot view]
    view -->|input each frame| rules[Game rules]
    rules -->|positions and state| view
    view --> screen[Screen]
    tests[Command-line tests] --> rules
```

## Parts
- **Game rules** own all state: floors, crowd, player and the current attempt. See [rules](technical/game/rules.md).
- **Godot view** owns the window, camera, drawing, effects and sound. See [view](technical/game/view.md).

## How a smash flows
1. The view notes the click and passes it to the rules with the next step.
2. The rules crack the tiles in front of the player. Shortly after, those tiles and any cut-off section fall.
3. Enemies on them fall too, and landings crush those below.
4. The view draws the new positions.

## Design decisions
- **Rules without Godot code:** they can be tested in seconds, and would survive a change of engine.
- **Enemies as array entries, not engine objects:** this is what allows thousands at once. The cost is that Godot's built-in physics can't be used on them.
- **A grid of tiles, not free-form destruction:** collapses are cheap and predictable, but the floor always breaks in squares.

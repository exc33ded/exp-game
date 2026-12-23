# Collapsing Tower Prototype Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a private three-floor prototype that shows whether cutting the floor out from under a horde is fun.

**Architecture:** All game rules are plain C# in `game/core`, with no Godot code, so they can be tested from the command line. A thin Godot layer (`Main.cs`, `Feedback.cs`) reads that state to draw it and never changes the rules. Enemies and tiles are drawn with two MultiMeshes.

**Tech Stack:** Godot 4.8 (.NET edition), C#, .NET 10 SDK. No other packages.

**Design:** `docs/superpowers/specs/2026-12-23-collapsing-tower-design.md`

## What has already been checked

- The code in Tasks 2 to 5 was compiled and all 23 tests passed on 2026-12-23. This used the older .NET Framework compiler already on this PC, so .NET 10 is the first thing to confirm.
- On that older runtime, moving 2,000 bunched-up enemies took about 3.4 ms per frame, out of 16.7 ms available at 60 FPS. This excludes drawing.
- The code in Tasks 6 and 7 was only compiled against stand-ins for Godot's types. **It has never run in Godot**, so expect small fixes there.

## Files

| File | Job |
|---|---|
| `game/core/FloorGrid.cs` | Tiles, cracks, and slabs cut off from pillars |
| `game/core/CrowdSim.cs` | All enemies: chasing, falling, crushing |
| `game/core/Player.cs` | Movement, smash, slam, health |
| `game/core/Run.cs` | One attempt: floors, falling slabs, timer, win and loss |
| `game/Main.cs` | Drawing, camera, input, speed test |
| `game/Feedback.cs` | Slow-down, shake, sound, text |
| `tests/*.cs` | Tests for `game/core`, with a tiny built-in runner |

Commit messages carry no AI attribution lines.

---

### Task 1: Tools and empty project

**Files:**
- Create: `.gitignore`, `game/project.godot`, `game/CollapsingTower.csproj`, `game/main.tscn`, `tests/Tests.csproj`, `tests/Program.cs`

- [ ] **Step 1: Install the .NET 10 SDK and Godot** (the owner runs these in their own terminal)

```powershell
winget install --id Microsoft.DotNet.SDK.10 --exact
```
```powershell
winget install --id GodotEngine.GodotEngine.Mono --exact
```

- [ ] **Step 2: Check both in a new terminal**

```powershell
dotnet --list-sdks
```
Expected: a line starting with `10.`

```powershell
Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot*console.exe" | Select-Object -ExpandProperty FullName
```
Expected: one path. Later commands call it `$godot`, so set it in each new terminal:

```powershell
$godot = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot*console.exe" | Select-Object -First 1).FullName
```

- [ ] **Step 3: Create the project files**

`.gitignore`
```text
.godot/
bin/
obj/
build/
```

`game/project.godot`
```ini
config_version=5

[application]

config/name="Collapsing Tower"
run/main_scene="res://main.tscn"
config/features=PackedStringArray("4.8", "C#", "Forward Plus")

[display]

window/size/viewport_width=1920
window/size/viewport_height=1080

[dotnet]

project/assembly_name="CollapsingTower"
```

`game/CollapsingTower.csproj`
```xml
<Project Sdk="Godot.NET.Sdk/4.8.0">
  <PropertyGroup>
    <TargetFramework>net10.0</TargetFramework>
    <EnableDynamicLoading>true</EnableDynamicLoading>
  </PropertyGroup>
</Project>
```

`game/main.tscn`
```text
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://Main.cs" id="1"]

[node name="Main" type="Node3D"]
script = ExtResource("1")
```

`tests/Tests.csproj`
```xml
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <OutputType>Exe</OutputType>
    <TargetFramework>net10.0</TargetFramework>
    <Optimize>true</Optimize>
  </PropertyGroup>
  <ItemGroup>
    <Compile Include="../game/core/*.cs" LinkBase="core" />
  </ItemGroup>
</Project>
```

`tests/Program.cs`
```csharp
using System;
using System.Linq;
using System.Reflection;

// Runs every public static method in every class whose name ends in "Tests".
static class Program
{
    static int Main()
    {
        int failed = 0;
        var tests = Assembly.GetExecutingAssembly().GetTypes()
            .Where(t => t.Name.EndsWith("Tests"))
            .SelectMany(t => t.GetMethods(BindingFlags.Public | BindingFlags.Static | BindingFlags.DeclaredOnly))
            .Where(m => m.GetParameters().Length == 0);
        foreach (var test in tests)
        {
            string name = test.DeclaringType.Name + "." + test.Name;
            try { test.Invoke(null, null); Console.WriteLine("PASS " + name); }
            catch (TargetInvocationException e) { failed++; Console.WriteLine("FAIL " + name + ": " + e.InnerException.Message); }
        }
        Console.WriteLine(failed == 0 ? "ALL PASSED" : failed + " FAILED");
        return failed == 0 ? 0 : 1;
    }
}

static class Check
{
    public static void That(bool ok, string message) { if (!ok) throw new Exception(message); }
    public static void Equal<T>(T expected, T actual, string what) =>
        That(Equals(expected, actual), what + ": expected " + expected + ", got " + actual);
}
```

- [ ] **Step 4: Run the empty test project**

Run: `dotnet run --project tests`
Expected: `ALL PASSED` with no tests listed.

- [ ] **Step 5: Start version control and commit**

```powershell
git init -b main
```
```powershell
git add .gitignore docs game tests
```
```powershell
git commit -m "chore: set up project and design docs"
```

---

### Task 2: Floor and slab collapse

The central rule: any tiles no longer joined to a pillar fall together. Tiles join by their sides, not their corners.

**Files:**
- Create: `game/core/FloorGrid.cs`
- Test: `tests/FloorGridTests.cs`

- [ ] **Step 1: Write the failing tests** in `tests/FloorGridTests.cs`

```csharp
using System.Collections.Generic;
using CollapsingTower;

public static class FloorGridTests
{
    // Cracks one tile exactly: the radius is too small to reach a neighbour.
    public static void Break(FloorGrid g, int x, int z) =>
        g.Smash(FloorGrid.CentreX(z * FloorGrid.Size + x), FloorGrid.CentreZ(z * FloorGrid.Size + x), 0.1f);

    public static List<int> Settle(FloorGrid g)
    {
        var dropped = new List<int>();
        g.Update(FloorGrid.CrackDelay + 0.01f, dropped);
        return dropped;
    }

    public static void CrackedTileFallsOnlyAfterTheDelay()
    {
        var g = new FloorGrid();
        var dropped = new List<int>();
        Break(g, 15, 15);
        g.Update(0.3f, dropped);
        Check.Equal(0, dropped.Count, "dropped early");
        g.Update(0.31f, dropped);
        Check.Equal(1, dropped.Count, "dropped after the delay");
        Check.That(!g.IsSolid(15 * FloorGrid.Size + 15), "tile should be gone");
    }

    public static void CutOffCornerFallsAsOneSlab()
    {
        var g = new FloorGrid();
        for (int i = 0; i <= 4; i++) Break(g, 4, i);
        for (int i = 0; i < 4; i++) Break(g, i, 4);
        Check.Equal(25, Settle(g).Count, "9 cut tiles plus the 16 inside");
    }

    public static void SectionStillJoinedStaysUp()
    {
        var g = new FloorGrid();
        for (int i = 0; i <= 4; i++) Break(g, 4, i);
        for (int i = 1; i < 4; i++) Break(g, i, 4); // leaves (0,4) as a bridge
        Check.Equal(8, Settle(g).Count, "only the cut tiles");
        Check.That(g.IsSolid(0), "corner should hang on");
    }

    public static void SmashingTheSameTileTwiceDoesNothingExtra()
    {
        var g = new FloorGrid();
        Check.Equal(1, g.Smash(31, 31, 0.1f), "first smash");
        Check.Equal(0, g.Smash(31, 31, 0.1f), "second smash");
        Check.Equal(1, Settle(g).Count, "dropped");
        Check.Equal(0, g.Smash(31, 31, 0.1f), "smash on a hole");
    }

    public static void PillarsCannotBeSmashed()
    {
        var g = new FloorGrid();
        g.Smash(FloorGrid.Width / 2, FloorGrid.Width / 2, 100);
        Check.Equal(FloorGrid.TileCount - 16, Settle(g).Count, "everything but four 2x2 pillars");
    }

    public static void FailingPillarsDropsTheWholeFloor()
    {
        var g = new FloorGrid();
        g.FailPillars();
        Check.Equal(FloorGrid.TileCount, Settle(g).Count, "dropped");
    }
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `dotnet run --project tests`
Expected: the build fails because `FloorGrid` does not exist.

- [ ] **Step 3: Write the code** in `game/core/FloorGrid.cs`

```csharp
using System;
using System.Collections.Generic;

namespace CollapsingTower;

/// One floor: solid tiles, cracks, and which tiles still hang from a pillar.
public sealed class FloorGrid
{
    public const int Size = 30;
    public const int TileCount = Size * Size;
    public const float TileSize = 2f;
    public const float Width = Size * TileSize;
    public const float FloorHeight = 12f;
    public const float CrackDelay = 0.6f;

    readonly bool[] solid = new bool[TileCount];
    readonly bool[] pillar = new bool[TileCount];
    readonly float[] crack = new float[TileCount]; // seconds left, 0 = not cracked
    readonly bool[] reached = new bool[TileCount];
    readonly int[] queue = new int[TileCount];
    bool pillarsFailed;

    /// Goes up whenever a tile disappears, so others know to recalculate.
    public int Version { get; private set; }

    public FloorGrid()
    {
        for (int i = 0; i < TileCount; i++) solid[i] = true;
        foreach (int px in new[] { 7, 21 })
            foreach (int pz in new[] { 7, 21 })
                for (int dx = 0; dx < 2; dx++)
                    for (int dz = 0; dz < 2; dz++)
                        pillar[(pz + dz) * Size + px + dx] = true;
    }

    public static float FloorY(int floor) => -floor * FloorHeight;
    public static float CentreX(int tile) => (tile % Size + 0.5f) * TileSize;
    public static float CentreZ(int tile) => (tile / Size + 0.5f) * TileSize;

    /// Tile under a point, or -1 when outside the floor.
    public static int TileAt(float x, float z)
    {
        if (x < 0 || z < 0 || x >= Width || z >= Width) return -1;
        return (int)(z / TileSize) * Size + (int)(x / TileSize);
    }

    public bool IsSolid(int tile) => tile >= 0 && solid[tile];
    public bool IsCracked(int tile) => crack[tile] > 0;
    public bool IsPillar(int tile) => pillar[tile];

    /// Cracks every normal tile whose centre is in range. Returns how many are newly cracked.
    public int Smash(float x, float z, float radius)
    {
        int count = 0;
        for (int i = 0; i < TileCount; i++)
        {
            if (!solid[i] || pillar[i] || crack[i] > 0) continue;
            float dx = CentreX(i) - x, dz = CentreZ(i) - z;
            if (dx * dx + dz * dz > radius * radius) continue;
            crack[i] = CrackDelay;
            count++;
        }
        return count;
    }

    /// The pillars give way. The next Update drops everything that is left.
    public void FailPillars()
    {
        Array.Clear(pillar, 0, TileCount);
        pillarsFailed = true;
    }

    /// Advances cracks and adds every tile that fell this step to `dropped`.
    public void Update(float dt, List<int> dropped)
    {
        bool changed = pillarsFailed;
        pillarsFailed = false;
        for (int i = 0; i < TileCount; i++)
        {
            if (crack[i] <= 0) continue;
            crack[i] -= dt;
            if (crack[i] > 0) continue;
            Remove(i, dropped);
            changed = true;
        }
        if (!changed) return;
        DropUnsupported(dropped);
        Version++;
    }

    void Remove(int tile, List<int> dropped)
    {
        solid[tile] = false;
        crack[tile] = 0;
        dropped.Add(tile);
    }

    void DropUnsupported(List<int> dropped)
    {
        Array.Clear(reached, 0, TileCount);
        int head = 0, tail = 0;
        for (int i = 0; i < TileCount; i++)
            if (pillar[i]) { reached[i] = true; queue[tail++] = i; }
        while (head < tail)
        {
            int t = queue[head++], x = t % Size;
            if (x > 0) Visit(t - 1, ref tail);
            if (x < Size - 1) Visit(t + 1, ref tail);
            if (t >= Size) Visit(t - Size, ref tail);
            if (t < TileCount - Size) Visit(t + Size, ref tail);
        }
        for (int i = 0; i < TileCount; i++)
            if (solid[i] && !reached[i]) Remove(i, dropped);
    }

    void Visit(int tile, ref int tail)
    {
        if (!solid[tile] || reached[tile]) return;
        reached[tile] = true;
        queue[tail++] = tile;
    }
}
```

- [ ] **Step 4: Run the tests**

Run: `dotnet run --project tests`
Expected: 6 `PASS` lines in total, then `ALL PASSED`.

- [ ] **Step 5: Commit**

```powershell
git add game/core tests
```
```powershell
git commit -m "feat: add FloorGrid"
```

---

### Task 3: The crowd

Enemies follow one shared direction map, spread apart, stop at edges, and fall when their tile goes.

**Files:**
- Create: `game/core/CrowdSim.cs`
- Test: `tests/CrowdSimTests.cs`

- [ ] **Step 1: Write the failing tests** in `tests/CrowdSimTests.cs`

```csharp
using System;
using System.Collections.Generic;
using System.Diagnostics;
using CollapsingTower;

public static class CrowdSimTests
{
    static FloorGrid[] TwoFloors() => new[] { new FloorGrid(), new FloorGrid() };

    static void Steps(CrowdSim c, int count, float px, float pz)
    {
        for (int i = 0; i < count; i++) c.Step(1 / 60f, 0, px, pz);
    }

    static void Hole(FloorGrid g, float x, float z, float radius)
    {
        g.Smash(x, z, radius);
        g.Update(1f, new List<int>());
    }

    public static void EnemyReachesThePlayer()
    {
        var c = new CrowdSim(TwoFloors(), 1);
        c.Spawn(0, 5, 5);
        Steps(c, 60 * 20, 50, 50);
        Check.That(c.AnyNear(0, 50, 50, 1), "enemy ended at " + c.X[0] + ", " + c.Z[0]);
    }

    public static void EnemyWalksAroundAHole()
    {
        var floors = TwoFloors();
        Hole(floors[0], 30, 30, 8);
        var c = new CrowdSim(floors, 1);
        c.Spawn(0, 15, 30);
        Steps(c, 60 * 20, 45, 30);
        Check.Equal(EnemyState.Walking, c.State[0], "state");
        Check.That(c.AnyNear(0, 45, 30, 1), "enemy ended at " + c.X[0] + ", " + c.Z[0]);
    }

    public static void OnlyEnemiesOnTheLostTileFall()
    {
        var floors = TwoFloors();
        var c = new CrowdSim(floors, 2);
        c.Spawn(0, 31, 31);
        c.Spawn(0, 35, 31);
        Hole(floors[0], 31, 31, 0.1f);
        c.Step(1 / 60f, 0, 35, 31);
        Check.Equal(EnemyState.Falling, c.State[0], "on the hole");
        Check.Equal(EnemyState.Walking, c.State[1], "beside the hole");
    }

    public static void LandingCrushesAndEachKillCountsOnce()
    {
        var floors = TwoFloors();
        var c = new CrowdSim(floors, 4);
        c.Spawn(0, 31, 31); c.Spawn(0, 31.3f, 31);  // both fall
        c.Spawn(1, 31, 31);                         // underneath
        c.Spawn(1, 40, 31);                         // well clear
        Hole(floors[0], 31, 31, 0.1f);
        Steps(c, 120, 50, 50);
        Check.Equal(3, c.Kills, "kills");
        Check.Equal(EnemyState.Walking, c.State[3], "bystander");
    }

    public static void ThroughTwoHolesIsStillOneKill()
    {
        var floors = TwoFloors();
        var c = new CrowdSim(floors, 1);
        c.Spawn(0, 31, 31);
        Hole(floors[0], 31, 31, 0.1f);
        Hole(floors[1], 31, 31, 0.1f);
        Steps(c, 240, 50, 50);
        Check.Equal(1, c.Kills, "kills");
    }

    public static void TwoThousandEnemiesAreCheap()
    {
        var c = new CrowdSim(TwoFloors(), 2000);
        var random = new Random(1);
        for (int i = 0; i < 2000; i++) c.Spawn(0, (float)random.NextDouble() * 60, (float)random.NextDouble() * 60);
        Steps(c, 300, 30, 30); // let them bunch up, the worst case
        var watch = Stopwatch.StartNew();
        for (int i = 0; i < 300; i++) c.Step(1 / 60f, 0, 30 + 10 * MathF.Sin(i / 30f), 30);
        double ms = watch.Elapsed.TotalMilliseconds / 300;
        Console.WriteLine("     crowd step: " + ms.ToString("0.00") + " ms");
        Check.That(ms < 5, "crowd step took " + ms + " ms, budget is 5");
    }
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `dotnet run --project tests`
Expected: the build fails because `CrowdSim` does not exist.

- [ ] **Step 3: Write the code** in `game/core/CrowdSim.cs`

```csharp
using System;

namespace CollapsingTower;

public enum EnemyState : byte { Dead, Walking, Falling }

/// Every enemy on every floor, stored in flat arrays.
public sealed class CrowdSim
{
    public const float Radius = 0.45f;
    public const float Speed = 4.5f;
    public const float Gravity = 25f;
    public const float CrushRadius = 0.9f;

    public readonly float[] X, Y, Z;
    public readonly int[] Floor;
    public readonly EnemyState[] State;
    public int Count { get; private set; }
    public int Kills { get; private set; }

    readonly float[] fallSpeed, pushX, pushZ, pace;
    readonly int[] next;          // linked list of enemies sharing a tile
    readonly int[] head;          // first enemy in each tile of each floor
    readonly int[] distance = new int[FloorGrid.TileCount];
    readonly int[] queue = new int[FloorGrid.TileCount];
    readonly float[] flowX = new float[FloorGrid.TileCount];
    readonly float[] flowZ = new float[FloorGrid.TileCount];
    readonly FloorGrid[] floors;
    int flowFloor = -1, flowTile = -1, flowVersion = -1;

    public CrowdSim(FloorGrid[] floors, int capacity)
    {
        this.floors = floors;
        X = new float[capacity]; Y = new float[capacity]; Z = new float[capacity];
        Floor = new int[capacity]; State = new EnemyState[capacity];
        fallSpeed = new float[capacity]; pace = new float[capacity];
        pushX = new float[capacity]; pushZ = new float[capacity];
        next = new int[capacity];
        head = new int[floors.Length * FloorGrid.TileCount];
    }

    public int Spawn(int floor, float x, float z)
    {
        int i = Count++;
        X[i] = x; Z[i] = z; Y[i] = FloorGrid.FloorY(floor);
        Floor[i] = floor;
        State[i] = EnemyState.Walking;
        pace[i] = 0.8f + 0.4f * ((i * 37) % 100) / 100f; // spread speeds so the crowd isn't uniform
        return i;
    }

    public void Step(float dt, int activeFloor, float playerX, float playerZ)
    {
        UpdateFlow(activeFloor, playerX, playerZ);
        FillTiles();
        for (int i = 0; i < Count; i++)
        {
            if (State[i] == EnemyState.Walking)
            {
                if (Floor[i] == activeFloor) Walk(i, dt, playerX, playerZ);
                if (!floors[Floor[i]].IsSolid(FloorGrid.TileAt(X[i], Z[i])))
                {
                    State[i] = EnemyState.Falling;
                    fallSpeed[i] = 0;
                }
            }
            else if (State[i] == EnemyState.Falling) Fall(i, dt);
        }
    }

    /// Kills everyone standing on one tile (a slab landed there).
    public void CrushTile(int floor, int tile)
    {
        for (int j = head[floor * FloorGrid.TileCount + tile]; j >= 0; j = next[j])
            if (State[j] == EnemyState.Walking) Kill(j);
    }

    /// Shoves enemies away from a point. A shove can send them over an edge.
    public void Push(int floor, float x, float z, float radius, float force)
    {
        for (int i = 0; i < Count; i++)
        {
            if (State[i] != EnemyState.Walking || Floor[i] != floor) continue;
            float dx = X[i] - x, dz = Z[i] - z;
            float d = MathF.Sqrt(dx * dx + dz * dz);
            if (d > radius || d < 0.001f) continue;
            pushX[i] = dx / d * force;
            pushZ[i] = dz / d * force;
        }
    }

    public bool AnyNear(int floor, float x, float z, float radius)
    {
        for (int i = 0; i < Count; i++)
        {
            if (State[i] != EnemyState.Walking || Floor[i] != floor) continue;
            float dx = X[i] - x, dz = Z[i] - z;
            if (dx * dx + dz * dz < radius * radius) return true;
        }
        return false;
    }

    void Kill(int i)
    {
        if (State[i] == EnemyState.Dead) return;
        State[i] = EnemyState.Dead;
        Kills++;
    }

    void FillTiles()
    {
        for (int i = 0; i < head.Length; i++) head[i] = -1;
        for (int i = 0; i < Count; i++)
        {
            if (State[i] != EnemyState.Walking) continue;
            int cell = Floor[i] * FloorGrid.TileCount + FloorGrid.TileAt(X[i], Z[i]);
            next[i] = head[cell];
            head[cell] = i;
        }
    }

    void Walk(int i, float dt, float playerX, float playerZ)
    {
        int tile = FloorGrid.TileAt(X[i], Z[i]);
        float toX = playerX - X[i], toZ = playerZ - Z[i];
        float d = MathF.Sqrt(toX * toX + toZ * toZ);
        float dirX = flowX[tile], dirZ = flowZ[tile];
        // Close up, head straight in: the player's own tile has no direction of its own.
        if (d < FloorGrid.TileSize * 1.5f && d > 0.001f) { dirX = toX / d; dirZ = toZ / d; }

        float moveX = dirX * Speed * pace[i] * dt, moveZ = dirZ * Speed * pace[i] * dt;
        Separate(i, tile, ref moveX, ref moveZ);

        // Walking stops at an edge.
        FloorGrid grid = floors[Floor[i]];
        float nx = Clamp(X[i] + moveX), nz = Clamp(Z[i] + moveZ);
        if (grid.IsSolid(FloorGrid.TileAt(nx, Z[i]))) X[i] = nx;
        if (grid.IsSolid(FloorGrid.TileAt(X[i], nz))) Z[i] = nz;

        // A shove does not.
        X[i] = Clamp(X[i] + pushX[i] * dt);
        Z[i] = Clamp(Z[i] + pushZ[i] * dt);
        float fade = MathF.Max(0, 1 - 5 * dt);
        pushX[i] *= fade; pushZ[i] *= fade;
    }

    void Separate(int i, int tile, ref float moveX, ref float moveZ)
    {
        int tx = tile % FloorGrid.Size, tz = tile / FloorGrid.Size;
        int first = Floor[i] * FloorGrid.TileCount;
        float outX = 0, outZ = 0;
        for (int z = Math.Max(0, tz - 1); z <= Math.Min(FloorGrid.Size - 1, tz + 1); z++)
            for (int x = Math.Max(0, tx - 1); x <= Math.Min(FloorGrid.Size - 1, tx + 1); x++)
                for (int j = head[first + z * FloorGrid.Size + x]; j >= 0; j = next[j])
                {
                    if (j == i) continue;
                    float dx = X[i] - X[j], dz = Z[i] - Z[j];
                    float sq = dx * dx + dz * dz;
                    if (sq >= 4 * Radius * Radius) continue;
                    float d = MathF.Sqrt(sq);
                    if (d < 0.001f) { outX += i > j ? 0.05f : -0.05f; continue; }
                    float overlap = (2 * Radius - d) * 0.25f;
                    outX += dx / d * overlap;
                    outZ += dz / d * overlap;
                }
        moveX += MathF.Max(-0.2f, MathF.Min(0.2f, outX));
        moveZ += MathF.Max(-0.2f, MathF.Min(0.2f, outZ));
    }

    void Fall(int i, float dt)
    {
        fallSpeed[i] += Gravity * dt;
        Y[i] -= fallSpeed[i] * dt;
        int below = Floor[i] + 1;
        if (Y[i] > FloorGrid.FloorY(below)) return;
        if (below == floors.Length) { Kill(i); return; }
        Floor[i] = below;
        int tile = FloorGrid.TileAt(X[i], Z[i]);
        if (!floors[below].IsSolid(tile)) return; // a hole here too: keep falling
        Kill(i);
        CrushAround(below, tile, X[i], Z[i]);
    }

    void CrushAround(int floor, int tile, float x, float z)
    {
        int tx = tile % FloorGrid.Size, tz = tile / FloorGrid.Size;
        for (int cz = Math.Max(0, tz - 1); cz <= Math.Min(FloorGrid.Size - 1, tz + 1); cz++)
            for (int cx = Math.Max(0, tx - 1); cx <= Math.Min(FloorGrid.Size - 1, tx + 1); cx++)
                for (int j = head[floor * FloorGrid.TileCount + cz * FloorGrid.Size + cx]; j >= 0; j = next[j])
                {
                    if (State[j] != EnemyState.Walking) continue;
                    float dx = X[j] - x, dz = Z[j] - z;
                    if (dx * dx + dz * dz < CrushRadius * CrushRadius) Kill(j);
                }
    }

    /// One shared direction map: spread out from the player, then point each tile downhill.
    void UpdateFlow(int floor, float playerX, float playerZ)
    {
        int start = FloorGrid.TileAt(playerX, playerZ);
        FloorGrid grid = floors[floor];
        if (floor == flowFloor && start == flowTile && grid.Version == flowVersion) return;
        flowFloor = floor; flowTile = start; flowVersion = grid.Version;

        const int Far = int.MaxValue;
        for (int i = 0; i < distance.Length; i++) distance[i] = Far;
        int read = 0, write = 0;
        distance[start] = 0;
        queue[write++] = start;
        while (read < write)
        {
            int t = queue[read++], x = t % FloorGrid.Size;
            if (x > 0) Reach(t - 1, distance[t] + 1, grid, ref write);
            if (x < FloorGrid.Size - 1) Reach(t + 1, distance[t] + 1, grid, ref write);
            if (t >= FloorGrid.Size) Reach(t - FloorGrid.Size, distance[t] + 1, grid, ref write);
            if (t < FloorGrid.TileCount - FloorGrid.Size) Reach(t + FloorGrid.Size, distance[t] + 1, grid, ref write);
        }

        for (int t = 0; t < FloorGrid.TileCount; t++)
        {
            flowX[t] = flowZ[t] = 0;
            if (distance[t] == Far || distance[t] == 0) continue;
            int x = t % FloorGrid.Size, z = t / FloorGrid.Size, best = distance[t];
            for (int dz = -1; dz <= 1; dz++)
                for (int dx = -1; dx <= 1; dx++)
                {
                    int nx = x + dx, nz = z + dz;
                    if (nx < 0 || nz < 0 || nx >= FloorGrid.Size || nz >= FloorGrid.Size) continue;
                    int n = nz * FloorGrid.Size + nx;
                    if (distance[n] >= best) continue;
                    // No cutting across the corner of a hole.
                    if (dx != 0 && dz != 0 && (!grid.IsSolid(z * FloorGrid.Size + nx) || !grid.IsSolid(nz * FloorGrid.Size + x))) continue;
                    best = distance[n];
                    float length = MathF.Sqrt(dx * dx + dz * dz);
                    flowX[t] = dx / length;
                    flowZ[t] = dz / length;
                }
        }
    }

    void Reach(int tile, int steps, FloorGrid grid, ref int write)
    {
        if (!grid.IsSolid(tile) || distance[tile] != int.MaxValue) return;
        distance[tile] = steps;
        queue[write++] = tile;
    }

    static float Clamp(float v) => MathF.Max(0.01f, MathF.Min(FloorGrid.Width - 0.01f, v));
}
```

- [ ] **Step 4: Run the tests**

Run: `dotnet run --project tests`
Expected: 12 `PASS` lines in total, then `ALL PASSED`.

- [ ] **Step 5: Commit**

```powershell
git add game/core tests
```
```powershell
git commit -m "feat: add CrowdSim"
```

If `TwoThousandEnemiesAreCheap` fails on its time limit, close other programs and run it again before changing any code.

---

### Task 4: The player

Run, jump, dash, smash and slam. In the air, the smash button becomes a slam that shoves enemies away on landing.

**Files:**
- Create: `game/core/Player.cs`
- Test: `tests/PlayerTests.cs`

- [ ] **Step 1: Write the failing tests** in `tests/PlayerTests.cs`

```csharp
using System.Collections.Generic;
using CollapsingTower;

public static class PlayerTests
{
    const float Dt = 1 / 60f;

    static void Steps(Player p, FloorGrid[] floors, CrowdSim c, int count, PlayerInput input)
    {
        for (int i = 0; i < count; i++) p.Step(Dt, input, floors, c);
    }

    public static void JumpComesBackDown()
    {
        var floors = new[] { new FloorGrid() };
        var c = new CrowdSim(floors, 1);
        var p = new Player();
        p.Step(Dt, new PlayerInput { Jump = true }, floors, c);
        Steps(p, floors, c, 10, default(PlayerInput));
        Check.That(p.Y > 0.5f, "height " + p.Y);
        Steps(p, floors, c, 60, default(PlayerInput));
        Check.That(p.Grounded && p.Y == 0, "should be standing again");
    }

    public static void SmashCracksInFront()
    {
        var floors = new[] { new FloorGrid() };
        var p = new Player();
        p.Step(Dt, new PlayerInput { Smash = true }, floors, new CrowdSim(floors, 1));
        Check.That(p.DidSmash, "smash happened");
        Check.That(floors[0].IsCracked(FloorGrid.TileAt(p.X, p.Z - 2)), "tile in front");
        Check.That(!floors[0].IsCracked(FloorGrid.TileAt(p.X, p.Z + 2)), "tile behind");
    }

    public static void FallingLandsOnTheNextFloorUnhurt()
    {
        var floors = new[] { new FloorGrid(), new FloorGrid() };
        var c = new CrowdSim(floors, 1);
        var p = new Player();
        floors[0].FailPillars();
        floors[0].Update(Dt, new List<int>());
        Steps(p, floors, c, 120, default(PlayerInput));
        Check.Equal(1, p.Floor, "floor");
        Check.That(p.Grounded, "landed");
        Check.Equal(100, p.Health, "health");
    }

    public static void SlamPushesEnemiesBack()
    {
        var floors = new[] { new FloorGrid() };
        var c = new CrowdSim(floors, 1);
        var p = new Player();
        c.Spawn(0, p.X + 2, p.Z);
        p.Step(Dt, new PlayerInput { Jump = true }, floors, c);
        Steps(p, floors, c, 5, default(PlayerInput));
        p.Step(Dt, new PlayerInput { Smash = true }, floors, c);
        for (int i = 0; i < 20; i++) { p.Step(Dt, default(PlayerInput), floors, c); c.Step(Dt, 0, p.X, p.Z); }
        Check.That(c.X[0] - p.X > 2.5f, "gap is " + (c.X[0] - p.X));
    }

    public static void TouchHurtsOncePerSafePeriod()
    {
        var floors = new[] { new FloorGrid() };
        var c = new CrowdSim(floors, 1);
        var p = new Player();
        c.Spawn(0, p.X, p.Z);
        Steps(p, floors, c, 10, default(PlayerInput));
        Check.Equal(90, p.Health, "health");
    }

    public static void DashCrossesAGap()
    {
        var floors = new[] { new FloorGrid(), new FloorGrid() };
        var c = new CrowdSim(floors, 1);
        var p = new Player { X = 31, Z = 32.1f };
        floors[0].Smash(31, 31, 0.1f); // one 2 m gap just ahead
        floors[0].Update(1f, new List<int>());
        p.Step(Dt, new PlayerInput { MoveZ = -1, Dash = true }, floors, c);
        Steps(p, floors, c, 30, default(PlayerInput));
        Check.Equal(0, p.Floor, "floor");
        Check.That(p.Grounded, "still standing");
    }
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `dotnet run --project tests`
Expected: the build fails because `Player` does not exist.

- [ ] **Step 3: Write the code** in `game/core/Player.cs`

```csharp
using System;

namespace CollapsingTower;

public struct PlayerInput
{
    public float MoveX, MoveZ;
    public bool Jump, Dash, Smash;
}

/// Movement, smash and health for the Wrecker.
public sealed class Player
{
    public const float Speed = 8f, JumpSpeed = 9.5f, Gravity = 25f, MaxFall = 40f;
    public const float DashSpeed = 22f, DashTime = 0.18f, DashCooldown = 0.8f;
    public const float SmashReach = 2f, SmashRadius = 2.2f, SmashCooldown = 0.35f;
    public const float SlamSpeed = 30f, SlamRadius = 6f, SlamForce = 14f;
    public const float TouchRadius = 0.9f, SafeTime = 0.6f;
    public const int TouchDamage = 10;

    public float X = FloorGrid.Width / 2, Y, Z = FloorGrid.Width / 2;
    public float FaceX, FaceZ = -1;
    public int Floor, Health = 100;
    public bool Grounded = true;

    // What happened this step, for effects.
    public bool DidSmash, DidSlam, WasHurt;

    float fall, dashLeft, dashWait, smashWait, safeLeft;
    bool slamming;

    public void Step(float dt, PlayerInput input, FloorGrid[] floors, CrowdSim crowd)
    {
        DidSmash = DidSlam = WasHurt = false;
        dashWait -= dt; smashWait -= dt; safeLeft -= dt; dashLeft -= dt;

        float length = MathF.Sqrt(input.MoveX * input.MoveX + input.MoveZ * input.MoveZ);
        float moveX = 0, moveZ = 0;
        if (length > 0.01f)
        {
            float scale = 1 / MathF.Max(1, length);
            moveX = input.MoveX * scale; moveZ = input.MoveZ * scale;
            FaceX = input.MoveX / length; FaceZ = input.MoveZ / length;
        }

        if (input.Dash && dashWait <= 0) { dashLeft = DashTime; dashWait = DashCooldown; fall = 0; }
        bool dashing = dashLeft > 0;
        float speed = dashing ? DashSpeed : Speed;
        if (dashing) { moveX = FaceX; moveZ = FaceZ; }
        X = Clamp(X + moveX * speed * dt);
        Z = Clamp(Z + moveZ * speed * dt);

        if (Grounded && input.Jump) { Grounded = false; fall = -JumpSpeed; }
        if (Grounded && !dashing && !floors[Floor].IsSolid(FloorGrid.TileAt(X, Z))) { Grounded = false; fall = 0; }

        if (input.Smash && smashWait <= 0)
        {
            smashWait = SmashCooldown;
            if (Grounded)
            {
                floors[Floor].Smash(X + FaceX * SmashReach, Z + FaceZ * SmashReach, SmashRadius);
                DidSmash = true;
            }
            else { slamming = true; fall = SlamSpeed; }
        }

        if (!Grounded && !dashing) FallStep(dt, floors, crowd);

        if (Floor < floors.Length && Grounded && !dashing && safeLeft <= 0 && crowd.AnyNear(Floor, X, Z, TouchRadius))
        {
            Health -= TouchDamage;
            safeLeft = SafeTime;
            WasHurt = true;
        }
    }

    void FallStep(float dt, FloorGrid[] floors, CrowdSim crowd)
    {
        float before = Y;
        fall = MathF.Min(MaxFall, fall + Gravity * dt);
        Y -= fall * dt;
        float ground = FloorGrid.FloorY(Floor);
        if (fall > 0 && before >= ground && Y <= ground && floors[Floor].IsSolid(FloorGrid.TileAt(X, Z)))
        {
            Y = ground; fall = 0; Grounded = true;
            if (slamming) { crowd.Push(Floor, X, Z, SlamRadius, SlamForce); DidSlam = true; }
            slamming = false;
        }
        else if (Y < ground - 0.5f) Floor++; // past this floor, heading for the next
    }

    static float Clamp(float v) => MathF.Max(0.01f, MathF.Min(FloorGrid.Width - 0.01f, v));
}
```

- [ ] **Step 4: Run the tests**

Run: `dotnet run --project tests`
Expected: 18 `PASS` lines in total, then `ALL PASSED`.

- [ ] **Step 5: Commit**

```powershell
git add game/core tests
```
```powershell
git commit -m "feat: add Player"
```

---

### Task 5: A full attempt

Joins the parts together. Only the floor the player is on ticks, so a floor left early cannot finish itself off for free kills.

**Files:**
- Create: `game/core/Run.cs`
- Test: `tests/RunTests.cs`

- [ ] **Step 1: Write the failing tests** in `tests/RunTests.cs`

```csharp
using CollapsingTower;

public static class RunTests
{
    const float Dt = 1 / 60f;

    public static void SlabCrushesTheFloorBelow()
    {
        var run = new Run(300, 1);
        run.Floors[0].FailPillars();
        for (int i = 0; i < 90; i++) run.Step(Dt, default(PlayerInput));
        int second = 0;
        for (int i = 0; i < run.Crowd.Count; i++)
            if (run.Crowd.Floor[i] == 1 && run.Crowd.State[i] == EnemyState.Walking) second++;
        Check.Equal(600, run.Crowd.Kills, "a whole floor kills itself and everyone below");
        Check.Equal(0, second, "left on floor 2");
    }

    public static void PillarsFailWhenTimeRunsOut()
    {
        var run = new Run(0, 1);
        for (int i = 0; i < 60 * 89; i++) run.Step(Dt, default(PlayerInput));
        Check.Equal(0, run.Player.Floor, "floor before the limit");
        for (int i = 0; i < 60 * 3; i++) run.Step(Dt, default(PlayerInput));
        Check.Equal(1, run.Player.Floor, "floor after the limit");
        Check.That(run.PillarsLeft > 80, "timer restarts on the new floor");
    }

    public static void LeavingTheBottomFloorEndsTheRun()
    {
        var run = new Run(0, 1);
        for (int i = 0; i < 60 * 300; i++) run.Step(Dt, default(PlayerInput));
        Check.Equal(RunState.Escaped, run.State, "state");
    }

    public static void StandingStillGetsYouKilled()
    {
        var run = new Run(700, 1);
        for (int i = 0; i < 60 * 60; i++) run.Step(Dt, default(PlayerInput));
        Check.Equal(RunState.Dead, run.State, "state");
    }

    public static void LeavingEarlySparesTheNextHorde()
    {
        var run = new Run(300, 1);
        run.Floors[0].Smash(run.Player.X, run.Player.Z, 1.5f); // only the ground under the player
        for (int i = 0; i < 120 && run.Player.Floor == 0; i++) run.Step(Dt, default(PlayerInput));
        Check.Equal(1, run.Player.Floor, "floor");
        Check.That(run.Crowd.Kills < 10, "kills " + run.Crowd.Kills);
    }
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `dotnet run --project tests`
Expected: the build fails because `Run` does not exist.

- [ ] **Step 3: Write the code** in `game/core/Run.cs`

```csharp
using System;
using System.Collections.Generic;

namespace CollapsingTower;

public enum RunState { Playing, Dead, Escaped }

public struct FallingTile
{
    public int Tile, Floor;
    public float Y, Speed;
}

/// One attempt: three floors, the crowd, the player and the pillar timer.
public sealed class Run
{
    public const int FloorCount = 3;
    public const float PillarTime = 90f;

    public readonly FloorGrid[] Floors = new FloorGrid[FloorCount];
    public readonly CrowdSim Crowd;
    public readonly Player Player = new Player();
    public readonly List<FallingTile> Falling = new List<FallingTile>();
    public RunState State { get; private set; }
    public float PillarsLeft { get; private set; } = PillarTime;
    public float Time { get; private set; }
    public int KillsThisStep { get; private set; }

    readonly List<int> dropped = new List<int>();

    public Run(int enemiesPerFloor, int seed)
    {
        for (int f = 0; f < FloorCount; f++) Floors[f] = new FloorGrid();
        Crowd = new CrowdSim(Floors, enemiesPerFloor * FloorCount);
        var random = new Random(seed);
        for (int f = 0; f < FloorCount; f++)
            for (int n = 0; n < enemiesPerFloor;)
            {
                float x = (float)random.NextDouble() * FloorGrid.Width;
                float z = (float)random.NextDouble() * FloorGrid.Width;
                float dx = x - Player.X, dz = z - Player.Z;
                if (f == 0 && dx * dx + dz * dz < 100) continue; // breathing room at the start
                Crowd.Spawn(f, x, z);
                n++;
            }
    }

    public void Step(float dt, PlayerInput input)
    {
        KillsThisStep = 0;
        if (State != RunState.Playing) return;
        int killsBefore = Crowd.Kills, floor = Player.Floor;
        Time += dt;

        PillarsLeft -= dt;
        if (PillarsLeft <= 0 && PillarsLeft + dt > 0) Floors[floor].FailPillars();

        dropped.Clear();
        Floors[floor].Update(dt, dropped);
        foreach (int tile in dropped)
            Falling.Add(new FallingTile { Tile = tile, Floor = floor, Y = FloorGrid.FloorY(floor) });

        Crowd.Step(dt, floor, Player.X, Player.Z);
        StepFalling(dt);
        Player.Step(dt, input, Floors, Crowd);
        KillsThisStep = Crowd.Kills - killsBefore;

        if (Player.Floor == FloorCount) State = RunState.Escaped;
        else if (Player.Health <= 0) State = RunState.Dead;
        else if (Player.Floor != floor) PillarsLeft = PillarTime;
    }

    void StepFalling(float dt)
    {
        for (int i = Falling.Count - 1; i >= 0; i--)
        {
            FallingTile t = Falling[i];
            t.Speed += CrowdSim.Gravity * dt;
            t.Y -= t.Speed * dt;
            bool done = false;
            if (t.Y <= FloorGrid.FloorY(t.Floor + 1))
            {
                t.Floor++;
                if (t.Floor == FloorCount) done = true;
                else if (Floors[t.Floor].IsSolid(t.Tile)) { Crowd.CrushTile(t.Floor, t.Tile); done = true; }
            }
            if (done) { Falling[i] = Falling[Falling.Count - 1]; Falling.RemoveAt(Falling.Count - 1); }
            else Falling[i] = t;
        }
    }
}
```

- [ ] **Step 4: Run the tests**

Run: `dotnet run --project tests`
Expected: 23 `PASS` lines in total, then `ALL PASSED`.

- [ ] **Step 5: Commit**

```powershell
git add game/core tests
```
```powershell
git commit -m "feat: add Run"
```

---

### Task 6: See it in Godot, and test the speed

**Files:**
- Create: `game/Main.cs`

- [ ] **Step 1: Write `game/Main.cs`**

```csharp
using System;
using System.Collections.Generic;
using System.Linq;
using CollapsingTower;
using Godot;

/// Draws the run and passes input to it. Holds no game rules.
public partial class Main : Node3D
{
    const int EnemiesPerFloor = 700;
    const int FloatsPerInstance = 16; // 12 for the transform, 4 for the colour

    static readonly Color[] FloorColours = { new Color(0.35f, 0.55f, 0.75f), new Color(0.45f, 0.65f, 0.45f), new Color(0.75f, 0.6f, 0.4f) };
    static readonly Color Pillar = new Color(0.2f, 0.2f, 0.25f), Cracked = new Color(0.95f, 0.35f, 0.2f), Enemy = new Color(0.8f, 0.2f, 0.45f);

    Run run;
    MultiMesh tiles, enemies;
    float[] tileData, enemyData;
    Camera3D camera;
    MeshInstance3D player;
    float yaw;
    PlayerInput pressed; // jump, dash and smash wait here until the next step

    bool bench;
    float benchTime;
    readonly List<double> frameTimes = new List<double>();

    public override void _Ready()
    {
        bench = OS.GetCmdlineUserArgs().Contains("--bench");
        int perFloor = bench ? 2000 : EnemiesPerFloor;

        tiles = AddMultiMesh(new BoxMesh { Size = new Vector3(1.9f, 0.5f, 1.9f) }, FloorGrid.TileCount * Run.FloorCount, out tileData);
        enemies = AddMultiMesh(new CapsuleMesh { Radius = 0.4f, Height = 1.4f, RadialSegments = 8, Rings = 2 }, perFloor * Run.FloorCount, out enemyData);

        var playerMaterial = new StandardMaterial3D { AlbedoColor = new Color(1, 0.9f, 0.3f) };
        player = new MeshInstance3D { Mesh = new CapsuleMesh { Radius = 0.45f, Height = 1.8f, Material = playerMaterial } };
        AddChild(player);
        camera = new Camera3D { Fov = 65, Far = 300 };
        AddChild(camera);
        AddChild(new DirectionalLight3D { RotationDegrees = new Vector3(-55, 35, 0) });
        AddChild(new WorldEnvironment
        {
            Environment = new Godot.Environment
            {
                BackgroundMode = Godot.Environment.BGMode.Color,
                BackgroundColor = new Color(0.08f, 0.08f, 0.12f),
                AmbientLightSource = Godot.Environment.AmbientSource.Color,
                AmbientLightColor = Colors.White,
                AmbientLightEnergy = 0.5f,
            }
        });

        if (bench) DisplayServer.WindowSetVsyncMode(DisplayServer.VSyncMode.Disabled);
        else Input.MouseMode = Input.MouseModeEnum.Captured;
        run = new Run(perFloor, (int)(GD.Randi() % 100000));
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (bench) return;
        if (e is InputEventMouseMotion motion && Input.MouseMode == Input.MouseModeEnum.Captured) yaw -= motion.Relative.X * 0.003f;
        else if (e is InputEventMouseButton { Pressed: true, ButtonIndex: MouseButton.Left })
        {
            if (Input.MouseMode == Input.MouseModeEnum.Captured) pressed.Smash = true;
            else Input.MouseMode = Input.MouseModeEnum.Captured;
        }
        else if (e is InputEventKey { Pressed: true, Echo: false } key)
        {
            if (key.PhysicalKeycode == Key.Space) pressed.Jump = true;
            if (key.PhysicalKeycode == Key.Shift) pressed.Dash = true;
            if (key.PhysicalKeycode == Key.R) run = new Run(EnemiesPerFloor, (int)(GD.Randi() % 100000));
            if (key.PhysicalKeycode == Key.Escape) Input.MouseMode = Input.MouseModeEnum.Visible;
        }
    }

    public override void _Process(double delta)
    {
        // ponytail: one step per frame, capped. Use a fixed step with smoothing if movement ever varies by machine.
        float dt = MathF.Min((float)delta, 1 / 30f);
        run.Step(dt, bench ? BenchInput(delta) : ReadInput());
        pressed = default(PlayerInput);
        DrawTiles();
        DrawEnemies();
        MoveCamera();
    }

    PlayerInput ReadInput()
    {
        float right = Axis(Key.D, Key.A), forward = Axis(Key.W, Key.S);
        float sin = MathF.Sin(yaw), cos = MathF.Cos(yaw);
        PlayerInput input = pressed;
        input.MoveX = right * cos - forward * sin;
        input.MoveZ = -right * sin - forward * cos;
        return input;
    }

    static float Axis(Key plus, Key minus) =>
        (Input.IsPhysicalKeyPressed(plus) ? 1 : 0) - (Input.IsPhysicalKeyPressed(minus) ? 1 : 0);

    void DrawTiles()
    {
        int n = 0;
        for (int f = run.Player.Floor; f < Run.FloorCount; f++) // floors above the player are hidden
            for (int t = 0; t < FloorGrid.TileCount; t++)
            {
                FloorGrid grid = run.Floors[f];
                if (!grid.IsSolid(t)) continue;
                Color colour = grid.IsPillar(t) ? Pillar : grid.IsCracked(t) ? Cracked : FloorColours[f];
                if ((t % FloorGrid.Size + t / FloorGrid.Size) % 2 == 0) colour = colour.Darkened(0.08f);
                Put(tileData, n++, FloorGrid.CentreX(t), FloorGrid.FloorY(f) - 0.25f, FloorGrid.CentreZ(t), colour);
            }
        foreach (FallingTile t in run.Falling)
            Put(tileData, n++, FloorGrid.CentreX(t.Tile), t.Y - 0.25f, FloorGrid.CentreZ(t.Tile), Cracked);
        tiles.Buffer = tileData;
        tiles.VisibleInstanceCount = n;
    }

    void DrawEnemies()
    {
        int n = 0;
        CrowdSim crowd = run.Crowd;
        for (int i = 0; i < crowd.Count; i++)
        {
            if (crowd.State[i] == EnemyState.Dead) continue;
            bool falling = crowd.State[i] == EnemyState.Falling;
            if (!falling && crowd.Floor[i] < run.Player.Floor) continue;
            float hop = !falling && crowd.Floor[i] == run.Player.Floor ? MathF.Abs(MathF.Sin(run.Time * 9 + i)) * 0.25f : 0;
            Put(enemyData, n++, crowd.X[i], crowd.Y[i] + 0.7f + hop, crowd.Z[i], Enemy.Lightened(i % 5 * 0.07f));
        }
        enemies.Buffer = enemyData;
        enemies.VisibleInstanceCount = n;
    }

    void MoveCamera()
    {
        var at = new Vector3(run.Player.X, run.Player.Y + 0.9f, run.Player.Z);
        player.Position = at;
        camera.Position = at + new Vector3(MathF.Sin(yaw) * 13, 13, MathF.Cos(yaw) * 13);
        camera.LookAt(at);
    }

    /// Each instance is three rows of the transform (axes, then position), then the colour.
    static void Put(float[] data, int index, float x, float y, float z, Color colour)
    {
        int i = index * FloatsPerInstance;
        data[i] = 1; data[i + 1] = 0; data[i + 2] = 0; data[i + 3] = x;
        data[i + 4] = 0; data[i + 5] = 1; data[i + 6] = 0; data[i + 7] = y;
        data[i + 8] = 0; data[i + 9] = 0; data[i + 10] = 1; data[i + 11] = z;
        data[i + 12] = colour.R; data[i + 13] = colour.G; data[i + 14] = colour.B; data[i + 15] = 1;
    }

    MultiMesh AddMultiMesh(PrimitiveMesh mesh, int capacity, out float[] data)
    {
        mesh.Material = new StandardMaterial3D { VertexColorUseAsAlbedo = true };
        var multi = new MultiMesh { TransformFormat = MultiMesh.TransformFormatEnum.Transform3D, UseColors = true, Mesh = mesh };
        multi.InstanceCount = capacity; // must come after the format
        data = new float[capacity * FloatsPerInstance];
        AddChild(new MultiMeshInstance3D
        {
            Multimesh = multi,
            CustomAabb = new Aabb(new Vector3(-50, -150, -50), new Vector3(160, 250, 160)),
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        });
        return multi;
    }

    /// Runs in circles for 23 seconds, ignores the first 3, then reports and quits.
    PlayerInput BenchInput(double delta)
    {
        run.Player.Health = 100;
        benchTime += (float)delta;
        if (benchTime > 3) frameTimes.Add(delta * 1000);
        if (benchTime > 23)
        {
            frameTimes.Sort();
            double slow = frameTimes[(int)(frameTimes.Count * 0.99)];
            GD.Print($"GPU: {RenderingServer.GetVideoAdapterName()}");
            GD.Print($"Average {frameTimes.Average():0.0} ms, slowest 1% {slow:0.0} ms, target 16.7 ms: {(slow <= 16.7 ? "PASS" : "FAIL")}");
            GetTree().Quit(slow <= 16.7 ? 0 : 1);
        }
        return new PlayerInput { MoveX = MathF.Sin(benchTime * 0.6f), MoveZ = MathF.Cos(benchTime * 0.6f) };
    }
}
```

- [ ] **Step 2: Create the solution file, which Godot needs**

```powershell
dotnet new sln --format sln --name CollapsingTower --output game
```
```powershell
dotnet sln game/CollapsingTower.sln add game/CollapsingTower.csproj
```

- [ ] **Step 3: Build and import**

```powershell
dotnet build game
```
Expected: `Build succeeded`. If `Godot.NET.Sdk/4.8.0` is not found, open `game` in Godot, choose Project > Tools > C# > Create C# Solution, and keep the version it writes.

```powershell
& $godot --headless --path game --import
```
Expected: it finishes without errors.

- [ ] **Step 4: Play it**

```powershell
& $godot --path game
```
Controls: WASD to move, mouse to turn, left click to smash, Space to jump, click in the air to slam, Shift to dash, R to restart, Esc to free the mouse.

Check each of these:
- W moves away from the camera, and the mouse turns the view.
- Smashed tiles turn red, then fall.
- Cutting off a corner drops it in one piece, with the enemies on it.
- Falling to the next floor hides the one above.

- [ ] **Step 5: GATE 1, the speed test** (2,000 active enemies, plus 4,000 waiting below)

```powershell
& $godot --path game -- --bench
```
Expected after about 23 seconds: `PASS`, and the GPU line names the GTX 1650. If it names the AMD graphics instead, set Godot to "High performance" in Windows Settings > System > Display > Graphics, then run it again.

**If it fails:** find the slow part with Godot's profiler and optimize once. If it still fails, test 1,000 enemies. If that is not enough, stop and talk about moving to Unity. `game/core` would carry over unchanged.

- [ ] **Step 6: Commit**

```powershell
git add game
```
```powershell
git commit -m "feat: draw the run in Godot and add a speed test"
```

---

### Task 7: Make a drop feel good

**Files:**
- Create: `game/Feedback.cs`
- Modify: `game/Main.cs`

- [ ] **Step 1: Write `game/Feedback.cs`**

```csharp
using System;
using CollapsingTower;
using Godot;

/// Everything that makes a drop feel big: slow-down, shake, camera lift, sound and on-screen text.
public partial class Feedback : CanvasLayer
{
    // Tuning values for the "does it feel good?" step.
    const int BigHit = 20;          // kills in one step that trigger the slow-down
    const float SlowScale = 0.3f, SlowTime = 0.35f;
    const int BigSlab = 40;         // falling tiles that lift the camera
    const float LiftHeight = 9f, LiftTime = 1.5f;
    const float DropWindow = 1.5f;  // quiet seconds before the drop counter resets

    static int best;

    public float TimeScale { get; private set; } = 1;
    public float CameraLift { get; private set; }
    public Vector3 Shake { get; private set; }

    Label status, drop;
    AudioStreamPlayer smash, slam, impact, hurt;
    float slowLeft, liftLeft, shake, quiet;
    int dropCount;

    public override void _Ready()
    {
        status = AddLabel(26, Control.LayoutPreset.TopWide);
        drop = AddLabel(64, Control.LayoutPreset.Center);
        smash = AddSound(140, 0.15f, 0.5f);
        slam = AddSound(70, 0.35f, 0.5f);
        impact = AddSound(45, 0.7f, 0.7f);
        hurt = AddSound(320, 0.12f, 0.1f);
    }

    /// Call once per frame with real (not slowed) time, after the run has stepped.
    public void Track(float dt, Run run)
    {
        int kills = run.KillsThisStep;
        if (kills > 0) { dropCount += kills; quiet = 0; }
        else if ((quiet += dt) > DropWindow) dropCount = 0;

        if (kills >= BigHit) { slowLeft = SlowTime; impact.Play(); }
        if (run.Falling.Count >= BigSlab) liftLeft = LiftTime;
        shake = MathF.Min(1.2f, shake + kills * 0.02f + (run.Player.DidSlam ? 0.4f : 0) + (run.Player.DidSmash ? 0.1f : 0));
        if (run.Player.DidSmash) smash.Play();
        if (run.Player.DidSlam) slam.Play();
        if (run.Player.WasHurt) hurt.Play();

        slowLeft -= dt; liftLeft -= dt;
        shake = MathF.Max(0, shake - 2.5f * dt);
        TimeScale = slowLeft > 0 ? SlowScale : 1;
        CameraLift = Mathf.Lerp(CameraLift, liftLeft > 0 ? LiftHeight : 0, MathF.Min(1, 6 * dt));
        Shake = new Vector3(Wobble(), Wobble(), Wobble()) * shake * 0.5f;
        ShowText(run);
    }

    void ShowText(Run run)
    {
        int kills = run.Crowd.Kills;
        status.Text = $"Health {run.Player.Health}     Floor {Math.Min(run.Player.Floor + 1, Run.FloorCount)}/{Run.FloorCount}     Pillars fail in {MathF.Max(0, run.PillarsLeft):0}     Dropped {kills}/{run.Crowd.Count}";
        status.Modulate = run.PillarsLeft < 10 || run.Player.Health <= 30 ? Colors.OrangeRed : Colors.White;
        if (run.State != RunState.Playing)
        {
            best = Math.Max(best, kills);
            string title = run.State == RunState.Escaped ? "YOU GOT OUT" : "YOU DIED";
            drop.Text = $"{title}\nDropped {kills} of {run.Crowd.Count}\nBest {best}\nR to go again";
        }
        else drop.Text = dropCount >= 10 ? $"{dropCount}" : "";
    }

    static float Wobble() => (float)GD.RandRange(-1.0, 1.0);

    Label AddLabel(int size, Control.LayoutPreset place)
    {
        var label = new Label { HorizontalAlignment = HorizontalAlignment.Center, GrowHorizontal = Control.GrowDirection.Both };
        label.AddThemeFontSizeOverride("font_size", size);
        AddChild(label);
        label.SetAnchorsPreset(place);
        return label;
    }

    /// Makes a thud in code: a falling tone mixed with noise, fading out.
    AudioStreamPlayer AddSound(float pitch, float seconds, float noise)
    {
        const int Rate = 22050;
        var random = new Random(1);
        var data = new byte[(int)(Rate * seconds) * 2];
        for (int i = 0; i < data.Length / 2; i++)
        {
            float t = i / (float)Rate, fade = 1 - t / seconds;
            float tone = MathF.Sin(2 * MathF.PI * pitch * t * (0.6f + 0.4f * fade));
            float hiss = (float)random.NextDouble() * 2 - 1;
            short sample = (short)((tone * (1 - noise) + hiss * noise) * fade * fade * 26000);
            data[i * 2] = (byte)sample;
            data[i * 2 + 1] = (byte)(sample >> 8);
        }
        var player = new AudioStreamPlayer
        {
            Stream = new AudioStreamWav { Format = AudioStreamWav.FormatEnum.Format16Bits, MixRate = Rate, Data = data },
            MaxPolyphony = 4,
        };
        AddChild(player);
        return player;
    }
}
```

- [ ] **Step 2: Connect it in `game/Main.cs`**

Each block shows the lines as they should look afterwards.

Add a field below `MeshInstance3D player;`:

```csharp
    MeshInstance3D player;
    Feedback feedback;
```

Create it in `_Ready`, just before the `if (bench)` line:

```csharp
        feedback = new Feedback();
        AddChild(feedback);

        if (bench) DisplayServer
```

In `_Process`, slow the step and track the result:

```csharp
        run.Step(dt * feedback.TimeScale, bench ? BenchInput(delta) : ReadInput());
        feedback.Track(dt, run);
```

In `MoveCamera`, add the lift and shake:

```csharp
        camera.Position = at + new Vector3(MathF.Sin(yaw) * 13, 13 + feedback.CameraLift, MathF.Cos(yaw) * 13);
        camera.LookAt(at);
        camera.Position += feedback.Shake;
```

- [ ] **Step 3: Build, run the tests and play**

```powershell
dotnet build game
```
```powershell
dotnet run --project tests
```
```powershell
& $godot --path game
```
Expected: 23 passes. In the game, a big drop slows time briefly, lifts the camera, shakes it, plays a thud and shows a count.

- [ ] **Step 4: GATE 2, does a drop feel good?**

The owner plays the first floor for at least 15 minutes, aiming for big drops, and answers:
1. Can you cut off a section of 50 or more enemies on purpose, not by luck?
2. Do you want to do it again straight away?
3. Can you always see what is happening?

If any answer is no, change one value at a time and replay, in this order:

| Problem | Value | File |
|---|---|---|
| Cutting is too slow | `SmashRadius`, then `SmashCooldown` | `Player.cs` |
| You fall with your own cut | `CrackDelay` up | `FloorGrid.cs` |
| The crowd is too spread out or too easy | `Speed` | `CrowdSim.cs` |
| The impact is weak | `SlowTime`, `BigHit` | `Feedback.cs` |
| The view is poor | `LiftHeight`, or the two 13s in `MoveCamera` | `Feedback.cs`, `Main.cs` |

If 15 minutes of play still isn't fun after a full round of tuning, stop and rethink the idea before going on.

- [ ] **Step 5: Commit**

```powershell
git add game
```
```powershell
git commit -m "feat: add impact effects and tune the smash"
```

---

### Task 8: Check a whole attempt

**Files:**
- Modify: only tuning values, if needed

- [ ] **Step 1: GATE 3, play ten full attempts**

Note the time, result and enemies dropped for each. In at least three, dive straight to the bottom. In the rest, try for the best score.

Pass if all of these hold:
- No attempt crashes, freezes or leaves the player stuck.
- Good attempts last 2 to 5 minutes.
- Careful play drops at least five times as many enemies as diving.

**Why diving gets its own check:** a simple bot that dived escaped in about 4 seconds, dropping 41 to 59 of 2,100 enemies. For now the score is meant to make that pointless. If real players still prefer to dive, stop and agree on a stronger rule before playtesting, such as survivors jumping down after you.

- [ ] **Step 2: Rerun the tests and commit any tuning**

```powershell
dotnet run --project tests
```
```powershell
git commit -am "tune: balance a full attempt"
```

---

### Task 9: Playtest with ten strangers

**Files:**
- Create: `docs/playtest-results.md`
- Create: `game/export_presets.cfg` (written by Godot)

- [ ] **Step 1: Make a Windows build**

In Godot, open `game`, choose Editor > Manage Export Templates and install them. Then choose Project > Export, add a preset named `Windows Desktop`, and close the window.

```powershell
New-Item -ItemType Directory -Force build
```
```powershell
& $godot --headless --path game --export-release "Windows Desktop" ../build/CollapsingTower.exe
```
Expected: `build` holds the `.exe` and a folder starting with `data_`. Testers need both, so zip the whole `build` folder.

- [ ] **Step 2: Try the zip on another PC**, or at least from another folder, and finish one attempt.

- [ ] **Step 3: Create `docs/playtest-results.md`**

```markdown
# Playtest results

Rules: testers are not friends or family. Give them the controls and nothing else. Watch and stay quiet.
"Again" means they started another attempt without being asked.

| # | Plays horde games? | Attempts | Again? | Best score | Where they got confused | Their words |
|---|---|---|---|---|---|---|
| 1 | | | | | | |
| 2 | | | | | | |
| 3 | | | | | | |
| 4 | | | | | | |
| 5 | | | | | | |
| 6 | | | | | | |
| 7 | | | | | | |
| 8 | | | | | | |
| 9 | | | | | | |
| 10 | | | | | | |

Again: __ of 10 (6 needed)
```

- [ ] **Step 4: GATE 4, run the ten sessions and decide**

- **6 or more started again:** plan the next stage, starting with the Cutter character and the first upgrades.
- **Fewer than 6:** fix the most common complaint and test once more with new people.
- **Fewer than 6 twice:** stop, and go back to the idea list.

- [ ] **Step 5: Commit**

```powershell
git add docs game/export_presets.cfg
```
```powershell
git commit -m "docs: record playtest results"
```

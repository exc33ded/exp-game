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

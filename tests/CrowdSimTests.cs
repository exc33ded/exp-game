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

    public static void EnemyHeadsStraightAcrossOpenFloor()
    {
        var c = new CrowdSim(TwoFloors(), 1);
        c.Spawn(0, 11, 11);
        Steps(c, 60 * 3, 51, 31); // the straight line rises 1 for every 2 across
        float off = MathF.Abs((c.Z[0] - 11) - (c.X[0] - 11) / 2);
        Check.That(off < 0.5f, "strayed " + off + " m from the straight line");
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

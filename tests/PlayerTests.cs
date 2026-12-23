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

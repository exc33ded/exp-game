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

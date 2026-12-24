using System;
using System.Diagnostics;
using CollapsingTower.Toys;

public static class ToyTests
{
    const float Dt = 1 / 60f;

    static void Clear(Toy toy) { for (int i = 0; i < toy.Swarm.Capacity; i++) toy.Swarm.Remove(i); toy.Refill = false; }

    public static void ThrownBodyKnocksOverAnother()
    {
        var s = new Swarm(4, 1);
        int a = s.Spawn(60, 60, 1), b = s.Spawn(63, 60, 1);
        s.Launch(a, 18, 3, 0, 0);
        for (int i = 0; i < 15; i++) s.Step(Dt, 60, 100, 0, 0);
        Check.That(s.State[b] != Body.Walking, "second body should be hit");
        Check.Equal(2, s.Knocked, "each counted once");
    }

    public static void HammerHitsInFrontNotBehind()
    {
        var toy = new HammerToy(1); Clear(toy);
        int front = toy.Swarm.Spawn(toy.X, toy.Z - 3, 1), back = toy.Swarm.Spawn(toy.X, toy.Z + 3, 1);
        toy.Step(Dt, new ToyInput { AimZ = -1, Hold = true });
        Check.Equal(Body.Flying, toy.Swarm.State[front], "front");
        Check.Equal(Body.Walking, toy.Swarm.State[back], "back");
    }

    public static void DominoRunsDownALineAndStopsAtAGap()
    {
        var toy = new DominoToy(1); Clear(toy);
        for (int i = 0; i < 20; i++) toy.Swarm.Spawn(toy.X, toy.Z - 3 - i, 1);
        int far = toy.Swarm.Spawn(toy.X, toy.Z - 3 - 20 - 6, 1);
        toy.Swarm.Step(Dt, toy.X, toy.Z, 0, 0); // sort them into cells without moving
        for (int i = 0; i < 5; i++) toy.Step(Dt, new ToyInput { AimZ = -1, Hold = true });
        for (int i = 0; i < 150; i++) toy.Step(Dt, new ToyInput { AimZ = -1 });
        Check.That(toy.Chain >= 20, "chain " + toy.Chain);
        Check.Equal(Body.Walking, toy.Swarm.State[far], "past the gap");
    }

    public static void SnowballGrowsThenBursts()
    {
        var toy = new SnowballToy(1); Clear(toy);
        for (int i = 0; i < 40; i++) toy.Swarm.Spawn(toy.X + toy.Swarm.Roll(-0.8f, 0.8f), toy.Z + toy.Swarm.Roll(-0.8f, 0.8f), 1);
        toy.Step(Dt, new ToyInput { AimZ = -1 });
        Check.Equal(40, toy.Riders.Count, "riders");
        float grown = toy.Radius;
        Check.That(grown > 1.2f, "radius " + grown);
        toy.Step(Dt, new ToyInput { AimZ = -1, Hold = true });
        Check.Equal(0, toy.Riders.Count, "riders after the burst");
        Check.That(toy.Radius < grown, "smaller after the burst");
        Check.Equal(40, toy.Kills, "nobody counted twice");
    }

    public static void EveryToyIsLivelyFromTheStart()
    {
        foreach (Toy toy in new Toy[] { new HammerToy(1), new DominoToy(1), new SnowballToy(1) })
        {
            int at5 = 0, most = 0; double slowest = 0;
            var total = Stopwatch.StartNew();
            for (int i = 0; i < 60 * 76 && !toy.Over; i++)
            {
                var one = Stopwatch.StartNew();
                toy.Step(Dt, ToyBot.Play(toy));
                slowest = Math.Max(slowest, one.Elapsed.TotalMilliseconds);
                most = Math.Max(most, toy.Hits);
                if (i == 300) at5 = toy.Kills;
            }
            string extra = toy is DominoToy d ? " best chain " + d.BestChain : toy is SnowballToy b ? " radius " + b.Radius.ToString("0.0") : "";
            Console.WriteLine($"     {toy.GetType().Name}: {at5} in 5s, {toy.Kills} total, level {toy.Level}, health {toy.Health}, lasted {Toy.RoundTime - toy.TimeLeft:0}s, score {toy.Score}, average {total.Elapsed.TotalMilliseconds / ((Toy.RoundTime - toy.TimeLeft) * 60):0.00} ms, slowest {slowest:0.0} ms{extra}");
            Check.That(at5 >= 30, toy.GetType().Name + " only had " + at5 + " knock-downs in 5 seconds");
        }
    }
}

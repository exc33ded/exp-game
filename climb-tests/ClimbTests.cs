using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using WatchingTower;

static class ClimbTests
{
    static Climb After(params Way[] ways) => new() { Finished = ways.ToList() };

    public static void Mirrors_the_most_used_way_and_breaks_ties_by_the_latest()
    {
        Check.Equal(null, After().Favourite, "no floors yet");
        foreach (Way a in Enum.GetValues<Way>())
            foreach (Way b in Enum.GetValues<Way>())
                Check.Equal(b, After(a, b).Favourite.Value, $"after {a}, {b}");
        Check.Equal(Way.Mind, After(Way.Mind, Way.Mind, Way.Heart).Favourite.Value, "most used wins");
    }

    public static void Challenges_what_was_avoided()
    {
        foreach (Way a in Enum.GetValues<Way>())
            foreach (Way b in Enum.GetValues<Way>())
            {
                var c = After(a, b).Challenges();
                Check.Equal(a == b ? 2 : 1, c.Count, $"choices after {a}, {b}");
                Check.That(!c.Contains(a) && !c.Contains(b), $"tested a used way after {a}, {b}");
            }
        Check.Equal(Way.Heart, After(Way.Heart, Way.Mind, Way.Might).Challenges().Single(), "all used equally, oldest is tested");
    }

    public static void Saving_and_loading_gives_back_the_same_climb()
    {
        string path = Path.Combine(Path.GetTempPath(), "climb-test-" + Guid.NewGuid() + ".json");
        try
        {
            var climb = After(Way.Heart, Way.Might);
            climb.Items.Add("letter"); climb.Facts.Add("lied"); climb.Draughts = 3; climb.Seed = 42;
            var save = new SaveData { Current = climb, MouseSpeed = 1.5f };
            save.Cards.Add("wren");
            save.Write(path); save.Write(path);
            var back = SaveData.Read(path, out string problem);
            Check.Equal(null, problem, "problem");
            Check.That(back.Current.Finished.SequenceEqual(climb.Finished) && back.Current.Items.Contains("letter")
                && back.Current.Facts.Contains("lied") && back.Current.Draughts == 3 && back.Current.Seed == 42
                && back.Cards.Contains("wren") && back.MouseSpeed == 1.5f, "something was lost");
        }
        finally { File.Delete(path); }
    }

    public static void A_damaged_save_is_kept_and_reported()
    {
        foreach (string bad in new[] { "{ broken", "", "null", "{\"Current\":{\"Finished\":[7]}}", "{\"Current\":{\"Items\":null}}" })
        {
            string path = Path.Combine(Path.GetTempPath(), "climb-test-" + Guid.NewGuid() + ".json");
            try
            {
                File.WriteAllText(path, bad);
                var save = SaveData.Read(path, out string problem);
                Check.That(problem != null && save.Current == null, "accepted: " + bad);
                Check.Equal(bad, File.ReadAllText(path + ".damaged"), "kept copy");
            }
            finally { File.Delete(path); File.Delete(path + ".damaged"); }
        }
    }
}

static class PuzzleTests
{
    public static void Every_orrery_can_be_solved_from_anywhere()
    {
        // From one start, count every position the wheels can reach.
        var p = new OrreryPuzzle(1);
        p.Goal[0] = -1; // never counts as solved, so every turn is allowed
        var seen = new HashSet<int>();
        var todo = new Queue<int>();
        int Key() => p.At[0] * 64 + p.At[1] * 8 + p.At[2];
        void Set(int k) { p.At[0] = k / 64; p.At[1] = k / 8 % 8; p.At[2] = k % 8; }
        seen.Add(Key()); todo.Enqueue(Key());
        while (todo.Count > 0)
        {
            int k = todo.Dequeue();
            for (int w = 0; w < 3; w++) { Set(k); p.Turn(w); if (seen.Add(Key())) todo.Enqueue(Key()); }
        }
        Check.Equal(512, seen.Count, "positions reachable");
        for (int seed = 0; seed < 500; seed++) Check.That(!new OrreryPuzzle(seed).Solved, "started solved, seed " + seed);
    }

    static (int, int) Key(WaterPuzzle p) => (p.Level[0] * 100 + p.Level[1] * 10 + p.Level[2], p.Stage);

    public static void The_water_can_always_be_finished()
    {
        foreach (bool deep in new[] { false, true })
        {
            // Replay every path of wheels, keeping one path per state.
            var paths = new Dictionary<(int, int), List<int>> { [Key(new WaterPuzzle(deep))] = new() };
            var todo = new Queue<List<int>>(paths.Values);
            WaterPuzzle Replay(IEnumerable<int> path) { var p = new WaterPuzzle(deep); foreach (int w in path) p.Turn(w); return p; }
            while (todo.Count > 0)
            {
                var path = todo.Dequeue();
                for (int w = 0; w < 3; w++)
                {
                    var next = path.Append(w).ToList();
                    var p = Replay(next);
                    if (!p.Solved && paths.TryAdd(Key(p), next)) todo.Enqueue(next);
                }
            }
            foreach (var path in paths.Values) Check.That(CanFinish(path, Replay), "stuck after " + string.Join(",", path));
        }
    }

    static bool CanFinish(List<int> start, Func<IEnumerable<int>, WaterPuzzle> replay)
    {
        var seen = new HashSet<(int, int)>();
        var todo = new Queue<List<int>>();
        todo.Enqueue(start);
        while (todo.Count > 0)
        {
            var path = todo.Dequeue();
            var p = replay(path);
            if (p.Solved) return true;
            if (!seen.Add(Key(p))) continue;
            for (int w = 0; w < 3; w++) todo.Enqueue(path.Append(w).ToList());
        }
        return false;
    }

    public static void Every_stone_can_be_balanced()
    {
        foreach (bool hard in new[] { false, true })
            for (int seed = 0; seed < 60; seed++)
            {
                var p = new ScalesPuzzle(seed, hard);
                Check.That(!p.Solved, "started level");
                bool found = false;
                for (int n = 0; n < Math.Pow(3, p.Weights.Length) && !found; n++)
                {
                    int k = n;
                    for (int i = 0; i < p.Side.Length; i++, k /= 3) p.Side[i] = k % 3 - 1;
                    found = p.Solved;
                }
                Check.That(found, "no answer for " + p.Stone);
            }
    }
}

static class FoeTests
{
    public static void A_foe_warns_then_strikes_then_rests()
    {
        var f = new Foe(FoeKind.Sentinel);
        Check.That(!f.Step(1, 1), "struck while asleep");
        f.Wake();
        for (int i = 0; i < 100 && f.State != FoeState.Windup; i++) f.Step(0.02f, 1);
        Check.Equal(FoeState.Windup, f.State, "state");
        float warned = 0;
        while (!f.Step(0.02f, 1)) { warned += 0.02f; Check.That(warned < 3, "never struck"); }
        Check.That(warned > 0.85f, "warning too short: " + warned);
        Check.Equal(FoeState.Recover, f.State, "after the blow");
    }

    public static void Armour_only_soaks_until_the_foe_is_open()
    {
        var f = new Foe(FoeKind.Sentinel);
        float closed = f.Hit(20);
        f.StaggerFor(1);
        Check.That(closed < 10 && f.Hit(20) == 20, "armour");
        while (f.State != FoeState.Dead) f.Hit(50);
        Check.Equal(0f, f.Hit(50), "damage after death");
        Check.That(!f.Step(5, 0), "a dead foe struck");
    }

    public static void Big_foes_mix_in_a_slam()
    {
        var f = new Foe(FoeKind.Weigher);
        f.Wake();
        int blows = 0, slams = 0;
        for (int i = 0; i < 3000 && blows < 6; i++) if (f.Step(0.02f, 1)) { blows++; if (f.Slam) slams++; }
        Check.Equal(2, slams, "slams in six blows");
    }
}

static class StoryTests
{
    static IEnumerable<Climb> AllClimbs()
    {
        foreach (Way a in Enum.GetValues<Way>())
            foreach (Way b in Enum.GetValues<Way>())
                foreach (bool lied in new[] { false, true })
                    foreach (int falls in new[] { 0, 1, 4 })
                    {
                        var c = new Climb { Finished = new() { a, b }, Falls = falls };
                        if (lied && b == Way.Heart) c.Facts.Add("lied");
                        yield return c;
                    }
    }

    /// Can any run of choices reach this result? Copies the facts so each path is separate.
    static bool Reaches(Func<Climb, Talk> open, Climb climb, string goal)
    {
        var todo = new Queue<List<int>>();
        var seen = new HashSet<string>();
        todo.Enqueue(new());
        while (todo.Count > 0)
        {
            var path = todo.Dequeue();
            var c = new Climb { Finished = climb.Finished.ToList(), Falls = climb.Falls, Facts = climb.Facts.ToHashSet() };
            Talk t = open(c);
            string did = null;
            foreach (int i in path) did = t.Choose(i);
            if (did == goal) return true;
            if (t.Over || !seen.Add(t.At + string.Join(",", c.Facts.OrderBy(f => f)))) continue;
            for (int i = 0; i < t.Choices.Count; i++) todo.Enqueue(path.Append(i).ToList());
        }
        return false;
    }

    public static void No_conversation_has_a_dead_end()
    {
        var talks = new List<Talk> { Story.Odran(new Climb()), Story.Wren(new Climb()) };
        foreach (var c in AllClimbs())
        {
            talks.Add(Story.Odran(c)); talks.Add(Story.Weigher(c)); talks.Add(Story.Questions(c, true)); talks.Add(Story.Questions(c, false));
            talks.Add(Story.Odran(new Climb { Finished = c.Finished.Take(1).ToList() }));
        }
        foreach (bool deep in new[] { false, true }) talks.Add(Story.Isaura(new Climb(), "tide", deep));
        foreach (var t in talks) Check.That(!t.BrokenLinks().Any(), "missing: " + string.Join(",", t.BrokenLinks()));
    }

    public static void Wren_needs_both_the_toy_and_the_letter()
    {
        foreach (var (facts, ok) in new[] { ("", false), ("toy", false), ("letter", false), ("toy letter", true) })
        {
            var c = new Climb { Facts = facts.Split(' ', StringSplitOptions.RemoveEmptyEntries).ToHashSet() };
            Check.Equal(ok, Reaches(Story.Wren, c, "heart"), "with: " + facts);
        }
    }

    public static void Isaura_can_be_helped_or_fooled()
    {
        foreach (bool deep in new[] { false, true })
        {
            Check.That(Reaches(c => Story.Isaura(c, "tide", deep), new Climb(), "heart"), "with the book");
            Check.That(Reaches(c => Story.Isaura(c, null, deep), new Climb(), "heart"), "by bluffing");
        }
    }

    public static void The_Weigher_always_has_a_true_answer()
    {
        foreach (var c in AllClimbs())
            foreach (bool hard in new[] { false, true })
                Check.That(Reaches(x => Story.Questions(x, hard), c, "heart"), $"{c.Finished[0]}, {c.Finished[1]}, hard {hard}");
    }

    public static void Every_climb_has_an_ending()
    {
        foreach (var c in AllClimbs())
            foreach (Way w in Enum.GetValues<Way>())
            {
                var done = new Climb { Finished = c.Finished.Append(w).ToList(), Facts = c.Facts };
                Check.That(done.Complete && Story.Epilogue(done).Length > 100 && Story.Title(done).Length > 3, "no ending");
            }
    }
}

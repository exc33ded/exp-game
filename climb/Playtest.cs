using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using WatchingTower;

/// Plays the whole game with real key and mouse events. Run with: -- --playtest=0 [--shots]
/// There are seven routes, 0 to 6, so they can run side by side. Route 6 also tries the menus, falling, saving and gifts.
public partial class Playtest : Node
{
    public Game G;
    bool shots;
    int shot;
    string step = "start";

    public override async void _Ready()
    {
        ProcessMode = ProcessModeEnum.Always;
        shots = OS.GetCmdlineUserArgs().Contains("--shots");
        try
        {
            await Wait(1.5f);
            await Shoot("title");
            var plans = new (Way First, Way Second, Way Third, bool Hard)[]
            {
                (Way.Mind, Way.Mind, Way.Mind, true), (Way.Might, Way.Might, Way.Might, true), (Way.Heart, Way.Heart, Way.Heart, true),
                (Way.Mind, Way.Might, Way.Heart, false), (Way.Heart, Way.Mind, Way.Might, false), (Way.Might, Way.Heart, Way.Mind, false),
                (Way.Might, Way.Mind, Way.Heart, false),
            };
            {
                var p = plans[G.PlaytestRoute];
                if (Extras) await Menus();
                await Climb(p.First, p.Second, p.Third, p.Hard);
                GD.Print($"PASS {p.First}, {p.Second}, {p.Third}{(p.Hard ? " (refused)" : "")}: {(int)G.Save.Completed} finished, {G.Save.Cards.Count} cards");
            }
            GD.Print("CARDS " + string.Join(" ", G.Save.Cards));
            GD.Print("PLAYTEST PASSED");
            GetTree().Quit();
        }
        catch (Exception e)
        {
            GD.Print($"PLAYTEST FAILED at {step}: {e.Message}\n  hero {G.Hero.GlobalPosition}, health {G.Hero.Health:0}, target {G.Hero.Target?.Prompt()}, room {G.Room?.GetType().Name}\n{e.StackTrace}");
            await Shoot("failed");
            GetTree().Quit(1);
        }
    }

    // ---------- hands ----------
    async Task Wait(float seconds) => await ToSignal(GetTree().CreateTimer(seconds), SceneTreeTimer.SignalName.Timeout);
    async Task Frame() => await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);

    static void Press(Key key, bool down) => Send(new InputEventKey { PhysicalKeycode = key, Keycode = key, Pressed = down });
    static void Mouse(MouseButton button, bool down) => Send(new InputEventMouseButton { ButtonIndex = button, Pressed = down });
    static void Send(InputEvent e) { Input.ParseInputEvent(e); Input.FlushBufferedEvents(); }
    async Task Tap(Key key) { Press(key, true); await Frame(); await Frame(); Press(key, false); await Frame(); }

    void Face(Vector3 at)
    {
        Vector3 to = at - G.Hero.Eye;
        float yaw = Mathf.Wrap(Mathf.Atan2(-to.X, -to.Z) - G.Hero.Yaw, -Mathf.Pi, Mathf.Pi);
        float pitch = Mathf.Atan2(to.Y, new Vector2(to.X, to.Z).Length()) - G.Hero.Pitch;
        Input.ParseInputEvent(new InputEventMouseMotion { ScreenRelative = new Vector2(-yaw, -pitch) / 0.0024f });
        Input.FlushBufferedEvents(); // or several steps in one frame would each turn the full amount
    }

    async Task Shoot(string name)
    {
        if (!shots) return;
        await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
        DirAccess.MakeDirRecursiveAbsolute("user://shots");
        GetViewport().GetTexture().GetImage().SavePng($"user://shots/{G.PlaytestRoute}-{shot++:00}-{name}.png");
    }

    async Task Until(Func<bool> done, float seconds, string what)
    {
        for (float t = 0; !done(); t += 1 / 60f) { if (t > seconds) throw new Exception("waited too long for " + what); await Frame(); }
    }

    async Task WalkTo(Vector3 to, float near = 0.6f, bool run = false)
    {
        if (run) Press(Key.Shift, true);
        Press(Key.W, true);
        try
        {
            await Until(() =>
            {
                Vector3 d = to - G.Hero.GlobalPosition; d.Y = 0;
                if (d.Length() < near) return true;
                Face(new Vector3(to.X, G.Hero.Eye.Y, to.Z));
                return false;
            }, 14, $"the walk to {to}");
        }
        finally { Press(Key.W, false); if (run) Press(Key.Shift, false); }
        await Frame();
    }

    /// Walks up to something and presses E, exactly as a player would.
    async Task DoUse(string text, float near = 1.9f)
    {
        step = text;
        Use u = G.Room.Uses.OrderBy(x => x.Where.DistanceTo(G.Hero.GlobalPosition)).FirstOrDefault(x => x.Prompt()?.Contains(text, StringComparison.OrdinalIgnoreCase) == true)
            ?? throw new Exception("nothing here offers: " + text + "\n  offers: " + string.Join(" | ", G.Room.Uses.Select(x => x.Prompt()).Where(p => p != null)));
        await WalkTo(u.Where, near);
        Face(u.Where);
        await Until(() => { Face(u.Where); return G.Hero.Target == u; }, 3, "the prompt: " + text);
        await Tap(Key.E);
    }

    async Task Say(params string[] lines)
    {
        foreach (string line in lines)
        {
            step = "say " + line;
            await Until(() => G.Hud.Talking, 2, "the conversation");
            int i = CurrentChoices().FindIndex(c => c.Contains(line, StringComparison.OrdinalIgnoreCase));
            if (i < 0) throw new Exception("no such reply. Offered: " + string.Join(" | ", CurrentChoices()));
            await Tap(Key.Key1 + i);
        }
    }

    System.Collections.Generic.List<string> CurrentChoices() => G.Hud.Replies;

    async Task Arrive<T>() where T : Room
    {
        step = "arrive at " + typeof(T).Name;
        await Until(() => G.Room is T && !G.Changing && !G.Hero.Frozen, 8, typeof(T).Name);
        await Wait(1.2f);
        await Shoot(typeof(T).Name);
        if (shots) GD.Print($"FPS {typeof(T).Name}: {Engine.GetFramesPerSecond()}");
    }

    /// Fights with sidesteps, wards and strikes. No cheating with health.
    async Task Fight()
    {
        step = "fight";
        for (float t = 0; t < 150; t += 1 / 60f)
        {
            await Frame();
            if (G.Room.Done || G.Hero.Health <= 0) break;
            Monster foe = G.Room.Foes.Where(f => f.Awake).OrderBy(f => f.GlobalPosition.DistanceTo(G.Hero.GlobalPosition)).FirstOrDefault();
            if (foe == null) { if (G.Room is Library && !G.Room.Done && t < 140) { Press(Key.W, false); continue; } break; }
            Vector3 to = foe.GlobalPosition - G.Hero.GlobalPosition; to.Y = 0;
            Face(foe.GlobalPosition + Vector3.Up * 1.1f);
            Press(Key.W, to.Length() > foe.Width + 1.3f);
            bool blow = foe.Brain.State == FoeState.Windup && foe.Brain.Timer < 0.2f;
            Mouse(MouseButton.Right, blow && !foe.Brain.Slam);
            if (blow && foe.Brain.Slam) await Tap(Key.Space);
            else if (!blow && to.Length() < foe.Width + 1.9f && (foe.Brain.Open || foe.Brain.Armour >= 1)) { Mouse(MouseButton.Left, true); await Frame(); Mouse(MouseButton.Left, false); }
            if (G.Hero.Health < 45 && G.Climb.Draughts > 0) await Tap(Key.F);
            if (G.Climb.Gift == Way.Might && G.Hero.GiftLeft <= 0 && to.Length() < 4) await Tap(Key.Q);
            if (shots && t > 1.5f && t < 1.52f) await Shoot("fight");
        }
        Press(Key.W, false); Mouse(MouseButton.Right, false);
        if (G.Hero.Health <= 0) throw new Exception("lost the fight");
    }

    // ---------- the route ----------
    bool Extras => G.PlaytestRoute == 6;

    async Task Click(string text)
    {
        step = "click " + text;
        await Wait(0.2f);
        var b = G.Hud.FindChildren("*", "Button", true, false).Cast<Button>().FirstOrDefault(x => x.IsVisibleInTree() && x.Text.StartsWith(text)) ?? throw new Exception("no button: " + text);
        Vector2 at = b.GetGlobalRect().GetCenter();
        if (!G.GetViewport().GetVisibleRect().HasPoint(at)) throw new Exception("button is off the screen: " + text);
        // Both halves in one frame: the real mouse moving in between would cancel the click.
        foreach (bool down in new[] { true, false })
            G.GetViewport().PushInput(new InputEventMouseButton { ButtonIndex = MouseButton.Left, Pressed = down, Position = at, GlobalPosition = at }, true);
        await Wait(0.2f);
    }

    async Task Menus()
    {
        await Click("Cards"); await Shoot("cards-empty"); await Click("Back");
        await Click("How to play"); await Shoot("help"); await Click("Back");
        await Click("Settings"); await Shoot("settings"); await Click("Back");
    }

    /// Loses a fight on purpose, then checks the floor starts again.
    async Task Fall()
    {
        await DoUse("Wake the sentinel", 3);
        await Until(() => G.Climb.Falls == 1, 60, "the fall");
        await Wait(0.5f); await Shoot("fall");
        await Until(() => G.Hero.Health == G.Hero.MaxHealth, 5, "healing");
        await Arrive<Orrery>();
        if (G.Room.Fighting) throw new Exception("the sentinel is still awake after a fall");
    }

    /// Pause, cards, quit to the title and continue from the saved file.
    async Task SaveAndContinue()
    {
        await Tap(Key.Tab); await Wait(0.3f); await Shoot("cards"); await Tap(Key.Tab);
        await Tap(Key.Escape); await Wait(0.3f);
        if (!GetTree().Paused) throw new Exception("not paused");
        await Shoot("pause");
        await Click("Keep climbing");
        if (GetTree().Paused || G.Hud.MenuOpen) throw new Exception("still paused");
        await Tap(Key.Escape);
        await Click("Save and return");
        G.Save = SaveData.Read(ProjectSettings.GlobalizePath($"user://playtest{G.PlaytestRoute}.json"), out string problem);
        if (problem != null || G.Climb?.Finished.Count != 1 || !G.Climb.Items.Contains("core")) throw new Exception("the save lost something: " + problem);
        await Click("Continue");
        await Arrive<Threshold>();
        await Moves();
    }

    /// Every way of moving must show the matching animation on the body.
    async Task Moves()
    {
        async Task Shows(string state)
        {
            step = "animation " + state;
            await Until(() => G.Hero.Body.State == state, 2, "the animation " + state);
        }
        await WalkTo(new Vector3(-6, 0, 6));
        Face(new Vector3(6, 1.6f, 6)); await Shows("idle"); await Shoot("anim-idle");
        Press(Key.W, true); await Shows("jog"); await Wait(0.3f); await Shoot("anim-jog");
        await Wait(0.3f);
        Press(Key.Shift, true); await Shows("run"); await Wait(0.35f); await Shoot("anim-run"); Press(Key.Shift, false);
        await Tap(Key.Space); await Shows("jump"); await Wait(0.12f); await Shoot("anim-jump");
        await Shows("fall"); await Wait(0.1f); await Shoot("anim-fall"); Press(Key.W, false);
        await Until(() => G.Hero.IsOnFloor(), 2, "landing"); await Shows("idle"); await Wait(0.5f);
        await WalkTo(new Vector3(0, 0, 5)); Face(new Vector3(0, 1.4f, 0));
        foreach (var (key, clip) in new[] { (Key.S, "back"), (Key.A, "strafe_l"), (Key.D, "strafe_r") })
        {
            Press(key, true); await Shows(clip); await Wait(0.3f); await Shoot("anim-" + clip); Press(key, false); await Shows("idle");
        }
        await Tap(Key.X);
        foreach (var (key, clip) in new[] { (Key.W, "walk"), (Key.S, "backwalk") })
        {
            Press(key, true); await Shows(clip); await Wait(0.4f); await Shoot("anim-" + clip); Press(key, false); await Shows("idle");
        }
        await Tap(Key.X);
        await WalkTo(new Vector3(6, 0, 7)); Face(new Vector3(-6, 1.6f, 7));
        for (int i = 1; i <= 3; i++)
        {
            Mouse(MouseButton.Left, true); await Frame(); Mouse(MouseButton.Left, false);
            await Wait(0.19f); await Shoot("anim-swing" + i); await Wait(0.24f);
        }
        await Wait(0.6f);
        Mouse(MouseButton.Right, true); await Wait(0.4f); await Shoot("anim-ward"); Mouse(MouseButton.Right, false);
        Press(Key.C, true); await Shows("crouch"); await Until(() => G.Hero.Body.HeadY() < 1.3f, 1, "the head to come down"); await Shoot("anim-crouch"); Press(Key.C, false);
        await Wait(0.5f);
        Press(Key.A, true); await Tap(Key.Shift); await Wait(0.14f); await Shoot("anim-dodge"); Press(Key.A, false);
        await Wait(0.6f);
        await WalkTo(new Vector3(0, 0, 5)); Face(new Vector3(0, 1.4f, 0)); // away from the wall, where the camera has room
        await Tap(Key.V); await Wait(0.5f); await Shoot("first-person");
        if (G.Hero.Body.Visible) throw new Exception("the body is still in view in first person");
        await Tap(Key.V); await Wait(0.5f);
        if (!G.Hero.Body.Visible) throw new Exception("the body did not come back");
    }

    async Task Climb(Way first, Way second, Way third, bool hard)
    {
        step = "new climb";
        G.NewClimb();
        await Arrive<Outside>();
        await WalkTo(new Vector3(0, 0, 16), run: true);
        await DoUse("Enter the tower", 2.4f);
        await Arrive<Threshold>();
        await DoUse("Talk to Odran", 2.4f);
        await Wait(0.8f); await Shoot("odran");
        await Say("How do I climb it", "I'm ready", "Take the draught");
        await DoUse("Climb to floor 1", 2.6f);
        await Arrive<Orrery>();
        if (Extras) await Fall();
        await Floor1(first);
        await Leave();
        if (Extras) await SaveAndContinue();
        await DoUse("Climb to floor 2", 2.6f);
        await Arrive<Library>();
        if (Extras)
        {
            await WalkTo(new Vector3(1.6f, 0, 7.4f));
            await WalkTo(new Vector3(3.6f, 0, 7.4f));
            await Tap(Key.Q);
            await DoUse("Take the ember draught", 1.4f);
            if (!G.Climb.Facts.Contains("cracked2")) throw new Exception("the cracked stone did not open");
            await WalkTo(new Vector3(4.8f, 0, 6.2f)); await WalkTo(new Vector3(0, 0, 6.2f));
        }
        await Floor2(second, first == second);
        await Leave();
        await DoUse("Climb to floor 3", 2.6f);
        await Arrive<Scales>();
        await Floor3(third, hard);
        if (G.Hero.GlobalPosition.Z < 2) // step round the post of the scales
        {
            float side = G.Hero.GlobalPosition.X < 0 ? -2.6f : 2.6f;
            await WalkTo(new Vector3(side, 0, G.Hero.GlobalPosition.Z)); await WalkTo(new Vector3(side, 0, 2));
        }
        await DoUse("Ride up to the Crown", 1.6f);
        await Arrive<Crown>();
        await Wait(4); await Shoot("crown");
        await DoUse("Touch the star", 2.8f);
        await Wait(0.6f); await Shoot("ending");
        if (G.Climb != null || !G.Hud.MenuOpen) throw new Exception("no ending");
    }

    async Task Leave()
    {
        if (!G.Room.Done) throw new Exception("the floor did not finish");
        await Wait(0.5f); await Shoot("done");
        await Tap(Key.Q); // every gift must work
        if (G.Hero.GiftLeft <= 0) throw new Exception("the gift did nothing");
        await Wait(0.4f); await Shoot("gift");
        if (G.Room is Library) { await WalkTo(new Vector3(0, 0, G.Hero.GlobalPosition.Z < 0 ? -1.2f : 2)); await WalkTo(new Vector3(0, 0, -4)); }
        else if (G.Room is Orrery) { await WalkTo(new Vector3(-7.6f, 0, 0)); await WalkTo(new Vector3(-5.6f, 0, -7)); }
        await DoUse("Ride the lift", 1.6f);
        await Arrive<Threshold>();
    }

    async Task Floor1(Way way)
    {
        if (way == Way.Mind)
        {
            await DoUse("star chart", 2.6f); // reading a chart is optional, but it must work
            // Find the shortest set of turns, then make them on the real wheels.
            int[] turns = null;
            for (int n = 0; n < 512 && turns == null; n++)
            {
                var p = new OrreryPuzzle(G.Climb.Seed);
                var t = new[] { n / 64, n / 8 % 8, n % 8 };
                for (int w = 2; w >= 0; w--) for (int k = 0; k < t[w] && !p.Solved; k++) p.Turn(w);
                if (p.Solved) turns = t;
            }
            await WalkTo(new Vector3(0, 0, 8));
            string[] names = { "teal wheel", "orange wheel", "rose wheel" };
            for (int w = 2; w >= 0; w--)
                for (int k = 0; k < turns[w] && !G.Room.Done; k++) await DoUse(names[w], 1.7f);
        }
        else if (way == Way.Might)
        {
            await DoUse("Wake the sentinel", 3);
            await Fight();
            await DoUse("sentinel's core", 1.4f);
            await WalkTo(new Vector3(-4, 0, 4)); await WalkTo(new Vector3(0, 0, 4));
            await DoUse("Set the sentinel's core", 1.6f);
        }
        else
        {
            await DoUse("Talk to Wren", 2.2f);
            await Say("stopped it on purpose", "What was above", "I'm sorry", "Goodbye");
            await WalkTo(new Vector3(5, 0, 7)); await WalkTo(new Vector3(0, 0, 8)); await WalkTo(new Vector3(-5, 0, 7)); await WalkTo(new Vector3(-8, 0, 0));
            await DoUse("wooden toy", 1.5f);
            await WalkTo(new Vector3(-3, 0, -7)); 
            await DoUse("letter", 1.5f);
            await WalkTo(new Vector3(-3, 0, -7)); await WalkTo(new Vector3(-8, 0, 0)); await WalkTo(new Vector3(-5, 0, 7)); await WalkTo(new Vector3(0, 0, 8)); await WalkTo(new Vector3(5, 0, 7));
            await DoUse("Talk to Wren", 2.2f);
            await Say("toy planet", "thinking of you", "a letter stuck", "planets only ever", "start it", "Watch the planets");
        }
    }

    async Task Floor2(Way way, bool deep)
    {
        if (way == Way.Mind)
        {
            await WalkTo(new Vector3(0, 0, 1)); await WalkTo(new Vector3(-1.5f, 0, -1.2f), 0.4f);
            string[] names = { "tall glass into", "middle glass into", "small glass into" };
            foreach (int w in deep ? new[] { 0, 1, 2, 1, 0, 1, 2 } : new[] { 0, 1, 2, 1 })
            {
                await WalkTo(new Vector3(-3.3f - w * 1.3f, 0, -1.25f), 0.25f);
                await DoUse(names[w], 1.6f);
                await Wait(0.3f);
                if (w == 1) await Shoot("water");
            }
        }
        else if (way == Way.Might)
        {
            await WalkTo(new Vector3(0, 0, 6.2f)); await WalkTo(new Vector3(-3.8f, 0, 6.2f));
            await DoUse("Wake the ink beasts", 3.6f);
            await Fight();
            if (G.Hero.GlobalPosition.Y < 0.9f) { await WalkTo(new Vector3(-4.8f, 0, 6.2f)); await WalkTo(new Vector3(0, 0, 6.2f)); }
        }
        else
        {
            bool bluff = !deep;
            await WalkTo(new Vector3(0, 0, 0)); await WalkTo(new Vector3(3, 0, -2));
            await DoUse("Talk to Isaura", 2);
            await Say("look like", "Nod", "Goodbye");
            await WalkTo(new Vector3(0, 0, -2)); await WalkTo(new Vector3(0, 0, -4.8f));
            await DoUse("title worn away", 2.1f);
            if (bluff) await Say("Put it back"); else await Say("Look inside", "Take it");
            await Back();
            await DoUse("Talk to Isaura", 2);
            if (bluff) await Say("Bluff", "moon leaned", "Of course", "Listen");
            else await Say("Is this your book", "Hand it over", "Elian", "Bow");
            await WalkTo(new Vector3(0, 0, -2));
        }
    }

    /// From the water by the shelves, round to a ramp and back onto the walkway.
    async Task Back()
    {
        if (G.Hero.GlobalPosition.Y < 0.9f)
        {
            float s = Mathf.Sign(G.Hero.GlobalPosition.X);
            await WalkTo(new Vector3(8 * s, 0, -3)); await WalkTo(new Vector3(8 * s, 0, 3)); await WalkTo(new Vector3(5 * s, 0, 6.2f)); await WalkTo(new Vector3(0, 0, 6.2f));
        }
        await WalkTo(new Vector3(0, 0, 0)); await WalkTo(new Vector3(3, 0, -2));
    }

    async Task Floor3(Way way, bool hard)
    {
        await WalkTo(new Vector3(2.6f, 0, 2)); await WalkTo(new Vector3(2.2f, 0, -1.5f), 0.8f);
        await DoUse("Face the Weigher", 3);
        await Wait(0.8f); await Shoot("weigher");
        await Say("And?", hard ? "I'll do this with" : "Test my " + way);
        if (way == Way.Heart)
        {
            await DoUse("Answer the Weigher", 3);
            for (int i = 0; i < 7 && G.Hud.Talking; i++)
            {
                // Answer truthfully from what this climb really did.
                int right = Enumerable.Range(0, CurrentChoices().Count).First(k => G.Hud.LeadsOn(k));
                await Tap(Key.Key1 + right);
                await Wait(0.1f);
            }
        }
        else if (way == Way.Might) await Fight();
        else
        {
            var p = new ScalesPuzzle(G.Climb.Seed, hard);
            for (int n = 0; n < 81 && !p.Solved; n++) { int k = n; for (int i = 0; i < p.Side.Length; i++, k /= 3) p.Side[i] = k % 3 - 1; }
            await WalkTo(new Vector3(3, 0, 1)); await WalkTo(new Vector3(3.8f, 0, 4.6f));
            for (int i = 0; i < p.Weights.Length; i++)
                for (int k = 0; k < (p.Side[i] == 1 ? 1 : p.Side[i] == -1 ? 2 : 0) && !G.Room.Done; k++)
                {
                    await WalkTo(new Vector3((i - (p.Weights.Length - 1) / 2f) * 1.7f, 0, 4.7f), 0.3f);
                    await DoUse($"Weight of {p.Weights[i]}:", 1.7f);
                    await Wait(0.2f);
                }
            await Shoot("scales");
        }
        await Wait(0.3f);
        if (!G.Room.Done) throw new Exception("the trial did not finish");
    }
}

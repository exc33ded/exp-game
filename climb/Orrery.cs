using Godot;
using WatchingTower;

/// Floor 1. Line up the planets, take the sentinel's core, or win Wren's trust.
public partial class Orrery : Room
{
    static readonly Vector3 Centre = new(0, 0, -1.5f);
    static readonly float[] Radius = { 2.2f, 3.3f, 4.4f }, Height = { 4.1f, 4.6f, 5.1f };
    static readonly string[] Names = { "Teal", "Orange", "Rose" };

    OrreryPuzzle puzzle;
    readonly Node3D[] orbits = new Node3D[3], wheels = new Node3D[3];
    readonly float[] angle = new float[3], wheelTurn = new float[3];
    MeshInstance3D sun;
    OmniLight3D sunLamp;
    Monster sentinel;

    public override int FloorNumber => 1;

    public override void Build()
    {
        Spawn = new Vector3(0, 0.1f, 9.2f);
        Objective = Story.Hint(1);
        puzzle = new OrreryPuzzle(Climb.Seed);
        Kit.Solid(Kit.Model("orrery", this));
        sun = Kit.Orb(this, 0.85f, new Color(0.45f, 0.2f, 0.08f), Centre + Vector3.Up * 4.9f, 0.25f);
        sunLamp = Kit.Lamp(this, Centre + new Vector3(0, 4.9f, 1.6f), new Color(1, 0.62f, 0.3f), 1.5f, 17, true);
        Kit.Lamp(this, new Vector3(0, 7, 6), new Color(0.75f, 0.8f, 1), 2.6f, 15);
        Kit.Motes(this, Kit.Brass, 8, 7);

        for (int i = 0; i < 3; i++)
        {
            Color c = Kit.Of((Way)i);
            orbits[i] = Kit.Model("orbit" + i, this, Centre + Vector3.Up * Height[i]);
            angle[i] = puzzle.At[i] * Mathf.Tau / 8;
            orbits[i].Rotation = new Vector3(0, angle[i], 0);
            Kit.Shaft(orbits[i], 0.05f, Height[i] - 0.1f, c, new Vector3(0, -Height[i] + 0.1f, Radius[i]), 0.55f);

            int w = i;
            var at = new Vector3((i - 1) * 2.3f, 0, 5.6f);
            wheels[i] = Kit.Model("lever", this, at);
            Kit.Orb(this, 0.1f, c, at + new Vector3(0, 1.2f, 0), 2);
            Kit.Block(this, new CylinderShape3D { Radius = 0.36f, Height = 1.1f }, at + Vector3.Up * 0.55f);
            AddUse(at + Vector3.Up * 1.1f, () => Fighting ? null : Done ? null : $"Turn the {Names[w].ToLower()} wheel", () => Turn(w));
        }

        // Eight counted posts on the floor, and three wall charts showing where each planet belongs.
        for (int n = 0; n < 8; n++)
        {
            float a = n * Mathf.Tau / 8;
            var way = new Vector3(Mathf.Sin(a), 0, Mathf.Cos(a));
            Vector3 at = Centre + way * 4.95f;
            Kit.Shape(this, new CylinderMesh { TopRadius = 0.26f, BottomRadius = 0.36f, Height = 0.4f, RadialSegments = 8 }, Kit.Matte(new Color(0.2f, 0.19f, 0.28f)), at + Vector3.Up * 0.2f);
            var stars = new Node3D { Position = at + Vector3.Up * 0.78f, Rotation = new Vector3(0, a, 0) };
            AddChild(stars);
            Kit.Stars(stars, n + 1, Kit.Pale, 0.05f, 0.18f);
        }
        float[] walls = { 155, 235, 35 };
        for (int i = 0; i < 3; i++)
        {
            float a = Mathf.DegToRad(walls[i]);
            var at = new Vector3(10.75f * Mathf.Cos(a), 2.6f, -10.75f * Mathf.Sin(a));
            var chart = new Node3D { Position = at, Rotation = new Vector3(0, Mathf.Atan2(-at.X, -at.Z), 0) };
            AddChild(chart);
            Color c = Kit.Of((Way)i);
            Kit.Shape(chart, new BoxMesh { Size = new Vector3(1.75f, 2.7f, 0.12f) }, Kit.Matte(new Color(0.05f, 0.05f, 0.13f)), Vector3.Zero);
            Kit.Shape(chart, new BoxMesh { Size = new Vector3(1.95f, 2.9f, 0.06f) }, Kit.Matte(Kit.Brass.Darkened(0.35f), 0.4f), Vector3.Back * -0.04f);
            Kit.Orb(chart, 0.3f, c, new Vector3(0, 0.65f, 0.12f));
            var ring = Kit.Shape(chart, new TorusMesh { InnerRadius = 0.46f, OuterRadius = 0.51f }, Kit.Glow(Kit.Brass, 0.6f), new Vector3(0, 0.65f, 0.12f));
            ring.Rotation = new Vector3(1.2f, 0.3f, 0);
            var stars = new Node3D { Position = new Vector3(0, -0.6f, 0.12f) };
            chart.AddChild(stars);
            Kit.Stars(stars, puzzle.Goal[i] + 1, Kit.Pale, 0.075f, 0.33f);
            Kit.Lamp(chart, new Vector3(0, 0.6f, 1.1f), c, 0.8f, 3.2f);
            int k = i;
            AddUse(at, () => Done ? null : "Study the star chart", () => G.Hud.Whisper($"The {Names[k].ToLower()} planet, above {Count(puzzle.Goal[k] + 1)}."), 4);
        }

        // Might
        if (!Climb.Items.Contains("core"))
        {
            sentinel = Monster.Make(this, FoeKind.Sentinel, new Vector3(-8, 0.05f, 2.4f), 1.2f);
            sentinel.Died = () =>
            {
                Vector3 at = sentinel.GlobalPosition; at.Y = 0.05f;
                AddPickup("core", "the sentinel's core", at + (Centre - at).Normalized() * 1.2f, 1.3f, () => { Climb.Items.Add("core"); G.GiveCard("core"); Objective = "Set the core into the base of the Orrery."; });
            };
            AddUse(() => IsInstanceValid(sentinel) ? sentinel.GlobalPosition + Vector3.Up * 1.6f : Vector3.Down * 50, () => IsInstanceValid(sentinel) && sentinel.Brain.State == FoeState.Asleep && !Done ? "Wake the sentinel and fight" : null,
                () => { G.GiveCard("sentinel"); sentinel.Brain.Wake(); G.Sound.Play("gears"); G.Hud.Toast("Left click: strike.  Right click: ward.  Tap Shift: dodge."); }, 3.6f);
        }
        AddUse(Centre + new Vector3(0, 1, 2.2f), () => Done || Fighting ? null : Climb.Items.Contains("core") ? "Set the sentinel's core into the Orrery" : "An empty socket. It needs a source of power", () =>
        {
            if (!Climb.Items.Contains("core")) { G.Sound.Play("locked"); return; }
            Kit.Model("core", this, Centre + new Vector3(0, 0.95f, 1.6f), size: 1.6f);
            Win(Way.Might);
        });

        // Heart
        AddPerson("wren", "Wren", new Vector3(7.4f, 0, 0.7f), -1.2f, () => Story.Wren(Climb));
        Kit.Lamp(this, new Vector3(6.6f, 2.6f, 1.2f), Kit.Of(Way.Heart), 1.4f, 5);
        if (!Climb.Facts.Contains("letter"))
            AddPickup("letter", "the letter jammed in the machine", Centre + new Vector3(1.6f, 0.02f, -2.6f), 1.1f, () => { Climb.Facts.Add("letter"); G.GiveCard("letter"); });
        if (!Climb.Facts.Contains("toy"))
            AddPickup("toy", "the wooden toy", new Vector3(-6.6f, 0.02f, -6.4f), 1.2f, () => { Climb.Facts.Add("toy"); G.GiveCard("toy"); });
        AddDraught(new Vector3(8.2f, 0.02f, 5), "draught1");
        AddLift(new Vector3(0, 0, -8.7f));
    }

    static string Count(int n) => n == 1 ? "one star" : n + " stars";

    void Turn(int wheel)
    {
        puzzle.Turn(wheel);
        wheelTurn[wheel] += Mathf.Tau / 8;
        G.Sound.Play("gears", 1 + wheel * 0.12f);
        string seen = "";
        for (int i = 0; i < 3; i++) seen += (i > 0 ? "     " : "") + $"{Names[i]}: {Count(puzzle.At[i] + 1)}{(puzzle.At[i] == puzzle.Goal[i] ? "  (matches)" : "")}";
        G.Hud.Toast(seen, 4);
        if (puzzle.Solved) Win(Way.Mind);
    }

    void Win(Way way)
    {
        sun.MaterialOverride = Kit.Glow(new Color(1, 0.6f, 0.22f), 2.4f);
        sunLamp.LightEnergy = 5;
        Kit.Burst(this, sun.GlobalPosition, Kit.Brass, 70, 8);
        Finish(way);
    }

    public override void Act(string what) { if (what == "heart") Win(Way.Heart); }

    public override void Tick(float dt)
    {
        for (int i = 0; i < 3; i++)
        {
            if (Done) angle[i] += dt * (0.5f - i * 0.13f);
            else angle[i] = Mathf.LerpAngle(angle[i], puzzle.At[i] * Mathf.Tau / 8, 1 - Mathf.Exp(-4 * dt));
            orbits[i].Rotation = new Vector3(0, angle[i], 0);
            wheels[i].Rotation = new Vector3(0, Mathf.LerpAngle(wheels[i].Rotation.Y, wheelTurn[i], 1 - Mathf.Exp(-6 * dt)), 0);
        }
    }
}

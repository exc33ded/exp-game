using System.Linq;
using Godot;
using WatchingTower;

/// Floor 2. The first floor that changes with the player: their favourite way runs deeper here.
public partial class Library : Room
{
    const float Walk = 1.2f, High = 0.95f;
    static readonly string[] Glass = { "tall", "middle", "small" };

    WaterPuzzle puzzle;
    MeshInstance3D water;
    readonly MeshInstance3D[] columns = new MeshInstance3D[3];
    readonly Node3D[] wheels = new Node3D[3], goals = new Node3D[3];
    readonly float[] shown = new float[3], wheelTurn = new float[3];
    string carrying;
    bool greatOne;

    public override int FloorNumber => 2;
    bool Deep(Way way) => Climb.Finished[0] == way;

    public override void Build()
    {
        Spawn = new Vector3(0, Walk + 0.1f, 8.6f);
        WaterLevel = High;
        Ambient = new Color(0.35f, 0.5f, 0.62f);
        Way first = Climb.Finished[0];
        Objective = Story.Hint(2) + $"  The tower expects more {first} from you.";
        Color mood = Kit.Of(first);
        Kit.Solid(Kit.Model("library", this));
        water = Kit.Shape(this, new CylinderMesh { TopRadius = 11.55f, BottomRadius = 11.55f, Height = 0.02f, RadialSegments = 64 }, new StandardMaterial3D
        {
            AlbedoColor = new Color(0.03f, 0.34f, 0.40f, 0.78f), Transparency = BaseMaterial3D.TransparencyEnum.Alpha, Roughness = 0.06f, MetallicSpecular = 0.7f,
            EmissionEnabled = true, Emission = new Color(0.01f, 0.12f, 0.15f), NormalEnabled = true, NormalScale = 0.35f, Uv1Triplanar = true, Uv1Scale = Vector3.One * 0.22f,
            NormalTexture = new NoiseTexture2D { Seamless = true, AsNormalMap = true, BumpStrength = 5, Noise = new FastNoiseLite { Frequency = 0.02f, FractalOctaves = 3 } },
        }, Vector3.Up * High);
        water.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
        Kit.Lamp(this, new Vector3(0, 7.8f, 3), new Color(1, 0.76f, 0.48f), 5, 18, true);
        Kit.Lamp(this, new Vector3(0, 3, -5.4f), mood, 2.2f, 9); // the room takes on the player's colour
        Kit.Lamp(this, new Vector3(6, 3.2f, -0.6f), Kit.Of(Way.Heart), 1.3f, 5);
        Kit.Lamp(this, new Vector3(-6, 2.6f, 4), Kit.Of(Way.Might), 1.5f, 6);
        Kit.Motes(this, new Color(0.5f, 0.9f, 1), 9, 8);

        // Mind: three glasses and three wheels on the left-hand walkway.
        puzzle = new WaterPuzzle(Deep(Way.Mind));
        for (int i = 0; i < 3; i++)
        {
            float x = -3.3f - i * 1.3f, tall = WaterPuzzle.Size[i] * 0.3f;
            var at = new Vector3(x, Walk, -2.75f);
            Kit.Shape(this, new CylinderMesh { TopRadius = 0.4f, BottomRadius = 0.4f, Height = tall + 0.1f }, new StandardMaterial3D { AlbedoColor = new Color(0.7f, 0.9f, 1, 0.16f), Transparency = BaseMaterial3D.TransparencyEnum.Alpha, Roughness = 0.05f }, at + Vector3.Up * (tall / 2 + 0.12f));
            foreach (float y in new[] { 0.06f, tall + 0.17f }) Kit.Shape(this, new CylinderMesh { TopRadius = 0.45f, BottomRadius = 0.45f, Height = 0.1f }, Kit.Matte(Kit.Brass.Darkened(0.3f), 0.35f), at + Vector3.Up * y);
            for (int n = 1; n < WaterPuzzle.Size[i]; n++) Kit.Shape(this, new BoxMesh { Size = new Vector3(n % 5 == 0 ? 0.3f : 0.16f, 0.015f, 0.02f) }, Kit.Glow(Kit.Pale, 0.8f), at + new Vector3(0, 0.12f + n * 0.3f, 0.4f));
            columns[i] = Kit.Shape(this, new CylinderMesh { TopRadius = 0.36f, BottomRadius = 0.36f, Height = 1 }, Kit.Glow(new Color(0.08f, 0.6f, 0.8f), 0.8f, 0.85f), at);
            shown[i] = puzzle.Level[i];
            goals[i] = Kit.Shape(this, new TorusMesh { InnerRadius = 0.42f, OuterRadius = 0.49f }, Kit.Glow(Kit.Of(null), 2.6f), at);
            Kit.Block(this, new CylinderShape3D { Radius = 0.42f, Height = 3 }, at + Vector3.Up * 1.5f);
            var wheelAt = new Vector3(x, Walk, -1.95f);
            wheels[i] = Kit.Model("lever", this, wheelAt, size: 0.8f);
            int w = i;
            AddUse(wheelAt + Vector3.Up * 0.95f, () => Done || Fighting ? null : $"Pour the {Glass[w]} glass into the {Glass[(w + 1) % 3]} one", () => Pour(w), 2.2f);
        }
        ShowGoals();

        // Might: the drain and what is living on it.
        foreach (var at in new[] { new Vector3(-6.4f, 0.1f, 3), new Vector3(-8.2f, 0.1f, 1.2f), new Vector3(-5.4f, 0.1f, 5.4f) }) Beast(FoeKind.InkBeast, at);
        AddUse(() => Foes.Count > 0 && IsInstanceValid(Foes[0]) ? Foes[0].GlobalPosition + Vector3.Up * 0.8f : Vector3.Down * 50,
            () => !Done && Foes.Count > 0 && Foes[0].Brain.State == FoeState.Asleep ? "Wake the ink beasts and fight" : null, WakeBeasts, 4.5f);

        // Heart
        AddPerson("isaura", "Isaura", new Vector3(5.6f, Walk, -1.9f), -0.8f, () => Story.Isaura(Climb, carrying, Deep(Way.Heart)), true);
        float[] shelves = { 24, 62, 118, 157 };
        for (int i = 0; i < Story.Books.Length; i++)
        {
            Book b = Story.Books[(i + Climb.Seed) % Story.Books.Length];
            float a = Mathf.DegToRad(shelves[i]);
            var at = new Vector3(9.55f * Mathf.Cos(a), 1.72f, -9.55f * Mathf.Sin(a));
            var book = Kit.Model("tidebook", this, at, Mathf.Atan2(-at.X, -at.Z), 1.1f);
            Kit.Lamp(this, at * new Vector3(0.93f, 1.1f, 0.93f), new Color(0.35f, 0.6f, 1), 0.9f, 2.6f);
            AddUse(at + Vector3.Up * 0.25f, () => Done || Fighting || carrying == b.Id ? null : "Read " + b.Title, () => G.Hud.StartTalk(Story.Read(Climb, b), "tidebook"));
        }
        AddDraught(new Vector3(7.4f, 0.05f, 5.2f), "draught2");
        AddCracked(new Vector3(2.2f, 0.02f, 9.6f), "cracked2");
        AddLift(new Vector3(0, Walk + 0.05f, -7.6f));
    }

    void Beast(FoeKind kind, Vector3 at)
    {
        var m = Monster.Make(this, kind, at, Mathf.Atan2(-at.X, -at.Z));
        m.Died = () => BeastDied(at);
    }

    void WakeBeasts()
    {
        G.GiveCard("inkbeast");
        foreach (var f in Foes) f.Brain.Wake();
        G.Sound.Play("growl");
    }

    void BeastDied(Vector3 at)
    {
        if (Foes.Any(f => f.Brain.State != FoeState.Dead)) { WakeBeasts(); return; }
        if (Deep(Way.Might) && !greatOne)
        {
            greatOne = true;
            G.Hud.Banner("The drain gurgles", "Something bigger was underneath", Kit.Of(Way.Might));
            G.Sound.Play("growl", 0.6f);
            GetTree().CreateTimer(1.6, false).Timeout += () =>
            {
                if (!IsInsideTree() || Done) return;
                Beast(FoeKind.GreatBeast, new Vector3(-7, 0.1f, 2.2f));
                Kit.Burst(this, new Vector3(-7, 1, 2.2f), new Color(0.2f, 0.15f, 0.5f), 80, 9);
                Foes[^1].Brain.Wake();
                G.Hud.Toast("When a red ring appears, jump.", 5);
            };
            return;
        }
        Finish(Way.Might, Deep(Way.Might));
    }

    void Pour(int wheel)
    {
        wheelTurn[wheel] += Mathf.Tau / 4;
        int stage = puzzle.Stage;
        if (puzzle.Turn(wheel) == 0) { G.Sound.Play("locked"); G.Hud.Toast("Nothing moves"); return; }
        G.Sound.Play("pour");
        if (puzzle.Solved) { Finish(Way.Mind, Deep(Way.Mind)); foreach (var g in goals) g.Visible = false; return; }
        if (puzzle.Stage != stage) { G.Sound.Play("chime"); G.Hud.Banner("The marks move", "The tower thinks you can do better", Kit.Of(Way.Mind)); }
        ShowGoals();
    }

    void ShowGoals()
    {
        for (int i = 0; i < 3; i++)
        {
            goals[i].Visible = puzzle.Goal[i] >= 0;
            goals[i].Position = new Vector3(goals[i].Position.X, Walk + 0.12f + puzzle.Goal[i] * 0.3f, goals[i].Position.Z);
        }
    }

    public override void Act(string what)
    {
        if (what.StartsWith("take_"))
        {
            carrying = what[5..];
            G.Sound.Play("pickup");
            if (carrying == "tide") G.GiveCard("tidebook");
            else G.Hud.Toast("You tuck the book under your arm");
        }
        else if (what == "drop") carrying = null;
        else if (what == "heart") Finish(Way.Heart, Deep(Way.Heart));
    }

    public override void Tick(float dt)
    {
        if (Done) WaterLevel = Mathf.MoveToward(WaterLevel, 0.06f, dt * 0.25f);
        water.Position = Vector3.Up * (WaterLevel + 0.015f * Mathf.Sin(Clock * 1.2f));
        ((StandardMaterial3D)water.MaterialOverride).Uv1Offset = new Vector3(Clock * 0.012f, 0, Clock * 0.008f);
        for (int i = 0; i < 3; i++)
        {
            shown[i] = Kit.Damp(shown[i], puzzle.Level[i], 5, dt);
            float h = Mathf.Max(0.01f, shown[i] * 0.3f);
            columns[i].Scale = new Vector3(1, h, 1);
            columns[i].Position = new Vector3(columns[i].Position.X, Walk + 0.12f + h / 2, columns[i].Position.Z);
            columns[i].Visible = shown[i] > 0.05f;
            wheels[i].Rotation = new Vector3(0, Mathf.LerpAngle(wheels[i].Rotation.Y, wheelTurn[i], 1 - Mathf.Exp(-6 * dt)), 0);
        }
    }
}

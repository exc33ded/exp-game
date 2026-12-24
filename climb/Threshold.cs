using Godot;
using WatchingTower;

/// The safe hall at the bottom. It changes colour with the climb.
public partial class Threshold : Room
{
    public override void Build()
    {
        Spawn = new Vector3(0, 0.1f, 9);
        Color mood = Kit.Of(Climb.Favourite);
        Kit.Solid(Kit.Model("threshold", this));
        var cone = new CylinderMesh { BottomRadius = 4.9f, TopRadius = 2.95f, Height = 0.78f, RadialSegments = 32 };
        Kit.Block(this, cone.CreateConvexShape(), new Vector3(0, 0.39f, -1));
        foreach (float x in new[] { -7.5f, 7.5f })
            Kit.Shape(this, new BoxMesh { Size = new Vector3(1.3f, 4.2f, 0.06f) }, Kit.Matte(mood.Darkened(0.45f)), new Vector3(x, 5, -2.2f));

        // Above each arch, one light for every floor finished that way.
        for (int i = 0; i < 3; i++)
        {
            float a = Mathf.DegToRad(90 - (i - 1) * 38);
            var at = new Vector3(11.2f * Mathf.Cos(a), 0, -11.2f * Mathf.Sin(a));
            Vector3 inward = -at.Normalized();
            Kit.Lamp(this, at + inward * 1.6f + Vector3.Up * 3, Kit.Of((Way)i), 2.2f, 7);
            var row = new Node3D { Position = at + inward * 0.5f + Vector3.Up * 5.8f, Rotation = new Vector3(0, Mathf.Atan2(inward.X, inward.Z), 0) };
            AddChild(row);
            if (Climb.Count((Way)i) > 0) Kit.Stars(row, Climb.Count((Way)i), Kit.Of((Way)i), 0.16f, 0.5f);
        }
        Kit.Lamp(this, new Vector3(0, 6.6f, 4), new Color(1, 0.78f, 0.52f).Lerp(mood, 0.35f), 5, 19, true);
        Kit.Lamp(this, new Vector3(0, 3.4f, -1), mood, 1.6f, 6);
        Kit.Motes(this, mood, 9, 6);
        Kit.Shaft(this, 0.75f, 6.5f, mood, new Vector3(0, 1.95f, -1), 0.09f);

        AddPerson("odran", "Odran", new Vector3(5.9f, 0, 2.6f), -0.9f, () => Story.Odran(Climb));
        int next = Climb.Floor;
        Objective = Climb.Facts.Contains("odran_gift") ? $"Turn the brass dial to climb to {Story.FloorName(next)}." : "Talk to Odran, or turn the brass dial to climb.";
        AddUse(new Vector3(0, 1.95f, -1), () => $"Climb to floor {next}: {Story.FloorName(next)}", () => { G.Sound.Play("gears"); G.GoTo(next); }, 3.2f);
        AddUse(new Vector3(0, 1.4f, 12), () => "The door has closed behind you", () => G.Sound.Play("locked"), 2.6f, false);
        G.Hero.Health = G.Hero.MaxHealth;
    }

    public override void Act(string what)
    {
        if (what != "draught") return;
        Climb.Draughts++;
        G.GiveCard("draught");
        Objective = $"Turn the brass dial to climb to {Story.FloorName(Climb.Floor)}.";
        G.Store();
    }
}

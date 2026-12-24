using System.Collections.Generic;
using Godot;
using WatchingTower;

/// Floor 3. The Weigher tests whatever the player has avoided, unless they refuse.
public partial class Scales : Room
{
    static readonly Vector3 Hub = new(0, 4.9f, -0.6f);

    Node3D beam, weigherTalk;
    Rig weigher;
    readonly Node3D[] pans = new Node3D[2];
    readonly List<Use> weightUses = new();
    Node3D[] weights;
    MeshInstance3D stone;
    ScalesPuzzle puzzle;
    Monster foe;
    Way? trial;
    bool hard;
    float tilt, lifted;

    public override int FloorNumber => 3;

    public override void Build()
    {
        Spawn = new Vector3(0, 0.1f, 8.8f);
        Objective = Story.Hint(3);
        Ambient = new Color(0.45f, 0.38f, 0.55f);
        Kit.Solid(Kit.Model("scales", this));
        Way light = Climb.Challenges()[0], heavy = Climb.Favourite.Value;
        Kit.Lamp(this, new Vector3(0, 9.5f, 1.5f), new Color(1, 0.8f, 0.6f), 6, 20, true);
        Kit.Lamp(this, new Vector3(-6, 3.4f, 2), Kit.Of(heavy), 3, 10);
        Kit.Lamp(this, new Vector3(6, 3.4f, 2), Kit.Of(light), 3, 10);
        Kit.Motes(this, Kit.Pale, 8, 9);

        beam = Kit.Model("beam", this, Hub);
        for (int i = 0; i < 2; i++) pans[i] = Kit.Model("pan", this, Hub);
        // Before the trial the pans show the climb: heavy with the habit, light with what was avoided.
        stone = Kit.Orb(pans[0], 0.75f, Kit.Of(heavy), Vector3.Up * -2);
        foreach (Way w in Climb.Challenges()) Kit.Orb(pans[1], 0.3f, Kit.Of(w), new Vector3(Climb.Challenges().Count == 1 ? 0 : w == light ? -0.45f : 0.45f, -2.35f, 0)).Name = "light" + w;
        tilt = 0.16f;

        weigherTalk = new Node3D { Position = new Vector3(0, 0, -4.4f) };
        AddChild(weigherTalk);
        weigher = Rig.Make("weigher", weigherTalk);
        Kit.Block(weigherTalk, new CylinderShape3D { Radius = 1, Height = 3 }, Vector3.Up * 1.5f);
        AddUse(new Vector3(0, 2.2f, -2.9f), () => Done || Fighting || !weigherTalk.Visible ? null : trial == Way.Heart ? "Answer the Weigher" : "Face the Weigher", () =>
        {
            G.GiveCard("weigher");
            G.Hud.StartTalk(trial == Way.Heart ? Story.Questions(Climb, hard) : Story.Weigher(Climb), "weigher");
        }, 4.2f);
        AddDraught(new Vector3(-8, 0.02f, 5), "draught3");
        AddCracked(new Vector3(7.6f, 0.02f, 5.6f), "cracked3");
        AddLift(new Vector3(0, 0, 6));
    }

    public override void Act(string what)
    {
        if (what == "heart") { Finish(Way.Heart); return; }
        string[] parts = what.Split('_');
        if (parts.Length != 2 || !System.Enum.TryParse(parts[1], out Way way)) return;
        ClearTrial();
        hard = parts[0] == "hard";
        trial = way;
        G.Hud.Banner($"The trial of {way}", hard ? "You refused the light pan. It will not go easy" : "The way you have avoided", Kit.Of(way));
        G.Sound.Play("chime", 0.6f);
        if (way == Way.Mind) StartWeights();
        else if (way == Way.Might) StartFight();
        else Objective = "Answer the Weigher truthfully.";
    }

    void ClearTrial()
    {
        if (weights == null) return;
        foreach (var w in weights) w.QueueFree();
        Uses.RemoveAll(weightUses.Contains);
        weightUses.Clear();
        weights = null; puzzle = null;
    }

    void StartWeights()
    {
        Objective = "Level the scales. Weights can go on either pan. Speak to the Weigher to change your trial.";
        puzzle = new ScalesPuzzle(Climb.Seed, hard);
        foreach (Node n in pans[1].GetChildren()) if (n.Name.ToString().StartsWith("light")) n.QueueFree();
        stone.MaterialOverride = Kit.Matte(new Color(0.3f, 0.27f, 0.36f));
        weights = new Node3D[puzzle.Weights.Length];
        for (int i = 0; i < weights.Length; i++)
        {
            int k = i;
            var at = new Vector3((i - (weights.Length - 1) / 2f) * 1.7f, 0, 3.2f);
            Kit.Shape(this, new CylinderMesh { TopRadius = 0.36f, BottomRadius = 0.45f, Height = 0.8f, RadialSegments = 8 }, Kit.Matte(new Color(0.22f, 0.2f, 0.3f)), at + Vector3.Up * 0.4f);
            Kit.Block(this, new CylinderShape3D { Radius = 0.4f, Height = 0.8f }, at + Vector3.Up * 0.4f);
            weights[i] = Kit.Model("weight" + i, this, at + Vector3.Up * 0.8f);
            weights[i].AddChild(new Label3D { Text = puzzle.Weights[i].ToString(), Position = new Vector3(0, 0.78f, 0), FontSize = 64, PixelSize = 0.004f, Billboard = BaseMaterial3D.BillboardModeEnum.Enabled, Modulate = Kit.Brass, OutlineSize = 16 });
            weightUses.Add(AddUse(at + Vector3.Up * 1.1f, () => Done || trial != Way.Mind ? null : $"Weight of {puzzle.Weights[k]}: " + (puzzle.Side[k] == 0 ? "put it on the right pan" : puzzle.Side[k] == 1 ? "move it to the left pan, with the stone" : "take it off"), () => MoveWeight(k), 2.6f));
        }
        G.Hud.Toast("The stone's weight is hidden. Only the tilt tells you.", 5);
    }

    void MoveWeight(int i)
    {
        puzzle.Move(i);
        int side = puzzle.Side[i];
        Node3D w = weights[i];
        w.Reparent(side == 0 ? this : pans[side < 0 ? 0 : 1], false);
        w.Position = side == 0 ? new Vector3((i - (weights.Length - 1) / 2f) * 1.7f, 0.8f, 3.2f)
            : new Vector3(Mathf.Cos(i * 1.57f + 0.8f) * 0.85f, -2.62f, Mathf.Sin(i * 1.57f + 0.8f) * 0.85f);
        G.Sound.Play("thump", 1.6f - i * 0.2f);
        if (puzzle.Solved) Finish(Way.Mind);
        else G.Hud.Toast(puzzle.Tilt < 0 ? "The stone's side is heavier" : "The right side is heavier");
    }

    void StartFight()
    {
        Objective = "Break the Weigher's guard.";
        weigherTalk.Visible = false;
        weigherTalk.GetChild<StaticBody3D>(1).GetChild<CollisionShape3D>(0).Disabled = true;
        foe = Monster.Make(this, FoeKind.Weigher, new Vector3(0, 0.05f, -4.4f), 0, hard);
        foe.Died = () => Finish(Way.Might);
        foe.Brain.Wake();
        G.Hud.Toast("Ward or sidestep the fist. When a red ring appears, jump.", 5);
    }

    public override void Tick(float dt)
    {
        float want = Done ? 0 : puzzle != null ? Mathf.Clamp(-puzzle.Tilt * 0.022f, -0.2f, 0.2f) : 0.16f;
        tilt = Kit.Damp(tilt, want + 0.006f * Mathf.Sin(Clock * 1.4f), 2.5f, dt);
        lifted = Kit.Damp(lifted, trial == Way.Might && !Done ? 5 : 0, 2, dt); // out of the way of the fight
        beam.Position = Hub + Vector3.Up * lifted;
        beam.Rotation = new Vector3(0, 0, tilt);
        for (int i = 0; i < 2; i++)
        {
            float s = i == 0 ? -4.6f : 4.6f;
            pans[i].Position = beam.Position + new Vector3(s * Mathf.Cos(tilt), s * Mathf.Sin(tilt) - 0.1f, 0);
        }
        // Turns its whole body to watch the player.
        Vector3 to = G.Hero.GlobalPosition - weigherTalk.GlobalPosition;
        weigher.Rotation = new Vector3(0, Mathf.LerpAngle(weigher.Rotation.Y, Mathf.Atan2(to.X, to.Z), 1 - Mathf.Exp(-1.5f * dt)), 0);
    }
}

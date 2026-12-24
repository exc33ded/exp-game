using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using WatchingTower;

/// One place in the tower. Each floor adds its own puzzle, foes and people.
public abstract partial class Room : Node3D
{
    public Game G;
    public readonly List<Use> Uses = new();
    public readonly List<Monster> Foes = new();
    public Vector3 Spawn;
    public float SpawnYaw, WaterLevel = -99;
    public string Objective = "";
    public Color Ambient = new(0.42f, 0.42f, 0.6f);
    public float AmbientEnergy = 0.55f;
    public bool Done { get; private set; }
    protected float Clock;

    Node3D lift;
    MeshInstance3D liftShaft;
    OmniLight3D liftLamp;

    public Climb Climb => G.Climb;
    public bool Fighting => Foes.Any(f => f.Awake);

    public abstract void Build();
    public virtual void Tick(float dt) { }
    /// What a conversation choice asked the room to do.
    public virtual void Act(string what) { }

    public override void _Process(double delta)
    {
        Clock += (float)delta;
        if (liftShaft is { Visible: true }) liftShaft.Transparency = 0.25f + 0.2f * Mathf.Sin(Clock * 2);
        Tick((float)delta);
    }

    // ---------- building ----------
    protected Use AddUse(Func<Vector3> at, Func<string> prompt, Action act, float range = 2.9f, bool matters = true)
    {
        var u = new Use { At = at, Prompt = prompt, Do = act, Range = range, Matters = matters };
        Uses.Add(u);
        return u;
    }

    protected Use AddUse(Vector3 at, Func<string> prompt, Action act, float range = 2.9f, bool matters = true) => AddUse(() => at, prompt, act, range, matters);

    protected Person AddPerson(string file, string name, Vector3 at, float turn, Func<Talk> talk, bool floats = false)
    {
        var p = Person.Make(this, file, at, turn, floats);
        AddUse(() => p.GlobalPosition + Vector3.Up * 1.4f, () => Fighting ? null : "Talk to " + name, () =>
        {
            G.GiveCard(file);
            G.Hud.StartTalk(talk(), file);
        }, 3.4f);
        return p;
    }

    /// Something lying about that can be picked up once.
    protected Node3D AddPickup(string model, string name, Vector3 at, float size, Action taken, Func<bool> ready = null)
    {
        var holder = new Node3D { Position = at };
        AddChild(holder);
        Kit.Model(model, holder, size: size);
        Kit.Lamp(holder, new Vector3(0, 0.6f, 0.3f), Kit.Brass, 0.7f, 2.2f);
        Use u = null;
        u = AddUse(() => holder.GlobalPosition + Vector3.Up * 0.25f, () => ready == null || ready() ? "Take " + name : null, () =>
        {
            Uses.Remove(u);
            G.Sound.Play("pickup");
            Kit.Burst(this, holder.GlobalPosition + Vector3.Up * 0.3f, Kit.Brass, 16, 2);
            holder.QueueFree();
            taken();
            G.Store();
        });
        return holder;
    }

    protected void AddDraught(Vector3 at, string fact)
    {
        if (Climb.Facts.Contains(fact)) return;
        AddPickup("draught", "the ember draught", at, 0.9f, () => { Climb.Facts.Add(fact); Climb.Draughts++; G.GiveCard("draught"); });
    }

    /// Cracked stone hiding a draught. Only the Gift of Force opens it.
    protected void AddCracked(Vector3 at, string fact)
    {
        if (Climb.Facts.Contains(fact)) return;
        var pile = new Node3D { Position = at };
        AddChild(pile);
        var random = new Random(8);
        for (int i = 0; i < 9; i++)
        {
            var block = Kit.Shape(pile, new BoxMesh { Size = new Vector3(0.5f, 0.42f, 0.5f) }, Kit.Matte(new Color(0.4f, 0.37f, 0.45f)), new Vector3((i % 3 - 1) * 0.52f, 0.22f + i / 3 * 0.44f, 0));
            block.Rotation = new Vector3(0, (float)random.NextDouble() * 0.4f - 0.2f, (float)random.NextDouble() * 0.12f);
        }
        for (int i = 0; i < 3; i++) Kit.Shape(pile, new BoxMesh { Size = new Vector3(0.05f, 0.5f, 0.02f) }, Kit.Glow(Kit.Of(Way.Might), 1.5f), new Vector3(i * 0.35f - 0.35f, 0.5f + 0.2f * i, 0.28f)).Rotation = new Vector3(0, 0, 0.6f - i * 0.5f);
        Kit.Block(pile, new BoxShape3D { Size = new Vector3(1.6f, 1.4f, 0.6f) }, Vector3.Up * 0.7f);
        AddUse(at + Vector3.Up * 0.8f, () => !IsInstanceValid(pile) ? null : Climb.Gift == Way.Might ? "Cracked stone. Use your gift (Q)" : "Cracked stone. Something with Force could break this", () => { }, 2.6f);
        cracked.Add((pile, () => AddDraught(at, fact)));
    }

    readonly List<(Node3D Pile, Action Open)> cracked = new();

    protected void AddLift(Vector3 at)
    {
        lift = Kit.Model("lift", this, at);
        Kit.Block(this, new CylinderShape3D { Radius = 1.3f, Height = 0.12f }, at + Vector3.Up * 0.06f);
        liftShaft = Kit.Shaft(this, 1.15f, 9, Kit.Of(null), at + Vector3.Up * 0.1f);
        liftShaft.Visible = false;
        liftLamp = Kit.Lamp(this, at + Vector3.Up * 2, Kit.Of(null), 0, 8);
        AddUse(at + Vector3.Up * 1.1f, () => Fighting ? null : Done ? Climb.Complete ? "Ride up to the Crown" : "Ride the lift down to Odran" : "The lift is still", () =>
        {
            if (Done) { G.Sound.Play("gears"); G.GoTo(Climb.Complete ? 4 : 0); }
            else G.Sound.Play("locked");
        }, 2.6f);
    }

    /// The floor is won. Writes it down, hands out rewards and starts the lift.
    protected void Finish(Way way, bool deep = false)
    {
        if (Done) return;
        Done = true;
        Climb.Finish(way);
        foreach (var f in Foes) f.Retire();
        Color c = Kit.Of(way);
        liftShaft.MaterialOverride = Tinted(liftShaft.MaterialOverride, c);
        liftShaft.Visible = true;
        liftLamp.LightColor = c; liftLamp.LightEnergy = 2.5f;
        Objective = "The way up is open. Find the light.";
        G.Sound.Play("win");
        G.Hero.Dress();
        G.Hud.Banner("The way is open", $"The tower wrote down: {way}", c);
        if (Climb.Finished.Count == 1) G.GiveCard(Story.GiftCard(way));
        if (deep && Climb.Items.Add("pearl")) { G.GiveCard("pearl"); G.Hero.Health = G.Hero.MaxHealth; }
        G.Store();
    }

    static Material Tinted(Material material, Color c)
    {
        var m = (StandardMaterial3D)material.Duplicate();
        m.AlbedoColor = new Color(c, m.AlbedoColor.A); m.Emission = c;
        return m;
    }

    public void Gift(Way gift)
    {
        Vector3 at = G.Hero.GlobalPosition + Vector3.Up;
        Kit.Burst(this, at, Kit.Of(gift), 50, 8);
        switch (gift)
        {
            case Way.Mind:
                foreach (Use u in Uses.Where(u => u.Matters && u.Prompt() != null)) Shine(u);
                G.Hud.Toast("What matters shines");
                break;
            case Way.Might:
                G.Sound.Play("slam"); G.Hero.Shake(1);
                foreach (var f in Foes.ToList())
                {
                    Vector3 away = f.GlobalPosition - G.Hero.GlobalPosition;
                    if (away.Length() > 7 || f.Brain.State == FoeState.Dead) continue;
                    f.TakeHit(12, false); f.Brain.StaggerFor(1.8f); f.Push(away, 11);
                }
                foreach (var (pile, open) in cracked.ToList())
                {
                    if (pile.GlobalPosition.DistanceTo(G.Hero.GlobalPosition) > 6) continue;
                    Kit.Burst(this, pile.GlobalPosition + Vector3.Up * 0.6f, Kit.Pale, 60, 6);
                    cracked.Remove((pile, open)); pile.QueueFree(); open();
                }
                break;
            default:
                G.Hud.Whisper(Story.Echo(FloorNumber));
                break;
        }
    }

    public virtual int FloorNumber => 0;

    void Shine(Use u)
    {
        var m = Kit.Glow(Kit.Of(Way.Mind), 3);
        m.NoDepthTest = true;
        m.ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded;
        var orb = Kit.Shape(this, new SphereMesh { Radius = 0.09f, Height = 0.18f }, m, Vector3.Zero);
        orb.GlobalPosition = u.Where;
        var t = orb.CreateTween();
        t.TweenProperty(orb, "scale", Vector3.One * 1.8f, 0.4).SetTrans(Tween.TransitionType.Sine);
        t.TweenInterval(5);
        t.TweenProperty(orb, "scale", Vector3.One * 0.01f, 0.6);
        t.TweenCallback(Callable.From(orb.QueueFree));
    }
}

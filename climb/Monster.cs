using Godot;
using WatchingTower;

/// The body of one enemy: it moves, warns, strikes and falls over. Foe decides when.
public partial class Monster : CharacterBody3D
{
    public Game G;
    public Foe Brain;
    public string Title;
    public float Width;
    public System.Action Died;

    Rig rig;
    OmniLight3D warning;
    MeshInstance3D slamRing;
    StandardMaterial3D flash;
    float size, time, flashLeft, dead, facing, knock;
    Vector3 knockWay;
    bool beast, retired;

    public static Monster Make(Room room, FoeKind kind, Vector3 at, float turn, bool hard = false)
    {
        var (file, title, size, width) = kind switch
        {
            FoeKind.Sentinel => ("sentinel", "The Brass Sentinel", 1f, 0.9f),
            FoeKind.InkBeast => ("inkbeast", "Ink Beast", 0.9f, 0.75f),
            FoeKind.GreatBeast => ("inkbeast", "The Unfinished Story", 1.8f, 1.6f),
            _ => ("weigher", "The Weigher", 1f, 1.1f),
        };
        var m = new Monster { G = room.G, Brain = new Foe(kind, hard), Title = title, size = size, Width = width, facing = turn, beast = file == "inkbeast" };
        room.AddChild(m);
        m.Position = at;
        m.CollisionLayer = 4; m.CollisionMask = 1 | 2 | 4;
        m.FloorMaxAngle = Mathf.DegToRad(50);
        float tall = Mathf.Max(width * 2.2f, 1.7f);
        m.AddChild(new CollisionShape3D { Shape = new CapsuleShape3D { Radius = kind == FoeKind.GreatBeast ? width * 1.1f : width * 0.8f, Height = tall }, Position = Vector3.Up * tall / 2 });
        m.rig = Rig.Make(file, m, size: size);
        m.flash = new StandardMaterial3D { AlbedoColor = new Color(1, 1, 1, 0), Transparency = BaseMaterial3D.TransparencyEnum.Alpha, ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded };
        foreach (var mesh in m.rig.Skins) mesh.MaterialOverlay = m.flash;
        m.warning = Kit.Lamp(m, new Vector3(0, tall * 0.7f, width + 0.3f), Kit.Of(Way.Might), 0, 6);
        m.slamRing = Kit.Shape(m, new TorusMesh { InnerRadius = 0.94f, OuterRadius = 1 }, Kit.Glow(Kit.Of(Way.Might), 2), Vector3.Up * 0.1f);
        m.slamRing.Visible = false;
        room.Foes.Add(m);
        return m;
    }

    public bool Awake => Brain.State is not (FoeState.Asleep or FoeState.Dead) && !retired;

    public override void _PhysicsProcess(double delta)
    {
        float dt = (float)delta;
        time += dt;
        if (retired || Brain.State == FoeState.Dead) { FallOver(dt); return; }
        Vector3 to = G.Hero.GlobalPosition - GlobalPosition;
        float height = to.Y; to.Y = 0;
        float far = to.Length();
        bool busy = G.Hero.Frozen; // enemies wait during menus and conversations
        if (Brain.State != FoeState.Asleep && !busy)
        {
            if (Brain.State is FoeState.Chase || Brain.State == FoeState.Windup && Brain.Timer > Brain.WindupTime * 0.35f)
                facing = Mathf.LerpAngle(facing, Mathf.Atan2(to.X, to.Z), 1 - Mathf.Exp(-6 * dt));
            if (Brain.Step(dt, Mathf.Abs(height) < 2.2f ? far : 99)) Land(far, height, to);
        }
        Vector3 walk = Brain.State == FoeState.Chase && !busy && far > Brain.Reach * 0.7f ? to / Mathf.Max(far, 0.01f) * Brain.Speed : Vector3.Zero;
        if (beast && walk != Vector3.Zero) walk *= 0.4f + 1.2f * Mathf.Max(0, Mathf.Sin(time * 7)); // beasts move in lurches
        knock = Mathf.Max(0, knock - 14 * dt);
        Velocity = new Vector3(walk.X, IsOnFloor() ? -1 : Velocity.Y - 18 * dt, walk.Z) + knockWay * knock;
        if (IsOnFloor()) Kit.StepUp(this, walk * dt);
        MoveAndSlide();
        Pose(dt, walk.Length() > 0.1f);
    }

    void Land(float far, float height, Vector3 to)
    {
        G.Sound.Play(Brain.Slam ? "slam" : "thump", beast ? 1.2f : 0.9f);
        float reach = Brain.Slam ? Brain.Reach * 1.5f : Brain.Reach;
        if (Brain.Slam) { Kit.Burst(G.Room, GlobalPosition + Vector3.Up * 0.3f, Kit.Of(Way.Might), 40, 9); G.Hero.Shake(0.8f); }
        if (far > reach + 0.3f || Mathf.Abs(height) > 2.2f) return;
        var ahead = new Vector3(Mathf.Sin(facing), 0, Mathf.Cos(facing));
        if (!Brain.Slam && far > Width && ahead.Dot(to.Normalized()) < 0.5f) return; // stepped out of the way
        if (G.Hero.Hurt(Brain.Damage, Brain.Slam)) { Brain.StaggerFor(2.2f); Kit.Burst(G.Room, GlobalPosition + Vector3.Up * 1.5f, Kit.Brass); }
    }

    public void TakeHit(float damage, bool heavy)
    {
        bool open = Brain.Open;
        float done = Brain.Hit(damage);
        flashLeft = 0.12f;
        Vector3 chest = GlobalPosition + Vector3.Up * (beast ? 0.9f * size : 1.7f);
        Kit.Burst(G.Room, chest, beast ? new Color(0.25f, 0.2f, 0.6f) : Kit.Brass, open || beast ? 26 : 8, open ? 5 : 3);
        G.Sound.Play(open || beast ? "hit" : "clang", (float)GD.RandRange(0.9, 1.1));
        if (!open && Brain.Armour < 1 && done < damage * 0.6f) G.Hud.Toast("Its armour holds. Strike just after it swings.");
        if (heavy) Push((GlobalPosition - G.Hero.GlobalPosition), beast ? 6 : 2);
        if (Brain.State == FoeState.Dead) { G.Sound.Play("fall"); Died?.Invoke(); }
    }

    public void Push(Vector3 way, float force) { way.Y = 0; knockWay = way.Normalized(); knock = force; }

    /// The floor was finished another way, so this foe loses interest and leaves.
    public void Retire() { if (Brain.State != FoeState.Dead) retired = true; }

    void FallOver(float dt)
    {
        dead += dt;
        CollisionLayer = 0; CollisionMask = 1;
        warning.LightEnergy = 0; slamRing.Visible = false; flash.AlbedoColor = new Color(1, 1, 1, 0);
        rig.Play(retired ? "sleep" : "die", 1, 0.1f);
        if (dead > 2.6f) rig.Position += Vector3.Down * dt * 0.8f;
        if (dead > 6) { G.Room.Foes.Remove(this); QueueFree(); }
    }

    void Pose(float dt, bool walking)
    {
        flashLeft -= dt;
        flash.AlbedoColor = new Color(1, 1, 1, flashLeft > 0 ? 0.3f : 0);
        float up = Brain.State == FoeState.Windup ? 1 - Mathf.Clamp(Brain.Timer / Brain.WindupTime, 0, 1) : 0;
        warning.LightEnergy = Kit.Damp(warning.LightEnergy, up * 5, 14, dt);
        slamRing.Visible = Brain.State == FoeState.Windup && Brain.Slam;
        slamRing.Scale = Vector3.One * Brain.Reach * 1.5f;
        rig.Rotation = new Vector3(0, facing, 0);
        rig.Position = beast ? new Vector3(-Mathf.Sin(facing), 0, -Mathf.Cos(facing)) * 0.35f * size : Vector3.Zero;

        string blow = Brain.Slam ? "slam" : "hit";
        switch (Brain.State)
        {
            case FoeState.Asleep: rig.Play("sleep"); break;
            case FoeState.Stagger: rig.Play("stagger", 1, 0.08f); break;
            // The raised arm is timed to the warning, and starts down just before the blow lands.
            case FoeState.Windup when Brain.Timer < 0.09f: rig.Play(blow, 1, 0.04f); break;
            case FoeState.Windup: rig.Play(Brain.Slam ? "slamwind" : "wind", 1 / Brain.WindupTime, 0.12f); break;
            case FoeState.Recover when rig.Now == blow && rig.Player.IsPlaying(): break;
            default: rig.Play(walking ? "walk" : "idle", walking ? Mathf.Clamp(Brain.Speed / (beast ? 1.6f * size : 1.3f), 0.8f, 2.4f) : 1, 0.2f); break;
        }
    }
}

using Godot;

/// Someone you can talk to. Turns to face you and gestures while speaking.
public partial class Person : Node3D
{
    public Game G;
    public bool Floats;
    Rig rig;
    float time, home, baseY;

    public static Person Make(Room room, string file, Vector3 at, float turn, bool floats = false)
    {
        var p = new Person { G = room.G, Floats = floats, home = turn, baseY = at.Y };
        room.AddChild(p);
        p.Position = at;
        p.Rotation = new Vector3(0, turn, 0);
        p.rig = Rig.Make(file, p);
        if (!floats) Kit.Block(p, new CapsuleShape3D { Radius = 0.45f, Height = 1.8f }, Vector3.Up * 0.9f);
        return p;
    }

    public override void _Process(double delta)
    {
        float dt = (float)delta;
        time += dt;
        Vector3 to = G.Hero.GlobalPosition - GlobalPosition;
        bool near = new Vector2(to.X, to.Z).Length() < 6;
        Rotation = new Vector3(0, Mathf.LerpAngle(Rotation.Y, near ? Mathf.Atan2(to.X, to.Z) : home, 1 - Mathf.Exp(-3.5f * dt)), 0);
        if (Floats) Position = new Vector3(Position.X, baseY + 0.12f + 0.08f * Mathf.Sin(time * 1.1f), Position.Z);
        rig.Play(near && G.Hud.Talking ? "talk" : "idle", 1, 0.35f);
    }
}

using System;
using Godot;
using WatchingTower;

/// The top. The loose blocks finally settle, in the colours of this climb.
public partial class Crown : Room
{
    MeshInstance3D star;

    public override void Build()
    {
        Spawn = new Vector3(0, 0.1f, 7.5f);
        Objective = "Touch the star.";
        Ambient = new Color(0.45f, 0.45f, 0.75f);
        Kit.Sky(this, -14);
        Kit.Shape(this, new CylinderMesh { TopRadius = 10, BottomRadius = 9, Height = 1, RadialSegments = 48 }, Kit.Matte(new Color(0.3f, 0.28f, 0.38f)), Vector3.Down * 0.5f);
        Kit.Block(this, new CylinderShape3D { Radius = 10, Height = 1 }, Vector3.Down * 0.5f);
        var random = new Random(Climb.Seed);
        for (int i = 0; i < 28; i++)
        {
            float a = Mathf.Tau * i / 28;
            Way way = Climb.Finished[i % 3];
            float tall = 2.2f + (float)random.NextDouble() * 2.6f;
            var home = new Vector3(Mathf.Sin(a) * 9.4f, tall / 2, Mathf.Cos(a) * 9.4f);
            var block = Kit.Shape(this, new BoxMesh { Size = new Vector3(1.95f, tall, 0.8f) }, Kit.Matte(new Color(0.42f, 0.4f, 0.5f).Lerp(Kit.Of(way), 0.12f)), home * 2.6f + Vector3.Up * (6 + 10 * (float)random.NextDouble()));
            block.Rotation = new Vector3((float)random.NextDouble() * 3, (float)random.NextDouble() * 3, 0);
            Kit.Shape(block, new BoxMesh { Size = new Vector3(1.3f, 0.07f, 0.84f) }, Kit.Glow(Kit.Of(way), 1.8f), Vector3.Up * (tall / 2 - 0.3f));
            Kit.Block(this, new BoxShape3D { Size = new Vector3(2.2f, 8, 0.8f) }, new Vector3(home.X, 4, home.Z), new Vector3(0, a, 0));
            var t = block.CreateTween().SetParallel();
            float wait = 0.8f + i * 0.13f;
            t.TweenProperty(block, "position", home, 1.7).SetDelay(wait).SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.InOut);
            t.TweenProperty(block, "rotation", new Vector3(0, a, 0), 1.7).SetDelay(wait).SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.InOut);
            if (i % 4 == 0) t.TweenCallback(Callable.From(() => G.Sound.Play("thump", 0.8f, -10))).SetDelay(wait + 1.6f);
        }
        for (int i = 0; i < 3; i++)
            Kit.Shape(this, new CylinderMesh { TopRadius = 1.9f - i * 0.45f, BottomRadius = 1.9f - i * 0.45f, Height = 0.18f, RadialSegments = 32 }, Kit.Matte(new Color(0.5f, 0.47f, 0.55f)), new Vector3(0, 0.09f + i * 0.18f, -2));
        Color c = Kit.Of(Climb.Favourite);
        star = Kit.Orb(this, 0.42f, c, new Vector3(0, 1.9f, -2), 3);
        Kit.Shaft(this, 0.5f, 60, c, new Vector3(0, 1.9f, -2), 0.12f);
        Kit.Lamp(this, new Vector3(0, 2.6f, -0.9f), c, 5, 16, true);
        Kit.Motes(this, c, 9, 6);
        AddUse(new Vector3(0, 1.8f, -2), () => "Touch the star", () => G.End(), 3.4f);
    }

    public override void Tick(float dt)
    {
        star.Position = new Vector3(0, 1.9f + 0.12f * Mathf.Sin(Clock * 1.3f), -2);
        star.Rotation = new Vector3(0, Clock, 0);
    }
}

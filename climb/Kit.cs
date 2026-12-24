using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using WatchingTower;

/// Small builders shared by the rooms.
public static class Kit
{
    public static readonly Color Brass = new(0.95f, 0.72f, 0.38f), Pale = new(0.9f, 0.86f, 0.8f), Night = new(0.02f, 0.02f, 0.055f);

    public static Color Of(Way? way) => way switch
    {
        Way.Mind => new Color(0.12f, 0.75f, 0.88f),
        Way.Might => new Color(1f, 0.36f, 0.1f),
        Way.Heart => new Color(1f, 0.24f, 0.52f),
        _ => new Color(1f, 0.75f, 0.42f),
    };

    static NoiseTexture2D grain, bumps;

    public static Node3D Model(string name, Node parent, Vector3 at = default, float turn = 0, float size = 1)
    {
        var scene = GD.Load<PackedScene>($"res://models/{name}.glb");
        var node = scene.Instantiate<Node3D>();
        parent.AddChild(node);
        node.Position = at;
        node.Rotation = new Vector3(0, turn, 0);
        node.Scale = Vector3.One * size;
        foreach (var mesh in Meshes(node)) Weather(mesh.Mesh);
        return node;
    }

    public static IEnumerable<MeshInstance3D> Meshes(Node node)
    {
        if (node is MeshInstance3D m) yield return m;
        foreach (Node child in node.GetChildren())
            foreach (var found in Meshes(child)) yield return found;
    }

    /// Gives flat stone and wood some grain, so close-up walls do not look like plastic.
    static void Weather(Mesh mesh)
    {
        grain ??= Noise(false); bumps ??= Noise(true);
        for (int i = 0; i < mesh.GetSurfaceCount(); i++)
        {
            if (mesh.SurfaceGetMaterial(i) is not StandardMaterial3D m || m.Uv1Triplanar) continue;
            string name = m.ResourceName.ToLowerInvariant();
            if (!name.Contains("stone") && !name.Contains("rock") && !name.Contains("wood")) continue;
            m.Uv1Triplanar = true;
            m.Uv1WorldTriplanar = name.Contains("stone") || name.Contains("rock");
            m.Uv1Scale = Vector3.One * 0.35f;
            m.AlbedoTexture = grain;
            m.AlbedoColor = m.AlbedoColor.Lightened(0.08f);
            m.NormalEnabled = true;
            m.NormalTexture = bumps;
            m.NormalScale = 0.55f;
        }
    }

    static NoiseTexture2D Noise(bool normal) => new()
    {
        Width = 512, Height = 512, Seamless = true, GenerateMipmaps = true, AsNormalMap = normal, BumpStrength = 5,
        Noise = new FastNoiseLite { Frequency = 0.012f, FractalOctaves = 5, Seed = 3 },
        ColorRamp = normal ? null : new Gradient { Colors = new[] { new Color(0.62f, 0.62f, 0.62f), Colors.White }, Offsets = new[] { 0.2f, 0.75f } },
    };

    public static StandardMaterial3D Glow(Color color, float energy = 1.6f, float alpha = 1) => new()
    {
        AlbedoColor = new Color(color, alpha), EmissionEnabled = true, Emission = color, EmissionEnergyMultiplier = energy,
        Transparency = alpha < 1 ? BaseMaterial3D.TransparencyEnum.Alpha : BaseMaterial3D.TransparencyEnum.Disabled,
    };

    public static StandardMaterial3D Matte(Color color, float rough = 0.85f) => new() { AlbedoColor = color, Roughness = rough };

    public static MeshInstance3D Shape(Node parent, Mesh mesh, Material material, Vector3 at)
    {
        var m = new MeshInstance3D { Mesh = mesh, MaterialOverride = material, Position = at };
        parent.AddChild(m);
        return m;
    }

    public static MeshInstance3D Orb(Node parent, float r, Color color, Vector3 at, float energy = 1.6f) =>
        Shape(parent, new SphereMesh { Radius = r, Height = r * 2, RadialSegments = 20, Rings = 10 }, Glow(color, energy), at);

    /// A soft upright shaft of light.
    public static MeshInstance3D Shaft(Node parent, float r, float height, Color color, Vector3 at, float alpha = 0.16f)
    {
        var m = Glow(color, 0.9f, alpha);
        m.CullMode = BaseMaterial3D.CullModeEnum.Disabled;
        m.ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded;
        m.BlendMode = BaseMaterial3D.BlendModeEnum.Add;
        var shaft = Shape(parent, new CylinderMesh { TopRadius = r, BottomRadius = r, Height = height, CapTop = false, CapBottom = false }, m, at + Vector3.Up * height / 2);
        shaft.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
        return shaft;
    }

    public static OmniLight3D Lamp(Node parent, Vector3 at, Color color, float energy, float range, bool shadow = false)
    {
        var l = new OmniLight3D { Position = at, LightColor = color, LightEnergy = energy, OmniRange = range, ShadowEnabled = shadow, OmniAttenuation = 1.1f };
        parent.AddChild(l);
        return l;
    }

    /// Walls and floors you can bump into, taken straight from the model.
    public static void Solid(Node3D model)
    {
        foreach (var mesh in Meshes(model).ToList())
        {
            var body = new StaticBody3D();
            body.AddChild(new CollisionShape3D { Shape = mesh.Mesh.CreateTrimeshShape() });
            mesh.AddChild(body);
        }
    }

    public static StaticBody3D Block(Node parent, Shape3D shape, Vector3 at, Vector3 turn = default)
    {
        var body = new StaticBody3D { Position = at, Rotation = turn };
        body.AddChild(new CollisionShape3D { Shape = shape });
        parent.AddChild(body);
        return body;
    }

    /// Groups of small stars that can be counted from across a room.
    public static void Stars(Node3D parent, int count, Color color, float size, float gap)
    {
        int top = count > 4 ? (count + 1) / 2 : count, low = count - top;
        for (int i = 0; i < count; i++)
        {
            bool upper = i < top;
            int n = upper ? top : low, k = upper ? i : i - top;
            var at = new Vector3((k - (n - 1) / 2f) * gap, low == 0 ? 0 : upper ? gap / 2 : -gap / 2, 0);
            Shape(parent, new SphereMesh { Radius = size, Height = size * 2, RadialSegments = 8, Rings = 4 }, Glow(color, 2), at);
        }
    }

    /// Night sky for the outdoor rooms: stars, a moon and a sea of cloud.
    public static void Sky(Node parent, float cloudHeight)
    {
        var random = new Random(4);
        float R(float a, float b) => a + (float)random.NextDouble() * (b - a);
        Scatter(parent, new SphereMesh { Radius = 0.5f, Height = 1, RadialSegments = 6, Rings = 3 }, Glow(new Color(0.9f, 0.92f, 1), 2.5f), 420, _ =>
        {
            float turn = R(0, Mathf.Tau), up = R(-0.05f, 1.35f);
            var at = new Vector3(Mathf.Cos(turn) * Mathf.Cos(up), Mathf.Sin(up), Mathf.Sin(turn) * Mathf.Cos(up)) * 330;
            return new Transform3D(Basis.Identity.Scaled(Vector3.One * R(0.6f, 2.1f)), at);
        });
        Scatter(parent, new SphereMesh { Radius = 1, Height = 2, RadialSegments = 20, Rings = 10 }, Matte(new Color(0.42f, 0.42f, 0.66f), 1), 170, _ =>
        {
            float turn = R(0, Mathf.Tau), far = R(34, 170), s = R(6, 15);
            return new Transform3D(Basis.Identity.Scaled(new Vector3(s * 1.5f, s * 0.5f, s * 1.2f)), new Vector3(Mathf.Cos(turn) * far, cloudHeight + R(-4, 3), Mathf.Sin(turn) * far));
        });
        Orb(parent, 24, new Color(1, 0.88f, 0.7f), new Vector3(90, 95, -260), 1.1f).CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
        parent.AddChild(new DirectionalLight3D { RotationDegrees = new Vector3(-42, 28, 0), LightColor = new Color(0.62f, 0.7f, 1), LightEnergy = 0.9f, ShadowEnabled = true, DirectionalShadowMaxDistance = 90 });
    }

    static void Scatter(Node parent, Mesh mesh, Material material, int count, Func<int, Transform3D> place)
    {
        var multi = new MultiMesh { TransformFormat = MultiMesh.TransformFormatEnum.Transform3D, Mesh = mesh, InstanceCount = count };
        for (int i = 0; i < count; i++) multi.SetInstanceTransform(i, place(i));
        parent.AddChild(new MultiMeshInstance3D { Multimesh = multi, MaterialOverride = material, CastShadow = GeometryInstance3D.ShadowCastingSetting.Off });
    }

    static ArrayMesh slash;

    /// The bright arc a weapon leaves behind. It fades in a fifth of a second.
    public static void Slash(Node3D parent, Vector3 at, float tilt, Color color)
    {
        if (slash == null)
        {
            var t = new SurfaceTool();
            t.Begin(Mesh.PrimitiveType.Triangles);
            const int Steps = 18;
            void Corner(int i, bool outer)
            {
                float u = i / (float)Steps, a = Mathf.Lerp(-1.25f, 1.25f, u);
                t.SetColor(new Color(1, 1, 1, outer ? u * u : 0));
                t.AddVertex(new Vector3(Mathf.Sin(a), 0, -Mathf.Cos(a)) * (outer ? 2.05f : 1.15f));
            }
            for (int i = 0; i < Steps; i++)
                foreach (var (k, outer) in new[] { (i, false), (i, true), (i + 1, true), (i, false), (i + 1, true), (i + 1, false) }) Corner(k, outer);
            slash = t.Commit();
        }
        var m = Glow(color.Lightened(0.3f), 1.5f, 0.75f);
        m.VertexColorUseAsAlbedo = true;
        m.ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded;
        m.BlendMode = BaseMaterial3D.BlendModeEnum.Add;
        m.CullMode = BaseMaterial3D.CullModeEnum.Disabled;
        var arc = Shape(parent, slash, m, at);
        arc.Rotation = new Vector3(-0.3f, 0, tilt); // dips forward, so it is not seen edge-on from behind
        arc.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
        var fade = arc.CreateTween();
        fade.TweenProperty(m, "albedo_color:a", 0f, 0.2);
        fade.TweenCallback(Callable.From(arc.QueueFree));
    }

    /// A quick burst of sparks that cleans itself up.
    public static void Burst(Node parent, Vector3 at, Color color, int amount = 24, float speed = 4)
    {
        var p = new CpuParticles3D
        {
            Amount = amount, OneShot = true, Explosiveness = 0.95f, Lifetime = 0.7, Direction = Vector3.Up, Spread = 180,
            InitialVelocityMin = speed * 0.4f, InitialVelocityMax = speed, ScaleAmountMin = 0.4f, ScaleAmountMax = 1,
            Mesh = new BoxMesh { Size = Vector3.One * 0.07f, Material = Glow(color, 2) },
        };
        parent.AddChild(p);
        p.GlobalPosition = at;
        p.Emitting = true;
        p.Finished += p.QueueFree;
    }

    /// Slow motes of light drifting in a room.
    public static void Motes(Node parent, Color color, float radius, float height)
    {
        parent.AddChild(new CpuParticles3D
        {
            Amount = 60, Lifetime = 9, Preprocess = 9, EmissionShape = CpuParticles3D.EmissionShapeEnum.Box, EmissionBoxExtents = new Vector3(radius, height / 2, radius),
            Position = Vector3.Up * height / 2, Gravity = Vector3.Up * 0.03f, Direction = Vector3.Up, Spread = 180, InitialVelocityMin = 0.03f, InitialVelocityMax = 0.16f,
            Mesh = new SphereMesh { Radius = 0.014f, Height = 0.028f, RadialSegments = 4, Rings = 2, Material = Glow(color, 1.6f) },
        });
    }

    /// Lifts a walking body over a low ledge. Returns how far it rose, so a camera can smooth it.
    public static float StepUp(CharacterBody3D body, Vector3 motion, float highest = 0.42f)
    {
        if (motion.LengthSquared() < 0.00001f) return 0;
        var hit = body.MoveAndCollide(motion, true);
        if (hit == null || hit.GetNormal().Y > 0.64f || hit.GetCollider() is CharacterBody3D) return 0;
        Transform3D from = body.GlobalTransform, up = from.Translated(Vector3.Up * highest);
        Vector3 reach = motion + motion.Normalized() * 0.12f;
        if (body.TestMove(from, Vector3.Up * highest) || body.TestMove(up, reach)) return 0;
        body.GlobalTransform = up.Translated(reach);
        var ground = body.MoveAndCollide(Vector3.Down * highest);
        float rise = body.GlobalPosition.Y - from.Origin.Y;
        if (ground != null && ground.GetNormal().Y > 0.64f && rise > 0.02f) return rise;
        body.GlobalTransform = from;
        return 0;
    }

    public static float Damp(float from, float to, float speed, float dt) => Mathf.Lerp(from, to, 1 - Mathf.Exp(-speed * dt));
}

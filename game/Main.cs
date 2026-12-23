using System;
using System.Collections.Generic;
using System.Linq;
using CollapsingTower;
using Godot;

/// Draws the run and passes input to it. Holds no game rules.
public partial class Main : Node3D
{
    const int EnemiesPerFloor = 700;
    const int FloatsPerInstance = 16; // 12 for the transform, 4 for the colour

    static readonly Color[] FloorColours = { new Color(0.35f, 0.55f, 0.75f), new Color(0.45f, 0.65f, 0.45f), new Color(0.75f, 0.6f, 0.4f) };
    static readonly Color Pillar = new Color(0.2f, 0.2f, 0.25f), Cracked = new Color(0.95f, 0.35f, 0.2f), Enemy = new Color(0.8f, 0.2f, 0.45f);

    Run run;
    MultiMesh tiles, enemies;
    float[] tileData, enemyData;
    Camera3D camera;
    MeshInstance3D player;
    Feedback feedback;
    float yaw;
    PlayerInput pressed; // jump, dash and smash wait here until the next step

    bool bench;
    float benchTime;
    readonly List<double> frameTimes = new List<double>();

    public override void _Ready()
    {
        bench = OS.GetCmdlineUserArgs().Contains("--bench");
        int perFloor = bench ? 2000 : EnemiesPerFloor;

        tiles = AddMultiMesh(new BoxMesh { Size = new Vector3(1.9f, 0.5f, 1.9f) }, FloorGrid.TileCount * Run.FloorCount, out tileData);
        enemies = AddMultiMesh(new CapsuleMesh { Radius = 0.4f, Height = 1.4f, RadialSegments = 8, Rings = 2 }, perFloor * Run.FloorCount, out enemyData);

        var playerMaterial = new StandardMaterial3D { AlbedoColor = new Color(1, 0.9f, 0.3f) };
        player = new MeshInstance3D { Mesh = new CapsuleMesh { Radius = 0.45f, Height = 1.8f, Material = playerMaterial } };
        AddChild(player);
        camera = new Camera3D { Fov = 65, Far = 300 };
        AddChild(camera);
        AddChild(new DirectionalLight3D { RotationDegrees = new Vector3(-55, 35, 0), LightEnergy = 0.8f });
        AddChild(new WorldEnvironment
        {
            Environment = new Godot.Environment
            {
                BackgroundMode = Godot.Environment.BGMode.Color,
                BackgroundColor = new Color(0.08f, 0.08f, 0.12f),
                AmbientLightSource = Godot.Environment.AmbientSource.Color,
                AmbientLightColor = Colors.White,
                AmbientLightEnergy = 0.35f,
            }
        });

        feedback = new Feedback();
        AddChild(feedback);

        if (bench) DisplayServer.WindowSetVsyncMode(DisplayServer.VSyncMode.Disabled);
        else Input.MouseMode = Input.MouseModeEnum.Captured;
        run = new Run(perFloor, (int)(GD.Randi() % 100000));
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (bench) return;
        if (e is InputEventMouseMotion motion && Input.MouseMode == Input.MouseModeEnum.Captured) yaw -= motion.Relative.X * 0.003f;
        else if (e is InputEventMouseButton { Pressed: true, ButtonIndex: MouseButton.Left })
        {
            if (Input.MouseMode == Input.MouseModeEnum.Captured) pressed.Smash = true;
            else Input.MouseMode = Input.MouseModeEnum.Captured;
        }
        else if (e is InputEventKey { Pressed: true, Echo: false } key)
        {
            if (key.PhysicalKeycode == Key.Space) pressed.Jump = true;
            if (key.PhysicalKeycode == Key.Shift) pressed.Dash = true;
            if (key.PhysicalKeycode == Key.R) run = new Run(EnemiesPerFloor, (int)(GD.Randi() % 100000));
            if (key.PhysicalKeycode == Key.Escape) Input.MouseMode = Input.MouseModeEnum.Visible;
        }
    }

    public override void _Process(double delta)
    {
        // ponytail: one step per frame, capped. Use a fixed step with smoothing if movement ever varies by machine.
        float dt = MathF.Min((float)delta, 1 / 30f);
        run.Step(dt * feedback.TimeScale, bench ? BenchInput(delta) : ReadInput());
        feedback.Track(dt, run);
        pressed = default(PlayerInput);
        DrawTiles();
        DrawEnemies();
        MoveCamera();
    }

    PlayerInput ReadInput()
    {
        float right = Axis(Key.D, Key.A), forward = Axis(Key.W, Key.S);
        float sin = MathF.Sin(yaw), cos = MathF.Cos(yaw);
        PlayerInput input = pressed;
        input.MoveX = right * cos - forward * sin;
        input.MoveZ = -right * sin - forward * cos;
        return input;
    }

    static float Axis(Key plus, Key minus) =>
        (Input.IsPhysicalKeyPressed(plus) ? 1 : 0) - (Input.IsPhysicalKeyPressed(minus) ? 1 : 0);

    void DrawTiles()
    {
        int n = 0;
        for (int f = run.Player.Floor; f < Run.FloorCount; f++) // floors above the player are hidden
            for (int t = 0; t < FloorGrid.TileCount; t++)
            {
                FloorGrid grid = run.Floors[f];
                if (!grid.IsSolid(t)) continue;
                Color colour = grid.IsPillar(t) ? Pillar : grid.IsCracked(t) ? Cracked : FloorColours[f];
                if ((t % FloorGrid.Size + t / FloorGrid.Size) % 2 == 0) colour = colour.Darkened(0.08f);
                Put(tileData, n++, FloorGrid.CentreX(t), FloorGrid.FloorY(f) - 0.25f, FloorGrid.CentreZ(t), colour);
            }
        foreach (FallingTile t in run.Falling)
            Put(tileData, n++, FloorGrid.CentreX(t.Tile), t.Y - 0.25f, FloorGrid.CentreZ(t.Tile), Cracked);
        tiles.Buffer = tileData;
        tiles.VisibleInstanceCount = n;
    }

    void DrawEnemies()
    {
        int n = 0;
        CrowdSim crowd = run.Crowd;
        for (int i = 0; i < crowd.Count; i++)
        {
            if (crowd.State[i] == EnemyState.Dead) continue;
            bool falling = crowd.State[i] == EnemyState.Falling;
            if (!falling && crowd.Floor[i] < run.Player.Floor) continue;
            float hop = !falling && crowd.Floor[i] == run.Player.Floor ? MathF.Abs(MathF.Sin(run.Time * 9 + i)) * 0.25f : 0;
            Put(enemyData, n++, crowd.X[i], crowd.Y[i] + 0.7f + hop, crowd.Z[i], Enemy.Lightened(i % 5 * 0.07f));
        }
        enemies.Buffer = enemyData;
        enemies.VisibleInstanceCount = n;
    }

    void MoveCamera()
    {
        var at = new Vector3(run.Player.X, run.Player.Y + 0.9f, run.Player.Z);
        player.Position = at;
        camera.Position = at + new Vector3(MathF.Sin(yaw) * 13, 13 + feedback.CameraLift, MathF.Cos(yaw) * 13);
        camera.LookAt(at);
        camera.Position += feedback.Shake;
    }

    /// Each instance is three rows of the transform (axes, then position), then the colour.
    static void Put(float[] data, int index, float x, float y, float z, Color colour)
    {
        int i = index * FloatsPerInstance;
        data[i] = 1; data[i + 1] = 0; data[i + 2] = 0; data[i + 3] = x;
        data[i + 4] = 0; data[i + 5] = 1; data[i + 6] = 0; data[i + 7] = y;
        data[i + 8] = 0; data[i + 9] = 0; data[i + 10] = 1; data[i + 11] = z;
        data[i + 12] = colour.R; data[i + 13] = colour.G; data[i + 14] = colour.B; data[i + 15] = 1;
    }

    MultiMesh AddMultiMesh(PrimitiveMesh mesh, int capacity, out float[] data)
    {
        mesh.Material = new StandardMaterial3D { VertexColorUseAsAlbedo = true, VertexColorIsSrgb = true };
        var multi = new MultiMesh { TransformFormat = MultiMesh.TransformFormatEnum.Transform3D, UseColors = true, Mesh = mesh };
        multi.InstanceCount = capacity; // must come after the format
        data = new float[capacity * FloatsPerInstance];
        AddChild(new MultiMeshInstance3D
        {
            Multimesh = multi,
            CustomAabb = new Aabb(new Vector3(-50, -150, -50), new Vector3(160, 250, 160)),
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        });
        return multi;
    }

    /// Runs in circles for 23 seconds, ignores the first 3, then reports and quits.
    PlayerInput BenchInput(double delta)
    {
        run.Player.Health = 100;
        benchTime += (float)delta;
        if (benchTime > 3) frameTimes.Add(delta * 1000);
        if (benchTime > 23)
        {
            frameTimes.Sort();
            double slow = frameTimes[(int)(frameTimes.Count * 0.99)];
            GD.Print($"GPU: {RenderingServer.GetVideoAdapterName()}");
            GD.Print($"Average {frameTimes.Average():0.0} ms, slowest 1% {slow:0.0} ms, target 16.7 ms: {(slow <= 16.7 ? "PASS" : "FAIL")}");
            GetTree().Quit(slow <= 16.7 ? 0 : 1);
        }
        return new PlayerInput { MoveX = MathF.Sin(benchTime * 0.6f), MoveZ = MathF.Cos(benchTime * 0.6f) };
    }
}

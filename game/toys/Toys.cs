using System;
using CollapsingTower.Toys;
using Godot;

/// Three throwaway versions to compare. 1, 2 and 3 switch between them. See BRIEF.md.
public partial class Toys : Node3D
{
    const int Stride = 16; // 12 numbers for the transform, 4 for the colour
    static readonly string[] Names = { "HAMMER", "DOMINO", "SNOWBALL" };
    static readonly string[] Hints =
    {
        "WASD move     Mouse aim     Hold left click to swing     Shift dash     Space opens a pit when charged",
        "WASD move     Mouse aim     Hold left click to charge, let go to punch     Shift dash",
        "WASD roll     Shift boost     Left click to burst (needs 25 aboard)     Avoid anything bigger than you",
    };
    static readonly Color[] Crowd = { new("ff5a7a"), new("ffc23d"), new("59d98c") };
    static readonly Color[] Ground = { new("2f4a6d"), new("4a3a6b"), new("4d6f8f") };
    static readonly int[] best = new int[3];

    Toy toy;
    int which;
    MultiMesh crowd, riders;
    float[] crowdBuffer, riderBuffer;
    Camera3D camera;
    Vector3 rest; // where the camera would be without shake
    Node3D hero, hammer;
    MeshInstance3D ball, ring, fist, pit;
    StandardMaterial3D ringLook, groundLook;
    Label status, big, hint;
    AudioStreamPlayer swing, hit, boom, tick, pop, hurt;

    // Effects run on real time, so a freeze never holds them up.
    float trauma, clock, stopLeft, ringAge = 9, ringSize, tickWait, quiet;
    int comboCount, shownChain;
    bool specialWanted, dashWanted;

    bool bench;
    double benchTime;
    readonly System.Collections.Generic.List<double> frames = new();

    public override void _Ready()
    {
        AddChild(new DirectionalLight3D { RotationDegrees = new Vector3(-55, 35, 0), ShadowEnabled = true, DirectionalShadowMaxDistance = 90, LightEnergy = 0.9f });
        AddChild(new WorldEnvironment { Environment = new Godot.Environment
        {
            BackgroundMode = Godot.Environment.BGMode.Color, BackgroundColor = new Color("10131c"),
            AmbientLightSource = Godot.Environment.AmbientSource.Color, AmbientLightColor = Colors.White, AmbientLightEnergy = 0.45f,
        } });
        camera = new Camera3D { Fov = 55 };
        AddChild(camera);

        groundLook = new StandardMaterial3D { AlbedoTexture = Checker(), Uv1Scale = new Vector3(Swarm.Arena / 8, Swarm.Arena / 8, 1), TextureFilter = BaseMaterial3D.TextureFilterEnum.NearestWithMipmaps };
        AddMesh(this, new PlaneMesh { Size = new Vector2(Swarm.Arena, Swarm.Arena) }, groundLook).Position = new Vector3(Swarm.Arena / 2, 0, Swarm.Arena / 2);

        Mesh person = Person();
        crowd = AddCrowd(person, 1600, out crowdBuffer);
        riders = AddCrowd(person, 4000, out riderBuffer);

        hero = new Node3D();
        AddChild(hero);
        AddMesh(hero, new CapsuleMesh { Radius = 0.5f, Height = 2 }, Paint(Colors.White)).Position = new Vector3(0, 1, 0);
        AddMesh(hero, new BoxMesh { Size = new Vector3(0.7f, 0.2f, 0.2f) }, Paint(new Color("20242e"))).Position = new Vector3(0, 1.5f, -0.42f);
        hammer = new Node3D { Position = new Vector3(0, 1, 0) };
        hero.AddChild(hammer);
        AddMesh(hammer, new BoxMesh { Size = new Vector3(0.18f, 0.18f, 2.6f) }, Paint(new Color("8a5a33"))).Position = new Vector3(0, 0, -1.5f);
        AddMesh(hammer, new BoxMesh { Size = new Vector3(1.7f, 1, 1) }, Paint(new Color("d9dde6"))).Position = new Vector3(0, 0, -3);
        fist = AddMesh(hero, new SphereMesh { Radius = 0.5f, Height = 1 }, Paint(new Color("ff4d3d")));
        ball = AddMesh(this, new SphereMesh { Radius = 1, Height = 2 }, Paint(new Color("f2f6ff")));
        pit = AddMesh(this, new CylinderMesh { TopRadius = 1, BottomRadius = 1, Height = 0.04f, RadialSegments = 48 }, Flat(Colors.Black));
        ringLook = Flat(Colors.White);
        ringLook.Transparency = BaseMaterial3D.TransparencyEnum.Alpha;
        ring = AddMesh(this, new TorusMesh { InnerRadius = 0.88f, OuterRadius = 1 }, ringLook);

        var screen = new CanvasLayer();
        AddChild(screen);
        status = AddLabel(screen, 30, 14, VerticalAlignment.Top);
        big = AddLabel(screen, 84, 70, VerticalAlignment.Top);
        hint = AddLabel(screen, 24, -16, VerticalAlignment.Bottom);

        swing = AddSound(210, 0.12f, 0.8f, -14);
        hit = AddSound(95, 0.18f, 0.45f, -8);
        boom = AddSound(48, 0.7f, 0.5f, -5);
        tick = AddSound(520, 0.05f, 0.1f, -14);
        pop = AddSound(360, 0.07f, 0.15f, -13);
        hurt = AddSound(150, 0.2f, 0.2f, -8);

        bench = Array.IndexOf(OS.GetCmdlineUserArgs(), "--bench") >= 0;
        if (bench) DisplayServer.WindowSetVsyncMode(DisplayServer.VSyncMode.Disabled);
        Start(0);
    }

    void Start(int index)
    {
        which = index;
        int seed = (int)(GD.Randi() % 100000);
        toy = index == 0 ? new HammerToy(seed) : index == 1 ? new DominoToy(seed) : new SnowballToy(seed);
        groundLook.AlbedoColor = Ground[index];
        hero.Visible = index != 2; hammer.Visible = index == 0; fist.Visible = index == 1; ball.Visible = index == 2;
        hint.Text = $"{Hints[index]}\n1 Hammer     2 Domino     3 Snowball     R restart     Esc quit";
        trauma = stopLeft = quiet = 0;
        comboCount = shownChain = 0;
        specialWanted = dashWanted = false;
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (e is not InputEventKey { Pressed: true, Echo: false } key) return;
        switch (key.PhysicalKeycode)
        {
            case Key.Key1: Start(0); break;
            case Key.Key2: Start(1); break;
            case Key.Key3: Start(2); break;
            case Key.R: Start(which); break;
            case Key.Space: specialWanted = true; break;
            case Key.Shift: dashWanted = true; break;
            case Key.Escape: GetTree().Quit(); break;
        }
    }

    public override void _Process(double delta)
    {
        float dt = MathF.Min((float)delta, 1 / 20f);
        stopLeft -= dt;
        // Presses during a freeze wait for it to end.
        if (stopLeft <= 0)
        {
            toy.Step(dt, bench ? ToyBot.Play(toy) : ReadInput());
            specialWanted = dashWanted = false;
            React();
        }
        Draw(dt);
        ShowText(dt);
        if (bench) Measure(delta);
    }

    ToyInput ReadInput()
    {
        var input = new ToyInput
        {
            MoveX = Held(Key.D) - Held(Key.A), MoveZ = Held(Key.S) - Held(Key.W),
            Hold = Input.IsMouseButtonPressed(MouseButton.Left), Dash = dashWanted, Special = specialWanted,
            AimX = toy.AimX, AimZ = toy.AimZ,
        };
        Vector2 mouse = GetViewport().GetMousePosition();
        Vector3 from = camera.ProjectRayOrigin(mouse), way = camera.ProjectRayNormal(mouse);
        if (way.Y > -0.01f) return input;
        Vector3 aim = from + way * ((1 - from.Y) / way.Y) - new Vector3(toy.X, 1, toy.Z);
        aim.Y = 0;
        if (aim.LengthSquared() > 0.05f) { aim = aim.Normalized(); input.AimX = aim.X; input.AimZ = aim.Z; }
        return input;
    }

    static int Held(Key key) => Input.IsPhysicalKeyPressed(key) ? 1 : 0;

    /// Turns what happened in the last step into freezes, shake and sound.
    void React()
    {
        if (toy.Over) return;
        if (toy.Hits > 0) { comboCount += toy.Hits; quiet = 0; }
        if (toy.WasHurt) { hurt.Play(); trauma += 0.4f; }
        if (toy.LeveledUp) { pop.PitchScale = 1.6f; pop.Play(); }

        if (toy is HammerToy)
        {
            if (toy.Attacked)
            {
                swing.Play();
                if (toy.Hits > 0) { hit.PitchScale = (float)GD.RandRange(0.85, 1.1); hit.Play(); trauma += MathF.Min(0.45f, 0.12f + toy.Hits * 0.02f); }
                if (toy.Hits >= 8) stopLeft = 0.05f;
                Ring(((HammerToy)toy).Reach);
            }
            if (toy.BigMoment) Big(16);
        }
        else if (toy is DominoToy domino)
        {
            if (toy.Attacked) { hit.PitchScale = 0.8f; hit.Play(); trauma += 0.35f; stopLeft = 0.07f; Ring(5); }
            if (domino.ChainRunning && domino.Chain > shownChain && clock > tickWait)
            {
                tickWait = clock + 0.045f;
                tick.PitchScale = MathF.Min(3, 0.7f + domino.Chain / 120f); // climbs with the chain
                tick.Play();
            }
            shownChain = domino.Chain;
            if (toy.BigMoment) Big(8 + domino.Chain / 20f);
        }
        else if (toy is SnowballToy snowball)
        {
            if (toy.BigMoment) Big(snowball.Radius * 7);
            else if (toy.Hits > 0 && clock > tickWait)
            {
                tickWait = clock + 0.04f;
                pop.PitchScale = MathF.Max(0.5f, 1.8f - snowball.Radius * 0.18f); // deeper as you grow
                pop.Play();
                trauma += 0.02f * snowball.Radius;
            }
        }
        trauma = MathF.Min(1, trauma);
    }

    void Big(float size)
    {
        boom.Play();
        trauma = 1;
        stopLeft = 0.11f;
        Ring(size);
    }

    void Ring(float size)
    {
        ringAge = 0;
        ringSize = size;
        ring.Position = new Vector3(toy.X, 0.3f, toy.Z);
    }

    void Draw(float dt)
    {
        clock += dt;
        trauma = MathF.Max(0, trauma - 1.8f * dt);
        var snowball = toy as SnowballToy;
        float radius = snowball?.Radius ?? 1;

        // Camera: fixed angle, pulling back as the ball grows. The shake is added after the follow.
        float height = snowball == null ? 21 : 15 + radius * 6;
        var target = new Vector3(toy.X, 0, toy.Z);
        var place = target + new Vector3(0, height, height * 0.62f);
        rest = rest == Vector3.Zero ? place : rest.Lerp(place, MathF.Min(1, 9 * dt));
        float shake = trauma * trauma * height * 0.035f, t = clock * 30;
        camera.Position = rest + new Vector3(MathF.Sin(t * 1.7f), MathF.Sin(t * 2.3f), MathF.Sin(t * 1.3f)) * shake;
        camera.Rotation = new Vector3(-MathF.Atan2(1, 0.62f), 0, trauma * trauma * 0.03f * MathF.Sin(t * 1.1f));

        hero.Position = target;
        hero.Rotation = new Vector3(0, MathF.Atan2(-toy.AimX, -toy.AimZ), 0);
        if (toy is HammerToy h)
        {
            float swung = 1 - Math.Clamp(h.Swing / HammerToy.SwingTime, 0, 1);
            hammer.Rotation = new Vector3(0, Mathf.Lerp(1.9f, -1.9f, 1 - MathF.Pow(1 - swung, 3)), 0);
            hammer.Scale = Vector3.One * (h.Reach / 3.6f);
        }
        if (toy is DominoToy d)
        {
            fist.Position = new Vector3(0.7f, 1.1f, -0.6f + d.Charge * 0.8f);
            fist.Scale = Vector3.One * (0.7f + d.Charge * 1.5f);
        }
        if (snowball != null)
        {
            ball.Position = new Vector3(toy.X, radius, toy.Z);
            ball.Basis = new Basis(new Quaternion(snowball.Turn.X, snowball.Turn.Y, snowball.Turn.Z, snowball.Turn.W)).Scaled(Vector3.One * radius);
        }
        pit.Visible = toy.Swarm.PitLeft > 0;
        pit.Position = new Vector3(toy.Swarm.PitX, 0.03f, toy.Swarm.PitZ);
        pit.Scale = new Vector3(toy.Swarm.PitRadius, 1, toy.Swarm.PitRadius);

        ringAge += dt;
        ring.Visible = ringAge < 0.35f;
        ring.Scale = new Vector3(ringSize, 1, ringSize) * (0.2f + 0.8f * MathF.Min(1, ringAge / 0.2f));
        ringLook.AlbedoColor = new Color(1, 1, 1, MathF.Max(0, 0.7f - ringAge * 2));

        DrawCrowd();
        DrawRiders(snowball);
    }


    void DrawCrowd()
    {
        Swarm s = toy.Swarm;
        int n = 0;
        for (int i = 0; i < s.Capacity; i++)
        {
            if (s.State[i] == Body.Gone) continue;
            float size = s.Size[i], lift = 0;
            var turn = new Basis(Vector3.Up, MathF.Atan2(-s.DirX[i], -s.DirZ[i]));
            Color colour = Crowd[which] * (0.8f + 0.2f * ((i * 37) % 10) / 9f);
            var fallAxis = new Vector3(s.DirZ[i], 0, -s.DirX[i]);
            switch (s.State[i])
            {
                case Body.Walking:
                    lift = MathF.Abs(MathF.Sin(clock * 9 + i)) * 0.25f * size;
                    if (toy is SnowballToy b && size >= b.Radius * 1.45f) colour = new Color("ff4040"); // too big to take
                    break;
                case Body.Flying:
                    turn = new Basis(fallAxis, s.Age[i] * 13) * turn;
                    size *= Math.Clamp((1.8f - s.Age[i]) / 0.6f, 0.15f, 1);
                    if (s.Age[i] < 0.07f) colour = Colors.White;
                    break;
                case Body.Toppling:
                    float down = MathF.Min(1, s.Age[i] / 0.25f);
                    turn = new Basis(fallAxis, down * down * 1.5f) * turn;
                    colour = colour.Lerp(Colors.White, MathF.Max(0, 1 - s.Age[i] * 4));
                    break;
            }
            Put(crowdBuffer, n++, turn.Scaled(Vector3.One * size), new Vector3(s.X[i], s.Y[i] + lift, s.Z[i]), colour);
        }
        crowd.VisibleInstanceCount = n;
        crowd.Buffer = crowdBuffer;
    }

    void DrawRiders(SnowballToy snowball)
    {
        int n = snowball == null ? 0 : Math.Min(snowball.Riders.Count, riders.InstanceCount);
        riders.VisibleInstanceCount = n;
        if (n == 0) return;
        int first = snowball.Riders.Count - n; // the newest ones are on the outside
        var roll = new Basis(new Quaternion(snowball.Turn.X, snowball.Turn.Y, snowball.Turn.Z, snowball.Turn.W));
        var centre = new Vector3(toy.X, snowball.Radius, toy.Z);
        for (int k = 0; k < n; k++)
        {
            SnowballToy.Passenger p = snowball.Riders[first + k];
            Vector3 up = roll * new Vector3(p.X, p.Y, p.Z);
            Vector3 side = up.Cross(MathF.Abs(up.Y) < 0.9f ? Vector3.Up : Vector3.Right).Normalized();
            var stand = new Basis(side, up, side.Cross(up)).Scaled(Vector3.One * p.Size);
            Put(riderBuffer, k, stand, centre + up * (snowball.Radius - 0.5f * p.Size), Crowd[2] * (0.8f + 0.2f * (k % 10) / 9f));
        }
        riders.Buffer = riderBuffer;
    }

    static void Put(float[] buffer, int index, Basis b, Vector3 at, Color c)
    {
        int o = index * Stride;
        buffer[o] = b.X.X; buffer[o + 1] = b.Y.X; buffer[o + 2] = b.Z.X; buffer[o + 3] = at.X;
        buffer[o + 4] = b.X.Y; buffer[o + 5] = b.Y.Y; buffer[o + 6] = b.Z.Y; buffer[o + 7] = at.Y;
        buffer[o + 8] = b.X.Z; buffer[o + 9] = b.Y.Z; buffer[o + 10] = b.Z.Z; buffer[o + 11] = at.Z;
        buffer[o + 12] = c.R; buffer[o + 13] = c.G; buffer[o + 14] = c.B; buffer[o + 15] = 1;
    }

    void ShowText(float dt)
    {
        quiet += dt;
        if (quiet > 0.9f) comboCount = 0;
        string extra = toy switch
        {
            HammerToy h => h.PitCharge >= HammerToy.PitCost ? "PIT READY: SPACE" : $"Pit {h.PitCharge * 100 / HammerToy.PitCost}%",
            DominoToy d => $"Best chain {d.BestChain}",
            SnowballToy s => $"Size {s.Radius * 2:0.0} m     Aboard {s.Riders.Count}",
            _ => "",
        };
        string health = toy is SnowballToy ? "" : $"Health {Math.Max(0, toy.Health)}     ";
        status.Text = $"{Names[which]}     {health}Time {MathF.Max(0, toy.TimeLeft):0}     Score {toy.Score:N0}     Level {toy.Level}     {extra}";
        status.Modulate = toy.Health <= 30 ? Colors.OrangeRed : Colors.White;

        if (toy.Over)
        {
            best[which] = Math.Max(best[which], toy.Score);
            big.Text = $"{(toy.Health <= 0 ? "KNOCKED OUT" : "TIME!")}\n{toy.Score:N0}\nBest {best[which]:N0}\nR to go again";
        }
        else if (toy is DominoToy domino) big.Text = domino.Chain >= 10 && (domino.ChainRunning || quiet < 0.9f) ? $"{domino.Chain}" : "";
        else big.Text = comboCount >= 15 ? $"{comboCount}" : "";
    }

    void Measure(double delta)
    {
        benchTime += delta;
        if (benchTime > 1) frames.Add(delta * 1000);
        if (benchTime < 16) { if (toy.Over) Start(which); return; }
        frames.Sort();
        double sum = 0;
        foreach (double f in frames) sum += f;
        double slow = frames[(int)(frames.Count * 0.99)];
        GD.Print($"{Names[which]}: average {sum / frames.Count:0.0} ms, slowest 1% {slow:0.0} ms, target 16.7 ms: {(slow <= 16.7 ? "PASS" : "FAIL")}");
        frames.Clear();
        benchTime = 0;
        if (which == 2) GetTree().Quit();
        else Start(which + 1);
    }

    /// A capsule with two eyes, in two parts so only the body takes the crowd's colour.
    static Mesh Person()
    {
        var body = new SurfaceTool();
        body.AppendFrom(new CapsuleMesh { Radius = 0.42f, Height = 1.6f, RadialSegments = 10, Rings = 3 }, 0, new Transform3D(Basis.Identity, new Vector3(0, 0.8f, 0)));
        var mesh = body.Commit();
        var eyes = new SurfaceTool();
        var eye = new BoxMesh { Size = new Vector3(0.13f, 0.24f, 0.1f) };
        eyes.AppendFrom(eye, 0, new Transform3D(Basis.Identity, new Vector3(-0.15f, 1.15f, -0.39f)));
        eyes.AppendFrom(eye, 0, new Transform3D(Basis.Identity, new Vector3(0.15f, 1.15f, -0.39f)));
        eyes.Commit(mesh);
        mesh.SurfaceSetMaterial(0, new StandardMaterial3D { VertexColorUseAsAlbedo = true, VertexColorIsSrgb = true });
        mesh.SurfaceSetMaterial(1, Paint(new Color("15161c")));
        return mesh;
    }

    MultiMesh AddCrowd(Mesh mesh, int count, out float[] buffer)
    {
        var many = new MultiMesh { TransformFormat = MultiMesh.TransformFormatEnum.Transform3D, UseColors = true, Mesh = mesh, InstanceCount = count, VisibleInstanceCount = 0 };
        // The crowd moves every frame, so give it one fixed box to be culled by.
        AddChild(new MultiMeshInstance3D { Multimesh = many, CustomAabb = new Aabb(new Vector3(-20, -30, -20), new Vector3(Swarm.Arena + 40, 90, Swarm.Arena + 40)) });
        buffer = new float[count * Stride];
        return many;
    }

    static ImageTexture Checker()
    {
        var image = Image.CreateEmpty(64, 64, true, Image.Format.Rgb8);
        for (int y = 0; y < 64; y++)
            for (int x = 0; x < 64; x++)
                image.SetPixel(x, y, (x < 32) == (y < 32) ? new Color(1, 1, 1) : new Color(0.88f, 0.88f, 0.88f));
        image.GenerateMipmaps();
        return ImageTexture.CreateFromImage(image);
    }

    static StandardMaterial3D Paint(Color c) => new() { AlbedoColor = c };
    static StandardMaterial3D Flat(Color c) => new() { AlbedoColor = c, ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded };

    static MeshInstance3D AddMesh(Node parent, Mesh mesh, Material look)
    {
        var node = new MeshInstance3D { Mesh = mesh, MaterialOverride = look };
        parent.AddChild(node);
        return node;
    }

    static Label AddLabel(Node parent, int size, int offset, VerticalAlignment place)
    {
        var label = new Label { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = place, MouseFilter = Control.MouseFilterEnum.Ignore };
        label.AddThemeFontSizeOverride("font_size", size);
        label.AddThemeConstantOverride("outline_size", size / 4);
        label.AddThemeColorOverride("font_outline_color", Colors.Black);
        parent.AddChild(label);
        label.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
        if (offset > 0) label.OffsetTop = offset; else label.OffsetBottom = offset;
        return label;
    }

    AudioStreamPlayer AddSound(float pitch, float seconds, float noise, float volume)
    {
        AudioStreamPlayer player = Feedback.MakeSound(pitch, seconds, noise);
        player.VolumeDb = volume;
        AddChild(player);
        return player;
    }
}

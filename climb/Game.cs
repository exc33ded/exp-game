using System.Linq;
using Godot;
using WatchingTower;

/// Runs everything: input, saving, moving between rooms, and what is on screen.
public partial class Game : Node3D
{
    public SaveData Save;
    public Climb Climb => Save.Current;
    public Hero Hero;
    public Room Room;
    public Hud Hud;
    public Sound Sound;
    public int PlaytestRoute { get; private set; } = -1;
    public bool Playtesting => PlaytestRoute >= 0;
    public bool Changing { get; private set; } // between rooms

    Godot.Environment air;
    Camera3D titleCamera;
    float titleTime;
    string savePath;
    public bool OnTitle { get; private set; }

    public override void _Ready()
    {
        ProcessMode = ProcessModeEnum.Always;
        string route = OS.GetCmdlineUserArgs().FirstOrDefault(a => a.StartsWith("--playtest="));
        if (route != null) PlaytestRoute = route["--playtest=".Length..].ToInt();
        savePath = ProjectSettings.GlobalizePath(Playtesting ? $"user://playtest{PlaytestRoute}.json" : "user://climb.json");
        string problem = null;
        Save = Playtesting ? new SaveData() : SaveData.Read(savePath, out problem);
        Controls();
        air = new Godot.Environment
        {
            BackgroundMode = Godot.Environment.BGMode.Color, BackgroundColor = Kit.Night,
            AmbientLightSource = Godot.Environment.AmbientSource.Color,
            TonemapMode = Godot.Environment.ToneMapper.Agx, TonemapExposure = 1.15f,
            GlowEnabled = true, GlowIntensity = 0.55f, GlowBloom = 0.04f, GlowHdrThreshold = 1.1f,
            SsaoEnabled = true, SsaoRadius = 1.2f, SsaoIntensity = 1.8f,
            AdjustmentEnabled = true, AdjustmentSaturation = 1.12f, AdjustmentContrast = 1.05f,
        };
        AddChild(new WorldEnvironment { Environment = air });
        Sound = new Sound { G = this }; AddChild(Sound);
        Hud = new Hud { G = this }; AddChild(Hud);
        Hero = new Hero { G = this, Frozen = true, ProcessMode = ProcessModeEnum.Pausable }; AddChild(Hero);
        titleCamera = new Camera3D { Fov = 48, Far = 900 }; AddChild(titleCamera);
        ApplySettings();
        ShowTitle();
        if (problem != null) Hud.Toast(problem, 9);
        if (Playtesting) AddChild(new Playtest { G = this });
    }

    static void Controls()
    {
        void Keys(string name, params Key[] keys)
        {
            InputMap.AddAction(name);
            foreach (Key k in keys) InputMap.ActionAddEvent(name, new InputEventKey { PhysicalKeycode = k });
        }
        Keys("forward", Key.W, Key.Up); Keys("back", Key.S, Key.Down); Keys("left", Key.A, Key.Left); Keys("right", Key.D, Key.Right);
        Keys("run", Key.Shift); Keys("jump", Key.Space); Keys("crouch", Key.Ctrl, Key.C);
        Keys("use", Key.E); Keys("gift", Key.Q); Keys("drink", Key.F); Keys("cards", Key.Tab); Keys("view", Key.V); Keys("walk", Key.X); Keys("pause", Key.Escape);
        Keys("strike"); InputMap.ActionAddEvent("strike", new InputEventMouseButton { ButtonIndex = MouseButton.Left });
        Keys("ward"); InputMap.ActionAddEvent("ward", new InputEventMouseButton { ButtonIndex = MouseButton.Right });
    }

    // ---------- title, start and finish ----------
    public void ShowTitle()
    {
        OnTitle = true;
        Climb saved = Save.Current;
        SetRoom(new Outside());
        Hero.Visible = false;
        titleCamera.MakeCurrent();
        Sound.Music(-1);
        Hud.ShowTitle(saved != null);
        FreeMouse(true);
        GetTree().Paused = false;
    }

    public void NewClimb()
    {
        Save.Current = new Climb { Seed = Playtesting ? 7 : (int)(GD.Randi() % 100000) + 1 };
        GiveCard("climber", false); GiveCard("staff", false);
        Store();
        Begin();
        Hud.Banner("The Watching Tower", "The door is already open", Kit.Of(null));
    }

    public void Begin()
    {
        OnTitle = false;
        Hero.Visible = true;
        Hero.Dress();
        Hero.Health = Hero.MaxHealth;
        GoTo(!Climb.Entered ? -1 : Climb.Complete ? 4 : 0);
    }

    public void End()
    {
        if (Changing) return;
        Save.Completed++;
        Climb done = Climb;
        Save.Current = null;
        Store();
        Hero.Frozen = true;
        Sound.Play("win", 0.7f);
        FreeMouse(true);
        Hud.ShowEnding(done);
    }

    // ---------- rooms ----------
    static Room Make(int floor) => floor switch { -1 => new Outside(), 1 => new Orrery(), 2 => new Library(), 3 => new Scales(), 4 => new Crown(), _ => new Threshold() };

    public async void GoTo(int floor)
    {
        if (Changing) return;
        Changing = true;
        Hero.Frozen = true;
        GetTree().Paused = false;
        await ToSignal(Hud.Fade(1, 0.45f), Tween.SignalName.Finished);
        SetRoom(Make(floor));
        Hero.PlaceAt(Room.Spawn, Room.SpawnYaw);
        Hero.Camera.MakeCurrent();
        Hud.HideMenus();
        Sound.Music(floor);
        Store();
        FreeMouse(false);
        Hero.Frozen = false;
        Changing = false;
        string name = floor switch { -1 => null, 0 => "The Threshold", _ => Story.FloorName(floor) };
        if (name != null) Hud.Banner(name, floor is > 0 and < 4 ? "Floor " + floor : floor == 4 ? "The top of the tower" : "", Kit.Of(Climb.Favourite));
        Hud.Fade(0, 0.8f);
    }

    void SetRoom(Room next)
    {
        if (Room != null) { RemoveChild(Room); Room.QueueFree(); }
        Room = next;
        Room.G = this;
        Room.ProcessMode = ProcessModeEnum.Pausable;
        AddChild(Room);
        Room.Build();
        air.AmbientLightColor = Room.Ambient;
        air.AmbientLightEnergy = Room.AmbientEnergy;
    }

    public async void HeroFell()
    {
        if (Changing) return;
        Hero.Frozen = true;
        Climb.Falls++;
        Sound.Play("fall", 0.7f);
        Hud.Banner("You fall", "The tower gives you another try", Kit.Of(Way.Might));
        int floor = Room is Outside ? -1 : Room.FloorNumber;
        await ToSignal(GetTree().CreateTimer(1.6), SceneTreeTimer.SignalName.Timeout);
        if (OnTitle || Climb == null) return; // left for the title screen meanwhile
        Hero.Health = Hero.MaxHealth;
        GoTo(Room is Crown ? 4 : Room.Done ? 0 : floor);
    }

    // ---------- cards, saving and settings ----------
    public void GiveCard(string id, bool announce = true)
    {
        if (!Save.Cards.Add(id) || !announce) return;
        Sound.Play("chime");
        Hud.ShowNewCard(Story.Card(id));
    }

    public void Store()
    {
        try { Save.Write(savePath); }
        catch (System.Exception e) when (e is System.IO.IOException or System.UnauthorizedAccessException)
        {
            GD.PushWarning("Could not save: " + e.Message);
            Hud.Toast("Could not save your progress", 6);
        }
    }

    public void ApplySettings()
    {
        AudioServer.SetBusVolumeDb(0, Playtesting ? -80 : Mathf.LinearToDb(Mathf.Max(0.0001f, Save.Volume)));
        if (Playtesting || DisplayServer.GetName() == "headless") return;
        var want = Save.Fullscreen ? DisplayServer.WindowMode.Fullscreen : DisplayServer.WindowMode.Windowed;
        var now = DisplayServer.WindowGetMode();
        if (Save.Fullscreen != (now == DisplayServer.WindowMode.Fullscreen)) DisplayServer.WindowSetMode(want);
    }

    public void FreeMouse(bool free)
    {
        if (!Playtesting) Input.MouseMode = free ? Input.MouseModeEnum.Visible : Input.MouseModeEnum.Captured;
    }

    // ---------- every frame ----------
    public override void _Process(double delta)
    {
        if (OnTitle)
        {
            titleTime += (float)delta;
            float a = 0.35f + 0.22f * Mathf.Sin(titleTime * 0.07f);
            titleCamera.Position = new Vector3(Mathf.Sin(a) * 92, 20 + 5 * Mathf.Sin(titleTime * 0.05f), Mathf.Cos(a) * 92);
            titleCamera.LookAt(new Vector3(-17, 34, 0));
        }
        else if (Climb != null && !GetTree().Paused && !Changing) Climb.Seconds += delta;
    }

    public override void _Input(InputEvent e)
    {
        if (e is InputEventMouseMotion m && (Playtesting || Input.MouseMode == Input.MouseModeEnum.Captured)) Hero.Look(m.ScreenRelative);
        if (OnTitle || Changing || Climb == null) return;
        if (e.IsActionPressed("pause")) { Hud.Back(); GetViewport().SetInputAsHandled(); }
        else if (e.IsActionPressed("view") && !Hud.MenuOpen) { Save.FirstPerson = !Save.FirstPerson; Hud.Toast(Save.FirstPerson ? "First-person view" : "Third-person view", 1.5f); }
        else if (e.IsActionPressed("cards") && !Hud.Talking) { Hud.ToggleCards(); GetViewport().SetInputAsHandled(); }
    }

    public override void _Notification(int what)
    {
        if (what == NotificationApplicationFocusOut && !Playtesting && Hud != null && !OnTitle && !Changing && Climb != null && !Hud.MenuOpen && !Hud.Talking) Hud.Back();
        if (what == NotificationWMCloseRequest && Climb != null && !OnTitle) Store();
    }
}

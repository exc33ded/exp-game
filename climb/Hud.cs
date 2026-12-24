using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using WatchingTower;

/// Everything flat on the screen: bars, messages, conversations, cards and menus.
public partial class Hud : CanvasLayer
{
    static readonly Color Ink = new(0.035f, 0.035f, 0.085f, 0.94f), Text = new(0.93f, 0.90f, 0.85f), Dim = new(0.66f, 0.64f, 0.70f);

    public Game G;
    public bool Talking => talk != null;
    public bool MenuOpen => menu != null;

    Theme theme;
    Font titleFont;
    Control play, talkBox, menu;
    ColorRect fade, hurt;
    ProgressBar health, stamina, boss;
    Label promptText, toast, bannerTop, bannerSub, objective, healthText, bossName, whisper, speaker, words, dot;
    Control prompt, objectiveBox, vitals;
    Slot giftSlot, draughtSlot;
    TextureRect portrait;
    VBoxContainer choices;
    readonly Queue<Card> newCards = new();
    Control cardShown;
    Talk talk;
    float toastLeft, whisperLeft, typed;
    Tween bannerTween, fadeTween;
    Action menuBack;

    public override void _Ready()
    {
        ProcessMode = ProcessModeEnum.Always;
        titleFont = new SystemFont { FontNames = new[] { "Constantia", "Georgia", "Times New Roman", "serif" }, FontWeight = 600 };
        theme = MakeTheme();
        play = Full(this);
        play.MouseFilter = Control.MouseFilterEnum.Ignore;
        play.Visible = false;

        hurt = new ColorRect { Color = new Color(0.8f, 0.05f, 0.02f, 0), MouseFilter = Control.MouseFilterEnum.Ignore };
        Fill(play, hurt);
        dot = Label("•", 26, new Color(1, 1, 1, 0.75f)); Put(play, dot, 0.5f, 0.5f, -20, -19, 40, 36);
        prompt = new CenterContainer { MouseFilter = Control.MouseFilterEnum.Ignore }; Put(play, prompt, 0.5f, 0.5f, -500, 78, 1000, 54);
        var pill = Row(prompt, Panel(Ink, Kit.Brass.Darkened(0.45f), 1, 24, 8), 12);
        pill.AddChild(KeyCap("E"));
        promptText = Label("", 22, Text); pill.AddChild(promptText);
        pill.AddChild(new Control { CustomMinimumSize = new Vector2(6, 0) });
        toast = Label("", 24, Kit.Brass); Put(play, toast, 0.5f, 1, -700, -215, 1400, 40);
        whisper = Label("", 27, Text); Put(play, whisper, 0.5f, 0.5f, -500, 130, 1000, 130);
        whisper.AutowrapMode = TextServer.AutowrapMode.WordSmart;
        objectiveBox = new PanelContainer { MouseFilter = Control.MouseFilterEnum.Ignore };
        objectiveBox.AddThemeStyleboxOverride("panel", SideBar());
        Put(play, objectiveBox, 0, 0, 32, 30, 400, 0);
        objective = Label("", 19, Text, HorizontalAlignment.Left);
        objective.AutowrapMode = TextServer.AutowrapMode.WordSmart;
        objective.CustomMinimumSize = new Vector2(360, 0);
        objectiveBox.AddChild(objective);
        BuildVitals();
        bossName = Label("", 26, Text); bossName.AddThemeFontOverride("font", titleFont); Put(play, bossName, 0.5f, 0, -300, 34, 600, 36);
        boss = Bar(Kit.Of(Way.Might)); Put(play, boss, 0.5f, 0, -300, 76, 600, 14);
        bannerTop = Label("", 58, Text); bannerTop.AddThemeFontOverride("font", titleFont); Put(play, bannerTop, 0.5f, 0.27f, -700, -40, 1400, 76);
        bannerSub = Label("", 25, Dim); Put(play, bannerSub, 0.5f, 0.27f, -700, 38, 1400, 40);
        bannerTop.Modulate = bannerSub.Modulate = Colors.Transparent;

        BuildTalkBox();
        fade = new ColorRect { Color = new Color(0.01f, 0.01f, 0.03f, 0), MouseFilter = Control.MouseFilterEnum.Ignore };
        var top = Full(this); top.MouseFilter = Control.MouseFilterEnum.Ignore; top.ZIndex = 50;
        Fill(top, fade);
    }

    // ---------- the corners of the screen ----------
    /// A picture with its key and a number: the gift and the draughts.
    sealed class Slot { public Control Box; public TextureRect Picture; public Label Big, Name; public ColorRect Shade; }

    void BuildVitals()
    {
        vitals = new Control { MouseFilter = Control.MouseFilterEnum.Ignore };
        play.AddChild(vitals);
        vitals.SetAnchorsPreset(Control.LayoutPreset.FullRect);
        var frame = new PanelContainer { MouseFilter = Control.MouseFilterEnum.Ignore };
        frame.AddThemeStyleboxOverride("panel", Panel(Ink, Kit.Brass.Darkened(0.25f), 2, 14, 5));
        Put(vitals, frame, 0, 1, 32, -134, 102, 102);
        frame.AddChild(new TextureRect
        {
            Texture = new AtlasTexture { Atlas = GD.Load<Texture2D>("res://cards/climber.png"), Region = new Rect2(135, 150, 210, 210) },
            ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize, StretchMode = TextureRect.StretchModeEnum.KeepAspectCovered, MouseFilter = Control.MouseFilterEnum.Ignore,
        });
        health = Bar(new Color(0.86f, 0.20f, 0.18f)); Put(vitals, health, 0, 1, 146, -104, 330, 32);
        healthText = Label("", 19, Colors.White); healthText.VerticalAlignment = VerticalAlignment.Center; Put(vitals, healthText, 0, 1, 146, -104, 330, 32);
        stamina = Bar(new Color(0.50f, 0.78f, 0.36f)); Put(vitals, stamina, 0, 1, 146, -64, 260, 14);
        draughtSlot = MakeSlot("F", -128, "Draught");
        giftSlot = MakeSlot("Q", -246, "Gift");
        draughtSlot.Picture.Texture = GD.Load<Texture2D>("res://cards/draught.png");
    }

    Slot MakeSlot(string key, float x, string name)
    {
        var s = new Slot { Box = new Control { MouseFilter = Control.MouseFilterEnum.Ignore } };
        Put(vitals, s.Box, 1, 1, x, -146, 96, 114);
        var frame = new PanelContainer { MouseFilter = Control.MouseFilterEnum.Ignore };
        frame.AddThemeStyleboxOverride("panel", Panel(Ink, Kit.Brass.Darkened(0.25f), 2, 14, 5));
        Put(s.Box, frame, 0, 0, 0, 0, 96, 96);
        s.Picture = new TextureRect { ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize, StretchMode = TextureRect.StretchModeEnum.KeepAspectCovered, MouseFilter = Control.MouseFilterEnum.Ignore };
        frame.AddChild(s.Picture);
        s.Shade = new ColorRect { Color = new Color(0.02f, 0.02f, 0.06f, 0.78f), MouseFilter = Control.MouseFilterEnum.Ignore };
        Put(s.Box, s.Shade, 0, 0, 6, 6, 84, 84);
        s.Big = Label("", 30, Colors.White); s.Big.VerticalAlignment = VerticalAlignment.Center;
        Put(s.Box, s.Big, 0, 0, 48, 52, 44, 42);
        Put(s.Box, KeyCap(key), 0, 0, -8, -10, 32, 32);
        s.Name = Label(name, 16, Text); Put(s.Box, s.Name, 0, 0, -20, 94, 136, 24);
        return s;
    }

    static Control KeyCap(string key)
    {
        var cap = new PanelContainer { CustomMinimumSize = new Vector2(34, 32), MouseFilter = Control.MouseFilterEnum.Ignore };
        cap.AddThemeStyleboxOverride("panel", Panel(new Color(0.93f, 0.88f, 0.78f), new Color(0.45f, 0.36f, 0.24f), 2, 7, 2));
        var l = Label(key, 19, new Color(0.10f, 0.08f, 0.14f));
        l.AddThemeConstantOverride("outline_size", 0);
        cap.AddChild(l);
        return cap;
    }

    static HBoxContainer Row(Control parent, StyleBox look, int gap)
    {
        var panel = new PanelContainer { MouseFilter = Control.MouseFilterEnum.Ignore };
        panel.AddThemeStyleboxOverride("panel", look);
        parent.AddChild(panel);
        var row = new HBoxContainer { MouseFilter = Control.MouseFilterEnum.Ignore };
        row.AddThemeConstantOverride("separation", gap);
        panel.AddChild(row);
        return row;
    }

    /// A dark strip with one brass edge, for the objective.
    static StyleBoxFlat SideBar()
    {
        var s = Panel(new Color(Ink, 0.72f), Kit.Brass, 0, 4, 14);
        s.BorderWidthLeft = 4;
        return s;
    }

    // ---------- building blocks ----------
    static StyleBoxFlat Panel(Color fill, Color edge, int border = 2, int corner = 10, int pad = 18)
    {
        var s = new StyleBoxFlat { BgColor = fill, BorderColor = edge };
        s.SetBorderWidthAll(border); s.SetCornerRadiusAll(corner); s.SetContentMarginAll(pad);
        return s;
    }

    static Theme MakeTheme()
    {
        var t = new Theme { DefaultFontSize = 22, DefaultFont = new SystemFont { FontNames = new[] { "Segoe UI", "Noto Sans", "sans-serif" } } };
        Color edge = Kit.Brass.Darkened(0.45f);
        t.SetStylebox("normal", "Button", Panel(new Color(0.09f, 0.09f, 0.18f, 0.92f), edge, 1, 8, 12));
        t.SetStylebox("hover", "Button", Panel(new Color(0.18f, 0.15f, 0.24f, 0.98f), Kit.Brass, 2, 8, 12));
        t.SetStylebox("pressed", "Button", Panel(new Color(0.26f, 0.19f, 0.2f, 1), Kit.Brass, 2, 8, 12));
        t.SetStylebox("focus", "Button", Panel(new Color(0, 0, 0, 0), new Color(1, 0.95f, 0.8f), 3, 8, 12)); // brighter than hover, so keys and mouse never look alike
        t.SetStylebox("disabled", "Button", Panel(new Color(0.06f, 0.06f, 0.1f, 0.7f), edge.Darkened(0.5f), 1, 8, 12));
        t.SetColor("font_color", "Button", Text); t.SetColor("font_hover_color", "Button", Colors.White);
        t.SetColor("font_color", "Label", Text); t.SetColor("font_color", "CheckButton", Text);
        return t;
    }

    Control Full(Node parent)
    {
        var c = new Control { Theme = theme };
        parent.AddChild(c);
        c.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
        return c;
    }

    static void Fill(Control parent, Control child)
    {
        parent.AddChild(child);
        child.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
    }

    /// Fixes a control to a point on the screen, given as a fraction, then offsets it in pixels.
    static void Put(Control parent, Control c, float ax, float ay, float x, float y, float w, float h)
    {
        parent.AddChild(c);
        c.AnchorLeft = c.AnchorRight = ax; c.AnchorTop = c.AnchorBottom = ay;
        c.OffsetLeft = x; c.OffsetTop = y; c.OffsetRight = x + w; c.OffsetBottom = y + h;
    }

    static Label Label(string text, int size, Color color, HorizontalAlignment align = HorizontalAlignment.Center)
    {
        var l = new Label { Text = text, HorizontalAlignment = align, MouseFilter = Control.MouseFilterEnum.Ignore };
        l.AddThemeFontSizeOverride("font_size", size);
        l.AddThemeColorOverride("font_color", color);
        l.AddThemeColorOverride("font_outline_color", new Color(0, 0, 0, 0.75f));
        l.AddThemeConstantOverride("outline_size", 6);
        return l;
    }

    static ProgressBar Bar(Color color)
    {
        var b = new ProgressBar { ShowPercentage = false, MouseFilter = Control.MouseFilterEnum.Ignore, Step = 0.01 };
        b.AddThemeStyleboxOverride("background", Panel(new Color(0.02f, 0.02f, 0.05f, 0.75f), new Color(0, 0, 0, 0.6f), 1, 5, 0));
        b.AddThemeStyleboxOverride("fill", Panel(color, color.Lightened(0.2f), 0, 5, 0));
        return b;
    }

    Button Button(string text, Action pressed, int width = 340)
    {
        var b = new Button { Text = text, CustomMinimumSize = new Vector2(width, 50) };
        b.Pressed += () => { G.Sound.Play("click"); pressed(); };
        b.MouseEntered += () => G.Sound.Play("tick", 1, -16);
        return b;
    }

    // ---------- play messages ----------
    public void Toast(string text, float seconds = 3) { toast.Text = text; toastLeft = seconds; play.Visible |= !G.OnTitle; if (G.OnTitle) TitleNote(text); }
    public void Whisper(string text) { whisper.Text = text; whisperLeft = 7; }
    public void Flash(float damage) => hurt.Color = new Color(hurt.Color, Mathf.Min(0.5f, 0.15f + damage * 0.012f));

    public void Banner(string text, string sub, Color color)
    {
        bannerTop.Text = text; bannerSub.Text = sub;
        bannerTop.AddThemeColorOverride("font_color", color.Lightened(0.45f));
        bannerTween?.Kill();
        bannerTween = CreateTween();
        foreach (var l in new[] { bannerTop, bannerSub }) bannerTween.Parallel().TweenProperty(l, "modulate", Colors.White, 0.7);
        bannerTween.TweenInterval(2.6);
        bannerTween.TweenProperty(bannerTop, "modulate", Colors.Transparent, 0.9);
        bannerTween.Parallel().TweenProperty(bannerSub, "modulate", Colors.Transparent, 0.9);
    }

    public Tween Fade(float to, float seconds)
    {
        fadeTween?.Kill();
        fadeTween = CreateTween();
        fadeTween.TweenProperty(fade, "color:a", to, seconds);
        return fadeTween;
    }

    public override void _Process(double delta)
    {
        float dt = (float)delta;
        toast.Modulate = new Color(1, 1, 1, Mathf.Clamp(toastLeft -= dt, 0, 1));
        whisper.Modulate = new Color(1, 1, 1, Mathf.Clamp(whisperLeft -= dt, 0, 1));
        hurt.Color = new Color(hurt.Color, Mathf.Max(0, hurt.Color.A - dt * 0.8f));
        play.Visible = !G.OnTitle && G.Climb != null;
        if (Talking && words.VisibleCharacters < words.Text.Length)
        {
            typed += dt * 55;
            words.VisibleCharacters = (int)typed;
        }
        if (cardShown == null && newCards.Count > 0 && !MenuOpen) SlideCard(newCards.Dequeue());
        if (!play.Visible) return;

        Hero h = G.Hero;
        health.MaxValue = h.MaxHealth; health.Value = h.Health; stamina.Value = h.Stamina;
        dot.Visible = !h.Frozen;
        string can = h.Target?.Prompt();
        prompt.Visible = can != null;
        promptText.Text = can ?? "";
        objective.Text = G.Room.Objective;
        vitals.Visible = !Talking; // the conversation box needs that corner
        objectiveBox.Visible = !Talking && objective.Text != "";
        healthText.Text = $"{Mathf.CeilToInt(h.Health)} / {h.MaxHealth:0}";
        draughtSlot.Big.Text = G.Climb.Draughts.ToString();
        draughtSlot.Shade.Visible = G.Climb.Draughts == 0;
        giftSlot.Box.Visible = G.Climb.Gift != null;
        if (G.Climb.Gift is { } g)
        {
            string id = Story.GiftCard(g);
            if (giftSlot.Name.Text != Story.Card(id).Name) { giftSlot.Name.Text = Story.Card(id).Name; giftSlot.Picture.Texture = GD.Load<Texture2D>($"res://cards/{id}.png"); }
            float left = h.GiftLeft / Hero.GiftWait; // the shade drains away as the gift recovers
            giftSlot.Shade.OffsetTop = 6 + 84 * (1 - left);
            giftSlot.Big.Text = h.GiftLeft > 0 ? Mathf.CeilToInt(h.GiftLeft).ToString() : "";
        }
        Monster foe = G.Room.Foes.Where(f => f.Awake).OrderByDescending(f => f.Brain.MaxHealth).ThenBy(f => f.GlobalPosition.DistanceTo(h.GlobalPosition)).FirstOrDefault();
        boss.Visible = bossName.Visible = foe != null;
        if (foe != null) { boss.MaxValue = foe.Brain.MaxHealth; boss.Value = foe.Brain.Health; bossName.Text = foe.Title; }
    }

    // ---------- conversations ----------
    void BuildTalkBox()
    {
        talkBox = Full(this);
        talkBox.Visible = false;
        var panel = new PanelContainer();
        panel.AddThemeStyleboxOverride("panel", Panel(Ink, Kit.Brass.Darkened(0.25f)));
        Put(talkBox, panel, 0.5f, 1, -620, -390, 1240, 360);
        var row = new HBoxContainer(); row.AddThemeConstantOverride("separation", 26);
        panel.AddChild(row);
        portrait = new TextureRect { CustomMinimumSize = new Vector2(250, 0), ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize, StretchMode = TextureRect.StretchModeEnum.KeepAspectCovered, ClipContents = true };
        row.AddChild(portrait);
        var side = new VBoxContainer { SizeFlagsHorizontal = Control.SizeFlags.ExpandFill };
        side.AddThemeConstantOverride("separation", 8);
        row.AddChild(side);
        speaker = Label("", 29, Kit.Brass, HorizontalAlignment.Left); speaker.AddThemeFontOverride("font", titleFont);
        side.AddChild(speaker);
        words = Label("", 23, Text, HorizontalAlignment.Left);
        words.AutowrapMode = TextServer.AutowrapMode.WordSmart;
        words.CustomMinimumSize = new Vector2(0, 88);
        words.SizeFlagsVertical = Control.SizeFlags.ExpandFill;
        side.AddChild(words);
        choices = new VBoxContainer(); choices.AddThemeConstantOverride("separation", 5);
        side.AddChild(choices);
    }

    public void StartTalk(Talk next, string picture)
    {
        talk = next;
        portrait.Texture = GD.Load<Texture2D>($"res://cards/{picture}.png");
        G.Hero.Frozen = true;
        G.FreeMouse(true);
        talkBox.Visible = true;
        ShowLine();
    }

    void ShowLine()
    {
        Line line = talk.Now;
        speaker.Text = line.Speaker;
        speaker.Visible = line.Speaker != "";
        words.Text = line.Text;
        words.VisibleCharacters = 0; typed = 0;
        G.Sound.Speak(line.Speaker);
        foreach (Node n in choices.GetChildren()) { choices.RemoveChild(n); n.QueueFree(); }
        var list = talk.Choices;
        for (int i = 0; i < list.Count; i++)
        {
            int k = i;
            var b = Button($"{i + 1}.  {list[i].Text}", () => Pick(k), 0);
            b.Alignment = HorizontalAlignment.Left;
            b.CustomMinimumSize = new Vector2(0, 34);
            b.AddThemeFontSizeOverride("font_size", 20);
            foreach (string s in new[] { "normal", "hover", "pressed", "focus" })
            {
                var box = (StyleBoxFlat)theme.GetStylebox(s, "Button").Duplicate();
                box.ContentMarginTop = box.ContentMarginBottom = 3;
                b.AddThemeStyleboxOverride(s, box);
            }
            choices.AddChild(b);
        }
        FocusFirst(choices);
    }

    // For the automatic playtest.
    public List<string> Replies => talk?.Choices.Select(c => c.Text).ToList() ?? new();
    public bool LeadsOn(int i) => talk.Choices[i].Next != "false";

    public void Pick(int i)
    {
        if (talk == null || i >= talk.Choices.Count) return;
        string act = talk.Choose(i);
        bool over = talk.Over;
        if (over) EndTalk();
        if (act != null) G.Room.Act(act);
        if (!over) ShowLine();
        else G.Store();
    }

    void EndTalk()
    {
        talk = null;
        talkBox.Visible = false;
        G.Hero.Frozen = false;
        G.FreeMouse(false);
    }

    public override void _Input(InputEvent e)
    {
        if (!Talking || MenuOpen || e is not InputEventKey { Pressed: true, Echo: false } key) return;
        int n = (int)key.PhysicalKeycode - (int)Key.Key1;
        if (n is >= 0 and < 9) { GetViewport().SetInputAsHandled(); Pick(n); }
        else if (key.PhysicalKeycode is Key.E or Key.Space && words.VisibleCharacters < words.Text.Length)
        {
            words.VisibleCharacters = words.Text.Length; // show the whole line at once
            GetViewport().SetInputAsHandled();
        }
    }

    // ---------- cards ----------
    static Color KindColor(string kind) => kind switch { "Person" => Kit.Of(Way.Heart), "Foe" => Kit.Of(Way.Might), "Gift" => Kit.Of(Way.Mind), _ => Kit.Brass };

    Control CardFace(Card card, bool known, float width)
    {
        Color c = known ? KindColor(card.Kind) : new Color(0.3f, 0.3f, 0.4f);
        var face = new PanelContainer { CustomMinimumSize = new Vector2(width, width * 1.5f), MouseFilter = Control.MouseFilterEnum.Pass };
        face.AddThemeStyleboxOverride("panel", Panel(new Color(0.07f, 0.065f, 0.13f), c, 3, 12, (int)(width * 0.05f)));
        var box = new VBoxContainer { MouseFilter = Control.MouseFilterEnum.Ignore };
        face.AddChild(box);
        if (known)
            box.AddChild(new TextureRect
            {
                Texture = GD.Load<Texture2D>($"res://cards/{card.Id}.png"), ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize, StretchMode = TextureRect.StretchModeEnum.KeepAspectCovered,
                CustomMinimumSize = new Vector2(0, width * 1.08f), ClipContents = true, MouseFilter = Control.MouseFilterEnum.Ignore,
            });
        else
        {
            var q = Label("?", (int)(width * 0.45f), new Color(0.35f, 0.35f, 0.46f));
            q.CustomMinimumSize = new Vector2(0, width * 1.08f); q.VerticalAlignment = VerticalAlignment.Center;
            box.AddChild(q);
        }
        var name = Label(known ? card.Name : "Not found yet", (int)Mathf.Max(15, width * 0.085f), known ? Text : Dim);
        name.AddThemeFontOverride("font", titleFont);
        name.AutowrapMode = TextServer.AutowrapMode.WordSmart;
        box.AddChild(name);
        if (width > 150) box.AddChild(Label(card.Kind, (int)Mathf.Max(16, width * 0.066f), c));
        return face;
    }

    public void ShowNewCard(Card card) => newCards.Enqueue(card);

    void SlideCard(Card card)
    {
        cardShown = CardFace(card, true, 190);
        cardShown.Theme = theme;
        cardShown.MouseFilter = Control.MouseFilterEnum.Ignore;
        Put(play, cardShown, 1, 0.5f, 20, -190, 190, 285);
        var t = CreateTween();
        float hidden = cardShown.Position.X;
        t.TweenProperty(cardShown, "position:x", hidden - 246, 0.5).SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.Out);
        t.TweenInterval(2.4);
        t.TweenProperty(cardShown, "position:x", hidden, 0.4);
        t.TweenCallback(Callable.From(() => { cardShown.QueueFree(); cardShown = null; }));
    }

    public void ToggleCards()
    {
        if (menu is { Name: var n } && n == "Cards") Back();
        else if (!MenuOpen) { Pause(true); ShowCards(() => Pause(false)); }
    }

    void ShowCards(Action back)
    {
        var box = OpenMenu("Cards", "Cards", back, out _);
        box.AddChild(Label($"{G.Save.Cards.Count} of {Story.Cards.Length} found.  Cards stay with you when you climb again.", 20, Dim));
        var row = new HBoxContainer { Alignment = BoxContainer.AlignmentMode.Center }; row.AddThemeConstantOverride("separation", 30);
        box.AddChild(row);
        var grid = new GridContainer { Columns = 6 };
        grid.AddThemeConstantOverride("h_separation", 10); grid.AddThemeConstantOverride("v_separation", 10);
        row.AddChild(grid);
        var detail = new VBoxContainer { CustomMinimumSize = new Vector2(330, 0) };
        row.AddChild(detail);
        void Show(Card card)
        {
            foreach (Node n in detail.GetChildren()) { detail.RemoveChild(n); n.QueueFree(); }
            bool known = G.Save.Cards.Contains(card.Id);
            detail.AddChild(CardFace(card, known, 270));
            var text = Label(known ? card.Text : "Someone or something you haven't met.", 20, Text);
            text.AutowrapMode = TextServer.AutowrapMode.WordSmart;
            text.CustomMinimumSize = new Vector2(320, 0);
            detail.AddChild(text);
        }
        foreach (Card card in Story.Cards)
        {
            var face = CardFace(card, G.Save.Cards.Contains(card.Id), 122);
            face.MouseEntered += () => { Show(card); G.Sound.Play("tick", 1, -16); };
            grid.AddChild(face);
        }
        Show(Story.Cards.First(c => G.Save.Cards.Contains(c.Id) || c == Story.Cards[^1]));
        box.AddChild(Centred(Button("Back", Back, 240)));
    }

    static Control Centred(Control c) { var row = new CenterContainer(); row.AddChild(c); return row; }

    // ---------- menus ----------
    void Pause(bool on)
    {
        GetTree().Paused = on;
        G.FreeMouse(on || Talking);
        if (!on) HideMenus();
    }

    /// Escape: close what is open, or pause.
    public void Back()
    {
        if (menuBack != null) { var act = menuBack; menuBack = null; act(); }
        else if (!MenuOpen) ShowPause();
    }

    public void HideMenus() { menu?.QueueFree(); menu = null; menuBack = null; }

    /// Puts the keyboard on the first button of whatever just opened.
    void FocusFirst(Node screen) => Callable.From(() =>
    {
        if (!IsInstanceValid(screen) || !screen.IsInsideTree()) return;
        screen.FindChildren("*", "Button", true, false).Cast<Button>().FirstOrDefault(b => b.IsVisibleInTree())?.GrabFocus();
    }).CallDeferred();

    VBoxContainer OpenMenu(string name, string heading, Action back, out Control page, float shade = 0.8f)
    {
        HideMenus();
        menuBack = back;
        page = menu = Full(this);
        menu.Name = name;
        Fill(menu, new ColorRect { Color = new Color(0.015f, 0.015f, 0.045f, shade) });
        var centre = new CenterContainer();
        Fill(menu, centre);
        var box = new VBoxContainer(); box.AddThemeConstantOverride("separation", 12);
        centre.AddChild(box);
        var title = Label(heading, 46, Kit.Brass); title.AddThemeFontOverride("font", titleFont);
        box.AddChild(title);
        FocusFirst(menu);
        return box;
    }

    void ShowPause()
    {
        Pause(true);
        var box = OpenMenu("Pause", "Paused", () => Pause(false), out _);
        box.AddChild(Button("Keep climbing", () => Pause(false)));
        box.AddChild(Button("Cards", () => ShowCards(ShowPause)));
        box.AddChild(Button("How to play", () => ShowHelp(ShowPause)));
        box.AddChild(Button("Settings", () => ShowSettings(ShowPause)));
        box.AddChild(Button("Save and return to title", () => { if (Talking) EndTalk(); G.Store(); G.ShowTitle(); }));
    }

    void ShowHelp(Action back)
    {
        var box = OpenMenu("Help", "How to play", back, out _);
        var grid = new GridContainer { Columns = 2 };
        grid.AddThemeConstantOverride("h_separation", 40); grid.AddThemeConstantOverride("v_separation", 7);
        box.AddChild(Centred(grid));
        foreach (var (key, what) in new[]
        {
            ("W A S D", "Move"), ("Mouse", "Look around"), ("Hold Shift", "Run"), ("Tap Shift", "Dodge in the direction you are moving"), ("Space", "Jump"),
            ("Ctrl or C", "Crouch"), ("E", "Use, talk or pick up"), ("Left click", "Strike. Every third blow is heavy"),
            ("Right click", "Hold to ward. Raise it just before a blow to stagger the foe"), ("Q", "Use your gift, earned on the first floor"),
            ("F", "Drink an ember draught"), ("X", "Walk or jog"), ("V", "Switch between third and first person"), ("Tab", "Cards"), ("Esc", "Pause"),
        })
        {
            grid.AddChild(Label(key, 21, Kit.Brass, HorizontalAlignment.Right));
            grid.AddChild(Label(what, 21, Text, HorizontalAlignment.Left));
        }
        var tip = Label("Every floor opens in three ways. Mind: solve the machine. Might: beat its guard. Heart: help someone.\nThe tower remembers which you choose.", 21, Dim);
        box.AddChild(tip);
        box.AddChild(Centred(Button("Back", Back, 240)));
    }

    void ShowSettings(Action back)
    {
        var box = OpenMenu("Settings", "Settings", () => { G.Store(); back(); }, out _);
        void Slide(string name, double min, double max, double value, Action<float> set)
        {
            var row = new HBoxContainer(); row.AddThemeConstantOverride("separation", 24);
            var l = Label(name, 22, Text, HorizontalAlignment.Left); l.CustomMinimumSize = new Vector2(230, 0);
            var s = new HSlider { MinValue = min, MaxValue = max, Step = 0.05, Value = value, CustomMinimumSize = new Vector2(320, 34) };
            s.ValueChanged += v => { set((float)v); G.ApplySettings(); };
            row.AddChild(l); row.AddChild(s); box.AddChild(row);
        }
        void Tick(string name, bool value, Action<bool> set)
        {
            var b = new CheckButton { Text = name, ButtonPressed = value };
            b.Toggled += v => { set(v); G.ApplySettings(); G.Sound.Play("click"); };
            box.AddChild(b);
        }
        Slide("Mouse speed", 0.2, 3, G.Save.MouseSpeed, v => G.Save.MouseSpeed = v);
        Slide("Volume", 0, 1, G.Save.Volume, v => G.Save.Volume = v);
        Tick("Full screen", G.Save.Fullscreen, v => G.Save.Fullscreen = v);
        Tick("First-person view", G.Save.FirstPerson, v => G.Save.FirstPerson = v);
        Tick("Steady camera (no sway or shake)", G.Save.Steady, v => G.Save.Steady = v);
        box.AddChild(Centred(Button("Back", Back, 240)));
    }

    Label note;
    void TitleNote(string text) { if (note != null && IsInstanceValid(note)) note.Text = text; }

    public void ShowTitle(bool canContinue)
    {
        HideMenus();
        Fade(0, 1.2f);
        menu = Full(this);
        menu.Name = "Title";
        var side = new VBoxContainer(); side.AddThemeConstantOverride("separation", 12);
        Put(menu, side, 0, 0.5f, 110, -330, 660, 660);
        foreach (string word in new[] { "The Watching", "Tower" })
        {
            var l = Label(word, 88, Text, HorizontalAlignment.Left);
            l.AddThemeFontOverride("font", titleFont);
            l.AddThemeConstantOverride("line_spacing", -10);
            side.AddChild(l);
        }
        side.AddChild(Label("It remembers how you climb.", 26, Kit.Brass, HorizontalAlignment.Left));
        side.AddChild(new Control { CustomMinimumSize = new Vector2(0, 16) });
        void Add(string text, Action act) { var b = Button(text, act); b.SizeFlagsHorizontal = Control.SizeFlags.ShrinkBegin; side.AddChild(b); }
        void Title() => ShowTitle(canContinue);
        if (canContinue) Add("Continue", G.Begin);
        Add("New climb", () => { if (canContinue) ConfirmNew(Title); else G.NewClimb(); });
        Add($"Cards  ({G.Save.Cards.Count}/{Story.Cards.Length})", () => ShowCards(Title));
        Add("How to play", () => ShowHelp(Title));
        Add("Settings", () => ShowSettings(Title));
        Add("Quit", () => GetTree().Quit());
        note = Label("", 20, Kit.Of(Way.Might), HorizontalAlignment.Left); note.AutowrapMode = TextServer.AutowrapMode.WordSmart;
        side.AddChild(note);
        menuBack = Title;
        FocusFirst(menu);
    }

    void ConfirmNew(Action back)
    {
        var box = OpenMenu("Confirm", "Start again?", back, out _);
        box.AddChild(Label("Your unfinished climb will be replaced. Your cards are kept.", 22, Text));
        box.AddChild(Centred(Button("Start a new climb", G.NewClimb)));
        box.AddChild(Centred(Button("Back", Back)));
    }

    public void ShowEnding(Climb c)
    {
        var box = OpenMenu("Ending", Story.Title(c), null, out _, 0.72f);
        var row = Label(string.Join("     ", c.Finished.Select((w, i) => $"Floor {i + 1}: {w}")), 23, Kit.Of(c.Favourite).Lightened(0.3f));
        box.AddChild(row);
        var text = Label(Story.Epilogue(c), 23, Text);
        text.AutowrapMode = TextServer.AutowrapMode.WordSmart;
        text.CustomMinimumSize = new Vector2(860, 0);
        box.AddChild(text);
        var time = TimeSpan.FromSeconds(c.Seconds);
        box.AddChild(Label($"Time {(int)time.TotalMinutes}:{time.Seconds:00}     Falls {c.Falls}     Cards {G.Save.Cards.Count} of {Story.Cards.Length}     Climbs finished {G.Save.Completed}", 21, Dim));
        box.AddChild(Label("The door is open again. It wonders if you would do it differently.", 22, Kit.Brass));
        box.AddChild(Centred(Button("Climb again", G.NewClimb)));
        box.AddChild(Centred(Button("Return to title", G.ShowTitle)));
    }
}

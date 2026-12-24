using System.Linq;
using Godot;
using WatchingTower;

/// The player: movement, camera (over the shoulder or first person), staff, ward, dodge, gift and picking what to use.
public partial class Hero : CharacterBody3D
{
    const float Stroll = 1.9f, Walk = 4.2f, Run = 7.2f, Crouch = 2.2f, JumpSpeed = 7.1f, Fall = 18f;
    const float DodgeSpeed = 11.5f, DodgeTime = 0.24f, TapTime = 0.22f, SwingTime = 0.46f, StrikeAt = 0.16f;
    public const float GiftWait = 12;

    public Game G;
    public float Health = 100, Stamina = 100, GiftLeft, Yaw, Pitch;
    public float MaxHealth => G.Climb?.Items.Contains("pearl") == true ? 130 : 100;
    public bool Frozen;          // in a conversation, a menu or between rooms
    public Use Target { get; private set; }
    public bool Warding { get; private set; }
    public Camera3D Camera { get; private set; }
    public HeroBody Body { get; private set; }
    public Vector3 Eye => head.GlobalPosition;

    Node3D head, staff, hand;
    CapsuleShape3D body;
    CollisionShape3D bodyShape;
    MeshInstance3D mark, ward;
    OmniLight3D glow;
    float stride, landDip, stepped, coyote, jumpBuffer, shiftHeld, dodgeLeft, safeLeft, swing, wardAge, restWait, shake, sinceSwing = 9, fov = 70, zoom = 1, reach = 1, facing, airTime;
    int combo;
    bool struck, wasOnFloor = true;
    Vector3 dodgeWay;
    bool strolling;
    readonly SphereShape3D feeler = new() { Radius = 0.2f };

    public override void _Ready()
    {
        CollisionLayer = 2; CollisionMask = 1;
        FloorSnapLength = 0.35f;
        FloorMaxAngle = Mathf.DegToRad(50);
        body = new CapsuleShape3D { Radius = 0.34f, Height = 1.75f };
        bodyShape = new CollisionShape3D { Shape = body, Position = Vector3.Up * 0.875f };
        AddChild(bodyShape);
        head = new Node3D { Position = Vector3.Up * 1.62f };
        AddChild(head);
        Camera = new Camera3D { Fov = fov, Near = 0.04f, Far = 700 };
        head.AddChild(Camera);
        staff = Kit.Model("staff", Camera);
        hand = Kit.Model("hand", Camera);
        foreach (var m in Kit.Meshes(Camera)) m.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
        mark = Kit.Orb(hand, 0.021f, Kit.Of(null), new Vector3(0, 0.028f, 0.29f), 2);
        Body = HeroBody.Make(this);
        ward = Kit.Shape(head, new SphereMesh { Radius = 0.75f, Height = 1.5f }, Kit.Glow(Kit.Of(null), 0.5f, 0.16f), new Vector3(0, -0.05f, -1.0f));
        ward.Scale = new Vector3(1, 1, 0.12f);
        ward.Visible = false;
        ward.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
        glow = Kit.Lamp(head, new Vector3(0.3f, 0.1f, -0.5f), Kit.Of(null), 0.5f, 6);
        // A soft light from the camera that touches only characters, so nobody is a black shape from behind.
        Camera.AddChild(new OmniLight3D { LightColor = new Color(1, 0.93f, 0.86f), LightEnergy = 1.1f, OmniRange = 9, OmniAttenuation = 0.7f, LightCullMask = 2, LightSpecular = 0, Position = new Vector3(-0.8f, 0.8f, 0) });
        Dress();
    }

    /// The mark, ward and staff light all take the colour of the player's strongest way.
    public void Dress()
    {
        Color c = Kit.Of(G.Climb?.Favourite);
        mark.MaterialOverride = Kit.Glow(c, 2.4f);
        ward.MaterialOverride = Kit.Glow(c, 0.5f, 0.16f);
        glow.LightColor = c;
        Body.Dress(G.Climb?.Favourite);
    }

    public void PlaceAt(Vector3 at, float yaw)
    {
        Position = at; Yaw = yaw; Pitch = 0; Velocity = Vector3.Zero;
        dodgeLeft = swing = shake = 0; Warding = false; Target = null;
        Stamina = 100; facing = yaw + Mathf.Pi; reach = 1;
        Body.Rest(); Body.Go("idle", 1);
        ResetPhysicsInterpolation();
    }

    public void Look(Vector2 moved)
    {
        if (Frozen) return;
        float speed = 0.0024f * G.Save.MouseSpeed;
        Yaw -= moved.X * speed;
        Pitch = Mathf.Clamp(Pitch - moved.Y * speed, -1.45f, 1.45f);
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (Frozen) return;
        if (e.IsActionPressed("jump")) jumpBuffer = 0.13f;
        else if (e.IsActionPressed("strike")) Swing();
        else if (e.IsActionPressed("use")) { if (Target != null) { Body.Act("use", false); Target.Do(); } }
        else if (e.IsActionPressed("drink")) Drink();
        else if (e.IsActionPressed("gift")) UseGift();
        else if (e.IsActionPressed("walk")) strolling = !strolling;
        else if (e.IsActionPressed("run")) shiftHeld = 0;
        else if (e.IsActionReleased("run") && shiftHeld < TapTime) Dodge();
    }

    public override void _PhysicsProcess(double delta)
    {
        float dt = (float)delta;
        shiftHeld += dt; coyote -= dt; jumpBuffer -= dt; safeLeft -= dt; restWait -= dt; sinceSwing += dt;
        GiftLeft = Mathf.Max(0, GiftLeft - dt);

        Vector2 stick = Frozen ? Vector2.Zero : Input.GetVector("left", "right", "forward", "back");
        Vector3 want = new Vector3(stick.X, 0, stick.Y).Rotated(Vector3.Up, Yaw);
        bool low = !Frozen && Input.IsActionPressed("crouch") || body.Height < 1.6f && !RoomToStand();
        bool running = !low && !Warding && want.LengthSquared() > 0.1f && stick.Y < 0.3f && Input.IsActionPressed("run") && Stamina > 1;
        bool wading = G.Room != null && GlobalPosition.Y < G.Room.WaterLevel - 0.25f;

        Warding = !Frozen && Input.IsActionPressed("ward") && Stamina > 0 && swing <= 0;
        wardAge = Warding ? wardAge + dt : 0;
        if (running) { Stamina -= 14 * dt; restWait = 0.5f; }
        else if (restWait <= 0 && !Warding) Stamina = Mathf.Min(100, Stamina + 30 * dt);
        Stamina = Mathf.Max(0, Stamina);

        float speed = (low ? Crouch : running ? Run : strolling ? Stroll : Walk) * (Warding ? 0.55f : 1) * (wading ? 0.68f : 1);
        Vector3 v = Velocity;
        bool floor = IsOnFloor();
        if (floor) coyote = 0.1f;
        else v.Y -= Fall * dt * (v.Y < 0 ? 1.25f : 1);
        if (jumpBuffer > 0 && coyote > 0 && !Frozen) { v.Y = JumpSpeed; jumpBuffer = coyote = 0; airTime = 1; G.Sound.Play("jump"); }

        var flat = new Vector3(v.X, 0, v.Z);
        if (dodgeLeft > 0) { dodgeLeft -= dt; flat = dodgeWay * DodgeSpeed; }
        else flat = flat.Lerp(want * speed, 1 - Mathf.Exp(-(floor ? 13 : 3.5f) * dt));
        Velocity = new Vector3(flat.X, v.Y, flat.Z);
        float falling = Velocity.Y;
        if (floor && falling <= 0) stepped += Kit.StepUp(this, flat * dt);
        MoveAndSlide();

        if (IsOnFloor() && !wasOnFloor && falling < -3)
        {
            landDip = Mathf.Min(0.22f, -falling * 0.02f); G.Sound.Play("land");
            Kit.Burst(G.Room, GlobalPosition + Vector3.Up * 0.08f, new Color(0.55f, 0.5f, 0.6f), 10, 1.8f);
            if (flat.Length() < 1.5f && !Frozen) Body.Act("land", true);
        }
        wasOnFloor = IsOnFloor();
        if (GlobalPosition.Y < -25) Hurt(9999, false); // fell off the world

        body.Height = Kit.Damp(body.Height, low ? 1.15f : 1.75f, 14, dt);
        bodyShape.Position = Vector3.Up * body.Height / 2;

        float moving = new Vector2(Velocity.X, Velocity.Z).Length();
        if (IsOnFloor() && moving > 0.6f && dodgeLeft <= 0)
        {
            float before = stride;
            stride += moving * dt / (running ? 2.5f : 1.9f);
            if ((int)before != (int)stride) G.Sound.Play(wading ? "splash" : "step", (float)GD.RandRange(0.85, 1.15), low ? -14 : -6);
        }
        if (swing > 0) Strike(dt);
        Animate(dt, want, stick, low, running);
        Target = Frozen ? null : FindTarget();
    }

    /// Chooses the body's animation from what the player is doing, and turns it the way it is going.
    void Animate(float dt, Vector3 want, Vector2 stick, bool low, bool running)
    {
        float speed = new Vector2(Velocity.X, Velocity.Z).Length();
        airTime = IsOnFloor() ? 0 : airTime + dt;
        bool back = !running && stick.Y > 0.3f, side = !running && !back && !low && Mathf.Abs(stick.X) > 0.3f && stick.Y > -0.3f;
        if (Health <= 0) Body.Go("die", 1);
        else if (dodgeLeft <= 0 && airTime > 0.12f) Body.Go(Velocity.Y > 0.5f ? "jump" : "fall", 1);
        else if (low) Body.Go(speed > 0.5f ? "sneak" : "crouch", speed > 0.5f ? speed / 1.6f * (back ? -1 : 1) : 1);
        else if (speed < 0.5f) Body.Go("idle", 1);
        else if (side) Body.Go(stick.X < 0 ? "strafe_l" : "strafe_r", Mathf.Clamp(speed / 1.9f, 0.8f, 1.9f));
        else if (back) Body.Go(speed < 3 ? "backwalk" : "back", speed < 3 ? Mathf.Max(0.8f, speed / 1.2f) : speed / 2.4f);
        else if (speed < 3) Body.Go("walk", Mathf.Max(0.8f, speed / 1.5f));
        else if (speed < Walk + 1) Body.Go("jog", speed / 2.7f);
        else Body.Go("run", Mathf.Min(1.7f, speed / 4.4f));
        Body.Ward(Warding, dt);

        // Forward turns the body into the step. Backward and sideways keep it facing ahead.
        float to = facing;
        if (dodgeLeft > 0) to = Mathf.Atan2(dodgeWay.X, dodgeWay.Z);
        else if (Warding || sinceSwing < 0.55f || side) to = Yaw + Mathf.Pi;
        else if (want.LengthSquared() > 0.05f) to = back ? Mathf.Atan2(-want.X, -want.Z) : Mathf.Atan2(want.X, want.Z);
        if (Health > 0) facing = Mathf.LerpAngle(facing, to, 1 - Mathf.Exp(-(sinceSwing < 0.55f ? 26 : 13) * dt));
    }

    bool RoomToStand() => !TestMove(GlobalTransform, Vector3.Up * 0.6f);

    public override void _Process(double delta)
    {
        float dt = (float)delta;
        bool steady = G.Save.Steady;
        landDip = Kit.Damp(landDip, 0, 9, dt);
        stepped = Kit.Damp(stepped, 0, 12, dt);
        shake = Mathf.Max(0, shake - 2.4f * dt);
        float moving = Mathf.Min(1, new Vector2(Velocity.X, Velocity.Z).Length() / Walk) * (IsOnFloor() ? 1 : 0);
        float bob = steady ? 0 : Mathf.Sin(stride * Mathf.Pi) * 0.035f * moving;
        float sway = steady ? 0 : Mathf.Cos(stride * Mathf.Pi) * 0.02f * moving;
        Rotation = new Vector3(0, Yaw, 0);
        head.Position = new Vector3(sway, body.Height - 0.13f - stepped - (steady ? 0 : landDip) + Mathf.Abs(bob), 0);
        head.Rotation = new Vector3(Pitch, 0, 0);
        Body.GlobalPosition = GlobalPosition + Vector3.Down * stepped;
        Body.Rotation = new Vector3(0, facing, 0);

        // The camera sits behind the right shoulder and slides in when a wall is in the way.
        zoom = Mathf.MoveToward(zoom, G.Save.FirstPerson ? 0 : 1, dt * 4);
        Vector3 back = new Vector3(0.55f, 0.16f, 3.3f) * Mathf.SmoothStep(0, 1, zoom);
        float room = 1;
        if (zoom > 0)
        {
            var probe = new PhysicsShapeQueryParameters3D { Shape = feeler, Transform = new Transform3D(Basis.Identity, head.GlobalPosition), Motion = head.GlobalBasis * back, CollisionMask = 1 };
            float[] hit = GetWorld3D().DirectSpaceState.CastMotion(probe);
            room = hit.Length > 0 ? hit[0] : 1;
        }
        reach = Mathf.Min(room, Kit.Damp(reach, room, 5, dt));
        Vector3 jolt = steady ? Vector3.Zero : new Vector3((float)GD.RandRange(-1.0, 1.0), (float)GD.RandRange(-1.0, 1.0), 0) * shake * 0.06f;
        Camera.Position = back * reach + jolt;
        bool own = zoom < 0.15f;
        staff.Visible = hand.Visible = own;
        Body.Visible = Visible && !own && back.Length() * reach > 1f;
        bool fast = new Vector2(Velocity.X, Velocity.Z).Length() > Walk + 1;
        fov = Kit.Damp(fov, fast && !steady ? 78 : 70, 7, dt);
        Camera.Fov = fov;

        // The staff rests at the right, then sweeps across on a swing.
        float p = swing > 0 ? 1 - swing / SwingTime : 0;
        float arc = p < 0.3f ? -p / 0.3f * 0.35f : p < 0.6f ? Mathf.Lerp(-0.35f, 1, (p - 0.3f) / 0.3f) : Mathf.Lerp(1, 0, (p - 0.6f) / 0.4f);
        float side = combo % 2 == 1 ? 1 : -0.35f;
        float low = Warding ? 1 : 0;
        staff.Position = new Vector3(0.52f - arc * 0.25f * side - low * 0.2f, -1.70f - bob * 0.7f + arc * 0.1f, -0.85f - arc * 0.35f);
        staff.Rotation = new Vector3(-0.12f - arc * 1.05f, 0, -0.10f + arc * 0.75f * side + low * 0.45f);
        hand.Position = new Vector3(-0.36f + low * 0.2f, -0.36f + bob * 0.8f + low * 0.16f, -0.32f - low * 0.1f);
        hand.Rotation = new Vector3(0.35f + low * 0.8f, Mathf.Pi - 0.25f, -0.35f);
        ward.Visible = Warding;
        glow.LightEnergy = 0.5f + (swing > 0 ? 0.8f : 0) + (Warding ? 0.6f : 0);
    }

    // ---------- fighting ----------
    void Swing()
    {
        if (swing > 0.12f || Stamina < 5 || dodgeLeft > 0) return;
        combo = sinceSwing < 0.95f ? combo + 1 : 1;
        sinceSwing = 0;
        swing = SwingTime; struck = false;
        Stamina -= 8; restWait = 0.6f;
        G.Sound.Play("swing", (float)GD.RandRange(0.9, 1.1));
        Body.Act("swing" + ((combo - 1) % 3 + 1), new Vector2(Velocity.X, Velocity.Z).Length() < 1);
    }

    void Strike(float dt)
    {
        swing -= dt;
        if (struck || SwingTime - swing < StrikeAt) return;
        struck = true;
        bool heavy = combo % 3 == 0;
        Kit.Slash(this, Vector3.Up * (heavy ? 1.0f : 1.15f), heavy ? 1.45f : combo % 3 == 1 ? 0.22f : -0.22f, Kit.Of(G.Climb.Favourite));
        foreach (Monster m in G.Room.Foes.ToList())
        {
            Vector3 to = m.GlobalPosition - GlobalPosition;
            float height = to.Y; to.Y = 0;
            if (m.Brain.State == FoeState.Dead || Mathf.Abs(height) > 2 || to.Length() > 2.5f + m.Width) continue;
            if (to.Length() > m.Width + 0.4f && -Transform.Basis.Z.Dot(to.Normalized()) < 0.55f) continue;
            m.TakeHit(heavy ? 26 : 15, heavy);
            Shake(heavy ? 0.7f : 0.35f);
        }
    }

    void Dodge()
    {
        if (dodgeLeft > 0 || Stamina < 18 || !IsOnFloor()) return;
        Vector2 stick = Input.GetVector("left", "right", "forward", "back");
        if (stick.LengthSquared() < 0.1f) stick = new Vector2(0, 1); // no direction means a step back
        dodgeWay = new Vector3(stick.X, 0, stick.Y).Normalized().Rotated(Vector3.Up, Yaw);
        dodgeLeft = DodgeTime; safeLeft = DodgeTime + 0.1f;
        Stamina -= 18; restWait = 0.5f;
        G.Sound.Play("swing", 0.7f);
        Body.Act("dodge", true);
        Kit.Burst(G.Room, GlobalPosition + Vector3.Up * 0.1f, new Color(0.55f, 0.5f, 0.6f), 12, 2.4f);
    }

    /// Returns true if the blow was met by a perfectly timed ward.
    public bool Hurt(float damage, bool slam)
    {
        if (Health <= 0 || damage < 1000 && (safeLeft > 0 || Frozen)) return false;
        if (slam && !IsOnFloor() && damage < 1000) return false;
        if (Warding && !slam && damage < 1000)
        {
            if (wardAge < 0.28f)
            {
                G.Sound.Play("parry"); G.Hud.Toast("Perfect ward"); Shake(0.5f);
                return true;
            }
            damage *= 0.2f;
            Stamina = Mathf.Max(0, Stamina - 22); restWait = 0.8f;
            G.Sound.Play("block");
        }
        else G.Sound.Play("hurt");
        Health = Mathf.Max(0, Health - damage);
        safeLeft = 0.45f;
        Shake(1); G.Hud.Flash(damage);
        if (Health > 0) Body.Act("hurt", false);
        if (Health <= 0) G.HeroFell();
        return false;
    }

    public void Shake(float amount) => shake = Mathf.Max(shake, amount);

    void Drink()
    {
        if (G.Climb.Draughts <= 0) { G.Hud.Toast("No draughts left"); return; }
        if (Health >= MaxHealth) { G.Hud.Toast("You feel fine"); return; }
        G.Climb.Draughts--;
        Health = Mathf.Min(MaxHealth, Health + MaxHealth / 2);
        G.Sound.Play("drink");
        Body.Act("drink", false);
        G.Hud.Toast("Ember draught: health restored");
    }

    void UseGift()
    {
        if (G.Climb.Gift is not { } gift) { G.Hud.Toast("Finish a floor to earn a gift"); return; }
        if (GiftLeft > 0) return;
        GiftLeft = GiftWait;
        G.Sound.Play("gift");
        Body.Act("cast", false);
        G.Room.Gift(gift);
    }

    /// The usable thing nearest the middle of the view.
    Use FindTarget()
    {
        if (G.Room == null) return null;
        Vector3 eye = Eye, ahead = -head.GlobalBasis.Z;
        Use best = null;
        float bestScore = 0.72f;
        foreach (Use u in G.Room.Uses)
        {
            Vector3 to = u.Where - eye;
            float far = to.Length();
            if (far > u.Range || u.Prompt() == null) continue;
            float score = ahead.Dot(to / Mathf.Max(far, 0.01f)) + (far < 0.9f ? 0.2f : 0);
            if (score > bestScore) { bestScore = score; best = u; }
        }
        return best;
    }
}

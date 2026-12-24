using System;
using CollapsingTower;
using Godot;

/// Everything that makes a drop feel big: slow-down, shake, camera lift, sound and on-screen text.
public partial class Feedback : CanvasLayer
{
    // Tuning values for the "does it feel good?" step.
    const int BigHit = 20;          // kills in one step that trigger the slow-down
    const float SlowScale = 0.3f, SlowTime = 0.35f;
    const int BigSlab = 40;         // falling tiles that lift the camera
    const float LiftHeight = 9f, LiftTime = 1.5f;
    const float DropWindow = 1.5f;  // quiet seconds before the drop counter resets

    static int best;

    public float TimeScale { get; private set; } = 1;
    public float CameraLift { get; private set; }
    public Vector3 Shake { get; private set; }

    Label status, drop;
    AudioStreamPlayer smash, slam, impact, hurt;
    float slowLeft, liftLeft, shake, quiet;
    int dropCount;

    public override void _Ready()
    {
        status = AddLabel(26, 12);
        drop = AddLabel(64, 60);
        smash = AddSound(140, 0.15f, 0.5f);
        slam = AddSound(70, 0.35f, 0.5f);
        impact = AddSound(45, 0.7f, 0.7f);
        hurt = AddSound(320, 0.12f, 0.1f);
    }

    /// Call once per frame with real (not slowed) time, after the run has stepped.
    public void Track(float dt, Run run)
    {
        int kills = run.KillsThisStep;
        if (kills > 0) { dropCount += kills; quiet = 0; }
        else if ((quiet += dt) > DropWindow) dropCount = 0;

        if (kills >= BigHit) { slowLeft = SlowTime; impact.Play(); }
        if (run.Falling.Count >= BigSlab) liftLeft = LiftTime;
        shake = MathF.Min(1.2f, shake + kills * 0.02f);
        if (run.State == RunState.Playing) // the flags keep their last value once a run ends
        {
            if (run.Player.DidSmash) { smash.Play(); shake += 0.1f; }
            if (run.Player.DidSlam) { slam.Play(); shake += 0.4f; }
            if (run.Player.WasHurt) hurt.Play();
        }

        slowLeft -= dt; liftLeft -= dt;
        shake = MathF.Max(0, shake - 2.5f * dt);
        TimeScale = slowLeft > 0 ? SlowScale : 1;
        CameraLift = Mathf.Lerp(CameraLift, liftLeft > 0 ? LiftHeight : 0, MathF.Min(1, 6 * dt));
        Shake = new Vector3(Wobble(), Wobble(), Wobble()) * shake * 0.5f;
        ShowText(run);
    }

    void ShowText(Run run)
    {
        int kills = run.Crowd.Kills;
        status.Text = $"Health {run.Player.Health}     Floor {Math.Min(run.Player.Floor + 1, Run.FloorCount)}/{Run.FloorCount}     Pillars fail in {MathF.Max(0, run.PillarsLeft):0}     Dropped {kills}/{run.Crowd.Count}";
        status.Modulate = run.PillarsLeft < 10 || run.Player.Health <= 30 ? Colors.OrangeRed : Colors.White;
        if (run.State != RunState.Playing)
        {
            best = Math.Max(best, kills);
            string title = run.State == RunState.Escaped ? "YOU GOT OUT" : "YOU DIED";
            drop.Text = $"{title}\nDropped {kills} of {run.Crowd.Count}\nBest {best}\nR to go again";
        }
        else drop.Text = dropCount >= 10 ? $"{dropCount}" : "";
    }

    static float Wobble() => (float)GD.RandRange(-1.0, 1.0);

    /// Centred text across the full width, starting `top` pixels down.
    Label AddLabel(int size, int top)
    {
        var label = new Label { HorizontalAlignment = HorizontalAlignment.Center };
        label.AddThemeFontSizeOverride("font_size", size);
        label.AddThemeConstantOverride("outline_size", size / 4);
        label.AddThemeColorOverride("font_outline_color", Colors.Black);
        AddChild(label);
        label.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
        label.OffsetTop = top;
        return label;
    }

    /// Makes a thud in code: a falling tone mixed with noise, fading out.
    AudioStreamPlayer AddSound(float pitch, float seconds, float noise)
    {
        AudioStreamPlayer player = MakeSound(pitch, seconds, noise);
        AddChild(player);
        return player;
    }

    public static AudioStreamPlayer MakeSound(float pitch, float seconds, float noise)
    {
        const int Rate = 22050;
        var random = new Random(1);
        var data = new byte[(int)(Rate * seconds) * 2];
        for (int i = 0; i < data.Length / 2; i++)
        {
            float t = i / (float)Rate, fade = 1 - t / seconds;
            float tone = MathF.Sin(2 * MathF.PI * pitch * t * (0.6f + 0.4f * fade));
            float hiss = (float)random.NextDouble() * 2 - 1;
            short sample = (short)((tone * (1 - noise) + hiss * noise) * fade * fade * 26000);
            data[i * 2] = (byte)sample;
            data[i * 2 + 1] = (byte)(sample >> 8);
        }
        return new AudioStreamPlayer
        {
            Stream = new AudioStreamWav { Format = AudioStreamWav.FormatEnum.Format16Bits, MixRate = Rate, Data = data },
            MaxPolyphony = 4,
            VolumeDb = -8, // leaves room for several sounds at once
        };
    }
}

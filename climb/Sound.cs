using System;
using System.Collections.Generic;
using Godot;

/// All sound is made in code when the game starts, so there are no audio files.
public partial class Sound : Node
{
    const int Rate = 22050;
    public Game G;
    readonly Dictionary<string, AudioStreamWav> sounds = new();
    readonly List<AudioStreamPlayer> voices = new();
    readonly Dictionary<int, AudioStreamWav> tracks = new();
    AudioStreamPlayer music;
    int next, playing = -99;
    readonly Random random = new(5);

    public override void _Ready()
    {
        ProcessMode = ProcessModeEnum.Always;
        for (int i = 0; i < 14; i++) { var p = new AudioStreamPlayer(); AddChild(p); voices.Add(p); }
        music = new AudioStreamPlayer { VolumeDb = -15 };
        AddChild(music);

        // name: seconds, then the wave at time t with u running 0 to 1
        Add("step", 0.11f, (t, u) => (Hiss() * 0.5f + Tone(85, t)) * Drop(u, 3) * 0.5f);
        Add("jump", 0.18f, (t, u) => (Hiss() * 0.25f + Tone(190 + 160 * u, t) * 0.5f) * Drop(u, 2) * 0.5f);
        Add("land", 0.2f, (t, u) => (Hiss() * 0.4f + Tone(60, t)) * Drop(u, 2) * 0.8f);
        Add("splash", 0.28f, (t, u) => Hiss() * Drop(u, 2) * (0.35f + 0.2f * Tone(9, t)));
        Add("swing", 0.24f, (t, u) => Hiss() * Mathf.Sin(u * Mathf.Pi) * 0.35f);
        Add("hit", 0.24f, (t, u) => (Hiss() * 0.6f + Tone(120 - 60 * u, t)) * Drop(u, 2.5f) * 0.9f);
        Add("clang", 0.55f, (t, u) => (Tone(620, t) + Tone(1137, t) * 0.7f + Tone(1719, t) * 0.4f) * Drop(u, 5) * 0.33f);
        Add("parry", 0.8f, (t, u) => (Tone(880, t) + Tone(1320, t) + Tone(1763, t) * 0.6f) * Drop(u, 4) * 0.33f);
        Add("block", 0.3f, (t, u) => (Tone(210, t) + Hiss() * 0.3f) * Drop(u, 3) * 0.6f);
        Add("hurt", 0.3f, (t, u) => (Tone(170 - 80 * u, t) + Hiss() * 0.4f) * Drop(u, 2) * 0.7f);
        Add("thump", 0.35f, (t, u) => (Tone(75 - 30 * u, t) * 1.2f + Hiss() * 0.3f) * Drop(u, 3) * 0.8f);
        Add("slam", 0.8f, (t, u) => (Tone(52 - 20 * u, t) * 1.4f + Hiss() * 0.5f) * Drop(u, 3) * 0.75f);
        Add("fall", 1.1f, (t, u) => (Tone(130 - 95 * u, t) + Hiss() * 0.35f) * Drop(u, 1.6f) * 0.6f);
        Add("growl", 0.9f, (t, u) => Tone(58 + 8 * Tone(7, t), t) * (0.6f + 0.4f * Tone(31, t)) * Mathf.Sin(u * Mathf.Pi));
        Add("gears", 0.75f, (t, u) => (t * 11 % 1 < 0.18f ? Hiss() * 0.5f + Tone(330, t) * 0.4f : Tone(70, t) * 0.12f) * Drop(u, 0.8f));
        Add("pour", 1.0f, (t, u) => (Hiss() * 0.16f + Tone(380 + 260 * u + 60 * Tone(13, t), t) * 0.16f) * Mathf.Sin(u * Mathf.Pi));
        Add("pickup", 0.4f, (t, u) => (Tone(u < 0.35f ? 660 : 990, t)) * Drop(u, 2) * 0.35f);
        Add("chime", 1.3f, (t, u) => (Tone(784, t) + Tone(1175, t) * 0.6f + Tone(1568, t) * 0.35f) * Drop(u, 4) * 0.3f);
        Add("gift", 0.9f, (t, u) => (Tone(300 + 700 * u, t) + Tone(450 + 1050 * u, t) * 0.5f) * Mathf.Sin(u * Mathf.Pi) * 0.3f);
        Add("drink", 0.6f, (t, u) => Tone(220 + 90 * Mathf.Abs(Tone(5, t)), t) * Mathf.Sin(u * Mathf.Pi) * 0.4f);
        Add("locked", 0.22f, (t, u) => (Tone(140, t) + Hiss() * 0.25f) * (u is < 0.35f or > 0.5f ? 1 : 0) * 0.45f);
        Add("door", 1.5f, (t, u) => (Tone(62 + 16 * Tone(3, t), t) * 0.7f + Hiss() * 0.2f) * Mathf.Sin(u * Mathf.Pi));
        Add("click", 0.07f, (t, u) => Tone(520, t) * Drop(u, 2) * 0.35f);
        Add("tick", 0.04f, (t, u) => Tone(900, t) * Drop(u, 2) * 0.3f);
        Add("voice", 0.13f, (t, u) => (Tone(190, t) + Tone(381, t) * 0.5f + Tone(760, t) * 0.2f) * Mathf.Sin(u * Mathf.Pi) * 0.3f);
        float[] win = { 392, 494, 587, 784 };
        Add("win", 2.0f, (t, u) =>
        {
            float sum = 0;
            for (int i = 0; i < 4; i++) if (t > i * 0.16f) sum += Tone(win[i], t) * Mathf.Exp(-(t - i * 0.16f) * 2.2f);
            return sum * 0.28f;
        });
    }

    static float Tone(float pitch, float t) => Mathf.Sin(Mathf.Tau * pitch * t);
    static float Drop(float u, float speed) => Mathf.Exp(-u * speed) * (1 - u);
    float Hiss() => (float)random.NextDouble() * 2 - 1;

    void Add(string name, float seconds, Func<float, float, float> wave) => sounds[name] = Make(seconds, wave, false);

    static AudioStreamWav Make(float seconds, Func<float, float, float> wave, bool loop)
    {
        int n = (int)(Rate * seconds);
        var data = new byte[n * 2];
        for (int i = 0; i < n; i++)
        {
            float t = i / (float)Rate;
            short s = (short)(Mathf.Clamp(wave(t, i / (float)n), -1, 1) * 28000);
            data[i * 2] = (byte)s; data[i * 2 + 1] = (byte)(s >> 8);
        }
        return new AudioStreamWav { Format = AudioStreamWav.FormatEnum.Format16Bits, MixRate = Rate, Data = data, LoopMode = loop ? AudioStreamWav.LoopModeEnum.Forward : AudioStreamWav.LoopModeEnum.Disabled, LoopEnd = n };
    }

    public void Play(string name, float pitch = 1, float volume = -5)
    {
        var p = voices[next = (next + 1) % voices.Count];
        p.Stream = sounds[name]; p.PitchScale = pitch; p.VolumeDb = volume;
        p.Play();
    }

    /// A few syllables in a different pitch for each speaker.
    public void Speak(string who)
    {
        float pitch = who switch { "Odran" => 0.65f, "Wren" => 1.35f, "Isaura" => 1.1f, "The Weigher" => 0.35f, _ => 0 };
        if (pitch == 0) return;
        for (int i = 0; i < 4; i++)
            GetTree().CreateTimer(i * 0.13).Timeout += () => Play("voice", pitch * (float)GD.RandRange(0.88, 1.14), -9);
    }

    /// Slow music for each floor: two soft chords and a wandering tune that loop without a click.
    public void Music(int floor)
    {
        if (playing == floor) return;
        playing = floor;
        if (!tracks.TryGetValue(floor, out var track)) tracks[floor] = track = Compose(floor);
        music.Stream = track;
        music.Play();
    }

    static AudioStreamWav Compose(int floor)
    {
        const float Length = 24, Beat = 0.75f;
        float root = floor switch { 1 => 146.8f, 2 => 130.8f, 3 => 110f, 4 => 164.8f, 0 => 123.5f, _ => 98f };
        int[] scale = floor == 3 ? new[] { 0, 1, 5, 7, 8 } : floor is 0 or 4 ? new[] { 0, 2, 4, 7, 9 } : new[] { 0, 3, 5, 7, 10 };
        var random = new Random(floor + 20);
        float Note(int step) => root * Mathf.Pow(2, step / 12f);
        // Whole numbers of cycles over the loop, so the end meets the start.
        float Fit(float pitch) => Mathf.Round(pitch * Length) / Length;
        var pads = new[] { new[] { 0, 7, 12 }, new[] { -5, 0, 7 }, new[] { 0, scale[2], 12 }, new[] { -5, 2 + scale[1] % 2, 7 } };
        var tune = new float[(int)(Length / Beat)];
        for (int i = 0; i < tune.Length; i++) tune[i] = random.NextDouble() < 0.42 ? Fit(Note(12 + scale[random.Next(5)] + (random.NextDouble() < 0.25 ? 12 : 0))) : 0;
        return Make(Length, (t, _) =>
        {
            float sum = 0, bar = t / (Length / 4);
            int k = (int)bar % 4;
            float swell = Mathf.Sin((bar - (int)bar) * Mathf.Pi);
            foreach (int step in pads[k]) { float f = Fit(Note(step)); sum += (Tone(f, t) + 0.35f * Tone(Fit(f * 1.003f), t)) * swell * 0.13f; }
            for (int back = 0; back < 3; back++) // let each note ring on over the next two
            {
                int i = (int)(t / Beat) - back;
                float age = t - i * Beat;
                if (i < 0) i += tune.Length;
                if (tune[i] > 0) sum += (Tone(tune[i], t) + 0.3f * Tone(tune[i] * 2, t)) * Mathf.Exp(-age * 1.9f) * Mathf.Min(1, age * 60) * 0.17f;
            }
            return sum;
        }, true);
    }
}

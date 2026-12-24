using System;
using System.Collections.Generic;

namespace CollapsingTower.Toys;

public struct ToyInput
{
    public float MoveX, MoveZ, AimX, AimZ;
    public bool Hold, Dash, Special;
}

/// One 75-second round. Each toy adds its own way of hitting things.
public abstract class Toy
{
    public const float RoundTime = 75f;

    public readonly Swarm Swarm;
    public float X = Swarm.Arena / 2, Z = Swarm.Arena / 2, AimX, AimZ = -1;
    public float TimeLeft = RoundTime;
    public int Health = 100, Score, Kills, Level = 1;
    public bool Refill = true; // tests turn this off to control who is on the floor
    public bool Over => TimeLeft <= 0 || Health <= 0;

    // What happened this step, for effects.
    public int Hits;
    public bool Attacked, BigMoment, LeveledUp, WasHurt;

    protected float dashLeft, dashWait, safeLeft;
    int nextLevel = 40;

    protected Toy(int seed)
    {
        Swarm = new Swarm(1600, seed);
        for (int i = 0; i < 260; i++) Swarm.SpawnAround(X, Z, 7, 30, NewSize());
    }

    public void Step(float dt, ToyInput input)
    {
        Hits = 0; Attacked = BigMoment = LeveledUp = WasHurt = false;
        if (Over) return;
        TimeLeft -= dt; dashLeft -= dt; dashWait -= dt; safeLeft -= dt;
        AimX = input.AimX; AimZ = input.AimZ;

        Move(dt, input);
        Swarm.Step(dt, X, Z, CrowdSpeed, 0.5f);
        Act(dt, input);

        Hits += Swarm.Knocked;
        Swarm.Knocked = 0;
        Kills += Hits;
        Score += Hits;
        while (Kills >= nextLevel) { Level++; nextLevel = (int)(nextLevel * 1.7f) + 20; LeveledUp = true; Health = Math.Min(100, Health + 25); }
        TouchPlayer();

        if (!Refill) return;
        int wanted = Math.Min(900, 300 + (int)((RoundTime - TimeLeft) * 12));
        for (int i = 0; i < 4 && Swarm.Walking < wanted; i++) Swarm.SpawnAround(X, Z, SpawnFrom, SpawnFrom + 14, NewSize());
    }

    protected abstract void Act(float dt, ToyInput input);
    protected virtual float CrowdSpeed => 5 + 4 * (1 - TimeLeft / RoundTime); // ends as fast as the player
    protected virtual int TouchDamage => 8;
    protected virtual float SpawnFrom => 20;
    protected virtual float NewSize() => 1;

    protected virtual void Move(float dt, ToyInput input)
    {
        float length = MathF.Max(1, MathF.Sqrt(input.MoveX * input.MoveX + input.MoveZ * input.MoveZ));
        if (input.Dash && dashWait <= 0) { dashLeft = 0.18f; dashWait = 0.8f; }
        float speed = dashLeft > 0 ? 28 : 9;
        X = Clamp(X + input.MoveX / length * speed * dt);
        Z = Clamp(Z + input.MoveZ / length * speed * dt);
    }

    protected virtual void TouchPlayer()
    {
        if (safeLeft > 0 || dashLeft > 0 || Swarm.Near(X, Z, 1.15f).Count == 0) return;
        Health -= TouchDamage;
        safeLeft = 0.5f;
        WasHurt = true;
    }

    protected static float Clamp(float v) => MathF.Max(1, MathF.Min(Swarm.Arena - 1, v));
}

/// Big swings throw enemies, and thrown enemies knock over others.
public sealed class HammerToy : Toy
{
    public const float SwingTime = 0.36f;
    public const int PitCost = 80;
    public float Swing;          // counts down through a swing
    public int PitCharge;
    public float Reach => 3.4f + 0.2f * Level;

    public HammerToy(int seed) : base(seed) { }

    protected override void Act(float dt, ToyInput input)
    {
        Swing -= dt;
        if (input.Hold && Swing <= 0)
        {
            Swing = SwingTime;
            Attacked = true;
            float power = 16 + 0.8f * Level;
            foreach (int i in Swarm.Near(X, Z, Reach).ToArray())
            {
                float dx = Swarm.X[i] - X, dz = Swarm.Z[i] - Z, d = MathF.Sqrt(dx * dx + dz * dz) + 0.001f;
                dx /= d; dz /= d;
                if (dx * AimX + dz * AimZ < 0 && d > 1.1f) continue; // everything in front, but your back is open
                Swarm.Launch(i, (dx + AimX * 0.6f) * power * Swarm.Roll(0.7f, 1.1f), Swarm.Roll(6, 13), (dz + AimZ * 0.6f) * power * Swarm.Roll(0.7f, 1.1f), 0);
            }
        }
        if (input.Special && PitCharge >= PitCost)
        {
            PitCharge = 0;
            BigMoment = true;
            Swarm.PitX = X; Swarm.PitZ = Z; Swarm.PitRadius = 11 + Level; Swarm.PitLeft = 1.6f;
            foreach (int i in Swarm.Near(X, Z, Swarm.PitRadius).ToArray())
                Swarm.Launch(i, Swarm.Roll(-3, 3), Swarm.Roll(8, 16), Swarm.Roll(-3, 3), 9);
        }
        else PitCharge = Math.Min(PitCost, PitCharge + Swarm.Knocked);
    }
}

/// One charged punch starts a wave that topples everyone close enough to pass it on.
public sealed class DominoToy : Toy
{
    const float PassTime = 0.07f, FallTime = 0.25f;
    public float Charge;         // 0 to 1
    public int Chain, BestChain; // Chain keeps its value until the next punch
    public float Reach => 1.75f + 0.08f * Level;
    public bool ChainRunning { get; private set; }
    float wait;
    readonly List<int> fallen = new List<int>();
    readonly List<int> front = new List<int>();

    public DominoToy(int seed) : base(seed) { }

    protected override int TouchDamage => 4; // you have to stand close to the crowd in this one

    // The crowd hesitates while a chain runs, so you can watch it.
    protected override float CrowdSpeed => (ChainRunning ? 0.35f : 0.85f) * base.CrowdSpeed;

    protected override void Act(float dt, ToyInput input)
    {
        wait -= dt;
        if (input.Hold && wait <= 0) Charge = MathF.Min(1, Charge + dt / 0.6f);
        else if (Charge > 0 && !ChainRunning) { Punch(); Charge = 0; }
        if (ChainRunning) Spread();
    }

    void Punch()
    {
        wait = 0.25f;
        Attacked = true;
        Chain = 0;
        float reach = 2.6f + 2.5f * Charge;
        foreach (int i in Swarm.Near(X, Z, reach))
        {
            float dx = Swarm.X[i] - X, dz = Swarm.Z[i] - Z, d = MathF.Sqrt(dx * dx + dz * dz) + 0.001f;
            if ((dx * AimX + dz * AimZ) / d < 0.3f && d > 2.2f) continue;
            Knock(i, dx / d, dz / d, 0);
        }
        ChainRunning = Chain > 0;
    }

    void Knock(int i, float dirX, float dirZ, int links)
    {
        Swarm.Topple(i, dirX, dirZ, links);
        front.Add(i);
        fallen.Add(i);
        Chain++;
    }

    void Spread()
    {
        bool allDown = true;
        for (int k = front.Count - 1; k >= 0; k--)
        {
            int i = front[k];
            if (Swarm.Age[i] < PassTime) continue;
            front.RemoveAt(k);
            foreach (int j in Swarm.Near(Swarm.X[i], Swarm.Z[i], Reach))
            {
                float dx = Swarm.X[j] - Swarm.X[i], dz = Swarm.Z[j] - Swarm.Z[i], d = MathF.Sqrt(dx * dx + dz * dz) + 0.001f;
                if ((dx * Swarm.DirX[i] + dz * Swarm.DirZ[i]) / d < -0.3f) continue; // never straight back
                Knock(j, dx / d, dz / d, Swarm.Links[i] + 1);
            }
        }
        foreach (int i in fallen) if (Swarm.Age[i] < FallTime) { allDown = false; break; }
        if (front.Count > 0 || !allDown) return;

        // Everyone is down: pop them all into the air.
        foreach (int i in fallen) Swarm.Launch(i, Swarm.Roll(-4, 4), Swarm.Roll(9, 9 + MathF.Min(12, Chain / 20f)), Swarm.Roll(-4, 4), 9);
        fallen.Clear();
        ChainRunning = false;
        BestChain = Math.Max(BestChain, Chain);
        Score += Chain * Chain / 50; // long chains are worth far more than many short ones
        BigMoment = Chain >= 40;
    }
}

/// Roll enemies up, grow, then burst and fire them all outward.
public sealed class SnowballToy : Toy
{
    public const float StartRadius = 0.9f;
    public const int BurstCost = 25;
    public struct Passenger { public float X, Y, Z, Size; } // direction from the ball's centre, in the ball's own frame

    public float Radius = StartRadius, SpeedX, SpeedZ;
    public System.Numerics.Quaternion Turn = System.Numerics.Quaternion.Identity;
    public readonly List<Passenger> Riders = new List<Passenger>();
    float burstLeft;

    public SnowballToy(int seed) : base(seed) { }

    protected override float SpawnFrom => 20 + Radius * 3;
    protected override float NewSize()
    {
        float roll = Swarm.Roll(0, 1);
        if (Radius > 2.6f && roll < 0.10f) return 5;
        if (Radius > 1.5f && roll < 0.22f) return 3;
        return roll < 0.35f ? 1.8f : 1;
    }

    bool CanTake(float size) => size < Radius * 1.45f;

    protected override void Move(float dt, ToyInput input)
    {
        float length = MathF.Max(1, MathF.Sqrt(input.MoveX * input.MoveX + input.MoveZ * input.MoveZ));
        float top = 11 + Radius * 1.6f, grip = MathF.Min(1, 3.2f * dt);
        SpeedX += (input.MoveX / length * top - SpeedX) * grip;
        SpeedZ += (input.MoveZ / length * top - SpeedZ) * grip;
        if (input.Dash && dashWait <= 0) { dashWait = 1.2f; SpeedX *= 2.2f; SpeedZ *= 2.2f; }
        X = Clamp(X + SpeedX * dt); Z = Clamp(Z + SpeedZ * dt);
        float speed = MathF.Sqrt(SpeedX * SpeedX + SpeedZ * SpeedZ);
        if (speed > 0.01f)
        {
            var axis = new System.Numerics.Vector3(SpeedZ / speed, 0, -SpeedX / speed);
            Turn = System.Numerics.Quaternion.Normalize(System.Numerics.Quaternion.CreateFromAxisAngle(axis, speed * dt / Radius) * Turn);
        }
    }

    protected override void Act(float dt, ToyInput input)
    {
        burstLeft -= dt;
        for (int i = 0; i < Swarm.Capacity; i++) Swarm.Flees[i] = CanTake(Swarm.Size[i]) && Radius > 1.6f;

        foreach (int i in Swarm.Near(X, Z, Radius + 0.4f).ToArray())
        {
            float size = Swarm.Size[i], dx = Swarm.X[i] - X, dz = Swarm.Z[i] - Z, d = MathF.Sqrt(dx * dx + dz * dz) + 0.001f;
            if (CanTake(size)) { Take(i, dx, dz); continue; }
            if (safeLeft > 0) continue;
            // Too big: bounce off and lose some of the ball.
            safeLeft = 0.8f; WasHurt = true;
            SpeedX = -dx / d * 14; SpeedZ = -dz / d * 14;
            Radius = MathF.Max(StartRadius, Radius * 0.85f);
            Riders.RemoveRange(Riders.Count - Riders.Count / 4, Riders.Count / 4);
        }
        if (input.Hold && burstLeft <= 0 && Riders.Count >= BurstCost) Burst();
    }

    void Take(int i, float dx, float dz)
    {
        float size = Swarm.Size[i];
        Radius = MathF.Cbrt(Radius * Radius * Radius + 0.12f * size * size * size);
        var world = System.Numerics.Vector3.Normalize(new System.Numerics.Vector3(dx, Swarm.Roll(-0.6f, 0.9f) * Radius, dz));
        var own = System.Numerics.Vector3.Transform(world, System.Numerics.Quaternion.Inverse(Turn));
        Riders.Add(new Passenger { X = own.X, Y = own.Y, Z = own.Z, Size = size });
        Swarm.Remove(i);
        Hits++;
    }

    void Burst()
    {
        burstLeft = 1f;
        Attacked = BigMoment = true;
        Score += Riders.Count; // riders count again when fired
        foreach (Passenger p in Riders)
        {
            var out_ = System.Numerics.Vector3.Transform(new System.Numerics.Vector3(p.X, p.Y, p.Z), Turn);
            int i = Swarm.Spawn(X + out_.X * Radius, Z + out_.Z * Radius, p.Size);
            if (i < 0) break;
            float power = 26 + Radius * 3;
            Swarm.Launch(i, out_.X * power, 5 + MathF.Abs(out_.Y) * 12, out_.Z * power, 0);
            Swarm.Knocked--; // already counted when picked up
        }
        Riders.Clear();
        Radius = MathF.Max(StartRadius, Radius * 0.6f);
    }

    protected override void TouchPlayer() { } // the clock is the only way to lose
}

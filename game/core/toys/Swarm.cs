using System;
using System.Collections.Generic;

namespace CollapsingTower.Toys;

public enum Body : byte { Gone, Walking, Flying, Toppling, Lying }

/// The shared crowd for the three toys: chasing, crowding, and being thrown about.
public sealed class Swarm
{
    public const float Arena = 140f, Gravity = 32f;
    const float CellSize = 2f;
    const int Cells = (int)(Arena / CellSize);
    const int MaxLinks = 3; // how many times a hit can be passed from body to body

    public readonly int Capacity;
    public readonly float[] X, Y, Z, VX, VY, VZ, Size, Age, DirX, DirZ;
    public readonly int[] Links;    // how far down a chain of hits this body is
    public readonly bool[] Flees;
    public readonly Body[] State;
    public int Walking { get; private set; }
    public int Knocked;             // bodies thrown or toppled since the toy last read it

    // A temporary pit in the floor. Bodies over it keep falling.
    public float PitX, PitZ, PitRadius, PitLeft;

    readonly float[] pace;
    readonly int[] next, head = new int[Cells * Cells];
    readonly Stack<int> free = new Stack<int>();
    readonly List<int> near = new List<int>();
    readonly Random random;

    public Swarm(int capacity, int seed)
    {
        Capacity = capacity;
        random = new Random(seed);
        X = new float[capacity]; Y = new float[capacity]; Z = new float[capacity];
        VX = new float[capacity]; VY = new float[capacity]; VZ = new float[capacity];
        Size = new float[capacity]; Age = new float[capacity]; pace = new float[capacity];
        DirX = new float[capacity]; DirZ = new float[capacity];
        Links = new int[capacity]; Flees = new bool[capacity]; State = new Body[capacity];
        next = new int[capacity];
        for (int i = capacity - 1; i >= 0; i--) free.Push(i);
        Array.Fill(head, -1);
    }

    public float Roll(float from, float to) => from + (float)random.NextDouble() * (to - from);

    public int Spawn(float x, float z, float size)
    {
        if (free.Count == 0) return -1;
        int i = free.Pop();
        X[i] = Clamp(x); Y[i] = 0; Z[i] = Clamp(z);
        VX[i] = VY[i] = VZ[i] = Age[i] = 0;
        Size[i] = size; Links[i] = 0; Flees[i] = false;
        pace[i] = Roll(0.8f, 1.2f);
        State[i] = Body.Walking;
        Walking++;
        return i;
    }

    /// Spawns out of reach but close enough to arrive soon.
    public void SpawnAround(float x, float z, float from, float to, float size)
    {
        for (int attempt = 0; attempt < 8; attempt++)
        {
            float a = Roll(0, 2 * MathF.PI), d = Roll(from, to);
            float sx = x + MathF.Cos(a) * d, sz = z + MathF.Sin(a) * d;
            if (sx < 1 || sz < 1 || sx > Arena - 1 || sz > Arena - 1) continue;
            Spawn(sx, sz, size);
            return;
        }
    }

    public void Remove(int i)
    {
        if (State[i] == Body.Gone) return;
        if (State[i] == Body.Walking) Walking--;
        State[i] = Body.Gone;
        free.Push(i);
    }

    /// Throws a body. Counts it once, when it stops walking.
    public void Launch(int i, float vx, float vy, float vz, int links)
    {
        if (State[i] == Body.Walking) { Walking--; Knocked++; }
        State[i] = Body.Flying;
        VX[i] = vx; VY[i] = vy; VZ[i] = vz;
        Links[i] = links; Age[i] = 0;
        float d = MathF.Sqrt(vx * vx + vz * vz) + 0.001f;
        DirX[i] = vx / d; DirZ[i] = vz / d;
    }

    public void Topple(int i, float dirX, float dirZ, int links)
    {
        if (State[i] != Body.Walking) return;
        Walking--; Knocked++;
        State[i] = Body.Toppling;
        DirX[i] = dirX; DirZ[i] = dirZ;
        Links[i] = links; Age[i] = 0;
    }

    /// Walkers whose edge is within range. The list is reused by the next call.
    public List<int> Near(float x, float z, float radius)
    {
        near.Clear();
        const float LargestBody = 2.5f;
        float reach = radius + LargestBody;
        int x0 = Cell(x - reach), x1 = Cell(x + reach), z0 = Cell(z - reach), z1 = Cell(z + reach);
        for (int cz = z0; cz <= z1; cz++)
            for (int cx = x0; cx <= x1; cx++)
                for (int j = head[cz * Cells + cx]; j >= 0; j = next[j])
                {
                    if (State[j] != Body.Walking) continue;
                    float dx = X[j] - x, dz = Z[j] - z, r = radius + 0.45f * (Size[j] - 1);
                    if (dx * dx + dz * dz < r * r) near.Add(j);
                }
        return near;
    }

    public void Step(float dt, float playerX, float playerZ, float speed, float stopAt)
    {
        PitLeft -= dt;
        Array.Fill(head, -1);
        for (int i = 0; i < Capacity; i++)
        {
            if (State[i] != Body.Walking) continue;
            int cell = Cell(Z[i]) * Cells + Cell(X[i]);
            next[i] = head[cell];
            head[cell] = i;
        }
        for (int i = 0; i < Capacity; i++)
        {
            Age[i] += dt;
            if (State[i] == Body.Walking) Walk(i, dt, playerX, playerZ, speed, stopAt);
            else if (State[i] == Body.Flying) Fly(i, dt);
        }
    }

    public bool OverPit(float x, float z)
    {
        float dx = x - PitX, dz = z - PitZ, d = dx * dx + dz * dz;
        return PitLeft > 0 && d < PitRadius * PitRadius && d > 4; // the player keeps a spot to stand on
    }

    void Walk(int i, float dt, float playerX, float playerZ, float speed, float stopAt)
    {
        float dx = playerX - X[i], dz = playerZ - Z[i];
        float d = MathF.Sqrt(dx * dx + dz * dz) + 0.001f;
        float s = speed * pace[i] / (0.7f + 0.3f * Size[i]) * dt;
        if (Flees[i]) s = d < 9 ? -s * 0.6f : 0; // slow enough to be caught
        else if (d < stopAt + 0.45f * Size[i]) s = 0;
        DirX[i] = s < 0 ? -dx / d : dx / d;
        DirZ[i] = s < 0 ? -dz / d : dz / d;
        float mx = dx / d * s, mz = dz / d * s;

        int cx = Cell(X[i]), cz = Cell(Z[i]);
        float outX = 0, outZ = 0;
        for (int z = Math.Max(0, cz - 1); z <= Math.Min(Cells - 1, cz + 1); z++)
            for (int x = Math.Max(0, cx - 1); x <= Math.Min(Cells - 1, cx + 1); x++)
                for (int j = head[z * Cells + x]; j >= 0; j = next[j])
                {
                    if (j == i || State[j] != Body.Walking) continue;
                    float ax = X[i] - X[j], az = Z[i] - Z[j], gap = 0.45f * (Size[i] + Size[j]);
                    float sq = ax * ax + az * az;
                    if (sq >= gap * gap) continue;
                    float a = MathF.Sqrt(sq);
                    if (a < 0.001f) { outX += i > j ? 0.05f : -0.05f; continue; }
                    float push = (gap - a) * 0.5f * Size[j] / (Size[i] + Size[j]);
                    outX += ax / a * push; outZ += az / a * push;
                }
        X[i] = Clamp(X[i] + mx + MathF.Max(-0.2f, MathF.Min(0.2f, outX)));
        Z[i] = Clamp(Z[i] + mz + MathF.Max(-0.2f, MathF.Min(0.2f, outZ)));
        if (OverPit(X[i], Z[i])) Launch(i, 0, 0, 0, MaxLinks);
    }

    void Fly(int i, float dt)
    {
        VY[i] -= Gravity * dt;
        X[i] += VX[i] * dt; Y[i] += VY[i] * dt; Z[i] += VZ[i] * dt;
        if (Y[i] < -25) { Remove(i); return; }
        if (Y[i] < 0 && !OverPit(X[i], Z[i]))
        {
            if (Y[i] < -1.5f) return; // already down the pit: let it fall
            Y[i] = 0;
            if (VY[i] < -8) { VY[i] *= -0.35f; VX[i] *= 0.6f; VZ[i] *= 0.6f; }
            else { Remove(i); return; }
        }
        if (Links[i] >= MaxLinks || Y[i] > 2.2f * Size[i] || Y[i] < 0) return;
        float speed = MathF.Sqrt(VX[i] * VX[i] + VZ[i] * VZ[i]);
        if (speed < 5) return;
        List<int> hit = Near(X[i], Z[i], 0.95f * Size[i]);
        for (int k = 0; k < hit.Count; k++)
        {
            int j = hit[k];
            if (Size[j] > Size[i] * 1.6f) continue;
            float dx = X[j] - X[i], dz = Z[j] - Z[i], d = MathF.Sqrt(dx * dx + dz * dz) + 0.001f;
            Launch(j, VX[i] * 0.55f + dx / d * speed * 0.35f, Roll(5, 9), VZ[i] * 0.55f + dz / d * speed * 0.35f, Links[i] + 1);
            VX[i] *= 0.85f; VZ[i] *= 0.85f;
        }
    }

    static int Cell(float v) => Math.Max(0, Math.Min(Cells - 1, (int)(v / CellSize)));
    static float Clamp(float v) => MathF.Max(0.5f, MathF.Min(Arena - 0.5f, v));
}

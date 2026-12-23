using System;
using System.Collections.Generic;

namespace CollapsingTower;

/// One floor: solid tiles, cracks, and which tiles still hang from a pillar.
public sealed class FloorGrid
{
    public const int Size = 30;
    public const int TileCount = Size * Size;
    public const float TileSize = 2f;
    public const float Width = Size * TileSize;
    public const float FloorHeight = 12f;
    public const float CrackDelay = 0.6f;

    readonly bool[] solid = new bool[TileCount];
    readonly bool[] pillar = new bool[TileCount];
    readonly float[] crack = new float[TileCount]; // seconds left, 0 = not cracked
    readonly bool[] reached = new bool[TileCount];
    readonly int[] queue = new int[TileCount];
    bool pillarsFailed;

    /// Goes up whenever a tile disappears, so others know to recalculate.
    public int Version { get; private set; }

    public FloorGrid()
    {
        for (int i = 0; i < TileCount; i++) solid[i] = true;
        foreach (int px in new[] { 7, 21 })
            foreach (int pz in new[] { 7, 21 })
                for (int dx = 0; dx < 2; dx++)
                    for (int dz = 0; dz < 2; dz++)
                        pillar[(pz + dz) * Size + px + dx] = true;
    }

    public static float FloorY(int floor) => -floor * FloorHeight;
    public static float CentreX(int tile) => (tile % Size + 0.5f) * TileSize;
    public static float CentreZ(int tile) => (tile / Size + 0.5f) * TileSize;

    /// Tile under a point, or -1 when outside the floor.
    public static int TileAt(float x, float z)
    {
        if (x < 0 || z < 0 || x >= Width || z >= Width) return -1;
        return (int)(z / TileSize) * Size + (int)(x / TileSize);
    }

    public bool IsSolid(int tile) => tile >= 0 && solid[tile];
    public bool IsCracked(int tile) => crack[tile] > 0;
    public bool IsPillar(int tile) => pillar[tile];

    /// Cracks every normal tile whose centre is in range. Returns how many are newly cracked.
    public int Smash(float x, float z, float radius)
    {
        int count = 0;
        for (int i = 0; i < TileCount; i++)
        {
            if (!solid[i] || pillar[i] || crack[i] > 0) continue;
            float dx = CentreX(i) - x, dz = CentreZ(i) - z;
            if (dx * dx + dz * dz > radius * radius) continue;
            crack[i] = CrackDelay;
            count++;
        }
        return count;
    }

    /// The pillars give way. The next Update drops everything that is left.
    public void FailPillars()
    {
        Array.Clear(pillar, 0, TileCount);
        pillarsFailed = true;
    }

    /// Advances cracks and adds every tile that fell this step to `dropped`.
    public void Update(float dt, List<int> dropped)
    {
        bool changed = pillarsFailed;
        pillarsFailed = false;
        for (int i = 0; i < TileCount; i++)
        {
            if (crack[i] <= 0) continue;
            crack[i] -= dt;
            if (crack[i] > 0) continue;
            Remove(i, dropped);
            changed = true;
        }
        if (!changed) return;
        DropUnsupported(dropped);
        Version++;
    }

    void Remove(int tile, List<int> dropped)
    {
        solid[tile] = false;
        crack[tile] = 0;
        dropped.Add(tile);
    }

    void DropUnsupported(List<int> dropped)
    {
        Array.Clear(reached, 0, TileCount);
        int head = 0, tail = 0;
        for (int i = 0; i < TileCount; i++)
            if (pillar[i]) { reached[i] = true; queue[tail++] = i; }
        while (head < tail)
        {
            int t = queue[head++], x = t % Size;
            if (x > 0) Visit(t - 1, ref tail);
            if (x < Size - 1) Visit(t + 1, ref tail);
            if (t >= Size) Visit(t - Size, ref tail);
            if (t < TileCount - Size) Visit(t + Size, ref tail);
        }
        for (int i = 0; i < TileCount; i++)
            if (solid[i] && !reached[i]) Remove(i, dropped);
    }

    void Visit(int tile, ref int tail)
    {
        if (!solid[tile] || reached[tile]) return;
        reached[tile] = true;
        queue[tail++] = tile;
    }
}

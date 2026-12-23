using System;

namespace CollapsingTower;

public enum EnemyState : byte { Dead, Walking, Falling }

/// Every enemy on every floor, stored in flat arrays.
public sealed class CrowdSim
{
    public const float Radius = 0.45f;
    public const float Speed = 4.5f;
    public const float Gravity = 25f;
    public const float CrushRadius = 0.9f;

    public readonly float[] X, Y, Z;
    public readonly int[] Floor;
    public readonly EnemyState[] State;
    public int Count { get; private set; }
    public int Kills { get; private set; }

    readonly float[] fallSpeed, pushX, pushZ, pace;
    readonly int[] next;          // linked list of enemies sharing a tile
    readonly int[] head;          // first enemy in each tile of each floor
    readonly int[] distance = new int[FloorGrid.TileCount];
    readonly int[] queue = new int[FloorGrid.TileCount];
    readonly float[] flowX = new float[FloorGrid.TileCount];
    readonly float[] flowZ = new float[FloorGrid.TileCount];
    readonly bool[] clear = new bool[FloorGrid.TileCount]; // no hole between this tile and the player
    readonly FloorGrid[] floors;
    int flowFloor = -1, flowTile = -1, flowVersion = -1;

    public CrowdSim(FloorGrid[] floors, int capacity)
    {
        this.floors = floors;
        X = new float[capacity]; Y = new float[capacity]; Z = new float[capacity];
        Floor = new int[capacity]; State = new EnemyState[capacity];
        fallSpeed = new float[capacity]; pace = new float[capacity];
        pushX = new float[capacity]; pushZ = new float[capacity];
        next = new int[capacity];
        head = new int[floors.Length * FloorGrid.TileCount];
    }

    public int Spawn(int floor, float x, float z)
    {
        int i = Count++;
        X[i] = x; Z[i] = z; Y[i] = FloorGrid.FloorY(floor);
        Floor[i] = floor;
        State[i] = EnemyState.Walking;
        pace[i] = 0.8f + 0.4f * ((i * 37) % 100) / 100f; // spread speeds so the crowd isn't uniform
        return i;
    }

    public void Step(float dt, int activeFloor, float playerX, float playerZ)
    {
        UpdateFlow(activeFloor, playerX, playerZ);
        FillTiles();
        for (int i = 0; i < Count; i++)
        {
            if (State[i] == EnemyState.Walking)
            {
                if (Floor[i] == activeFloor) Walk(i, dt, playerX, playerZ);
                if (!floors[Floor[i]].IsSolid(FloorGrid.TileAt(X[i], Z[i])))
                {
                    State[i] = EnemyState.Falling;
                    fallSpeed[i] = 0;
                }
            }
            else if (State[i] == EnemyState.Falling) Fall(i, dt);
        }
    }

    /// Kills everyone standing on one tile (a slab landed there).
    public void CrushTile(int floor, int tile)
    {
        for (int j = head[floor * FloorGrid.TileCount + tile]; j >= 0; j = next[j])
            if (State[j] == EnemyState.Walking) Kill(j);
    }

    /// Shoves enemies away from a point. A shove can send them over an edge.
    public void Push(int floor, float x, float z, float radius, float force)
    {
        for (int i = 0; i < Count; i++)
        {
            if (State[i] != EnemyState.Walking || Floor[i] != floor) continue;
            float dx = X[i] - x, dz = Z[i] - z;
            float d = MathF.Sqrt(dx * dx + dz * dz);
            if (d > radius || d < 0.001f) continue;
            pushX[i] = dx / d * force;
            pushZ[i] = dz / d * force;
        }
    }

    public bool AnyNear(int floor, float x, float z, float radius)
    {
        for (int i = 0; i < Count; i++)
        {
            if (State[i] != EnemyState.Walking || Floor[i] != floor) continue;
            float dx = X[i] - x, dz = Z[i] - z;
            if (dx * dx + dz * dz < radius * radius) return true;
        }
        return false;
    }

    void Kill(int i)
    {
        if (State[i] == EnemyState.Dead) return;
        State[i] = EnemyState.Dead;
        Kills++;
    }

    void FillTiles()
    {
        for (int i = 0; i < head.Length; i++) head[i] = -1;
        for (int i = 0; i < Count; i++)
        {
            if (State[i] != EnemyState.Walking) continue;
            int cell = Floor[i] * FloorGrid.TileCount + FloorGrid.TileAt(X[i], Z[i]);
            next[i] = head[cell];
            head[cell] = i;
        }
    }

    void Walk(int i, float dt, float playerX, float playerZ)
    {
        int tile = FloorGrid.TileAt(X[i], Z[i]);
        float toX = playerX - X[i], toZ = playerZ - Z[i];
        float d = MathF.Sqrt(toX * toX + toZ * toZ);
        float dirX = flowX[tile], dirZ = flowZ[tile];
        // Head straight in when close, or when no hole is in the way. Otherwise follow the map around it.
        if ((clear[tile] || d < FloorGrid.TileSize * 1.5f) && d > 0.001f) { dirX = toX / d; dirZ = toZ / d; }

        float moveX = dirX * Speed * pace[i] * dt, moveZ = dirZ * Speed * pace[i] * dt;
        Separate(i, tile, ref moveX, ref moveZ);

        // Walking stops at an edge.
        FloorGrid grid = floors[Floor[i]];
        float nx = Clamp(X[i] + moveX), nz = Clamp(Z[i] + moveZ);
        if (grid.IsSolid(FloorGrid.TileAt(nx, Z[i]))) X[i] = nx;
        if (grid.IsSolid(FloorGrid.TileAt(X[i], nz))) Z[i] = nz;

        // A shove does not.
        X[i] = Clamp(X[i] + pushX[i] * dt);
        Z[i] = Clamp(Z[i] + pushZ[i] * dt);
        float fade = MathF.Max(0, 1 - 5 * dt);
        pushX[i] *= fade; pushZ[i] *= fade;
    }

    void Separate(int i, int tile, ref float moveX, ref float moveZ)
    {
        int tx = tile % FloorGrid.Size, tz = tile / FloorGrid.Size;
        int first = Floor[i] * FloorGrid.TileCount;
        float outX = 0, outZ = 0;
        for (int z = Math.Max(0, tz - 1); z <= Math.Min(FloorGrid.Size - 1, tz + 1); z++)
            for (int x = Math.Max(0, tx - 1); x <= Math.Min(FloorGrid.Size - 1, tx + 1); x++)
                for (int j = head[first + z * FloorGrid.Size + x]; j >= 0; j = next[j])
                {
                    if (j == i) continue;
                    float dx = X[i] - X[j], dz = Z[i] - Z[j];
                    float sq = dx * dx + dz * dz;
                    if (sq >= 4 * Radius * Radius) continue;
                    float d = MathF.Sqrt(sq);
                    if (d < 0.001f) { outX += i > j ? 0.05f : -0.05f; continue; }
                    float overlap = (2 * Radius - d) * 0.25f;
                    outX += dx / d * overlap;
                    outZ += dz / d * overlap;
                }
        moveX += MathF.Max(-0.2f, MathF.Min(0.2f, outX));
        moveZ += MathF.Max(-0.2f, MathF.Min(0.2f, outZ));
    }

    void Fall(int i, float dt)
    {
        fallSpeed[i] += Gravity * dt;
        Y[i] -= fallSpeed[i] * dt;
        int below = Floor[i] + 1;
        if (Y[i] > FloorGrid.FloorY(below)) return;
        if (below == floors.Length) { Kill(i); return; }
        Floor[i] = below;
        int tile = FloorGrid.TileAt(X[i], Z[i]);
        if (!floors[below].IsSolid(tile)) return; // a hole here too: keep falling
        Kill(i);
        CrushAround(below, tile, X[i], Z[i]);
    }

    void CrushAround(int floor, int tile, float x, float z)
    {
        int tx = tile % FloorGrid.Size, tz = tile / FloorGrid.Size;
        for (int cz = Math.Max(0, tz - 1); cz <= Math.Min(FloorGrid.Size - 1, tz + 1); cz++)
            for (int cx = Math.Max(0, tx - 1); cx <= Math.Min(FloorGrid.Size - 1, tx + 1); cx++)
                for (int j = head[floor * FloorGrid.TileCount + cz * FloorGrid.Size + cx]; j >= 0; j = next[j])
                {
                    if (State[j] != EnemyState.Walking) continue;
                    float dx = X[j] - x, dz = Z[j] - z;
                    if (dx * dx + dz * dz < CrushRadius * CrushRadius) Kill(j);
                }
    }

    /// One shared direction map: spread out from the player, then point each tile downhill.
    void UpdateFlow(int floor, float playerX, float playerZ)
    {
        int start = FloorGrid.TileAt(playerX, playerZ);
        FloorGrid grid = floors[floor];
        if (floor == flowFloor && start == flowTile && grid.Version == flowVersion) return;
        flowFloor = floor; flowTile = start; flowVersion = grid.Version;

        const int Far = int.MaxValue;
        for (int i = 0; i < distance.Length; i++) distance[i] = Far;
        int read = 0, write = 0;
        distance[start] = 0;
        queue[write++] = start;
        while (read < write)
        {
            int t = queue[read++], x = t % FloorGrid.Size;
            if (x > 0) Reach(t - 1, distance[t] + 1, grid, ref write);
            if (x < FloorGrid.Size - 1) Reach(t + 1, distance[t] + 1, grid, ref write);
            if (t >= FloorGrid.Size) Reach(t - FloorGrid.Size, distance[t] + 1, grid, ref write);
            if (t < FloorGrid.TileCount - FloorGrid.Size) Reach(t + FloorGrid.Size, distance[t] + 1, grid, ref write);
        }

        for (int t = 0; t < FloorGrid.TileCount; t++)
        {
            flowX[t] = flowZ[t] = 0;
            clear[t] = grid.IsSolid(t) && ClearLine(grid, FloorGrid.CentreX(t), FloorGrid.CentreZ(t), playerX, playerZ);
            if (distance[t] == Far || distance[t] == 0) continue;
            int x = t % FloorGrid.Size, z = t / FloorGrid.Size, best = distance[t];
            for (int dz = -1; dz <= 1; dz++)
                for (int dx = -1; dx <= 1; dx++)
                {
                    int nx = x + dx, nz = z + dz;
                    if (nx < 0 || nz < 0 || nx >= FloorGrid.Size || nz >= FloorGrid.Size) continue;
                    int n = nz * FloorGrid.Size + nx;
                    if (distance[n] >= best) continue;
                    // No cutting across the corner of a hole.
                    if (dx != 0 && dz != 0 && (!grid.IsSolid(z * FloorGrid.Size + nx) || !grid.IsSolid(nz * FloorGrid.Size + x))) continue;
                    best = distance[n];
                    float length = MathF.Sqrt(dx * dx + dz * dz);
                    flowX[t] = dx / length;
                    flowZ[t] = dz / length;
                }
        }
    }

    static bool ClearLine(FloorGrid grid, float x, float z, float toX, float toZ)
    {
        float dx = toX - x, dz = toZ - z;
        int steps = (int)(MathF.Sqrt(dx * dx + dz * dz) / 0.5f) + 1;
        for (int i = 1; i <= steps; i++)
            if (!grid.IsSolid(FloorGrid.TileAt(x + dx * i / steps, z + dz * i / steps))) return false;
        return true;
    }

    void Reach(int tile, int steps, FloorGrid grid, ref int write)
    {
        if (!grid.IsSolid(tile) || distance[tile] != int.MaxValue) return;
        distance[tile] = steps;
        queue[write++] = tile;
    }

    static float Clamp(float v) => MathF.Max(0.01f, MathF.Min(FloorGrid.Width - 0.01f, v));
}

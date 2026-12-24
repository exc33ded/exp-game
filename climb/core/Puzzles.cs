using System;
using System.Linq;

namespace WatchingTower;

/// Three planets on linked rings. Each ring has eight stops, marked by one to eight stars.
/// Wheel 0 turns ring 0, wheel 1 turns rings 0 and 1, wheel 2 turns rings 1 and 2.
public sealed class OrreryPuzzle
{
    public const int Stops = 8;
    public readonly int[] At = new int[3], Goal = new int[3];
    public bool Solved => At.SequenceEqual(Goal);

    public OrreryPuzzle(int seed)
    {
        var random = new Random(seed);
        for (int i = 0; i < 3; i++) Goal[i] = random.Next(Stops);
        do for (int i = 0; i < 3; i++) At[i] = random.Next(Stops);
        while (At.Zip(Goal).Any(p => p.First == p.Second)); // no planet starts in place
    }

    public void Turn(int wheel)
    {
        if (Solved) return;
        At[wheel] = (At[wheel] + 1) % Stops;
        if (wheel > 0) At[wheel - 1] = (At[wheel - 1] + 1) % Stops;
    }
}

/// Three glass cisterns holding 8, 5 and 3. Each wheel pours one into the next, round in a circle.
public sealed class WaterPuzzle
{
    public static readonly int[] Size = { 8, 5, 3 };
    public readonly int[] Level = { 8, 0, 0 };
    public readonly bool Deep;
    public int Stage { get; private set; }
    public bool Solved { get; private set; }

    public WaterPuzzle(bool deep) => Deep = deep;

    /// The marks to match now. -1 means that cistern does not matter.
    public int[] Goal => Stage == 0 ? new[] { -1, -1, 2 } : new[] { 4, 4, -1 };

    /// Pours until one is empty or the other is full. Returns how much moved.
    public int Turn(int wheel)
    {
        if (Solved) return 0;
        int to = (wheel + 1) % 3, moved = Math.Min(Level[wheel], Size[to] - Level[to]);
        Level[wheel] -= moved;
        Level[to] += moved;
        if (Goal.Select((g, i) => g < 0 || g == Level[i]).All(ok => ok))
        {
            if (Deep && Stage == 0) Stage = 1;
            else Solved = true;
        }
        return moved;
    }
}

/// Brass weights of 1, 3, 9 and 27. Each can go left with the stone, right against it, or stay off.
public sealed class ScalesPuzzle
{
    public readonly int[] Weights;
    public readonly int[] Side; // -1 left with the stone, 0 off, 1 right
    public readonly int Stone;
    public int Tilt => Weights.Select((w, i) => w * Side[i]).Sum() - Stone; // below 0 leans to the stone
    public bool Solved => Tilt == 0;

    public ScalesPuzzle(int seed, bool hard)
    {
        Weights = hard ? new[] { 1, 3, 9, 27 } : new[] { 1, 3, 9 };
        Side = new int[Weights.Length];
        // Stones that need a weight on both sides, so adding up the right-hand side is not enough.
        int[] stones = hard ? new[] { 14, 16, 20, 25, 34 } : new[] { 5, 7, 11 };
        Stone = stones[new Random(seed).Next(stones.Length)];
    }

    public void Move(int weight)
    {
        if (!Solved) Side[weight] = Side[weight] == 0 ? 1 : Side[weight] == 1 ? -1 : 0;
    }
}

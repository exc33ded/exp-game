using System;

namespace CollapsingTower.Toys;

/// Plays badly but consistently. Used to test pacing and speed.
public static class ToyBot
{
    public static ToyInput Play(Toy toy)
    {
        float t = Toy.RoundTime - toy.TimeLeft;
        Swarm s = toy.Swarm;
        int nearest = -1;
        float best = float.MaxValue, sumX = 0, sumZ = 0;
        var ball = toy as SnowballToy;
        for (int i = 0; i < s.Capacity; i++)
        {
            if (s.State[i] != Body.Walking) continue;
            float dx = s.X[i] - toy.X, dz = s.Z[i] - toy.Z, d = dx * dx + dz * dz;
            if (d < 144) { sumX += dx; sumZ += dz; }
            if (ball != null && s.Size[i] >= ball.Radius * 1.45f) continue;
            if (d < best) { best = d; nearest = i; }
        }
        // Run in a wide loop, so the crowd bunches up behind.
        float tx = Swarm.Arena / 2 + 22 * MathF.Sin(t * 0.4f), tz = Swarm.Arena / 2 + 22 * MathF.Cos(t * 0.4f);
        var input = new ToyInput { MoveX = tx - toy.X, MoveZ = tz - toy.Z, AimZ = -1 };
        if (nearest < 0) return input;
        float ax = toy is DominoToy ? sumX : s.X[nearest] - toy.X, az = toy is DominoToy ? sumZ : s.Z[nearest] - toy.Z;
        float length = MathF.Sqrt(ax * ax + az * az) + 0.001f;
        input.AimX = ax / length; input.AimZ = az / length;
        input.Dash = toy.WasHurt;
        if (ball != null) { input.MoveX = input.AimX; input.MoveZ = input.AimZ; input.Hold = ball.Riders.Count > 300; }
        else if (toy is DominoToy domino) input.Hold = domino.Charge < 1;
        else { input.Hold = true; input.Special = true; }
        return input;
    }
}

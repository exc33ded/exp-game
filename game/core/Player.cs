using System;

namespace CollapsingTower;

public struct PlayerInput
{
    public float MoveX, MoveZ;
    public bool Jump, Dash, Smash;
}

/// Movement, smash and health for the Wrecker.
public sealed class Player
{
    public const float Speed = 8f, JumpSpeed = 9.5f, Gravity = 25f, MaxFall = 40f;
    public const float DashSpeed = 22f, DashTime = 0.18f, DashCooldown = 0.8f;
    public const float SmashReach = 2f, SmashRadius = 2.2f, SmashCooldown = 0.35f;
    public const float SlamSpeed = 30f, SlamRadius = 6f, SlamForce = 14f;
    public const float TouchRadius = 0.9f, SafeTime = 0.6f;
    public const int TouchDamage = 10;

    public float X = FloorGrid.Width / 2, Y, Z = FloorGrid.Width / 2;
    public float FaceX, FaceZ = -1;
    public int Floor, Health = 100;
    public bool Grounded = true;

    // What happened this step, for effects.
    public bool DidSmash, DidSlam, WasHurt;

    float fall, dashLeft, dashWait, smashWait, safeLeft;
    bool slamming;

    public void Step(float dt, PlayerInput input, FloorGrid[] floors, CrowdSim crowd)
    {
        DidSmash = DidSlam = WasHurt = false;
        dashWait -= dt; smashWait -= dt; safeLeft -= dt; dashLeft -= dt;

        float length = MathF.Sqrt(input.MoveX * input.MoveX + input.MoveZ * input.MoveZ);
        float moveX = 0, moveZ = 0;
        if (length > 0.01f)
        {
            float scale = 1 / MathF.Max(1, length);
            moveX = input.MoveX * scale; moveZ = input.MoveZ * scale;
            FaceX = input.MoveX / length; FaceZ = input.MoveZ / length;
        }

        if (input.Dash && dashWait <= 0) { dashLeft = DashTime; dashWait = DashCooldown; fall = 0; }
        bool dashing = dashLeft > 0;
        float speed = dashing ? DashSpeed : Speed;
        if (dashing) { moveX = FaceX; moveZ = FaceZ; }
        X = Clamp(X + moveX * speed * dt);
        Z = Clamp(Z + moveZ * speed * dt);

        if (Grounded && input.Jump) { Grounded = false; fall = -JumpSpeed; }
        if (Grounded && !dashing && !floors[Floor].IsSolid(FloorGrid.TileAt(X, Z))) { Grounded = false; fall = 0; }

        if (input.Smash && smashWait <= 0)
        {
            smashWait = SmashCooldown;
            if (Grounded)
            {
                floors[Floor].Smash(X + FaceX * SmashReach, Z + FaceZ * SmashReach, SmashRadius);
                DidSmash = true;
            }
            else { slamming = true; fall = SlamSpeed; }
        }

        if (!Grounded && !dashing) FallStep(dt, floors, crowd);

        if (Floor < floors.Length && Grounded && !dashing && safeLeft <= 0 && crowd.AnyNear(Floor, X, Z, TouchRadius))
        {
            Health -= TouchDamage;
            safeLeft = SafeTime;
            WasHurt = true;
        }
    }

    void FallStep(float dt, FloorGrid[] floors, CrowdSim crowd)
    {
        float before = Y;
        fall = MathF.Min(MaxFall, fall + Gravity * dt);
        Y -= fall * dt;
        float ground = FloorGrid.FloorY(Floor);
        if (fall > 0 && before >= ground && Y <= ground && floors[Floor].IsSolid(FloorGrid.TileAt(X, Z)))
        {
            Y = ground; fall = 0; Grounded = true;
            if (slamming) { crowd.Push(Floor, X, Z, SlamRadius, SlamForce); DidSlam = true; }
            slamming = false;
        }
        else if (Y < ground - 0.5f) Floor++; // past this floor, heading for the next
    }

    static float Clamp(float v) => MathF.Max(0.01f, MathF.Min(FloorGrid.Width - 0.01f, v));
}

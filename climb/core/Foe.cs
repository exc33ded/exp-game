using System;

namespace WatchingTower;

public enum FoeState { Asleep, Chase, Windup, Recover, Stagger, Dead }
public enum FoeKind { Sentinel, InkBeast, GreatBeast, Weigher }

/// How one enemy thinks and takes damage. The game moves and draws it.
public sealed class Foe
{
    public readonly FoeKind Kind;
    public readonly float MaxHealth, Speed, Reach, Damage, Armour, WindupTime, RecoverTime;
    public readonly bool CanSlam;

    public float Health { get; private set; }
    public FoeState State { get; private set; } = FoeState.Asleep;
    public float Timer { get; private set; }
    public bool Slam { get; private set; } // this attack hits all around, but a jump clears it
    int attacks;

    public Foe(FoeKind kind, bool hard = false)
    {
        Kind = kind;
        (MaxHealth, Speed, Reach, Damage, Armour, WindupTime, RecoverTime, CanSlam) = kind switch
        {
            FoeKind.Sentinel => (130f, 2.4f, 2.9f, 22f, 0.35f, 0.95f, 1.5f, false),
            FoeKind.InkBeast => (42f, 3.7f, 1.9f, 11f, 1f, 0.6f, 0.9f, false),
            FoeKind.GreatBeast => (120f, 3.0f, 2.8f, 20f, 1f, 0.8f, 1.2f, true),
            _ => (210f, 2.8f, 3.5f, 24f, 0.4f, 1.0f, 1.5f, true),
        };
        if (hard) { MaxHealth *= 1.35f; WindupTime *= 0.8f; RecoverTime *= 0.85f; }
        Health = MaxHealth;
    }

    public bool Open => State is FoeState.Recover or FoeState.Stagger;

    public void Wake() { if (State == FoeState.Asleep) Go(FoeState.Chase, 0.4f); }

    /// Moves time on. Returns true at the moment a blow lands.
    public bool Step(float dt, float distance)
    {
        Timer -= dt;
        switch (State)
        {
            case FoeState.Chase:
                if (Timer <= 0 && distance <= Reach * 0.85f)
                {
                    Slam = CanSlam && ++attacks % 3 == 0;
                    Go(FoeState.Windup, Slam ? WindupTime * 1.35f : WindupTime);
                }
                break;
            case FoeState.Windup when Timer <= 0:
                Go(FoeState.Recover, RecoverTime);
                return true;
            case FoeState.Recover or FoeState.Stagger when Timer <= 0:
                Go(FoeState.Chase, 0.25f);
                break;
        }
        return false;
    }

    /// Armour soaks most of a blow unless the foe is open. Returns the damage done.
    public float Hit(float damage)
    {
        if (State == FoeState.Dead) return 0;
        Wake();
        float done = Math.Min(Health, damage * (Open ? 1 : Armour));
        Health -= done;
        if (Health <= 0.01f) { Health = 0; Go(FoeState.Dead, 0); }
        return done;
    }

    public void StaggerFor(float seconds)
    {
        if (State is not (FoeState.Dead or FoeState.Asleep)) Go(FoeState.Stagger, seconds);
    }

    void Go(FoeState state, float seconds) { State = state; Timer = seconds; }
}

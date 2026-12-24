using System;
using Godot;

/// Something the player can walk up to and use. A null prompt means "not now".
public sealed class Use
{
    public Func<Vector3> At;
    public Func<string> Prompt;
    public Action Do;
    public float Range = 2.9f;
    public bool Matters = true; // shown by the Gift of Sight
    public Vector3 Where => At();
}

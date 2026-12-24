using System.Linq;
using Godot;
using WatchingTower;

/// The player's own body. Legs and arms are layered, so you can strike or ward while running.
public partial class HeroBody : Node3D
{
    static readonly string[] States = { "idle", "walk", "backwalk", "jog", "back", "strafe_l", "strafe_r", "run", "crouch", "sneak", "jump", "fall", "die" };
    static readonly string[] Upper = { "spine", "chest", "neck", "head", "arm_l", "arm_r", "fore_l", "fore_r", "hand_l", "hand_r", "cape1", "cape2" };

    public string State { get; private set; } = "";
    Rig rig;
    AnimationTree tree;
    AnimationNodeAnimation upperClip, wholeClip;
    float warding;

    public static HeroBody Make(Hero hero)
    {
        var b = new HeroBody { TopLevel = true };
        hero.AddChild(b);
        b.rig = Rig.Make("climber", b);
        b.Wire();
        return b;
    }

    // State -> pace -> ward (arms only) -> upper-body action -> whole-body action
    void Wire()
    {
        var blend = new AnimationNodeBlendTree();
        var move = new AnimationNodeTransition { XfadeTime = 0.13f };
        blend.AddNode("move", move);
        for (int i = 0; i < States.Length; i++)
        {
            move.AddInput(States[i]);
            blend.AddNode(States[i], new AnimationNodeAnimation { Animation = States[i] });
            blend.ConnectNode("move", i, States[i]);
        }
        blend.AddNode("pace", new AnimationNodeTimeScale());
        blend.ConnectNode("pace", 0, "move");
        var ward = new AnimationNodeBlend2 { FilterEnabled = true };
        blend.AddNode("ward", ward);
        blend.AddNode("wardpose", new AnimationNodeAnimation { Animation = "ward" });
        blend.ConnectNode("ward", 0, "pace"); blend.ConnectNode("ward", 1, "wardpose");
        var upper = new AnimationNodeOneShot { FadeInTime = 0.04f, FadeOutTime = 0.16f, FilterEnabled = true };
        blend.AddNode("upper", upper);
        blend.AddNode("upperclip", upperClip = new AnimationNodeAnimation { Animation = "swing1" });
        blend.ConnectNode("upper", 0, "ward"); blend.ConnectNode("upper", 1, "upperclip");
        blend.AddNode("whole", new AnimationNodeOneShot { FadeInTime = 0.04f, FadeOutTime = 0.14f });
        blend.AddNode("wholeclip", wholeClip = new AnimationNodeAnimation { Animation = "land" });
        blend.ConnectNode("whole", 0, "upper"); blend.ConnectNode("whole", 1, "wholeclip");
        blend.ConnectNode("output", 0, "whole");

        Animation sample = rig.Player.GetAnimation("idle");
        for (int i = 0; i < sample.GetTrackCount(); i++)
        {
            NodePath path = sample.TrackGetPath(i);
            if (path.GetSubNameCount() == 0 || !Upper.Contains(path.GetSubName(0).ToString())) continue;
            ward.SetFilterPath(path, true); upper.SetFilterPath(path, true);
        }
        rig.Player.Stop();
        tree = new AnimationTree { TreeRoot = blend };
        rig.Player.GetParent().AddChild(tree);
        tree.AnimPlayer = tree.GetPathTo(rig.Player);
        tree.Active = true;
        Go("idle", 1);
    }

    /// How high the head really is, for the playtest.
    public float HeadY()
    {
        var bones = (Skeleton3D)rig.FindChildren("*", "Skeleton3D", true, false)[0];
        return (bones.GlobalTransform * bones.GetBoneGlobalPose(bones.FindBone("head"))).Origin.Y - GlobalPosition.Y;
    }

    public void Go(string state, float pace)
    {
        tree.Set("parameters/pace/scale", pace);
        if (State == state) return;
        State = state;
        tree.Set("parameters/move/transition_request", state);
    }

    /// Plays a one-off action, on the arms only or on the whole body.
    public void Act(string clip, bool whole)
    {
        (whole ? wholeClip : upperClip).Animation = clip;
        tree.Set($"parameters/{(whole ? "whole" : "upper")}/request", (int)AnimationNodeOneShot.OneShotRequest.Fire);
    }

    public void Rest()
    {
        foreach (string s in new[] { "upper", "whole" }) tree.Set($"parameters/{s}/request", (int)AnimationNodeOneShot.OneShotRequest.Abort);
        warding = 0;
    }

    public void Ward(bool on, float dt) => tree.Set("parameters/ward/blend_amount", warding = Mathf.MoveToward(warding, on ? 1 : 0, dt * 9));

    /// The cape, crystal and mark take the colour of the player's strongest way.
    public void Dress(Way? way)
    {
        rig.Tint("Ch glow mind", way == null ? null : Kit.Of(way), true);
        rig.Tint("Ch teal cloth", way is null or Way.Mind ? null : Kit.Of(way).Darkened(0.42f));
    }
}

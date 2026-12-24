using System.Collections.Generic;
using System.Linq;
using Godot;

/// A character model with a skeleton: its look (outline, painted grain) and its animations.
public partial class Rig : Node3D
{
    static readonly string[] Loops = { "idle", "talk", "walk", "backwalk", "jog", "back", "strafe_l", "strafe_r", "run", "crouch", "sneak", "fall", "ward", "sleep", "stagger" };
    static ImageTexture grain;

    public AnimationPlayer Player { get; private set; }
    public List<MeshInstance3D> Skins { get; private set; }
    public string Now { get; private set; }

    public static Rig Make(string file, Node parent, Vector3 at = default, float turn = 0, float size = 1)
    {
        var r = new Rig { Position = at, Rotation = new Vector3(0, turn, 0), Scale = Vector3.One * size };
        parent.AddChild(r);
        var model = GD.Load<PackedScene>($"res://models/{file}.glb").Instantiate<Node3D>();
        r.AddChild(model);
        r.Player = model.FindChildren("*", "AnimationPlayer", true, false).Cast<AnimationPlayer>().First();
        r.Skins = Kit.Meshes(model).ToList();
        foreach (string loop in Loops)
            if (r.Player.HasAnimation(loop)) r.Player.GetAnimation(loop).LoopMode = Animation.LoopModeEnum.Linear;
        foreach (var skin in r.Skins) { Paint(skin.Mesh); skin.ExtraCullMargin = 2; skin.Layers = 3; } // layer 2: lit by the camera's soft light
        r.Play("idle");
        return r;
    }

    /// Dark outline, vertex shading and a coarse painted grain. Done once per model.
    static void Paint(Mesh mesh)
    {
        for (int i = 0; i < mesh.GetSurfaceCount(); i++)
        {
            if (mesh.SurfaceGetMaterial(i) is not StandardMaterial3D m || m.HasMeta("painted")) continue;
            m.SetMeta("painted", true);
            m.VertexColorUseAsAlbedo = true;
            bool ghost = m.Transparency != BaseMaterial3D.TransparencyEnum.Disabled;
            if (ghost) m.Transparency = BaseMaterial3D.TransparencyEnum.AlphaDepthPrePass;
            else m.NextPass = new StandardMaterial3D
            {
                AlbedoColor = new Color(0.02f, 0.016f, 0.035f), ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
                CullMode = BaseMaterial3D.CullModeEnum.Front, Grow = true, GrowAmount = 0.011f,
            };
            if (m.EmissionEnabled) continue;
            m.AlbedoTexture = Grain();
            m.TextureFilter = BaseMaterial3D.TextureFilterEnum.NearestWithMipmaps;
            m.RimEnabled = true; m.Rim = 0.25f; m.RimTint = 0.6f; // lifts characters off dark rooms
        }
    }

    static ImageTexture Grain()
    {
        if (grain != null) return grain;
        var random = new System.Random(2);
        var image = Image.CreateEmpty(48, 48, true, Image.Format.Rgb8);
        for (int y = 0; y < 48; y++)
            for (int x = 0; x < 48; x++)
            {
                float v = 0.86f + 0.14f * (float)random.NextDouble();
                image.SetPixel(x, y, new Color(v, v, v));
            }
        image.GenerateMipmaps();
        return grain = ImageTexture.CreateFromImage(image);
    }

    /// Recolours one of the model's materials on this character only. Null puts the original back.
    public void Tint(string material, Color? color, bool glow = false)
    {
        foreach (var skin in Skins)
            for (int i = 0; i < skin.Mesh.GetSurfaceCount(); i++)
            {
                if (skin.Mesh.SurfaceGetMaterial(i) is not StandardMaterial3D m || m.ResourceName != material) continue;
                if (color is not { } c) { skin.SetSurfaceOverrideMaterial(i, null); continue; }
                var copy = (StandardMaterial3D)m.Duplicate();
                copy.AlbedoColor = c;
                if (glow) copy.Emission = c;
                skin.SetSurfaceOverrideMaterial(i, copy);
            }
    }

    /// Starts an animation unless it is already the current one.
    public void Play(string name, float speed = 1, float blend = 0.18f, bool restart = false)
    {
        if (Now == name && !restart) { Player.SpeedScale = speed; return; }
        Now = name;
        Player.SpeedScale = speed;
        if (restart) Player.Stop(true);
        Player.Play(name, blend);
    }
}

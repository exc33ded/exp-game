using Godot;
using WatchingTower;

/// The island and the front door. Also the backdrop of the title screen.
public partial class Outside : Room
{
    public override void Build()
    {
        Spawn = new Vector3(0, 0.6f, 20.5f);
        Objective = "Go to the door.";
        Ambient = new Color(0.4f, 0.42f, 0.75f);
        AmbientEnergy = 0.5f;
        Kit.Solid(Kit.Model("outside", this));
        Kit.Sky(this, -19);
        Kit.Lamp(this, new Vector3(0, 5.2f, 15.5f), Kit.Of(null), 5, 15, true);
        Kit.Lamp(this, new Vector3(0, 34.5f, 15), new Color(1, 0.6f, 0.25f), 6, 14);
        for (int i = 0; i < 3; i++)
            foreach (float x in new[] { -5.2f, 5.2f }) Kit.Lamp(this, new Vector3(x, 1.9f, 15 + i * 4.2f), Kit.Of(null), 1.3f, 6);
        float[] bands = { 47, 55.5f, 63 };
        for (int i = 0; i < 3; i++) Kit.Lamp(this, new Vector3(0, bands[i], 13), Kit.Of((Way)i), 5, 16);
        for (int i = 0; i < 28; i++) // keeps the climber on the island
        {
            float a = Mathf.Tau * i / 28;
            Kit.Block(this, new BoxShape3D { Size = new Vector3(5.2f, 12, 0.5f) }, new Vector3(Mathf.Sin(a) * 21.5f, 4, 3 + Mathf.Cos(a) * 21.5f), new Vector3(0, a, 0));
        }
        Kit.Motes(this, new Color(0.7f, 0.8f, 1), 18, 8);
        AddUse(new Vector3(0, 1.4f, 12.9f), () => "Enter the tower", () =>
        {
            Climb.Entered = true;
            Climb.Items.Add("staff");
            G.Sound.Play("door");
            G.GoTo(0);
        }, 4);
    }
}

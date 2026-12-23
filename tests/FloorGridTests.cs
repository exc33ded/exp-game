using System.Collections.Generic;
using CollapsingTower;

public static class FloorGridTests
{
    // Cracks one tile exactly: the radius is too small to reach a neighbour.
    public static void Break(FloorGrid g, int x, int z) =>
        g.Smash(FloorGrid.CentreX(z * FloorGrid.Size + x), FloorGrid.CentreZ(z * FloorGrid.Size + x), 0.1f);

    public static List<int> Settle(FloorGrid g)
    {
        var dropped = new List<int>();
        g.Update(FloorGrid.CrackDelay + 0.01f, dropped);
        return dropped;
    }

    public static void CrackedTileFallsOnlyAfterTheDelay()
    {
        var g = new FloorGrid();
        var dropped = new List<int>();
        Break(g, 15, 15);
        g.Update(0.3f, dropped);
        Check.Equal(0, dropped.Count, "dropped early");
        g.Update(0.31f, dropped);
        Check.Equal(1, dropped.Count, "dropped after the delay");
        Check.That(!g.IsSolid(15 * FloorGrid.Size + 15), "tile should be gone");
    }

    public static void CutOffCornerFallsAsOneSlab()
    {
        var g = new FloorGrid();
        for (int i = 0; i <= 4; i++) Break(g, 4, i);
        for (int i = 0; i < 4; i++) Break(g, i, 4);
        Check.Equal(25, Settle(g).Count, "9 cut tiles plus the 16 inside");
    }

    public static void SectionStillJoinedStaysUp()
    {
        var g = new FloorGrid();
        for (int i = 0; i <= 4; i++) Break(g, 4, i);
        for (int i = 1; i < 4; i++) Break(g, i, 4); // leaves (0,4) as a bridge
        Check.Equal(8, Settle(g).Count, "only the cut tiles");
        Check.That(g.IsSolid(0), "corner should hang on");
    }

    public static void SmashingTheSameTileTwiceDoesNothingExtra()
    {
        var g = new FloorGrid();
        Check.Equal(1, g.Smash(31, 31, 0.1f), "first smash");
        Check.Equal(0, g.Smash(31, 31, 0.1f), "second smash");
        Check.Equal(1, Settle(g).Count, "dropped");
        Check.Equal(0, g.Smash(31, 31, 0.1f), "smash on a hole");
    }

    public static void PillarsCannotBeSmashed()
    {
        var g = new FloorGrid();
        g.Smash(FloorGrid.Width / 2, FloorGrid.Width / 2, 100);
        Check.Equal(FloorGrid.TileCount - 16, Settle(g).Count, "everything but four 2x2 pillars");
    }

    public static void FailingPillarsDropsTheWholeFloor()
    {
        var g = new FloorGrid();
        g.FailPillars();
        Check.Equal(FloorGrid.TileCount, Settle(g).Count, "dropped");
    }
}

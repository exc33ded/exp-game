using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;

namespace WatchingTower;

public enum Way { Mind, Might, Heart }

/// Everything the tower remembers about one climb. This is what gets saved.
public sealed class Climb
{
    public const int Floors = 3;

    public List<Way> Finished { get; set; } = new();    // one entry per floor, in order
    public HashSet<string> Items { get; set; } = new();
    public HashSet<string> Facts { get; set; } = new(); // things the player learned or did
    public int Draughts { get; set; } = 1;
    public int Seed { get; set; } = 1;
    public double Seconds { get; set; }
    public int Falls { get; set; }
    public bool Entered { get; set; }                   // has walked through the front door

    public int Floor => Finished.Count + 1;             // the floor being climbed, from 1
    public bool Complete => Finished.Count >= Floors;
    public Way? Gift => Finished.Count > 0 ? Finished[0] : null;
    public int Count(Way way) => Finished.Count(w => w == way);

    /// The way the tower mirrors: most used, and on a tie the one used most recently.
    public Way? Favourite => Finished.Count == 0 ? null
        : Enum.GetValues<Way>().OrderByDescending(Count).ThenByDescending(w => Finished.LastIndexOf(w)).First();

    /// What a Guardian may test: every way never used, or else the least used, oldest first.
    public List<Way> Challenges()
    {
        var unused = Enum.GetValues<Way>().Where(w => Count(w) == 0).ToList();
        if (unused.Count > 0) return unused;
        return new List<Way> { Enum.GetValues<Way>().OrderBy(Count).ThenBy(w => Finished.LastIndexOf(w)).First() };
    }

    public void Finish(Way way) { if (!Complete) Finished.Add(way); }
}

/// What stays between climbs: the climb in progress, the card collection and the settings.
public sealed class SaveData
{
    public Climb Current { get; set; }
    public HashSet<string> Cards { get; set; } = new();
    public int Completed { get; set; }
    public float MouseSpeed { get; set; } = 1;
    public float Volume { get; set; } = 0.8f;
    public bool Fullscreen { get; set; }
    public bool FirstPerson { get; set; }
    public bool Steady { get; set; } // no head movement or camera shake

    public void Write(string path)
    {
        // Write beside the old file first, so a crash can never leave half a save.
        string temp = path + ".new";
        File.WriteAllText(temp, JsonSerializer.Serialize(this));
        File.Move(temp, path, true);
    }

    /// Returns a usable save whatever is on disk. A damaged file is kept and reported.
    public static SaveData Read(string path, out string problem)
    {
        problem = null;
        if (!File.Exists(path)) return new SaveData();
        try
        {
            var data = JsonSerializer.Deserialize<SaveData>(File.ReadAllText(path)) ?? throw new JsonException("empty");
            data.Cards ??= new();
            if (data.Current is { } c && (c.Finished == null || c.Items == null || c.Facts == null || c.Finished.Count > Climb.Floors
                || c.Finished.Any(w => !Enum.IsDefined(w)))) throw new JsonException("bad climb");
            return data;
        }
        catch (Exception e) when (e is JsonException or IOException or UnauthorizedAccessException)
        {
            string kept = path + ".damaged";
            try { File.Copy(path, kept, true); } catch (Exception) { kept = path; }
            problem = "Your save could not be read, so this is a new start. The old file was kept as " + Path.GetFileName(kept) + ".";
            return new SaveData();
        }
    }
}

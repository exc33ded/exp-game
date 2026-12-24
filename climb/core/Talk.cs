using System.Collections.Generic;
using System.Linq;

namespace WatchingTower;

/// One thing the player can say. Needs hides it until that fact is known; "!fact" hides it once known.
public sealed record Choice(string Text, string Next, string Needs = null, string Learn = null, string Do = null);

public sealed record Line(string Speaker, string Text, params Choice[] Choices);

/// A conversation. It starts at "start" and ends when a choice leads to null.
public sealed class Talk
{
    readonly Dictionary<string, Line> lines;
    readonly Climb climb;
    public string At { get; private set; }
    public bool Over => At == null;
    public Line Now => lines[At];

    public Talk(Climb climb, Dictionary<string, Line> lines)
    {
        this.climb = climb;
        this.lines = lines;
        At = "start";
    }

    public List<Choice> Choices => Now.Choices.Where(c => c.Needs == null
        || (c.Needs[0] == '!' ? !climb.Facts.Contains(c.Needs[1..]) : climb.Facts.Contains(c.Needs))).ToList();

    /// Follows a choice and returns what the room should do about it, or null.
    public string Choose(int index)
    {
        Choice c = Choices[index];
        if (c.Learn != null) climb.Facts.Add(c.Learn);
        At = c.Next;
        return c.Do;
    }

    /// Every link leads somewhere, for tests.
    public IEnumerable<string> BrokenLinks() => lines.SelectMany(l => l.Value.Choices)
        .Where(c => c.Next != null && !lines.ContainsKey(c.Next)).Select(c => c.Next);

    public static Dictionary<string, Line> Say(string speaker, string text, string reply = "(Leave)") =>
        new() { ["start"] = new Line(speaker, text, new Choice(reply, null)) };
}

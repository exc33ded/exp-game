using System;
using System.Collections.Generic;
using System.Linq;

namespace WatchingTower;

public sealed record Card(string Id, string Kind, string Name, string Text);
public sealed record Book(string Id, string Title, string FirstLine, string Inside);

/// Every word the characters say, and every card.
public static class Story
{
    public static readonly Card[] Cards =
    {
        new("climber", "Person", "The Climber", "Nobody sent you. The door was simply open, and you have never been able to leave a door alone."),
        new("odran", "Person", "Odran, the Keeper", "Has greeted every climber for three hundred years. Remembers all of their names and none of their faces."),
        new("wren", "Person", "Wren, the Caretaker", "Can mend anything in the tower. Broke the Orrery on purpose, and will not say why unless you earn it."),
        new("isaura", "Person", "Isaura, the Librarian", "Drowned with her books and refused to stop working. The water is her fault. She is still looking for page one."),
        new("sentinel", "Foe", "The Brass Sentinel", "Built to guard the Orrery from thieves. Its plates turn most blows aside, except just after it swings."),
        new("inkbeast", "Foe", "Ink Beast", "What a story becomes when nobody finishes reading it. Hungry, and mostly teeth."),
        new("weigher", "Foe", "The Weigher", "The tower's conscience. It has no interest in what you are good at."),
        new("staff", "Item", "Walking Staff", "Good for hills, dark corners and disagreements."),
        new("draught", "Item", "Ember Draught", "Tastes like a campfire. Restores half your health."),
        new("core", "Item", "Sentinel's Core", "Still warm. It could power something much bigger than a sentinel."),
        new("letter", "Item", "Bram's Letter", "\"The planets only ever move floors forward, Wren. Keep them turning and I come home sooner. Your Bram.\""),
        new("toy", "Item", "Toy Planet", "Carved by an apprentice with more patience than skill. The plate reads: FOR WREN."),
        new("tidebook", "Item", "The Tidebook", "\"The moon leaned down, and the water stood up to meet her.\" Inside: For Elian, who never learned to swim."),
        new("pearl", "Item", "Ink Pearl", "The tower's thanks for doing a thing the long way. You feel sturdier just holding it."),
        new("sight", "Gift", "Gift of Sight", "Given to those who solve. See what matters in a room, even through walls."),
        new("force", "Gift", "Gift of Force", "Given to those who fight. Throw back everything around you."),
        new("echo", "Gift", "Gift of Echo", "Given to those who listen. Hear what a room remembers."),
    };

    public static Card Card(string id) => Cards.First(c => c.Id == id);

    public static string GiftCard(Way way) => way switch { Way.Mind => "sight", Way.Might => "force", _ => "echo" };
    public static string FloorName(int floor) => floor switch { 1 => "The Orrery", 2 => "The Sunken Library", 3 => "The Guardian's Scales", _ => "The Crown" };

    static Dictionary<string, Line> Lines(params (string Key, Line Line)[] lines) => lines.ToDictionary(l => l.Key, l => l.Line);

    // ---------- Ground hall ----------
    public static Talk Odran(Climb c)
    {
        const string o = "Odran";
        if (c.Floor == 1)
            return new Talk(c, Lines(
                ("start", new Line(o, "Ah. The door opened for you. It doesn't do that for everyone. I'm Odran. I keep the tower, or it keeps me.",
                    new Choice("What is this place?", "place"),
                    new Choice("How do I climb it?", "how"),
                    new Choice("I'm ready.", "ready"))),
                ("place", new Line(o, "A tower that watches. Every floor sets a test, and it pays attention to how you pass. Then it builds the next floor to suit.",
                    new Choice("To suit me?", "suit"), new Choice("How do I climb it?", "how"))),
                ("suit", new Line(o, "It gives thinkers something deeper to think about, and fighters something bigger to fight. And at the top it asks for whatever you've been avoiding.",
                    new Choice("How do I climb it?", "how"))),
                ("how", new Line(o, "Three ways through every floor. Mind: work out the machine. Might: beat what guards it. Heart: find out what someone needs. None of them is the right one.",
                    new Choice("Can I change my mind halfway?", "change"), new Choice("I'm ready.", "ready"))),
                ("change", new Line(o, "As often as you like. Only the way you finish is written down.", new Choice("I'm ready.", "ready"))),
                ("ready", new Line(o, "Turn the brass dial when you want to go up. And here, take this draught. The last climber left it. They won't need it. ...They went home, I mean.",
                    new Choice("(Take the draught)", null, "!odran_gift", "odran_gift", "draught"), new Choice("Thank you.", null, "odran_gift")))));
        string did = (c.Floor, c.Finished[^1]) switch
        {
            (2, Way.Mind) => "You set the planets right with your own hands. I felt the whole tower tick.",
            (2, Way.Might) => "You broke the sentinel. We heard it from down here. The cups are still rattling.",
            (2, _) => "You talked Wren round. I've been trying for eleven years.",
            (3, Way.Mind) => "You put the water back where it belongs, one pour at a time. Tidy work.",
            (3, Way.Might) => "So it's ink on your boots, is it? Do wipe them. Those things used to be stories.",
            (3, _) when c.Facts.Contains("lied") => "Isaura says you returned her book. Isaura is also still looking for her book. Curious.",
            (3, _) => "Isaura is humming. I'd forgotten that she hummed.",
            _ => "You've come a long way.",
        };
        string next = c.Floor == 2
            ? $"The lights changed when you came down. See? It has decided you are all {c.Favourite}. The library will expect more of that."
            : "Above you is the Weigher. It will ask for what you've avoided: " + string.Join(" or ", c.Challenges()) + ". You may refuse. You won't enjoy refusing.";
        return new Talk(c, Lines(
            ("start", new Line(o, did, new Choice("What's next?", "next"), new Choice("What did I gain?", "gift"))),
            ("gift", new Line(o, GiftWords(c.Gift.Value), new Choice("What's next?", "next"))),
            ("next", new Line(o, next, new Choice("(Leave)", null)))));
    }

    static string GiftWords(Way gift) => gift switch
    {
        Way.Mind => "Sight. Press Q, and the things that matter will shine, even through a wall.",
        Way.Might => "Force. Press Q, and anything too close will wish it wasn't. Cracked walls don't care for it either.",
        _ => "Echo. Press Q, and listen. Rooms remember what was said in them.",
    };

    // ---------- Floor 1 ----------
    public static Talk Wren(Climb c)
    {
        const string w = "Wren";
        return new Talk(c, Lines(
            ("start", new Line(w, "Mind the gears. And don't touch the wheels, I've got it stopped just how I want it.",
                new Choice("You stopped it on purpose?", "purpose"),
                new Choice("Who is Bram?", "bram", "wren_bram"),
                new Choice("I found this toy planet.", "toy", "toy"),
                new Choice("There was a letter stuck in the machine.", "letter", "letter"),
                new Choice("Goodbye.", null))),
            ("purpose", new Line(w, "When it turns, the floors move. Things that were above you aren't, any more. So it's staying still. That's all.",
                new Choice("What was above you?", "above"), new Choice("I need it to climb.", "need"))),
            ("need", new Line(w, "Then you can fight my sentinel for its core, or outwit the wheels. I won't help you. Sorry.", new Choice("What was above you?", "above"), new Choice("(Step back)", "start"))),
            ("above", new Line(w, "Bram. My apprentice. He rode the lift up, the Orrery turned, and his floor was gone. If I let it turn again, he could end up anywhere.",
                new Choice("I'm sorry.", "start", null, "wren_bram"))),
            ("bram", new Line(w, "Eleven years old and never put a tool back in his life. He used to hide things in the machine. I've never found them all.", new Choice("(Step back)", "start"))),
            ("toy", new Line(w, "Where did you... He carved that. He told me it was a potato. ...It's got my name on it.",
                new Choice("He was thinking of you.", "start", null, "wren_soft"))),
            ("letter", new Line(w, "That's his writing. I can't. You read it.",
                new Choice("\"The planets only ever move floors forward. Keep them turning and I come home sooner.\"", "read"))),
            ("read", new Line(w, "Forward. Round. They come round again. And I've had it stopped for all this time.",
                new Choice("Then let's start it. He's waiting.", "yes", "wren_soft"),
                new Choice("So it was your fault.", "no"),
                new Choice("(Give Wren a moment)", "start"))),
            ("no", new Line(w, "...Get away from my bench.", new Choice("(Step back)", "start"))),
            ("yes", new Line(w, "Stand clear of the big ring. Bram, you little menace, hold on.", new Choice("(Watch the planets move)", null, null, "bram_home", "heart")))));
    }

    // ---------- Floor 2 ----------
    public static readonly Book[] Books =
    {
        new("salt", "a blue book smelling of brine", "Salt first, said the sea, and the rest will follow.", "To my creditors."),
        new("moon", "a blue book with silver edges", "To keep a moon well, keep it hungry.", "For the astronomers, with apologies."),
        new("tide", "a blue book, its title worn away", "The moon leaned down, and the water stood up to meet her.", "For Elian, who never learned to swim."),
        new("word", "a blue book of grammar", "Every word was once a wave.", "For my patient students."),
    };

    public static Talk Read(Climb c, Book b) => new(c, Lines(
        ("start", new Line("", $"You open {b.Title}. It begins: \"{b.FirstLine}\"",
            new Choice("Look inside the cover.", "inside"),
            new Choice("Take it with you.", null, null, "read_" + b.Id, "take_" + b.Id),
            new Choice("Put it back.", null, null, "read_" + b.Id))),
        ("inside", new Line("", $"A dedication, in faded ink: \"{b.Inside}\"",
            new Choice("Take it with you.", null, null, "read_" + b.Id, "take_" + b.Id),
            new Choice("Put it back.", null, null, "read_" + b.Id)))));

    /// Deep is the longer version, for players the tower has marked as Heart.
    public static Talk Isaura(Climb c, string carrying, bool deep)
    {
        const string i = "Isaura";
        string won = deep ? "deep" : "thanks";
        var start = new List<Choice> { new("What happened here?", "what"), new("What does your book look like?", "look") };
        if (carrying != null) start.Add(new Choice("Is this your book?", carrying == "tide" ? "right" : "wrong"));
        start.Add(new Choice("I already put it back on the shelf. (Bluff)", "bluff"));
        start.Add(new Choice("Goodbye.", null));
        return new Talk(c, Lines(
            ("start", new Line(i, "Quiet, please. This is a library. ...Oh, never mind, everyone's drowned.", start.ToArray())),
            ("what", new Line(i, "I lost one book. One. And the water has been coming up to look for it ever since. Bring it back and the tide will go out.", new Choice("(Nod)", "start"))),
            ("look", new Line(i, "Blue. They're all blue, I know. It opens with a meeting. Two old friends who can never quite touch.", new Choice("(Nod)", "start"))),
            ("wrong", new Line(i, "No, dear. That's a perfectly good book, but it isn't about a meeting.", new Choice("I'll keep looking.", null, null, null, "drop"))),
            ("right", new Line(i, "The Tidebook. Oh, it's not even damp.", new Choice("(Hand it over)", won, null, "returned"))),
            ("bluff", new Line(i, "Did you? Then you'll have seen how it begins.",
                new Choice("\"Salt first, said the sea...\"", "caught"),
                new Choice("\"The moon leaned down, and the water stood up...\"", "fooled"),
                new Choice("\"Every word was once a wave.\"", "caught"),
                new Choice("I didn't look.", "caught"))),
            ("caught", new Line(i, "I've had two hundred years of people lying about books. You're not very good at it.", new Choice("(Step back)", null))),
            ("fooled", new Line(i, "...stood up to meet her. Yes. That's the one. You really did put it back.", new Choice("Of course.", won, null, "lied"))),
            ("deep", new Line(i, "One more thing. The tower says you're good with people. I wrote it for someone. I can't remember who. Did you see?",
                new Choice("Your students.", "forgot"),
                new Choice("Elian, who never learned to swim.", "elian"),
                new Choice("I don't know.", "forgot"))),
            ("forgot", new Line(i, "No. No, that's not the name. Look inside the cover, would you? I'll wait. I'm good at it.", new Choice("I'll go and look.", null))),
            ("elian", new Line(i, "Elian. He'd sit on the top shelf and I'd read to him from the water. ...Thank you. I'd put him down somewhere and lost my place.",
                new Choice("(Bow your head)", null, null, "elian", "heart"))),
            ("thanks", new Line(i, "There. Listen. The tide's going out.", new Choice("(Listen)", null, null, null, "heart")))));
    }

    // ---------- Floor 3 ----------
    public static Talk Weigher(Climb c)
    {
        const string w = "The Weigher";
        var ways = c.Challenges();
        Way own = c.Favourite.Value;
        var choices = ways.Select(way => new Choice($"Test my {way}.", null, null, null, "trial_" + way)).ToList();
        choices.Add(new Choice($"No. I'll do this with {own}. (Harder)", null, null, null, "hard_" + own));
        choices.Add(new Choice("Give me a moment.", null));
        string list = string.Join(" and ", c.Finished.GroupBy(f => f).Select(g => g.Count() == 2 ? $"{g.Key} twice" : $"{g.Key} once"));
        return new Talk(c, Lines(
            ("start", new Line(w, $"CLIMBER. I HAVE WEIGHED YOU. {list.ToUpperInvariant()}.", new Choice("And?", "and"))),
            ("and", new Line(w, "THE OTHER PAN IS LIGHT. " + string.Join(" OR ", ways).ToUpperInvariant() + ". SHOW ME WHAT YOU AVOID.", choices.ToArray()))));
    }

    static string Deed(int floor, Way way) => (floor, way) switch
    {
        (1, Way.Mind) => "I lined up the planets.",
        (1, Way.Might) => "I beat the sentinel and took its core.",
        (1, _) => "I helped Wren let go.",
        (_, Way.Mind) => "I moved the water with the wheels.",
        (_, Way.Might) => "I cleared the ink beasts from the drain.",
        _ => "I settled things with Isaura.",
    };

    /// The Heart trial. The right answer is always what this player really did.
    public static Talk Questions(Climb c, bool hard)
    {
        const string w = "The Weigher";
        var asked = new List<(string Text, List<(string Text, bool True)> Answers)>();
        for (int f = 1; f <= 2; f++)
        {
            int floor = f;
            asked.Add((f == 1 ? "THE PLANETS TURN AGAIN. WHOSE DOING, AND HOW?" : "THE LIBRARY IS DRY. HOW?",
                Enum.GetValues<Way>().Select(way => (Deed(floor, way), way == c.Finished[floor - 1])).ToList()));
        }
        asked.Add(("WHICH WAY DO YOU TRUST THE LEAST?", Enum.GetValues<Way>().Select(way => (way + ".", c.Challenges().Contains(way))).ToList()));
        if (hard)
        {
            bool settled = c.Finished[1] == Way.Heart, lied = c.Facts.Contains("lied");
            asked.Add(settled
                ? ("THE LIBRARIAN BELIEVED YOU. SHOULD SHE HAVE?", new() { ("Yes. I gave her the book.", !lied), ("No. I lied to her.", lied) })
                : ("SOMEONE LIVED IN THAT WATER. DID YOU HELP HER?", new() { ("Yes. I gave her what she needed.", false), ("No. I went past her.", true) }));
            string fell = c.Falls switch { 0 => "Never.", 1 => "Once.", _ => c.Falls + " times." };
            asked.Add(("HOW OFTEN DID YOU FALL ON THE WAY HERE?", new() { (fell, true), (c.Falls == 0 ? "Once." : "Never.", false), ("I would rather not say.", false) }));
        }
        var lines = new Dictionary<string, Line>();
        for (int i = 0; i < asked.Count; i++)
        {
            string next = i + 1 < asked.Count ? "q" + (i + 1) : "end";
            lines[i == 0 ? "start" : "q" + i] = new Line(w, asked[i].Text,
                asked[i].Answers.Select(a => new Choice(a.Text, a.True ? next : "false")).ToArray());
        }
        lines["false"] = new Line(w, "THAT IS NOT WHAT I SAW. THINK, AND COME BACK.", new Choice("(Step back)", null));
        lines["end"] = new Line(w, "YOU KNOW WHAT YOU ARE. FEW DO. THE SCALES ARE LEVEL.", new Choice("(Breathe out)", null, null, null, "heart"));
        return new Talk(c, lines);
    }

    // ---------- What Echo hears, and hints ----------
    public static string Echo(int floor) => floor switch
    {
        2 => "A voice under the water: \"She always read him the one about the moon and the water. For Elian, it said.\"",
        3 => "Your own voice, a little late, saying everything you did on the way up.",
        _ => "Old footsteps, going up. None coming down.",
    };

    public static string Hint(int floor) => floor switch
    {
        1 => "Mind: match each planet to the stars on the wall. Might: wake the sentinel. Heart: talk to Wren, and search the room.",
        2 => "Mind: match the marks on the glass. Might: clear the drain. Heart: find Isaura's book.",
        3 => "Speak to the Weigher to choose your trial.",
        _ => "Reach the light.",
    };

    // ---------- The end ----------
    public static string Title(Climb c)
    {
        int kinds = c.Finished.Distinct().Count();
        if (kinds == 3) return "The Whole Climber";
        return c.Favourite switch { Way.Mind => "The Unlocker", Way.Might => "The Hammer", _ => "The Listener" };
    }

    public static string Epilogue(Climb c)
    {
        var parts = new List<string>
        {
            c.Facts.Contains("bram_home")
                ? "Three days later a boy walked out of a door that hadn't been there, and asked Wren if there was any soup."
                : c.Finished[0] == Way.Might
                    ? "Wren built the sentinel a new core. This one, Wren says, is allowed to let people past."
                    : "The Orrery kept turning. Wren watched it all night, counting floors, and on the third day somebody knocked.",
            c.Facts.Contains("lied")
                ? "Isaura found the Tidebook on the wrong shelf a week later. She has written your name in the margin, with a question mark."
                : c.Finished[1] == Way.Heart
                    ? "Isaura reads aloud in the evenings now. The top shelf is always kept clear."
                    : "The library dried out one shelf at a time. Isaura says the books are complaining less.",
            c.Finished[2] == c.Finished[0] && c.Finished[2] == c.Finished[1]
                ? "The Weigher has added a note beside your name. It says: STUBBORN."
                : "The Weigher left the scales level. It says it likes the view better that way.",
        };
        return string.Join("\n\n", parts);
    }
}

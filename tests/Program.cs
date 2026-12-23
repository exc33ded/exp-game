using System;
using System.Linq;
using System.Reflection;

// Runs every public static method in every class whose name ends in "Tests".
static class Program
{
    static int Main()
    {
        int failed = 0;
        var tests = Assembly.GetExecutingAssembly().GetTypes()
            .Where(t => t.Name.EndsWith("Tests"))
            .SelectMany(t => t.GetMethods(BindingFlags.Public | BindingFlags.Static | BindingFlags.DeclaredOnly))
            .Where(m => m.GetParameters().Length == 0);
        foreach (var test in tests)
        {
            string name = test.DeclaringType.Name + "." + test.Name;
            try { test.Invoke(null, null); Console.WriteLine("PASS " + name); }
            catch (TargetInvocationException e) { failed++; Console.WriteLine("FAIL " + name + ": " + e.InnerException.Message); }
        }
        Console.WriteLine(failed == 0 ? "ALL PASSED" : failed + " FAILED");
        return failed == 0 ? 0 : 1;
    }
}

static class Check
{
    public static void That(bool ok, string message) { if (!ok) throw new Exception(message); }
    public static void Equal<T>(T expected, T actual, string what) =>
        That(Equals(expected, actual), what + ": expected " + expected + ", got " + actual);
}

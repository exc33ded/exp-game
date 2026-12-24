# Collapsing Tower

An early prototype of a 3D action game. You fight down a tower by cutting the floor out from under a horde and dropping it onto the next one. It uses plain shapes on purpose, to test whether the idea is fun.

![A cut-off section of floor falling with the enemies on it](docs/screenshots/slab-drop.png)

## How to run (Windows)

You need the [.NET 10 SDK](https://dotnet.microsoft.com/download) and [Godot 4.8, .NET edition](https://godotengine.org/download). In PowerShell:

```powershell
winget install --id Microsoft.DotNet.SDK.10 --exact
```
```powershell
winget install --id GodotEngine.GodotEngine.Mono --exact
```

Then open a new terminal in this folder:

1. Build the game.
   ```powershell
   dotnet build game
   ```
2. Find Godot. Repeat this in each new terminal.
   ```powershell
   $godot = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot*console.exe" | Select-Object -First 1).FullName
   ```
3. Prepare the project, the first time only.
   ```powershell
   & $godot --headless --path game --import
   ```
4. Play.
   ```powershell
   & $godot --path game
   ```

A window opens with you, the yellow capsule, in the middle of the crowd. To quit, press Esc to free the mouse, then close the window.

## Controls

| Key | Action |
|---|---|
| WASD | Move |
| Mouse | Turn the view |
| Left click | Smash the floor in front of you |
| Space | Jump |
| Left click in the air | Slam down and shove enemies away |
| Shift | Dash |
| R | Restart |
| Esc | Free the mouse |

## Tests

```powershell
dotnet run --project tests
```

Speed test, about 23 seconds:

```powershell
& $godot --path game -- --bench
```

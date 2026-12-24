@echo off
rem Double-click to build and play The Watching Tower.
cd /d "%~dp0"
dotnet build -v q -nologo || (pause & exit /b 1)
for /f "delims=" %%G in ('dir /s /b "%LOCALAPPDATA%\Microsoft\WinGet\Packages\Godot_v*_win64.exe"') do (
  if not exist .godot\imported "%%G" --headless --path . --import
  start "" "%%G" --path . %*
  exit /b 0
)
echo Godot was not found. Install it with: winget install GodotEngine.GodotEngine.Mono
pause
exit /b 1

# Quick health check: loads the project and runs the game for ~10 seconds
# with no window, then lists any errors. Run it after pulling and before pushing:
#   powershell -ExecutionPolicy Bypass -File tools\check.ps1

$ErrorActionPreference = "Continue"
$project = Split-Path -Parent $PSScriptRoot

# Find Godot: on PATH first, then where winget installs it.
$godot = $null
foreach ($name in @("godot_console", "godot")) {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) { $godot = $cmd.Source; break }
}
if (-not $godot) {
    $found = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine*" -Recurse -Filter "*_console.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { $godot = $found.FullName }
}
if (-not $godot) {
    Write-Host "Godot not found. Install it with: winget install GodotEngine.GodotEngine" -ForegroundColor Red
    exit 1
}

Write-Host "Importing project..."
$import = & $godot --headless --path $project --import 2>&1 | Out-String
Write-Host "Running the game for 10 seconds (no window)..."
$run = & $godot --headless --path $project --fixed-fps 60 --quit-after 600 -- --test 2>&1 | Out-String

$problems = ($import + $run) -split "`r?`n" | Where-Object { $_ -match "ERROR|SCRIPT ERROR|Parse Error|WARNING" }
if ($problems) {
    Write-Host "`nProblems found:" -ForegroundColor Red
    $problems | Select-Object -Unique | ForEach-Object { Write-Host "  $_" }
    exit 1
}
Write-Host "`nAll good: project loads and the game runs with no errors." -ForegroundColor Green

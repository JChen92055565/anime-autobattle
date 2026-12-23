# Health check: loads the project, runs the game for ~10 seconds with no window,
# then runs the automatic tests, and lists anything that broke. Run it after
# pulling and before pushing:
#   powershell -ExecutionPolicy Bypass -File tools\check.ps1
# Only the tests of one file, for example tests\test_gear.gd (not enough before a push):
#   powershell -ExecutionPolicy Bypass -File tools\check.ps1 -Only gear

param([string]$Only = "")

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
$run = ""
if (-not $Only) {
    Write-Host "Running the game for 10 seconds (no window)..."
    $run = & $godot --headless --path $project --fixed-fps 60 --quit-after 600 -- --test 2>&1 | Out-String
}

$problems = ($import + $run) -split "`r?`n" | Where-Object { $_ -match "ERROR|SCRIPT ERROR|Parse Error|WARNING" }
if ($problems) {
    Write-Host "`nProblems found:" -ForegroundColor Red
    $problems | Select-Object -Unique | ForEach-Object { Write-Host "  $_" }
    exit 1
}

# The tests print "ALL TESTS PASSED" at the end. Anything else is a failure, also a crash.
Write-Host "Running the automatic tests..."
$testArgs = @("--test")
if ($Only) { $testArgs += "--only=$Only" }
$tests = & $godot --headless --path $project --fixed-fps 60 --quit-after 1000000 res://tests/run_tests.tscn -- $testArgs 2>&1 | Out-String
if ($tests -notmatch "ALL TESTS PASSED \((\d+)\)") {
    Write-Host "`nTests failed:" -ForegroundColor Red
    # The summary at the end says what broke. No summary means the tests stopped halfway: show everything.
    $summary = $tests.IndexOf("TESTS FAILED")
    if ($summary -ge 0) { Write-Host $tests.Substring($summary) } else { Write-Host $tests }
    exit 1
}
$count = $Matches[1]
if ($Only) {
    Write-Host "`n$count tests passed. Run the full check before pushing." -ForegroundColor Yellow
} else {
    Write-Host "`nAll good: project loads, the game runs with no errors, and all $count tests passed." -ForegroundColor Green
}

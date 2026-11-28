<#
  Raport ekonomii gry (bez okna, autopilot na czystej symulacji):
    powershell -ExecutionPolicy Bypass -File tools\economy.ps1
    powershell -ExecutionPolicy Bypass -File tools\economy.ps1 -Quick
  Wypisuje dochód złomu i paliwa z podziałem na źródła (przed i po strojeniu), liczbę jazd
  na każde ulepszenie i sprawdzenie celów. Pełny raport trwa kilka minut.
  Godot: zmienna GODOT, albo .tools\godot-*\*_console.exe (tools\get-godot.ps1), albo PATH.
#>
param([switch]$Quick, [int]$Seeds = 2)
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
$game = Join-Path $root "game"

function Find-Godot {
    if ($env:GODOT -and (Test-Path $env:GODOT)) { return $env:GODOT }
    $local = Get-ChildItem -Path (Join-Path $root ".tools") -Filter "Godot_v4*_console.exe" -Recurse -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
    if ($local) { return $local.FullName }
    foreach ($name in @("godot4", "godot")) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd) { return $cmd.Source }
    }
    throw "Nie znaleziono Godota 4.7. Uruchom tools\get-godot.ps1 albo ustaw zmienną GODOT."
}

$godot = Find-Godot
& $godot --headless --path $game --import 2>&1 | Out-Null
$extra = @("--seeds=$Seeds")
if ($Quick) { $extra += "--quick" }
& $godot --headless --path $game --script res://tests/economy_report.gd -- @extra 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -notmatch "ObjectDB instances|resources still in use|core/object|core/io/resource|^\s*at: " } | Write-Host
exit $LASTEXITCODE

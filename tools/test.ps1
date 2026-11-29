<#
  Testy gry bez sprzętu (Windows PowerShell):
    powershell -ExecutionPolicy Bypass -File tools\test.ps1
  Kroki: import projektu, kompilacja wszystkich skryptów i scen, testy jednostkowe, test
  sterowania (zdarzenia pada wstrzyknięte do garażu i wyprawy, tests/input_drive.gd, zapis
  w user://test_input_<kopia>.json), test dymny (pełna wyprawa autopilotem, przyspieszona,
  z zapisem do user://smoke_<kopia>.json; ustawienia w user://smoke_settings_<kopia>.json –
  prawdziwe settings.json zostaje nietknięte).
  Godot: zmienna GODOT, albo .tools\godot-*\*_console.exe (tools\get-godot.ps1), albo PATH.
#>
# "Continue": Godot pisze ostrzeżenia na stderr, a w PowerShell 5.1 przy "Stop" każda taka
# linia przerywałaby skrypt. Wynik każdego kroku sprawdzamy po kodzie wyjścia.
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
# Zapisy testów dymnych z nazwą kopii repo: kilka kopii (worktree) może testować naraz,
# a katalog user:// jest wspólny dla wszystkich.
$tag = (Split-Path -Leaf $root) -replace "[^A-Za-z0-9_-]", "_"
Write-Host "Godot: $godot"
$failed = @()

function Step($title, [string[]]$godotArgs, [string]$expect = "") {
    Write-Host ""
    Write-Host "=== $title ===" -ForegroundColor Cyan
    $lines = & $godot @godotArgs 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -notmatch "Unreferenced static string|string_name.cpp|NavMeshGeometryParser|PagedAllocator|Thread object is being destroyed|wait_to_finish|thread.cpp" }
    $code = $LASTEXITCODE
    $lines | Write-Host
    if ($code -ne 0) { $script:failed += $title; Write-Host "BŁĄD ($code)" -ForegroundColor Red }
    elseif ($expect -and -not ($lines | Where-Object { $_ -match $expect })) { $script:failed += $title; Write-Host "BŁĄD: w wyjściu brak '$expect'" -ForegroundColor Red }
    else { Write-Host "OK" -ForegroundColor Green }
}

Step "Import projektu" @("--headless", "--path", $game, "--import")
Step "Kompilacja skryptów i scen" @("--headless", "--path", $game, "--script", "res://tests/check_scripts.gd")
Step "Testy jednostkowe" @("--headless", "--path", $game, "--script", "res://tests/run_tests.gd")
# Pad -> pojazd: wstrzyknięte zdarzenia pada i klawiatury w prawdziwym garażu i wyprawie.
Step "Test sterowania (pad i klawiatura)" @("--headless", "--path", $game, "--script", "res://tests/input_drive.gd", "--", "--save=user://test_input_$tag.json", "--settings=user://test_input_settings_$tag.json") "Sterowanie: \d+ ok, 0 b"
Step "Test dymny (wyprawa autopilotem)" @("--headless", "--path", $game, "--", "--autostart", "--autopilot", "--minutes=0.5", "--time-scale=10", "--quit-on-finish", "--save=user://smoke_$tag.json", "--settings=user://smoke_settings_$tag.json")
Step "Test dymny (konwój)" @("--headless", "--path", $game, "--", "--autostart", "--autopilot", "--convoy-test", "--minutes=3", "--time-scale=10", "--quit-on-finish", "--save=user://smoke_$tag.json", "--settings=user://smoke_settings_$tag.json")
# Plan 20 min z interwałami: starcia mają się odbyć (konwoje przejęte jazdą w widełkach planu).
Step "Test dymny (plan ze starciami)" @("--headless", "--path", $game, "--", "--autostart", "--autopilot", "--plan=res://plans/szybki_test_20min.json", "--time-scale=20", "--quit-on-finish", "--save=user://smoke_starcia_$tag.json", "--settings=user://smoke_settings_$tag.json") "Starcia z planu: [1-9]\d* z [1-9]\d* \(konwoje [^:]*: [1-9]"

# start.ps1 na sucho (nic nie uruchamia): skrypt startowy się parsuje i składa polecenie gry z mostkiem.
Write-Host ""
Write-Host "=== Skrypt startowy (start.ps1 -Sim -DryRun) ===" -ForegroundColor Cyan
$startLines = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "start.ps1") -Sim -DryRun 2>&1 | ForEach-Object { "$_" }
$startCode = $LASTEXITCODE
$startLines | Write-Host
if ($startCode -ne 0 -or -not ($startLines | Where-Object { $_ -match "gra: .*--trainer --bridge-port=\d+" })) {
    $failed += "Skrypt startowy"; Write-Host "BŁĄD ($startCode)" -ForegroundColor Red
} else { Write-Host "OK" -ForegroundColor Green }

Write-Host ""
if ($failed.Count -gt 0) {
    Write-Host ("NIEUDANE: " + ($failed -join ", ")) -ForegroundColor Red
    exit 1
}
Write-Host "Wszystkie kroki zielone." -ForegroundColor Green
exit 0

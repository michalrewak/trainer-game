<#
  Start gry jednym poleceniem (Windows PowerShell 5.1 albo 7):
    powershell -ExecutionPolicy Bypass -File tools\start.ps1             # gra z padem, pełny ekran
    powershell -ExecutionPolicy Bypass -File tools\start.ps1 -Trainer    # mostek do Elite Suito + gra
    powershell -ExecutionPolicy Bypass -File tools\start.ps1 -Sim        # mostek-symulator (bez sprzętu) + gra
    powershell -ExecutionPolicy Bypass -File tools\start.ps1 -Sim -DryRun                # tylko wypisz, co by uruchomił
    powershell -ExecutionPolicy Bypass -File tools\start.ps1 -GodotArgs "--hud-scale=1.2 --fps=30"
  -Trainer / -Sim: sprawdza środowisko mostka (bridge\.venv albo przenośny Python z .tools\python-3.12
  z zainstalowanymi zależnościami), wybiera wolny port (8765, potem 8766, 8767), otwiera mostek
  w osobnym oknie, czeka aż port nasłuchuje, uruchamia grę z --trainer --bridge-port=<port>,
  a po zamknięciu gry zatrzymuje mostek. Skrypt niczego nie pobiera ani nie instaluje –
  środowisko mostka przygotowuje bridge\setup.ps1.
  -GodotArgs: opcje gry dopisywane po "--", rozdzielone spacjami (np. "--hud-scale=1.2 --plan=res://plans/...").
  Godot: zmienna GODOT, albo .tools\godot-*\ (tools\get-godot.ps1), albo PATH; do gry exe bez konsoli.
#>
param(
    [switch]$Trainer,
    [switch]$Sim,
    [switch]$DryRun,
    [string[]]$GodotArgs = @(),
    [string]$Ports = "8765,8766,8767",  # kolejność prób; napis, bo "powershell -File" nie przekazuje tablic
    [int]$BridgeTimeout = 20
)
# "Continue": w PowerShell 5.1 przy "Stop" każda linia na stderr programu przerywałaby skrypt.
# Wyniki poleceń sprawdzamy po kodzie wyjścia.
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
$game = Join-Path $root "game"
$bridgeDir = Join-Path $root "bridge"
$useBridge = $Trainer -or $Sim
$portList = @($Ports -split '[,;\s]+' | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ })

function Write-Fail([string]$Message) {
    Write-Host ""
    Write-Host "BŁĄD: $Message" -ForegroundColor Red
}

function Get-MainCheckout {
    # W worktree gita folder .tools (w .gitignore) leży w głównym checkoucie.
    if (Get-Command git -ErrorAction SilentlyContinue) {
        $common = & git -C $root rev-parse --path-format=absolute --git-common-dir 2>$null
        if ($LASTEXITCODE -eq 0 -and $common) {
            return Split-Path -Parent ([string]$common).Trim()
        }
    }
    return $root
}

$main = Get-MainCheckout
$toolDirs = @(Join-Path $root ".tools")
if ($main -and ([IO.Path]::GetFullPath($main) -ne [IO.Path]::GetFullPath($root))) { $toolDirs += Join-Path $main ".tools" }

function Get-GuiGodot([string]$Exe) {
    # Do gry bez okna konsoli: obok *_console.exe leży zwykły exe.
    if ($Exe -match "_console\.exe$") {
        $gui = $Exe -replace "_console\.exe$", ".exe"
        if (Test-Path $gui) { return $gui }
    }
    return $Exe
}

function Find-Godot {
    if ($env:GODOT -and (Test-Path $env:GODOT)) { return Get-GuiGodot $env:GODOT }
    foreach ($dir in $toolDirs) {
        $all = @(Get-ChildItem -Path $dir -Filter "Godot_v4*.exe" -Recurse -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
        $gui = $all | Where-Object { $_.Name -notmatch "_console\.exe$" } | Select-Object -First 1
        if ($gui) { return $gui.FullName }
        if ($all.Count -gt 0) { return $all[0].FullName }
    }
    foreach ($name in @("godot4", "godot")) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd) { return Get-GuiGodot $cmd.Source }
    }
    return $null
}

function Find-BridgePython([string[]]$Modules) {
    # Zwraca pierwszy interpreter, który importuje wymagane moduły; listę sprawdzonych w $script:checked.
    $candidates = @(Join-Path $bridgeDir ".venv\Scripts\python.exe")
    if ($main -and ([IO.Path]::GetFullPath($main) -ne [IO.Path]::GetFullPath($root))) {
        $candidates += Join-Path $main "bridge\.venv\Scripts\python.exe"
    }
    foreach ($dir in $toolDirs) { $candidates += Join-Path $dir "python-3.12\python.exe" }
    $code = "import sys`nassert sys.version_info >= (3, 12)`nimport " + ($Modules -join ", ")
    foreach ($exe in $candidates) {
        if (-not (Test-Path $exe)) { $script:checked += "  $exe – brak"; continue }
        & $exe -I -c $code 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { return $exe }
        $script:checked += "  $exe – brak zależności ($($Modules -join ', '))"
    }
    return $null
}

function Test-PortBusy([int]$Port) {
    # Zajęty, jeśli ktoś na nim nasłuchuje (dowolny adres) albo nie da się go zająć na 127.0.0.1.
    try {
        $listen = @(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction Stop)
        if ($listen.Count -gt 0) { return $true }
    } catch { }
    $listener = $null
    try {
        $listener = New-Object System.Net.Sockets.TcpListener ([Net.IPAddress]::Loopback), $Port
        $listener.ExclusiveAddressUse = $true
        $listener.Start()
        return $false
    } catch {
        return $true
    } finally {
        if ($listener) { $listener.Stop() }
    }
}

function Test-PortListening([int]$Port) {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $async = $client.BeginConnect("127.0.0.1", $Port, $null, $null)
        if (-not $async.AsyncWaitHandle.WaitOne(300)) { return $false }
        $client.EndConnect($async)
        return $true
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}

function Format-Command([string]$Exe, [string[]]$Arguments) {
    $parts = @($Exe) + $Arguments | ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }
    return ($parts -join " ")
}

function Join-Arguments([string[]]$Arguments) {
    # Start-Process w PowerShell 5.1 skleja argumenty spacjami – ścieżki ze spacjami w cudzysłowie.
    return (($Arguments | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } }) -join " ")
}

if ($Trainer -and $Sim) {
    Write-Host "Podano -Trainer i -Sim – ruszam z symulatorem (-Sim)." -ForegroundColor Yellow
    $Trainer = $false
}
$mode = if ($Sim) { "mostek-symulator (--sim) + gra" } elseif ($Trainer) { "trenażer Elite Suito przez mostek + gra" } else { "gra z padem" }
Write-Host "Wasteland Rider – start: $mode" -ForegroundColor Cyan
if ($DryRun) { Write-Host "(-DryRun: niczego nie uruchamiam, tylko wypisuję)" -ForegroundColor Yellow }

# --- 1. Godot -----------------------------------------------------------------------------
$godot = Find-Godot
if (-not $godot) {
    Write-Fail "Nie znaleziono Godota 4.7. Uruchom: powershell -ExecutionPolicy Bypass -File tools\get-godot.ps1 albo ustaw zmienną GODOT."
    exit 1
}
Write-Host "Godot: $godot"

# --- 2. Mostek: środowisko i port -----------------------------------------------------------
$python = $null
$port = $null
$bridgeArgs = @()
if ($useBridge) {
    $modules = if ($Sim) { @("websockets", "rich") } else { @("bleak", "websockets", "rich") }
    $script:checked = @()
    $python = Find-BridgePython $modules
    if (-not $python) {
        $msg = "Brak środowiska mostka (Python 3.12 z: $($modules -join ', ')). Sprawdzone:`n" + ($script:checked -join "`n") +
            "`nPrzygotuj je raz: powershell -ExecutionPolicy Bypass -File bridge\setup.ps1`n(skrypt start.ps1 sam niczego nie pobiera ani nie instaluje)."
        if (-not $DryRun) { Write-Fail $msg; exit 1 }
        Write-Host "UWAGA: $msg" -ForegroundColor Yellow
        $python = "<python mostka>"
    }
    Write-Host "Python mostka: $python"

    foreach ($candidate in $portList) {
        if (Test-PortBusy $candidate) {
            Write-Host "Port $candidate zajęty (inny program albo mostek w innym oknie) – próbuję następny."
            continue
        }
        $port = $candidate
        break
    }
    if (-not $port) {
        Write-Fail ("Wszystkie porty mostka są zajęte: " + ($portList -join ", ") +
            ". Zamknij mostek w innym oknie albo sprawdź: netstat -ano | findstr LISTENING")
        exit 1
    }
    Write-Host "Port mostka: $port"
    $bridgeArgs = @("-m", "wasteland_bridge", "--port", "$port")
    if ($Sim) { $bridgeArgs += "--sim" }
}

# --- 3. Argumenty gry -----------------------------------------------------------------------
$userArgs = @()
if ($useBridge) { $userArgs += @("--trainer", "--bridge-port=$port") }
# "powershell -File" podaje -GodotArgs jako jeden napis – opcje rozdzielamy spacjami.
foreach ($item in $GodotArgs) { $userArgs += @("$item" -split '\s+' | Where-Object { $_ }) }
$gameArgs = @("--path", $game, "--fullscreen")
if ($userArgs.Count -gt 0) { $gameArgs += @("--") + $userArgs }
$needImport = -not (Test-Path (Join-Path $game ".godot\imported"))
$importArgs = @("--headless", "--path", $game, "--import")

if ($DryRun) {
    Write-Host ""
    Write-Host "Uruchomiłbym:" -ForegroundColor Cyan
    $step = 1
    if ($needImport) {
        Write-Host "  $step) import projektu (pierwsze uruchomienie): $(Format-Command $godot $importArgs)"; $step++
    }
    if ($useBridge) {
        Write-Host "  $step) mostek w osobnym oknie (katalog $bridgeDir): $(Format-Command $python $bridgeArgs)"; $step++
        Write-Host "  $step) czekam do $BridgeTimeout s, aż 127.0.0.1:$port nasłuchuje"; $step++
    }
    Write-Host "  $step) gra: $(Format-Command $godot $gameArgs)"; $step++
    if ($useBridge) { Write-Host "  $step) po zamknięciu gry: zatrzymanie mostka" }
    exit 0
}

# --- 4. Import przy pierwszym uruchomieniu (świeża kopia repo bez game\.godot) ---------------
if ($needImport) {
    Write-Host "Pierwsze uruchomienie – importuję zasoby projektu (może potrwać minutę)..."
    $imp = Start-Process -FilePath $godot -ArgumentList (Join-Arguments $importArgs) -PassThru -Wait -WindowStyle Hidden
    if ($imp.ExitCode -ne 0) { Write-Fail "Import projektu nie powiódł się (kod $($imp.ExitCode))."; exit 1 }
}

# --- 5. Mostek ------------------------------------------------------------------------------
$bridgeProc = $null
$exitCode = 0
try {
    if ($useBridge) {
        Write-Host "Uruchamiam mostek w osobnym oknie: $(Format-Command $python $bridgeArgs)"
        $bridgeProc = Start-Process -FilePath $python -ArgumentList (Join-Arguments $bridgeArgs) -WorkingDirectory $bridgeDir -PassThru
        $null = $bridgeProc.Handle  # PowerShell 5.1: bez uchwytu ExitCode po zakończeniu bywa pusty
        $deadline = (Get-Date).AddSeconds($BridgeTimeout)
        $ready = $false
        while ((Get-Date) -lt $deadline) {
            if ($bridgeProc.HasExited) { break }
            if (Test-PortListening $port) { $ready = $true; break }
            Start-Sleep -Milliseconds 250
        }
        if (-not $ready) {
            if ($bridgeProc.HasExited) {
                Write-Fail ("Mostek zakończył się od razu (kod $($bridgeProc.ExitCode)). Uruchom go ręcznie, żeby zobaczyć błąd:`n" +
                    "  cd `"$bridgeDir`"`n  $(Format-Command $python $bridgeArgs)")
            } else {
                Write-Fail "Mostek nie nasłuchuje na 127.0.0.1:$port po $BridgeTimeout s. Zobacz jego okno (komunikat błędu) i spróbuj ponownie."
            }
            $exitCode = 1
        } else {
            Write-Host "Mostek nasłuchuje na ws://127.0.0.1:$port" -ForegroundColor Green
            if ($Trainer) { Write-Host "Mostek szuka Suito przez Bluetooth – gra poczeka na trenażer (czas wyprawy stoi)." }
        }
    }

    # --- 6. Gra ---------------------------------------------------------------------------
    if ($exitCode -eq 0) {
        Write-Host "Uruchamiam grę: $(Format-Command $godot $gameArgs)"
        $gameProc = Start-Process -FilePath $godot -ArgumentList (Join-Arguments $gameArgs) -WorkingDirectory $root -PassThru
        $null = $gameProc.Handle
        $gameProc.WaitForExit()
        Write-Host "Gra zamknięta (kod $($gameProc.ExitCode))."
    }
} finally {
    # Także po Ctrl+C: mostek nie może zostać w tle i blokować portu.
    if ($bridgeProc -and -not $bridgeProc.HasExited) {
        Write-Host "Zatrzymuję mostek..."
        Stop-Process -Id $bridgeProc.Id -Force -ErrorAction SilentlyContinue
        $bridgeProc.WaitForExit(5000) | Out-Null
    }
}
exit $exitCode

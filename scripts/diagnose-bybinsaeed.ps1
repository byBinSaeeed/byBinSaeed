# byBinSaeed: collects what decides whether DLSS and DLSS frame generation run on this PC, runs the
# program's own checks, and puts it all with the newest logs in one zip on the Desktop to send.
# Nothing is changed on the PC. ASCII only (Windows PowerShell 5.1 reads files without a BOM as ANSI).
#
#   .\Diagnose-byBinSaeed.cmd                  everything (about a minute; a window opens during the FG test)
#   .\scripts\diagnose-bybinsaeed.ps1 -Quick   the facts and the logs only, no checks run
#
# The user name and the PC name are replaced by <user> and <pc> in every text file copied.
[CmdletBinding()]
param(
    # byBinSaeed.exe or darner.exe. Not given: byBinSaeed.exe beside the repository root, then darner.exe there,
    # then target\release\darner.exe.
    [string]$Exe,
    # Facts and logs only: no upscaler-check runs.
    [switch]$Quick,
    # Where the folder and the zip go (default: the Desktop).
    [string]$OutDir
)

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
if (-not $OutDir) { $OutDir = [Environment]::GetFolderPath('Desktop') }
if (-not $OutDir -or -not (Test-Path -LiteralPath $OutDir)) { $OutDir = $env:TEMP }
$work = Join-Path $OutDir "byBinSaeed-diagnose-$stamp"
New-Item -ItemType Directory -Path $work -Force | Out-Null
$report = New-Object System.Collections.Generic.List[string]

function Add-Line([string]$text) { $report.Add($text); Write-Host $text }
function Add-Fact([string]$name, $value) { Add-Line (('{0,-24} {1}' -f $name, $value)) }

function Protect-Text([string]$text) {
    if (-not $text) { return $text }
    foreach ($pair in @(@($env:USERNAME, '<user>'), @($env:COMPUTERNAME, '<pc>'))) {
        if ($pair[0] -and $pair[0].Length -ge 2) { $text = $text -replace [regex]::Escape($pair[0]), $pair[1] }
    }
    $text
}

function Copy-Redacted([string]$from, [string]$name) {
    if (-not (Test-Path -LiteralPath $from -PathType Leaf)) { return $false }
    try {
        $text = [IO.File]::ReadAllText($from)
        [IO.File]::WriteAllText((Join-Path $work $name), (Protect-Text $text))
        return $true
    } catch {
        Add-Line "  (could not copy $name : $($_.Exception.Message))"
        return $false
    }
}

# --- the program
$candidates = @($Exe, (Join-Path $root 'byBinSaeed.exe'), (Join-Path $root 'darner.exe'), (Join-Path $root 'target\release\darner.exe'))
$program = $null
foreach ($c in $candidates) { if ($c -and (Test-Path -LiteralPath $c -PathType Leaf)) { $program = (Resolve-Path -LiteralPath $c).Path; break } }

$vhome = if ($env:DARNER_HOME) { $env:DARNER_HOME } else { Join-Path $env:LOCALAPPDATA 'darner' }

Add-Line "byBinSaeed diagnosis, $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
Add-Line ''
Add-Line '== PC'
$os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
$cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
if ($os) {
    Add-Fact 'Windows' ("{0} build {1}" -f $os.Caption, $os.BuildNumber)
    Add-Fact 'RAM' ("{0:N1} GB" -f ($os.TotalVisibleMemorySize / 1MB))
    Add-Fact 'Commit free' ("{0:N1} GB of {1:N1} GB (RAM + page file)" -f ($os.FreeVirtualMemory / 1MB), ($os.TotalVirtualMemorySize / 1MB))
}
if ($cpu) { Add-Fact 'CPU' ("{0} ({1} cores, {2} threads)" -f $cpu.Name.Trim(), $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors) }

$gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
foreach ($g in $gpus) {
    Add-Fact 'GPU' ("{0}, driver {1}" -f $g.Name, $g.DriverVersion)
    if ($g.CurrentHorizontalResolution) {
        Add-Fact '  display' ("{0}x{1} at {2} Hz" -f $g.CurrentHorizontalResolution, $g.CurrentVerticalResolution, $g.CurrentRefreshRate)
    }
}
$rtx = $gpus | Where-Object { $_.Name -match 'RTX\s*(\d{2})\d{2}' } | Select-Object -First 1
$generation = 0
if ($rtx -and $rtx.Name -match 'RTX\s*(\d{2})\d{2}') { $generation = [int]$Matches[1] }

$smi = Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue
if ($smi) {
    $q = & $smi.Source '--query-gpu=name,driver_version,memory.total,memory.used,pstate,temperature.gpu,power.draw' '--format=csv,noheader' 2>$null
    if ($q) { Add-Fact 'nvidia-smi' ($q -join ' | ') }
}

# Hardware-accelerated GPU scheduling: DLSS frame generation needs it (2 = on). Windows 11 has it on unless set.
$hags = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name HwSchMode -ErrorAction SilentlyContinue).HwSchMode
$isWin11 = $os -and [int]$os.BuildNumber -ge 22000
$hagsOn = ($hags -eq 2) -or ($null -eq $hags -and $isWin11)
Add-Fact 'GPU scheduling (HAGS)' $(if ($hags -eq 2) { 'on' } elseif ($hags -eq 1) { 'OFF' } elseif ($isWin11) { 'not set (Windows 11: on by default)' } else { 'not set (Windows 10: off by default)' })

$plan = (& powercfg.exe /getactivescheme 2>$null) -join ' '
if ($plan) { Add-Fact 'Power plan' ($plan -replace '^.*\(', '' -replace '\)\s*$', '') }

$pf = @(Get-CimInstance Win32_PageFileUsage -ErrorAction SilentlyContinue)
foreach ($p in $pf) { Add-Fact 'Page file' ("{0}: {1} MB allocated" -f (Protect-Text $p.Name), $p.AllocatedBaseSize) }

Add-Line ''
Add-Line '== Program and files'
Add-Fact 'Program' $(if ($program) { Protect-Text $program } else { 'NOT FOUND (put byBinSaeed.exe beside this folder, or give -Exe)' })
Add-Fact 'Data folder' (Protect-Text $vhome)
$settingsFile = Join-Path $vhome 'darner-settings.txt'
if (Test-Path -LiteralPath $settingsFile) {
    foreach ($line in [IO.File]::ReadAllLines($settingsFile)) {
        if ($line -match '^\s*(DARNER_MENU_(PRESET|RT|CONSOLE|RES|DLSS|FRAMEGEN|FG_TYPE|FPS)|DARNER_HW_RT|DARNER_BVH_BUILDER|DARNER_REFLEX|DARNER_VRAM_BUDGET_MB)\s*=') {
            Add-Fact '  saved (F1)' $line.Trim()
        }
    }
    if (Select-String -LiteralPath $settingsFile -Pattern '^\s*DARNER_HW_RT\s*=\s*1' -Quiet) {
        Add-Fact '  note' 'hardware ray tracing is ON (a trial, big GPU cost): Play-byBinSaeed.cmd, A turns it off with a copy kept'
    }
}

# NVIDIA's files: where the launcher keeps them, else beside the program.
$slDir = $env:DARNER_STREAMLINE_DIR
if (-not $slDir) {
    foreach ($d in @((Join-Path $vhome 'nvidia-sdk\Streamline\bin\x64'), $(if ($program) { Join-Path (Split-Path $program) 'nvidia-sdk\Streamline\bin\x64' }))) {
        if ($d -and (Test-Path -LiteralPath (Join-Path $d 'sl.interposer.dll'))) { $slDir = $d; break }
    }
}
$needed = 'sl.interposer.dll', 'sl.common.dll', 'sl.dlss.dll', 'sl.dlss_g.dll', 'sl.reflex.dll', 'sl.pcl.dll', 'nvngx_dlss.dll', 'nvngx_dlssg.dll'
if ($slDir) {
    Add-Fact 'NVIDIA files' (Protect-Text $slDir)
    foreach ($f in $needed) {
        $path = Join-Path $slDir $f
        if (Test-Path -LiteralPath $path) {
            $v = (Get-Item -LiteralPath $path).VersionInfo.FileVersion
            Add-Fact "  $f" $(if ($v) { $v } else { 'present' })
        } else {
            Add-Fact "  $f" 'MISSING'
        }
    }
} else {
    Add-Fact 'NVIDIA files' 'NOT FOUND: run Get-NVIDIA-DLSS.cmd or "byBinSaeed.exe get-dlss"'
}
$declined = Join-Path $vhome 'nvidia-sdk\declined'
if (Test-Path -LiteralPath $declined) { Add-Fact '  declined' 'YES: the download was refused once; delete this file to be asked again' }

$d3d = if ($program) { Join-Path (Split-Path $program) 'D3D12\D3D12Core.dll' }
if ($d3d -and (Test-Path -LiteralPath $d3d)) { Add-Fact 'D3D12 Agility SDK' ((Get-Item -LiteralPath $d3d).VersionInfo.FileVersion) }

# NVIDIA App's per-program DLSS override is a known cause of a black picture (docs\troubleshooting.md).
Add-Fact 'Note' 'NVIDIA App > Graphics > byBinSaeed.exe: DLSS Override must be Off or "use the 3D application setting"'

# --- the program's own checks
if ($program -and -not $Quick) {
    Add-Line ''
    Add-Line '== Checks (the program''s own)'
    if ($slDir -and -not $env:DARNER_STREAMLINE_DIR) { $env:DARNER_STREAMLINE_DIR = $slDir }
    $runs = @(
        @{ Name = 'config'; Args = @('config'); Seconds = 30 },
        @{ Name = 'upscaler-check'; Args = @('upscaler-check'); Seconds = 60 },
        @{ Name = 'upscaler-check-device'; Args = @('upscaler-check', '--device'); Seconds = 90 },
        @{ Name = 'upscaler-check-framegen'; Args = @('upscaler-check', '--validate-framegen', '--frames', '300', '--focus-wait', '20'); Seconds = 180 }
    )
    foreach ($r in $runs) {
        if ($r.Name -eq 'upscaler-check-framegen') {
            if ($generation -lt 40) { Add-Line '  frame generation test skipped: DLSS frame generation needs an RTX 40 or 50'; continue }
            Add-Line '  frame generation test: a window opens. CLICK IT so it has the focus (no frames are generated otherwise).'
        }
        $out = Join-Path $work ($r.Name + '.txt')
        $err = Join-Path $work ($r.Name + '.err.txt')
        Add-Line ("  running: {0} {1}" -f (Split-Path $program -Leaf), ($r.Args -join ' '))
        try {
            $p = Start-Process -FilePath $program -ArgumentList $r.Args -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
            $null = $p.Handle   # Windows PowerShell 5.1 forgets the exit code without the handle kept
            if (-not $p.WaitForExit($r.Seconds * 1000)) {
                try { $p.Kill() } catch { }
                $null = $p.WaitForExit(10000)   # V2: let it close its output files before they are read or zipped
                Add-Line ("  {0}: stopped after {1} s" -f $r.Name, $r.Seconds)
            } else {
                Add-Line ("  {0}: exit code {1}" -f $r.Name, $p.ExitCode)
            }
        } catch {
            Add-Line ("  {0}: could not start: {1}" -f $r.Name, $_.Exception.Message)
        }
        foreach ($f in @($out, $err)) {
            if (Test-Path -LiteralPath $f) {
                $text = Protect-Text ([IO.File]::ReadAllText($f))
                [IO.File]::WriteAllText($f, $text)
                foreach ($line in ($text -split "`r?`n")) { if ($line.Trim()) { Add-Line ('    ' + $line) } }
            }
        }
    }
}

# --- logs
Add-Line ''
Add-Line '== Logs copied'
$logs = Join-Path $vhome 'logs'
$newest = @(Get-ChildItem -LiteralPath $logs -Filter '*.log' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 3)
foreach ($l in $newest) { if (Copy-Redacted $l.FullName $l.Name) { Add-Line "  $($l.Name)" } }
foreach ($name in 'darner-settings.txt', 'rig-runs.csv', 'rig-launcher.json') {
    if (Copy-Redacted (Join-Path $vhome $name) $name) { Add-Line "  $name" }
}
# V2: only crash logs by name; V1's -Include pattern also picked up save files (crash-1-manifest...).
$crash = @(Get-ChildItem -LiteralPath (Join-Path $vhome 'data') -Recurse -Filter 'crashes.log' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 3)
$i = 0
foreach ($c in $crash) { $i++; if (Copy-Redacted $c.FullName ("crash-$i-" + $c.Name)) { Add-Line "  crash-$i-$($c.Name)" } }

# --- what the newest play log says about DLSS and frame generation
if ($newest.Count) {
    Add-Line ''
    Add-Line ("== DLSS and frame generation in {0}" -f $newest[0].Name)
    $patterns = 'Streamline loaded', 'not supported', 'NOT supported', 'DLSS Frame Generation: \d+ presents', 'Frame Generation status changed',
        'showed one frame a present', 'NGX evaluate feature failed', 'refused nearly every upscaling', 'FRAME GEN', 'out of memory', 'E_OUTOFMEMORY', 'device was removed', 'DEVICE_REMOVED'
    $hits = Select-String -LiteralPath $newest[0].FullName -Pattern $patterns -ErrorAction SilentlyContinue
    $shownLines = @($hits | Where-Object { $_.Line -match 'DLSS Frame Generation: \d+ presents' })
    $other = @($hits | Where-Object { $_.Line -notmatch 'DLSS Frame Generation: \d+ presents' } | Select-Object -First 25)
    foreach ($h in $other) { Add-Line ('  ' + (Protect-Text $h.Line.Trim())) }
    if ($shownLines.Count) {
        $on = 0; $shown = 0
        foreach ($h in $shownLines) {
            if ($h.Line -match 'DLSS Frame Generation: (\d+) presents with it on, (\d+) off, (\d+) frames shown by it') {
                $on += [int64]$Matches[1]; $shown += [int64]$Matches[3]
            }
        }
        $per = if ($on) { [math]::Round($shown / $on, 2) } else { 0 }
        Add-Line ("  over the run: {0} presents with frame generation on, {1} frames shown: {2} a present (2.00 = 2x working; 1.00 = on but generating nothing)" -f $on, $shown, $per)
    } else {
        Add-Line '  no "DLSS Frame Generation: ... presents" lines: frame generation was not asked for, or never started (see the lines above)'
    }
}

# --- verdict
Add-Line ''
Add-Line '== What to fix first'
$fixes = 0
if ($generation -ge 40 -and -not $hagsOn) { $fixes++; Add-Line '  * Turn on Hardware-accelerated GPU scheduling (Settings > System > Display > Graphics), then restart Windows.' }
if (-not $slDir) { $fixes++; Add-Line '  * NVIDIA''s DLSS files are missing: run Get-NVIDIA-DLSS.cmd (or byBinSaeed.exe get-dlss).' }
elseif (@($needed | Where-Object { -not (Test-Path -LiteralPath (Join-Path $slDir $_)) }).Count) { $fixes++; Add-Line '  * Some NVIDIA files are missing (listed above): run byBinSaeed.exe get-dlss again.' }
if ($os -and ($os.FreeVirtualMemory / 1MB) -lt 26) { $fixes++; Add-Line '  * Less than 26 GB of commit free: close other programs, or set the page file to System managed.' }
if ($generation -gt 0 -and $generation -lt 40) { $fixes++; Add-Line '  * This card has no DLSS frame generation (RTX 40 and later): FSR 3 frame generation is the supported way.' }
if (-not $fixes) { Add-Line '  Nothing obvious from the PC itself. Send the zip: the logs say the rest.' }

[IO.File]::WriteAllLines((Join-Path $work 'summary.txt'), $report)
$zip = "$work.zip"
# V2: zip a copy of the folder, file by file, so one file still held open cannot stop the zip.
$pack = "$work-pack"
New-Item -ItemType Directory -Path $pack -Force | Out-Null
foreach ($f in Get-ChildItem -LiteralPath $work -File) {
    try { Copy-Item -LiteralPath $f.FullName -Destination $pack -ErrorAction Stop } catch { Add-Line "  (left out of the zip, still in use: $($f.Name))" }
}
try {
    Compress-Archive -Path (Join-Path $pack '*') -DestinationPath $zip -Force
    Remove-Item -LiteralPath $pack -Recurse -Force -ErrorAction SilentlyContinue
    Add-Line ''
    Add-Line "Saved: $(Protect-Text $zip)"
} catch {
    Add-Line ''
    Add-Line "Saved (folder, the zip failed): $(Protect-Text $work)"
}

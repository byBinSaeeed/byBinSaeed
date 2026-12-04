# byBinSaeed: compares play logs side by side, for "before" and "after" (another build, another setting),
# with the numbers that decide how a run feels, not only its average:
#   rendered fps (median, and the slowest 5 % of the game's measuring windows),
#   frame pacing (p95 and p99 frame time, frames over 50 ms and over 100 ms a minute),
#   DLSS frame generation (frames shown a present with it on: 2.00 is 2x working),
#   memory (lowest commit free, out-of-memory errors).
# Reads only the logs the program writes anyway (release builds included). ASCII only.
#
#   .\scripts\compare-bybinsaeed.ps1                    the newest 2 play logs
#   .\scripts\compare-bybinsaeed.ps1 -Last 4            the newest 4
#   .\scripts\compare-bybinsaeed.ps1 -Log a.log,b.log   these logs
#   .\scripts\compare-bybinsaeed.ps1 -Csv out.csv       also as a CSV
#
# For a fair comparison: same place in the game, same length (3 minutes or more in the world), the shader
# preload done for both builds, nothing else running. One run is noise: take three of each.
[CmdletBinding()]
param(
    [string[]]$Log,
    [ValidateRange(1, 50)][int]$Last = 2,
    [string]$Csv
)

$vhome = if ($env:DARNER_HOME) { $env:DARNER_HOME } else { Join-Path $env:LOCALAPPDATA 'darner' }
$inv = [Globalization.CultureInfo]::InvariantCulture

if (-not $Log) {
    $Log = @(Get-ChildItem -LiteralPath (Join-Path $vhome 'logs') -Filter '*.log' -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First $Last | Sort-Object LastWriteTime | ForEach-Object FullName)
}
if (-not $Log.Count) { Write-Host "No play logs in $(Join-Path $vhome 'logs')."; exit 1 }

function Get-Quantile([double[]]$values, [double]$q) {
    if (-not $values.Count) { return $null }
    $sorted = @($values | Sort-Object)
    $sorted[[math]::Min($sorted.Count - 1, [math]::Floor($q * $sorted.Count))]
}

function Read-Run([string]$path) {
    $version = ''; $fg = ''; $dlss = ''; $res = ''
    $fps = New-Object System.Collections.Generic.List[double]
    $p95 = New-Object System.Collections.Generic.List[double]
    $p99 = New-Object System.Collections.Generic.List[double]
    $frames = 0; $over50 = 0; $over100 = 0; $longest = 0.0
    $fgOn = 0L; $fgShown = 0L; $minCommit = $null; $oom = 0; $errors = 0
    $menuMs = 8.0
    $first = $true
    foreach ($line in [IO.File]::ReadLines($path)) {
        if ($first) {
            $first = $false
            if ($line -match 'version=(\S+)') { $version = $Matches[1] }
            if ($line -match 'DARNER_MENU_FRAMEGEN=(\S*)') { $fg = $Matches[1] }
            if ($line -match 'DARNER_MENU_DLSS=(\S*)') { $dlss = $Matches[1] }
            if ($line -match 'DARNER_MENU_RES=(\S*)') { $res = $Matches[1] }
            $cap = 0
            if ($line -match 'DARNER_FRAME_INTERVAL_US=(\d+)' -and [int]::TryParse($Matches[1], [ref]$cap) -and $cap -gt 0 -and $cap -le 25000) {
                $menuMs = [math]::Max($menuMs, $cap * 1.05 / 1000)
            }
        }
        if ($line -match 'frame times: (\d+) frames, median ([\d.]+) ms, p95 ([\d.]+), p99 ([\d.]+), longest ([\d.]+); (\d+) over 50 ms, (\d+) over 100 ms') {
            $median = [double]::Parse($Matches[2], $inv)
            # Menus and loading screens draw far faster than the world: left out, as play-rig.ps1 does.
            if ($median -ge $menuMs) {
                $fps.Add(1000.0 / $median)
                $p95.Add([double]::Parse($Matches[3], $inv))
                $p99.Add([double]::Parse($Matches[4], $inv))
                $long = [double]::Parse($Matches[5], $inv)
                if ($long -gt $longest) { $longest = $long }
                $frames += [int]$Matches[1]; $over50 += [int]$Matches[6]; $over100 += [int]$Matches[7]
            }
        }
        if ($line -match 'DLSS Frame Generation: (\d+) presents with it on, (\d+) off, (\d+) frames shown by it') {
            $fgOn += [int64]$Matches[1]; $fgShown += [int64]$Matches[3]
        }
        if ($line -match 'available_commit_mib=(\d+)') { $v = [int]$Matches[1]; if ($null -eq $minCommit -or $v -lt $minCommit) { $minCommit = $v } }
        if ($line -match '0x8007000E') { $oom++ }
        if ($line -match '^\S+\s+ERROR\s') { $errors++ }
    }
    # Time in the world: frames at their median length, a fair stand-in for the windows' span.
    $minutes = 0.0
    if ($fps.Count) {
        $msAll = 0.0; foreach ($f in $fps) { $msAll += 1000.0 / $f }
        $minutes = ($msAll / $fps.Count) * $frames / 60000.0
    }
    [pscustomobject]@{
        Log            = Split-Path $path -Leaf
        Version        = $version
        Settings       = ("{0} DLSS {1} FG {2}" -f $res, $dlss, $(if ($fg -and $fg -ne '0') { "${fg}x" } else { 'off' }))
        WorldMinutes   = [math]::Round($minutes, 1)
        FpsMedian      = if ($fps.Count) { [math]::Round((Get-Quantile $fps.ToArray() 0.5), 1) } else { $null }
        FpsSlow5       = if ($fps.Count) { [math]::Round((Get-Quantile $fps.ToArray() 0.05), 1) } else { $null }
        P95ms          = if ($p95.Count) { [math]::Round((Get-Quantile $p95.ToArray() 0.5), 1) } else { $null }
        P99ms          = if ($p99.Count) { [math]::Round((Get-Quantile $p99.ToArray() 0.5), 1) } else { $null }
        Over50PerMin   = if ($minutes -gt 0) { [math]::Round($over50 / $minutes, 1) } else { $null }
        Over100PerMin  = if ($minutes -gt 0) { [math]::Round($over100 / $minutes, 1) } else { $null }
        LongestMs      = [math]::Round($longest, 0)
        FgPerPresent   = if ($fgOn) { [math]::Round($fgShown / [double]$fgOn, 2) } else { $null }
        ShownFpsApprox = if ($fgOn -and $fps.Count) { [math]::Round((Get-Quantile $fps.ToArray() 0.5) * $fgShown / [double]$fgOn, 1) } else { $null }
        MinCommitGB    = if ($null -ne $minCommit) { [math]::Round($minCommit / 1024.0, 1) } else { $null }
        OutOfMemory    = $oom
        Errors         = $errors
    }
}

$runs = @(foreach ($l in $Log) { if (Test-Path -LiteralPath $l) { Read-Run $l } else { Write-Host "Not found: $l" } })
$runs | Format-Table Log, Version, Settings, WorldMinutes, FpsMedian, FpsSlow5, P95ms, P99ms, Over50PerMin, Over100PerMin, LongestMs, FgPerPresent, ShownFpsApprox, MinCommitGB, OutOfMemory -AutoSize | Out-String -Width 400 | Write-Host

Write-Host 'Reading it:'
Write-Host '  FpsMedian / FpsSlow5   frames the game renders a second (median, and the slowest 5 % of measuring windows)'
Write-Host '  P95ms / P99ms          frame time that 95 % / 99 % of frames stay under: lower and closer to the median = smoother'
Write-Host '  Over50PerMin           frames over 50 ms a minute (felt as stutter); Over100PerMin: hitches'
Write-Host '  FgPerPresent           2.00 = DLSS 2x frame generation working; 1.00 = on but generating nothing (window focus, see Diagnose)'
Write-Host '  ShownFpsApprox         FpsMedian x FgPerPresent: about what reaches the screen'
if ($runs.Count -ge 2) {
    $a = $runs[0]; $b = $runs[$runs.Count - 1]
    if ($a.FpsMedian -and $b.FpsMedian) {
        $d = 100.0 * ($b.FpsMedian - $a.FpsMedian) / $a.FpsMedian
        $note = if ([math]::Abs($d) -lt 3) { ' (under 3 %: run-to-run noise, not a result)' } else { '' }
        Write-Host ("First vs last: rendered median {0:+0.0;-0.0} %{1}" -f $d, $note)
    }
    if ($a.P99ms -and $b.P99ms) { Write-Host ("First vs last: p99 frame time {0:N1} -> {1:N1} ms" -f $a.P99ms, $b.P99ms) }
}
if ($Csv) { $runs | Export-Csv -LiteralPath $Csv -NoTypeInformation; Write-Host "CSV: $Csv" }

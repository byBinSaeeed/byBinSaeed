# byBinSaeed V2: writes a measured picture profile into darner-settings.txt (the file the F1 menu saves, which goes
# over the launcher's options at every start), after copying the file as it was. ASCII only.
#
#   .\scripts\profile-bybinsaeed.ps1 -Profile Stable    Series S (scene 1280x720), DLSS model AUTO, ray tracing off, frame gen 2x
#   .\scripts\profile-bybinsaeed.ps1 -Profile Quality   Series X 2560x1440, DLSS Quality (scene 1706x960), DLSS model AUTO,
#                                                       ray tracing off, frame gen 2x
#   .\scripts\profile-bybinsaeed.ps1 -Profile StableK   Stable with DLSS model K instead of AUTO (M at Performance), for
#                                                       the edges of a fast car (A/B against Stable)
#   (V4: Smooth, a 16 fps cap, is kept for the record but left out of the menu: in play it measured worse, 33.4 frames
#    over 100 ms a minute against 8.9 and 22.9 uncapped, and felt heavy, menus included.)
#   .\scripts\profile-bybinsaeed.ps1 -Restore           puts back the newest copy made here
#   .\scripts\profile-bybinsaeed.ps1                    shows the lines that decide the picture now
#
# Measured on this PC (i7-12700, RTX 4070, Windows 10), play logs of 2026-12-04, world time only:
#   Series S, ray tracing off:            median 18 fps rendered, slowest 5% 15, p99 92 ms, 40 frames over 100 ms a minute
#   Series X 1440p Quality (and MEMORY_CARD_MB=6144 in the same run): median 15, slowest 5% 13, p99 112 ms, 94 over 100 ms a minute
#   Series S with RAY TRACING HARDWARE (video): GPU busy 35-55 ms of 37-56 ms frames; off is the README's fastest.
#   Stable (V2), 7.4 min: median 18, slowest 5% 15, slowest 1% 14, p99 75 ms, 8.9 over 100 ms a minute; 16 fps or more in
#   about 93% of seconds, which is why Smooth holds 16 (the README: a cap the PC always reaches keeps pacing even).
# So Stable is the steadier one here; Quality gives the sharper picture for about 3 fps less and more hitches.
# DLSS model AUTO picks NVIDIA's newer model for the mode (M for Performance, K for Quality): less ghosting and smearing of
# smoke and small moving things; it does not touch the shaders, so no shader preload follows.
[CmdletBinding(DefaultParameterSetName = 'Show')]
param(
    [Parameter(ParameterSetName = 'Apply')][ValidateSet('Stable', 'StableK', 'Smooth', 'Quality', 'RTX4070', 'RTX4070RT')][string]$Profile,
    [Parameter(ParameterSetName = 'Restore')][switch]$Restore
)

$ErrorActionPreference = 'Stop'
$vhome = if ($env:DARNER_HOME) { $env:DARNER_HOME } else { Join-Path $env:LOCALAPPDATA 'darner' }
$file = Join-Path $vhome 'darner-settings.txt'
$stampName = 'darner-settings.txt.before-bybinsaeed-'

# The lines a profile owns: each is taken out, then the profile's own are written at the end (the last line wins).
$owned = 'DARNER_MENU_PRESET', 'DARNER_MENU_ULTRA', 'DARNER_MENU_RT', 'DARNER_HW_RT', 'DARNER_BVH_BUILDER',
    'DARNER_MENU_FRAMEGEN', 'DARNER_MENU_FG_TYPE', 'DARNER_MENU_CONSOLE', 'DARNER_MENU_RES', 'DARNER_MENU_DLSS', 'DARNER_DLSS_PRESET',
    'DARNER_MEMORY_CARD_MB', 'DARNER_MENU_FPS', 'DARNER_AMBIENT', 'DARNER_AMBIENT_SPECULAR', 'DARNER_AMBIENT_AIR'

$profiles = @{
    'Stable'    = [ordered]@{ DARNER_MENU_CONSOLE = 'series-s'; DARNER_DLSS_PRESET = 'auto'; DARNER_MENU_FRAMEGEN = '2'; DARNER_MENU_FG_TYPE = 'auto'; DARNER_MENU_FPS = '1000'; DARNER_AMBIENT = '0.8'; DARNER_AMBIENT_SPECULAR = '1'; DARNER_AMBIENT_AIR = '0.75' }
    'StableK'   = [ordered]@{ DARNER_MENU_CONSOLE = 'series-s'; DARNER_DLSS_PRESET = 'k'; DARNER_MENU_FRAMEGEN = '2'; DARNER_MENU_FG_TYPE = 'auto'; DARNER_MENU_FPS = '1000'; DARNER_AMBIENT = '0.8'; DARNER_AMBIENT_SPECULAR = '1'; DARNER_AMBIENT_AIR = '0.75' }
    'Smooth'    = [ordered]@{ DARNER_MENU_CONSOLE = 'series-s'; DARNER_DLSS_PRESET = 'auto'; DARNER_MENU_FRAMEGEN = '2'; DARNER_MENU_FG_TYPE = 'auto'; DARNER_MENU_FPS = '16' }
    'Quality'   = [ordered]@{ DARNER_MENU_CONSOLE = 'series-x'; DARNER_MENU_RES = '1440'; DARNER_MENU_DLSS = 'quality'; DARNER_DLSS_PRESET = 'auto'; DARNER_MENU_FRAMEGEN = '2'; DARNER_MENU_FG_TYPE = 'auto'; DARNER_MENU_FPS = '1000'; DARNER_AMBIENT = '0.8'; DARNER_AMBIENT_SPECULAR = '1'; DARNER_AMBIENT_AIR = '0.75' }
    'RTX4070'   = [ordered]@{ DARNER_MENU_FRAMEGEN = '2'; DARNER_MENU_FG_TYPE = 'auto' }
    'RTX4070RT' = [ordered]@{ DARNER_MENU_FRAMEGEN = '2'; DARNER_MENU_FG_TYPE = 'auto'; DARNER_BVH_BUILDER = '1' }
}

function Get-Key([string]$line) {
    $i = $line.IndexOf('=')
    if ($i -le 0) { return $null }
    $line.Substring(0, $i).Trim().ToUpperInvariant()
}

function Show-Now {
    if (-not (Test-Path -LiteralPath $file)) { Write-Host "No $file yet: the defaults apply (ray tracing off)."; return }
    Write-Host "Lines in $file that decide the picture:"
    $any = $false
    foreach ($line in [IO.File]::ReadAllLines($file)) {
        $k = Get-Key $line
        if ($k -and ($owned -contains $k -or $k -in 'DARNER_MENU_S_RES', 'DARNER_MENU_S_OUT' -or $k -like 'DARNER_VRAM*' -or $k -like 'DARNER_TEXTURE*')) { Write-Host "  $line"; $any = $true }
    }
    if (-not $any) { Write-Host '  (none: the defaults apply)' }
}

if ($Restore) {
    $copies = @(Get-ChildItem -LiteralPath $vhome -Filter ($stampName + '*') -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    if (-not $copies.Count) { Write-Host 'No copy made by this script to put back.'; exit 1 }
    Copy-Item -LiteralPath $copies[0].FullName -Destination $file -Force
    Write-Host "Put back: $($copies[0].Name) -> darner-settings.txt"
    Show-Now
    exit 0
}

if (-not $Profile) { Show-Now; exit 0 }

if (Get-Process -Name darner, byBinSaeed -ErrorAction SilentlyContinue) {
    Write-Host 'The game is running: close it first (the F1 menu would write its own lines over these).'; exit 1
}

New-Item -ItemType Directory -Path $vhome -Force | Out-Null
$kept = New-Object System.Collections.Generic.List[string]
if (Test-Path -LiteralPath $file) {
    $copy = Join-Path $vhome ($stampName + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    Copy-Item -LiteralPath $file -Destination $copy
    Write-Host "Copied as it was: $copy"
    foreach ($line in [IO.File]::ReadAllLines($file)) {
        $k = Get-Key $line
        if ($k -and $owned -contains $k) { Write-Host "  taken out: $line"; continue }
        $kept.Add($line)
    }
}
foreach ($pair in $profiles[$Profile].GetEnumerator()) { $kept.Add(('{0}={1}' -f $pair.Key, $pair.Value)) }
[IO.File]::WriteAllLines($file, $kept)
Write-Host "Profile $Profile written. It applies at the next start; F1 still changes any row, and -Restore puts the old file back."
Show-Now

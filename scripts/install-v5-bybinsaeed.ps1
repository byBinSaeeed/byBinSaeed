# byBinSaeed V5: puts byBinSaeed-V5.exe in the place of byBinSaeed.exe (V1 kept as byBinSaeed-V1.exe) and carries the
# finished shader preload over, so the launcher and the program do not ask for it again. ASCII only.
#
# Safe because V5 changes no shader translation: darner-shader, Cargo.lock and rust-toolchain.toml are the same as in V1,
# so the translated shaders and the pipeline library already on disk are V5's too. Only the two "preload done" marks
# are keyed by the exe's own bytes:
#   %LOCALAPPDATA%\darner\warmed\<blake3 of the exe, 16 hex>   (the program's own mark)
#   rig-launcher.json "preloaded" = "<SHA-256 of the exe, 16 hex>|<driver>"   (the launcher's)
# Both are carried only when V1's preload was finished, and only for the exact V5 file built for this package.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$old = Join-Path $root 'byBinSaeed.exe'
$new = Join-Path $root 'byBinSaeed-V5.exe'
$backup = Join-Path $root 'byBinSaeed-V1.exe'
$vhome = if ($env:DARNER_HOME) { $env:DARNER_HOME } else { Join-Path $env:LOCALAPPDATA 'darner' }
$stateFile = Join-Path $vhome 'rig-launcher.json'

$V1_SHA = '5E70F171C768093F'; $V1_BLAKE = 'ff08dbf6740692c7'
$V5_SHA = 'E2C29E6D17F2C6BB'; $V5_BLAKE = '1a889a7698eab6b6'

if (Get-Process -Name darner, byBinSaeed -ErrorAction SilentlyContinue) { Write-Host 'Close the game first.'; exit 1 }
if (-not (Test-Path -LiteralPath $new)) { Write-Host "Not found: $new (copy the update into this folder first)"; exit 1 }
$newSha = (Get-FileHash -LiteralPath $new -Algorithm SHA256).Hash.Substring(0, 16)
if ($newSha -ne $V5_SHA) { Write-Host "byBinSaeed-V5.exe is not the file this update was made for ($newSha). Nothing changed."; exit 1 }

$oldSha = if (Test-Path -LiteralPath $old) { (Get-FileHash -LiteralPath $old -Algorithm SHA256).Hash.Substring(0, 16) } else { '' }
$state = $null
if (Test-Path -LiteralPath $stateFile) { $state = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json }
$launcherDone = $state -and $state.PSObject.Properties['preloaded'] -and $oldSha -and ($state.preloaded -like "$oldSha|*")
$programDone = ($oldSha -eq $V1_SHA) -and (Test-Path -LiteralPath (Join-Path $vhome "warmed\$V1_BLAKE"))

if ($launcherDone -or $programDone) {
    $warmed = Join-Path $vhome 'warmed'
    New-Item -ItemType Directory -Path $warmed -Force | Out-Null
    $mark = Join-Path $warmed $V5_BLAKE
    if (-not (Test-Path -LiteralPath $mark)) { New-Item -ItemType File -Path $mark | Out-Null }
    if ($launcherDone) {
        $driver = ($state.preloaded -split '\|', 2)[1]
        $state.preloaded = "$V5_SHA|$driver"
        $state | ConvertTo-Json | Set-Content -LiteralPath $stateFile -Encoding UTF8
    }
    Write-Host 'Shader preload carried over: V5 will not ask for it again.'
} else {
    Write-Host 'V1 had not finished its shader preload here, so V5 will ask for it once (it reuses what is already built).'
}

if (Test-Path -LiteralPath $old) { Move-Item -LiteralPath $old -Destination $backup -Force; Write-Host 'V1 kept as byBinSaeed-V1.exe' }
Move-Item -LiteralPath $new -Destination $old -Force
Write-Host 'byBinSaeed.exe is V5 now. To go back: delete byBinSaeed.exe and rename byBinSaeed-V1.exe to byBinSaeed.exe.'

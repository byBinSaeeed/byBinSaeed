# byBinSaeed V7: puts byBinSaeed-V7.exe in the place of byBinSaeed.exe (the old one kept as byBinSaeed-V1.exe or
# -V6.exe) and carries the finished shader preload over, so nothing asks for it again. ASCII only.
#
# Safe because V7 changes no shader translation: darner-shader, Cargo.lock and rust-toolchain.toml are the same as in V1,
# so the translated shaders and the pipeline library already on disk are V7's too. Only the two "preload done" marks
# are keyed by the exe's own bytes:
#   %LOCALAPPDATA%\darner\warmed\<blake3 of the exe, 16 hex>   (the program's own mark)
#   rig-launcher.json "preloaded" = "<SHA-256 of the exe, 16 hex>|<driver>"   (the launcher's)
# Both are carried only when the installed V1, V5 or V6 had finished its preload, and only for the exact V7 file.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$old = Join-Path $root 'byBinSaeed.exe'
$new = Join-Path $root 'byBinSaeed-V7.exe'
$vhome = if ($env:DARNER_HOME) { $env:DARNER_HOME } else { Join-Path $env:LOCALAPPDATA 'darner' }
$stateFile = Join-Path $vhome 'rig-launcher.json'

$known = @{ '5E70F171C768093F' = @('V1', 'ff08dbf6740692c7'); 'E2C29E6D17F2C6BB' = @('V5', '1a889a7698eab6b6'); 'CD6EA69A8D13E811' = @('V6', 'dbd5d139969df1b5') }
$V7_SHA = '99518ED8C338BDA6'; $V7_BLAKE = '4748a3d985340947'

if (Get-Process -Name darner, byBinSaeed -ErrorAction SilentlyContinue) { Write-Host 'Close the game first.'; exit 1 }
if (-not (Test-Path -LiteralPath $new)) { Write-Host "Not found: $new (copy the update into this folder first)"; exit 1 }
$newSha = (Get-FileHash -LiteralPath $new -Algorithm SHA256).Hash.Substring(0, 16)
if ($newSha -ne $V7_SHA) { Write-Host "byBinSaeed-V7.exe is not the file this update was made for ($newSha). Nothing changed."; exit 1 }

$oldSha = if (Test-Path -LiteralPath $old) { (Get-FileHash -LiteralPath $old -Algorithm SHA256).Hash.Substring(0, 16) } else { '' }
$oldName = if ($known.ContainsKey($oldSha)) { $known[$oldSha][0] } else { 'old' }
$state = $null
if (Test-Path -LiteralPath $stateFile) { $state = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json }
$launcherDone = $state -and $state.PSObject.Properties['preloaded'] -and $oldSha -and ($state.preloaded -like "$oldSha|*")
$programDone = $known.ContainsKey($oldSha) -and (Test-Path -LiteralPath (Join-Path $vhome ("warmed\" + $known[$oldSha][1])))

if ($launcherDone -or $programDone) {
    $warmed = Join-Path $vhome 'warmed'
    New-Item -ItemType Directory -Path $warmed -Force | Out-Null
    $mark = Join-Path $warmed $V7_BLAKE
    if (-not (Test-Path -LiteralPath $mark)) { New-Item -ItemType File -Path $mark | Out-Null }
    if ($launcherDone) {
        $driver = ($state.preloaded -split '\|', 2)[1]
        $state.preloaded = "$V7_SHA|$driver"
        $state | ConvertTo-Json | Set-Content -LiteralPath $stateFile -Encoding UTF8
    }
    Write-Host 'Shader preload carried over: V7 will not ask for it again.'
} else {
    Write-Host 'The installed exe had not finished its shader preload here, so V7 will ask for it once (it reuses what is already built).'
}

if (Test-Path -LiteralPath $old) {
    $backup = Join-Path $root "byBinSaeed-$oldName.exe"
    if (Test-Path -LiteralPath $backup) { $backup = Join-Path $root ("byBinSaeed-$oldName-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.exe') }
    Move-Item -LiteralPath $old -Destination $backup
    Write-Host "Previous exe kept as $(Split-Path -Leaf $backup)"
}
Move-Item -LiteralPath $new -Destination $old -Force
Write-Host 'byBinSaeed.exe is V7 now. To go back: delete byBinSaeed.exe and rename the kept exe to byBinSaeed.exe.'

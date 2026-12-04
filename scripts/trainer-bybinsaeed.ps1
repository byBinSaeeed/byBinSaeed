# byBinSaeed: puts the bundled GHST Trainer (third-party mod, GPL-3.0-or-later, mods\ghst-trainer) into the mods folder
# the program loads at every start, or takes it out. Before it goes in, the saves are copied to a zip, since the
# trainer's own README says a wrong row can change a save. ASCII only.
#
#   .\scripts\trainer-bybinsaeed.ps1 -Install    back up the saves, then copy ghst-trainer.dll (+ example ini) in
#   .\scripts\trainer-bybinsaeed.ps1 -Remove     take ghst-trainer.dll out (its ini and log stay)
#   .\scripts\trainer-bybinsaeed.ps1             say whether it is in
[CmdletBinding(DefaultParameterSetName = 'Status')]
param(
    [Parameter(ParameterSetName = 'Install')][switch]$Install,
    [Parameter(ParameterSetName = 'Remove')][switch]$Remove
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$bundle = Join-Path $root 'mods\ghst-trainer'
$vhome = if ($env:DARNER_HOME) { $env:DARNER_HOME } else { Join-Path $env:LOCALAPPDATA 'darner' }
$mods = Join-Path $vhome 'mods'
$dll = Join-Path $mods 'ghst-trainer.dll'

if ($Install) {
    $source = Join-Path $bundle 'ghst-trainer.dll'
    if (-not (Test-Path -LiteralPath $source)) { Write-Host "Not found: $source"; exit 1 }
    if (Get-Process -Name darner, byBinSaeed -ErrorAction SilentlyContinue) {
        Write-Host 'The game is running: close it first (a loaded DLL cannot be replaced).'; exit 1
    }

    # Saves first: every data\<title>\saves and \storage folder, into backups\saves-<time>.zip.
    $data = Join-Path $vhome 'data'
    $parts = @(Get-ChildItem -LiteralPath $data -Directory -ErrorAction SilentlyContinue |
        ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -Directory -ErrorAction SilentlyContinue } |
        Where-Object { $_.Name -in 'saves', 'storage' })
    if ($parts.Count) {
        $backups = Join-Path $vhome 'backups'
        New-Item -ItemType Directory -Path $backups -Force | Out-Null
        $zip = Join-Path $backups ('saves-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.zip')
        Compress-Archive -Path ($parts | ForEach-Object FullName) -DestinationPath $zip
        Write-Host "Saves backed up: $zip"
    } else {
        Write-Host 'No saves yet: nothing to back up.'
    }

    New-Item -ItemType Directory -Path $mods -Force | Out-Null
    Copy-Item -LiteralPath $source -Destination $dll -Force
    $ini = Join-Path $mods 'ghst-trainer.ini'
    $exampleIni = Join-Path $bundle 'ghst-trainer.example.ini'
    if (-not (Test-Path -LiteralPath $ini) -and (Test-Path -LiteralPath $exampleIni)) { Copy-Item -LiteralPath $exampleIni -Destination $ini }
    $veh = Join-Path $bundle 'ghst-trainer-vehicles.example.txt'
    if (Test-Path -LiteralPath $veh) { Copy-Item -LiteralPath $veh -Destination (Join-Path $mods 'ghst-trainer-vehicles.example.txt') -Force }
    Write-Host "GHST Trainer installed: $dll"
    Write-Host 'In the game: F4 opens the menu. Its log: ghst-trainer.log in the same folder.'
    Write-Host 'Measuring performance or chasing a crash? Remove it first, so its effect is not mixed in.'
    exit 0
}

if ($Remove) {
    if (Get-Process -Name darner, byBinSaeed -ErrorAction SilentlyContinue) {
        Write-Host 'The game is running: close it first.'; exit 1
    }
    if (Test-Path -LiteralPath $dll) { Remove-Item -LiteralPath $dll -Force; Write-Host "Removed: $dll" }
    else { Write-Host 'GHST Trainer is not installed.' }
    exit 0
}

if (Test-Path -LiteralPath $dll) {
    Write-Host ("GHST Trainer is installed ({0}, {1:yyyy-MM-dd})." -f $dll, (Get-Item -LiteralPath $dll).LastWriteTime)
} else {
    Write-Host 'GHST Trainer is not installed. -Install puts it in.'
}

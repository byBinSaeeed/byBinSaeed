@echo off
rem byBinSaeed launcher. ASCII only. Starts the game through scripts\play-rig.ps1, which reads this PC
rem (CPU cores, GPU and its memory, GPU scheduling, commit room, monitor) and picks the settings.
rem On an RTX 4070 with GPU scheduling on and a 2560x1440 monitor it picks: Series X at native 1440p,
rem DLSS Quality, DLSS frame generation 2x, borderless full screen (frame generation needs the focus).
rem   Play-byBinSaeed.cmd            menu
rem   Play-byBinSaeed.cmd 0..9, S, K, Q, R   that choice directly
setlocal
cd /d "%~dp0"
set "PS1=%~dp0scripts\play-rig.ps1"
if not exist "%PS1%" (
  echo Not found: %PS1%
  pause
  exit /b 1
)
set "RUNNER="
if exist "%~dp0byBinSaeed.exe" set "RUNNER=-Darner "%~dp0byBinSaeed.exe""
set "PICK=%~1"
if not "%PICK%"=="" goto :run

echo ==========================================================
echo   byBinSaeed v0.1.0-alpha  (Optimized V5)
echo ==========================================================
echo   1. Play: settings for this PC (recommended)
echo   2. Play: steady pacing test - 25 fps rendered (about 50 shown with 2x)
echo   3. Play: frame generation off (baseline, for comparing)
echo   4. Check only: what it would pick, nothing started
echo   5. Summary of the last run (fps, stalls, memory, crash)
echo   6. Diagnose DLSS / frame generation (zip on the Desktop)
echo   7. Play with a live watch window (fps, memory, GPU every minute)
echo   8. Compare the last 2 runs (before / after: fps, frame pacing, frame generation)
echo   9. GHST Trainer (F4 menu, third-party mod): install, saves backed up first
echo   0. GHST Trainer: remove
echo   S. Profile STABLE  (recommended): Series S, DLSS model AUTO, ray tracing off, frame gen 2x
echo   K. Profile STABLE with DLSS model K (compare with S on a fast car)
echo   Q. Profile QUALITY: Series X 1440p DLSS Quality, DLSS model AUTO, ray tracing off, frame gen 2x
echo   R. Put back the settings file as it was before S, K or Q
echo.
set /p "PICK=Choice [1]: "
if "%PICK%"=="" set "PICK=1"

:run
if "%PICK%"=="1" powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %RUNNER%
if "%PICK%"=="2" powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %RUNNER% -Fps 25
if "%PICK%"=="3" powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %RUNNER% -NoFrameGen
if "%PICK%"=="4" powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %RUNNER% -Check
if "%PICK%"=="5" powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Summary
if "%PICK%"=="6" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\diagnose-bybinsaeed.ps1"
if "%PICK%"=="7" powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %RUNNER% -Watch
if "%PICK%"=="8" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\compare-bybinsaeed.ps1"
if "%PICK%"=="9" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\trainer-bybinsaeed.ps1" -Install
if /i "%PICK%"=="S" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\profile-bybinsaeed.ps1" -Profile Stable
if /i "%PICK%"=="K" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\profile-bybinsaeed.ps1" -Profile StableK
if /i "%PICK%"=="Q" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\profile-bybinsaeed.ps1" -Profile Quality
if /i "%PICK%"=="A" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\profile-bybinsaeed.ps1" -Profile RTX4070
if /i "%PICK%"=="R" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\profile-bybinsaeed.ps1" -Restore
if "%PICK%"=="0" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\trainer-bybinsaeed.ps1" -Remove
echo.
pause

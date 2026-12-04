@echo off
rem byBinSaeed: why DLSS or frame generation does not run here. Collects the PC's facts, runs the program's
rem own checks (a window opens during the frame generation test: click it) and saves a zip on the Desktop.
rem Nothing is changed on the PC. ASCII only.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\diagnose-bybinsaeed.ps1" %*
echo.
pause

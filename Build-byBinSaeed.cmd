@echo off
rem byBinSaeed: builds byBinSaeed.exe from this source (the official MSVC build).
rem Needs: Rust (rustup; it fetches the pinned 1.98.1 by itself) and Visual Studio Build Tools with
rem "Desktop development with C++" (MSVC and the Windows SDK). ASCII only.
rem   Build-byBinSaeed.cmd          release build, copied to byBinSaeed.exe here
rem   Build-byBinSaeed.cmd test     the three gates first: clippy, clippy with all features, tests
setlocal
cd /d "%~dp0"
where cargo >nul 2>nul || (echo Install Rust from https://rustup.rs and Visual Studio C++ Build Tools first. & pause & exit /b 1)
if /i "%~1"=="test" (
  cargo clippy --workspace --all-targets --locked -- -D warnings || goto :failed
  cargo clippy --workspace --all-targets --all-features --locked -- -D warnings || goto :failed
  cargo test --workspace --locked || goto :failed
)
cargo build --locked --release -p darner --target x86_64-pc-windows-msvc || goto :failed
copy /y "target\x86_64-pc-windows-msvc\release\darner.exe" "byBinSaeed.exe" >nul || goto :failed
echo Built byBinSaeed.exe
byBinSaeed.exe --version
pause
exit /b 0
:failed
echo Build failed: see the messages above.
pause
exit /b 1

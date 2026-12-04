# byBinSaeed changelog

## Optimized V1 (RTX 4070), 2026-12-04

Rebased onto Darner v2026.12.03.02 (the user's bybinsaeed_mine.zip). Arabic notes: docs/bybinsaeed/
(README, CHANGELOG, PERFORMANCE_REPORT, KNOWN_ISSUES, ROLLBACK). New: scripts/profile-bybinsaeed.ps1
(RTX 4070 profile: ray tracing off, frame generation 2x, settings file copied first; -Restore), launcher
choices A/B/R, diagnosis shows the F1-saved picture lines. The earlier entries below were ported.

## v0.1.0-alpha (2026-12-03)

Based on Darner v2026.12.02.02 (commit fa84f7e6168c9ec0b8e5245738456d5ddefcd138). GPL-3.0-or-later; upstream
LICENSE and CREDITS.md unchanged. 

- Fix: launcher, fullscreen, watch, bench and preload scripts looked only for a `darner` process, so with
  `byBinSaeed.exe` they silently did nothing (no borderless fullscreen, no restart wait, no stale-process
  check). They accept both names now; play-rig.ps1 prefers byBinSaeed.exe.
- Identity: `darner_core::product` (name, version, upstream); `--version`; the title's main window caption
  (`DARNER_WINDOW_TITLE`: unset = byBinSaeed, `0` = the title's own, else that text); the build label
  (`byBinSaeed-v0.1.0-alpha[-commit]`, so the in-game "newer Darner" notice no longer points at upstream
  downloads); the check window and settings dialog captions. Internal names, switches and the data folder
  stay upstream's so saves, settings and shader caches carry over.
- Frame generation accounting: Streamline's frames-shown count includes the rendered frame; the per-second
  line and `upscaler-check --present` now also give the generated frames and frames shown a present
  (2.00 = 2x working). Line prefix unchanged for bench.ps1. Unit test `fg_accounting`.
- New: Play-byBinSaeed.cmd (menu over play-rig.ps1), Diagnose-byBinSaeed.cmd (PC facts, the program's own
  upscaler checks, newest logs, redacted zip), scripts/compare-bybinsaeed.ps1 (before/after: median and slow
  fps, p95/p99, frames over 50/100 ms a minute, FG frames a present, commit), Build-byBinSaeed.cmd (MSVC build,
  `test` runs the three gates; CRLF line endings).
- clippy fix in a title_window.rs test (`then` -> `then_some`).

Verified here (Linux host, Rust 1.97 + build-std): clippy -D warnings for x86_64-pc-windows-msvc with and
without --all-features; tests of darner-core, -formats, -pipeline, -simd and xtask (160 passed); asset policy.
Not run here: Windows-only tests, the PowerShell scripts, the game. No FPS improvement is claimed.

## v0.1.0-alpha, 2026-12-04 addition

- Bundled mod (release package only, `mods/ghst-trainer/`): GHST Trainer v0.4.5 by yrndeen
  (github.com/yrndeen/ghst-trainer, commit 149759f, GPL-3.0-or-later), an in-game F4 trainer menu for
  single-player. Source reviewed before building: no network, no other processes, reads and writes only
  its own process, files only beside itself (ini, log). One change: its log names byBinSaeed.exe as a
  Darner host (`hook.rs`, patch included). Built here for x86_64-pc-windows-gnu; its 101 tests pass.
  Source zip, patch, licence and notices ship beside the DLL.
- Play-byBinSaeed.cmd: 9 installs it (saves backed up to `backups\saves-<time>.zip` first), 0 removes it
  (`scripts/trainer-bybinsaeed.ps1`). Not installed unless chosen.

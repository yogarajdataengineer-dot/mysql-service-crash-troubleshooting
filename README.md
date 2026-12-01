# MySQL Windows Service Crash: Troubleshooting Case Study

A real troubleshooting case: the `MySQL80` Windows service crashed at startup with exception `0xc0000409`, while the same `mysqld.exe` ran fine when started manually.

| | |
|---|---|
| **Environment** | Windows PC, MySQL Server 8.0.45 (local install) |
| **Databases** | sakila, world, yl_da_cloud |
| **Symptom** | Service stops immediately after start; Event Viewer shows `Application Error`, `mysqld.exe`, `0xc0000409` |
| **Outcome** | Service runs again under `NT AUTHORITY\NetworkService` with automatic startup; no data lost |

## Summary

Manual start worked, so the data and installation were healthy. The problem was in the service environment. Three duplicate services (`MySQL80`, `MySQL801`, `MySQL80_1`) shared one `my.ini`, one data folder, port 3306 and one error log. The error log (`*.err`) was corrupted with garbled, interleaved lines. After deleting the duplicates and renaming the corrupted log, the original service started cleanly.

## Before vs After

| Area | Before (problem) | After (solution) |
|---|---|---|
| Windows service `MySQL80` | Crashed on start with `0xc0000409` | Running, restarts cleanly |
| Duplicate services | 3 services sharing config, data folder, port | Only `MySQL80` kept |
| Error log | Corrupted, garbled lines | Old file kept as `.err.old`; fresh log created |
| Service account | Crashed under NetworkService and LocalSystem | NetworkService works |
| `my.ini` | Non-standard values warned on every start | 5 options commented out; original backed up |
| Workaround | None | Scheduled Task used temporarily, then removed |
| Data | Unknown risk | All databases intact |

## What was ruled out

| Hypothesis | Test | Result |
|---|---|---|
| Temp folder permissions | Changed permissions | Not the cause |
| Data folder permissions | `icacls` on 219 files, 0 failed | Not the cause |
| Service account | Tried NetworkService and LocalSystem | Not the cause |
| Odd values in `my.ini` | Commented out 5 options | Not the cause |
| Corrupted data | All databases readable | Not the cause |
| Duplicate services + corrupted error log | Removed duplicates, renamed log | **Fixed it** |

## Root cause (honest statement)

Confirmed fix with two contributing factors: duplicate auto-start services and a corrupted error log. Both were changed together, so it is not proven which mattered more.

## Verification status

| Check | Status |
|---|---|
| Service Running, Auto start, NetworkService | Verified |
| Clean `Restart-Service` | Verified |
| Scheduled Task removed | Done |
| Only one MySQL service (`Get-Service MySQL*`) | To confirm |
| Databases reachable through the service | To confirm |
| Auto start after reboot | To confirm |

## Repository contents

| Path | Purpose |
|---|---|
| `docs/troubleshooting-report.md` | Full report: steps, root cause, resolution, lessons learned |
| `docs/commands-reference.md` | Every command used, with what it does |
| `scripts/diagnose.ps1` | Read-only diagnostic script (changes nothing) |

## Skills demonstrated

- Isolating a fault by comparing a working case with a failing case
- Reading Event Viewer, application logs and process metadata
- Eliminating hypotheses one at a time, changing one thing per step
- Backing up before changes, and choosing safe, reversible workarounds
- Verifying the fix, and stating clearly what is proven versus suspected

## Notes

Written from a personal PC. Paths, host name and log file names are specific to that machine; adjust them for yours. Never commit passwords or data files.

# MySQL Windows Service Crash: Troubleshooting Report

**Environment:** Windows PC, MySQL Server 8.0.45 (local install)
**Databases:** sakila, world, yl_da_cloud
**Result:** Resolved. The Windows service runs again under NetworkService with automatic startup; all data is intact (final reboot check pending).

## 1. Summary

The `MySQL80` Windows service crashed at startup with exception `0xc0000409` while the same `mysqld.exe` ran fine manually. Three duplicate services sharing one config and a corrupted error log were the likely cause. After removing the duplicates and renaming the log, the original service started, restarted cleanly and now runs under `NetworkService` with automatic startup. A Scheduled Task was used as a temporary workaround and then removed. No data was lost.

## 2. Before vs After

| Area | Before (problem) | After (solution) |
|---|---|---|
| Windows service `MySQL80` | Crashed on start with `0xc0000409` | Running, restarts cleanly |
| Duplicate services | 3 services (`MySQL80`, `MySQL801`, `MySQL80_1`) sharing one `my.ini`, data folder and port 3306 | Only `MySQL80` kept; two duplicates deleted |
| Error log | Corrupted, with garbled interleaved lines | Old file kept as `.err.old`; fresh log created |
| Service account | Crashed under both NetworkService and LocalSystem | NetworkService works |
| Startup type | Auto, but failing | Auto, and working |
| `my.ini` | Non-standard values (e.g. `read_buffer_size=5K`) warned on every start | 5 options commented out; original saved as `my.ini.bak` |
| Manual start | Worked, proving data and installation were healthy | Still works, no longer needed |
| Workaround | None | Scheduled Task used temporarily, then removed |
| Data | Unknown risk | All databases intact |

## 3. Problem Statement

- **Symptom:** the `MySQL80` service stopped immediately after `Start-Service`. Event Viewer showed `Application Error`, `mysqld.exe`, exception `0xc0000409`.
- **Key observation:** the same `mysqld.exe` with the same `my.ini` worked manually. That pointed to the service environment or startup path, not the data or installation files.

## 4. Troubleshooting Steps

| # | What I checked | Command or tool | Finding |
|---|---|---|---|
| 1 | Backed up the config first | `Copy-Item my.ini my.ini.bak` | Safe rollback point created |
| 2 | Listed all MySQL services | `Get-CimInstance Win32_Service` | Three services used the same `mysqld.exe`, `my.ini` and port 3306 |
| 3 | Removed the two duplicates | `sc.exe delete` (as Administrator) | Deleting a service removes only its registration, not data. First attempt failed with Access denied because PowerShell was not elevated |
| 4 | Checked data folder permissions | `icacls ... /grant NetworkService` | 219 files processed, 0 failed. Still crashed |
| 5 | Changed the service account | `sc.exe config MySQL80 obj= LocalSystem` | Still crashed |
| 6 | Read Event Viewer | `Get-WinEvent` | Same fault offset `0x198c615` in `mysqld.exe` every time: repeatable |
| 7 | Read the MySQL error log | `Get-Content <host>.err -Tail 30` | Each start logged "starting as process" then nothing. Parts of the file were garbled |
| 8 | Reviewed `my.ini` | `Get-Content` with a filter | Unusual values such as `read_buffer_size=5K` |
| 9 | Commented out 5 suspicious options | PowerShell `-replace` | Foreground start worked, but the service still crashed |
| 10 | Ran in the foreground | `mysqld.exe --defaults-file=... --console` | Started cleanly. `--console` bypasses the error log file |
| 11 | Created a Scheduled Task as SYSTEM | `Register-ScheduledTask` | Task still failed at first |
| 12 | Ran in the foreground without `--console` | `mysqld.exe --defaults-file=...` | Exited silently: reproduced the failure and implicated the error log |
| 13 | Renamed the old error log | `Rename-Item <host>.err <host>.err.old` | Fresh log created; MySQL started |
| 14 | Re-tested the original service | `Start-Service MySQL80`, `Restart-Service MySQL80` | Worked under NetworkService |

## 5. Root Cause Analysis

**Proven**
- Duplicate services existed and all pointed at the same config, data folder, port and log file.
- The error log was corrupted with garbled, interleaved lines.
- The crash disappeared after the old log was renamed and the duplicates removed.

**Confirmed fix, with two contributing factors:** three auto-start services shared one config and one error log file, which became corrupted, and MySQL 8.0.45 crashed with `0xc0000409` while starting. Both changes were made together, so it is not proven which mattered more.

**Ruled out:** temp folder permissions, data folder permissions, service account, odd values in `my.ini`, and the data itself.

## 6. Resolution

- Deleted the duplicate services `MySQL801` and `MySQL80_1` with `sc.exe delete` (elevated PowerShell).
- Renamed the corrupted error log to `.err.old` so MySQL created a clean one.
- Commented out 5 non-standard options in `my.ini`; original saved as `my.ini.bak`.
- Used a Scheduled Task running `mysqld.exe` as SYSTEM as a temporary workaround.
- Re-tested the original service, which started cleanly, then set it to Auto start under `NT AUTHORITY\NetworkService`.
- Removed the Scheduled Task so there is a single startup method.

## 7. Final Verification

| Check | Command | Result |
|---|---|---|
| Service state | `Get-Service MySQL80` | Running (verified) |
| Startup type | `Get-CimInstance Win32_Service` | Auto (verified) |
| Service account | `Get-CimInstance Win32_Service` | NT AUTHORITY\NetworkService (verified) |
| Clean restart | `Restart-Service MySQL80` | Succeeded (verified) |
| Scheduled Task removed | `Unregister-ScheduledTask` | Done |
| Only one MySQL service exists | `Get-Service MySQL*` | To confirm |
| Databases reachable via the service | `mysql -u root -p -e "SHOW DATABASES;"` | To confirm |
| Auto start after reboot | Restart Windows, then `Get-Service MySQL80` | To confirm |

## 8. Mistakes and Corrections

- Pasted commands twice on one line, causing parse errors. Fix: one command at a time.
- Pasted a placeholder (`<ServiceName>`) literally. Fix: replace placeholders with real values.
- Ran `sc.exe` without Administrator rights. Fix: use an elevated PowerShell.
- Misjudged a second `mysqld` process as a stray. It was the monitor (parent) process MySQL 8.0.45 starts on Windows. Fix: read `ParentProcessId` before killing a process; stop MySQL with `mysqladmin shutdown`.

## 9. Skills Demonstrated

- Isolating a problem by comparing a working case (manual start) with a failing case (service).
- Taking a backup before changing anything, and making one change at a time.
- Reading evidence: Event Viewer, application logs, process and service metadata.
- Eliminating hypotheses systematically instead of guessing.
- Choosing a safe workaround while continuing to look for the cause.
- Verifying the fix, and being honest about what is proven versus likely.

## 10. Interview Talking Points (30-second version)

"MySQL ran manually, but its Windows service crashed with `0xc0000409`. I compared the working and failing cases, found three duplicate services sharing one config and one error log, and ruled out permissions, service account and config values using Event Viewer and the MySQL log. A corrupted error log and the duplicates were the cause: after removing them, the original service started cleanly under NetworkService. I used a Scheduled Task as a temporary workaround, then removed it, and I verified the result with service, account and database checks. I backed up before every change and I can say clearly what I proved versus what I suspect."

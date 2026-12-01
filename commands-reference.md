# Commands Reference

Run in PowerShell. Commands that change services need **Run as administrator**. Replace names and paths to match your machine. Run one command at a time.

## Diagnose (read-only)

```powershell
# List MySQL services with binary path and account
Get-CimInstance Win32_Service | Where-Object { $_.PathName -like '*mysqld*' } |
  Select-Object Name, State, StartMode, StartName, PathName | Format-List

# Recent application errors (look for Application Error / mysqld.exe / 0xc0000409)
Get-WinEvent -FilterHashtable @{LogName='Application'; Level=2} -MaxEvents 8 |
  Select-Object TimeCreated, ProviderName, Message | Format-List

# Last lines of the MySQL error log
Get-Content "C:\ProgramData\MySQL\MySQL Server 8.0\Data\<host>.err" -Tail 30

# Show MySQL processes with parent process id
Get-CimInstance Win32_Process -Filter "Name='mysqld.exe'" |
  Select-Object ProcessId, ParentProcessId, CreationDate, CommandLine | Format-List
```

## Back up first

```powershell
Copy-Item "C:\ProgramData\MySQL\MySQL Server 8.0\my.ini" "$HOME\my.ini.bak"
```

## Fix

```powershell
# Delete a duplicate service (registration only; data is untouched)
sc.exe delete MySQL801

# Rename a corrupted error log so MySQL creates a fresh one
Rename-Item "C:\ProgramData\MySQL\MySQL Server 8.0\Data\<host>.err" "<host>.err.old"

# Set startup type and account (the space after = is required)
sc.exe config MySQL80 start= auto
sc.exe config MySQL80 obj= "NT AUTHORITY\NetworkService"

# Start / restart the service
Start-Service MySQL80
Restart-Service MySQL80
```

## Verify

```powershell
Get-Service MySQL*
Get-CimInstance Win32_Service -Filter "Name='MySQL80'" | Select-Object Name, State, StartMode, StartName
& "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p -e "SHOW DATABASES;"
```

## Stop MySQL cleanly

```powershell
& "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysqladmin.exe" -u root -p shutdown
```

## Temporary workaround used during testing (Scheduled Task)

```powershell
$action = New-ScheduledTaskAction -Execute "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysqld.exe" -Argument '--defaults-file="C:\ProgramData\MySQL\MySQL Server 8.0\my.ini"'
$trigger = New-ScheduledTaskTrigger -AtStartup
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
Register-ScheduledTask -TaskName "MySQL80-Manual" -Action $action -Trigger $trigger -Principal $principal

# Remove it when no longer needed
Unregister-ScheduledTask -TaskName "MySQL80-Manual" -Confirm:$false
```

## Lessons

- Read `ParentProcessId` before killing a process: MySQL 8.0.45 on Windows runs a small monitor process plus the server, so two `mysqld` processes is normal.
- Never paste a placeholder such as `<ServiceName>` literally.
- `--console` sends logs to the screen and bypasses the error log file, so it can hide log-file problems.

# Read-only MySQL service diagnostics. Changes nothing.
# Run in PowerShell (Administrator recommended). Adjust $dataDir for your machine.

$dataDir = "C:\ProgramData\MySQL\MySQL Server 8.0\Data"

Write-Host "`n== MySQL services ==" -ForegroundColor Cyan
Get-CimInstance Win32_Service | Where-Object { $_.PathName -like '*mysqld*' } |
  Select-Object Name, State, StartMode, StartName, PathName | Format-List

Write-Host "== mysqld processes (parent/child) ==" -ForegroundColor Cyan
Get-CimInstance Win32_Process -Filter "Name='mysqld.exe'" |
  Select-Object ProcessId, ParentProcessId, CreationDate | Format-Table

Write-Host "== Recent application errors ==" -ForegroundColor Cyan
Get-WinEvent -FilterHashtable @{LogName='Application'; Level=2; StartTime=(Get-Date).AddDays(-1)} -MaxEvents 8 -ErrorAction SilentlyContinue |
  Select-Object TimeCreated, ProviderName, Message | Format-List

Write-Host "== Last lines of newest .err log ==" -ForegroundColor Cyan
Get-ChildItem "$dataDir\*.err" -ErrorAction SilentlyContinue |
  Sort-Object LastWriteTime -Descending | Select-Object -First 1 | Get-Content -Tail 20

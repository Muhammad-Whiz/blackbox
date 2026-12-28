# Blackbox - fleet hardware audit (Windows 10/11, no admin required).
#
# Collects CPU, RAM, disk type + free space, Windows version/build (WSL2
# needs build >= 19044), GPU, WSL status and existing distros into one report,
# printed to stdout and saved to the Desktop.
#
# Usage (PowerShell or cmd):
#   powershell -ExecutionPolicy Bypass -File audit_fleet.ps1
#
# Send back the saved report file.

$ErrorActionPreference = "Continue"
$host_ = $env:COMPUTERNAME
$desktop = [Environment]::GetFolderPath("Desktop")
$out = Join-Path $desktop ("fleet-audit-{0}-{1}.txt" -f $host_, (Get-Date -Format "yyyyMMdd-HHmmss"))

function Log($text) { $text | Tee-Object -FilePath $out -Append | Out-Host }

"" | Out-File -FilePath $out -Encoding UTF8
Log "==============================================================="
Log ("BLACKBOX FLEET AUDIT - WINDOWS      " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss"))
Log ("hostname: $host_")
Log "==============================================================="

# ---- OS ---------------------------------------------------------------------
Log "[OS]"
try {
    $os = Get-CimInstance Win32_OperatingSystem
    Log ("  edition     : " + $os.Caption)
    Log ("  version     : " + $os.Version + "   build: " + $os.BuildNumber)
    if ([int]$os.BuildNumber -ge 22000) { Log "  >> Windows 11 - WSL2 supported" }
    elseif ([int]$os.BuildNumber -ge 19044) { Log "  >> Windows 10 21H2+ - WSL2 supported" }
    elseif ([int]$os.BuildNumber -ge 19041) { Log "  >> Windows 10 2004-class - WSL2 possible but update first" }
    else { Log "  >> build below 19044 - WSL2 NOT supported; this PC is reserve/test only" }
    $up = (Get-Date) - $os.LastBootUpTime
    Log ("  uptime      : {0:dd\.hh\:mm}" -f $up)
} catch { Log "  OS query failed: $($_.Exception.Message)" }

# ---- CPU --------------------------------------------------------------------
Log "[CPU]"
try {
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    Log ("  model       : " + $cpu.Name.Trim())
    Log ("  cores/threads: " + $cpu.NumberOfCores + " / " + $cpu.NumberOfLogicalProcessors)
    Log ("  max clock   : " + [math]::Round($cpu.MaxClockSpeed/1000, 2) + " GHz")
    Log ("  virt in firmware: " + $cpu.VirtualizationFirmwareEnabled)
} catch { Log "  CPU query failed: $($_.Exception.Message)" }

# ---- RAM --------------------------------------------------------------------
Log "[RAM]"
try {
    $cs = Get-CimInstance Win32_ComputerSystem
    Log ("  total RAM   : " + [math]::Round($cs.TotalPhysicalMemory/1GB, 1) + " GB")
    $free = Get-CimInstance Win32_OperatingSystem
    Log ("  free now    : " + [math]::Round($free.FreePhysicalMemory/1MB, 1) + " GB")
    if ([math]::Round($cs.TotalPhysicalMemory/1GB) -ge 7) { Log "  >> 8 GB class - candidate (WSL worker or Windows-target builder)" }
    elseif ([math]::Round($cs.TotalPhysicalMemory/1GB) -ge 3) { Log "  >> 4 GB class - cannot compile; future TEST DEVICE only" }
    else { Log "  >> under 3 GB - not usable" }
} catch { Log "  RAM query failed: $($_.Exception.Message)" }

# ---- Disks ------------------------------------------------------------------
Log "[DISKS]"
try {
    Get-CimInstance Win32_DiskDrive | ForEach-Object {
        Log ("  drive       : " + $_.Model.Trim() + "  " + [math]::Round($_.Size/1GB) + " GB  (" + $_.InterfaceType + ")")
    }
    try {
        Get-PhysicalDisk | ForEach-Object {
            Log ("  media type  : " + $_.FriendlyName + " -> " + $_.MediaType)
        }
    } catch { Log "  media type query unavailable on this system" }
    Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -ne $null } | ForEach-Object {
        Log ("  volume {0}:  free {1} GB / {2} GB" -f $_.Name, [math]::Round($_.Free/1GB), [math]::Round(($_.Used+$_.Free)/1GB))
    }
} catch { Log "  disk query failed: $($_.Exception.Message)" }

# ---- GPU --------------------------------------------------------------------
Log "[GPU]"
try {
    Get-CimInstance Win32_VideoController | ForEach-Object {
        Log ("  gpu         : " + $_.Name + "  ram: " + [math]::Round($_.AdapterRAM/1GB, 1) + " GB")
    }
} catch { Log "  GPU query failed" }

# ---- WSL --------------------------------------------------------------------
Log "[WSL STATUS]"
try {
    $wsl = & wsl --status 2>&1 | Out-String
    if ($LASTEXITCODE -eq 0 -and $wsl) { Log ($wsl.Trim()) } else { Log "  WSL not installed yet (setup script will install it)" }
} catch { Log "  WSL not installed yet (setup script will install it)" }
try {
    $list = & wsl -l -v 2>&1 | Out-String
    if ($LASTEXITCODE -eq 0) { Log ($list.Trim()) }
} catch { }

Log "==============================================================="
Log ("DONE - send this file back: " + $out)
Log "==============================================================="

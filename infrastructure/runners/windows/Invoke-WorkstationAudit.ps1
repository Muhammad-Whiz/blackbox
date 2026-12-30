<#
.SYNOPSIS
  BLACKBOX PC workstation audit (Windows). Hardware + toolchain inventory
  written as JSON for the fleet registry (PC roles are assigned FROM this data,
  never guessed).

.DESCRIPTION
  Read-only, idempotent, no credentials required or emitted. Produces:
    audits/<hostname>-<date>.json
  Fields collected: CPU cores/threads, RAM, disks (size/free), OS, GPU,
  virtualization support, installed toolchain (git, python, cmake, VS, node).

.PARAMETER OutputDir
  Where the audit JSON files go (default: <repo>\infrastructure\audits).

.EXAMPLE
  pwsh infrastructure/runners/windows/Invoke-WorkstationAudit.ps1
#>
[CmdletBinding()]
param(
  [string]$OutputDir = (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) "infrastructure\audits")
)

$ErrorActionPreference = "Stop"
$OutputDir = [System.IO.Path]::GetFullPath($OutputDir)
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null

function Get-ToolVersion {
  param([string]$Name, [string]$Args = "--version")
  try {
    $v = & $Name $Args 2>$null | Select-Object -First 1
    if ($LASTEXITCODE -eq 0 -and $v) { return ("$v").Trim() }
  } catch { }
  return $null
}

$cs   = Get-CimInstance Win32_ComputerSystem
$cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
$os   = Get-CimInstance Win32_OperatingSystem
$gpu  = Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }

$disks = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | ForEach-Object {
  [ordered]@{
    drive        = $_.DeviceID
    size_gb      = [math]::Round($_.Size / 1GB, 1)
    free_gb      = [math]::Round($_.FreeSpace / 1GB, 1)
  }
}

$vsInstances = @()
try {
  $vsInstances = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" `
    -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 `
    -property displayName 2>$null
} catch { }

$audit = [ordered]@{
  schema         = "blackbox.pc-audit/1"
  generated_utc  = (Get-Date).ToUniversalTime().ToString("o")
  hostname       = $env:COMPUTERNAME
  suggested_role = "UNASSIGNED"
  os             = @{
    caption      = $os.Caption
    version      = $os.Version
    build        = $os.BuildNumber
  }
  cpu            = @{
    model        = $cpu.Name.Trim()
    cores        = $cpu.NumberOfCores
    threads      = $cpu.NumberOfLogicalProcessors
  }
  ram_gb         = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
  disks          = @($disks)
  gpu            = @($gpu)
  toolchain      = [ordered]@{
    git          = Get-ToolVersion git
    python       = Get-ToolVersion python
    cmake        = Get-ToolVersion cmake
    node         = Get-ToolVersion node
    pwsh         = $PSVersionTable.PSVersion.ToString()
    visual_studio_build_tools = @($vsInstances)
  }
  notes          = ""
}

$path = Join-Path $OutputDir ("{0}-{1}.json" -f $env:COMPUTERNAME,
          (Get-Date -Format "yyyyMMdd"))
$audit | ConvertTo-Json -Depth 4 | Set-Content -Path $path -Encoding UTF8
Write-Host "[audit] wrote $path"
Write-Host "[audit] ram_gb=$($audit.ram_gb) cores=$($audit.cpu.cores) threads=$($audit.cpu.threads)"

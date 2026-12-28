# Blackbox - one-shot WSL2 + Ubuntu 24.04 setup for a Windows 10/11 PC.
#
# Run in an ADMIN PowerShell window:
#   powershell -ExecutionPolicy Bypass -File setup_wsl_worker.ps1
#
# What it does (idempotent - safe to re-run):
#   1. Verifies Windows build supports WSL2 (>= 19044).
#   2. Enables the two required Windows features.
#   3. If features were newly enabled: reboots once, asks you to re-run.
#   4. Installs/updates WSL itself, installs Ubuntu 24.04 (no launch).
#   5. Writes a tuned %USERPROFILE%\.wslconfig (memory capped for 8 GB hosts).
#   6. Prints the exact next steps (create user inside Ubuntu, run audit).
#
# Nothing is downloaded except WSL + Ubuntu 24.04 (both free).

$ErrorActionPreference = "Stop"

# ---- 1. admin + build checks ------------------------------------------------
if (-not ([Security.Principal.WindowsPrincipal] `
      [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
      [Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "FATAL: run this from an ADMIN PowerShell window." -ForegroundColor Red
    exit 1
}

$build = [int](Get-CimInstance Win32_OperatingSystem).BuildNumber
if ($build -lt 19044) {
    Write-Host ("FATAL: build {0} is below 19044 - update Windows 10 first, then re-run." -f $build) -ForegroundColor Red
    exit 1
}
Write-Host "[setup] Windows build $build OK for WSL2" -ForegroundColor Green

$rebootNeeded = $false

# ---- 2. enable required features (skipped if already on) ---------------------
foreach ($feature in "Microsoft-Windows-Subsystem-Linux", "VirtualMachinePlatform") {
    $state = (Get-WindowsOptionalFeature -Online -FeatureName $feature).State
    if ($state -ne "Enabled") {
        Write-Host "[setup] enabling feature $feature ..." -ForegroundColor Cyan
        $r = dism /online /enable-feature /featurename:$feature /all /norestart
        if ($LASTEXITCODE -eq 3010) { $rebootNeeded = $true }
        elseif ($LASTEXITCODE -ne 0) {
            Write-Host "FATAL: DISM failed for $feature (exit $LASTEXITCODE)" -ForegroundColor Red; exit 1
        }
    } else {
        Write-Host "[setup] feature $feature already enabled" -ForegroundColor DarkGray
    }
}

if ($rebootNeeded) {
    Write-Host ""
    Write-Host "[setup] A REBOOT IS REQUIRED to finish enabling WSL2 features." -ForegroundColor Yellow
    $ans = Read-Host "Reboot now? (y/N)"
    if ($ans -match '^[yY]') { Restart-Computer -Force }
    else { Write-Host "Reboot manually, then RE-RUN THIS SCRIPT to continue." -ForegroundColor Yellow }
    exit 0
}

# ---- 3. WSL itself + Ubuntu 24.04 --------------------------------------------
Write-Host "[setup] updating WSL ..." -ForegroundColor Cyan
wsl --update
wsl --set-default-version 2

$distroList = (wsl -l -v 2>&1 | Out-String)
if ($distroList -notmatch "Ubuntu-24.04") {
    Write-Host "[setup] installing Ubuntu 24.04 (download ~400 MB) ..." -ForegroundColor Cyan
    wsl --install -d Ubuntu-24.04 --no-launch
} else {
    Write-Host "[setup] Ubuntu-24.04 already installed" -ForegroundColor DarkGray
}

# ---- 4. tuned .wslconfig ------------------------------------------------------
$cpuLogical = (Get-CimInstance Win32_Processor | Select-Object -First 1).NumberOfLogicalProcessors
$ramGB = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB)
# 8 GB host -> give WSL 6 GB and Windows keeps 2; bigger hosts scale safely.
$wslMem = if ($ramGB -ge 16) { "12GB" } elseif ($ramGB -ge 8) { "6GB" } else { "4GB" }

$cfg = @"
[wsl2]
memory=$wslMem
processors=$cpuLogical
swap=8GB
localhostForwarding=true
"@
if ($build -ge 22600) {
    $cfg += "`n[experimental]`nsparseVhd=true`nautoMemoryReclaim=gradual"
}
Set-Content -Path "$env:USERPROFILE\.wslconfig" -Value $cfg -Encoding ASCII
Write-Host ("[setup] wrote .wslconfig: memory=$wslMem processors=$cpuLogical swap=8GB") -ForegroundColor Green

# ---- 5. next steps ------------------------------------------------------------
Write-Host ""
Write-Host "==============================================================" -ForegroundColor Green
Write-Host " WSL2 + Ubuntu 24.04 READY" -ForegroundColor Green
Write-Host "==============================================================" -ForegroundColor Green
Write-Host "Next steps:"
Write-Host "  1. Open 'Ubuntu 24.04' from the Start menu; create your Linux username/password."
Write-Host "  2. Inside it, run the hardware audit (from the repo, audit_fleet.sh):"
Write-Host "        bash ~/audit_fleet.sh"
Write-Host "  3. Send the report back. If THIS PC becomes the main host, the runbook"
Write-Host "     (docs/implementation/FREE_BUILD_RUNBOOK.md, sections 3-5) has the"
Write-Host "     exact clone + runner commands to run inside WSL."
Write-Host "  NOTE: builds must stay in the Linux filesystem (the Ubuntu home),"
Write-Host "        never under /mnt/c - that path is ~10x slower."

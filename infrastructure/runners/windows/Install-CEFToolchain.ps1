<#
.SYNOPSIS
  BLACKBOX CEF toolchain installer (Windows 10/11 x64): Git, Python, CMake,
  Ninja, VS 2022 Build Tools (C++ workload), Node.js LTS.

.DESCRIPTION
  Idempotent: every step checks before installing. Supports -DryRun which
  prints what WOULD be done without changing the system. No credentials are
  used or embedded. Uses winget where available.

.PARAMETER DryRun
  Show the plan only.

.EXAMPLE
  pwsh infrastructure/runners/windows/Install-CEFToolchain.ps1 -DryRun
  pwsh infrastructure/runners/windows/Install-CEFToolchain.ps1
#>
[CmdletBinding()]
param(
  [switch]$DryRun
)

$ErrorActionPreference = "Stop"

function Test-Command { param([string]$Name) [bool](Get-Command $Name -ErrorAction SilentlyContinue) }

$steps = @(
  @{ name = "Git for Windows";          probe = { Test-Command git };    winget = "Git.Git" },
  @{ name = "Python 3.12";              probe = { Test-Command python }; winget = "Python.Python.3.12" },
  @{ name = "CMake";                    probe = { Test-Command cmake };  winget = "Kitware.CMake" },
  @{ name = "Ninja";                    probe = { Test-Command ninja };  winget = "Ninja-build.Ninja" },
  @{ name = "Node.js LTS";              probe = { Test-Command node };   winget = "OpenJS.NodeJS.LTS" },
  @{ name = "VS 2022 Build Tools (C++)"; probe = {
       $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
       if (Test-Path $vswhere) {
         $found = & $vswhere -products Microsoft.VisualStudio.Product.BuildTools `
           -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath 2>$null
         return [bool]$found
       }
       return $false
     }; winget = "Microsoft.VisualStudio.2022.BuildTools --override '--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended'" }
)

$plan = @()
foreach ($step in $steps) {
  $present = & $step.probe
  $plan += [pscustomobject]@{
    component = $step.name
    status    = if ($present) { "already-installed" } else { "will-install" }
    source    = if ($present) { "" } else { "winget install $($step.winget)" }
  }
}

$plan | Format-Table component, status -AutoSize

$missing = @($plan | Where-Object { $_.status -eq "will-install" })
if ($missing.Count -eq 0) {
  Write-Host "[toolchain] all components present — nothing to do"
  return
}

if ($DryRun) {
  Write-Host "[toolchain] DRY-RUN: no changes made. Would run:"
  $missing | ForEach-Object { Write-Host "    $($_.source)" }
  return
}

if (-not (Test-Command winget)) {
  Write-Error "[toolchain] winget not available. Install App Installer from the Microsoft Store, or install the components manually (see plan above)."
  return
}

foreach ($step in $steps) {
  if (-not (& $step.probe)) {
    Write-Host "[toolchain] installing $($step.name) ..."
    $pkg = $step.winget
    if ($pkg -like "*--override*") {
      $parts = $pkg -split " --override ", 2
      & winget install $parts[0] --override $parts[1] --accept-package-agreements --accept-source-agreements
    } else {
      & winget install $pkg --accept-package-agreements --accept-source-agreements
    }
    if ($LASTEXITCODE -ne 0) {
      Write-Warning "[toolchain] winget exit $LASTEXITCODE for $($step.name); install manually if the probe still fails"
    }
  }
}

Write-Host "[toolchain] done. NOTE: reopen the shell so PATH updates apply, then re-run this script to confirm 'already-installed' for all components."

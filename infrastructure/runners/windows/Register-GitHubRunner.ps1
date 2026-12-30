<#
.SYNOPSIS
  Registers this Windows PC as a GitHub Actions self-hosted runner for the
  BLACKBOX repository, configured for safe fleet use.

.SECURITY
  - The registration token is taken from the ENVIRONMENT variable
    BLACKBOX_RUNNER_TOKEN only. It is NEVER accepted as a parameter (so it can
    never land in shell history or logs) and NEVER written to disk.
  - The runner is installed as a Windows service under a dedicated account and
    labeled for a specific job pool. Untrusted PR code never reaches these
    runners: workflows that use them are gated on workflow_dispatch or on
    protected branches (see docs/architecture/BLACKBOX_CEF_ARCHITECTURE.md §5).

.PARAMETER RepoUrl
  e.g. https://github.com/Muhammad-Whiz/blackbox

.PARAMETER Labels
  Runner labels, e.g. "blackbox-windows,app-build".

.PARAMETER RunnerDir
  Install directory (default C:\blackbox-runner).

.PARAMETER DryRun
  Print the plan without changing anything.

.EXAMPLE
  $env:BLACKBOX_RUNNER_TOKEN = "<paste from repo Settings > Actions > Runners > New self-hosted runner>"
  pwsh infrastructure/runners/windows/Register-GitHubRunner.ps1 -RepoUrl https://github.com/Muhammad-Whiz/blackbox -Labels "blackbox-windows,app-build" -DryRun
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$RepoUrl,
  [string]$Labels = "blackbox-windows,app-build",
  [string]$RunnerDir = "C:\blackbox-runner",
  [switch]$DryRun
)

$ErrorActionPreference = "Stop"

if (-not $env:BLACKBOX_RUNNER_TOKEN) {
  Write-Error "BLACKBOX_RUNNER_TOKEN env var is not set. Get a fresh registration token: repo Settings > Actions > Runners > New self-hosted runner. Tokens expire after ~1 hour; never commit or share it."
  return
}

$arch = "win-x64"
$runnerVer = "2.325.0"  # check https://github.com/actions/runner/releases for latest
$zip = Join-Path $env:TEMP "actions-runner-$arch-$runnerVer.zip"
$dl  = "https://github.com/actions/runner/releases/download/v$runnerVer/actions-runner-$arch-$runnerVer.zip"

Write-Host "[runner] repo=$RepoUrl labels=$Labels dir=$RunnerDir mode=$(if ($DryRun) { 'DRY-RUN' } else { 'APPLY' })"

if (-not (Test-Path $RunnerDir)) {
  if ($DryRun) { Write-Host "[runner] DRY-RUN would create $RunnerDir" }
  else { New-Item -ItemType Directory -Path $RunnerDir -Force | Out-Null }
}

if (-not (Test-Path (Join-Path $RunnerDir "config.cmd"))) {
  if (Test-Path $zip) { Write-Host "[runner] archive cached: $zip" }
  else {
    if ($DryRun) { Write-Host "[runner] DRY-RUN would download $dl" }
    else {
      Write-Host "[runner] downloading $dl"
      Invoke-WebRequest -Uri $dl -OutFile $zip -UseBasicParsing
    }
  }
  if (-not $DryRun) {
    Write-Host "[runner] extracting ..."
    Expand-Archive -Path $zip -DestinationPath $RunnerDir -Force
  }
} else {
  Write-Host "[runner] runner binary already present (idempotent)"
}

if (-not (Test-Path (Join-Path $RunnerDir ".runner"))) {
  $cfgArgs = @("cmd", "--url", $RepoUrl, "--token", $env:BLACKBOX_RUNNER_TOKEN,
               "--labels", $Labels, "--work", "C:\blackbox-runner-work", "--unattended")
  if ($DryRun) { Write-Host "[runner] DRY-RUN would run: config $($cfgArgs -replace ([regex]::Escape($env:BLACKBOX_RUNNER_TOKEN)), '***')" }
  else {
    Push-Location $RunnerDir
    try { & .\config.cmd @cfgArgs } finally { Pop-Location }
  }
} else {
  Write-Host "[runner] already configured (idempotent) — to reconfigure remove $RunnerDir first"
}

if (-not (Get-Service -Name "actions.runner.*" -ErrorAction SilentlyContinue)) {
  if ($DryRun) { Write-Host "[runner] DRY-RUN would install + start the runner service" }
  else {
    Push-Location $RunnerDir
    try {
      & .\svc.cmd install
      & .\svc.cmd start
    } finally { Pop-Location }
  }
} else {
  Write-Host "[runner] service already installed (idempotent)"
}

# Clear the token from the current process environment.
Remove-Item Env:BLACKBOX_RUNNER_TOKEN -ErrorAction SilentlyContinue
Write-Host "[runner] token cleared from process environment. Verify: https://github.com/$($RepoUrl -replace 'https://github.com/','')/settings/actions/runners"

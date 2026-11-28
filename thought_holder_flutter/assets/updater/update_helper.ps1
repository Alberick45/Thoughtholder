param(
  [Parameter(Mandatory=$true)][int]$AppPid,
  [Parameter(Mandatory=$true)][string]$InstallerPath,
  [Parameter(Mandatory=$true)][string]$InstalledExePath,
  [Parameter(Mandatory=$true)][string]$OldExePath,
  [Parameter(Mandatory=$true)][string]$ResultPath,
  [Parameter(Mandatory=$true)][string]$LogPath
  ,
  [Parameter(Mandatory=$false)][string]$Version = "unknown"
)
$ErrorActionPreference = 'Continue'
function W([string]$m) {
  try { $ts = (Get-Date).ToString('o'); Add-Content -Path $LogPath -Value "[$ts] [helper] $m" -Encoding UTF8 } catch {}
}
function WriteResult([bool]$ok, [int]$exitCode, [string]$version) {
  try {
    $obj = @{ ok = $ok; exitCode = $exitCode; version = $version; time = (Get-Date).ToString('o') } | ConvertTo-Json -Compress
    Set-Content -Path $ResultPath -Value $obj -Encoding UTF8
  } catch {}
}
$version = 'unknown'
try {
  # version from result filename not needed; caller encodes in file name? keep unknown if not passed
} catch {}
W "helper started pid=$PID appPid=$AppPid installer=$InstallerPath installedExe=$InstalledExePath oldExe=$OldExePath"
try {
  for ($i = 0; $i -lt 60; $i++) {
    $p = Get-Process -Id $AppPid -ErrorAction SilentlyContinue
    if (-not $p) { break }
    Start-Sleep -Milliseconds 500
  }
  $p2 = Get-Process -Id $AppPid -ErrorAction SilentlyContinue
  if ($p2) { W "app still running after 30s timeout; continuing" }

  if (-not (Test-Path -LiteralPath $InstallerPath)) {
    W "installer missing: $InstallerPath"
    WriteResult $false 404 $version
    if (Test-Path -LiteralPath $OldExePath) { Start-Process -FilePath $OldExePath | Out-Null }
    exit 404
  }

  $installerLog = Join-Path ([System.IO.Path]::GetTempPath()) 'thoughtholder-installer.log'
  $args = @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART','/CLOSEAPPLICATIONS','/FORCECLOSEAPPLICATIONS',"/LOG=$installerLog")
  W "running installer: $InstallerPath args=$($args -join ' ')"
  $proc = Start-Process -FilePath $InstallerPath -ArgumentList $args -Wait -PassThru
  $code = [int]$proc.ExitCode
  W "installer exit=$code log=$installerLog"
  if ($code -eq 0) {
    WriteResult $true $code $version
    Start-Sleep -Seconds 2
    $launch = $InstalledExePath
    if (-not (Test-Path -LiteralPath $launch)) { $launch = $OldExePath }
    if (Test-Path -LiteralPath $launch) { W "launching app: $launch"; Start-Process -FilePath $launch | Out-Null } else { W "no exe found to launch" }
    exit 0
  } else {
    WriteResult $false $code $version
    W "installer failed; relaunching old app: $OldExePath"
    if (Test-Path -LiteralPath $OldExePath) { Start-Process -FilePath $OldExePath | Out-Null }
    exit $code
  }
} catch {
  W "helper exception: $($_.Exception.Message)"
  WriteResult $false 1 $version
  try { if (Test-Path -LiteralPath $OldExePath) { Start-Process -FilePath $OldExePath | Out-Null } } catch {}
  exit 1
}

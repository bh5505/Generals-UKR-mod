# opencode-acp.ps1 - Windows entry for ACP Client / Cursor on this self-hosted PC.
# Prefers WSL (Project preference: WSL = agent shell). Falls back to Git Bash.
# Does not launch Generals.exe.
param(
  [Parameter(ValueFromRemainingArguments = $true)]
  [string[]]$AcpArgs
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$sh = Join-Path $PSScriptRoot 'opencode-acp.sh'
if (-not (Test-Path -LiteralPath $sh)) { throw ("missing " + $sh) }

# Single-quote for bash: wrap and escape embedded single quotes.
function ConvertTo-BashSingleQuoted([string]$s) {
  return ("'" + ($s -replace "'", "'\''") + "'")
}

# Convert C:\generals-ukr -> /mnt/c/generals-ukr for WSL.
# Drive-letter paths only; UNC (\\server\share) is not mapped for this local checkout.
function ConvertTo-WslPath([string]$winPath) {
  $full = [System.IO.Path]::GetFullPath($winPath)
  if ($full -match '^([A-Za-z]):\\(.*)$') {
    $drive = $Matches[1].ToLowerInvariant()
    $rest = ($Matches[2] -replace '\\', '/')
    return ('/mnt/' + $drive + '/' + $rest)
  }
  if ($full.StartsWith('\\')) {
    throw ('opencode-acp.ps1: UNC paths are not supported for WSL ACP launch: ' + $full)
  }
  return $full
}

$wslRepo = ConvertTo-WslPath $repo
$wslSh = ConvertTo-WslPath $sh

$quotedArgs = @()
if ($AcpArgs) {
  foreach ($a in $AcpArgs) {
    $quotedArgs += (ConvertTo-BashSingleQuoted ([string]$a))
  }
}
$argLine = ($quotedArgs -join ' ')

$wsl = Get-Command wsl.exe -ErrorAction SilentlyContinue
if ($wsl) {
  # Repo/script paths are derived here (not from argv); ACP args are single-quoted.
  $cmd = 'cd ' + (ConvertTo-BashSingleQuoted $wslRepo) + ' && exec bash ' + (ConvertTo-BashSingleQuoted $wslSh)
  if ($argLine) { $cmd = $cmd + ' ' + $argLine }
  Write-Host ('opencode-acp.ps1: WSL -> bash -lc (quoted)')
  & wsl.exe -e bash -lc $cmd
  exit $LASTEXITCODE
}

$bash = $null
foreach ($c in @(
  'C:\Program Files\Git\bin\bash.exe',
  'C:\Program Files\Git\usr\bin\bash.exe'
)) {
  if (Test-Path -LiteralPath $c) { $bash = $c; break }
}
if (-not $bash) {
  throw 'No WSL and no Git Bash. Install OpenCode under WSL (tools/InstallOpenCode.sh) or Git for Windows.'
}

Write-Host ('opencode-acp.ps1: Git Bash -> ' + $sh)
# Pass script + args as separate argv tokens (no join that re-splits on spaces).
$gitCmd = (ConvertTo-BashSingleQuoted $sh)
if ($argLine) { $gitCmd = $gitCmd + ' ' + $argLine }
& $bash -lc $gitCmd
exit $LASTEXITCODE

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

# Convert C:\generals-ukr -> /mnt/c/generals-ukr for WSL.
function ConvertTo-WslPath([string]$winPath) {
  $full = [System.IO.Path]::GetFullPath($winPath)
  if ($full -match '^([A-Za-z]):\\(.*)$') {
    $drive = $Matches[1].ToLowerInvariant()
    $rest = ($Matches[2] -replace '\\', '/')
    return ('/mnt/' + $drive + '/' + $rest)
  }
  return $full
}

$wslRepo = ConvertTo-WslPath $repo
$wslSh = ConvertTo-WslPath $sh
$argLine = ''
if ($AcpArgs -and $AcpArgs.Count -gt 0) {
  $argLine = ($AcpArgs | ForEach-Object { $_ }) -join ' '
}

$wsl = Get-Command wsl.exe -ErrorAction SilentlyContinue
if ($wsl) {
  $cmd = "cd '$wslRepo' && exec bash '$wslSh' $argLine"
  Write-Host ("opencode-acp.ps1: WSL -> " + $cmd)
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

Write-Host ("opencode-acp.ps1: Git Bash -> " + $sh)
$bashArgs = @('"' + $sh + '"') + @($AcpArgs)
& $bash -lc ($bashArgs -join ' ')
exit $LASTEXITCODE

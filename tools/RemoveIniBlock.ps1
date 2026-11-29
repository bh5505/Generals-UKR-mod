# RemoveIniBlock.ps1 - delete an inclusive line range from a text file, with a backup.
# Used to take the temporary UKRCCXCHAPEL test module back out of the faction INI before
# comparing it against a known-good reference, then to re-insert it afterwards.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [Parameter(Mandatory=$true)][string]$StartPattern,
  [Parameter(Mandatory=$true)][string]$EndPattern,
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$lines = [System.Collections.Generic.List[string]](Get-Content $Path)
$s = -1; $e = -1
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($s -lt 0 -and $lines[$i] -match $StartPattern) { $s = $i }
  elseif ($s -ge 0 -and $lines[$i] -match $EndPattern) { $e = $i; break }
}
if ($s -lt 0 -or $e -lt 0) { throw "block not found (start=$s end=$e)" }
# also swallow one trailing blank line if present
if ($e + 1 -lt $lines.Count -and $lines[$e + 1].Trim() -eq '') { $e++ }
"removing lines $($s+1)..$($e+1) ($($e - $s + 1) lines)"
if ($DryRun) { 'DRY RUN'; exit 0 }
$bk = $Path + '.bak-blockrm-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
Copy-Item $Path $bk -Force
"backup: $bk"
$lines.RemoveRange($s, ($e - $s + 1))
[System.IO.File]::WriteAllLines($Path, $lines)
"now $($lines.Count) lines"

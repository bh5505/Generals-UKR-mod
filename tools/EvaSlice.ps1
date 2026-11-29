# EvaSlice.ps1 - build an Eva.ini containing only a chosen range of EvaEvent blocks.
# Blocks are accumulated as plain strings (nested generic Lists get unrolled by PowerShell,
# which silently turned each block into a bare string and broke .Add()).
param(
  [Parameter(Mandatory=$true)][int]$From,
  [Parameter(Mandatory=$true)][int]$To,
  [Parameter(Mandatory=$true)][string]$Out,
  [string]$Src = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Eva.ini'
)
$ErrorActionPreference = 'Stop'

$lines = [IO.File]::ReadAllLines($Src)

$header = New-Object System.Text.StringBuilder
$blocks = New-Object System.Collections.ArrayList
$cur = $null
foreach ($l in $lines) {
  if ($l -match '^\s*EvaEvent\s+\S+') {
    if ($null -ne $cur) { [void]$blocks.Add($cur) }
    $cur = $l + "`r`n"
  }
  elseif ($null -ne $cur) { $cur = $cur + $l + "`r`n" }
  else { [void]$header.AppendLine($l) }
}
if ($null -ne $cur) { [void]$blocks.Add($cur) }

$sb = New-Object System.Text.StringBuilder
[void]$sb.Append($header.ToString())
$last = [Math]::Min($To, $blocks.Count - 1)
for ($i = $From; $i -le $last; $i++) { [void]$sb.Append([string]$blocks[$i]) }

[IO.File]::WriteAllText($Out, $sb.ToString())
"blocks total=$($blocks.Count); wrote $From..$last"

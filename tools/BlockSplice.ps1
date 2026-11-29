# BlockSplice.ps1 - build a variant of the object INI where a chosen subset of Object
# blocks is reverted to an older (booting) revision, keeping everything else at the
# newer (crashing) revision. This is how we binary-search a single INI file.
#
# Why blocks rather than lines: an INI is a sequence of `Object <Name> ... End` blocks with
# semantically independent content. Reverting whole blocks keeps the file well-formed and
# keeps each experiment meaningful.
param(
  [string]$Base    = 'C:\Users\libby\Default Project\mod\versions\v0.3-art-complete\Data\INI\Object\UkraineFaction.ini',
  [string]$Revert  = 'C:\Users\libby\Default Project\mod\versions\v0.2-holes\Data\INI\Object\UkraineFaction.ini',
  [string[]]$Blocks = @(),
  [Parameter(Mandatory=$true)][string]$Out
)
$ErrorActionPreference = 'Stop'
$Blocks = @($Blocks | ForEach-Object { $_ -split ',' } | Where-Object { $_ } | ForEach-Object { $_.Trim() })

# Parse into: preamble (before first Object) + ordered list of @{ Name; Lines }
function Parse-Ini([string]$path) {
  $lines = [IO.File]::ReadAllLines($path)
  $pre = New-Object System.Collections.ArrayList
  $blocks = New-Object System.Collections.ArrayList
  $cur = $null
  foreach ($l in $lines) {
    if ($l -match '^\s*Object\s+(\S+)') {
      if ($cur) { [void]$blocks.Add($cur) }
      $cur = @{ Name = $matches[1]; Lines = (New-Object System.Collections.ArrayList) }
      [void]$cur.Lines.Add($l)
    }
    elseif ($cur) { [void]$cur.Lines.Add($l) }
    else { [void]$pre.Add($l) }
  }
  if ($cur) { [void]$blocks.Add($cur) }
  return @{ Pre = $pre; Blocks = $blocks }
}

$b = Parse-Ini $Base
$r = Parse-Ini $Revert
$rMap = @{}
foreach ($x in $r.Blocks) { $rMap[$x.Name] = $x.Lines }

$reverted = 0
foreach ($blk in $b.Blocks) {
  if ($Blocks.Count -eq 0 -or ($Blocks -contains $blk.Name)) {
    if ($rMap.ContainsKey($blk.Name)) {
      $blk.Lines = $rMap[$blk.Name]
      $reverted++
    }
  }
}

$outLines = New-Object System.Collections.ArrayList
foreach ($l in $b.Pre) { [void]$outLines.Add($l) }
foreach ($blk in $b.Blocks) { foreach ($l in $blk.Lines) { [void]$outLines.Add($l) } }
[IO.File]::WriteAllLines($Out, $outLines)
"reverted $reverted blocks -> $Out  ($($outLines.Count) lines)"

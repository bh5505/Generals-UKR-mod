param()
$ErrorActionPreference = 'Stop'
$w = (Get-Location).Path
$src = Join-Path $w 'mod\uk\Data\INI\Object\UkraineFaction.ini'
$blkDir = Join-Path $w 'mod\work\bisect\blocks'
if (Test-Path $blkDir) { Remove-Item $blkDir -Recurse -Force }
New-Item -ItemType Directory -Path $blkDir | Out-Null

$lines = Get-Content $src
$n = $lines.Count
$i = 0
$idx = 0
while ($i -lt $n) {
  if ($lines[$i] -match '^(Object|ObjectReskin)\s+(\w+)') {
    $idx++
    $name = $Matches[2]
    $start = $i
    $j = $i
    while ($j -lt $n -and -not ($lines[$j] -match '^End\s*$')) { $j++ }
    $end = $j  # index of top-level End line
    if ($j -ge $n) { throw "unterminated block $name at line $($i+1)" }
    $block = $lines[$start..$end]
    $file = Join-Path $blkDir ("blk{0:D3}_{1}.ini" -f $idx, $name)
    $block | Set-Content $file -Encoding ASCII
    Write-Output ("{0:D3} {1,-40} lines {2}-{3} ({4} lines)" -f $idx, $name, ($start+1), ($end+1), $block.Count)
    $i = $end + 1
  } else {
    # skip inter-block comments/blanks
    $i++
  }
}
Write-Output "total blocks: $idx"

# AD-alpha-scan.ps1 -- fast direct scan: find textures whose alpha is all-zero or near-all-zero.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"

$dir = Join-Path $PSScriptRoot '..\..\uk\Art\Textures'
$files = Get-ChildItem $dir -Filter *.tga | Sort-Object Name
"scanned dir: $dir  ($($files.Count) tga)"

# header-only prefilter is not possible for alpha; read every file but only report extremes.
$bad = @()
foreach ($f in $files) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  if ($b.Length -lt 19) { continue }
  $w = [int]$b[12] + ([int]$b[13] -shl 8)
  $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $bpp = [int]$b[16]
  if ($bpp -ne 32) { continue }                     # 24-bit has no alpha
  $desc = [int]$b[17]
  $off = 18
  if ($b[1] -ne 0) { $off += [int]$b[0] * 4 }
  $n = $w * $h
  $step = 1
  if ($n -gt 70000) { $step = 3 }                    # sample huge ones
  $zero = 0; $c = 0
  for ($i = 0; $i -lt $n; $i += $step) {
    $a = $b[$off + $i * 4 + 3]
    if ($a -eq 0) { $zero++ }
    $c++
  }
  $frac = [double]$zero / $c
  if ($frac -gt 0.995) { $bad += ("{0,-30} {1}x{2} desc=0x{3:X2}  alphaZero={4}%" -f $f.Name, $w, $h, $desc, [math]::Round(100 * $frac, 1)) }
  if ($desc -ne 0x08 -and $desc -ne 0x20) { "ODD DESC {0} 0x{1:X2}" -f $f.Name, $desc }
}
""
if ($bad.Count -eq 0) { "NO texture with >=99.5% zero alpha." }
else { "ALL/MOSTLY-TRANSPARENT (DESIGN-LAW L5):" ; $bad | ForEach-Object { "  $_" } }

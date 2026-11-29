# AD8-ShiftProof.ps1 - is the shipped sheet the SAME ART as the good backup, just displaced?
#
# If the shipped (broken) sheet's cells are byte-identical to the good backup's cells once you account
# for a constant Y offset, then the repair is a PROVEN LOSSLESS MOVE: nothing needs to be redrawn, and
# drawing new art would be destroying work that already exists. If they differ, the shipped sheet has
# been re-rendered and the backup cannot be trusted as a repair source.
#
# Compares each 60x48 cell as an exact pixel hash, both at its declared rect and at rect+offset.
param(
  [string]$Good = 'mod\work\ui\backup\ukr_ui_sci60_drawn.tga.bak',
  [string]$Bad  = 'mod\uk\Art\Textures\ukr_ui_sci60.tga',
  [string]$Ini  = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [int]$OffsetY = 300, [int]$CW = 60, [int]$CH = 48
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent

function LoadTga([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $W = [int]$b[12] -bor ([int]$b[13] -shl 8); $H = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($W, $H)
  for ($y = 0; $y -lt $H; $y++) { $row = $H - 1 - $y; $off = 18 + ($row * $W * 4)
    for ($x = 0; $x -lt $W; $x++) { $j = $off + ($x * 4); $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j+3],[int]$b[$j+2],[int]$b[$j+1],[int]$b[$j])) } }
  return $bmp
}
# exact pixel hash of a rect; returns $null when the rect is out of bounds
function CellHash($bmp, [int]$x0, [int]$y0) {
  $x1 = $x0 + $CW; $y1 = $y0 + $CH
  if ($x1 -gt $bmp.Width -or $y1 -gt $bmp.Height -or $x0 -lt 0 -or $y0 -lt 0) { return $null }
  $sb = New-Object System.Text.StringBuilder
  for ($y = $y0; $y -lt $y1; $y++) { for ($x = $x0; $x -lt $x1; $x++) {
    $c = $bmp.GetPixel($x, $y)
    [void]$sb.Append($c.R).Append(',').Append($c.G).Append(',').Append($c.B).Append(';')
  } }
  $md5 = [System.Security.Cryptography.MD5]::Create()
  $bytes = $md5.ComputeHash([System.Text.Encoding]::ASCII.GetBytes($sb.ToString()))
  return [System.BitConverter]::ToString($bytes).Replace('-', '')
}

$goodBmp = LoadTga (Join-Path $root $Good)
$badBmp  = LoadTga (Join-Path $root $Bad)

$rects = @(); $cur = $null
foreach ($line in (Get-Content (Join-Path $root $Ini))) {
  if ($line -match '^\s*MappedImage\s+(\S+)\s*$') { $cur = $Matches[1]; $rects += @{ Name = $cur; Tex = ''; C = $null } }
  if ($cur -and $line -match '^\s*Texture\s*=\s*(\S+)') { $rects[-1].Tex = $Matches[1] }
  if ($cur -and $line -match 'Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
    $rects[-1].C = [int]$Matches[1], [int]$Matches[2], [int]$Matches[3], [int]$Matches[4]; $cur = $null
  }
}
$mine = @($rects | Where-Object { $_.Tex -eq 'ukr_ui_sci60.tga' -and $_.C -ne $null })

"good = {0}" -f (Split-Path $Good -Leaf)
"bad  = {0}" -f (Split-Path $Bad -Leaf)
"offset under test: +{0}px Y" -f $OffsetY
''
'{0,-28} {1,10} {2,10} {3,10} {4,12}' -f 'MappedImage', 'good@rect', 'bad@rect', 'bad@+offset', 'identical?'
$sameShift = 0; $sameHere = 0; $neither = 0
foreach ($m in $mine) {
  $x = $m.C[0]; $y = $m.C[1]
  $hg = CellHash $goodBmp $x $y
  $hb = CellHash $badBmp $x $y
  $hs = CellHash $badBmp $x ($y + $OffsetY)
  $eqH = ($hg -ne $null) -and ($hb -ne $null) -and ($hg -eq $hb)
  $eqS = ($hg -ne $null) -and ($hs -ne $null) -and ($hg -eq $hs)
  if ($eqS) { $sameShift++ } elseif ($eqH) { $sameHere++ } else { $neither++ }
  '{0,-28} {1,10} {2,10} {3,10} {4,12}' -f $m.Name,
    $(if($hg){$hg.Substring(0,8)}else{'oob'}),
    $(if($hb){$hb.Substring(0,8)}else{'blank/oob'}),
    $(if($hs){$hs.Substring(0,8)}else{'blank/oob'}),
    $(if($eqS){'SHIFT-MATCH'}elseif($eqH){'same place'}else{'DIFFERS'})
}
''
'identical when displaced +{0}y : {1} of {2}' -f $OffsetY, $sameShift, $mine.Count
'identical at the declared rect  : {0}' -f $sameHere
'neither                         : {0}' -f $neither
''
if ($sameShift -eq $mine.Count) {
  'VERDICT: the shipped sheet is the good art DISPLACED by exactly {0} px. Repair = move, no redraw.' -f $OffsetY
} elseif ($sameShift -gt 0) {
  'VERDICT: partial displacement ({0}/{1}). Investigate before moving anything.' -f $sameShift, $mine.Count
} else {
  'VERDICT: the shipped art is NOT the backup art. Do not use the backup as a repair source.'
}
$goodBmp.Dispose(); $badBmp.Dispose()

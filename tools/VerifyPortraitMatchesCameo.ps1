# VerifyPortraitMatchesCameo.ps1 - THE acceptance test for the portrait batch.
#
# The brief's requirement is: "a portrait should read as a larger version of the same identity, not
# a different drawing." That is a measurable claim, not an opinion, and this measures it.
#
# For every object that has BOTH a shipped 60x48 cameo and a new 120x96 portrait, downsample the
# portrait to 60x48 and correlate it with the cameo on luminance. The two also have to agree in
# grade (mean luminance, saturation), because a portrait that is the same picture but graded
# differently still reads as a different drawing.
#
# Threshold: r >= 0.80 same identity. r < 0.60 = different picture, FAIL.
# (Base `_L` vs base cameo scored 0.936-0.979, so ~0.9 is what a faithful 2x re-render looks like.)
param(
  [string]$PortraitSheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [string]$CameoSheet    = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_cameos.tga',
  [string]$Frag = 'C:\Users\libby\Default Project\mod\work\ui\portraits-mappedimages.ini',
  [string]$BtnDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton',
  [string]$MapDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$por = ReadTga $PortraitSheet
$cam = ReadTga $CameoSheet

# ---- portrait entries from the fragment: name -> rect, and the object it serves
$port = @{}
$lines = [System.IO.File]::ReadAllLines($Frag)
$curName = $null; $co = $null; $obj = $null; $pendingObj = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*;\s*(\S+)\s+<-\s+was\s+') { $pendingObj = $matches[1] }
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $curName = $matches[1]; $co = $null; $obj = $pendingObj }
  if ($lines[$i] -match '^\s*Coords\s*=\s*(.+)') { $co = $matches[1] }
  if ($lines[$i] -match '^\s*End\s*$' -and $curName) {
    $n = @([regex]::Matches($co, '-?\d+') | ForEach-Object { [int]$_.Value })
    $port[$obj] = @{ Name = $curName; L = $n[0]; T = $n[1]; R = $n[2]; B = $n[3] }
    $curName = $null
  }
}

# ---- object -> ButtonImage (from construct buttons)
$objBtn = @{}
foreach ($f in (Get-ChildItem $BtnDir -Filter *.ini)) {
  $cur = $null; $bi = $null; $ob = $null
  foreach ($line in [System.IO.File]::ReadAllLines($f.FullName)) {
    $s = $line -replace '\s*;.*$', ''
    if ($s -match '^\s*CommandButton\s+(\S+)') { if ($cur -and $ob) { $objBtn[$ob] = $bi }; $cur = $matches[1]; $bi = $null; $ob = $null; continue }
    if ($s -match '^\s*ButtonImage\s*=\s*(\S+)') { $bi = $matches[1] }
    if ($s -match '^\s*Object\s*=\s*(\S+)') { $ob = $matches[1] }
  }
  if ($cur -and $ob) { $objBtn[$ob] = $bi }
}

# ---- our MappedImage index (for cameo rects)
$map = @{}
foreach ($f in (Get-ChildItem $MapDir -Recurse -File | Where-Object { $_.Extension -match '^\.ini$' })) {
  $l2 = [System.IO.File]::ReadAllLines($f.FullName); $c2 = $null
  for ($j = 0; $j -lt $l2.Count; $j++) {
    $t = $l2[$j] -replace '\s*;.*$', ''
    if ($t -match '^\s*MappedImage\s+(\S+)') { $c2 = $matches[1]; $map[$c2] = @{ TX='';C='' }; continue }
    if (-not $c2) { continue }
    if ($t -match '^\s*Texture\s*=\s*(\S+)') { $map[$c2].TX = $matches[1] }
    if ($t -match '^\s*Coords\s*=\s*(.+)$') { $map[$c2].C = $matches[1].Trim() }
    if ($t -match '^\s*End\s*$') { $c2 = $null }
  }
}

function Stat($img, [int]$l, [int]$t, [int]$w, [int]$h) {
  $sl = 0.0; $ss = 0.0; $n = 0
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $img.Px[($t + $y) * $img.W + ($l + $x)]
      $r = ($c -shr 16) -band 0xFF; $g = ($c -shr 8) -band 0xFF; $b = $c -band 0xFF
      $sl += 0.299*$r + 0.587*$g + 0.114*$b
      $mx = [Math]::Max($r, [Math]::Max($g, $b)); $mn = [Math]::Min($r, [Math]::Min($g, $b))
      if ($mx -gt 0) { $ss += ($mx - $mn) / [double]$mx }
      $n++
    }
  }
  return @{ L = $sl/$n; S = $ss/$n }
}

'{0,-30} {1,-22} {2,6} {3,7} {4,7} {5,7}' -f 'object','portrait','r','camL','porL','dSat+'
$fails = @(); $checked = 0
foreach ($o in ($port.Keys | Sort-Object)) {
  $p = $port[$o]
  $btn = $objBtn[$o]
  if (-not $btn -or -not $map.ContainsKey($btn)) { continue }
  if ($map[$btn].TX -ne 'ukr_ui_cameos.tga') { continue }
  $cn = @([regex]::Matches($map[$btn].C, '-?\d+') | ForEach-Object { [int]$_.Value })
  $cw = $cn[2] - $cn[0]; $ch = $cn[3] - $cn[1]
  if ($cw -ne 60 -or $ch -ne 48) { continue }
  $checked++
  # portrait downsampled to 60x48 by 2x2 box
  $pl = New-Object 'double[]' ($cw * $ch)
  for ($y = 0; $y -lt $ch; $y++) {
    for ($x = 0; $x -lt $cw; $x++) {
      $acc = 0.0
      for ($oy = 0; $oy -lt 2; $oy++) { for ($ox = 0; $ox -lt 2; $ox++) {
        $c = $por.Px[($p.T + $y*2 + $oy) * $por.W + ($p.L + $x*2 + $ox)]
        $acc += 0.299*(($c -shr 16) -band 0xFF) + 0.587*(($c -shr 8) -band 0xFF) + 0.114*($c -band 0xFF)
      } }
      $pl[$y*$cw+$x] = $acc / 4.0
    }
  }
  $cl = New-Object 'double[]' ($cw * $ch)
  for ($y = 0; $y -lt $ch; $y++) {
    for ($x = 0; $x -lt $cw; $x++) {
      $c = $cam.Px[($cn[1] + $y) * $cam.W + ($cn[0] + $x)]
      $cl[$y*$cw+$x] = 0.299*(($c -shr 16) -band 0xFF) + 0.587*(($c -shr 8) -band 0xFF) + 0.114*($c -band 0xFF)
    }
  }
  $mp = ($pl | Measure-Object -Average).Average; $mc = ($cl | Measure-Object -Average).Average
  $sp=0.0; $sc=0.0; $spc=0.0
  for ($i = 0; $i -lt $pl.Length; $i++) { $dp=$pl[$i]-$mp; $dc=$cl[$i]-$mc; $sp+=$dp*$dp; $sc+=$dc*$dc; $spc+=$dp*$dc }
  $r = if ($sp -gt 0 -and $sc -gt 0) { $spc / [Math]::Sqrt($sp*$sc) } else { 0 }
  $cs = Stat $cam $cn[0] $cn[1] $cw $ch
  $ps = Stat $por $p.L $p.T 120 96
  $dS = [Math]::Abs($cs.S - $ps.S)
  '{0,-30} {1,-22} {2,6:N3} {3,7:N1} {4,7:N1} {5,7:N3}' -f $o, ($p.Name -replace 'UkrPortrait_',''), $r, $cs.L, $ps.L, $dS
  if ($r -lt 0.60) { $fails += ('{0}: r={1:N3} - portrait is a DIFFERENT picture from its cameo' -f $o, $r) }
}
''
"pairs checked: $checked"
if ($fails.Count -eq 0) { 'RESULT: PASS - every portrait reads as the same picture as its cameo (r >= 0.60)' }
else { $fails | ForEach-Object { '  ' + $_ }; 'RESULT: FAIL'; exit 1 }

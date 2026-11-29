# AD9-plate.ps1 - the definitive consistency table for all 37 SelectPortrait images.
# For each shipped portrait: sample the ART RECT only (not the canvas pad), and compute
#   - background plate (annulus) luminance  -> the "same set?" test
#   - mean luminance, colour count, edge density
# Numbers only. Nothing is written to an image.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$tex  = Join-Path $root 'mod\uk\Art\Textures'

function ReadTgaTop([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w  = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h  = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $div = [int]([int]$b[16] / 8)
  $top = [bool](([int]$b[17]) -band 0x20)
  $off = 18 + [int]$b[0]
  $rgb = New-Object byte[] ($w * $h * 3)
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    $srow = $off + $sy * $w * $div
    for ($x = 0; $x -lt $w; $x++) {
      $i = $srow + $x * $div; $d = ($y * $w + $x) * 3
      $rgb[$d]=$b[$i+2]; $rgb[$d+1]=$b[$i+1]; $rgb[$d+2]=$b[$i]
    }
  }
  return [pscustomobject]@{ W=$w; H=$h; RGB=$rgb }
}

# annulus = the outer 12% frame of the art rect: the "plate" the subject sits on.
function Plate($img,$x0,$y0,$cw,$ch) {
  $mx = [int]($cw*0.12); $my = [int]($ch*0.12)
  $sum=0.0;$n=0.0
  for($y=$y0;$y -lt ($y0+$ch);$y++){
    $isBandY = ($y -lt ($y0+$my)) -or ($y -ge ($y0+$ch-$my))
    for($x=$x0;$x -lt ($x0+$cw);$x++){
      $isBandX = ($x -lt ($x0+$mx)) -or ($x -ge ($x0+$cw-$mx))
      if (-not ($isBandY -or $isBandX)) { continue }
      $i=($y*$img.W+$x)*3
      $sum += 0.2126*[int]$img.RGB[$i] + 0.7152*[int]$img.RGB[$i+1] + 0.0722*[int]$img.RGB[$i+2]
      $n++
    }
  }
  return [Math]::Round($sum/$n,1)
}

function Stats($img,$x0,$y0,$cw,$ch) {
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $sL=0.0;$n=0.0;$sL2=0.0;$edge=0.0;$en=0.0
  for($y=$y0;$y -lt ($y0+$ch);$y++){
    for($x=$x0;$x -lt ($x0+$cw);$x++){
      $i=($y*$img.W+$x)*3
      $r=[int]$img.RGB[$i];$g=[int]$img.RGB[$i+1];$b=[int]$img.RGB[$i+2]
      [void]$set.Add(($r -shl 16) -bor ($g -shl 8) -bor $b)
      $L=0.2126*$r+0.7152*$g+0.0722*$b
      $sL+=$L;$sL2+=($L*$L);$n++
      if ($x+1 -lt ($x0+$cw)) {
        $j=$i+3
        $L2=0.2126*[int]$img.RGB[$j]+0.7152*[int]$img.RGB[$j+1]+0.0722*[int]$img.RGB[$j+2]
        $edge += [Math]::Abs($L-$L2); $en++
      }
    }
  }
  $mL=$sL/$n
  $sd=[Math]::Sqrt([Math]::Max(0.0,($sL2/$n)-($mL*$mL)))
  return [pscustomobject]@{ Colours=$set.Count; MeanL=[Math]::Round($mL,1); SD=[Math]::Round($sd,1); Edge=[Math]::Round($edge/$en,2) }
}

$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$c = Get-Content $ini
$s = ($c | Select-String -Pattern 'PORTRAITS-BEGIN').LineNumber
$e = ($c | Select-String -Pattern 'PORTRAITS-END').LineNumber
$cur='';$t='';$rows=@()
for ($i=$s; $i -lt $e; $i++){
  $l=$c[$i-1]
  if($l -match '^\s*MappedImage\s+(\S+)'){ $cur=$Matches[1] }
  elseif($l -match '^\s*Texture\s*=\s*(\S+)'){ $t=$Matches[1] }
  elseif($l -match '^\s*Coords\s*=\s*Left:(\d+)\s+Top:(\d+)\s+Right:(\d+)\s+Bottom:(\d+)'){
    $rows += [pscustomobject]@{Image=$cur;Texture=$t;L=[int]$Matches[1];T=[int]$Matches[2];R=[int]$Matches[3];B=[int]$Matches[4]}
  }
}

$imgs=@{}
$out=@()
foreach($r in $rows){
  if (-not $imgs.ContainsKey($r.Texture)) { $imgs[$r.Texture] = ReadTgaTop (Join-Path $tex $r.Texture) }
  $img=$imgs[$r.Texture]
  $cw=$r.R-$r.L; $ch=$r.B-$r.T
  $p = Plate $img $r.L $r.T $cw $ch
  $st = Stats $img $r.L $r.T $cw $ch
  $lang = if ($r.Texture -eq 'ukr_ui_portraits.tga') { 'STENCIL-SHEET' } else { 'GEN-RENDER' }
  $out += [pscustomobject]@{
    Image=$r.Image; Language=$lang; Plate=$p; MeanL=$st.MeanL; SD=$st.SD; Colours=$st.Colours; Edge=$st.Edge
  }
}

Write-Output '=== ALL 37 SelectPortrait IMAGES - measured on the ART RECT only ==='
$out | Sort-Object Language, Image | Format-Table -AutoSize | Out-String -Width 200 | Write-Output

Write-Output '=== POPULATION COMPARISON ==='
$st = $out | Where-Object { $_.Language -eq 'STENCIL-SHEET' }
$gn = $out | Where-Object { $_.Language -eq 'GEN-RENDER' }
Write-Output ("{0,-14} n={1,3}  plate mean={2,6} spread(range)={3,5}  meanL={4,5}  SD={5,5}  colours={6,6}  edge={7,5}" -f 'STENCIL', $st.Count,
  [Math]::Round(($st|Measure-Object Plate -Average).Average,1),
  [Math]::Round((($st|Measure-Object Plate -Maximum).Maximum - ($st|Measure-Object Plate -Minimum).Minimum),1),
  [Math]::Round(($st|Measure-Object MeanL -Average).Average,1),
  [Math]::Round(($st|Measure-Object SD -Average).Average,1),
  [Math]::Round(($st|Measure-Object Colours -Average).Average,0),
  [Math]::Round(($st|Measure-Object Edge -Average).Average,2))
Write-Output ("{0,-14} n={1,3}  plate mean={2,6} spread(range)={3,5}  meanL={4,5}  SD={5,5}  colours={6,6}  edge={7,5}" -f 'GEN-RENDER', $gn.Count,
  [Math]::Round(($gn|Measure-Object Plate -Average).Average,1),
  [Math]::Round((($gn|Measure-Object Plate -Maximum).Maximum - ($gn|Measure-Object Plate -Minimum).Minimum),1),
  [Math]::Round(($gn|Measure-Object MeanL -Average).Average,1),
  [Math]::Round(($gn|Measure-Object SD -Average).Average,1),
  [Math]::Round(($gn|Measure-Object Colours -Average).Average,0),
  [Math]::Round(($gn|Measure-Object Edge -Average).Average,2))

Write-Output ''
Write-Output '=== CONSISTENCY VERDICT: how many portraits are "off-set" (plate outside 25..45)? ==='
$off = $out | Where-Object { $_.Plate -lt 25 -or $_.Plate -gt 45 }
if ($off) { $off | Format-Table -AutoSize | Out-String -Width 160 | Write-Output } else { Write-Output '  none' }
Write-Output ("  off-set: {0} of {1}" -f $off.Count, $out.Count)

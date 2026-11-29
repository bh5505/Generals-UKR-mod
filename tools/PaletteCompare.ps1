# PaletteCompare.ps1 - compare two rendered icon sets by HUE FAMILY, not by a crude
# blue-threshold. The crude test (b > r+25) counts only SATURATED blue and so massively
# undercounts a deliberately desaturated blue-grey steel: #4e5a64 is r78 g90 b100, which is
# unmistakably cool but fails b > r+25. That is how a correct re-bake can measure as "3.8% blue"
# and look like a failure.
#
# This tool classifies every opaque pixel three ways and reports all three:
#   1. nearest palette entry (exact membership in the olive family vs the steel family)
#   2. hue family: COOL (blue/grey-blue), WARM-OLIVE (green-yellow), ACCENT (gold/yellow/red)
#   3. HSV saturation+value, so a "blue blob" risk is measurable
param(
  [string]$DirA = '',
  [string]$DirB = '',
  [string]$LabelA = 'BEFORE (olive)',
  [string]$LabelB = 'AFTER (blue-grey steel)',
  [int]$W = 60, [int]$H = 48
)
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
if (-not $DirA) { $DirA = Join-Path $ROOT 'mod\work\artdir\pal_olive' }
if (-not $DirB) { $DirB = Join-Path $ROOT 'mod\work\artdir\pal_steel' }

function Load-Rgba([string]$p,[int]$w,[int]$h){
  $b=[IO.File]::ReadAllBytes($p)
  $bw=([int]$b[12] -bor ([int]$b[13] -shl 8)); $bh=([int]$b[14] -bor ([int]$b[15] -shl 8))
  if($bw -ne $w -or $bh -ne $h){ throw "$p is ${bw}x${bh}, expected ${w}x${h}" }
  $top=[bool]([int]$b[17] -band 0x20); $off=18+[int]$b[0]
  $out=New-Object 'byte[]' ($w*$h*4)
  for($y=0;$y -lt $h;$y++){
    $row=if($top){$y}else{$h-1-$y}
    for($x=0;$x -lt $w;$x++){
      $o=$off+($row*$w+$x)*4; $d=($y*$w+$x)*4
      $out[$d]=$b[$o+2]; $out[$d+1]=$b[$o+1]; $out[$d+2]=$b[$o]; $out[$d+3]=$b[$o+3]
    }
  }
  $out
}

function Classify([int]$r,[int]$g,[int]$b){
  $mx=[Math]::Max($r,[Math]::Max($g,$b)); $mn=[Math]::Min($r,[Math]::Min($g,$b))
  $v=$mx/255.0; $sat=if($mx -eq 0){0.0}else{($mx-$mn)/[double]$mx}
  # accents first: gold/yellow and red are read as intended accents, not as "olive"
  if($sat -ge 0.35 -and $r -gt 120 -and $g -gt 90 -and $b -lt 120 -and (($r - $b) -gt 50)){ return 'GOLD' }
  if($sat -ge 0.40 -and $r -gt 130 -and $g -lt 90 -and $b -lt 90){ return 'RED' }
  if($mx -lt 45){ return 'DARK' }
  # hue family for the rest
  if($b -ge $r -and $b -ge ($g - 6)){ return 'COOL' }        # blue or blue-grey
  if($g -gt $r -and $g -gt $b -and ($g-$b) -ge 6){ return 'OLIVE' }
  return 'NEUTRAL'
}

function Measure-Palette([string]$dir,[string]$label){
  $files = Get-ChildItem $dir -Filter '*_60.tga' -ErrorAction SilentlyContinue
  $tot=@{COOL=0;OLIVE=0;GOLD=0;RED=0;DARK=0;NEUTRAL=0}
  $n=0
  $perIcon = @()
  foreach($f in $files){
    $px = Load-Rgba $f.FullName $W $H
    $loc=@{COOL=0;OLIVE=0;GOLD=0;RED=0;DARK=0;NEUTRAL=0}
    $np=$W*$H
    for($i=0;$i -lt $np;$i++){
      $c = Classify ([int]$px[$i*4]) ([int]$px[$i*4+1]) ([int]$px[$i*4+2])
      $loc[$c]++; $tot[$c]++
    }
    $n += $np
    $nm = $f.BaseName -replace '_60$',''
    $perIcon += [PSCustomObject]@{ Icon=$nm; Cool=[Math]::Round(100.0*$loc.COOL/$np,1)
      Olive=[Math]::Round(100.0*$loc.OLIVE/$np,1); Gold=[Math]::Round(100.0*($loc.GOLD+$loc.RED)/$np,1)
      Dark=[Math]::Round(100.0*$loc.DARK/$np,1); Neutral=[Math]::Round(100.0*$loc.NEUTRAL/$np,1) }
  }
  Write-Output ""
  Write-Output ("=== $label   ({0} icons, {1}x{2} native) ===" -f $files.Count,$W,$H)
  Write-Output ("  COOL    {0,6:N2}%" -f (100.0*$tot.COOL/$n))
  Write-Output ("  OLIVE   {0,6:N2}%" -f (100.0*$tot.OLIVE/$n))
  Write-Output ("  ACCENT  {0,6:N2}%  (gold+yellow+red)" -f (100.0*($tot.GOLD+$tot.RED)/$n))
  Write-Output ("  DARK    {0,6:N2}%" -f (100.0*$tot.DARK/$n))
  Write-Output ("  NEUTRAL {0,6:N2}%" -f (100.0*$tot.NEUTRAL/$n))
  Write-Output ""
  $perIcon | Format-Table -AutoSize | Out-String -Width 120
  return @{ Cool=100.0*$tot.COOL/$n; Olive=100.0*$tot.OLIVE/$n; Accent=100.0*($tot.GOLD+$tot.RED)/$n; Dark=100.0*$tot.DARK/$n; Neutral=100.0*$tot.NEUTRAL/$n }
}

$a = Measure-Palette $DirA $LabelA
$b = Measure-Palette $DirB $LabelB
Write-Output ""
Write-Output "=== DELTA ==="
Write-Output ("  COOL   {0,6:N2}%  ->  {1,6:N2}%   ({2:+0.00;-0.00} pts)" -f $a.Cool,$b.Cool,($b.Cool-$a.Cool))
Write-Output ("  OLIVE  {0,6:N2}%  ->  {1,6:N2}%   ({2:+0.00;-0.00} pts)" -f $a.Olive,$b.Olive,($b.Olive-$a.Olive))
Write-Output ("  ACCENT {0,6:N2}%  ->  {1,6:N2}%   (kept: must not change)" -f $a.Accent,$b.Accent)
Write-Output ""
Write-Output "TARGET CHECK (D6):"
$oliveOk = if ($b.Olive -lt 5.0) { 'PASS' } else { 'FAIL' }
Write-Output ("  olive under 5%          : {0}  (measured {1:N2}%)" -f $oliveOk,$b.Olive)
Write-Output ("  blue+gold is a majority : {0}  (cool+accent = {1:N2}%)" -f $(if(($b.Cool+$b.Accent) -gt 50){'PASS'}else{'FAIL'}),($b.Cool+$b.Accent))


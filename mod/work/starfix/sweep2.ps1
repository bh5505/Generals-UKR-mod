$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
$TEXDIR = Join-Path $ROOT 'mod\uk\Art\Textures'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

# PowerShell vars are case-insensitive: $ROOT/$TEXDIR here, never $w/$W.

function GoldMask($img) {
  $IW=$img.W; $IH=$img.H; $px=$img.Px
  $m = New-Object 'bool[]' ($IW*$IH)
  for ($i=0;$i -lt $px.Length;$i++){
    $p=$px[$i]; $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
    if (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) { $m[$i]=$true }
  }
  return $m
}
function Components($m, $IW, $IH, $minPx) {
  $lab = New-Object 'int[]' ($IW*$IH); $n=0; $out=@()
  for ($s=0;$s -lt $m.Length;$s++){
    if (-not $m[$s] -or $lab[$s] -ne 0){continue}
    $n++; $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=$n
    $c=0;$x0=$IW;$x1=-1;$y0=$IH;$y1=-1
    while($q.Count -gt 0){
      $i=$q.Dequeue(); $c++; $y=[int][math]::Floor($i/$IW); $x=$i-$y*$IW
      if($x -lt $x0){$x0=$x}; if($x -gt $x1){$x1=$x}; if($y -lt $y0){$y0=$y}; if($y -gt $y1){$y1=$y}
      if($x -gt 0   -and $m[$i-1]   -and $lab[$i-1] -eq 0){$lab[$i-1]=$n; $q.Enqueue($i-1)}
      if($x -lt $IW-1 -and $m[$i+1]  -and $lab[$i+1] -eq 0){$lab[$i+1]=$n; $q.Enqueue($i+1)}
      if($y -gt 0   -and $m[$i-$IW] -and $lab[$i-$IW] -eq 0){$lab[$i-$IW]=$n; $q.Enqueue($i-$IW)}
      if($y -lt $IH-1 -and $m[$i+$IW] -and $lab[$i+$IW] -eq 0){$lab[$i+$IW]=$n; $q.Enqueue($i+$IW)}
    }
    if ($c -ge $minPx) {
      $out += [PSCustomObject]@{Id=$n;Px=$c;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1;RW=($x1-$x0+1);RH=($y1-$y0+1)}
    }
  }
  return @{ Lab=$lab; Comps=$out }
}

# normalise a component's mask to N x N (area-average), returns double[] covering the full bbox
function Normalise($m, $IW, $comp, [int]$N) {
  $o = New-Object 'double[]' ($N*$N)
  for ($oy=0; $oy -lt $N; $oy++) {
    $y0 = $comp.Y0 + [int][math]::Floor($oy * $comp.RH / [double]$N)
    $y1 = $comp.Y0 + [int][math]::Ceiling(($oy+1) * $comp.RH / [double]$N)
    if ($y1 -le $y0) { $y1 = $y0+1 }
    for ($ox=0; $ox -lt $N; $ox++) {
      $x0 = $comp.X0 + [int][math]::Floor($ox * $comp.RW / [double]$N)
      $x1 = $comp.X0 + [int][math]::Ceiling(($ox+1) * $comp.RW / [double]$N)
      if ($x1 -le $x0) { $x1 = $x0+1 }
      $s=0; $t=0
      for ($yy=$y0; $yy -lt $y1; $yy++) { for ($xx=$x0; $xx -lt $x1; $xx++) { $t++; if ($m[$yy*$IW+$xx]) { $s++ } } }
      $o[$oy*$N+$ox] = if ($t -gt 0) { $s / [double]$t } else { 0 }
    }
  }
  return $o
}
function Corr($a, $b) {
  $n = $a.Count
  $ma=0.0; $mb=0.0
  for ($i=0;$i -lt $n;$i++){ $ma+=$a[$i]; $mb+=$b[$i] }
  $ma/=$n; $mb/=$n
  $num=0.0; $da=0.0; $db=0.0
  for ($i=0;$i -lt $n;$i++){
    $x=$a[$i]-$ma; $y=$b[$i]-$mb
    $num += $x*$y; $da += $x*$x; $db += $y*$y
  }
  if ($da -le 0 -or $db -le 0) { return 0.0 }
  return $num / [math]::Sqrt($da*$db)
}

$N = 40

# ---------------- build reference templates ----------------
# STAR: the confirmed device in ukr_cb_logo (component wholly inside the ring)
$logo = ReadTga (Join-Path $TEXDIR 'ukr_cb_logo.tga')
$lm = GoldMask $logo
$lgr = Components $lm $logo.W $logo.H 1
$starComp = $lgr.Comps | Where-Object { $_.RW -lt 80 -and $_.RH -lt 80 -and $_.Px -gt 200 } | Sort-Object Px -Descending | Select-Object -First 1
$starT = Normalise $lm $logo.W $starComp $N
Write-Output ("STAR template from ukr_cb_logo comp bbox {0}x{1} at ({2},{3}) {4}px" -f $starComp.RW,$starComp.RH,$starComp.X0,$starComp.Y0,$starComp.Px)

# TRYZUB: ukr_faction_emblem (user-verified correct)
$fem = ReadTga (Join-Path $TEXDIR 'ukr_faction_emblem.tga')
$fm = GoldMask $fem
$fgr = Components $fm $fem.W $fem.H 1
$triComp = $fgr.Comps | Sort-Object Px -Descending | Select-Object -First 1
$triT = Normalise $fm $fem.W $triComp $N
Write-Output ("TRYZUB template from ukr_faction_emblem comp bbox {0}x{1} {2}px" -f $triComp.RW,$triComp.RH,$triComp.Px)

$selfStar = Corr $starT $starT
$starVsTri = Corr $starT $triT
Write-Output ("sanity: starVsTryzub correlation = {0:N3}  (must be low, proves the test discriminates)" -f $starVsTri)
Write-Output ""

# ---------------- classify every referenced texture ----------------
$ini = Join-Path $ROOT 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$texs = Select-String -Path $ini -Pattern 'Texture\s*=\s*(\S+)' | ForEach-Object { $_.Matches[0].Groups[1].Value } | Sort-Object -Unique
$onDisk = @{}; Get-ChildItem $TEXDIR -File | ForEach-Object { $onDisk[$_.Name.ToLower()] = $_.FullName }

$rows = @()
foreach ($t in $texs) {
  $key = $t.ToLower()
  if (-not $onDisk.ContainsKey($key)) { continue }
  $img = ReadTga $onDisk[$key]
  $m = GoldMask $img
  $gr = Components $m $img.W $img.H 150     # ignore tiny specks
  $bestStar = 0.0; $bestTri = 0.0; $bestS = $null; $bestT2 = $null
  foreach ($cc in $gr.Comps) {
    if ($cc.RW -lt 12 -or $cc.RH -lt 12) { continue }
    $fill = $cc.Px / [double]($cc.RW * $cc.RH)
    if ($fill -lt 0.18) { continue }
    $v = Normalise $m $img.W $cc $N
    $cs = Corr $v $starT
    $ct = Corr $v $triT
    if ($cs -gt $bestStar) { $bestStar = $cs; $bestS = $cc }
    if ($ct -gt $bestTri) { $bestTri = $ct; $bestT2 = $cc }
  }
  $verdict = 'clean'
  if ($bestStar -ge 0.72 -and $bestStar -gt ($bestTri + 0.05)) { $verdict = 'STAR' }
  elseif ($bestStar -ge 0.55 -and $bestStar -gt ($bestTri + 0.05)) { $verdict = 'star?' }
  $rows += [PSCustomObject]@{
    Tex=$t; Size="$($img.W)x$($img.H)";
    StarCorr=[math]::Round($bestStar,3); TriCorr=[math]::Round($bestTri,3);
    StarBbox= if($bestS){"$($bestS.RW)x$($bestS.RH)"}else{'-'};
    Verdict=$verdict
  }
}

$rows | Sort-Object -Property @{Expression='StarCorr';Descending=$true} | Format-Table -AutoSize | Out-String -Width 200
$rows | Export-Csv (Join-Path $ROOT 'mod\work\starfix\template-sweep.csv') -NoTypeInformation
Write-Output "`n=== VERDICTS ==="
$rows | Group-Object Verdict | ForEach-Object { "{0,-8} {1}" -f $_.Name, $_.Count }
Write-Output "`n=== STAR / star? FILES ==="
$rows | Where-Object { $_.Verdict -ne 'clean' } | ForEach-Object { "  {0,-32} {1}  starCorr={2} triCorr={3} bbox={4}" -f $_.Tex,$_.Verdict,$_.StarCorr,$_.TriCorr,$_.StarBbox }

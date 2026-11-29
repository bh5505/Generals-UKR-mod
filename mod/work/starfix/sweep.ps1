$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
$TEXDIR = Join-Path $ROOT 'mod\uk\Art\Textures'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

# NOTE: PowerShell variable names are CASE-INSENSITIVE. Never use $w for a root and
# $W for a width in the same script - they collide (this bit once in this very sweep).

$ini = Join-Path $ROOT 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$texs = Select-String -Path $ini -Pattern 'Texture\s*=\s*(\S+)' |
        ForEach-Object { $_.Matches[0].Groups[1].Value } | Sort-Object -Unique

# case-insensitive on-disk index
$onDisk = @{}
Get-ChildItem $TEXDIR -File | ForEach-Object { $onDisk[$_.Name.ToLower()] = $_.FullName }

function GoldMask($img) {
  $IW=$img.W; $IH=$img.H; $px=$img.Px
  $m = New-Object 'bool[]' ($IW*$IH)
  for ($i=0;$i -lt $px.Length;$i++){
    $p=$px[$i]; $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
    if (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) { $m[$i]=$true }
  }
  return $m
}
function Components($m, $IW, $IH) {
  $lab = New-Object 'int[]' ($IW*$IH); $n=0; $out=@()
  for ($s=0;$s -lt $m.Length;$s++){
    if (-not $m[$s] -or $lab[$s] -ne 0){continue}
    $n++; $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=$n
    $c=0;$x0=$IW;$x1=-1;$y0=$IH;$y1=-1;$sx=0.0;$sy=0.0
    while($q.Count -gt 0){
      $i=$q.Dequeue(); $c++; $y=[int][math]::Floor($i/$IW); $x=$i-$y*$IW
      $sx+=$x;$sy+=$y
      if($x -lt $x0){$x0=$x}; if($x -gt $x1){$x1=$x}; if($y -lt $y0){$y0=$y}; if($y -gt $y1){$y1=$y}
      if($x -gt 0   -and $m[$i-1]  -and $lab[$i-1] -eq 0){$lab[$i-1]=$n; $q.Enqueue($i-1)}
      if($x -lt $IW-1 -and $m[$i+1]  -and $lab[$i+1] -eq 0){$lab[$i+1]=$n; $q.Enqueue($i+1)}
      if($y -gt 0   -and $m[$i-$IW] -and $lab[$i-$IW] -eq 0){$lab[$i-$IW]=$n; $q.Enqueue($i-$IW)}
      if($y -lt $IH-1 -and $m[$i+$IW] -and $lab[$i+$IW] -eq 0){$lab[$i+$IW]=$n; $q.Enqueue($i+$IW)}
    }
    $out += [PSCustomObject]@{Id=$n;Px=$c;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1;CX=($sx/$c);CY=($sy/$c);RW=($x1-$x0+1);RH=($y1-$y0+1)}
  }
  return @{ Lab=$lab; Comps=$out }
}

$rows = @()
foreach ($t in $texs) {
  $key = $t.ToLower()
  if (-not $onDisk.ContainsKey($key)) {
    $rows += [PSCustomObject]@{Tex=$t;Size='';Gold=0;Comps=0;Bbox='';Ratio=0;Peaks=0;Verdict='MISSING-FILE'}
    continue
  }
  $img = ReadTga $onDisk[$key]
  $IW=$img.W; $IH=$img.H
  $m = GoldMask $img
  $gr = Components $m $IW $IH
  $goldpx = 0; foreach($cc in $gr.Comps){ $goldpx += $cc.Px }

  $best = $null; $bestScore = -1
  foreach ($cc in $gr.Comps) {
    if ($cc.Px -lt 40) { continue }
    $fill = $cc.Px / [double]($cc.RW * $cc.RH)
    if ($fill -lt 0.25) { continue }
    if ($cc.RW -lt 10 -or $cc.RH -lt 10) { continue }
    if ($cc.Px -gt $bestScore) { $bestScore = $cc.Px; $best = $cc }
  }

  $verdict = 'no-device'; $ratio = 0.0; $bbox = '-'; $peaks = 0
  if ($best) {
    $cx=$best.CX; $cy=$best.CY
    $rmax = [math]::Ceiling([math]::Max($best.RW,$best.RH)) + 2
    $radii = @()
    for ($deg=0; $deg -lt 360; $deg += 3) {
      $rad = $deg*[math]::PI/180.0
      $hit = 0
      for ($r = $rmax; $r -ge 1; $r--) {
        $x=[int][math]::Round($cx + $r*[math]::Sin($rad)); $y=[int][math]::Round($cy - $r*[math]::Cos($rad))
        if ($x -ge 0 -and $x -lt $IW -and $y -ge 0 -and $y -lt $IH -and $gr.Lab[$y*$IW+$x] -eq $best.Id) { $hit = $r; break }
      }
      $radii += $hit
    }
    $mx = ($radii | Measure-Object -Maximum).Maximum
    $mn = ($radii | Measure-Object -Minimum).Minimum
    if ($mn -gt 0) { $ratio = [math]::Round($mx/$mn,2) }
    $cnt = $radii.Count
    for ($i=0; $i -lt $cnt; $i++) {
      $pm = $radii[($i-1+$cnt)%$cnt]; $cm = $radii[$i]; $nm = $radii[($i+1)%$cnt]
      if ($cm -ge $pm -and $cm -gt $nm -and $cm -gt ($mn + 0.5*($mx-$mn))) { $peaks++ }
    }
    $bbox = "$($best.RW)x$($best.RH)"
    if ($peaks -ge 4 -and $peaks -le 6 -and $ratio -ge 1.5) { $verdict = "STAR-$peaks" }
    elseif ($peaks -eq 3) { $verdict = 'triad(3)' }
    else { $verdict = "other(p$peaks,r$ratio)" }
  }
  $rows += [PSCustomObject]@{Tex=$t;Size="${IW}x${IH}";Gold=$goldpx;Comps=$gr.Comps.Count;Bbox=$bbox;Ratio=$ratio;Peaks=$peaks;Verdict=$verdict}
}

$rows | Format-Table -AutoSize | Out-String -Width 200
$rows | Export-Csv (Join-Path $ROOT 'mod\work\starfix\sweep.csv') -NoTypeInformation
Write-Output "`n=== SUMMARY ==="
$rows | Group-Object Verdict | Sort-Object Count -Descending | ForEach-Object { "{0,-18} {1}" -f $_.Name, $_.Count }

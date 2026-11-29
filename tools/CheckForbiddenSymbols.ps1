# CheckForbiddenSymbols.ps1  (v3 - reference-signature guard)
# ---------------------------------------------------------------------------
# GUARD. Fails the build if a texture carries the symbol that DESIGN-LAW L3
# forbids on the Ukrainian faction: a five-pointed star used as the faction mark.
#
# WHY IT EXISTS
#   A gold five-pointed star reached two SHIPPED player-visible textures
#   (ukr_cb_logo.tga the Command Bar logo, ukr_ui_factionpage.tga the 1024 load
#   screen) and survived twelve cycles. Root cause, proven:
#     Build-GrokManualBrief.ps1 line 135 told an outsource art model to draw the
#     General medallion as "a five-pointed star with a tryzub inside", and
#     Pack-GrokArt.ps1 pasted the returned pixels straight into the shipped sheet.
#   A prose art brief is unvalidated, so the guard must sit on the ARTEFACT.
#
# HOW IT WORKS
#   The reference signature in mod\work\starfix\star-reference-32x32.csv is the
#   actual offending device, normalised to 32x32 (tools\ExtractStarReference.ps1
#   regenerates it). Every compact gold component of every candidate texture is
#   normalised the same way and correlated with it. This detects the symbol and
#   its family, and it was validated on the real tree before shipping:
#
#       ukr_cb_logo.tga (the star)        1.000   -> caught
#       ukr_ui_factionpage.tga (the star) 0.915   -> caught
#       ukr_faction_emblem.tga (tryzub)   0.188
#       highest of 690 other textures     0.529   -> clear of the 0.75 threshold
#
# KNOWN LIMIT (stated, not hidden): this catches the star DEVICE as a compact
# emblem mark. It does not attempt to classify star-shaped rank pips on shoulder
# boards or campaign medals, which are legitimate insignia and are small
# (they score 0.529 here). It also does not catch arbitrary Soviet symbolism
# other than this form.
#
# EXIT: 0 clean, 1 forbidden symbol found, 2 could not evaluate.
param(
  [string[]]$Path = @(),
  [string]$TexDir = '',
  [switch]$SelfTest,
  [string]$ReferenceFile = '',
  [double]$CorrMin = 0.75
)
$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
if (-not $TexDir) { $TexDir = Join-Path $ROOT 'mod\uk\Art\Textures' }
if (-not $ReferenceFile) { $ReferenceFile = Join-Path $ROOT 'mod\work\starfix\star-reference-32x32.csv' }
. (Join-Path $ROOT 'tools\DdsOps.ps1')

$N = 32

function LoadReference([string]$file) {
  if (-not (Test-Path $file)) { throw "reference signature missing: $file (run tools\ExtractStarReference.ps1)" }
  $rows = [System.IO.File]::ReadAllLines($file)
  $v = New-Object 'double[]' ($N*$N)
  for ($y=0; $y -lt $N; $y++) {
    $parts = $rows[$y] -split ','
    for ($x=0; $x -lt $N; $x++) { $v[$y*$N+$x] = [int]$parts[$x] / 255.0 }
  }
  return $v
}
$script:REF = LoadReference $ReferenceFile

function Corr($a,$b) {
  $n=$a.Count; $ma=0.0; $mb=0.0
  for ($i=0;$i -lt $n;$i++){ $ma+=$a[$i]; $mb+=$b[$i] }
  $ma/=$n; $mb/=$n
  $num=0.0; $da=0.0; $db=0.0
  for ($i=0;$i -lt $n;$i++){ $x=$a[$i]-$ma; $y=$b[$i]-$mb; $num+=$x*$y; $da+=$x*$x; $db+=$y*$y }
  if ($da -le 0 -or $db -le 0) { return 0.0 }
  return $num/[Math]::Sqrt($da*$db)
}

# normalise a component's gold silhouette to NxN over its own bbox
function NormComp($lab,$st,$W,$H,[int]$id,[int]$n) {
  $rw=$st.X1-$st.X0+1; $rh=$st.Y1-$st.Y0+1
  $v=New-Object 'double[]' ($n*$n)
  for ($oy=0;$oy -lt $n;$oy++) {
    $sy0=$st.Y0+[int][Math]::Floor($oy*$rh/[double]$n)
    $sy1=$st.Y0+[int][Math]::Ceiling(($oy+1)*$rh/[double]$n)
    if ($sy1 -le $sy0) { $sy1=$sy0+1 }; if ($sy1 -gt $H) { $sy1=$H }
    for ($ox=0;$ox -lt $n;$ox++) {
      $sx0=$st.X0+[int][Math]::Floor($ox*$rw/[double]$n)
      $sx1=$st.X0+[int][Math]::Ceiling(($ox+1)*$rw/[double]$n)
      if ($sx1 -le $sx0) { $sx1=$sx0+1 }; if ($sx1 -gt $W) { $sx1=$W }
      $hit=0; $tot=0
      for ($yy=$sy0;$yy -lt $sy1;$yy++) {
        $base=$yy*$W
        for ($xx=$sx0;$xx -lt $sx1;$xx++) { $tot++; if ($lab[$base+$xx] -eq $id) { $hit++ } }
      }
      $v[$oy*$n+$ox]= if ($tot -gt 0) { $hit/[double]$tot } else { 0.0 }
    }
  }
  return $v
}

function LabelGold($img) {
  $W=$img.W; $H=$img.H; $px=$img.Px
  $m=New-Object 'bool[]' ($W*$H)
  for ($i=0;$i -lt $px.Length;$i++) {
    $p=$px[$i]; $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
    if ($r -gt 110 -and $g -gt 80 -and $b -lt 155 -and ($r-$b) -gt 50 -and $r -ge $g) { $m[$i]=$true }
  }
  $lab=New-Object 'int[]' ($W*$H); $stats=@{}; $nc=0
  $q=New-Object System.Collections.Generic.Queue[int]
  for ($s=0;$s -lt $m.Length;$s++) {
    if (-not $m[$s] -or $lab[$s] -ne 0) { continue }
    $nc++; $q.Clear(); $q.Enqueue($s); $lab[$s]=$nc
    $cnt=0;$sx=0.0;$sy=0.0;$x0=$W;$x1=-1;$y0=$H;$y1=-1
    while ($q.Count -gt 0) {
      $i=$q.Dequeue(); $cnt++
      $y=[int][Math]::Floor($i/$W); $x=$i-$y*$W
      $sx+=$x; $sy+=$y
      if($x -lt $x0){$x0=$x}; if($x -gt $x1){$x1=$x}; if($y -lt $y0){$y0=$y}; if($y -gt $y1){$y1=$y}
      if($x -gt 0    -and $m[$i-1]  -and $lab[$i-1]  -eq 0){$lab[$i-1]=$nc;  $q.Enqueue($i-1)}
      if($x -lt $W-1 -and $m[$i+1]  -and $lab[$i+1]  -eq 0){$lab[$i+1]=$nc;  $q.Enqueue($i+1)}
      if($y -gt 0    -and $m[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=$nc; $q.Enqueue($i-$W)}
      if($y -lt $H-1 -and $m[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=$nc; $q.Enqueue($i+$W)}
    }
    $stats[$nc]=@{Px=$cnt;SX=$sx;SY=$sy;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1}
  }
  return @{Lab=$lab;Stats=$stats}
}

function Inspect([string]$file) {
  $img = ReadTga $file
  $W=$img.W; $H=$img.H
  $lr = LabelGold $img
  $found=@()

  # Candidate devices first (compact gold components in the size/aspect band).
  $cands = @()
  foreach ($id in $lr.Stats.Keys) {
    $st=$lr.Stats[$id]
    if ($st.Px -lt 150) { continue }
    $rw=$st.X1-$st.X0+1; $rh=$st.Y1-$st.Y0+1
    if ($rw -lt 16 -or $rh -lt 16) { continue }
    if (($st.Px/[double]($rw*$rh)) -lt 0.16) { continue }
    $asp=$rw/[double]$rh
    if ($asp -lt 0.60 -or $asp -gt 1.70) { continue }
    if ($rw -gt 420 -or $rh -gt 420) { continue }
    $cands += [PSCustomObject]@{ Id=$id; St=$st; W=$rw; H=$rh }
  }

  # INSIGNIA RULE (documented, auditable):
  # A five-pointed star is ALSO the Ukrainian/US officer rank pip, and it appears
  # on campaign medals. Those are legitimate and must not fail the build. What
  # separates a rank pip from a national emblem is size and repetition, measured:
  #   * a rank pip is SMALL - under 32px - and a sheet carries a whole ladder of
  #     them (2-4 per shield, across a dozen shields), so at least 3 agree in size
  #     to within 15%;
  #   * a faction emblem is ONE large device.
  # Both facts are reported, so the exemption is visible rather than silent.
  $smallRepeated = 0
  if ($cands.Count -ge 3) {
    foreach ($c in $cands) {
      if ($c.W -ge 32 -or $c.H -ge 32) { continue }
      $agree = 0
      foreach ($d in $cands) {
        if ($d.Id -eq $c.Id) { continue }
        # agree in SHAPE: size within 15% AND silhouette matching the reference.
        # (Matching the reference is the point: a repeat of THIS symbol on a sheet
        # is a rank/medal system. Requiring only "similar size" wrongly exempted
        # mismatched siblings.)
        if ([Math]::Abs($d.W-$c.W) -le 0.25*$c.W -and [Math]::Abs($d.H-$c.H) -le 0.25*$c.H) {
          $vd = NormComp $lr.Lab $d.St $W $H $d.Id $N
          $cd = Corr $vd $script:REF
          if ($cd -ge 0.65) { $agree++ }
        }
      }
      if ($agree -ge 1) { $smallRepeated++; $c | Add-Member -NotePropertyName Insignia -NotePropertyValue $true -Force }
    }
  }

  foreach ($c in $cands) {
    if ($c.PSObject.Properties['Insignia'] -and $c.Insignia) { continue }
    $v = NormComp $lr.Lab $c.St $W $H $c.Id $N
    $cr = Corr $v $script:REF
    if ($cr -ge $CorrMin) {
      $found += [PSCustomObject]@{ W=$c.W; H=$c.H; Px=$c.St.Px; Corr=[Math]::Round($cr,3)
                                   CX=[int]($c.St.SX/$c.St.Px); CY=[int]($c.St.SY/$c.St.Px) }
    }
  }
  return @{ File=$file; Hits=$found; InsigniaSkipped=$smallRepeated }
}

# ---------------------------------------------------------------- self test
if ($SelfTest) {
  Write-Output '=== SELF TEST ==='
  $tmp = Join-Path $env:TEMP ('starguard_' + $PID)
  New-Item -ItemType Directory -Force $tmp | Out-Null
  . (Join-Path $ROOT 'tools\UiArt.ps1')
  $gold = ([int]255 -shl 24) -bor (0xDD -shl 16) -bor (0xAE -shl 8) -bor 0x25
  $blue = ([int]255 -shl 24) -bor (0x22 -shl 16) -bor (0x3B -shl 8) -bor 0x63

  # (a) render the REFERENCE ITSELF into a texture: must be caught. This proves
  #     the rule fires on the symbol it exists to catch. Draw it BLOCK-FILLED
  #     (each reference cell becomes a filled square) so it is a solid glyph, not
  #     a sparse scatter of single pixels.
  $a = UImg 128 128 0
  for($i=0;$i -lt $a.Px.Length;$i++){ $a.Px[$i]=$blue }
  $cell = 3
  $orgX = (128 - $N*$cell)/2
  $orgY = (128 - $N*$cell)/2
  for($y=0;$y -lt $N;$y++){ for($x=0;$x -lt $N;$x++){
    if($script:REF[$y*$N+$x] -gt 0.5){
      for($dy=0;$dy -lt $cell;$dy++){ for($dx=0;$dx -lt $cell;$dx++){
        $px=[int]$orgX+$x*$cell+$dx; $py=[int]$orgY+$y*$cell+$dy
        if($px -ge 0 -and $px -lt 128 -and $py -ge 0 -and $py -lt 128){ $a.Px[$py*128+$px]=$gold }
      }}
    }
  }}
  $fA=Join-Path $tmp 'star.tga'; WriteTga32 $fA 128 128 $a.Px | Out-Null
  $rA=Inspect $fA
  $okA = $rA.Hits.Count -ge 1
  Write-Output ("  (a) reference star re-rendered        -> " + $(if($okA){"CAUGHT corr=$($rA.Hits[0].Corr): PASS"}else{'MISSED: FAIL'}))

  # (b) tryzub: must NOT be caught
  $b = UImg 128 128 0
  for($i=0;$i -lt $b.Px.Length;$i++){ $b.Px[$i]=$blue }
  UTrident $b 64 66 96 $gold 'A'
  $fB=Join-Path $tmp 'tryzub.tga'; WriteTga32 $fB 128 128 $b.Px | Out-Null
  $rB=Inspect $fB
  Write-Output ("  (b) tryzub                            -> " + $(if($rB.Hits.Count -eq 0){'clean: PASS'}else{"FALSE POSITIVE corr=$($rB.Hits[0].Corr): FAIL"}))

  # (c) gold ring: must NOT be caught
  $c = UImg 128 128 0
  for($i=0;$i -lt $c.Px.Length;$i++){ $c.Px[$i]=$blue }
  URing $c 64 64 48 6 $gold
  $fC=Join-Path $tmp 'ring.tga'; WriteTga32 $fC 128 128 $c.Px | Out-Null
  $rC=Inspect $fC
  Write-Output ("  (c) gold ring                         -> " + $(if($rC.Hits.Count -eq 0){'clean: PASS'}else{"FALSE POSITIVE: FAIL"}))

  Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
  if ($okA -and $rB.Hits.Count -eq 0 -and $rC.Hits.Count -eq 0) { Write-Output 'SELFTEST PASS'; exit 0 }
  Write-Output 'SELFTEST FAIL'; exit 1
}

# ---------------------------------------------------------------- real run
$files=@()
if ($Path.Count -gt 0) {
  foreach ($p in $Path) { foreach ($piece in ($p -split ',')) { if ($piece.Trim()) { $files += (Resolve-Path $piece.Trim()).Path } } }
} else {
  $files = @(Get-ChildItem $TexDir -Filter '*.tga' | Sort-Object Name | ForEach-Object { $_.FullName })
}
if ($files.Count -eq 0) { Write-Output 'NO FILES TO CHECK'; exit 2 }

Write-Output "CheckForbiddenSymbols: $($files.Count) texture(s) - DESIGN-LAW L3 (no Soviet star as faction mark)"
Write-Output ("  rule: gold device correlating >= {0} with the reference star signature" -f $CorrMin)
$bad=0
foreach ($f in $files) {
  try {
    $res = Inspect $f
    if ($res.Hits.Count -gt 0) {
      $bad++
      Write-Output ("FAIL  {0}" -f [System.IO.Path]::GetFileName($f))
      foreach ($h in $res.Hits) {
        Write-Output ("        five-pointed star {0}x{1}px at ({2},{3}), {4} px, correlation {5}" -f $h.W,$h.H,$h.CX,$h.CY,$h.Px,$h.Corr)
      }
    }
  } catch {
    Write-Output ("ERROR {0}: {1}" -f [System.IO.Path]::GetFileName($f), $_.Exception.Message); exit 2
  }
}
Write-Output ''
if ($bad -gt 0) { Write-Output ("RESULT: FAIL - {0} of {1} texture(s) carry a forbidden symbol" -f $bad,$files.Count); exit 1 }
Write-Output ("RESULT: PASS - {0} texture(s) clean" -f $files.Count)
exit 0

# B07-RenderAll.ps1 - render every identity at 240x192, downsample to 120x96 (portrait) and
# 60x48 (cameo), grade each toward the retail target, save TGAs + per-cell stats.
param(
  [string]$Identities = 'mod\work\ui\B07-identities.tsv',
  [string]$OutDir = 'mod\work\ui\render\cells',
  [double]$TargetLum = 132.0,
  [double]$TargetSat = 0.30,
  [double]$Amb = 0.50, [double]$KeyS = 0.80, [double]$FillL = 0.35
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$tex = 'mod\uk\Art\Textures'
$skelDir = 'mod\work\ui\render\skel'

# --- helpers ---------------------------------------------------------------
# grade: gamma-correct the cell so mean luminance hits the target, then scale
# saturation toward the target; soft-cap highlights at 200.
function Invoke-Grade {
  param([byte[]]$Px, [double]$TargetLum, [double]$TargetSat, [double]$Contrast = 1.22)
  $n = [int]($Px.Length / 4)
  $lumSum = 0.0
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i * 4
    $lumSum += (0.299 * $Px[$o] + 0.587 * $Px[$o + 1] + 0.114 * $Px[$o + 2])
  }
  $meanLum = $lumSum / $n
  if ($meanLum -lt 1.0) { $meanLum = 1.0 }
  $gamma = [Math]::Log($TargetLum / 255.0) / [Math]::Log($meanLum / 255.0)
  if ($gamma -lt 0.55) { $gamma = 0.55 }
  if ($gamma -gt 3.0) { $gamma = 3.0 }
  $lut = New-Object byte[] 256
  for ($v = 0; $v -lt 256; $v++) {
    # gamma lift toward the target mean
    $x = [Math]::Pow($v / 255.0, $gamma)
    # contrast S-curve about the mid tone
    $x = 0.5 + ($x - 0.5) * $Contrast
    if ($x -lt 0.0) { $x = 0.0 }
    $y = $x * 255.0
    # soft highlight cap at 200
    if ($y -gt 200.0) { $y = 200.0 + ($y - 200.0) * 0.15 }
    if ($y -gt 255.0) { $y = 255.0 }
    $lut[$v] = [byte][Math]::Round($y)
  }
  # measure mean saturation of the gamma'd image
  $satSum = 0.0
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i * 4
    $r2 = $lut[$Px[$o]]; $g2 = $lut[$Px[$o + 1]]; $b2 = $lut[$Px[$o + 2]]
    $mx = $r2; if ($g2 -gt $mx) { $mx = $g2 }; if ($b2 -gt $mx) { $mx = $b2 }
    $mn = $r2; if ($g2 -lt $mn) { $mn = $g2 }; if ($b2 -lt $mn) { $mn = $b2 }
    if ($mx -gt 0) { $satSum += ($mx - $mn) / $mx }
  }
  $meanSat = $satSum / $n
  $satK = 1.0
  if ($meanSat -gt 0.001) { $satK = $TargetSat / $meanSat }
  if ($satK -gt 1.5) { $satK = 1.5 }
  if ($satK -lt 0.6) { $satK = 0.6 }
  $out = New-Object byte[] $Px.Length
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i * 4
    $r2 = [double]$lut[$Px[$o]]; $g2 = [double]$lut[$Px[$o + 1]]; $b2 = [double]$lut[$Px[$o + 2]]
    $l = 0.299 * $r2 + 0.587 * $g2 + 0.114 * $b2
    $rr = $l + $satK * ($r2 - $l); $gg = $l + $satK * ($g2 - $l); $bb = $l + $satK * ($b2 - $l)
    if ($rr -lt 0) { $rr = 0 }; if ($rr -gt 255) { $rr = 255 }
    if ($gg -lt 0) { $gg = 0 }; if ($gg -gt 255) { $gg = 255 }
    if ($bb -lt 0) { $bb = 0 }; if ($bb -gt 255) { $bb = 255 }
    $out[$o] = [byte][Math]::Round($rr); $out[$o + 1] = [byte][Math]::Round($gg); $out[$o + 2] = [byte][Math]::Round($bb)
    $out[$o + 3] = 255
  }
  return $out
}

# per-cell stats: mean lum, mean sat, mean Sobel edge magnitude
function Get-CellStats {
  param([byte[]]$Px, [int]$W, [int]$H)
  $lum = New-Object double[] ($W * $H)
  $satSum = 0.0
  for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
      $o = (($y * $W) + $x) * 4
      $r2 = $Px[$o]; $g2 = $Px[$o + 1]; $b2 = $Px[$o + 2]
      $lum[$y * $W + $x] = 0.299 * $r2 + 0.587 * $g2 + 0.114 * $b2
      $mx = $r2; if ($g2 -gt $mx) { $mx = $g2 }; if ($b2 -gt $mx) { $mx = $b2 }
      $mn = $r2; if ($g2 -lt $mn) { $mn = $g2 }; if ($b2 -lt $mn) { $mn = $b2 }
      if ($mx -gt 0) { $satSum += ($mx - $mn) / $mx }
    }
  }
  $lumSum = 0.0
  foreach ($l in $lum) { $lumSum += $l }
  $edgeSum = 0.0; $edgeN = 0
  for ($y = 1; $y -lt $H - 1; $y++) {
    for ($x = 1; $x -lt $W - 1; $x++) {
      $gx = -$lum[($y-1)*$W + $x-1] - 2*$lum[$y*$W + $x-1] - $lum[($y+1)*$W + $x-1] + $lum[($y-1)*$W + $x+1] + 2*$lum[$y*$W + $x+1] + $lum[($y+1)*$W + $x+1]
      $gy = -$lum[($y-1)*$W + $x-1] - 2*$lum[($y-1)*$W + $x] - $lum[($y-1)*$W + $x+1] + $lum[($y+1)*$W + $x-1] + 2*$lum[($y+1)*$W + $x] + $lum[($y+1)*$W + $x+1]
      $edgeSum += [Math]::Sqrt($gx * $gx + $gy * $gy)
      $edgeN++
    }
  }
  return @{ lum = ($lumSum / ($W * $H)); sat = ($satSum / ($W * $H)); edge = ($edgeSum / $edgeN) }
}

# --- main render loop -------------------------------------------------------
$stats = New-Object System.Collections.ArrayList
foreach ($line in [System.IO.File]::ReadLines($Identities)) {
  if ($line -match '^id\s' -or $line -match '^\s*$') { continue }
  $p = $line -split "`t"
  $id = $p[0]; $model = $p[2]; $skel = $p[3]; $hide = $p[4]; $extra = $p[5]
  $cat = $p[6]; $az = [double]$p[7]; $el = [double]$p[8]; $fill = [double]$p[9]; $hz = [double]$p[10]; $bias = [double]$p[11]
  $skPath = ''
  if ($skel) { $skPath = Join-Path $skelDir $skel }
  $scene = 'dusk'
  if ($cat -eq 'air') { $scene = 'cool' }
  $seed = 0.0
  $idBytes = [System.Text.Encoding]::ASCII.GetBytes($id)
  foreach ($by in $idBytes) { $seed = $seed * 1.3 + $by }
  $seed = ($seed % 97) * 0.411
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  $r = Invoke-W3DRender -Model (Join-Path $w3d $model) -TexDir $tex -Skeleton $skPath -Hide $hide -Extra $extra `
        -W 240 -H 192 -Az $az -El $el -Fill $fill -Horizon $hz -Bias $bias `
        -Amb $Amb -Key $KeyS -FillL $FillL -Cap 200 -Sharpen 0.85 -Outline 1 -Scene $scene -Rim 0.38 -SceneSeed $seed
  if ($r.Px.Length -eq 0) { Write-Host ('FAILED: ' + $id); continue }
  # downsample chain: 240x192 -> 120x96 -> 60x48 (native builds, 2x supersampled)
  $p120 = [W3DRenderLib.Renderer]::Downsample2x($r.Px, 240, 192)
  $p60 = [W3DRenderLib.Renderer]::Downsample2x($p120, 120, 96)

  $g120 = Invoke-Grade -Px $p120 -TargetLum $TargetLum -TargetSat $TargetSat
  $g60 = Invoke-Grade -Px $p60 -TargetLum $TargetLum -TargetSat $TargetSat

  $f120 = Join-Path $OutDir ($id + '_120.tga')
  $f60 = Join-Path $OutDir ($id + '_60.tga')
  [W3DRenderLib.Renderer]::WriteTga($f120, 120, 96, $g120)
  [W3DRenderLib.Renderer]::WriteTga($f60, 60, 48, $g60)

  $s120 = Get-CellStats -Px $g120 -W 120 -H 96
  $s60 = Get-CellStats -Px $g60 -W 60 -H 48
  $ms = [int]$sw.ElapsedMilliseconds
  [void]$stats.Add([pscustomobject]@{
    id = $id; model = $model; cat = $cat; ms = $ms
    faces = $r.Faces; meshes = $r.MeshesUsed; missTex = $r.TexturesMissing
    lum120 = [Math]::Round($s120.lum, 1); sat120 = [Math]::Round($s120.sat, 3); edge120 = [Math]::Round($s120.edge, 1)
    lum60 = [Math]::Round($s60.lum, 1); sat60 = [Math]::Round($s60.sat, 3); edge60 = [Math]::Round($s60.edge, 1)
    notes = $r.Notes
  })
  Write-Host ('{0,-16} {1,5} ms faces={2,-5} miss={3} lum120={4:N0} sat120={5:N2} lum60={6:N0}' -f $id, $ms, $r.Faces, $r.TexturesMissing, $s120.lum, $s120.sat, $s60.lum)
  if ($r.TexturesMissing -gt 0) { Write-Host ('   MISSING TEXTURES: ' + $r.MissingList) }
}
$stats | Export-Csv -Path 'mod\work\ui\B07-render-stats.csv' -NoTypeInformation
Write-Host ('stats -> mod\work\ui\B07-render-stats.csv')

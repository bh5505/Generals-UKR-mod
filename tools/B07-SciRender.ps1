# B07-SciRender.ps1 - render the science/upgrade icon set (ukr_sci60.tga 30 cells +
# ukr_ui_upg60.tga 4 cells) as model renders on graded scenes. Native 60x48 via 2x supersample.
param(
  [string]$Identities = 'mod\work\ui\B07-sci-identities.tsv',
  [string]$OutDir = 'mod\work\ui\render\cells60',
  [double]$TargetLum = 132.0,
  [double]$TargetSat = 0.30,
  [double]$Amb = 0.50, [double]$KeyS = 0.85, [double]$FillL = 0.35,
  [double]$Contrast = 1.32
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$skelDir = 'mod\work\ui\render\skel'

function Invoke-Grade {
  param([byte[]]$Px, [double]$TargetLum, [double]$TargetSat, [double]$Contrast)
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
    $x = [Math]::Pow($v / 255.0, $gamma)
    $x = 0.5 + ($x - 0.5) * $Contrast
    if ($x -lt 0.0) { $x = 0.0 }
    $y = $x * 255.0
    if ($y -gt 200.0) { $y = 200.0 + ($y - 200.0) * 0.15 }
    if ($y -gt 255.0) { $y = 255.0 }
    $lut[$v] = [byte][Math]::Round($y)
  }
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

$stats = New-Object System.Collections.ArrayList
foreach ($line in [System.IO.File]::ReadLines($Identities)) {
  if ($line -match '^cell\s' -or $line -match '^\s*$') { continue }
  $p = $line -split "`t"
  $cell = $p[0]; $model = $p[1]; $skel = $p[2]; $hide = $p[3]; $extra = $p[4]
  $scene = $p[5]; $az = [double]$p[6]; $el = [double]$p[7]; $fill = [double]$p[8]; $hz = [double]$p[9]; $bias = [double]$p[10]
  $skPath = ''
  if ($skel) { $skPath = Join-Path $skelDir $skel }
  $seed = 0.0
  $cellBytes = [System.Text.Encoding]::ASCII.GetBytes($cell)
  foreach ($by in $cellBytes) { $seed = $seed * 1.3 + $by }
  $seed = ($seed % 97) * 0.411
  $r = Invoke-W3DRender -Model (Join-Path $w3d $model) -TexDir 'mod\uk\Art\Textures' -Skeleton $skPath -Hide $hide -Extra $extra `
        -W 240 -H 192 -Az $az -El $el -Fill $fill -Horizon $hz -Bias $bias `
        -Amb $Amb -Key $KeyS -FillL $FillL -Cap 200 -Sharpen 0.85 -Outline 1 -Scene $scene -Rim 0.38 -SceneSeed $seed
  if ($r.Px.Length -eq 0) { Write-Host ('FAILED: ' + $cell); continue }
  $p120 = [W3DRenderLib.Renderer]::Downsample2x($r.Px, 240, 192)
  $p60 = [W3DRenderLib.Renderer]::Downsample2x($p120, 120, 96)
  $g60 = Invoke-Grade -Px $p60 -TargetLum $TargetLum -TargetSat $TargetSat -Contrast $Contrast
  $f60 = Join-Path $OutDir ($cell + '_60.tga')
  [W3DRenderLib.Renderer]::WriteTga($f60, 60, 48, $g60)
  [void]$stats.Add([pscustomobject]@{ cell = $cell; model = $model; faces = $r.Faces; missTex = $r.TexturesMissing; notes = $r.Notes })
  Write-Host ('{0,-24} faces={1,-5} miss={2}' -f $cell, $r.Faces, $r.TexturesMissing)
}
$stats | Export-Csv -Path 'mod\work\ui\B07-sci-render-stats.csv' -NoTypeInformation
Write-Host ('stats -> mod\work\ui\B07-sci-render-stats.csv')

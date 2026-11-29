# AD-alpha-probe.ps1 -- does the general-select UI composite alpha? Check the art that
# already renders correctly there (medallions, portraits).
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"
$texDir = Join-Path $PSScriptRoot '..\..\uk\Art\Textures'
foreach ($f in @('ukr_ui_UkrGeneral_slvr.tga','ukr_ui_UkrGeneral_blue.tga','ZelenskyPortrait.tga','HromPortrait.tga')) {
  $p = Join-Path $texDir $f
  if (-not (Test-Path $p)) { "$f MISSING"; continue }
  $i = ReadTga $p
  $z = 0; $f255 = 0; $mid = 0
  foreach ($v in $i.Px) {
    $a = ($v -shr 24) -band 0xFF
    if ($a -eq 0) { $z++ } elseif ($a -ge 250) { $f255++ } else { $mid++ }
  }
  $n = $i.Px.Length
  "{0,-28} {1}x{2}  alpha: zero={3} ({4}%) mid={5} full={6} ({7}%)" -f $f, $i.W, $i.H, $z, [math]::Round(100*$z/$n,1), $mid, $f255, [math]::Round(100*$f255/$n,1)
}
""
"my new emblem:"
$i = ReadTga (Join-Path $PSScriptRoot 'ukr_faction_emblem.tga')
$z = 0; $f255 = 0; $mid = 0
foreach ($v in $i.Px) { $a = ($v -shr 24) -band 0xFF; if ($a -eq 0) { $z++ } elseif ($a -ge 250) { $f255++ } else { $mid++ } }
$n = $i.Px.Length
"ukr_faction_emblem.tga         {0}x{1}  alpha: zero={2} ({3}%) mid={4} full={5} ({6}%)" -f $i.W, $i.H, $z, [math]::Round(100*$z/$n,1), $mid, $f255, [math]::Round(100*$f255/$n,1)

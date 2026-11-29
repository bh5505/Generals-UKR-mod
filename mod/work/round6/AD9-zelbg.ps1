# AD9-zelbg.ps1 - is Zelenskyy's BACKGROUND the same plate as Hrom/Melnyk, or still a
# photographic room? Measures the outer annulus only: mean, SD, and how much warm (skin/
# wood/floor) colour survives out there. A clean graded plate is dark, flat and blue-neutral.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$tex  = Join-Path $root 'mod\uk\Art\Textures'

function ReadTga($p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w  = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h  = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $div = [int]([int]$b[16] / 8)
  $off = 18 + [int]$b[0]
  return [pscustomobject]@{ W=$w; H=$h; Div=$div; Off=$off; B=$b }
}

function Annulus($img) {
  $artW = if ($img.W -eq 256) { 192 } elseif ($img.W -eq 64) { 48 } else { $img.W }
  $artH = if ($img.H -eq 256) { 192 } elseif ($img.H -eq 64) { 48 } else { $img.H }
  $mx=[int]($artW*0.14); $my=[int]($artH*0.14)
  $sL=0.0;$sL2=0.0;$n=0.0;$warm=0.0;$sR=0.0;$sB=0.0
  for($y=0;$y -lt $artH;$y++){
    $bandY = ($y -lt $my) -or ($y -ge ($artH-$my))
    for($x=0;$x -lt $artW;$x++){
      $bandX = ($x -lt $mx) -or ($x -ge ($artW-$mx))
      if (-not ($bandY -or $bandX)) { continue }
      $sy = $img.H - 1 - $y
      $i = $img.Off + $sy*$img.W*$img.Div + $x*$img.Div
      $r=[int]$img.B[$i+2]; $g=[int]$img.B[$i+1]; $bl=[int]$img.B[$i]
      $L=0.2126*$r+0.7152*$g+0.0722*$bl
      $sL+=$L; $sL2+=($L*$L); $n++
      if ($r -gt $bl + 12) { $warm++ }
      $sR+=$r; $sB+=$bl
    }
  }
  $mL=$sL/$n
  return [pscustomobject]@{
    Plate=[Math]::Round($mL,1)
    SD=[Math]::Round([Math]::Sqrt([Math]::Max(0.0,($sL2/$n)-($mL*$mL))),1)
    WarmPct=[Math]::Round(100.0*$warm/$n,1)
    RBias=[Math]::Round($sR/$n - $sB/$n,1)
  }
}

Write-Output '=== BACKGROUND ANNULUS: plate luminance / flatness / warm contamination / R-B bias ==='
Write-Output '(a clean faction plate = low SD, WarmPct near 0, RBias near 0)'
Write-Output ''
foreach ($f in @('ZelenskyPortrait_192.tga','HromPortrait_192.tga','MelnykPortrait_192.tga','ZelenskyPortrait_48.tga','HromPortrait_48.tga','MelnykPortrait_48.tga')) {
  $p = Join-Path $tex $f
  if (-not (Test-Path $p)) { Write-Output ("  {0,-28} MISSING" -f $f); continue }
  $img = ReadTga $p
  $a = Annulus $img
  Write-Output ("  {0,-28} plate={1,5}  SD={2,5}  warm={3,5}%  R-B={4,6}" -f $f,$a.Plate,$a.SD,$a.WarmPct,$a.RBias)
}

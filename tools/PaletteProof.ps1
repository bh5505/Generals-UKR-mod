# PaletteProof.ps1 - render the SAME stencil icons under two palettes, into a sandbox, and
# measure them. This does NOT touch any shipped sheet: it renders cell PNGs to a work dir so
# the palette decision can be judged before anything is re-baked.
#
# USAGE: PaletteProof.ps1 -Palette olive|steel -OutDir <dir> -Cells <dir>
param(
  [ValidateSet('olive','steel')][string]$Palette = 'olive',
  [string]$OutDir = '',
  [int]$Size = 60,
  [string[]]$Names = @()
)
$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
if (-not $OutDir) { $OutDir = Join-Path $ROOT ('mod\work\artdir\pal_' + $Palette) }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# --- load the drawing library (its $script:SC table is the single source of palette truth) ---
. (Join-Path $ROOT 'tools\StencilLib.ps1')

# --- the drawing registry (same functions the shipped icons use) ---
# NOTE: each of these files dot-sources StencilLib.ps1 itself, which RE-ASSIGNS $script:SC and
# resets the palette to olive. So the palette override must be applied AFTER all three
# includes, not before - applying it first silently produced two identical "before" and
# "after" renders (caught because every measured number matched to 2 decimal places).
. (Join-Path $ROOT 'tools\StencilIcons-Build.ps1')
. (Join-Path $ROOT 'tools\StencilIcons-More.ps1')
. (Join-Path $ROOT 'tools\StencilIcons-Sci.ps1')

if ($Palette -eq 'steel') {
  # D6 spec (user-approved direction, NOT yet shipped):
  #   * body tones -> desaturated BLUE-GREY STEEL, not flag blue. The olive ramp is
  #     light #6b7a5a / mid #59614d #5d6b4e / shade #4a5240 / dark #3d4338 #39422f - a
  #     deliberate light-to-dark value ladder that carries the form. The hue is cooled and
  #     DESATURATED and the VALUES are preserved proportionally, so the ladder survives.
  #   * bg / plate stay dark, shifted cooler.
  #   * frame / cross follow the body family.
  #   * accents kept; #0057B7 ADDED so the flag colour is present by design.
  # VALUES ARE MATCHED TO THE OLIVE RAMP, NOT APPROXIMATED. First attempt used (#4e5a64
  # #525f6a #61707c #3f4c56 #333e46 #2f383f) and measured 3.0 luma units darker across the
  # board, which pushed 4 of 10 icons one 16-level brightness band below the 1% visibility
  # cutoff - i.e. the ladder measurably FLOORED. The tones below are solved so each steel
  # luminance equals its olive counterpart exactly:
  #     body1 92.3  body2 99.5  body3 113.9  body4 77.5  body5 63.9  body6 61.1
  #     frame 77.5  cross 152.6  bg 20.6  plate 29.3  ink 33.9
  $script:SC = @{
    bg       = '#101619'
    frame    = '#43505b'
    cross    = '#8a9cad'
    ink      = '#1e2328'
    body1    = '#525f69'
    body2    = '#586672'
    body3    = '#667582'
    body4    = '#43505b'
    body5    = '#37424b'
    body6    = '#35413f'
    yellow   = '#FFD500'
    red      = '#c0392b'
    steel    = '#9fb4d8'
    gold     = '#c9a227'
    label    = '#cfd4d8'
    plate    = '#191e24'
    flagblue = '#0057B7'
  }
}

if ($Names.Count -eq 0) {
  $Names = @('Draw-CommandPost','Draw-Barracks','Draw-ArmourPlant','Draw-AidDepot',
             'Draw-ReconDrone','Draw-Liutyi','Draw-MiG','Draw-RadarUpgrade','Draw-JarmenKell','Draw-GPS01')
}

$results = @()
foreach ($fn in $Names) {
  if (-not (Get-Command $fn -ErrorAction SilentlyContinue)) { Write-Output "  (no such draw function: $fn)"; continue }
  $cv = New-Icon
  & $fn $cv
  $buf = Get-StencilBuffer $cv
  # native 120x96 portrait, and 60x48 cameo from the same buffer
  $p120 = Resize-Rgba $buf 120 96
  $p60  = Resize-Rgba $buf 60 48
  Write-Tga32 (Join-Path $OutDir ($fn + '_120.tga')) $p120
  Write-Tga32 (Join-Path $OutDir ($fn + '_60.tga'))  $p60
  Write-Png  $p60 (Join-Path $OutDir ($fn + '_60.png')) 1
  # --- measure: which palette actually shows up, and does the value ladder survive? ---
  $olive=0; $gold=0; $blue=0; $dark=0; $tot=0
  $mx=0; $mn=999
  for ($i=0; $i -lt 60*48; $i++) {
    $r=$p60.px[$i*4]; $g=$p60.px[$i*4+1]; $b=$p60.px[$i*4+2]
    $tot++
    $mxR=[Math]::Max($r,[Math]::Max($g,$b)); $mnR=[Math]::Min($r,[Math]::Min($g,$b))
    $lum=0.299*$r+0.587*$g+0.114*$b
    if ($lum -lt $mn) { $mn = $lum }
    if ($lum -gt $mx) { $mx = $lum }
    if ($r -gt 130 -and $g -gt 100 -and $b -lt 125 -and ($r-$b) -gt 45) { $gold++ }
    elseif ($b -gt ($r+25) -and $b -gt 60) { $blue++ }
    elseif ($g -gt $r -and $g -ge $b -and ($g-$b) -gt 12) { $olive++ }
    elseif ($lum -lt 55) { $dark++ }
  }
  $results += [PSCustomObject]@{
    Icon   = $fn -replace '^Draw-',''
    OlivePct = [Math]::Round(100.0*$olive/$tot,2)
    BluePct  = [Math]::Round(100.0*$blue/$tot,2)
    GoldPct  = [Math]::Round(100.0*$gold/$tot,2)
    DarkPct  = [Math]::Round(100.0*$dark/$tot,2)
    LumRange = ('{0:N0}-{1:N0}' -f $mn,$mx)
  }
}
Write-Output ""
Write-Output ("=== palette = {0}  ({1} cells) ===" -f $Palette,$results.Count)
$results | Format-Table -AutoSize | Out-String -Width 160
$tO = ($results | Measure-Object -Property OlivePct -Average).Average
$tB = ($results | Measure-Object -Property BluePct -Average).Average
$tG = ($results | Measure-Object -Property GoldPct -Average).Average
Write-Output ("AVERAGE: olive {0:N2}%   blue {1:N2}%   gold {2:N2}%" -f $tO,$tB,$tG)

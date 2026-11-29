# ART-FixCBLogo.ps1
# Replaces the five-pointed star device on the Command Bar general icon with the tryzub.
# The pixel work is in ART-CBLogoFix.cs (this PowerShell build's array/case semantics produce
# silent corruption in loops of this size; C# cannot).
#
# Targets (from the MappedImage coords in UkraineMappedImages.INI): ukr_cb_small.tga
#   UkrCB_General    137,65..202,94   gold star, bevelled plate
#   UkrCB_General_H  205,65..270,94   WHITE star, flat tile, gold top stripe  <- the on-screen defect
#   UkrCB_General_P  273,65..338,94   white star, pressed plate
#   UkrCB_General_I  341,65..406,94   dim star, disabled plate
#
# Usage: ART-FixCBLogo.ps1 [-DryRun] [-OutDir <dir>]
param(
  [string]$Src = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_cb_small.tga',
  [string]$OutDir = '',
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $PSCommandPath
if (-not ('CBFix' -as [type])) {
  Add-Type -Path @((Join-Path $here 'ART-StarLib.cs'), (Join-Path $here 'ART-CBLogoFix.cs')) -ReferencedAssemblies 'System.Drawing' }

# Insets (measured): the bevelled states carry a ~4px neutral rim on the sides and a darker
# lip top/bottom; the flat states carry a 1px border. One inset works for both.
$cells = @(
  @{ Name='UkrCB_General';   X0=137; Y0=65; X1=202; Y1=94; InsX=9; InsY=4; Gold=$true;  Flat=$true  },
  @{ Name='UkrCB_General_H'; X0=205; Y0=65; X1=270; Y1=94; InsX=6; InsY=6; Gold=$false; Flat=$false },
  @{ Name='UkrCB_General_P'; X0=273; Y0=65; X1=338; Y1=94; InsX=6; InsY=4; Gold=$false; Flat=$false },
  @{ Name='UkrCB_General_I'; X0=341; Y0=65; X1=406; Y1=94; InsX=9; InsY=4; Gold=$false }
)

$img = [CBFix]::Load($Src)
Write-Output ("source {0}  {1}x{2} desc=0x{3:X2}" -f (Split-Path $Src -Leaf), $img.W, $img.H, $img.Desc)
$before = [byte[]]$img.P.Clone()

$okCount = 0
foreach ($c in $cells) {
  Write-Output "`n== $($c.Name)  ($($c.X0),$($c.Y0))..($($c.X1),$($c.Y1))"
  $r = $img.DoCell($c.Name, $c.X0, $c.Y0, $c.X1, $c.Y1, $c.InsX, $c.InsY, $c.Gold, $c.Flat)
  if (-not $r.Ok) { Write-Output ("  FAILED: {0}" -f $r.Note); continue }
  $okCount++
  Write-Output ("  plate top #{0:X2}{1:X2}{2:X2}" -f $r.PlateTopR,$r.PlateTopG,$r.PlateTopB)
  Write-Output ("  ink #{0:X2}{1:X2}{2:X2} from {3} px" -f $r.InkR,$r.InkG,$r.InkB,$r.Mass)
  Write-Output ("  glyph h={0} bold={1} centre ({2:N1},{3:N1}) -> {4} solid px" -f $r.GlyphH,$r.Bold,$r.Cx,$r.Cy,$r.Solid)
  Write-Output ("  plate rebuilt {0} px" -f $r.Rebuilt)
}

Write-Output ("`n== cells processed: {0}/{1}" -f $okCount,$cells.Count)

$cellMask = New-Object 'bool[]' ($img.W*$img.H)
foreach ($c in $cells) { for ($y=$c.Y0; $y -le $c.Y1; $y++) { for ($x=$c.X0; $x -le $c.X1; $x++) { $cellMask[$y*$img.W+$x]=$true } } }
$outside=0; $changed=0; $alphaZero=0
for ($p=0; $p -lt $img.W*$img.H; $p++) {
  if ($img.P[$p*4+3] -eq 0) { $alphaZero++ }
  if (($img.P[$p*4] -ne $before[$p*4]) -or ($img.P[$p*4+1] -ne $before[$p*4+1]) -or ($img.P[$p*4+2] -ne $before[$p*4+2])) {
    $changed++
    if (-not $cellMask[$p]) { $outside++ } }
}
Write-Output ("  changed px              : {0}" -f $changed)
Write-Output ("  changed px OUTSIDE cells: {0}   (must be 0)" -f $outside)
Write-Output ("  alpha==0 px             : {0}   (must be 0)" -f $alphaZero)

$fail = $false
if ($okCount -ne $cells.Count) { Write-Output '  FAIL: a cell was not processed'; $fail=$true }
if ($outside -ne 0) { Write-Output '  FAIL: wrote outside the general-button cells'; $fail=$true }
if ($alphaZero -ne 0) { Write-Output '  FAIL: produced transparent pixels (DESIGN-LAW L5)'; $fail=$true }
if ($fail) { exit 1 }

if ($DryRun) { Write-Output 'DRY RUN - nothing written'; return }
$out = if ($OutDir) { Join-Path $OutDir (Split-Path $Src -Leaf) } else { $Src }
$img.Save($out)
Write-Output ("WROTE {0}  {1} bytes  desc=0x{2:X2}" -f $out, (Get-Item $out).Length, $img.Desc)


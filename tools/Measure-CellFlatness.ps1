# Measure-CellFlatness.ps1 - is a cell a drawn subject or a flat placeholder field?
# Reports the share of pixels belonging to the single most common colour.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent; Set-Location $root
function Read-Tga([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $d = [int]($b[16] / 8); $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  [pscustomobject]@{ B = $b; W = $w; H = $h; D = $d; Top = $top; Off = $off }
}
function Measure-Cell($img, [int]$L, [int]$T, [int]$R, [int]$Bt) {
  $cw = $R - $L; $ch = $Bt - $T
  $hist = @{}; $n = 0
  for ($y = 0; $y -lt $ch; $y++) {
    $sy = if ($img.Top) { $T + $y } else { $img.H - 1 - ($T + $y) }
    for ($x = 0; $x -lt $cw; $x++) {
      $o = $img.Off + (($sy * $img.W) + ($L + $x)) * $img.D
      if ($o + 2 -ge $img.B.Length) { continue }
      $k = ([int]$img.B[$o + 2] -shl 16) -bor ([int]$img.B[$o + 1] -shl 8) -bor [int]$img.B[$o]
      if ($hist.ContainsKey($k)) { $hist[$k]++ } else { $hist[$k] = 1 }
      $n++
    }
  }
  if ($n -eq 0) { return $null }
  $max = 0; $maxk = 0
  foreach ($k in $hist.Keys) { if ($hist[$k] -gt $max) { $max = $hist[$k]; $maxk = $k } }
  [pscustomobject]@{
    Colours = $hist.Count
    ModalPct = [Math]::Round(100.0 * $max / $n, 1)
    ModalRGB = ('#{0:X2}{1:X2}{2:X2}' -f (($maxk -shr 16) -band 255), (($maxk -shr 8) -band 255), ($maxk -band 255))
  }
}
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$imgs = @{}; $cur = $null
foreach ($ln in [System.IO.File]::ReadAllLines($ini, [System.Text.Encoding]::UTF8)) {
  if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $Matches[1]; Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
  if ($cur) {
    if ($ln -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $Matches[1] }
    if ($ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L = [int]$Matches[1]; $cur.T = [int]$Matches[2]; $cur.R = [int]$Matches[3]; $cur.B = [int]$Matches[4] }
    if ($ln -match '^\s*End\s*$') { $imgs[$cur.Name] = [pscustomobject]$cur; $cur = $null }
  }
}
$cache = @{}
$names = @(
  'UkrPortrait_Barracks','UkrCap_kazarma_P','UkrPortrait_Himars','UkrPortrait_HimarsMobile',
  'UkrPortrait_ControlledMine','UkrPortrait_RebuildSite','UkrPortrait_AidDepot','UkrCap_aid_P',
  'UkrPortrait_Volunteer','UkrPortrait_Mobilisation','UkrSUHeadquarters','UkrSUPalace',
  'UkrSNMig','UkrSSMigArmor','ukr_sci_repair','ukr_act_repair',
  'UkrPortrait_Bober','UkrPortrait_ReconDrone','UkrPortrait_Liutyi',
  'UkrPortrait_ArmourPlant','UkrPortrait_Sokol','UkrPortrait_MiG','ukr_sci_fpv','ukr_sci_ammo'
)
'=== flatness: share of pixels in the single most common colour ==='
'{0,-28} {1,4}x{2,-4} {3,6} {4,8} {5}' -f 'cell','w','h','colours','modal%','modalRGB'
foreach ($n in $names) {
  $im = $imgs[$n]; if (-not $im) { '{0,-28} MISSING' -f $n; continue }
  if (-not $cache.ContainsKey($im.Tex)) { $cache[$im.Tex] = Read-Tga (Join-Path $texDir $im.Tex) }
  $m = Measure-Cell $cache[$im.Tex] $im.L $im.T $im.R $im.B
  '{0,-28} {1,4}x{2,-4} {3,6} {4,7}% {5}' -f $n, ($im.R - $im.L), ($im.B - $im.T), $m.Colours, $m.ModalPct, $m.ModalRGB
}

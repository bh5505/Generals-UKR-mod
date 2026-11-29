# Compare-RenderPairs.ps1 - are the STENCIL renders for each duplicated identity actually distinct?
# If two identities have distinct renders on disk, the atlas cell is simply the wrong render pasted in.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent; Set-Location $root

function Read-Tga([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $d = [int]($b[16] / 8); $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  [pscustomobject]@{ B = $b; W = $w; H = $h; D = $d; Top = $top; Off = $off; Path = $p }
}
function Cell($img, [int]$L, [int]$T, [int]$R, [int]$Bt) {
  $cw = $R - $L; $ch = $Bt - $T
  $buf = New-Object System.Collections.Generic.List[byte]
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $sr = 0.0; $sg = 0.0; $sb = 0.0; $n = 0; $lit = 0
  for ($y = 0; $y -lt $ch; $y++) {
    $sy = if ($img.Top) { $T + $y } else { $img.H - 1 - ($T + $y) }
    for ($x = 0; $x -lt $cw; $x++) {
      $o = $img.Off + (($sy * $img.W) + ($L + $x)) * $img.D
      if ($o + 2 -ge $img.B.Length) { continue }
      $bb = $img.B[$o]; $gg = $img.B[$o + 1]; $rr = $img.B[$o + 2]
      $al = if ($img.D -eq 4) { $img.B[$o + 3] } else { 255 }
      $buf.Add($rr); $buf.Add($gg); $buf.Add($bb)
      [void]$set.Add(($rr -shl 16) -bor ($gg -shl 8) -bor $bb)
      $sr += $rr; $sg += $gg; $sb += $bb; $n++
      if ($al -gt 8) { $lit++ }
    }
  }
  if ($n -eq 0) { return $null }
  $md5 = [System.BitConverter]::ToString(
    [System.Security.Cryptography.MD5]::Create().ComputeHash($buf.ToArray())).Replace('-', '')
  [pscustomobject]@{
    Hash = $md5; Col = $set.Count; Lit = [Math]::Round(100.0 * $lit / $n, 1)
    RGB = ('{0},{1},{2}' -f [int]($sr / $n), [int]($sg / $n), [int]($sb / $n))
  }
}

$rdir = Join-Path $root 'mod\work\ui\render\stencil'
$pairs = @(
  @('UkrPortrait_Himars', 'UkrPortrait_HimarsMobile'),
  @('UkrPortrait_ControlledMine', 'UkrPortrait_RebuildSite'),
  @('UkrPortrait_ControlledMine', 'UkrPortrait_DemolitionTruck'),
  @('UkrPortrait_Volunteer', 'UkrPortrait_Mobilisation'),
  @('UkrPortrait_Volunteer', 'UkrSUAngryMob'),
  @('UkrPortrait_Mobilisation', 'UkrSUAngryMob'),
  @('UkrPortrait_Barracks', 'UkrCap_kazarma'),
  @('UkrPortrait_AidDepot', 'UkrCap_aid'),
  @('UkrSUHeadquarters', 'UkrSUPalace'),
  @('UkrSNMig', 'UkrSSMigArmor'),
  @('ukr_sci_repair', 'ukr_act_repair'),
  @('UkrPortrait_Bober', 'UkrPortrait_ReconDrone'),
  @('UkrPortrait_Bober', 'UkrPortrait_Liutyi'),
  @('UkrPortrait_ReconDrone', 'UkrPortrait_Liutyi')
)
foreach ($p in $pairs) {
  ''
  '=== {0}  vs  {1}' -f $p[0], $p[1]
  foreach ($n in $p) {
    foreach ($sz in 120, 60) {
      $f = Join-Path $rdir ('{0}_{1}.tga' -f $n, $sz)
      if (-not (Test-Path $f)) { continue }
      $img = Read-Tga $f
      $c = Cell $img 0 0 $img.W $img.H
      '   {0,-30} {1,3}px {2,3}x{3,-3} hash={4} col={5,4} lit={6,5}% rgb=({7})' -f $n, $sz, $img.W, $img.H, $c.Hash.Substring(0, 12), $c.Col, $c.Lit, $c.RGB
    }
  }
}

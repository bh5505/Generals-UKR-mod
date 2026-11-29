# AD-StatTga.ps1 - numeric census of shipped TGAs: colours, luminance range, alpha-zero count.
# WHY: this project has killed two agents by reading full-size textures into context. Files are
# measured, never viewed.
param(
  [string]$SpecFile = '',
  [string[]]$Paths = @()
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$list = @()
if ($SpecFile) { foreach ($l in [System.IO.File]::ReadAllLines($SpecFile)) { if ($l.Trim()) { $list += $l.Trim() } } }
foreach ($p in $Paths) { $list += ($p -split ',') }
'=== AD-StatTga ==='
foreach ($p in $list) {
  if (-not $p) { continue }
  if (-not (Test-Path $p)) { "   MISSING {0}" -f $p; continue }
  $t = ReadTga $p
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $lmin = 255; $lmax = 0; $a0 = 0
  for ($i = 0; $i -lt $t.Px.Length; $i++) {
    $v = $t.Px[$i]
    [void]$set.Add(($v -band 0xFFFFFF))
    if ((($v -shr 24) -band 0xFF) -eq 0) { $a0 = $a0 + 1 }
    $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $b = $v -band 0xFF
    $l = [int](0.299 * $r + 0.587 * $g + 0.114 * $b)
    if ($l -lt $lmin) { $lmin = $l }
    if ($l -gt $lmax) { $lmax = $l }
  }
  $md5 = [System.Security.Cryptography.MD5]::Create()
  $hash = ([System.BitConverter]::ToString($md5.ComputeHash([System.IO.File]::ReadAllBytes($p)))).Replace('-','')
  "   {0,-34} {1,4}x{2,-4} colours {3,6}  lum {4,3}-{5,3}  alpha0 {6,5}  {7}" -f (Split-Path $p -Leaf), $t.W, $t.H, $set.Count, $lmin, $lmax, $a0, $hash
}

# Snapshot-AtlasState.ps1 - guarded measurement. Aborts if any atlas changes under it.
# A measurement taken across a concurrent write is not evidence; this makes that explicit.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent; Set-Location $root
$atlases = @('ukr_ui_portraits.tga', 'ukr_ui_cameos.tga', 'ukr_ui_sci60.tga', 'ukr_ui_upg60.tga',
  'ukr_cap_portraits_a.tga', 'ukr_cap_cameos.tga') | ForEach-Object { Join-Path $root ('mod\uk\Art\Textures\' + $_) }

function Hash-All { @($atlases | ForEach-Object { (Get-FileHash $_ -Algorithm MD5).Hash }) }

$before = Hash-All
$beforeTime = Get-Date -Format 'HH:mm:ss.fff'

function Read-Tga([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $d = [int]($b[16] / 8); $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  [pscustomobject]@{ B = $b; W = $w; H = $h; D = $d; Top = $top; Off = $off }
}
function Cell-Key($img, [int]$L, [int]$T, [int]$R, [int]$Bt) {
  $cw = $R - $L; $ch = $Bt - $T
  $buf = New-Object 'byte[]' ($cw * $ch * 3)
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $k = 0
  for ($y = 0; $y -lt $ch; $y++) {
    $sy = $T + $y; if (-not $img.Top) { $sy = $img.H - 1 - $sy }
    for ($x = 0; $x -lt $cw; $x++) {
      $o = $img.Off + (($sy * $img.W) + ($L + $x)) * $img.D
      if ($o + 2 -ge $img.B.Length) { continue }
      $rv = [int]$img.B[$o + 2]; $gv = [int]$img.B[$o + 1]; $bv = [int]$img.B[$o]
      $buf[$k] = [byte]$rv; $buf[$k + 1] = [byte]$gv; $buf[$k + 2] = [byte]$bv; $k += 3
      [void]$set.Add(($rv -shl 16) -bor ($gv -shl 8) -bor $bv)
    }
  }
  if ($k -eq 0) { return $null }
  $md5 = [System.BitConverter]::ToString(
    [System.Security.Cryptography.MD5]::Create().ComputeHash($buf)).Replace('-', '')
  [pscustomobject]@{ Hash = $md5; Colours = $set.Count }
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
$groups = @{
  'G1 Barracks/Kazarma'     = @('UkrPortrait_Barracks', 'UkrCap_kazarma_P')
  'G2 Himars/HimarsMobile'  = @('UkrPortrait_Himars', 'UkrPortrait_HimarsMobile')
  'G3 Mine/RebuildSite'     = @('UkrPortrait_ControlledMine', 'UkrPortrait_RebuildSite')
  'G4 AidDepot/Aid_P'       = @('UkrPortrait_AidDepot', 'UkrCap_aid_P')
  'G5 Volunteer/Mobilise'   = @('UkrPortrait_Volunteer', 'UkrPortrait_Mobilisation')
  'G6 HQ/Palace'            = @('UkrSUHeadquarters', 'UkrSUPalace')
  'G7 SNMig/MigArmor'       = @('UkrSNMig', 'UkrSSMigArmor')
  'G8 sci_repair/act_repair' = @('ukr_sci_repair', 'ukr_act_repair')
  'G9 drone trio'           = @('UkrPortrait_Bober', 'UkrPortrait_ReconDrone', 'UkrPortrait_Liutyi')
}
$cache = @{}
$show = @{}
foreach ($gn in ($groups.Keys | Sort-Object)) {
  $show[$gn] = @()
  foreach ($n in $groups[$gn]) {
    $im = $imgs[$n]
    if (-not $cache.ContainsKey($im.Tex)) { $cache[$im.Tex] = Read-Tga (Join-Path $texDir $im.Tex) }
    $r = Cell-Key $cache[$im.Tex] $im.L $im.T $im.R $im.B
    $show[$gn] += [pscustomobject]@{ Name = $n; Hash = $r.Hash; Col = $r.Colours }
  }
}
$after = Hash-All
$afterTime = Get-Date -Format 'HH:mm:ss.fff'

'measurement window: {0} .. {1}' -f $beforeTime, $afterTime
$moved = 0
for ($i = 0; $i -lt $atlases.Count; $i++) {
  if ($before[$i] -ne $after[$i]) { $moved++; '   CHANGED DURING MEASUREMENT: {0}' -f (Split-Path $atlases[$i] -Leaf) }
}
if ($moved -gt 0) {
  'RESULT: UNSTABLE - {0} atlas file(s) changed while being read. Treat this snapshot as VOID.' -f $moved
} else {
  'RESULT: STABLE - no atlas changed during the measurement window.'
}
''
'{0,-26} {1,-28} {2} {3,6}' -f 'group', 'cell', 'hash(12)', 'colours'
foreach ($gn in ($groups.Keys | Sort-Object)) {
  $hs = ($show[$gn] | ForEach-Object { $_.Hash }) | Sort-Object -Unique
  $verdict = 'DISTINCT (' + $hs.Count + ' of ' + $show[$gn].Count + ')'
  if ($hs.Count -eq 1) { $verdict = 'IDENTICAL' }
  '{0,-26} {1}' -f $gn, $verdict
  foreach ($c in $show[$gn]) { '   {0,-24} {1,-28} {2} {3,6}' -f '', $c.Name, $c.Hash.Substring(0, 12), $c.Col }
}

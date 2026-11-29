# Triage-DupCells.ps1 - triage the Check-DuplicateCameos groups.
# For each cell: (a) is it referenced from SHIPPED INI at all, (b) what does the cell measure,
# (c) does an identical cell appear as a stencil render for a DIFFERENT identity.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

function Read-Tga([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $d = [int]($b[16] / 8); $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  return [pscustomobject]@{ B = $b; W = $w; H = $h; D = $d; Top = $top; Off = $off }
}

# cell -> stats over the declared rect (image-space, honouring the desc 0x20 bit via Read)
function Cell-Stats($img, [int]$L, [int]$T, [int]$R, [int]$Bt) {
  $cw = $R - $L; $ch = $Bt - $T
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $lit = 0; $n = 0; $sr = 0; $sg = 0; $sb = 0; $satSum = 0.0; $md5 = [System.Security.Cryptography.MD5]::Create()
  $buf = New-Object System.Collections.Generic.List[byte]
  for ($y = 0; $y -lt $ch; $y++) {
    $sy = if ($img.Top) { $T + $y } else { $img.H - 1 - ($T + $y) }
    for ($x = 0; $x -lt $cw; $x++) {
      $o = $img.Off + (($sy * $img.W) + ($L + $x)) * $img.D
      if ($o + 2 -ge $img.B.Length) { continue }
      $bb = $img.B[$o]; $gg = $img.B[$o + 1]; $rr = $img.B[$o + 2]
      $al = if ($img.D -eq 4) { $img.B[$o + 3] } else { 255 }
      $buf.Add($rr); $buf.Add($gg); $buf.Add($bb)
      [void]$set.Add(($rr -shl 16) -bor ($gg -shl 8) -bor $bb)
      $n++
      if ($al -gt 8) { $lit++ }
      $sr += $rr; $sg += $gg; $sb += $bb
      $mx = [Math]::Max($rr, [Math]::Max($gg, $bb)); $mn = [Math]::Min($rr, [Math]::Min($gg, $bb))
      if ($mx -gt 0) { $satSum += (100.0 * ($mx - $mn) / $mx) }
    }
  }
  if ($n -eq 0) { return $null }
  $hash = [System.BitConverter]::ToString($md5.ComputeHash($buf.ToArray())).Replace('-', '')
  return [pscustomobject]@{
    Hash = $hash; Colours = $set.Count; Lit = [Math]::Round(100.0 * $lit / $n, 1)
    MeanR = [int]($sr / $n); MeanG = [int]($sg / $n); MeanB = [int]($sb / $n)
    Sat = [Math]::Round($satSum / $n, 1); Px = $n
  }
}

function Get-Images([string]$ini) {
  $lines = [System.IO.File]::ReadAllLines($ini, [System.Text.Encoding]::UTF8)
  $out = @(); $cur = $null
  foreach ($ln in $lines) {
    if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $Matches[1]; Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
    if ($cur) {
      if ($ln -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $Matches[1] }
      if ($ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
        $cur.L = [int]$Matches[1]; $cur.T = [int]$Matches[2]; $cur.R = [int]$Matches[3]; $cur.B = [int]$Matches[4]
      }
      if ($ln -match '^\s*End\s*$') { $out += [pscustomobject]$cur; $cur = $null }
    }
  }
  return $out
}

$texDir = Join-Path $root 'mod\uk\Art\Textures'
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$imgs = Get-Images $ini
$byName = @{}; foreach ($i in $imgs) { $byName[$i.Name] = $i }

# --- shipped reference counts -------------------------------------------------
# A MappedImage only matters if something in the SHIPPED tree names it.
$refs = @{}
foreach ($f in (Get-ChildItem (Join-Path $root 'mod\uk\Data\INI') -Recurse -Include *.ini)) {
  $leaf = $f.Name
  foreach ($ln in [System.IO.File]::ReadAllLines($f.FullName)) {
    if ($ln -match '^\s*(//|;)') { continue }
    # strip trailing comments so a mention inside a comment does not count
    $code = ($ln -split ';')[0]
    $code = ($code -split '//')[0]
    foreach ($m in [regex]::Matches($code, '\b([A-Za-z_][A-Za-z0-9_]*)\b')) {
      $t = $m.Groups[1].Value
      if ($byName.ContainsKey($t)) {
        if (-not $refs.ContainsKey($t)) { $refs[$t] = @() }
        $refs[$t] += ($leaf + ':' + $code.Trim())
      }
    }
  }
}

$groups = @(
  @('UkrPortrait_Barracks', 'UkrCap_kazarma_P'),
  @('UkrPortrait_Himars', 'UkrPortrait_HimarsMobile'),
  @('UkrPortrait_ControlledMine', 'UkrPortrait_RebuildSite'),
  @('UkrPortrait_AidDepot', 'UkrCap_aid_P'),
  @('UkrPortrait_Volunteer', 'UkrPortrait_Mobilisation'),
  @('UkrSUHeadquarters', 'UkrSUPalace'),
  @('UkrSNMig', 'UkrSSMigArmor'),
  @('ukr_sci_repair', 'ukr_act_repair'),
  @('UkrPortrait_Bober', 'UkrPortrait_ReconDrone', 'UkrPortrait_Liutyi')
)

$cache = @{}
foreach ($g in $groups) {
  ''
  '================ GROUP: ' + ($g -join ' = ')
  foreach ($n in $g) {
    if (-not $byName.ContainsKey($n)) { '   {0,-28} MISSING MappedImage' -f $n; continue }
    $im = $byName[$n]
    if (-not $cache.ContainsKey($im.Tex)) { $cache[$im.Tex] = Read-Tga (Join-Path $texDir $im.Tex) }
    $s = Cell-Stats $cache[$im.Tex] $im.L $im.T $im.R $im.B
    $rc = if ($refs.ContainsKey($n)) { $refs[$n].Count } else { 0 }
    '   {0,-28} {1} [{2},{3} {4}x{5}]' -f $n, $im.Tex, $im.L, $im.T, ($im.R - $im.L), ($im.B - $im.T)
    if ($s) {
      '   {0,-28} hash={1} col={2,3} lit={3,5}% sat={4,5}% rgb=({5},{6},{7}) px={8}' -f '', $s.Hash.Substring(0, 12), $s.Colours, $s.Lit, $s.Sat, $s.MeanR, $s.MeanG, $s.MeanB, $s.Px
    }
    '   {0,-28} SHIPPED-REFS={1}' -f '', $rc
    if ($rc -gt 0) { foreach ($r in ($refs[$n] | Select-Object -First 6)) { '        ' + $r } }
    if ($rc -gt 6) { '        ... +{0} more' -f ($rc - 6) }
  }
}

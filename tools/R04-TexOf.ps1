# R04-TexOf.ps1 - list TEXTURE_NAME (0x32) strings inside ONE w3d, and measure the matching
# texture file in mod\uk\Art\Textures (mean RGB/lum + whether it is near-black).
param([Parameter(Mandatory=$true)][string]$Model, [string]$TexDir = 'mod\uk\Art\Textures')
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) {
  return ([int64]$d[$o]) -bor ([int64]$d[$o+1] -shl 8) -bor ([int64]$d[$o+2] -shl 16) -bor ([int64]$d[$o+3] -shl 24)
}
$b = [IO.File]::ReadAllBytes($Model)
$names = New-Object System.Collections.Generic.List[string]
$script:Pos = 0
function Walk([int]$pos, [int]$end) {
  while (($pos + 8) -le $end) {
    $cid = U32 $b $pos
    $raw = U32 $b ($pos + 4)
    $hasKids = [bool](($raw -band 0x80000000L) -ne 0)
    $size = $raw -band 0x7FFFFFFFL
    $data = $pos + 8
    $cend = $data + $size
    if ($cend -gt $end) { throw ("chunk overflow at " + $pos) }
    if ($cid -eq 0x32 -and $size -gt 0) {
      $s = [Text.Encoding]::ASCII.GetString($b, $data, [Math]::Min($size, 64))
      $z = $s.IndexOf([char]0); if ($z -ge 0) { $s = $s.Substring(0, $z) }
      if (-not $names.Contains($s)) { $names.Add($s) }
    }
    if ($hasKids -and $size -ge 0) { Walk $data $cend }
    $pos = $cend
  }
}
Walk 0 $b.Length

function ReadTgaStats([string]$p) {
  $t = [IO.File]::ReadAllBytes($p)
  $w = [int]$t[12] + 256 * [int]$t[13]
  $h = [int]$t[14] + 256 * [int]$t[15]
  $d = [int]($t[16] / 8)
  if ($d -lt 3) { return $null }
  $off = 18
  if ($t[1] -ne 0) { $off += $t[0] * 4 }
  $rs = 0.0; $gs = 0.0; $bs = 0.0; $n = 0
  for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) {
    $o = $off + (($y * $w) + $x) * $d
    if ($o + 2 -ge $t.Length) { continue }
    $rs += $t[$o+2]; $gs += $t[$o+1]; $bs += $t[$o]; $n++
  } }
  if ($n -eq 0) { return $null }
  return @{ W = $w; H = $h; R = $rs/$n; G = $gs/$n; B = $bs/$n }
}

foreach ($n in $names) {
  $line = '{0,-28}' -f $n
  $found = $false
  foreach ($cand in @($n, ($n -replace '(?i)\.(tga|dds)$', ''))) {
    foreach ($ext in @('.tga', '.dds', '.TGA')) {
      $p = Join-Path $TexDir ($cand + $ext)
      if (Test-Path $p) {
        $found = $true
        if ($ext -eq '.tga') {
          $s = ReadTgaStats $p
          if ($s) {
            $lum = 0.299*$s.R + 0.587*$s.G + 0.114*$s.B
            $line += (' {0}x{1} mean=({2:N0},{3:N0},{4:N0}) lum={5:N0}' -f $s.W, $s.H, $s.R, $s.G, $s.B, $lum)
          } else { $line += ' (undecodable)' }
        } else { $line += ' (DDS)' }
      }
      if ($found) { break }
    }
    if ($found) { break }
  }
  if (-not $found) { $line += '  *** MISSING FILE ***' }
  $line
}

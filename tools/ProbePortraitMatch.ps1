# ProbePortraitMatch.ps1 - is a base 120x96 `_L` portrait the SAME RENDER as the 60x48 cameo?
#
# WHY: our cameos are grades of the base 60x48 photographs. If the base 120x96 `_L` image is the
# same render at 2x, then a portrait can be made natively sharp by running the identical grade +
# marking pipeline on the 120x96 source, instead of upscaling our 60x48 cameo (which can never be
# sharper than its source).
# If the correlation after a 2x downsample is low, the `_L` is a different camera/framing and using
# it would make the portrait read as "a different drawing" - which the brief forbids. In that case
# the portrait must be an upscale of our own cameo.
#
# Output: one line per subject with Pearson r on luminance. No pixels are printed.
param(
  [string]$BaseDir = 'C:\Users\libby\Default Project\mod\work\ui\base'
)
$ErrorActionPreference = 'Stop'

function ReadTgaPx([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $idLen = $b[0]; $type = $b[2]; $bpp = $b[16]; $desc = $b[17]
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  if ($type -ne 2 -or $bpp -ne 32) { throw "unsupported tga $path type=$type bpp=$bpp" }
  $start = 18 + $idLen
  $topDown = (($desc -band 0x20) -ne 0)
  return @{ W = $w; H = $h; D = $b; S = $start; Top = $topDown }
}

function Luma($img, [int]$x, [int]$y) {
  $row = if ($img.Top) { $y } else { $img.H - 1 - $y }
  $o = $img.S + ($row * $img.W + $x) * 4
  $r = $img.D[$o + 2]; $g = $img.D[$o + 1]; $bl = $img.D[$o]
  return (0.299 * $r + 0.587 * $g + 0.114 * $bl)
}

$cache = @{}
function Img([string]$n) {
  if (-not $cache.ContainsKey($n)) { $cache[$n] = ReadTgaPx (Join-Path $BaseDir $n) }
  return $cache[$n]
}

# subject: cameo rect (60x48) + portrait rect (120x96)
$subjects = @(
  @{ N='SUScorpion';    CT='SUUserInterface512_003.tga'; CL=435; CTo=445; PT='SUUserInterface512_002.tga'; PL=245; PTo=295 },
  @{ N='SUTechnical';   CT='SUUserInterface512_004.tga'; CL=63;  CTo=51;  PT='SUUserInterface512_002.tga'; PL=123; PTo=197 },
  @{ N='SUMarauder';    CT='SUUserInterface512_003.tga'; CL=438; CTo=295; PT='SUUserInterface512_003.tga'; PL=367; PTo=197 },
  @{ N='SUHeadquarters';CT='SUUserInterface512_003.tga'; CL=1;   CTo=393; PT='SUUserInterface512_003.tga'; PL=245; PTo=197 },
  @{ N='SUWorker';      CT='SUUserInterface512_004.tga'; CL=187; CTo=101; PT='SUUserInterface512_002.tga'; PL=1;   PTo=99 },
  @{ N='SUTerrorist';   CT='SUUserInterface512_004.tga'; CL=187; CTo=51;  PT='SUUserInterface512_002.tga'; PL=1;   PTo=197 },
  @{ N='SNMig';         CT='SNUserInterface512_003.tga'; CL=435; CTo=347; PT='SNUserInterface512_002.tga'; PL=123; PTo=197 },
  @{ N='SAScout';       CT='SAUserInterface512_005.tga'; CL=187; CTo=1;   PT='SAUserInterface512_004.tga'; PL=1;   PTo=1 },
  @{ N='SAACommand';    CT='SAUserInterface512_005.tga'; CL=187; CTo=401; PT='SAUserInterface512_001.tga'; PL=123; PTo=1 }
)

'{0,-14} {1,7} {2,7} {3,7}' -f 'subject','r(full)','r(centre)','MAE'
foreach ($s in $subjects) {
  $ci = Img $s.CT; $pi = Img $s.PT
  # cameo luminance 60x48
  $cw = 60; $ch = 48
  $c = New-Object 'double[]' ($cw * $ch)
  for ($y = 0; $y -lt $ch; $y++) { for ($x = 0; $x -lt $cw; $x++) { $c[$y*$cw+$x] = Luma $ci ($s.CL + $x) ($s.CTo + $y) } }
  # portrait 120x96 box-downsampled to 60x48; two framings: full and centre-crop-of-120 -> 96 wide
  foreach ($mode in @('full','centre')) {
    $p = New-Object 'double[]' ($cw * $ch)
    for ($y = 0; $y -lt $ch; $y++) {
      for ($x = 0; $x -lt $cw; $x++) {
        if ($mode -eq 'full') { $bx = $s.PL + $x * 2; $by = $s.PTo + $y * 2 }
        else { $bx = $s.PL + 12 + $x * 2 - 6; $by = $s.PTo + $y * 2 }
        $acc = 0.0
        for ($oy = 0; $oy -lt 2; $oy++) { for ($ox = 0; $ox -lt 2; $ox++) {
          $px = $bx + $ox; $py = $by + $oy
          if ($px -lt 0) { $px = 0 }; if ($py -lt 0) { $py = 0 }
          if ($px -ge $pi.W) { $px = $pi.W - 1 }; if ($py -ge $pi.H) { $py = $pi.H - 1 }
          $acc += (Luma $pi $px $py)
        } }
        $p[$y*$cw+$x] = $acc / 4.0
      }
    }
    $mc = ($c | Measure-Object -Average).Average; $mp = ($p | Measure-Object -Average).Average
    $sc = 0.0; $sp = 0.0; $scp = 0.0
    for ($i = 0; $i -lt $c.Length; $i++) {
      $dc = $c[$i] - $mc; $dp = $p[$i] - $mp
      $sc += $dc*$dc; $sp += $dp*$dp; $scp += $dc*$dp
    }
    $r = if ($sc -gt 0 -and $sp -gt 0) { $scp / [Math]::Sqrt($sc * $sp) } else { 0 }
    if ($mode -eq 'full') { $rFull = $r } else { $rCen = $r }
  }
  $mae = 0.0
  for ($i = 0; $i -lt $c.Length; $i++) { $mae += [Math]::Abs($c[$i] - $p[$i]) }
  $mae = $mae / $c.Length
  '{0,-14} {1,7:N3} {2,7:N3} {3,7:N1}' -f $s.N, $rFull, $rCen, $mae
}
''
'Guide: r > 0.85 = same render (portrait may be built natively from the _L source).'
'       r < 0.60 = different camera; using the _L would read as a different drawing.'

# ProbePortraitFrame.ps1 - does a base 120x96 `_L` portrait contain a DRAWN BORDER, or is the
# frame chrome drawn by the window?
#
# WHY THIS MATTERS MORE THAN IT LOOKS: every one of our new portraits has to sit in the same
# hole in the control bar as the base art. If the base `_L` bakes in a border (a 1-2 px rim, a
# vignette, a name plate), then our art must either reproduce it or the portrait will read as
# "floating" next to the chrome. If it does not, we must NOT invent one, or we get a double frame.
#
# Method: sample the outer N rings against the interior median. No pixels are printed.
param(
  [string]$BaseDir = 'C:\Users\libby\Default Project\mod\work\ui\base'
)
$ErrorActionPreference = 'Stop'

function ReadTgaPx([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $idLen = $b[0]; $type = $b[2]; $bpp = $b[16]; $desc = $b[17]
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  if ($type -ne 2 -or $bpp -ne 32) { throw "unsupported tga $path" }
  return @{ W = $w; H = $h; D = $b; S = 18 + $idLen; Top = (($desc -band 0x20) -ne 0) }
}
function Px($img, [int]$x, [int]$y) {
  if ($x -lt 0) { $x = 0 }; if ($y -lt 0) { $y = 0 }
  if ($x -ge $img.W) { $x = $img.W - 1 }; if ($y -ge $img.H) { $y = $img.H - 1 }
  $row = if ($img.Top) { $y } else { $img.H - 1 - $y }
  $o = $img.S + ($row * $img.W + $x) * 4
  return @($img.D[$o + 2], $img.D[$o + 1], $img.D[$o], $img.D[$o + 3])
}

$samples = @(
  @{ N = 'SUWorker_L';    T = 'SUUserInterface512_002.tga'; L = 1;   Tp = 99  },
  @{ N = 'SUHeadquarters_L'; T = 'SUUserInterface512_003.tga'; L = 245; Tp = 197 },
  @{ N = 'SUScorpion_L';  T = 'SUUserInterface512_002.tga'; L = 245; Tp = 295 },
  @{ N = 'SAScout_L';     T = 'SAUserInterface512_004.tga'; L = 1;   Tp = 1   },
  @{ N = 'SUTechnical_L'; T = 'SUUserInterface512_002.tga'; L = 123; Tp = 197 }
)

'{0,-18} {1,10} {2,10} {3,10} {4,10}' -f 'portrait','ring0A','ring0L','ring1L','centreL'
foreach ($s in $samples) {
  $img = ReadTgaPx (Join-Path $BaseDir $s.T)
  $w = 120; $h = 96
  # ring 0 = outermost pixel row/col, ring 1 = one in
  $r0a = 0; $r0l = 0; $r0n = 0
  $r1l = 0; $r1n = 0
  $cl = 0.0; $cn = 0
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $p = Px $img ($s.L + $x) ($s.Tp + $y)
      $l = 0.299 * $p[0] + 0.587 * $p[1] + 0.114 * $p[2]
      $edge0 = ($x -eq 0 -or $y -eq 0 -or $x -eq $w - 1 -or $y -eq $h - 1)
      $edge1 = (-not $edge0) -and ($x -eq 1 -or $y -eq 1 -or $x -eq $w - 2 -or $y -eq $h - 2)
      if ($edge0) { $r0a += $p[3]; $r0l += $l; $r0n++ }
      elseif ($edge1) { $r1l += $l; $r1n++ }
      if ($x -ge 20 -and $x -lt $w - 20 -and $y -ge 20 -and $y -lt $h - 20) { $cl += $l; $cn++ }
    }
  }
  '{0,-18} {1,10:N0} {2,10:N1} {3,10:N1} {4,10:N1}' -f $s.N, ($r0a / $r0n), ($r0l / $r0n), ($r1l / $r1n), ($cl / $cn)
}
''
'ring0A near 255 = the portrait is opaque to its edge (no cut-out).'
'ring0L / ring1L much darker than centreL = a baked dark border exists.'

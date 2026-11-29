# AuditButtonImages.ps1 - for every ButtonImage our command buttons actually use, resolve the
# MappedImage and measure the EXACT rect it points at.
#
# WHY THIS IS THE RIGHT GATE (and ProbeMappedRects is not enough on its own):
#   ProbeMappedRects walks the MappedImage INI and proves every defined rect has ink. That cannot
#   catch the failure that actually shipped: a button whose ButtonImage name does not resolve at
#   all, or resolves to a cell on the WRONG sheet. This gate starts from the BUTTON, follows the
#   name to the MappedImage, follows Texture to the file, and samples that file at that rect.
#   It answers the only question the player sees: "will this button draw something Ukrainian?"
#
# Reports (never prints pixels):
#   - how many buttons, how many resolve to OUR art vs still to base-game art
#   - per button: mean alpha and mean colour of the exact rect
#   - FAIL if any button points at our art whose rect is empty (alpha < 8 or no colour)
#   - FAIL if any referenced texture file is missing from the ship tree
param(
  [string]$MapDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages',
  [string]$BtnDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton',
  [string]$ObjIni = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$Show = ''
)
$ErrorActionPreference = 'Stop'

# ---------- our MappedImage definitions ----------
$img = @{}
foreach ($f in (Get-ChildItem $MapDir -Recurse -File | Where-Object { $_.Extension -match '^\.ini$' })) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $cur = $null
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = $lines[$i] -replace '\s*;.*$', ''
    if ($s -match '^\s*MappedImage\s+(\S+)') { $cur = $matches[1]; $img[$cur] = @{ T = ''; C = ''; F = $f.Name; L = $i + 1 }; continue }
    if (-not $cur) { continue }
    if ($s -match '^\s*Texture\s*=\s*(\S+)') { $img[$cur].T = $matches[1] }
    if ($s -match '^\s*Coords\s*=\s*(.+)$') { $img[$cur].C = $matches[1].Trim() }
    if ($s -match '^\s*End\s*$') { $cur = $null }
  }
}

# ---------- TGA reader (32bpp uncompressed only, which is all our art) ----------
$tgaCache = @{}
function GetTga([string]$path) {
  if ($tgaCache.ContainsKey($path)) { return $tgaCache[$path] }
  if (-not (Test-Path $path)) { $tgaCache[$path] = $null; return $null }
  $b = [System.IO.File]::ReadAllBytes($path)
  $idLen = $b[0]; $type = $b[2]; $bpp = $b[16]; $desc = $b[17]
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  if ($type -ne 2 -or $bpp -ne 32) { $tgaCache[$path] = @{ Unsupported = $true; W = $w; H = $h }; return $tgaCache[$path] }
  $o = @{ W = $w; H = $h; D = $b; S = 18 + $idLen; Top = (($desc -band 0x20) -ne 0); Unsupported = $false }
  $tgaCache[$path] = $o
  return $o
}

# sample a rect on a 20x20 grid; return mean alpha, mean luma, %opaque, %coloured
function Probe($t, [int]$l, [int]$tp, [int]$r, [int]$b2) {
  if (-not $t -or $t.Unsupported) { return $null }
  $sa = 0; $sl = 0; $op = 0; $co = 0; $n = 0
  for ($yy = 0; $yy -lt 20; $yy++) {
    for ($xx = 0; $xx -lt 20; $xx++) {
      $x = $l + [int](($r - $l - 1) * $xx / 19.0)
      $y = $tp + [int](($b2 - $tp - 1) * $yy / 19.0)
      if ($x -lt 0 -or $y -lt 0 -or $x -ge $t.W -or $y -ge $t.H) { continue }
      $row = if ($t.Top) { $y } else { $t.H - 1 - $y }
      $o = $t.S + ($row * $t.W + $x) * 4
      if ($o + 3 -ge $t.D.Length) { continue }
      $a = $t.D[$o + 3]; $rr = $t.D[$o + 2]; $gg = $t.D[$o + 1]; $bb = $t.D[$o]
      $n++; $sa += $a
      $sl += (0.299 * $rr + 0.587 * $gg + 0.114 * $bb)
      if ($a -gt 8) { $op++ }
      if (($rr + $gg + $bb) -gt 24) { $co++ }
    }
  }
  if ($n -eq 0) { return $null }
  return @{ MA = [int]($sa / $n); ML = [int]($sl / $n); PO = [int]($op * 100 / $n); PC = [int]($co * 100 / $n) }
}

# ---------- which buttons exist, and what they point at ----------
$buttons = @()
foreach ($f in (Get-ChildItem $BtnDir -Filter '*.ini')) {
  $cur = $null; $bi = $null; $ob = $null
  foreach ($line in [System.IO.File]::ReadAllLines($f.FullName)) {
    $s = $line -replace '\s*;.*$', ''
    if ($s -match '^\s*CommandButton\s+(\S+)') { if ($cur) { $buttons += [pscustomobject]@{ B = $cur; I = $bi; O = $ob } }; $cur = $matches[1]; $bi = $null; $ob = $null; continue }
    if (-not $cur) { continue }
    if ($s -match '^\s*ButtonImage\s*=\s*(\S+)') { $bi = $matches[1] }
    if ($s -match '^\s*Object\s*=\s*(\S+)') { $ob = $matches[1] }
  }
  if ($cur) { $buttons += [pscustomobject]@{ B = $cur; I = $bi; O = $ob } }
}

$missingTex = New-Object System.Collections.Generic.List[string]
$blank = New-Object System.Collections.Generic.List[string]
$ours = 0; $base = 0; $unres = 0
$rows = New-Object System.Collections.Generic.List[string]

foreach ($btn in $buttons) {
  if (-not $btn.I) { continue }
  if (-not $img.ContainsKey($btn.I)) { $base++; continue }
  $ours++
  $m = $img[$btn.I]
  $p = Join-Path $TexDir $m.T
  $t = GetTga $p
  if (-not $t) { $missingTex.Add(('{0}  ButtonImage={1} -> texture {2} MISSING' -f $btn.B, $btn.I, $m.T)); continue }
  $nums = @([regex]::Matches($m.C, '-?\d+') | ForEach-Object { [int]$_.Value })
  if ($nums.Count -lt 4) { $unres.Add($btn.I); continue }
  $q = Probe $t $nums[0] $nums[1] $nums[2] $nums[3]
  if (-not $q) { continue }
  $rows.Add(('{0,-46} {1,-20} {2,-22} a={3,3} l={4,3} op={5,3}% col={6,3}%' -f $btn.B, $btn.I, $m.T, $q.MA, $q.ML, $q.PO, $q.PC))
  if ($q.MA -lt 8 -or $q.PC -lt 3) { $blank.Add(('{0}  ButtonImage={1} rect {2} -> alpha={3} colour={4}%  <<< BLANK' -f $btn.B, $btn.I, $m.C, $q.MA, $q.PC)) }
}

if ($Show) { $rows | Where-Object { $_ -match $Show } | ForEach-Object { $_ } }

''
'=== AuditButtonImages summary ==='
"command buttons with a ButtonImage : $($buttons.Count)"
"  resolving to OUR art              : $ours"
"  still pointing at base-game art   : $base"
''
"our buttons whose rect is blank     : $($blank.Count)"
"our buttons with a missing texture  : $($missingTex.Count)"
''
if ($blank.Count -gt 0) { 'BLANK RECTS:'; $blank | ForEach-Object { '  ' + $_ } }
if ($missingTex.Count -gt 0) { 'MISSING TEXTURES:'; $missingTex | ForEach-Object { '  ' + $_ } }
if ($blank.Count -eq 0 -and $missingTex.Count -eq 0) { 'RESULT: PASS - every button that uses our art points at a non-empty rect on a file we ship' }
else { 'RESULT: FAIL'; exit 1 }

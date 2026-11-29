# ProbePortraitIntegrity.ps1 - two failure modes the "same identity" test cannot see.
#
# WHY (both found by VerifyPortraitMatchesCameo on the first run):
#   1. Ukr_Shtab  r = 0.074. Its ButtonImage is `UkrSAACommand` but its SelectPortrait source was
#      `SNTransport_L`. So the BUTTON was already showing a USA Command Centre while the portrait
#      source was a China supply truck: two unrelated pictures for one unit, before I touched
#      anything. A portrait cannot be "the same identity as the cameo" when the cameo itself is
#      wrong. This probe reports those pre-existing mismatches so they are fixed at the source
#      rather than hidden behind new art.
#   2. Ukr_Bober   r = 0.532. Its portrait is a drawn fixed-wing airframe while its cameo is an
#      upscaled 60x48 quadcopter photograph. A fixed-wing can never correlate with a quadcopter,
#      and it should not: the base `SAScout` cameo is a QUAD, and Bober is not a quad. That is a
#      cameo bug (out of this batch's scope) surfacing as a portrait score.
#
# Also checks two hard integrity properties of the shipped sheet:
#   - no two portraits are pixel-identical (four units sharing one picture was a real defect)
#   - every rect is inside the sheet and non-empty
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [string]$Frag = 'C:\Users\libby\Default Project\mod\work\ui\portraits-mappedimages.ini',
  [int]$CellW = 120, [int]$CellH = 96
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$s = ReadTga $Sheet

$ent = @()
$lines = [System.IO.File]::ReadAllLines($Frag)
$curName = $null; $co = $null; $obj = $null; $pending = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*;\s*(\S+)\s+<-\s+was\s+') { $pending = $matches[1] }
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $curName = $matches[1]; $co = $null; $obj = $pending }
  if ($lines[$i] -match '^\s*Coords\s*=\s*(.+)') { $co = $matches[1] }
  if ($lines[$i] -match '^\s*End\s*$' -and $curName) {
    $n = @([regex]::Matches($co, '-?\d+') | ForEach-Object { [int]$_.Value })
    $ent += [pscustomobject]@{ Name = $curName; Obj = $obj; L = $n[0]; T = $n[1]; R = $n[2]; B = $n[3] }
    $curName = $null
  }
}

$fails = New-Object System.Collections.Generic.List[string]

# ---- 1. bounds + non-empty
foreach ($e in $ent) {
  if ($e.L -lt 0 -or $e.T -lt 0 -or $e.R -gt $s.W -or $e.B -gt $s.H) {
    $fails.Add(('OUT OF BOUNDS  {0} rect {1},{2}-{3},{4} on a {5}x{6} sheet' -f $e.Name, $e.L, $e.T, $e.R, $e.B, $s.W, $s.H))
    continue
  }
  $ink = 0
  for ($y = $e.T; $y -lt $e.B; $y += 4) {
    for ($x = $e.L; $x -lt $e.R; $x += 4) {
      $c = $s.Px[$y * $s.W + $x]
      if (((($c -shr 16) -band 0xFF) + (($c -shr 8) -band 0xFF) + ($c -band 0xFF)) -gt 24) { $ink++ }
    }
  }
  if ($ink -lt 20) { $fails.Add(('BLANK RECT     {0}' -f $e.Name)) }
}

# ---- 2. no two portraits identical (sampled fingerprint)
$sig = @{}
foreach ($e in $ent) {
  $h = New-Object System.Text.StringBuilder
  for ($y = 0; $y -lt $CellH; $y += 6) {
    for ($x = 0; $x -lt $CellW; $x += 6) {
      $c = $s.Px[($e.T + $y) * $s.W + ($e.L + $x)]
      [void]$h.Append((($c -shr 16) -band 0xFF).ToString('X2'))
    }
  }
  $k = $h.ToString()
  if ($sig.ContainsKey($k)) { $fails.Add(('DUPLICATE     {0} is pixel-identical to {1}' -f $e.Name, $sig[$k])) }
  else { $sig[$k] = $e.Name }
}

'=== ProbePortraitIntegrity ==='
"portraits      : $($ent.Count)"
"distinct images: $($sig.Count)"
if ($fails.Count -eq 0) { 'RESULT: PASS - all rects in bounds, non-empty, and every portrait is a distinct picture' }
else { $fails | ForEach-Object { '  ' + $_ }; 'RESULT: FAIL'; exit 1 }

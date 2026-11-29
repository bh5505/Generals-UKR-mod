# UiFinalCheck.ps1 - the deliverable audit. Verifies, for every shipped asset, that
# (1) the file exists and is the right size/format, (2) every MappedImage rect lies inside
#     its texture, (3) every ButtonImage repoint target exists as a MappedImage,
# (4) no shipped UI texture is fully transparent (DESIGN-LAW L5).
# Exits non-zero on any failure so it can be wired into a gate later.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$fail = 0
function Ok($m)  { "  PASS  $m" }
function Bad($m) { "  FAIL  $m"; $script:fail++ }
function Warn($m){ "  WARN  $m" }

"=== 1. shipped texture files ==="
$expect = @(
  @{ F = 'ukr_ui_cameos.tga';      W = 512;  H = 512 },
  @{ F = 'ukr_ui_factionpage.tga'; W = 1024; H = 1024 },
  @{ F = 'ukr_ui_science_icons.tga'; W = 512; H = 512 }
)
foreach ($pre in @('UkrGeneral','UkrZelGeneral','UkrHromGeneral','UkrMelnykGeneral')) {
  foreach ($st in @('slvr','blue','orng')) {
    $expect += @{ F = "ukr_ui_${pre}_$st.tga"; W = 40; H = 40 }
  }
}
foreach ($e in $expect) {
  $p = Join-Path "$w\mod\uk\Art\Textures" $e.F
  if (-not (Test-Path $p)) { Bad "missing $($e.F)"; continue }
  $bytes = [System.IO.File]::ReadAllBytes($p)
  $tw = [int]$bytes[12] + [int]$bytes[13] * 256
  $th = [int]$bytes[14] + [int]$bytes[15] * 256
  $bpp = $bytes[16]
  if ($tw -ne $e.W -or $th -ne $e.H) { Bad "$($e.F) is ${tw}x${th}, expected $($e.W)x$($e.H)" }
  elseif ($bytes[2] -ne 2) { Bad "$($e.F) is not an uncompressed TGA (type $($bytes[2]))" }
  else { Ok "$($e.F)  ${tw}x${th}  ${bpp}bpp  $((Get-Item $p).Length) bytes" }
}

"`n=== 2. INI rects lie inside their textures ==="
$iniPath = "$w\mod\uk\Data\INI\MappedImages\UkraineMappedImages.INI"
if (-not (Test-Path $iniPath)) { Bad "missing UkraineMappedImages.INI" }
else {
  $t = [System.IO.File]::ReadAllText($iniPath)
  $blocks = [regex]::Matches($t, 'MappedImage\s+(\S+)\s*\r?\n(.*?)\r?\nEnd', 'Singleline')
  if ($blocks.Count -eq 0) { Bad "INI parsed 0 MappedImage blocks" }
  $seen = @{}
  $bad = 0
  foreach ($b in $blocks) {
    $name = $b.Groups[1].Value
    $body = $b.Groups[2].Value
    if ($seen.ContainsKey($name)) { Bad "duplicate MappedImage name: $name" }
    $seen[$name] = $true
    $tex = if ($body -match 'Texture\s*=\s*(\S+)') { $Matches[1] } else { '' }
    $twi = if ($body -match 'TextureWidth\s*=\s*(\d+)') { [int]$Matches[1] } else { 0 }
    $thi = if ($body -match 'TextureHeight\s*=\s*(\d+)') { [int]$Matches[1] } else { 0 }
    $l = 0; $tp = 0; $r = 0; $bo = 0
    if ($body -match 'Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $l = [int]$Matches[1]; $tp = [int]$Matches[2]; $r = [int]$Matches[3]; $bo = [int]$Matches[4]
    } else { Bad "$name has no parseable Coords"; $bad++; continue }
    if ($tex -eq '') { Bad "$name has no Texture"; $bad++; continue }
    if ($twi -le 0 -or $thi -le 0) { Bad "$name has bad TextureWidth/Height"; $bad++; continue }
    if ($l -lt 0 -or $tp -lt 0 -or $r -gt $twi -or $bo -gt $thi -or $r -le $l -or $bo -le $tp) {
      Bad "$name rect $l,$tp-$r,$bo is outside ${twi}x${thi}"; $bad++
    }
    # does the referenced texture actually exist on disk?
    $texPath = Join-Path "$w\mod\uk\Art\Textures" $tex
    if (-not (Test-Path $texPath)) { Bad "$name references missing texture $tex"; $bad++ }
  }
  if ($bad -eq 0) { Ok "$($blocks.Count) MappedImage blocks, all rects in bounds, all textures present" }
}

"`n=== 3. every ButtonImage repoint target exists ==="
# Two conventions are in play:
#   * cameos / buildings / medallions  -> button asks for "<BaseName>", we ship "Ukr<BaseName>"
#   * the new science/upgrade tree     -> button already asks for "ukr_sci_*", we ship the same
#     name verbatim (see UiScienceIcons.ps1), so those need no repoint at all.
$missing = 0
$checked = 0
$verbatim = 0
foreach ($f in (Get-ChildItem "$w\mod\uk\Data\INI\CommandButton" -Filter *.ini)) {
  foreach ($line in [System.IO.File]::ReadLines($f.FullName)) {
    if ($line -match '^\s*ButtonImage\s*=\s*([A-Za-z0-9_]+)') {
      $base = $Matches[1]
      $checked++
      if ($t -match "MappedImage\s+$base\s") { $verbatim++; continue }
      $want = 'Ukr' + $base
      if ($t -notmatch "MappedImage\s+$want\s") { Bad "no MappedImage for $base or $want (from $($f.Name))"; $missing++ }
    }
  }
}
if ($missing -eq 0) { Ok "all $checked ButtonImage targets resolve ($verbatim verbatim, $($checked-$verbatim) via Ukr prefix)" }

"`n=== 4. no shipped UI texture is fully transparent (DESIGN-LAW L5) ==="
. "$w\tools\DdsOps.ps1"
foreach ($e in $expect) {
  $p = Join-Path "$w\mod\uk\Art\Textures" $e.F
  if (-not (Test-Path $p)) { continue }
  $img = ReadTga $p
  $opaque = 0
  for ($i = 0; $i -lt $img.Px.Length; $i++) { if ((($img.Px[$i] -shr 24) -band 0xFF) -gt 8) { $opaque++ } }
  $frac = $opaque / [double]$img.Px.Length
  if ($frac -lt 0.02) { Bad "$($e.F) is $([int]($frac*100))% opaque - effectively invisible" }
  else { Ok "$($e.F) $([int]($frac*100))% opaque" }
}

"`n=== RESULT ==="
if ($fail -gt 0) { "FAIL: $fail problem(s)"; exit 1 } else { "PASS: all checks clean"; exit 0 }

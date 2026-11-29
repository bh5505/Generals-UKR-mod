# CheckMappedImageRects.ps1 - every MappedImage's Coords must fit inside its texture's real size.
#
# WHY: MappedImage definitions are parsed by the ControlBar, which loads BEFORE objects. A rect that
# runs past the texture, or a texture that is absent, is not a cosmetic problem - the load can throw
# and the whole mod dies at init with the generic "serious error". `UiFinalCheck` reported "93 rects in
# bounds", but it compared rects against a *declared* size in a manifest, not against the actual TGA on
# disk. This reads the real header of every referenced texture.
param(
  [string]$MapDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages',
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'
)
$ErrorActionPreference = 'Stop'

function ReadTgaSize([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  if ($b.Length -lt 18) { return $null }
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  return @($w, $h)
}
function ReadDdsSize([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  if ($b.Length -lt 128) { return $null }
  $h = [BitConverter]::ToInt32($b, 12)
  $w = [BitConverter]::ToInt32($b, 16)
  return @($w, $h)
}

# BUG FIXED 2026-11-29 (integrator): this glob had NO -Recurse. Every MappedImage definition
# lives in MappedImages\HandCreated\ (that is the only directory the engine reads - see
# CheckMappedImageLoadPath.ps1), so the non-recursive glob returned ZERO files. The gate then
# reported "images with a real texture: 0 / FAILURES: 0 / RESULT: PASS" - a check that was
# green because it examined nothing, while 203 real blocks went unmeasured. This is the same
# class as CheckBlockNesting, which "could never fail" (mod\work\FOUR-BLIND-GATES.md).
# A gate that reads no input must be an ERROR, not a PASS - guarded below.
$files = @(Get-ChildItem $MapDir -Recurse -File -Filter '*.ini' -ErrorAction SilentlyContinue) +
         @(Get-ChildItem $MapDir -Recurse -File -Filter '*.INI' -ErrorAction SilentlyContinue)
$files = @($files | Sort-Object FullName -Unique)
if ($files.Count -eq 0) {
  "ERROR: no .ini files found under $MapDir (recursive). A gate with no input cannot report PASS."
  'RESULT: FAIL'; exit 1
}
$fails = New-Object System.Collections.Generic.List[string]
$n = 0

foreach ($f in $files) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $cur = $null; $tex = ''; $coords = ''; $lineNo = 0
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = $lines[$i] -replace '\s*;.*$', ''
    if ($s -match '^\s*MappedImage\s+(\S+)') { $cur = $matches[1]; $tex = ''; $coords = ''; $lineNo = $i + 1; continue }
    if (-not $cur) { continue }
    if ($s -match '^\s*Texture\s*=\s*(\S+)') { $tex = $matches[1] }
    if ($s -match '^\s*Coords\s*=\s*(.+)$') { $coords = $matches[1].Trim() }
    if ($s -match '^\s*End\s*$') {
      if (-not $tex) { $fails.Add(('{0}:{1}  {2}  NO Texture field' -f $f.Name, $lineNo, $cur)); $cur = $null; continue }
      $p = Join-Path $TexDir $tex
      if (-not (Test-Path $p)) {
        # is it in the base archives? base-game chrome is allowed
        $fails.Add(('{0}:{1}  {2}  texture MISSING: {3}' -f $f.Name, $lineNo, $cur, $tex))
        $cur = $null; continue
      }
      $n++
      $dim = if ($tex -match '\.tga$') { ReadTgaSize $p } else { ReadDdsSize $p }
      if (-not $dim) { $fails.Add(('{0}:{1}  {2}  unreadable texture {3}' -f $f.Name, $lineNo, $cur, $tex)); $cur = $null; continue }
      $tw = $dim[0]; $th = $dim[1]
      if ($coords) {
        # Coords = Left:Top:Right:Bottom   (retail uses colons)
        $nums = @([regex]::Matches($coords, '-?\d+') | ForEach-Object { [int]$_.Value })
        if ($nums.Count -ge 4) {
          $l = $nums[0]; $t = $nums[1]; $r = $nums[2]; $b2 = $nums[3]
          if ($l -lt 0 -or $t -lt 0 -or $r -gt $tw -or $b2 -gt $th -or $r -le $l -or $b2 -le $t) {
            $fails.Add(('{0}:{1}  {2}  rect {3} outside {4}x{5} ({6})' -f $f.Name, $lineNo, $cur, $coords, $tw, $th, $tex))
          }
        } else {
          $fails.Add(('{0}:{1}  {2}  Coords unparseable: {3}' -f $f.Name, $lineNo, $cur, $coords))
        }
      }
      $cur = $null
    }
  }
}

''
'=== CheckMappedImageRects summary ==='
"images with a real texture: $n"
"FAILURES                  : $($fails.Count)"
$fails | Sort-Object -Unique | Select-Object -First 30 | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }

# CheckMappedImageTextureSize.ps1 - a MappedImage's DECLARED size must equal the texture's REAL header size.
#
# WHY THIS INVARIANT IS REAL (measured from engine source, not assumed)
# ---------------------------------------------------------------------
#   Image.cpp:48-49   "TextureWidth"  -> INI::parseInt -> , offsetof(Image, m_textureSize.x)
#                     "TextureHeight" -> INI::parseInt -> , offsetof(Image, m_textureSize.y)
#   Image.cpp:85-95   the Coords are divided by m_textureSize to produce the UV rectangle:
#                       uv.lo.x = left   / textureSize->x
#                       uv.hi.x = right  / textureSize->x
#   Image.cpp:100-104 the on-screen size is (right-left, bottom-top) in PIXELS.
#
#   So TextureWidth/Height is not decoration and not a hint: it is the DIVISOR that normalises
#   the pixel Coords into 0..1 UV space. A quad drawn at (right-left) pixels wide, sampling
#   [left/Wd .. right/Wd] of the texture, is only correct when Wd == the real texture width.
#
#   If declared > actual, the UV window is too narrow -> the subject is drawn LARGE and cropped
#   at the edge. If declared < actual, the UV window is too wide -> neighbouring atlas cells
#   bleed in. Neither throws, neither writes a crash file, and no existing gate looks at it.
#   That is precisely the "silent, wrong, and green" class this project keeps finding.
#
#   Verified exhaustively: a grep of the whole engine source for writes to m_textureSize returns
#   ONLY Image.cpp:146-147 (the constructor zeroing it) and the two INI field registrations
#   above. Nothing ever re-derives it from the loaded DDS/TGA header. The declaration is
#   authoritative, therefore the declaration is what has to be checked against the file.
#
# WHAT THIS GATE DOES *NOT* CLAIM
#   The declared size being LARGER than the Coords extent is normal and correct - a 64x64 master
#   with a 0,0,48,48 crop is exactly the right way to build a 48px icon. This gate does not
#   object to that. It only objects when the declaration disagrees with the actual file.
#
# HISTORY
#   Added 2026-11-29 after the orchestrator reported, wrongly, that the shipped portraits had a
#   live out-of-bounds read. They did not; the tree was consistent (203/203 blocks). The false
#   report is recorded in mod\work\review-ring\ROUND6-REVIEW-RECORD.md and in
#   mod\work\review-ring\INTEGRATOR-2026-11-29-ROUND6.md. The gate was kept because the
#   invariant is worth guarding, NOT because a bug was found. It has never fired on this tree.
#
# Pure ASCII only (PowerShell 5.1 requirement for this project).
param(
  [string]$MapDir  = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages',
  [string]$TexDir  = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  # Array CLI args arrive comma-joined on this build; normalise with -split ','.
  [string]$ExtraTexDir = '',
  [switch]$SelfTest,
  [switch]$Quiet
)
$ErrorActionPreference = 'Stop'

# --------------------------------------------------------------------------------------------
# Self-test: injects broken inputs through the REAL code path (recursive invocation of this
# same script) and asserts the verdict. A check that has never failed is not a check.
# --------------------------------------------------------------------------------------------
if ($SelfTest) {
  $base = Join-Path $env:TEMP ('mits_' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
  New-Item -ItemType Directory -Force $base | Out-Null

  function Write-Tga([string]$path, [int]$w, [int]$h) {
    $n = [Math]::Max(18, 18 + ($w * $h * 4))
    $b = New-Object byte[] $n
    $b[2] = 2                                  # uncompressed true-colour
    $b[12] = [byte]($w -band 0xFF); $b[13] = [byte](($w -shr 8) -band 0xFF)
    $b[14] = [byte]($h -band 0xFF); $b[15] = [byte](($h -shr 8) -band 0xFF)
    $b[16] = 32                                # bits per pixel
    $b[17] = 8                                 # descriptor: 8 alpha bits
    [System.IO.File]::WriteAllBytes($path, $b)
  }

  $results = @()
  # NOTE (2026-11-29, cost me one run): this function must read its OWN parameters, not
  # $script:expect. A nested function on PowerShell 5.1 does not reliably see the enclosing
  # scope's variables - the first version of this harness passed a local $expect and then
  # reported $script:expect, which was always $null, so all five cases printed expect= .
  # That is the documented trap in AGENTS.md section 1; the "fixed 0 files" tell has an
  # analogue here: "expect= (blank)" on every row.
  function Run-Case([string]$name, [string]$expect) {
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath `
             -MapDir (Join-Path $script:base 'maps') -TexDir (Join-Path $script:base 'tex') -Quiet 2>&1
    $resLine = ($out | Select-String 'RESULT:\s*(\w+)') | Select-Object -Last 1
    $got = if ($resLine) { $resLine.Matches[0].Groups[1].Value } else { 'NORESULT' }
    $script:results += [pscustomobject]@{ Case = $name; Expect = $expect; Got = $got; Ok = ($got -eq $expect) }
  }

  # ---- case 1: consistent -> must PASS ------------------------------------------------
  $script:base = $base
  Remove-Item (Join-Path $base 'maps'), (Join-Path $base 'tex') -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force (Join-Path $base 'maps') | Out-Null
  New-Item -ItemType Directory -Force (Join-Path $base 'tex')  | Out-Null
  Write-Tga (Join-Path $base 'tex\t_ok.tga') 64 64
  @('MappedImage t_ok','  Texture = t_ok.tga','  TextureWidth = 64','  TextureHeight = 64','  Coords = 0,0,48,48','End') |
    Set-Content (Join-Path $base 'maps\a.ini') -Encoding ASCII
  Run-Case 'consistent 64 declared / 64 actual' 'PASS'

  # ---- case 2: declared != actual -> must FAIL -----------------------------------------
  Remove-Item (Join-Path $base 'maps'), (Join-Path $base 'tex') -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force (Join-Path $base 'maps') | Out-Null
  New-Item -ItemType Directory -Force (Join-Path $base 'tex')  | Out-Null
  Write-Tga (Join-Path $base 'tex\t_bad.tga') 48 48
  @('MappedImage t_bad','  Texture = t_bad.tga','  TextureWidth = 64','  TextureHeight = 64','  Coords = 0,0,48,48','End') |
    Set-Content (Join-Path $base 'maps\a.ini') -Encoding ASCII
  Run-Case 'declared 64 / actual 48 (the invented bug)' 'FAIL'

  # ---- case 3: texture absent -> must FAIL ---------------------------------------------
  Remove-Item (Join-Path $base 'maps'), (Join-Path $base 'tex') -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force (Join-Path $base 'maps') | Out-Null
  New-Item -ItemType Directory -Force (Join-Path $base 'tex')  | Out-Null
  @('MappedImage t_missing','  Texture = nope.tga','  TextureWidth = 64','  TextureHeight = 64','  Coords = 0,0,48,48','End') |
    Set-Content (Join-Path $base 'maps\a.ini') -Encoding ASCII
  Run-Case 'texture file absent' 'FAIL'

  # ---- case 4: Coords escape the declared size -> must FAIL ----------------------------
  Remove-Item (Join-Path $base 'maps'), (Join-Path $base 'tex') -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force (Join-Path $base 'maps') | Out-Null
  New-Item -ItemType Directory -Force (Join-Path $base 'tex')  | Out-Null
  Write-Tga (Join-Path $base 'tex\t_oob.tga') 64 64
  @('MappedImage t_oob','  Texture = t_oob.tga','  TextureWidth = 64','  TextureHeight = 64','  Coords = 0,0,80,80','End') |
    Set-Content (Join-Path $base 'maps\a.ini') -Encoding ASCII
  Run-Case 'coords 80,80 beyond declared 64x64' 'FAIL'

  # ---- case 5: no input at all -> must FAIL, never PASS (the blind-gate guard) ----------
  Remove-Item (Join-Path $base 'maps'), (Join-Path $base 'tex') -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force (Join-Path $base 'maps') | Out-Null
  New-Item -ItemType Directory -Force (Join-Path $base 'tex')  | Out-Null
  Run-Case 'zero input files (must not PASS)' 'FAIL'

  Remove-Item $base -Recurse -Force -ErrorAction SilentlyContinue

  '=== CheckMappedImageTextureSize SELF-TEST ==='
  foreach ($r in $script:results) {
    '  {0,-8} {1,-44} expect={2,-5} got={3}' -f $(if ($r.Ok) { 'ok' } else { 'BROKEN' }), $r.Case, $r.Expect, $r.Got
  }
  $bad = @($script:results | Where-Object { -not $_.Ok })
  if ($bad.Count -eq 0) { 'RESULT: PASS - all 5 injected cases behaved as required'; exit 0 }
  'RESULT: FAIL - {0} self-test case(s) did not behave' -f $bad.Count
  exit 1
}

# --------------------------------------------------------------------------------------------
# Normal operation
# --------------------------------------------------------------------------------------------
$texDirs = @($TexDir)
if ($ExtraTexDir) {
  foreach ($d in ($ExtraTexDir -split ',')) { if ($d.Trim()) { $texDirs += $d.Trim() } }
}

function Get-TextureSize([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  if ($path -match '(?i)\.tga$') {
    if ($b.Length -lt 18) { return $null }
    $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
    $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
    return @($w, $h)
  }
  if ($path -match '(?i)\.dds$') {
    if ($b.Length -lt 128) { return $null }
    return @([BitConverter]::ToInt32($b, 16), [BitConverter]::ToInt32($b, 12))
  }
  return $null
}

$files = @(Get-ChildItem $MapDir -Recurse -File -Filter '*.ini' -ErrorAction SilentlyContinue) +
         @(Get-ChildItem $MapDir -Recurse -File -Filter '*.INI' -ErrorAction SilentlyContinue)
$files = @($files | Sort-Object FullName -Unique)

# A gate that reads nothing must not be allowed to say PASS. CheckMappedImageRects did exactly
# that for an unknown period because its glob lacked -Recurse.
if ($files.Count -eq 0) {
  "ERROR: no .ini files found under '$MapDir'. A gate with no input cannot report PASS."
  'RESULT: FAIL'
  exit 1
}

$fails    = New-Object System.Collections.Generic.List[string]
$blocks   = 0
$checked  = 0
$unresolved = New-Object System.Collections.Generic.List[string]

foreach ($f in $files) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $cur = $null; $tex = ''; $tw = $null; $th = $null; $coords = ''; $lineNo = 0
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = $lines[$i] -replace '\s*;.*$', ''
    if ($s -match '^\s*MappedImage\s+(\S+)') { $cur = $Matches[1]; $tex = ''; $tw = $null; $th = $null; $coords = ''; $lineNo = $i + 1; continue }
    if (-not $cur) { continue }
    if ($s -match '^\s*Texture\s*=\s*(\S+)')          { $tex = $Matches[1] }
    if ($s -match '^\s*TextureWidth\s*=\s*(-?\d+)')   { $tw = [int]$Matches[1] }
    if ($s -match '^\s*TextureHeight\s*=\s*(-?\d+)')  { $th = [int]$Matches[1] }
    if ($s -match '^\s*Coords\s*=\s*(.+)$')           { $coords = $Matches[1].Trim() }
    if ($s -match '^\s*End\s*$') {
      if ($cur) {
        $blocks++
        $where = '{0}:{1}  {2}' -f $f.Name, $lineNo, $cur
        if (-not $tex) {
          $fails.Add($where + '  NO Texture field')
        }
        else {
          $p = $null
          foreach ($d in $texDirs) {
            $cand = Join-Path $d $tex
            if (Test-Path $cand) { $p = $cand; break }
          }
          if (-not $p) {
            $unresolved.Add($where + '  texture not found in any search dir: ' + $tex)
            $fails.Add($where + '  UNRESOLVED texture: ' + $tex)
          }
          else {
            $dim = Get-TextureSize $p
            if (-not $dim) {
              $fails.Add($where + '  unreadable/unsupported texture: ' + $tex)
            }
            else {
              $aw = $dim[0]; $ah = $dim[1]
              # The invariant. Omitting the declaration is also a defect: m_textureSize stays (0,0),
              # Image.cpp skips the division, and the UVs are left as raw pixel numbers.
              if ($null -eq $tw -or $null -eq $th) {
                $fails.Add($where + '  MISSING TextureWidth/TextureHeight (UV divisor defaults to 0 -> raw pixel coords used as UV): ' + $tex)
              }
              elseif ($tw -ne $aw -or $th -ne $ah) {
                $fails.Add(('{0}  DECLARED {1}x{2} != ACTUAL {3}x{4}  ({5})' -f $where, $tw, $th, $aw, $ah, $tex))
              }
              if ($coords) {
                $nums = @([regex]::Matches($coords, '-?\d+') | ForEach-Object { [int]$_.Value })
                if ($nums.Count -ge 4) {
                  $l = $nums[0]; $t = $nums[1]; $r = $nums[2]; $b2 = $nums[3]
                  $dw = $(if ($tw) { $tw } else { $aw }); $dh = $(if ($th) { $th } else { $ah })
                  if ($l -lt 0 -or $t -lt 0 -or $r -gt $dw -or $b2 -gt $dh -or $r -le $l -or $b2 -le $t) {
                    $fails.Add(('{0}  Coords {1} escape declared {2}x{3} ({4})' -f $where, $coords, $dw, $dh, $tex))
                  }
                }
                else {
                  $fails.Add($where + '  Coords unparseable: ' + $coords)
                }
              }
              else {
                $fails.Add($where + '  NO Coords field')
              }
              $checked++
            }
          }
        }
      }
      $cur = $null
    }
  }
}

if (-not $Quiet) {
  ''
  '=== CheckMappedImageTextureSize summary ==='
  'MappedImage blocks found   : {0}' -f $blocks
  'declaration checked vs file: {0}' -f $checked
  'FAILURES                   : {0}' -f $fails.Count
  $fails | Sort-Object -Unique | Select-Object -First 40 | ForEach-Object { '  ' + $_ }
}
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }

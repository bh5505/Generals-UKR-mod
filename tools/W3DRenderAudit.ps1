# W3DRenderAudit.ps1 - the renderer's surviving job, as a tool.
#
#   -SelfTest      prove the tool's rules fire (incl. injected broken inputs)
#   -Audit         roster-wide geometry audit -> per-subject hash table
#   -ContactSheet  one labelled montage of every audited subject
#   -Render        rasterise one model and assert non-empty, non-uniform output
#
# Why this exists (round 6): an image generator now produces better cameo PICTURES than the
# rasterizer. It cannot tell you that two identities are the SAME MESH. This tool can.
# A cameo made by a generator can silently depict an object that does not exist; a render
# cannot. So the geometry audit is the renderer's live job, and the cameo render is retired.
#
# ASCII only. Never reads an image into an agent's context.
param(
  [switch]$SelfTest,
  [switch]$Audit,
  [switch]$ContactSheet,
  [switch]$Render,
  [string]$Model = '',
  [string]$Identities = 'mod\work\ui\B07-identities.tsv',
  [string]$W3D = 'mod\uk\Art\W3D',
  [string]$OutDir = 'mod\work\review-ring\r6'
)
$ErrorActionPreference = 'Stop'

# ---- project root ------------------------------------------------------------
$script:Root = $PSScriptRoot
$g = 0
while ($g -lt 10 -and -not (Test-Path (Join-Path $script:Root 'tools\W3DRender.ps1'))) {
  $script:Root = Split-Path -Parent $script:Root; $g++
}
if (-not (Test-Path (Join-Path $script:Root 'tools\W3DRender.ps1'))) { throw 'project root not found' }

# =============================================================================
#  GEOMETRY KEY  - a hash over the model bytes with every NAME string masked out.
#  Rationale: our builders clone a donor file and rename it. Two identities built from
#  the same donor therefore differ ONLY in name bytes. Masking names makes those pairs
#  hash equal - which is exactly the fact a cameo must not lie about.
#  Geometry floats are binary, so they survive the mask untouched.
# =============================================================================
function Get-GeomKey {
  param([Parameter(Mandatory=$true)][string]$Path)
  $b = [IO.File]::ReadAllBytes($Path)
  $out = New-Object System.Collections.Generic.List[byte]
  $i = 0
  while ($i -lt $b.Length) {
    $c = $b[$i]
    if ($c -ge 32 -and $c -lt 127) {
      $j = $i
      while ($j -lt $b.Length -and $b[$j] -ge 32 -and $b[$j] -lt 127) { $j++ }
      $runLen = $j - $i
      $nul = ($j -lt $b.Length -and $b[$j] -eq 0)
      if ($runLen -ge 2 -and $nul) { $out.Add(0x01); $i = $j + 1; continue }
      for ($k = $i; $k -lt $j; $k++) { $out.Add($b[$k]) }
      $i = $j
      continue
    }
    $out.Add($c)
    $i++
  }
  $sha = [System.Security.Cryptography.SHA256]::Create()
  return (($sha.ComputeHash($out.ToArray()) | ForEach-Object { $_.ToString('x2') }) -join '')
}

function Get-MeshStats {
  param([Parameter(Mandatory=$true)][string]$Path)
  $b = [IO.File]::ReadAllBytes($Path)
  $meshes = 0; $tris = 0; $verts = 0; $texNames = New-Object System.Collections.Generic.HashSet[string]
  $i = 0
  while ($i -lt ($b.Length - 8)) {
    $id = ([int]$b[$i]) -bor ([int]$b[$i+1] -shl 8) -bor ([int]$b[$i+2] -shl 16) -bor ([int]$b[$i+3] -shl 24)
    $raw = ([int]$b[$i+4]) -bor ([int]$b[$i+5] -shl 8) -bor ([int]$b[$i+6] -shl 16) -bor ([int]$b[$i+7] -shl 24)
    $hasKids = (($raw -band 0x80000000) -ne 0)
    $sz = $raw -band 0x7FFFFFFF
    $base = $id -band 0x7FFFFFFF
    if ($sz -lt 0 -or ($i + 8 + $sz) -gt $b.Length) { break }
    if ($base -eq 0x1F) {
      $o = $i + 8
      $meshes++
      $t = ([int]$b[$o+40]) -bor ([int]$b[$o+41] -shl 8) -bor ([int]$b[$o+42] -shl 16) -bor ([int]$b[$o+43] -shl 24)
      $v = ([int]$b[$o+44]) -bor ([int]$b[$o+45] -shl 8) -bor ([int]$b[$o+46] -shl 16) -bor ([int]$b[$o+47] -shl 24)
      $tris += $t; $verts += $v
    }
    if ($base -eq 0x32) {
      $o = $i + 8; $nm = ''
      while ($o -lt $b.Length -and $b[$o] -ne 0 -and $nm.Length -lt 128) { $nm += [char]$b[$o]; $o++ }
      if ($nm) { [void]$texNames.Add($nm.ToLowerInvariant()) }
    }
    if ($hasKids) { $i += 8 } else { $i += 8 + $sz }
  }
  $o2 = New-Object PSObject
  $o2 | Add-Member -NotePropertyMembers @{
    Meshes = $meshes; Tris = $tris; Verts = $verts; TexCount = $texNames.Count
    TexSet = (($texNames | Sort-Object) -join ' ')
  }
  return $o2
}

function Invoke-Audit {
  param([string]$IdTable, [string]$W3DDir, [string]$Csv)
  $rows = @()
  foreach ($line in [IO.File]::ReadLines($IdTable)) {
    if ($line -match '^id\s' -or $line -match '^\s*$') { continue }
    $p = $line -split "`t"
    $id = $p[0]; $model = $p[2]; $cat = $p[6]
    if (-not $model) { continue }
    $path = Join-Path $W3DDir $model
    if (-not (Test-Path $path)) {
      $rows += [pscustomobject]@{ Id = $id; Model = $model; Cat = $cat; Meshes = 0; Tris = 0; TexCount = 0; GeomKey = 'MISSING'; Bytes = 0; TexSet = '' }
      continue
    }
    $ms = Get-MeshStats $path
    $rows += [pscustomobject]@{
      Id = $id; Model = $model; Cat = $cat
      Meshes = $ms.Meshes; Tris = $ms.Tris; TexCount = $ms.TexCount
      GeomKey = (Get-GeomKey $path).Substring(0, 16)
      Bytes = (Get-Item $path).Length
      TexSet = $ms.TexSet
    }
  }
  return $rows
}

function Show-Duplicates {
  param($Rows)
  $groups = $Rows | Where-Object { $_.GeomKey -ne 'MISSING' } | Group-Object -Property GeomKey | Where-Object { $_.Count -gt 1 }
  foreach ($gr in $groups) {
    $ids = ($gr.Group | ForEach-Object { $_.Id }) -join ' == '
    Write-Host ("    {0}" -f $ids)
    Write-Host ("      geomKey {0}  tris {1}  model {2}" -f $gr.Name, $gr.Group[0].Tris, $gr.Group[0].Model)
    $texes = ($gr.Group | ForEach-Object { $_.TexSet } | Sort-Object -Unique)
    if ($texes.Count -eq 1) {
      Write-Host ("      texture sets: IDENTICAL -> these render as the same object on the battlefield")
    } else {
      Write-Host ("      texture sets: DIFFER ({0} variants) -> same silhouette, different livery" -f $texes.Count)
    }
  }
  $sum = 0
  foreach ($gr in $groups) { $sum += $gr.Count }
  return @{ Groups = $groups.Count; Ids = $sum; Items = $groups }
}

# =============================================================================
#  SELF TEST - every rule gets an input that SHOULD trigger it, and one that should not.
#  A check that has never failed is not a check.
# =============================================================================
function Invoke-SelfTest {
  $pass = 0; $fail = 0
  $tmp = Join-Path $env:TEMP ('r6selftest_' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
  New-Item -ItemType Directory -Force -Path $tmp | Out-Null
  function Check {
    param([string]$Name, [bool]$Ok, [string]$Detail)
    if ($Ok) { Write-Host ("  PASS  " + $Name + "   " + $Detail); $script:stPass++ }
    else { Write-Host ("  FAIL  " + $Name + "   " + $Detail); $script:stFail++ }
  }
  $script:stPass = 0; $script:stFail = 0

  $src = Join-Path $script:W3DRoot $script:KnownModel
  if (-not (Test-Path $src)) { throw ('self-test source missing: ' + $src) }
  $orig = [IO.File]::ReadAllBytes($src)

  Write-Host "=== SELF TEST (geometry key) ==="

  # 1. POSITIVE: a byte-identical copy must hash equal.
  $a = Join-Path $tmp 'a.w3d'
  $b = Join-Path $tmp 'b.w3d'
  [IO.File]::WriteAllBytes($a, $orig)
  [IO.File]::WriteAllBytes($b, $orig)
  Check 'identical bytes -> equal key' ((Get-GeomKey $a) -eq (Get-GeomKey $b)) 'two copies of the same file'

  # 2. CRITICAL: a copy that differs ONLY in name bytes must still hash equal.
  #    This is the T-64/T-72 case. If this test fails, every duplicate finding is a
  #    name artefact and the audit is worthless.
  $by = [byte[]]$orig.Clone()
  $renamed = 0
  for ($i = 0; $i -lt $by.Length - 3; $i++) {
    # rewrite ASCII 'L2' -> 'L1' wherever it appears in a name run (the real rename in the mod)
    if ($by[$i] -eq 0x4C -and $by[$i+1] -eq 0x32) { $by[$i+1] = 0x31; $renamed++ }
  }
  $c = Join-Path $tmp 'c.w3d'
  [IO.File]::WriteAllBytes($c, $by)
  $keyA = Get-GeomKey $a
  $keyC = Get-GeomKey $c
  Check 'name-only rename -> equal key' ($keyA -eq $keyC) ("rewrote {0} 'L2'->'L1' occurrences; geometry untouched" -f $renamed)

  # 3. NEGATIVE: a real geometry change must change the key.
  #    Flip a float in the vertex block. The mask must NOT swallow geometry.
  $bd = [byte[]]$orig.Clone()
  $meshAt = -1
  for ($i = 0; $i -lt ($bd.Length - 8); $i++) {
    $id = ([int]$bd[$i]) -bor ([int]$bd[$i+1] -shl 8) -bor ([int]$bd[$i+2] -shl 16) -bor ([int]$bd[$i+3] -shl 24)
    if (($id -band 0x7FFFFFFF) -eq 0x02) { $meshAt = $i; break }
  }
  if ($meshAt -lt 0) {
    Check 'geometry change -> different key' $false 'no 0x02 vertex chunk found'
  } else {
    $bd[$meshAt + 10] = [byte](($bd[$meshAt + 10] + 97) -band 0xFF)
    $d = Join-Path $tmp 'd.w3d'
    [IO.File]::WriteAllBytes($d, $bd)
    $keyD = Get-GeomKey $d
    Check 'geometry change -> different key' ($keyD -ne $keyA) 'one vertex float byte altered'
  }

  # 4. NEGATIVE: extra trailing data must change the key (no silent truncation).
  $e = Join-Path $tmp 'e.w3d'
  $be = New-Object byte[] ($orig.Length + 4)
  [Array]::Copy($orig, $be, $orig.Length)
  [IO.File]::WriteAllBytes($e, $be)
  Check 'appended bytes -> different key' ((Get-GeomKey $e) -ne $keyA) '4 trailing zero bytes'

  Write-Host ""
  Write-Host "=== SELF TEST (audit rule fires) ==="

  # 5. The audit must REPORT the known duplicate pair, and must NOT report a known-distinct pair.
  $knownTwinA = 'UKRL1TANK.w3d'
  $knownTwinB = 'UKRL2TANK.w3d'
  $knownDiff  = 'UKRE1LEO.w3d'
  $pA = Join-Path $script:W3DRoot $knownTwinA
  $pB = Join-Path $script:W3DRoot $knownTwinB
  $pD = Join-Path $script:W3DRoot $knownDiff
  if ((Test-Path $pA) -and (Test-Path $pB)) {
    Check 'known twin pair detected' ((Get-GeomKey $pA) -eq (Get-GeomKey $pB)) ($knownTwinA + ' == ' + $knownTwinB)
  } else {
    Check 'known twin pair detected' $false 'twin files missing'
  }
  if ((Test-Path $pA) -and (Test-Path $pD)) {
    Check 'known distinct pair not merged' ((Get-GeomKey $pA) -ne (Get-GeomKey $pD)) ($knownTwinA + ' != ' + $knownDiff)
  } else {
    Check 'known distinct pair not merged' $false 'files missing'
  }

  Write-Host ""
  Write-Host "=== SELF TEST (renderer channel) ==="

  # 6. The rasterizer must produce a non-empty, non-uniform frame for a known model.
  . (Join-Path $script:Root 'tools\W3DRender.ps1')
  $texDir = Join-Path $script:Root 'mod\uk\Art\Textures'
  $r = Invoke-W3DRender -Model $src -TexDir $texDir -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Amb 0.55 -Key 0.78 -FillL 0.38 -BgTone 1
  $nonEmpty = ($r.Px -ne $null) -and ($r.Px.Length -eq (120*96*4)) -and ($r.Faces -gt 0)
  Check 'render non-empty' $nonEmpty ("faces=" + $r.Faces + " px=" + $(if ($r.Px) { $r.Px.Length } else { 0 }))

  $set = New-Object System.Collections.Generic.HashSet[int]
  for ($i = 0; $i -lt (120*96); $i++) { [void]$set.Add(($r.Px[$i*4] -shl 16) -bor ($r.Px[$i*4+1] -shl 8) -bor $r.Px[$i*4+2]) }
  Check 'render non-uniform' ($set.Count -ge 12) ("distinct colours = " + $set.Count)

  # 7. The exact-mask channel must agree with the colour render's coverage.
  $rm = Invoke-W3DRender -Model $src -TexDir $texDir -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Mask 1 -BgTone 1
  $cov = 0
  for ($i = 0; $i -lt (120*96); $i++) { if ($rm.Px[$i*4] -gt 128) { $cov++ } }
  $frac = $cov / (120.0*96.0)
  Check 'mask coverage sane' (($frac -gt 0.10) -and ($frac -lt 0.85)) ("coverage = {0:N3}" -f $frac)

  # 8. HONESTY CHECK: measure whether the SUBJECT is actually legible.
  #    This is the check the round-5 pass never ran. It is expected to FAIL on the current
  #    Level-0 sampler, and a failing check here is the finding, not a tool bug.
  $subjS = 0.0; $subjN = 0; $bgS = 0.0; $bgN = 0
  for ($i = 0; $i -lt (120*96); $i++) {
    $l = 0.299*$r.Px[$i*4] + 0.587*$r.Px[$i*4+1] + 0.114*$r.Px[$i*4+2]
    if ($rm.Px[$i*4] -gt 128) { $subjS += $l; $subjN++ } else { $bgS += $l; $bgN++ }
  }
  $subjMean = 0.0; if ($subjN -gt 0) { $subjMean = $subjS / $subjN }
  $bgMean = 0.0; if ($bgN -gt 0) { $bgMean = $bgS / $bgN }
  $ratio = 0.0; if ($bgMean -gt 0.5) { $ratio = $subjMean / $bgMean }
  Write-Host ("  ----  subject mean lum {0:N1} vs background {1:N1}  ratio {2:N2}  (report only)" -f $subjMean, $bgMean, $ratio)
  $legible = ($ratio -ge 0.80) -and ($ratio -le 1.60)
  Check 'subject legible against plate' $legible ("ratio {0:N2}, want 0.80-1.60" -f $ratio)

  Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
  Write-Host ""
  Write-Host ("SELF TEST RESULT: {0} pass, {1} fail  ({2})" -f $script:stPass, $script:stFail, $(if ($script:stFail -eq 0) { 'GREEN' } else { 'RED' }))
  return $script:stFail
}

# =============================================================================
#  CONTACT SHEET - one montage of every audited subject, plus the pair that proves the point
# =============================================================================
# =============================================================================
#  CONTACT SHEET - one montage of every audited subject. Each cell is a live rasterisation
#  of the shipped mesh, so the sheet can never drift out of date with the model.
#  Duplicate-geometry identities are labelled in warm red so the collapse is visible.
# =============================================================================
function Invoke-ContactSheet {
  param($Rows, [string]$Out, [int]$Scale = 2)
  Add-Type -AssemblyName System.Drawing
  . (Join-Path $script:Root 'tools\W3DRender.ps1')
  $texDir = Join-Path $script:Root 'mod\uk\Art\Textures'
  $w3dDir = Join-Path $script:Root 'mod\uk\Art\W3D'

  $ids = @($Rows | Where-Object { $_.GeomKey -ne 'MISSING' })
  $cw = 120; $ch = 96
  $cols = 8
  $nRows = [int][Math]::Ceiling($ids.Count / $cols)
  $pad = 6; $labH = 13
  $pw = $cw * $Scale
  $ph = $ch * $Scale
  $W = ($pw + $pad) * $cols + $pad
  $H = ($ph + $labH + $pad) * $nRows + $pad + 18
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $W, $H
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $gfx.Clear([System.Drawing.Color]::FromArgb(255, 18, 19, 22))
  $font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 7
  $brush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 220, 220, 216))
  $warn = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 240, 130, 100))
  $gfx.DrawString('RENDERER GEOMETRY CONTACT SHEET - every cell is a live rasterisation of the shipped mesh. RED label = duplicate geometry.', $font, $brush, $pad, 2)

  $dupIds = New-Object System.Collections.Generic.HashSet[string]
  $groups = $ids | Group-Object -Property GeomKey | Where-Object { $_.Count -gt 1 }
  foreach ($gr in $groups) { foreach ($it in $gr.Group) { [void]$dupIds.Add($it.Id) } }

  $i = 0
  $fails = 0
  foreach ($r0 in $ids) {
    $cx = ($i % $cols) * ($pw + $pad) + $pad
    $cy = 16 + [int][Math]::Floor($i / $cols) * ($ph + $labH + $pad)
    $lbl = '{0} {1}' -f $r0.Id, $r0.GeomKey.Substring(0, 6)
    $gfx.DrawString($lbl, $font, $(if ($dupIds.Contains($r0.Id)) { $warn } else { $brush }), ($cx + 1), $cy)
    # rasterise this subject at 240x192 then box-downsample to 120x96
    $modelPath = Join-Path $w3dDir $r0.Model
    if (Test-Path $modelPath) {
      try {
        $rr = Invoke-W3DRender -Model $modelPath -TexDir $texDir -W 240 -H 192 -Az 205 -El 28 -Fill 0.90 -Amb 0.55 -Key 0.78 -FillL 0.38 -Rim 0.32 -BgTone 1 -GroundBlur 0.85 -Sharpen 0.6 -Outline 1
        if ($rr.Px -ne $null -and $rr.Px.Length -eq (240*192*4)) {
          $small = [W3DRenderLib.Renderer]::Downsample2x($rr.Px, 240, 192)
          for ($y = 0; $y -lt 96; $y++) {
            for ($x = 0; $x -lt 120; $x++) {
              $o = ($y * 120 + $x) * 4
              $col = [System.Drawing.Color]::FromArgb(255, $small[$o], $small[$o + 1], $small[$o + 2])
              $rect = New-Object System.Drawing.Rectangle -ArgumentList ($cx + $x * $Scale), ($cy + $labH + $y * $Scale), $Scale, $Scale
              $gfx.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $col), $rect)
            }
          }
        } else { $fails++ }
      } catch { $fails++ }
    } else { $fails++ }
    $i++
  }
  $gfx.Dispose()
  $bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  Write-Host ('contact sheet -> ' + $Out)
  Write-Host ('  ' + $W + 'x' + $H + ', ' + (Get-Item $Out).Length + ' B (' + [int]((Get-Item $Out).Length/1KB) + ' KB), ' + $ids.Count + ' cells rendered, ' + $fails + ' failures')
  return $fails
}

# =============================================================================
#  MAIN
# =============================================================================
$script:KnownModel = 'UKRL2TANK.w3d'
if ($Model) { $script:KnownModel = [IO.Path]::GetFileName($Model) }
$script:W3DRoot = $W3D
$script:IdTable = $Identities
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Force -Path $OutDir | Out-Null }
$script:OutRoot = $OutDir

if ($SelfTest) { $rc = Invoke-SelfTest; exit $rc }

if ($Audit) {
  $rows = Invoke-Audit -IdTable $Identities -W3DDir $W3D -Csv (Join-Path $OutDir 'geometry-audit.csv')
  Write-Host ("=== GEOMETRY AUDIT: {0} identities, {1} unique meshes" -f $rows.Count, (($rows | Group-Object -Property GeomKey).Count))
  $rows | Sort-Object -Property GeomKey, Id | Format-Table -AutoSize -Property Id, Model, Cat, Meshes, Tris, TexCount, GeomKey | Out-String -Width 110 | Write-Host
  Write-Host "=== DUPLICATE GEOMETRY (same mesh bytes, different identity) ==="
  $d = Show-Duplicates -Rows $rows
  Write-Host ("  {0} duplicate groups covering {1} of {2} identities" -f $d.Groups, $d.Ids, $rows.Count)
  $rows | Select-Object Id, Model, Cat, Meshes, Tris, TexCount, GeomKey, Bytes, TexSet |
    Export-Csv -Path (Join-Path $OutDir 'geometry-audit.csv') -NoTypeInformation
  Write-Host ("hash table -> " + (Join-Path $OutDir 'geometry-audit.csv'))
}

if ($ContactSheet) {
  $rows = Invoke-Audit -IdTable $Identities -W3DDir $W3D -Csv ''
  Invoke-ContactSheet -Rows $rows -Out (Join-Path $OutDir 'R6-GEOMETRY-CONTACT.png')
}

if ($Render) {
  . (Join-Path $script:Root 'tools\W3DRender.ps1')
  $texDir = Join-Path $script:Root 'mod\uk\Art\Textures'
  $r = Invoke-W3DRender -Model $Model -TexDir $texDir -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Amb 0.55 -Key 0.78 -FillL 0.38 -BgTone 1
  $set = New-Object System.Collections.Generic.HashSet[int]
  for ($i = 0; $i -lt (120*96); $i++) { [void]$set.Add(($r.Px[$i*4] -shl 16) -bor ($r.Px[$i*4+1] -shl 8) -bor $r.Px[$i*4+2]) }
  Write-Host ("render {0}: faces={1} colours={2} missingTex={3}" -f $Model, $r.Faces, $set.Count, $r.TexturesMissing)
}

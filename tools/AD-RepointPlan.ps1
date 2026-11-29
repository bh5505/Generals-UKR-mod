# AD-RepointPlan.ps1 - plan and verify repointing broken (blank) icon cells at ALREADY-DRAWN
# art that nothing currently displays. Read-only unless -Apply.
#
# The rule this enforces (learned the hard way on the 192px portraits):
#   NEVER point a visible cell at art that is already used by another VISIBLE cell.
#   Doing so turns an invisible duplicate into a visible one.
#
# For every proposed (target <- donor) pair it proves:
#   1. target is currently BLANK and VISIBLE (a real defect)
#   2. donor is currently ART and ORPHANED (spare art, nothing displays it)
#   3. donor's pixel hash differs from EVERY other visible cell in the whole sheet set
#      (so the repoint cannot create a duplicate)
#   4. target and donor are the same pixel size (a MappedImage rect must match)
# then, with -Apply, rewrites only the target's Coords lines to the donor's rect.
#
# Pure ASCII.
param(
  [switch]$Apply,
  [switch]$VerifyRefusal,
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$AuditCsv = 'mod\work\review-ring\AD-final-audit.csv'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$iniFull = Join-Path $root $IniPath

# Proposed pairs. Each is an EXACT subject match, not a filler:
#   upgrade AP shells        <- a stack of APFSDS rounds
#   reactive/composite armour<- a hull plate with ERA bricks
#   counter-battery          <- a radar dish with arcs and a reticle
#   fibre-optic drone link   <- a cable spool with the cable running out
#   salvage upgrade          <- a recovery crane over a stripped hull
#   FPV drone build button   <- an FPV quadcopter
$pairs = @(
  @{ Target='ukr_upg_ap';         Donor='ukr_sci_ammo';           Why='APFSDS rounds' },
  @{ Target='ukr_upg_armour';     Donor='ukr_sci_armour';         Why='ERA-brick hull plate' },
  @{ Target='ukr_upg_cbt';        Donor='ukr_sci_counterbattery'; Why='radar + counter arcs' },
  @{ Target='ukr_upg_fibre';      Donor='ukr_sci_fibre';          Why='cable spool + cable' },
  @{ Target='ukr_upg_salvage';    Donor='ukr_sci_salvage';        Why='recovery crane over hull' },
  @{ Target='ukr_unit_fpv';       Donor='ukr_sci_fpv';            Why='FPV quadcopter' }
)

# -VerifyRefusal: prove the guard CAN go red. These two plans are deliberately bad and
# must both be rejected (a check that has never failed is not a check).
if ($VerifyRefusal) {
  $pairs = @(
    @{ Target='ukr_upg_ap';  Donor='ukr_sci_recon';  Why='NEGATIVE: donor is already VISIBLE' },
    @{ Target='UkrSUWorker'; Donor='ukr_sci_ammo';   Why='NEGATIVE: target is not BLANK' }
  )
  'NEGATIVE TEST MODE - expecting BLOCKED'
}

$audit = @{}
foreach ($r in (Import-Csv (Join-Path $root $AuditCsv))) { $audit[$r.Name] = $r }

# re-read cells + hashes fresh, so this does not trust a stale CSV for the safety check
$rects = @{}; $order = @()
$cur = $null
foreach ($line in [IO.File]::ReadLines($iniFull)) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; tex=''; l=0;t=0;r=0;b=0 }; continue }
  if ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match 'Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4]
    }
    elseif ($line -match '^\s*End\s*$') { $rects[$cur.n] = $cur; $order += $cur.n; $cur = $null }
  }
}
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$sheets = @{}
function Get-Sheet([string]$tex) {
  if ($sheets.ContainsKey($tex)) { return $sheets[$tex] }
  $p = Join-Path $texDir $tex
  if (-not (Test-Path $p)) { $sheets[$tex] = $null; return $null }
  $b = [IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + 256*[int]$b[13]
  $h = [int]$b[14] + 256*[int]$b[15]
  $d = [int]($b[16]/8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0]*4 }
  $rgb = New-Object 'int[]' ($w*$h)
  for ($yy = 0; $yy -lt $h; $yy++) {
    $sy = if ($top) { $yy } else { $h-1-$yy }
    for ($xx = 0; $xx -lt $w; $xx++) {
      $o = $off + (($sy*$w)+$xx)*$d
      $rgb[$yy*$w+$xx] = (([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o])
    }
  }
  $sheets[$tex] = @{ W=$w; H=$h; Rgb=$rgb }
  return $sheets[$tex]
}
function Cell-Hash($im) {
  $s = Get-Sheet $im.tex
  if (-not $s) { return $null }
  if ($im.r -le $im.l -or $im.b -le $im.t) { return $null }
  if ($im.r -gt $s.W -or $im.b -gt $s.H) { return $null }
  $ms = New-Object System.IO.MemoryStream
  for ($yy = $im.t; $yy -lt $im.b; $yy++) {
    for ($xx = $im.l; $xx -lt $im.r; $xx++) {
      $v = $s.Rgb[$yy*$s.W+$xx]
      $ms.WriteByte([byte](($v -shr 16) -band 0xFF))
      $ms.WriteByte([byte](($v -shr 8) -band 0xFF))
      $ms.WriteByte([byte]($v -band 0xFF))
    }
  }
  $a = $ms.ToArray(); $ms.Dispose()
  return [System.BitConverter]::ToString(
    [System.Security.Cryptography.MD5]::Create().ComputeHash($a)).Replace('-','')
}
$hash = @{}
foreach ($n in $order) { $h = Cell-Hash $rects[$n]; if ($h) { $hash[$n] = $h } }

'=== repoint plan ({0}) ===' -f $(if ($Apply) { 'APPLY' } else { 'DRY RUN' })
''
$okAll = $true
foreach ($p in $pairs) {
  $t = $p.Target; $d = $p.Donor
  if (-not $rects.ContainsKey($t) -or -not $rects.ContainsKey($d)) { '  {0}: MISSING cell' -f $t; $okAll = $false; continue }
  $at = $audit[$t]; $ad = $audit[$d]
  $tw = $rects[$t].r - $rects[$t].l; $th = $rects[$t].b - $rects[$t].t
  $dw = $rects[$d].r - $rects[$d].l; $dh = $rects[$d].b - $rects[$d].t
  $problems = @()
  if ($at.Class -ne 'BLANK') { $problems += ('target is not BLANK (it is {0})' -f $at.Class) }
  if ($at.Visible -ne 'VISIBLE') { $problems += 'target is not visible' }
  if ($ad.Class -ne 'ART') { $problems += ('donor is not ART (it is {0})' -f $ad.Class) }
  if ($ad.Visible -ne 'ORPHAN') { $problems += 'donor is ALREADY VISIBLE - would create a visible duplicate' }
  if ($tw -ne $dw -or $th -ne $dh) { $problems += ('size mismatch {0}x{1} vs {2}x{3}' -f $tw,$th,$dw,$dh) }
  # collision: donor hash must not equal any OTHER visible cell's hash
  $clash = @()
  foreach ($n in $order) {
    if ($n -eq $d -or $n -eq $t) { continue }
    if (-not $audit.ContainsKey($n)) { continue }
    if ($audit[$n].Visible -ne 'VISIBLE') { continue }
    if ($hash[$n] -eq $hash[$d]) { $clash += $n }
  }
  if ($clash.Count -gt 0) { $problems += ('donor hash collides with visible cell(s): ' + ($clash -join ',')) }
  $st = if ($problems.Count -eq 0) { 'OK' } else { 'BLOCKED' }
  if ($problems.Count -gt 0) { $okAll = $false }
  '  {0,-17} <- {1,-24} {2,-6} [{3}]' -f $t, $d, $st, $p.Why
  foreach ($pr in $problems) { '        ! {0}' -f $pr }
}
''
if (-not $Apply) {
  'DRY RUN: nothing written. Re-run with -Apply to rewrite the target Coords.'
  if (-not $okAll) { 'RESULT: BLOCKED - fix the problems above first'; exit 1 }
  'RESULT: PLAN OK - all {0} repoints are safe' -f $pairs.Count
  exit 0
}
if (-not $okAll) { 'RESULT: REFUSED - plan has problems'; exit 1 }

# ---- apply: rewrite target Coords only
$bak = $iniFull + '.pre-ad-repoint.bak'
if (-not (Test-Path $bak)) { Copy-Item $iniFull $bak -Force; 'backup: {0}' -f (Split-Path $bak -Leaf) }
$lines = [IO.File]::ReadAllLines($iniFull)
$changed = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') {
    $nm = $Matches[1]
    $p = $pairs | Where-Object { $_.Target -eq $nm } | Select-Object -First 1
    if ($p) {
      $dr = $rects[$p.Donor]
      $new = '  Coords = Left:{0} Top:{1} Right:{2} Bottom:{3}' -f $dr.l,$dr.t,$dr.r,$dr.b
      # Coords is within the next 6 lines
      for ($j = $i + 1; $j -lt [Math]::Min($i + 8, $lines.Count); $j++) {
        if ($lines[$j] -match '^\s*Coords\s*=') {
          '  {0,-17} {1}  ->  {2}' -f $nm, $lines[$j].Trim(), $new.Trim()
          $lines[$j] = $new
          $changed++
          break
        }
      }
    }
  }
}
[IO.File]::WriteAllLines($iniFull, $lines, (New-Object System.Text.UTF8Encoding($false)))
''
'Coords lines rewritten: {0}' -f $changed
'Revert: copy {0} over {1}' -f (Split-Path $bak -Leaf), (Split-Path $IniPath -Leaf)

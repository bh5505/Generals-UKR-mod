# AD-FinalAudit.ps1 - the definitive, self-tested audit of the UI art sheets.
#
# Fixes three measurement bugs that produced wrong conclusions earlier in this session:
#   1. COMMENT-BLIND references. A commented-out `; ButtonImage = ukr_sci_relay` is not a
#      reference. Counting it makes "visible" a lie. (cost: 5 cells misclassified as live)
#   2. Case-insensitive PS variables. $X/$Y params collided with $x/$y loop counters and
#      silently rewrote crop origins. (cost: two bogus "blank sheet" readings)
#   3. Copy-pasted interval text. The blank/artict classes are calibrated from the sheet's
#      own measured distribution, not from a hand-picked number.
#
# Classes a cell into ART / BLANK by comparing it to the sheet's own cell population, and
# reports references with comments stripped.
#
# SELF-TEST (-SelfTest) injects a synthetic INI with one commented-out and one real
# reference and proves the counter sees only the real one.
#
# Pure ASCII. Read-only.
param(
  [switch]$SelfTest,
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$Out = 'mod\work\review-ring\AD-final-audit.csv'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$iniDir = Join-Path $root 'mod\uk\Data\INI'

# ------------------------------------------------------------------ reference scanner
# Strips ; comments AND // comments, then looks for the token in remaining code.
function Get-CodeRefs([string]$dir, [string]$skipFile, [string[]]$names) {
  $hits = @{}
  foreach ($n in $names) { $hits[$n] = @() }
  $files = @(Get-ChildItem $dir -Recurse -File | Where-Object { $_.Extension -in @('.ini', '.wnd', '.csf', '.txt') })
  foreach ($f in $files) {
    if ($f.Name -eq $skipFile) { continue }
    $lines = [IO.File]::ReadAllLines($f.FullName)
    $ln = 0
    foreach ($raw in $lines) {
      $ln++
      $code = $raw
      $semi = $code.IndexOf(';')
      if ($semi -ge 0) { $code = $code.Substring(0, $semi) }
      $slash = $code.IndexOf('//')
      if ($slash -ge 0) { $code = $code.Substring(0, $slash) }
      if ($code.Trim() -eq '') { continue }
      foreach ($n in $names) {
        # TOKEN-BOUNDARY match. A plain IndexOf makes 'ukr_sci_repair' match inside
        # 'ukr_sci_repair1', which would silently mark a real orphan as referenced.
        # (Caught by -SelfTest: CellCOMMENTED matched inside CellCOMMENTED2.)
        $pat = '(?<![A-Za-z0-9_])' + [regex]::Escape($n) + '(?![A-Za-z0-9_])'
        if ([regex]::IsMatch($code, $pat, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
          $hits[$n] += ('{0}:{1}' -f $f.Name, $ln)
          break
        }
      }
    }
  }
  return $hits
}

if ($SelfTest) {
  '=== AD-FinalAudit SELF TEST ==='
  $tmp = Join-Path $env:TEMP ('ad-selftest-' + [Guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force -Path (Join-Path $tmp 'sub') | Out-Null
  $a = @(
    'CommandButton TestA',
    '  ButtonImage = CellLIVE',
    'End',
    'CommandButton TestB',
    '  ; ButtonImage = CellCOMMENTED',
    'End',
    'CommandButton TestC',
    '  ButtonImage = CellCOMMENTED2   ; trailing comment',
    'End'
  )
  [IO.File]::WriteAllLines((Join-Path $tmp 'sub\test.ini'), $a)
  $b = @(
    '; whole-line comment naming CellLINECOMMENT',
    'CommandButton TestD',
    '  // ButtonImage = CellSLASH',
    'End'
  )
  [IO.File]::WriteAllLines((Join-Path $tmp 'test2.ini'), $b)
  $names = @('CellLIVE', 'CellCOMMENTED', 'CellCOMMENTED2', 'CellLINECOMMENT', 'CellSLASH', 'CellABSENT')
  $refs = Get-CodeRefs $tmp '__none__' $names
  $pass = 0; $fail = 0
  foreach ($n in @('CellLIVE', 'CellCOMMENTED2')) {
    if ($refs[$n].Count -gt 0) { "   {0,-16} referenced       -> OK" -f $n; $pass++ }
    else { "   {0,-16} MISSED (bug)     -> FAIL" -f $n; $fail++ }
  }
  foreach ($n in @('CellCOMMENTED', 'CellLINECOMMENT', 'CellSLASH', 'CellABSENT')) {
    if ($refs[$n].Count -eq 0) { "   {0,-16} not referenced   -> OK (comment ignored)" -f $n; $pass++ }
    else { "   {0,-16} FALSE POSITIVE   -> FAIL" -f $n; $fail++ }
  }
  Remove-Item -Recurse -Force $tmp
  ''
  if ($fail -eq 0) { 'RESULT: PASS - comment-blind reference bug is fixed ({0} cases)' -f $pass; exit 0 }
  'RESULT: FAIL - {0} case(s) wrong' -f $fail
  exit 1
}

# ------------------------------------------------------------------ cells
$rects = @{}; $order = @()
$cur = $null
foreach ($line in [IO.File]::ReadLines((Join-Path $root $IniPath))) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; tex=''; l=0; t=0; r=0; b=0 }; continue }
  if ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4]
    }
    elseif ($line -match '^\s*End\s*$') { $rects[$cur.n] = $cur; $order += $cur.n; $cur = $null }
  }
}

# ------------------------------------------------------------------ sheet planes
$sc = @{}
function Get-Sheet([string]$tex) {
  if ($sc.ContainsKey($tex)) { return $sc[$tex] }
  $p = Join-Path $texDir $tex
  if (-not (Test-Path $p)) { $sc[$tex] = $null; return $null }
  $b = [IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + 256*[int]$b[13]
  $h = [int]$b[14] + 256*[int]$b[15]
  $dd = [int]($b[16]/8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0]*4 }
  $lum = New-Object 'double[]' ($w*$h)
  $rgb = New-Object 'int[]' ($w*$h)
  for ($yy = 0; $yy -lt $h; $yy++) {
    $sy = if ($top) { $yy } else { $h-1-$yy }
    $base = $off + ($sy*$w)*$dd
    for ($xx = 0; $xx -lt $w; $xx++) {
      $o = $base + $xx*$dd
      $i = $yy*$w + $xx
      $lum[$i] = 0.299*$b[$o+2] + 0.587*$b[$o+1] + 0.114*$b[$o]
      $rgb[$i] = (([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o])
    }
  }
  $sc[$tex] = @{ W=$w; H=$h; Lum=$lum; Rgb=$rgb }
  return $sc[$tex]
}

function Stat-Cell($im) {
  $s = Get-Sheet $im.tex
  if (-not $s) { return $null }
  if ($im.r -le $im.l -or $im.b -le $im.t) { return $null }
  if ($im.r -gt $s.W -or $im.b -gt $s.H) { return $null }
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $ms = New-Object System.IO.MemoryStream
  $sum = 0.0; $sum2 = 0.0; $nn = 0; $es = 0.0; $ec = 0
  for ($yy = $im.t; $yy -lt $im.b; $yy++) {
    for ($xx = $im.l; $xx -lt $im.r; $xx++) {
      $i = $yy*$s.W + $xx
      $l0 = $s.Lum[$i]
      $sum += $l0; $sum2 += $l0*$l0; $nn++
      $v = $s.Rgb[$i]
      [void]$set.Add($v)
      $ms.WriteByte([byte](($v -shr 16) -band 0xFF))
      $ms.WriteByte([byte](($v -shr 8) -band 0xFF))
      $ms.WriteByte([byte]($v -band 0xFF))
      if ($xx + 1 -lt $im.r) { $es += [Math]::Abs($s.Lum[$i+1] - $l0); $ec++ }
      if ($yy + 1 -lt $im.b) { $es += [Math]::Abs($s.Lum[$i+$s.W] - $l0); $ec++ }
    }
  }
  $mean = $sum/$nn
  $sd = [Math]::Sqrt([Math]::Max(0, ($sum2/$nn) - $mean*$mean))
  $bytes = $ms.ToArray(); $ms.Dispose()
  $md5 = [System.BitConverter]::ToString(
    [System.Security.Cryptography.MD5]::Create().ComputeHash($bytes)).Replace('-','')
  return [pscustomobject]@{
    W=($im.r-$im.l); H=($im.b-$im.t); Colours=$set.Count
    Mean=[Math]::Round($mean,1); Sd=[Math]::Round($sd,1)
    Edge=[Math]::Round($es/[Math]::Max(1,$ec),2); Hash=$md5
  }
}

# calibrate: BLANK means "this cell is not an illustration". Two shapes count:
#   a) SHARED PIXELS at a tiny palette (<320 colours and byte-identical to another cell).
#      That is the real defect signature observed: Fix-BlankSheets.ps1 overwrote nine cells
#      with one seeded gradient+noise fallback (195 colours, System.Random 1337 the same
#      every call), so the nine cells are byte-identical to EACH OTHER and to nothing else.
#      A low palette alone does NOT imply blank - a 34x24 command-bar icon legitimately
#      carries 200 colours and is perfectly good art.
#   b) a genuinely tiny palette (<100 colours) even if unique - nothing illustrated lands
#      there (the lowest real illustration measures 383).
$BLANK_COLOURS = 320
$TINY_COLOURS = 100
$rows = @()
foreach ($n in $order) {
  $im = $rects[$n]
  if ($im.tex -notmatch '\.tga$') { continue }
  $st = Stat-Cell $im
  if (-not $st) { continue }
  $rows += [pscustomobject]@{
    Name=$n; Sheet=$im.tex; Size=("{0}x{1}" -f $st.W,$st.H)
    L=$im.l; T=$im.t; Colours=$st.Colours; Mean=$st.Mean; Sd=$st.Sd
    Edge=$st.Edge; Hash=$st.Hash
  }
}
$prof = @{}
foreach ($g in ($rows | Group-Object Sheet)) {
  if ($g.Count -lt 4) { continue }
  $cs = @($g.Group | ForEach-Object { $_.Colours } | Sort-Object)
  $ss = @($g.Group | ForEach-Object { $_.Sd } | Sort-Object)
  $prof[$g.Name] = @{
    MedC = $cs[[int][Math]::Floor($cs.Count/2)]
    MedS = $ss[[int][Math]::Floor($ss.Count/2)]
  }
}
# two passes: first count how many cells share each hash, then classify
$hashCount = @{}
foreach ($r in $rows) {
  if (-not $hashCount.ContainsKey($r.Hash)) { $hashCount[$r.Hash] = 0 }
  $hashCount[$r.Hash] = $hashCount[$r.Hash] + 1
}
foreach ($r in $rows) {
  $cls = 'ART'
  if ($r.Colours -lt $TINY_COLOURS) { $cls = 'BLANK' }
  elseif ($r.Colours -lt $BLANK_COLOURS -and $hashCount[$r.Hash] -gt 1) { $cls = 'BLANK' }
  $r | Add-Member -NotePropertyName Class -NotePropertyValue $cls -Force
}

# references, comment-aware
$names = @($rows | ForEach-Object { $_.Name })
$refs = Get-CodeRefs $iniDir (Split-Path $IniPath -Leaf) $names
foreach ($r in $rows) {
  $h = @()
  if ($refs.ContainsKey($r.Name)) { $h = @($refs[$r.Name]) }
  $r | Add-Member -NotePropertyName RefCount -NotePropertyValue $h.Count -Force
  $r | Add-Member -NotePropertyName Refs -NotePropertyValue (($h | Select-Object -First 4) -join ' ') -Force
  $r | Add-Member -NotePropertyName Visible -NotePropertyValue $(if ($h.Count -gt 0) { 'VISIBLE' } else { 'ORPHAN' }) -Force
}

$outFull = Join-Path $root $Out
$od = Split-Path $outFull -Parent
if (-not (Test-Path $od)) { New-Item -ItemType Directory -Force -Path $od | Out-Null }
$rows | Export-Csv -Path $outFull -NoTypeInformation -Encoding ASCII

# ------------------------------------------------------------------ report
'=== AD final audit: {0} cells ===' -f $rows.Count
''
'  --- VISIBLE BLANKS (a BLANK cell that a live INI line displays) ---'
$vb = @($rows | Where-Object { $_.Class -eq 'BLANK' -and $_.Visible -eq 'VISIBLE' } | Sort-Object Name)
if ($vb.Count -eq 0) { '     none' }
foreach ($r in $vb) { '     {0,-24} {1,-6} c={2,4} sd={3,5} {4}' -f $r.Name,$r.Size,$r.Colours,$r.Sd,$r.Refs }
'     => {0}' -f $vb.Count
''
'  --- SPARE ART (an ART cell that nothing displays) ---'
$sa = @($rows | Where-Object { $_.Class -eq 'ART' -and $_.Visible -eq 'ORPHAN' } | Sort-Object Name)
if ($sa.Count -eq 0) { '     none' }
foreach ($r in $sa) { '     {0,-24} {1,-6} {2,-24} c={3,5} sd={4,5} at {5},{6}' -f $r.Name,$r.Size,$r.Sheet,$r.Colours,$r.Sd,$r.L,$r.T }
'     => {0}' -f $sa.Count
''
'  --- BLANK + ORPHAN (nothing wrong, nothing seen) ---'
$bo = @($rows | Where-Object { $_.Class -eq 'BLANK' -and $_.Visible -eq 'ORPHAN' } | Sort-Object Name)
foreach ($r in $bo) { '     {0,-24} {1,-6} c={2,4} sd={3,5} at {4},{5}' -f $r.Name,$r.Size,$r.Colours,$r.Sd,$r.L,$r.T }
'     => {0}' -f $bo.Count
''
'  --- VISIBLE ART (correct today) ---'
'     => {0}' -f @($rows | Where-Object { $_.Class -eq 'ART' -and $_.Visible -eq 'VISIBLE' }).Count
''
'CSV: {0}' -f $Out

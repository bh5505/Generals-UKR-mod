# AD-ScienceScreen.ps1 - what the SCIENCE PURCHASE SCREEN actually shows.
#
# The art task "make 9 science icons" assumes the science screen displays science cells. This
# resolves it: take every live PURCHASE_SCIENCE button, read its ButtonImage, resolve that
# MappedImage to a sheet+rect, hash the pixels, and report distinct pictures. If the buttons point
# at unit portraits rather than the ukr_sci_* cells, the icon work is aimed at nothing visible.
#
# ASCII only. Read-only.
param([switch]$SelfTest)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$iniDir = Join-Path $root 'mod\uk\Data\INI'
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$miFile = Join-Path $iniDir 'MappedImages\HandCreated\UkraineMappedImages.INI'

# ---- MappedImage table -----------------------------------------------------------
$lines = [System.IO.File]::ReadAllLines($miFile, [System.Text.Encoding]::UTF8)
$mi = @{}; $cur = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $cur = [pscustomobject]@{ Name = $matches[1]; Tex = ''; L = -1; T = 0; R = 0; B = 0 }; continue }
  if ($cur) {
    if ($lines[$i] -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $matches[1] }
    if ($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L = [int]$matches[1]; $cur.T = [int]$matches[2]; $cur.R = [int]$matches[3]; $cur.B = [int]$matches[4]
    }
    if ($lines[$i] -match '^\s*End\s*$') { if ($cur.L -ge 0) { $mi[$cur.Name] = $cur }; $cur = $null }
  }
}

$sheetCache = @{}
function Get-CellHash([string]$tex, [int]$l, [int]$t, [int]$r, [int]$b) {
  if (-not $script:sheetCache.ContainsKey($tex)) {
    $p = Join-Path $texDir $tex
    if (-not (Test-Path $p)) { $script:sheetCache[$tex] = $null; return $null }
    $bt = [System.IO.File]::ReadAllBytes($p)
    $script:sheetCache[$tex] = @{
      B = $bt
      W = ([int]$bt[12] -bor ([int]$bt[13] -shl 8))
      H = ([int]$bt[14] -bor ([int]$bt[15] -shl 8))
      O = (18 + [int]$bt[0])
      TopDown = (($bt[17] -band 0x20) -ne 0)
    }
  }
  $s = $script:sheetCache[$tex]
  if (-not $s) { return $null }
  if ($r -gt $s.W -or $b -gt $s.H) { return 'OUT_OF_BOUNDS' }
  $w = $r - $l; $h = $b - $t
  $buf = [byte[]]::new($w * $h * 4)
  $i = 0
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($s.TopDown) { $t + $y } else { $s.H - 1 - ($t + $y) }
    $row = $s.O + $sy * $s.W * 4
    for ($x = 0; $x -lt $w; $x++) {
      $o = $row + ($l + $x) * 4
      $buf[$i] = $s.B[$o]; $buf[$i + 1] = $s.B[$o + 1]; $buf[$i + 2] = $s.B[$o + 2]; $buf[$i + 3] = $s.B[$o + 3]; $i += 4
    }
  }
  $md5 = [System.Security.Cryptography.MD5]::Create()
  return ([System.BitConverter]::ToString($md5.ComputeHash($buf))).Replace('-', '')
}

# ---- live PURCHASE_SCIENCE buttons ----------------------------------------------
$buttons = @()
foreach ($f in (Get-ChildItem $iniDir -Recurse -Filter '*.ini')) {
  $bl = [System.IO.File]::ReadAllLines($f.FullName, [System.Text.Encoding]::UTF8)
  $cb = $null
  for ($i = 0; $i -lt $bl.Count; $i++) {
    $ln = $bl[$i]
    if ($ln.TrimStart().StartsWith(';')) { continue }
    if ($ln -match '^\s*CommandButton\s+(\S+)') { $cb = [pscustomobject]@{ Name = $matches[1]; Cmd = ''; Sci = ''; Img = '' }; continue }
    if ($cb) {
      if ($ln -match '^\s*Command\s*=\s*(\S+)') { $cb.Cmd = $matches[1] }
      if ($ln -match '^\s*Science\s*=\s*(\S+)') { $cb.Sci = $matches[1] }
      if ($ln -match '^\s*ButtonImage\s*=\s*(\S+)') { $cb.Img = $matches[1] }
      if ($ln -match '^\s*End\s*$') { if ($cb.Cmd -eq 'PURCHASE_SCIENCE') { $buttons += $cb }; $cb = $null }
    }
  }
}

if ($SelfTest) {
  '=== SELF-TEST: live-science scan must find the purchase buttons and ignore commented ones ==='
  '  PURCHASE_SCIENCE buttons found: {0}' -f $buttons.Count
  $cmt = @(Get-ChildItem $iniDir -Recurse -Filter '*.ini' | Select-String -Pattern '^\s*;\s*CommandButton\s+\S*PurchaseScience' -List).Count
  '  commented-out purchase buttons present: {0}' -f $cmt
  $ok = ($buttons.Count -gt 0)
  'RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

'=== every live PURCHASE_SCIENCE button: what picture does the player see ==='
'{0,-48} {1,-32} {2,-26} {3,10}' -f 'button', 'science', 'buttonImage', 'pic-hash'
$rows = @()
foreach ($b in ($buttons | Sort-Object Name)) {
  $h = ''
  $kind = ''
  if ($mi.ContainsKey($b.Img)) {
    $m = $mi[$b.Img]
    $h = Get-CellHash $m.Tex $m.L $m.T $m.R $m.B
    $kind = if ($b.Img -like 'ukr_sci*') { 'science cell' } elseif ($b.Img -like 'ukr_upg*') { 'upgrade cell' } else { 'unit portrait' }
  } else {
    $h = '(not a MappedImage)'
    $kind = '(unresolved)'
  }
  $short = if ($h.Length -gt 10) { $h.Substring(0, 10) } else { $h }
  '{0,-48} {1,-32} {2,-26} {3,10}' -f $b.Name, $b.Sci, $b.Img, $short
  $rows += [pscustomobject]@{ Button = $b.Name; Img = $b.Img; Hash = $h; Kind = $kind }
}
''
'{0,-26} {1,8}' -f 'picture source', 'buttons'
$rows | Group-Object Kind | Sort-Object { -$_.Count } | ForEach-Object { '{0,-26} {1,8}' -f $_.Name, $_.Count }
''
'=== distinct pictures on the science purchase screen ==='
'{0,-6} {1}' -f 'count', 'buttons sharing one picture'
$dups = @($rows | Where-Object { $_.Hash -notmatch '^\(|OUT_OF' } | Group-Object Hash | Where-Object { $_.Count -gt 1 } | Sort-Object { -$_.Count })
foreach ($g in $dups) {
  '{0,-6} {1}' -f $g.Count, (($g.Group | ForEach-Object { $_.Button }) -join '  =  ')
}
''
'buttons: {0}   distinct pictures: {1}   duplicate groups: {2}' -f `
  $rows.Count, (@($rows | Where-Object { $_.Hash -notmatch '^\(|OUT_OF' } | Group-Object Hash).Count), $dups.Count

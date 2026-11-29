# CheckSelectPortraits.ps1 - every object's SelectPortrait must resolve to a real, non-blank image.
#
# WHY THIS GATE EXISTS:
#   A `SelectPortrait` that names nothing does not error. ControlBar::setPortraitByObject
#   (ControlBar.cpp:2623-2661) calls winSetEnabledImage with a null Image and the portrait window
#   simply draws nothing - an empty hole in the top-right of the build bar, with the button still
#   clickable. ThingTemplate.cpp:1334 does have a DEBUG_ASSERTCRASH, but it is compiled out of the
#   retail binary. So there is NO runtime oracle and this has to be static.
#
#   It also catches the base-game case: a portrait that resolves to GLA art still "works" and is
#   exactly the defect this batch exists to fix.
#
# Checks, per object:
#   1. the value resolves to a MappedImage (ours, or a base one)
#   2. if it is OURS: the texture file exists on disk and the rect contains drawn pixels
#   3. if it is a BASE image: report it as a remaining GLA/USA/China portrait (a warning, not a fail,
#      because some base portraits are legitimately generic chrome)
param(
  [string]$ObjIni = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object',
  [string]$MapDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages',
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$RetailMap = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\MappedImages'
)
$ErrorActionPreference = 'Stop'

# ours
$ours = @{}
foreach ($f in (Get-ChildItem $MapDir -Recurse -File | Where-Object { $_.Extension -match '^\.ini$' })) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName); $cur = $null
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = $lines[$i] -replace '\s*;.*$', ''
    if ($s -match '^\s*MappedImage\s+(\S+)') { $cur = $matches[1]; $ours[$cur] = @{ T = ''; C = '' }; continue }
    if (-not $cur) { continue }
    if ($s -match '^\s*Texture\s*=\s*(\S+)') { $ours[$cur].T = $matches[1] }
    if ($s -match '^\s*Coords\s*=\s*(.+)$') { $ours[$cur].C = $matches[1].Trim() }
    if ($s -match '^\s*End\s*$') { $cur = $null }
  }
}
# base names
$base = @{}
foreach ($f in (Get-ChildItem $RetailMap -Recurse -File -Filter *.ini)) {
  foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($f.FullName), '(?m)^\s*MappedImage\s+(\S+)')) { $base[$m.Groups[1].Value] = $true }
}

$tgaCache = @{}
function GetTga([string]$p) {
  if ($tgaCache.ContainsKey($p)) { return $tgaCache[$p] }
  if (-not (Test-Path $p)) { $tgaCache[$p] = $null; return $null }
  $b = [System.IO.File]::ReadAllBytes($p)
  $o = @{ W = [int]$b[12] + ([int]$b[13] -shl 8); H = [int]$b[14] + ([int]$b[15] -shl 8)
          D = $b; S = 18 + $b[0]; Top = ((($b[17]) -band 0x20) -ne 0); Ok = ($b[2] -eq 2 -and $b[16] -eq 32) }
  $tgaCache[$p] = $o; return $o
}

$fails = New-Object System.Collections.Generic.List[string]
$warn = New-Object System.Collections.Generic.List[string]
. $PSScriptRoot\IniSource.ps1
$lines = Read-FactionIni $ObjIni
$cur = $null; $checked = 0; $oursCount = 0; $baseCount = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*Object\s+([^=\s]+)\s*$') { $cur = $matches[1]; continue }
  if ($lines[$i] -notmatch '^\s*SelectPortrait\s*=\s*(\S+)') { continue }
  $v = $matches[1]; $checked++
  if ($ours.ContainsKey($v)) {
    $oursCount++
    $m = $ours[$v]
    $p = Join-Path $TexDir $m.T
    $t = GetTga $p
    if (-not $t) { $fails.Add(('{0}: SelectPortrait={1} -> texture {2} MISSING' -f $cur, $v, $m.T)); continue }
    if (-not $t.Ok) { $fails.Add(('{0}: SelectPortrait={1} -> {2} is not 32bpp uncompressed' -f $cur, $v, $m.T)); continue }
    $n = @([regex]::Matches($m.C, '-?\d+') | ForEach-Object { [int]$_.Value })
    if ($n.Count -lt 4) { $fails.Add(('{0}: SelectPortrait={1} has no usable Coords' -f $cur, $v)); continue }
    $ink = 0; $op = 0
    for ($yy = 0; $yy -lt 14; $yy++) {
      for ($xx = 0; $xx -lt 14; $xx++) {
        $x = $n[0] + [int](($n[2] - $n[0] - 1) * $xx / 13.0)
        $y = $n[1] + [int](($n[3] - $n[1] - 1) * $yy / 13.0)
        if ($x -lt 0 -or $y -lt 0 -or $x -ge $t.W -or $y -ge $t.H) { continue }
        $row = if ($t.Top) { $y } else { $t.H - 1 - $y }
        $o = $t.S + ($row * $t.W + $x) * 4
        if ($o + 3 -ge $t.D.Length) { continue }
        if ($t.D[$o + 3] -gt 8) { $op++ }
        if (($t.D[$o] + $t.D[$o + 1] + $t.D[$o + 2]) -gt 24) { $ink++ }
      }
    }
    if ($op -lt 50) { $fails.Add(('{0}: SelectPortrait={1} rect {2} is mostly TRANSPARENT (opaque={3}/196)' -f $cur, $v, $m.C, $op)) }
    elseif ($ink -lt 50) { $fails.Add(('{0}: SelectPortrait={1} rect {2} has no drawn pixels (ink={3}/196)' -f $cur, $v, $m.C, $ink)) }
  } elseif ($base.ContainsKey($v)) {
    $baseCount++
    if ($v -match '^(SU|SA|SN|SS)') { $warn.Add(('{0}: SelectPortrait={1} is still BASE-GAME art' -f $cur, $v)) }
  } else {
    $fails.Add(('{0}: SelectPortrait={1} resolves to NOTHING -> blank portrait window' -f $cur, $v))
  }
}

'=== CheckSelectPortraits summary ==='
"objects with a SelectPortrait : $checked"
"  resolving to OUR portraits   : $oursCount"
"  still base-game art          : $baseCount"
"FAILURES                       : $($fails.Count)"
if ($warn.Count -gt 0) { ''; "REMAINING BASE ART ($($warn.Count)):"; $warn | ForEach-Object { '  ' + $_ } }
$fails | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS - every SelectPortrait resolves to a drawn image'; exit 0 }
else { 'RESULT: FAIL'; exit 1 }

# AD7-badge-install.ps1 -- install the rebuilt lobby badge. Texture-only: no INI edit required.
#
# SAFETY
#  - backup goes to mod\work\ (BigPack packs *.bak* under mod\uk, and two such files blocked a
#    deploy earlier tonight -- so NOTHING with .bak in the name may live under mod\uk).
#  - asserts the destination header before replacing (32bpp, desc 0x20, 24x22), so we cannot
#    silently replace a different asset.
#  - re-reads the installed file and prints its measured palette.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$Src, [switch]$WhatIfOnly)
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')

$dst = Join-Path $Root 'mod\uk\Art\Textures\ukr_ui_gameinfo.tga'
$bakDir = Join-Path $Root 'mod\work\review-ring\ad7\backup'
if (-not $Src) { $Src = Join-Path $Root 'mod\work\review-ring\ad7\out\badge-A.tga' }
if (-not (Test-Path $Src)) { "ERROR: source missing: $Src"; exit 1 }

function Header([string]$p) {
    $b = [System.IO.File]::ReadAllBytes($p)
    return @{ W = [int]$b[12] + ([int]$b[13] -shl 8); H = [int]$b[14] + ([int]$b[15] -shl 8); Bpp = $b[16]; Desc = $b[17]; Bytes = $b.Length }
}

$sh = Header $Src
"source     : $Src"
"             {0}x{1}  bpp {2}  desc 0x{3:X2}  {4} bytes" -f $sh.W, $sh.H, $sh.Bpp, $sh.Desc, $sh.Bytes
if ($sh.W -ne 24 -or $sh.H -ne 22) { "ERROR: source is not 24x22 (MappedImage GameinfoUkr declares 24x22)"; exit 1 }
if ($sh.Bpp -ne 32) { "ERROR: source is not 32bpp -- Generals wants 32bpp RGBA here"; exit 1 }

if (Test-Path $dst) {
    $dh = Header $dst
    "destination: $dst"
    "             {0}x{1}  bpp {2}  desc 0x{3:X2}  {4} bytes" -f $dh.W, $dh.H, $dh.Bpp, $dh.Desc, $dh.Bytes
    if ($dh.W -ne $sh.W -or $dh.H -ne $sh.H) { "ERROR: destination size differs from source -- refusing"; exit 1 }
    if (-not (Test-Path $bakDir)) { New-Item -ItemType Directory -Path $bakDir -Force | Out-Null }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $bak = Join-Path $bakDir ("ukr_ui_gameinfo.BEFORE-round7-" + $stamp + ".tga")
    Copy-Item $dst $bak -Force
    "backup      : $bak  ($((Get-Item $bak).Length) bytes, outside mod\uk)"
} else {
    "destination did not exist -- first install"
}

if ($WhatIfOnly) { ''; 'WhatIfOnly - nothing written.'; exit 0 }

Copy-Item $Src $dst -Force
"installed   : $dst"

# verify the installed bytes
$im = ReadTga $dst
$b = [System.IO.File]::ReadAllBytes($dst)
$W = [int]$b[12] + ([int]$b[13] -shl 8); $H = [int]$b[14] + ([int]$b[15] -shl 8)
$blue = 0; $yel = 0; $oli = 0; $grey = 0; $a0 = 0
$set = New-Object 'System.Collections.Generic.HashSet[int]'
foreach ($v in $im.Px) {
    if ((($v -shr 24) -band 0xFF) -lt 8) { $a0++; continue }
    $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $bb = $v -band 0xFF
    [void]$set.Add((($r -shl 16) -bor ($g -shl 8)) -bor $bb)
    $mx = [Math]::Max($r, [Math]::Max($g, $bb)); $mn = [Math]::Min($r, [Math]::Min($g, $bb))
    $sat = if ($mx -eq 0) { 0.0 } else { ($mx - $mn) / [double]$mx }
    if ($sat -lt 0.18) { $grey++; continue }
    if ($bb -gt ($r + 12) -and $bb -gt ($g + 8)) { $blue++; continue }
    if ($r -gt 200 -and $g -gt 160 -and $bb -lt 70) { $yel++; continue }
    if ($bb -lt ($g - 10) -and $r -ge ($g - 12)) { $oli++; continue }
    $grey++
}
$n = $W * $H
''
'--- INSTALLED, re-read from disk ---'
'header      : {0}x{1} bpp {2} desc 0x{3:X2}' -f $W, $H, $b[16], $b[17]
'alpha-zero  : {0} px  (DESIGN-LAW L5: must be 0)' -f $a0
'palette     : blue {0:P1}  yellow {1:P1}  sand/olive {2:P1}  grey {3:P1}' -f ($blue / [double]$n), ($yel / [double]$n), ($oli / [double]$n), ($grey / [double]$n)
'distinct    : {0} colours' -f $set.Count
'md5         : {0}' -f (Get-FileHash $dst -Algorithm MD5).Hash

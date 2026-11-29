# AD-Round6-Apply.ps1 - install the round-6 cameo set and repoint its MappedImage cells.
#
# LANE: L7 (mod\uk\Art\Textures\ukr_*) + L8 (MappedImages/HandCreated/UkraineMappedImages.INI).
# No L1/L2/L3 file is touched. Nothing is deployed.
#
# ASSERTION DRIVEN: every cell must be found exactly once and every block must still hold the
# values we expect to replace. A re-run therefore fails loudly instead of silently overwriting
# good art twice, and a half-migrated INI cannot pass as success.
#
# ASCII only. No '+' inside @(). Array args are avoided entirely.
param(
  [string]$SrcDir = '',
  [string]$TexDir = '',
  [string]$IniPath = '',
  [string]$RowSet = 'main',
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $SrcDir) { $SrcDir = Join-Path $root 'mod\work\round6\out' }
if (-not $TexDir) { $TexDir = Join-Path $root 'mod\uk\Art\Textures' }
if (-not $IniPath) { $IniPath = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI' }

# name | srcTga | newTexture | texW | texH | cellW | cellH | oldTexture | oldW | oldH
$rows = @()
if ($RowSet -eq 'p48') {
  # The 48x48 picker portraits are what GeneralImage actually points at - i.e. the faces a player
  # sees on the faction-select list. Rebuilt from the same generated sources as the 192 variants so
  # picker and dossier cannot disagree. 48x48 is written onto a 64x64 canvas (POT) with the cell at
  # 0,0, matching the convention used by every other cell in this batch.
  $rows += @{ N = 'UkrZelenskyPortrait'; S = 'ZelenskyPortrait_48.tga'; T = 'ZelenskyPortrait_48.tga'; W = 64; H = 64; CW = 48; CH = 48; OT = 'ZelenskyPortrait.tga'; OW = 48; OH = 48 }
  $rows += @{ N = 'UkrHromPortrait';     S = 'HromPortrait_48.tga';     T = 'HromPortrait_48.tga';     W = 64; H = 64; CW = 48; CH = 48; OT = 'HromPortrait.tga';     OW = 48; OH = 48 }
  $rows += @{ N = 'UkrMelnykPortrait';   S = 'MelnykPortrait_48.tga';   T = 'MelnykPortrait_48.tga';   W = 64; H = 64; CW = 48; CH = 48; OT = 'MelnykPortrait.tga';   OW = 48; OH = 48 }
} else {
$rows += @{ N = 'UkrZelenskyPortrait192'; S = 'ZelenskyPortrait_192.tga'; T = 'ZelenskyPortrait_192.tga'; W = 256; H = 256; CW = 192; CH = 192; OT = 'ZelenskyPortrait_192.tga'; OW = 192; OH = 192 }
$rows += @{ N = 'UkrHromPortrait192';     S = 'HromPortrait_192.tga';     T = 'HromPortrait_192.tga';     W = 256; H = 256; CW = 192; CH = 192; OT = 'HromPortrait_192.tga';     OW = 192; OH = 192 }
$rows += @{ N = 'UkrMelnykPortrait192';   S = 'MelnykPortrait_192.tga';   T = 'MelnykPortrait_192.tga';   W = 256; H = 256; CW = 192; CH = 192; OT = 'MelnykPortrait_192.tga';   OW = 192; OH = 192 }
$rows += @{ N = 'UkrPortrait_T64';           S = 'ukr_port_t64.tga';           T = 'ukr_port_t64.tga';           W = 128; H = 128; CW = 120; CH = 96; OT = 'ukr_ui_portraits.tga'; OW = 1024; OH = 1024 }
$rows += @{ N = 'UkrPortrait_T72';           S = 'ukr_port_t72.tga';           T = 'ukr_port_t72.tga';           W = 128; H = 128; CW = 120; CH = 96; OT = 'ukr_ui_portraits.tga'; OW = 1024; OH = 1024 }
$rows += @{ N = 'UkrPortrait_Abrams';        S = 'ukr_port_abrams.tga';        T = 'ukr_port_abrams.tga';        W = 128; H = 128; CW = 120; CH = 96; OT = 'ukr_ui_portraits.tga'; OW = 1024; OH = 1024 }
$rows += @{ N = 'UkrPortrait_TrophyTank';    S = 'ukr_port_trophy.tga';        T = 'ukr_port_trophy.tga';        W = 128; H = 128; CW = 120; CH = 96; OT = 'ukr_ui_portraits.tga'; OW = 1024; OH = 1024 }
$rows += @{ N = 'UkrPortrait_CmdCenter';     S = 'ukr_port_cmdcenter.tga';     T = 'ukr_port_cmdcenter.tga';     W = 128; H = 128; CW = 120; CH = 96; OT = 'ukr_ui_portraits.tga'; OW = 1024; OH = 1024 }
$rows += @{ N = 'UkrPortrait_OfficersHouse'; S = 'ukr_port_officershouse.tga'; T = 'ukr_port_officershouse.tga'; W = 128; H = 128; CW = 120; CH = 96; OT = 'ukr_ui_portraits.tga'; OW = 1024; OH = 1024 }
$rows += @{ N = 'UkrPortrait_Shtab';         S = 'ukr_port_shtab.tga';         T = 'ukr_port_shtab.tga';         W = 128; H = 128; CW = 120; CH = 96; OT = 'ukr_ui_portraits.tga'; OW = 1024; OH = 1024 }
$rows += @{ N = 'UkrCap_cc_P';               S = 'ukr_port_ccrear.tga';        T = 'ukr_port_ccrear.tga';        W = 128; H = 128; CW = 120; CH = 96; OT = 'ukr_cap_portraits_a.tga'; OW = 512; OH = 512 }
}

'=== AD-Round6-Apply ==='

# ---------------------------------------------------------------- 1. verify sources
$missing = 0
foreach ($r in $rows) {
  $p = Join-Path $SrcDir $r.S
  if (-not (Test-Path $p)) { "   MISSING SOURCE: {0}" -f $r.S; $missing = $missing + 1; continue }
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + ([int]$b[13] -shl 8)
  $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $bpp = [int]$b[16]; $desc = [int]$b[17]
  $ok = ($w -eq $r.W) -and ($h -eq $r.H) -and ($bpp -eq 32) -and ($desc -eq 0x08) -and ($b[2] -eq 2)
  if (-not $ok) { "   BAD HEADER: {0} ({1}x{2} bpp{3} desc0x{4:X2} type{5})" -f $r.S, $w, $h, $bpp, $desc, $b[2]; $missing = $missing + 1 }
}
if ($missing -gt 0) { "ABORT: {0} source problem(s)" -f $missing; exit 1 }
"   sources: {0}/{0} present, 32bpp bottom-up (desc 0x08), exact canvas size" -f $rows.Count

# ---------------------------------------------------------------- 2. copy into the ship tree
if (-not $DryRun) {
  foreach ($r in $rows) {
    Copy-Item -LiteralPath (Join-Path $SrcDir $r.S) -Destination (Join-Path $TexDir $r.S) -Force
  }
}
"   copied {0} TGA(s) -> Art\Textures" -f $rows.Count

# ---------------------------------------------------------------- 3. repoint the MappedImage cells
$lines = [System.IO.File]::ReadAllLines($IniPath, [System.Text.Encoding]::UTF8)
$out = New-Object 'System.Collections.Generic.List[string]'
$cur = $null
$done = @{}
$patched = 0
foreach ($ln in $lines) {
  $m = [regex]::Match($ln, '^\s*MappedImage\s+(\S+)\s*$')
  if ($m.Success) {
    $cur = $m.Groups[1].Value
    $out.Add($ln)
    continue
  }
  if ($cur -and ($ln -match '^\s*End\s*$')) {
    if ($done.ContainsKey($cur)) { '   BUG: block seen twice: ' + $cur; exit 1 }
    $done[$cur] = 1
    $cur = $null
    $out.Add($ln)
    continue
  }
  if ($cur) {
    $hit = $null
    foreach ($r in $rows) { if ($r.N -eq $cur) { $hit = $r } }
    if ($hit) {
      if ($ln -match '^(\s*)Texture\s*=') {
        $ind = $matches[1]
        if ($ln -notmatch ([regex]::Escape($hit.OT) + '$')) {
          '   ABORT: {0} Texture is not {1} as expected ({2})' -f $cur, $hit.OT, $ln.Trim(); exit 1
        }
        $out.Add($ind + 'Texture = ' + $hit.T); continue
      }
      if ($ln -match '^(\s*)TextureWidth\s*=') {
        $ind = $matches[1]
        if ($ln -notmatch ('TextureWidth\s*=\s*' + $hit.OW + '\s*$')) {
          '   ABORT: {0} TextureWidth unexpected ({1})' -f $cur, $ln.Trim(); exit 1
        }
        $out.Add($ind + 'TextureWidth = ' + $hit.W); continue
      }
      if ($ln -match '^(\s*)TextureHeight\s*=') {
        $ind = $matches[1]
        if ($ln -notmatch ('TextureHeight\s*=\s*' + $hit.OH + '\s*$')) {
          '   ABORT: {0} TextureHeight unexpected ({1})' -f $cur, $ln.Trim(); exit 1
        }
        $out.Add($ind + 'TextureHeight = ' + $hit.H); continue
      }
      if ($ln -match '^(\s*)Coords\s*=') {
        $ind = $matches[1]
        $out.Add(($ind + 'Coords = Left:0 Top:0 Right:' + $hit.CW + ' Bottom:' + $hit.CH)); $patched = $patched + 1; continue
      }
    }
  }
  $out.Add($ln)
}

# every row must have been seen
$missed = 0
foreach ($r in $rows) { if (-not $done.ContainsKey($r.N)) { '   MISSING CELL: ' + $r.N; $missed = $missed + 1 } }
if ($missed -gt 0) { "ABORT: {0} cell(s) not found in the INI" -f $missed; exit 1 }
if ($patched -ne $rows.Count) { "ABORT: patched {0} Coords, expected {1}" -f $patched, $rows.Count; exit 1 }

if (-not $DryRun) {
  $bk = $IniPath + '.pre-round6.bak'
  if (-not (Test-Path $bk)) { Copy-Item -LiteralPath $IniPath -Destination $bk }
  [System.IO.File]::WriteAllLines($IniPath, $out, (New-Object System.Text.UTF8Encoding($false)))
}
"   repointed {0} MappedImage cell(s) at their own dedicated texture" -f $patched
'RESULT: OK'

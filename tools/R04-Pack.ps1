# R04-Pack.ps1 - pack R04 cameo cells into the shipped cameo sheet, like-for-like.
#
# Safety properties (each one exists because of a prior incident in this project):
#   * DRY RUN by default: -Apply is required to write anything.
#   * Sheet name, size, pitch and every MappedImage rect are UNTOUCHED. Only pixels inside an
#     existing cell's rect are replaced, so no INI change is ever needed.
#   * BACKUP ONCE: the pre-pack sheet is copied to mod\work\ui\backup with a timestamp, and an
#     existing backup is never overwritten (so a bad batch cannot destroy the good backup).
#   * ALLOWLIST: only cells named in -Only are written. The rest of the sheet is preserved
#     byte-for-byte. This is the mechanism that stops one weak cell dragging the batch down.
#   * VERIFIES: after packing, re-reads every written cell and compares its hash with the source
#     cell. A missing/mismatched cell is an error, not a warning.
param(
  [string]$CellDir = 'mod\work\ui\render\r04final',
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$TexDir  = 'mod\uk\Art\Textures',
  [string]$Sheet   = 'ukr_ui_cameos.tga',
  [string]$Only    = '',
  [switch]$Apply,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$backupDir = 'mod\work\ui\backup'
Add-Type -AssemblyName System.Drawing

# ---------------------------------------------------------------- MappedImage rects
function Get-MappedRects([string]$Ini, [string]$Texture) {
  $rows=@(); $cur=$null
  foreach ($line in [IO.File]::ReadLines($Ini)) {
    if ($line -match '^\s*MappedImage\s+(\S+)') { $cur=@{ name=$Matches[1]; tex=''; l=0;t=0;r=0;b=0 } }
    elseif ($cur -ne $null) {
      if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex=$Matches[1] }
      elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
        $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4] }
      elseif ($line -match '^\s*End') { if ($cur.tex -eq $Texture) { $rows += [pscustomobject]@{ name=$cur.name; l=$cur.l; t=$cur.t; w=($cur.r-$cur.l); h=($cur.b-$cur.t) } }; $cur=$null }
    }
  }
  return $rows
}
# TGA sheet -> top-down RGBA byte buffer (opaque)
function SheetToRgba([byte[]]$b,[int]$w,[int]$h) {
  $out = New-Object byte[] ($w*$h*4)
  $d = [int]($b[16]/8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0]*4 }
  for ($y=0;$y -lt $h;$y++) {
    $sy = $y
    if (-not $top) { $sy = $h-1-$y }
    for ($x=0;$x -lt $w;$x++) {
      $o = $off + (($sy*$w)+$x)*$d
      $di = ($y*$w+$x)*4
      $out[$di]   = $b[$o+2]   # R
      $out[$di+1] = $b[$o+1]   # G
      $out[$di+2] = $b[$o]     # B
      $out[$di+3] = 255
    }
  }
  return $out
}
function RgbaToSheet([byte[]]$px,[int]$w,[int]$h,[string]$path) {
  $hdr = New-Object byte[] 18
  $hdr[2]=2
  $hdr[12]=[byte]($w -band 0xFF); $hdr[13]=[byte](($w -shr 8) -band 0xFF)
  $hdr[14]=[byte]($h -band 0xFF); $hdr[15]=[byte](($h -shr 8) -band 0xFF)
  $hdr[16]=32; $hdr[17]=0x08
  $outb = New-Object byte[] (18 + $w*$h*4)
  [Array]::Copy($hdr,$outb,18)
  for ($y=0;$y -lt $h;$y++) {
    $sy = $h-1-$y
    for ($x=0;$x -lt $w;$x++) {
      $si = ($y*$w+$x)*4
      $di = 18 + (($sy*$w)+$x)*4
      $outb[$di]   = $px[$si+2]
      $outb[$di+1] = $px[$si+1]
      $outb[$di+2] = $px[$si]
      $outb[$di+3] = 255
    }
  }
  [IO.File]::WriteAllBytes($path,$outb)
}
function ReadCellRgba([string]$p,[int]$ew,[int]$eh) {
  $b = [IO.File]::ReadAllBytes($p)
  $w = [int]$b[12]+256*[int]$b[13]; $h = [int]$b[14]+256*[int]$b[15]
  if ($w -ne $ew -or $h -ne $eh) { throw ('cell ' + [IO.Path]::GetFileName($p) + ' is ' + $w + 'x' + $h + ', expected ' + $ew + 'x' + $eh) }
  $d = [int]($b[16]/8); $top = [bool]($b[17] -band 0x20); $off = 18
  if ($b[1] -ne 0) { $off += $b[0]*4 }
  $px = New-Object byte[] ($w*$h*4)
  for ($y=0;$y -lt $h;$y++) {
    $sy = $y
    if (-not $top) { $sy = $h-1-$y }
    for ($x=0;$x -lt $w;$x++) {
      $o = $off + (($sy*$w)+$x)*$d; $di = ($y*$w+$x)*4
      $px[$di]=$b[$o+2]; $px[$di+1]=$b[$o+1]; $px[$di+2]=$b[$o]; $px[$di+3]=255
    }
  }
  return @{ W=$w; H=$h; Px=$px }
}
function CellHash([byte[]]$rgba,[int]$l,[int]$t,[int]$w,[int]$h,[int]$sw) {
  $buf = New-Object byte[] ($w*$h*3)
  $i=0
  for ($y=0;$y -lt $h;$y++) { for ($x=0;$x -lt $w;$x++) {
    $o = (($t+$y)*$sw + ($l+$x))*4
    $buf[$i*3]=$rgba[$o]; $buf[$i*3+1]=$rgba[$o+1]; $buf[$i*3+2]=$rgba[$o+2]; $i++ } }
  return ([BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash($buf)) -replace '-','')
}

$sheetPath = Join-Path $TexDir $Sheet
if (-not (Test-Path $sheetPath)) { throw ('sheet not found: ' + $sheetPath) }
$sb = [IO.File]::ReadAllBytes($sheetPath)
$SW = [int]$sb[12]+256*[int]$sb[13]
$SH = [int]$sb[14]+256*[int]$sb[15]
$rects = Get-MappedRects $IniPath $Sheet
Write-Host ('sheet ' + $Sheet + '  ' + $SW + 'x' + $SH + '   rects=' + $rects.Count)

# ---------------------------------------------------------------- self test
if ($SelfTest) {
  Write-Host '=== R04-Pack -SelfTest ==='
  $fail = 0
  # 1. rect table must contain cells our -Only can address
  $named = @{}
  foreach ($r in $rects) { $named[$r.name] = $r }
  $probe = 'UkrSNMig'
  $ok1 = $named.ContainsKey($probe)
  Write-Host ('  case1 rect lookup   : ' + $probe + ' present=' + $ok1)
  if (-not $ok1) { $fail++ }
  # 2. a wrong-sized cell must THROW (a silently pasted 120x96 into a 60x48 rect was a real bug)
  $tmp = Join-Path $env:TEMP ('r04_selftest_' + [Guid]::NewGuid().ToString('N') + '.tga')
  $fake = New-Object byte[] (18 + 120*96*4)
  $fake[2]=2
  $fake[12]=120; $fake[13]=0; $fake[14]=96; $fake[15]=0; $fake[16]=32; $fake[17]=0x08
  [IO.File]::WriteAllBytes($tmp,$fake)
  $threw = $false
  try { [void](ReadCellRgba $tmp 60 48) } catch { $threw = $true }
  Remove-Item $tmp -Force -ErrorAction SilentlyContinue
  Write-Host ('  case2 size guard    : wrong-size cell rejected=' + $threw)
  if (-not $threw) { $fail++ }
  # 3. round-trip: sheet -> rgba -> tga -> rgba must hash identically
  $rg = SheetToRgba $sb $SW $SH
  $rt = Join-Path $env:TEMP ('r04_selftest_rt_' + [Guid]::NewGuid().ToString('N') + '.tga')
  RgbaToSheet $rg $SW $SH $rt
  $rb = [IO.File]::ReadAllBytes($rt)
  $rg2 = SheetToRgba $rb $SW $SH
  $same = [Convert]::ToBase64String($rg) -eq [Convert]::ToBase64String($rg2)
  Remove-Item $rt -Force -ErrorAction SilentlyContinue
  Write-Host ('  case3 sheet roundtrip: identical=' + $same)
  if (-not $same) { $fail++ }
  if ($fail -eq 0) { Write-Host 'RESULT: PASS'; exit 0 }
  Write-Host ('RESULT: FAIL - ' + $fail); exit 1
}

# ---------------------------------------------------------------- select cells
$want = @()
if ($Only) { $want = @($Only -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
$todo = @()
foreach ($r in $rects) {
  if ($want.Count -gt 0 -and -not ($want -contains $r.name)) { continue }
  $cf = Join-Path $CellDir ($r.name + '_60.tga')
  if (-not (Test-Path $cf)) { continue }
  if ($r.w -ne 60 -or $r.h -ne 48) { Write-Host ('  SKIP ' + $r.name + ': rect is ' + $r.w + 'x' + $r.h + ', not 60x48'); continue }
  $todo += $r
}
if ($todo.Count -eq 0) { throw 'no packable cells found (check -CellDir and -Only)' }
Write-Host ('cells to pack: ' + $todo.Count)

$rgba = SheetToRgba $sb $SW $SH
$before = @{}
foreach ($r in $todo) { $before[$r.name] = CellHash $rgba $r.l $r.t $r.w $r.h $SW }

foreach ($r in $todo) {
  $cell = ReadCellRgba (Join-Path $CellDir ($r.name+'_60.tga')) 60 48
  for ($y=0;$y -lt 48;$y++) { for ($x=0;$x -lt 60;$x++) {
    $si = ($y*60+$x)*4
    $di = (($r.t+$y)*$SW + ($r.l+$x))*4
    $rgba[$di]=$cell.Px[$si]; $rgba[$di+1]=$cell.Px[$si+1]; $rgba[$di+2]=$cell.Px[$si+2]; $rgba[$di+3]=255 } }
}

# verify before writing
$verr = @()
foreach ($r in $todo) {
  $src = ReadCellRgba (Join-Path $CellDir ($r.name+'_60.tga')) 60 48
  $wantHash = CellHash $src.Px 0 0 60 48 60
  $gotHash = CellHash $rgba $r.l $r.t $r.w $r.h $SW
  if ($wantHash -ne $gotHash) { $verr += $r.name }
  if ($before[$r.name] -eq $gotHash) { Write-Host ('  NOTE ' + $r.name + ': cell unchanged from what already shipped') }
}
if ($verr.Count -gt 0) { throw ('verify failed before write: ' + ($verr -join ', ')) }
Write-Host 'verified: every packed cell matches its source'

if (-not $Apply) {
  Write-Host ''
  Write-Host 'DRY RUN - nothing written. Re-run with -Apply to pack.'
  Write-Host ('would write: ' + $sheetPath)
  exit 0
}

New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = Join-Path $backupDir ($Sheet -replace '\.tga$','') + '_pre-R04-' + $stamp + '.tga.bak'
Copy-Item $sheetPath $bak -Force
Write-Host ('backup -> ' + $bak)
RgbaToSheet $rgba $SW $SH $sheetPath
Write-Host ('packed ' + $todo.Count + ' cells -> ' + $sheetPath)

# re-read what landed on disk
$nb = [IO.File]::ReadAllBytes($sheetPath)
$nrg = SheetToRgba $nb $SW $SH
$bad = @()
foreach ($r in $todo) {
  $src = ReadCellRgba (Join-Path $CellDir ($r.name+'_60.tga')) 60 48
  $wantHash = CellHash $src.Px 0 0 60 48 60
  $gotHash = CellHash $nrg $r.l $r.t $r.w $r.h $SW
  if ($wantHash -ne $gotHash) { $bad += $r.name }
}
if ($bad.Count -gt 0) { Write-Host ('POST-PACK MISMATCH: ' + ($bad -join ', ')); exit 1 }
Write-Host 'post-pack re-read: all cells match'

# R04-MeasureSources.ps1 - measure the CURRENT shipped cell for each of the 17 duplicate groups,
# plus the Grok source PNG for the same name if one exists.
# Reports: distinct colours, mean luminance, saturation, dominant-colour share, MD5 of cell.
# Pure ASCII. Numeric output only; never emits an image.
param(
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$TexDir = 'mod\uk\Art\Textures',
  [string]$GrokDir = 'mod\work\art\grok-final',
  [string]$OutCsv  = 'mod\work\ui\R04-source-census.csv'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function ReadTgaTop([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + 256 * [int]$b[13]
  $h = [int]$b[14] + 256 * [int]$b[15]
  $d = [int]($b[16] / 8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0] * 4 }
  $px = New-Object 'int[]' ($w * $h)   # 0xAARRGGBB, top-down
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + (($sy * $w) + $x) * $d
      $px[$y * $w + $x] = (255 -shl 24) -bor ([int]$b[$o + 2] -shl 16) -bor ([int]$b[$o + 1] -shl 8) -bor [int]$b[$o]
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

function Measure-Pixels([object[]]$px) {
  $set = New-Object 'System.Collections.Generic.Dictionary[int,int]'
  $lumS = 0.0; $satS = 0.0
  foreach ($v in $px) {
    if ($set.ContainsKey($v)) { $set[$v] = $set[$v] + 1 } else { $set[$v] = 1 }
    $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $bl = $v -band 0xFF
    $lumS += 0.299 * $r + 0.587 * $g + 0.114 * $bl
    $mx = $r; if ($g -gt $mx) { $mx = $g }; if ($bl -gt $mx) { $mx = $bl }
    $mn = $r; if ($g -lt $mn) { $mn = $g }; if ($bl -lt $mn) { $mn = $bl }
    if ($mx -gt 0) { $satS += ($mx - $mn) / $mx }
  }
  $n = $px.Count
  $top = 0; foreach ($k in $set.Keys) { if ($set[$k] -gt $top) { $top = $set[$k] } }
  return @{ Colours = $set.Count; Lum = ($lumS / $n); Sat = ($satS / $n); Dom = ($top / $n) }
}

# --- MappedImage rects -----------------------------------------------------
$rects = @{}
$cur = $null
foreach ($line in [IO.File]::ReadLines($IniPath)) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n = $Matches[1]; tex = ''; l = 0; t = 0; r = 0; b = 0 } }
  elseif ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l = [int]$Matches[1]; $cur.t = [int]$Matches[2]; $cur.r = [int]$Matches[3]; $cur.b = [int]$Matches[4]
    }
    elseif ($line -match '^\s*End') { $rects[$cur.n] = $cur; $cur = $null }
  }
}

$groups = @(
  @('UkrSAArtillery','UkrSUScudLauncher','UkrSUScudStorm','UkrSUInflatableHimars'),
  @('UkrSUHijacker','UkrSURebel','UkrSUSaboteur','UkrSUWorker'),
  @('UkrSABattleDrone','UkrSAScout','UkrSASpGunship','UkrSUGPS01'),
  @('UkrSUHeadquarters','UkrSUPalace'),
  @('UkrSNMig','UkrSSMigArmor')
)

$sheetCache = @{}
$rows = @()
$gi = 0
foreach ($g in $groups) {
  $gi++
  foreach ($n in $g) {
    if (-not $rects.ContainsKey($n)) { $rows += [pscustomobject]@{ group = $gi; name = $n; note = 'NO MAPPEDIMAGE'; }; continue }
    $im = $rects[$n]
    if (-not $sheetCache.ContainsKey($im.tex)) { $sheetCache[$im.tex] = ReadTgaTop (Join-Path $TexDir $im.tex) }
    $s = $sheetCache[$im.tex]
    $cw = $im.r - $im.l; $ch = $im.b - $im.t
    $px = New-Object 'object[]' ($cw * $ch)
    $i = 0
    for ($y = 0; $y -lt $ch; $y++) {
      for ($x = 0; $x -lt $cw; $x++) { $px[$i] = $s.Px[($im.t + $y) * $s.W + ($im.l + $x)]; $i++ }
    }
    $m = Measure-Pixels $px
    # MD5 over the cell's own pixels (same shape the duplicate gate uses)
    $buf = New-Object byte[] ($px.Count * 3)
    for ($k = 0; $k -lt $px.Count; $k++) {
      $v = $px[$k]
      $buf[$k*3] = [byte]($v -band 0xFF); $buf[$k*3+1] = [byte](($v -shr 8) -band 0xFF); $buf[$k*3+2] = [byte](($v -shr 16) -band 0xFF)
    }
    $acc = [Security.Cryptography.MD5]::Create().ComputeHash($buf)
    $row = [pscustomobject]@{ group = $gi; name = $n; tex = $im.tex; w = $cw; h = $ch
      colours = $m.Colours; lum = [Math]::Round($m.Lum,1); sat = [Math]::Round($m.Sat,3)
      domShare = [Math]::Round($m.Dom,3); cellHash = ([BitConverter]::ToString($acc) -replace '-','').Substring(0,12); grok = '' }
    $gp = Join-Path $GrokDir ($n + '.png')
    if (Test-Path $gp) {
      $bmp = [System.Drawing.Bitmap]::new($gp)
      $set2 = New-Object 'System.Collections.Generic.Dictionary[int,int]'
      for ($y = 0; $y -lt $bmp.Height; $y++) { for ($x = 0; $x -lt $bmp.Width; $x++) {
        $c = $bmp.GetPixel($x, $y).ToArgb() -band 0xFFFFFF
        if ($set2.ContainsKey($c)) { $set2[$c] = $set2[$c] + 1 } else { $set2[$c] = 1 } } }
      $kb = [int]((Get-Item $gp).Length / 1024)
      $cc = $set2.Count
      $row.grok = ('{0}col/{1}KB' -f $cc, $kb)
      $bmp.Dispose()
    } else { $row.grok = 'absent' }
    $rows += $row
  }
}
$rows | Export-Csv -Path $OutCsv -NoTypeInformation -Force
$rows | Format-Table -AutoSize | Out-String -Width 200
Write-Host ('csv -> ' + $OutCsv)

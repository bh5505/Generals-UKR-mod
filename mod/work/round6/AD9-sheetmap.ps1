# AD9-sheetmap.ps1 - hash every sheet cell to find duplicate/filler cells, and dump a
# full index of which portrait cell holds which subject. Numbers only, no images.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$tex  = Join-Path $root 'mod\uk\Art\Textures'
Add-Type -AssemblyName System.Drawing

function ReadTgaTop([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w  = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h  = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $div = [int]([int]$b[16] / 8)
  $top = [bool](([int]$b[17]) -band 0x20)
  $off = 18 + [int]$b[0]
  $rgb = New-Object byte[] ($w * $h * 3)
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    $srow = $off + $sy * $w * $div
    for ($x = 0; $x -lt $w; $x++) {
      $i = $srow + $x * $div
      $d = ($y * $w + $x) * 3
      $rgb[$d]=$b[$i+2]; $rgb[$d+1]=$b[$i+1]; $rgb[$d+2]=$b[$i]
    }
  }
  return [pscustomobject]@{ W=$w; H=$h; RGB=$rgb }
}

function CellHash($img,$x0,$y0,$cw,$ch) {
  $sb = New-Object System.Text.StringBuilder
  for ($y=$y0; $y -lt ($y0+$ch); $y+=2) {
    for ($x=$x0; $x -lt ($x0+$cw); $x+=2) {
      $i = ($y*$img.W+$x)*3
      [void]$sb.Append([char](65 + [int](($img.RGB[$i] + $img.RGB[$i+1] + $img.RGB[$i+2]) / 16)))
    }
  }
  return $sb.ToString().GetHashCode().ToString('X8')
}

$sheet = ReadTgaTop (Join-Path $tex 'ukr_ui_portraits.tga')
Write-Output "SHEET $($sheet.W)x$($sheet.H)"

# read used cells from the INI so we only report cells that matter
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$c = Get-Content $ini
$s = ($c | Select-String -Pattern 'PORTRAITS-BEGIN').LineNumber
$e = ($c | Select-String -Pattern 'PORTRAITS-END').LineNumber
$cur='';$t='';$co='';$rows=@()
for ($i=$s; $i -lt $e; $i++){
  $l=$c[$i-1]
  if($l -match '^\s*MappedImage\s+(\S+)'){ $cur=$Matches[1] }
  elseif($l -match '^\s*Texture\s*=\s*(\S+)'){ $t=$Matches[1] }
  elseif($l -match '^\s*Coords\s*=\s*Left:(\d+)\s+Top:(\d+)\s+Right:(\d+)\s+Bottom:(\d+)'){
    $rows += [pscustomobject]@{Image=$cur;Texture=$t;L=[int]$Matches[1];T=[int]$Matches[2];R=[int]$Matches[3];B=[int]$Matches[4]}
  }
}

Write-Output ''
Write-Output '=== ALL SHIPPED SelectPortrait IMAGES (37) ==='
$out = @()
foreach ($r in $rows) {
  if ($r.Texture -ne 'ukr_ui_portraits.tga') {
    $out += [pscustomobject]@{ Image=$r.Image; Source='GEN-PHOTO'; Texture=$r.Texture; Cell="full"; Hash='-'; Colours=0 }
    continue
  }
  $cw = $r.R - $r.L; $ch = $r.B - $r.T
  $hsh = CellHash $sheet $r.L $r.T $cw $ch
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for($y=$r.T;$y -lt $r.B;$y++){ for($x=$r.L;$x -lt $r.R;$x++){
    $i=($y*$sheet.W+$x)*3
    [void]$set.Add(([int]$sheet.RGB[$i] -shl 16) -bor ([int]$sheet.RGB[$i+1] -shl 8) -bor [int]$sheet.RGB[$i+2]) } }
  $out += [pscustomobject]@{ Image=$r.Image; Source='STENCIL-SHEET'; Texture=$r.Texture; Cell="$($r.L),$($r.T)"; Hash=$hsh; Colours=$set.Count }
}
$out | Format-Table -AutoSize | Out-String -Width 200 | Write-Output

Write-Output ''
Write-Output '=== DUPLICATE CELLS INSIDE THE STENCIL SHEET ==='
$dups = $out | Where-Object { $_.Source -eq 'STENCIL-SHEET' } | Group-Object Hash | Where-Object { $_.Count -gt 1 }
if ($dups) {
  foreach ($g in $dups) {
    Write-Output ("  hash {0} used {1}x :" -f $g.Name, $g.Count)
    foreach ($m in $g.Group) { Write-Output ("     {0,-28} cell {1}" -f $m.Image, $m.Cell) }
  }
} else { Write-Output '  none' }

Write-Output ''
Write-Output '=== CELL OCCUPANCY: which of the 64 slots are actually used ==='
$used = @{}
foreach ($r in $rows) { if ($r.Texture -eq 'ukr_ui_portraits.tga') { $used["$($r.L),$($r.T)"] = 1 } }
$usedCount = ($rows | Where-Object { $_.Texture -eq 'ukr_ui_portraits.tga' }).Count
Write-Output "  cells wired: $usedCount of 64 grid slots"
$empty = 0
for ($row=0;$row -lt 8;$row++){ for($col=0;$col -lt 8;$col++){
  $x=$col*124+1; $y=$row*100+1
  if ($x+120 -gt $sheet.W -or $y+96 -gt $sheet.H){ continue }
  if (-not $used.ContainsKey("$x,$y")) { $empty++ }
}}
Write-Output "  grid slots not wired: $empty"

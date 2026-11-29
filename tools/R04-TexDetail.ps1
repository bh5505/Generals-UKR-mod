# R04-TexDetail.ps1 - measure whether a model's textures carry local detail (panel lines, edges)
# or are near-flat. Decides honestly whether a model CAN read at 60x48.
# Reports per texture: size, mean lum, p5..p95 spread, and mean LOCAL gradient (detail energy).
param([Parameter(Mandatory=$true)][string]$Model, [string]$TexDir = 'mod\uk\Art\Textures')
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int64]$d[$o]) -bor ([int64]$d[$o+1] -shl 8) -bor ([int64]$d[$o+2] -shl 16) -bor ([int64]$d[$o+3] -shl 24) }
$b = [IO.File]::ReadAllBytes($Model)
$names = New-Object System.Collections.Generic.List[string]
$script:B = $b; $script:N = $names
function Walk([int]$pos, [int]$end) {
  while (($pos + 8) -le $end) {
    $cid = U32 $script:B $pos
    $raw = U32 $script:B ($pos + 4)
    $kids = [bool](($raw -band 0x80000000L) -ne 0)
    $size = $raw -band 0x7FFFFFFFL
    $data = $pos + 8; $cend = $data + $size
    if ($cend -gt $end) { break }
    if ($cid -eq 0x32 -and $size -gt 0) {
      $s = [Text.Encoding]::ASCII.GetString($b, $data, [Math]::Min($size, 64))
      $z = $s.IndexOf([char]0); if ($z -ge 0) { $s = $s.Substring(0, $z) }
      if (-not $script:N.Contains($s)) { $script:N.Add($s) }
    }
    if ($kids) { Walk $data $cend }
    $pos = $cend
  }
}
Walk 0 $b.Length
Write-Host ('model: ' + (Split-Path $Model -Leaf))
Write-Host ''
foreach ($n in $names) {
  $p = Join-Path $TexDir ($n -replace '(?i)\.(tga|dds)$','')
  $p = $p + '.tga'
  if (-not (Test-Path $p)) { '{0,-30} MISSING' -f $n; continue }
  $t = [IO.File]::ReadAllBytes($p)
  $w = [int]$t[12] + 256*[int]$t[13]; $h = [int]$t[14] + 256*[int]$t[15]
  $d = [int]($t[16]/8); $off = 18
  if ($t[1] -ne 0) { $off += $t[0]*4 }
  $lum = New-Object 'double[]' ($w*$h)
  for ($y=0;$y -lt $h;$y++){ for($x=0;$x -lt $w;$x++){
    $o = $off + (($y*$w)+$x)*$d
    if ($o+2 -ge $t.Length) { continue }
    $lum[$y*$w+$x] = 0.299*$t[$o+2] + 0.587*$t[$o+1] + 0.114*$t[$o] } }
  $sorted = New-Object 'double[]' ($w*$h)
  [Array]::Copy($lum, $sorted, $w*$h)
  [Array]::Sort($sorted)
  $p5 = $sorted[[int]($w*$h*0.05)]; $p95 = $sorted[[int]($w*$h*0.95)]
  $mean = 0.0; foreach ($v in $lum) { $mean += $v }; $mean /= ($w*$h)
  # local gradient = mean |dx|+|dy| : panel lines and edges raise this
  $gsum = 0.0; $gn = 0
  for ($y=1;$y -lt $h-1;$y++){ for($x=1;$x -lt $w-1;$x++){
    $i = $y*$w+$x
    $gsum += [Math]::Abs($lum[$i+1]-$lum[$i-1]) + [Math]::Abs($lum[$i+$w]-$lum[$i-$w])
    $gn++ } }
  $grad = $gsum / [Math]::Max(1,$gn)
  '{0,-30} {1,3}x{2,-3} mean={3,5:N0} p5..p95={4,3:N0}..{5,3:N0} spread={6,3:N0} localGrad={7,5:N2}' -f $n,$w,$h,$mean,$p5,$p95,($p95-$p5),$grad
}

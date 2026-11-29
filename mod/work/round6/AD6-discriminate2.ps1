# AD6-discriminate2.ps1 - provenance of LIVE 48s for all three generals
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
function ReadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $row = $h - 1 - $y
    $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) {
      $i = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, [int]$b[$i + 2], [int]$b[$i + 1], [int]$b[$i]))
    }
  }
  return $bmp
}
function LoadAny([string]$p) { if ($p -match '\.tga$') { return (ReadTgaTopDown $p) } else { return (New-Object System.Drawing.Bitmap($p)) } }
function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }
function Fp($bmp, [int]$x0, [int]$y0, [int]$size, [int]$g) {
  $v = New-Object 'double[]' ($g*$g)
  for ($gy=0; $gy -lt $g; $gy++) { for ($gx=0; $gx -lt $g; $gx++) {
      $ax=[int][Math]::Floor($x0 + $gx*$size/$g); $bx=[int][Math]::Floor($x0 + ($gx+1)*$size/$g)-1
      $ay=[int][Math]::Floor($y0 + $gy*$size/$g); $by=[int][Math]::Floor($y0 + ($gy+1)*$size/$g)-1
      if ($bx -lt $ax) { $bx = $ax }; if ($by -lt $ay) { $by = $ay }
      $s=0.0;$n=0
      for($y=$ay;$y -le $by;$y++){for($x=$ax;$x -le $bx;$x++){$s+=(Lum $bmp.GetPixel($x,$y));$n++}}
      $v[$gy*$g+$gx] = $s/$n } }
  $mean = ($v | Measure-Object -Average).Average
  $var = 0.0; foreach ($t in $v) { $var += ($t-$mean)*($t-$mean) }
  $sd = [Math]::Sqrt($var / $v.Count); if ($sd -lt 1e-6) { $sd = 1e-6 }
  for ($i=0;$i -lt $v.Count;$i++) { $v[$i] = ($v[$i]-$mean)/$sd }
  return ,$v
}
function Corr($a, $b) { $s=0.0; for ($i=0;$i -lt $a.Count;$i++) { $s += $a[$i]*$b[$i] } return $s/$a.Count }

$live = @{}
foreach ($g in 'Zelensky','Hrom','Melnyk') {
  $b = LoadAny (Join-Path $root ('mod\uk\Art\Textures\' + $g + 'Portrait_48.tga'))
  $live[$g] = Fp $b 0 0 48 16
  $b.Dispose()
}
$refs = @{}
foreach ($pair in @(@('zel','mod\work\round6\out\zelenskyy.png'),@('hrom','mod\work\round6\out\hrom.png'),@('melnyk','mod\work\round6\out\melnyk.png'))) {
  $b = LoadAny (Join-Path $root $pair[1])
  $refs["GEN-" + $pair[0]] = Fp $b 0 0 192 16
  $b.Dispose()
}
foreach ($pair in @(@('zel','mod\work\portraits\prev_zel_192.png'),@('hrom','mod\work\portraits\prev_hrom_192.png'),@('melnyk','mod\work\portraits\prev_melnyk_192.png'))) {
  $p = Join-Path $root $pair[1]
  if (-not (Test-Path $p)) { continue }
  $b = LoadAny $p
  $refs["REAL-" + $pair[0]] = Fp $b 0 0 192 16
  $b.Dispose()
}

"{0,-10} {1,-10} {2,8}" -f 'LIVE48','candidate','r'
foreach ($lg in $live.Keys) {
  $best = $null; $bestR = -2.0
  foreach ($rk in $refs.Keys) {
    $r = Corr $live[$lg] $refs[$rk]
    "{0,-10} {1,-10} {2,8:N3} {3}" -f $lg, $rk, $r, $(if ($r -gt 0.80) { '<<< MATCH' } else { '' })
    if ($r -gt $bestR) { $bestR = $r; $best = $rk }
  }
  "  => LIVE ${lg}_48 matches $best (r=$('{0:N3}' -f $bestR))"
  ''
}

# prosody.ps1 -- intra-clip F0 variation. The single best objective proxy for
# "monotone robot" vs "a person saying a line".
param(
  [Parameter(Mandatory=$true)][string[]]$Path
)
$ErrorActionPreference = 'Stop'

function ReadWav([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  $off = -1; $len = 0
  for ($i = 12; $i -lt $b.Length - 8; $i++) {
    if ($b[$i] -eq 0x64 -and $b[$i+1] -eq 0x61 -and $b[$i+2] -eq 0x74 -and $b[$i+3] -eq 0x61) { $off = $i + 8; $len = [BitConverter]::ToUInt32($b, $i + 4); break }
  }
  if ($off -lt 0) { return $null }
  $n = [int]($len / 2)
  $x = New-Object 'double[]' $n
  for ($j = 0; $j -lt $n; $j++) { $x[$j] = [BitConverter]::ToInt16($b, $off + $j * 2) }
  return ,$x
}
function FFT([double[]]$re, [double[]]$im) {
  $n = $re.Length; $j = 0
  for ($i = 1; $i -lt $n; $i++) {
    $bit = $n -shr 1
    while ($j -band $bit) { $j = $j -bxor $bit; $bit = $bit -shr 1 }
    $j = $j -bxor $bit
    if ($i -lt $j) { $t = $re[$i]; $re[$i] = $re[$j]; $re[$j] = $t; $t = $im[$i]; $im[$i] = $im[$j]; $im[$j] = $t }
  }
  $len = 2
  while ($len -le $n) {
    $ang = -2.0 * [math]::PI / $len; $wr = [math]::Cos($ang); $wi = [math]::Sin($ang)
    for ($i = 0; $i -lt $n; $i += $len) {
      $cr = 1.0; $ci = 0.0; $half = $len -shr 1
      for ($k = 0; $k -lt $half; $k++) {
        $ur = $re[$i+$k]; $ui = $im[$i+$k]
        $vr = $re[$i+$k+$half]*$cr - $im[$i+$k+$half]*$ci
        $vi = $re[$i+$k+$half]*$ci + $im[$i+$k+$half]*$cr
        $re[$i+$k] = $ur+$vr; $im[$i+$k] = $ui+$vi
        $re[$i+$k+$half] = $ur-$vr; $im[$i+$k+$half] = $ui-$vi
        $nr = $cr*$wr - $ci*$wi; $ci = $cr*$wi + $ci*$wr; $cr = $nr
      }
    }
    $len = $len -shl 1
  }
}
function FrameF0([double[]]$s, [int]$start, [int]$n, [int]$rate) {
  $mean = 0.0
  for ($i = 0; $i -lt $n; $i++) { $mean += $s[$start+$i] }
  $mean /= $n
  $re = New-Object 'double[]' $n; $im = New-Object 'double[]' $n
  for ($i = 0; $i -lt $n; $i++) {
    $w = 0.5 - 0.5*[math]::Cos(2.0*[math]::PI*$i/($n-1))
    $re[$i] = ($s[$start+$i] - $mean) * $w
  }
  FFT $re $im
  for ($i = 0; $i -lt $n; $i++) { $p = $re[$i]*$re[$i] + $im[$i]*$im[$i]; $re[$i] = $p; $im[$i] = 0.0 }
  # ifft
  for ($i = 0; $i -lt $n; $i++) { $im[$i] = -$im[$i] }
  FFT $re $im
  for ($i = 0; $i -lt $n; $i++) { $re[$i] = $re[$i]/$n }
  $r0 = $re[0]
  if ($r0 -le 0) { return 0.0 }
  $lagMin = [int]($rate/400.0); $lagMax = [int]($rate/60.0)
  if ($lagMax -ge $n-1) { $lagMax = $n-2 }
  $best = -2.0; $bestLag = 0
  for ($lag = $lagMin; $lag -le $lagMax; $lag++) {
    $norm = ($n-$lag)/[double]$n
    $v = $re[$lag]/($r0*$norm)
    if ($v -gt $best) { $best = $v; $bestLag = $lag }
  }
  if ($bestLag -le 0 -or $best -lt 0.10) { return 0.0 }
  $thr = $best*0.85
  for ($lag = $lagMin+1; $lag -lt $bestLag; $lag++) {
    $v  = $re[$lag]/($r0*(($n-$lag)/[double]$n))
    $vp = $re[$lag-1]/($r0*(($n-($lag-1))/[double]$n))
    $vn = $re[$lag+1]/($r0*(($n-($lag+1))/[double]$n))
    if ($v -ge $vp -and $v -ge $vn -and $v -ge $thr) { $bestLag = $lag; break }
  }
  return $rate/[double]$bestLag
}

"NAME`tFRAMES`tF0MEAN`tF0SD`tF0RANGE_SEMITONES`tF0CV_PCT"
foreach ($p in $Path) {
  Get-ChildItem $p -Filter *.wav -File -ErrorAction SilentlyContinue | ForEach-Object {
    $file = $_.FullName
    $s = ReadWav $file
    if ($null -eq $s) { return }
    $rate = 22050; $n = 2048
    $hop = [int]($rate * 0.01)
    $f0 = New-Object System.Collections.ArrayList
    for ($o = 0; $o + $n -le $s.Length; $o += $hop) {
      $e = 0.0
      for ($i = 0; $i -lt $n; $i += 8) { $e += $s[$o+$i]*$s[$o+$i] }
      if ($e -lt ($n*2000.0)) { continue }
      $v = FrameF0 $s $o $n $rate
      if ($v -gt 60 -and $v -lt 420) { [void]$f0.Add($v) }
    }
    if ($f0.Count -lt 5) { "$([IO.Path]::GetFileNameWithoutExtension($file))`t$($f0.Count)`t-`t-`t-`t-"; return }
    $arr = @($f0 | Sort-Object)
    $mean = ($arr | Measure-Object -Average).Average
    $sd = [math]::Sqrt((($arr | ForEach-Object { ($_-$mean)*($_-$mean) } | Measure-Object -Sum).Sum) / $arr.Count)
    $lo = $arr[0]; $hi = $arr[$arr.Count-1]
    $semi = 12.0 * [math]::Log($hi/[math]::Max($lo,1.0)) / [math]::Log(2.0)
    $cv = 100.0 * $sd / [math]::Max($mean, 1.0)
    "{0}`t{1}`t{2:N1}`t{3:N1}`t{4:N1}`t{5:N1}" -f [IO.Path]::GetFileNameWithoutExtension($file), $f0.Count, $mean, $sd, $semi, $cv
  }
}

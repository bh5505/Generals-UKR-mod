# wav-analyze.ps1 -- objective audio metrics for 16-bit PCM WAVs. Pure ASCII.
# No external deps: RIFF parse by hand, radix-2 FFT in managed code.
param(
  [Parameter(Mandatory=$true)][string[]]$Path,
  [int]$Frame = 32768,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'

function Get-WavInfo([string]$file) {
  $b = [System.IO.File]::ReadAllBytes($file)
  if ($b.Length -lt 44) { throw "too short: $file" }
  if ($b[0] -ne 0x52 -or $b[1] -ne 0x49 -or $b[2] -ne 0x46 -or $b[3] -ne 0x46) { throw "not RIFF: $file" }
  $riffSize = [BitConverter]::ToUInt32($b,4)
  $pos = 12; $fmt = $null; $dataOff = -1; $dataLen = 0
  while ($pos + 8 -le $b.Length) {
    $id = [Text.Encoding]::ASCII.GetString($b, $pos, 4)
    $sz = [BitConverter]::ToUInt32($b, $pos + 4)
    if ($id -eq 'fmt ') {
      $fmt = @{
        Format   = [BitConverter]::ToUInt16($b, $pos + 8)
        Channels = [BitConverter]::ToUInt16($b, $pos + 10)
        Rate     = [BitConverter]::ToUInt32($b, $pos + 12)
        ByteRate = [BitConverter]::ToUInt32($b, $pos + 16)
        BlockAl  = [BitConverter]::ToUInt16($b, $pos + 20)
        Bits     = [BitConverter]::ToUInt16($b, $pos + 22)
      }
    } elseif ($id -eq 'data') {
      $dataOff = $pos + 8; $dataLen = [int]$sz
      if ($dataOff + $dataLen -gt $b.Length) { $dataLen = $b.Length - $dataOff }
      break
    }
    $pos += 8 + $sz + ($sz % 2)
  }
  if (-not $fmt) { throw "no fmt chunk: $file" }
  if ($dataOff -lt 0) { throw "no data chunk: $file" }
  if ($fmt.Format -ne 1 -or $fmt.Bits -ne 16) { throw "unsupported format: $file" }
  $n = [int]($dataLen / 2)
  $s = New-Object 'double[]' $n
  for ($i = 0; $i -lt $n; $i++) { $s[$i] = [BitConverter]::ToInt16($b, $dataOff + $i * 2) }
  return @{ Fmt = $fmt; Samples = $s; Rate = [int]$fmt.Rate; Bytes = $b.Length; RiffSize = $riffSize; File = $file }
}

function Invoke-FFT([double[]]$re, [double[]]$im) {
  $n = $re.Length
  # bit reversal
  $j = 0
  for ($i = 1; $i -lt $n; $i++) {
    $bit = $n -shr 1
    while ($j -band $bit) { $j = $j -bxor $bit; $bit = $bit -shr 1 }
    $j = $j -bxor $bit
    if ($i -lt $j) {
      $t = $re[$i]; $re[$i] = $re[$j]; $re[$j] = $t
      $t = $im[$i]; $im[$i] = $im[$j]; $im[$j] = $t
    }
  }
  $len = 2
  while ($len -le $n) {
    $ang = -2.0 * [math]::PI / $len
    $wr = [math]::Cos($ang); $wi = [math]::Sin($ang)
    for ($i = 0; $i -lt $n; $i += $len) {
      $cr = 1.0; $ci = 0.0
      $half = $len -shr 1
      for ($k = 0; $k -lt $half; $k++) {
        $ur = $re[$i + $k]; $ui = $im[$i + $k]
        $vr = $re[$i + $k + $half] * $cr - $im[$i + $k + $half] * $ci
        $vi = $re[$i + $k + $half] * $ci + $im[$i + $k + $half] * $cr
        $re[$i + $k] = $ur + $vr; $im[$i + $k] = $ui + $vi
        $re[$i + $k + $half] = $ur - $vr; $im[$i + $k + $half] = $ui - $vi
        $nr = $cr * $wr - $ci * $wi
        $ci = $cr * $wi + $ci * $wr
        $cr = $nr
      }
    }
    $len = $len -shl 1
  }
}

function Invoke-IFFT([double[]]$re, [double[]]$im) {
  # ifft(x) = conj(fft(conj(x))) / N
  $n = $re.Length
  for ($i = 0; $i -lt $n; $i++) { $im[$i] = -$im[$i] }
  Invoke-FFT $re $im
  for ($i = 0; $i -lt $n; $i++) { $re[$i] = $re[$i] / $n; $im[$i] = -$im[$i] / $n }
}

function Get-Pitch([double[]]$s, [int]$rate) {
  # FFT-based autocorrelation (Wiener-Khinchin) on the loudest 4096-sample frame.
  $n = 4096
  if ($s.Length -lt $n) { return 0.0 }
  $step = [int]($rate * 0.02)
  $bestE = -1.0; $bestOff = 0
  for ($o = 0; $o + $n -le $s.Length; $o += $step) {
    $e = 0.0
    for ($i = 0; $i -lt $n; $i += 8) { $e += $s[$o + $i] * $s[$o + $i] }
    if ($e -gt $bestE) { $bestE = $e; $bestOff = $o }
  }
  # mean remove + Hann
  $mean = 0.0
  for ($i = 0; $i -lt $n; $i++) { $mean += $s[$bestOff + $i] }
  $mean /= $n
  $re = New-Object 'double[]' $n
  $im = New-Object 'double[]' $n
  for ($i = 0; $i -lt $n; $i++) {
    $wnd = 0.5 - 0.5 * [math]::Cos(2.0 * [math]::PI * $i / ($n - 1))
    $re[$i] = ($s[$bestOff + $i] - $mean) * $wnd
    $im[$i] = 0.0
  }
  Invoke-FFT $re $im
  for ($i = 0; $i -lt $n; $i++) {
    $p = $re[$i] * $re[$i] + $im[$i] * $im[$i]
    $re[$i] = $p; $im[$i] = 0.0
  }
  Invoke-IFFT $re $im
  $r0 = $re[0]
  if ($r0 -le 0) { return 0.0 }
  $lagMin = [int]($rate / 400.0)   # 400 Hz ceiling
  $lagMax = [int]($rate / 60.0)    # 60 Hz floor
  if ($lagMax -ge $n - 1) { $lagMax = $n - 2 }
  # Find the first LOCAL peak that is within 85% of the global max, so an
  # integer multiple of the true period (which also correlates well) cannot win.
  $best = -2.0; $bestLag = 0
  for ($lag = $lagMin; $lag -le $lagMax; $lag++) {
    $norm = ($n - $lag) / [double]$n
    $v = $re[$lag] / ($r0 * $norm)
    if ($v -gt $best) { $best = $v; $bestLag = $lag }
  }
  if ($bestLag -le 0 -or $best -lt 0.10) { return 0.0 }
  $thresh = $best * 0.85
  for ($lag = $lagMin + 1; $lag -lt $bestLag; $lag++) {
    $norm = ($n - $lag) / [double]$n
    $v = $re[$lag] / ($r0 * $norm)
    $nrm = ($n - ($lag - 1)) / [double]$n
    $vp = $re[$lag - 1] / ($r0 * $nrm)
    $nnx = ($n - ($lag + 1)) / [double]$n
    $vn = $re[$lag + 1] / ($r0 * $nnx)
    if ($v -ge $vp -and $v -ge $vn -and $v -ge $thresh) { $bestLag = $lag; break }
  }
  return $rate / [double]$bestLag
}

function Measure-Wav([string]$file) {
  $w = Get-WavInfo $file
  $s = $w.Samples; $rate = $w.Rate; $n = $s.Length

  # --- level
  $sum = 0.0; $peak = 0.0; $clip = 0
  foreach ($v in $s) {
    $sum += $v * $v
    $a = [math]::Abs($v)
    if ($a -gt $peak) { $peak = $a }
    if ($a -ge 32700) { $clip++ }
  }
  $rms = [math]::Sqrt($sum / [math]::Max(1, $n))

  # --- leading / trailing silence on 20 ms blocks, -46 dBFS (~160 abs) floor
  $blk = [int]($rate * 0.02)
  $lead = 0
  for ($b = 0; $b + $blk -le $n; $b += $blk) {
    $m = 0.0
    for ($i = $b; $i -lt $b + $blk; $i++) { $m += [math]::Abs($s[$i]) }
    $m /= $blk
    if ($m -gt 60) { break }
    $lead += $blk
  }
  $tail = 0
  for ($b = $n - $blk; $b -ge 0; $b -= $blk) {
    $m = 0.0
    for ($i = $b; $i -lt [math]::Min($b + $blk, $n); $i++) { $m += [math]::Abs($s[$i]) }
    $m /= $blk
    if ($m -gt 60) { break }
    $tail += $blk
  }

  # --- spectrum on loudest frame (FFT needs a power-of-2 length)
  $frame = 1
  while ($frame * 2 -le [math]::Min($Frame, $n)) { $frame *= 2 }
  if ($frame -lt 256) { $frame = 256 }
  $bestE = -1.0; $bestOff = 0
  $step = [int]($rate * 0.05)
  for ($o = 0; $o + $frame -le $n; $o += $step) {
    $e = 0.0
    for ($i = 0; $i -lt $frame; $i += 4) { $e += $s[$o + $i] * $s[$o + $i] }
    if ($e -gt $bestE) { $bestE = $e; $bestOff = $o }
  }

  $re = New-Object 'double[]' $frame
  $im = New-Object 'double[]' $frame
  for ($i = 0; $i -lt $frame; $i++) {
    $wnd = 0.5 - 0.5 * [math]::Cos(2.0 * [math]::PI * $i / ($frame - 1))
    $re[$i] = $s[$bestOff + $i] * $wnd
    $im[$i] = 0.0
  }
  Invoke-FFT $re $im
  $half = $frame / 2
  $magn = New-Object 'double[]' $half
  $totPow = 0.0; $centNum = 0.0
  $bandLo = @(0,300,600,1200,2400,3600,4800,6000,8000)
  $bandHi = @(300,600,1200,2400,3600,4800,6000,8000,11025)
  $bandE = New-Object 'double[]' 9
  for ($k = 1; $k -lt $half; $k++) {
    $p = $re[$k] * $re[$k] + $im[$k] * $im[$k]
    $magn[$k] = [math]::Sqrt($p)
    $hz = $k * $rate / [double]$frame
    $totPow += $p
    $centNum += $hz * $p
    for ($b = 0; $b -lt 9; $b++) {
      if ($hz -ge $bandLo[$b] -and $hz -lt $bandHi[$b]) { $bandE[$b] += $p; break }
    }
  }
  $centroid = if ($totPow -gt 0) { $centNum / $totPow } else { 0 }
  # spectral flatness (geometric/arithmetic mean of magnitude)
  $logSum = 0.0; $linSum = 0.0; $cnt = 0
  for ($k = 1; $k -lt $half; $k++) {
    $m = $magn[$k]
    $logSum += [math]::Log($m + 1e-9); $linSum += $m; $cnt++
  }
  $flatness = [math]::Exp($logSum / $cnt) / [math]::Max(1e-9, $linSum / $cnt)

  $bandPct = @()
  for ($b = 0; $b -lt 9; $b++) { $bandPct += [math]::Round(100.0 * $bandE[$b] / [math]::Max(1e-9, $totPow), 1) }

  $f0 = Get-Pitch $s $rate

  return [pscustomobject]@{
    Name        = [IO.Path]::GetFileNameWithoutExtension($file)
    Seconds     = [math]::Round($n / [double]$rate, 2)
    Rate        = $rate
    RMS         = [math]::Round($rms, 0)
    Peak        = [int]$peak
    Clipped     = $clip
    LeadMs      = [int](1000 * $lead / $rate)
    TailMs      = [int](1000 * $tail / $rate)
    CentroidHz  = [int]$centroid
    Flatness    = [math]::Round($flatness, 3)
    F0Hz        = [int]$f0
    B0_300      = $bandPct[0]
    B300_600    = $bandPct[1]
    B600_1200   = $bandPct[2]
    B1k2_2k4    = $bandPct[3]
    B2k4_3k6    = $bandPct[4]
    B3k6_4k8    = $bandPct[5]
    B4k8_6k     = $bandPct[6]
    B6k_8k      = $bandPct[7]
    B8k_up      = $bandPct[8]
  }
}

# --- self test: synthesise a known signal and prove the metrics fire
if ($SelfTest) {
  $rate = 22050; $secs = 0.5
  $ns = [int]($rate * $secs)
  $buf = New-Object 'double[]' $ns
  for ($i = 0; $i -lt $ns; $i++) { $buf[$i] = 8000 * [math]::Sin(2 * [math]::PI * 200 * $i / $rate) }
  # 40 ms of silence at head
  for ($i = 0; $i -lt [int]($rate * 0.04); $i++) { $buf[$i] = 0 }
  $tmp = Join-Path $env:TEMP 'selftest-200hz.wav'
  $ms = New-Object System.IO.MemoryStream
  $bw = New-Object System.IO.BinaryWriter $ms
  $bw.Write([Text.Encoding]::ASCII.GetBytes('RIFF')); $bw.Write([uint32](36 + $ns * 2))
  $bw.Write([Text.Encoding]::ASCII.GetBytes('WAVEfmt ')); $bw.Write([uint32]16)
  $bw.Write([uint16]1); $bw.Write([uint16]1); $bw.Write([uint32]$rate)
  $bw.Write([uint32]($rate * 2)); $bw.Write([uint16]2); $bw.Write([uint16]16)
  $bw.Write([Text.Encoding]::ASCII.GetBytes('data')); $bw.Write([uint32]($ns * 2))
  foreach ($v in $buf) { $bw.Write([int16]$v) }
  $bw.Flush()
  [System.IO.File]::WriteAllBytes($tmp, $ms.ToArray())
  $bw.Dispose()

  $r = Measure-Wav $tmp
  $okPitch = ([math]::Abs($r.F0Hz - 200) -le 6)
  $okLead  = ($r.LeadMs -ge 30 -and $r.LeadMs -le 50)
  $okDur   = ([math]::Abs($r.Seconds - 0.5) -le 0.02)
  $okCent  = ([math]::Abs($r.CentroidHz - 200) -le 30)
  Write-Output ("SELFTEST pitch=$($r.F0Hz) (want 200) " + $(if($okPitch){'PASS'}else{'FAIL'}))
  Write-Output ("SELFTEST lead=$($r.LeadMs)ms (want ~40) " + $(if($okLead){'PASS'}else{'FAIL'}))
  Write-Output ("SELFTEST dur=$($r.Seconds)s (want 0.5) " + $(if($okDur){'PASS'}else{'FAIL'}))
  Write-Output ("SELFTEST centroid=$($r.CentroidHz)Hz (want ~200) " + $(if($okCent){'PASS'}else{'FAIL'}))
  if ($okPitch -and $okLead -and $okDur -and $okCent) { Write-Output 'SELFTEST RESULT: PASS' } else { Write-Output 'SELFTEST RESULT: FAIL' }
  Remove-Item $tmp -Force
  return
}

$out = @()
foreach ($p in $Path) {
  Get-ChildItem $p -Filter *.wav -File -ErrorAction SilentlyContinue | ForEach-Object {
    try { $out += Measure-Wav $_.FullName }
    catch { Write-Warning ("SKIP " + $_.Name + ": " + $_.Exception.Message) }
  }
}
$out | Export-Csv (Join-Path $env:TEMP 'wav-metrics.csv') -NoTypeInformation
$out | Format-Table -AutoSize | Out-String -Width 300

# eva-quality.ps1 -- objective quality metrics for the shipped EVA voice set.
# Pure ASCII. Read only.
#
# WHY: "does the EVA sound Ukrainian or like a text-to-speech robot" is the
# question. Nobody on this project can listen, so measure the two dimensions a
# listener actually names:
#   1. TOP END   -- energy above 3.6 kHz. Speech above ~3.6 kHz is breath,
#                   sibilance and room. espeak's formant synthesis has almost
#                   none, which is exactly the "muffled robot" perception.
#   2. LEVEL     -- RMS spread across the set. A tight spread means nothing ever
#                   sounds urgent.
# Plus duration spread (pace) and per-clip crest factor.
#
# The retail reference is measured in the same run so the comparison is fair.

param(
  [string]$EvaDir    = "mod\uk\Data\Audio\Speech\English",
  [string]$RefDir    = "mod\work\audio\exv-ref",
  [string]$Out       = "mod\work\audio\out\eva-quality.txt"
)

$ErrorActionPreference = 'Stop'

function Get-Metrics([string]$file) {
  $b = [System.IO.File]::ReadAllBytes($file)
  if ($b.Length -lt 44) { return $null }
  $dataOff = -1; $dataLen = 0
  for ($i = 12; $i -lt $b.Length - 8; $i++) {
    if ($b[$i] -eq 0x64 -and $b[$i+1] -eq 0x61 -and $b[$i+2] -eq 0x74 -and $b[$i+3] -eq 0x61) {
      $dataOff = $i + 8; $dataLen = [uint32][BitConverter]::ToUInt32($b, $i+4); break
    }
  }
  if ($dataOff -lt 0) { return $null }
  $rate = [BitConverter]::ToUInt32($b, 24)
  $ch   = [BitConverter]::ToUInt16($b, 22)
  $n    = [int]($dataLen / 2)
  if ($n -lt 256) { return $null }

  # mono-ise
  $m = New-Object 'double[]' ([int]($n / $ch))
  for ($j = 0; $j -lt $m.Length; $j++) {
    $acc = 0.0
    for ($c = 0; $c -lt $ch; $c++) { $acc += [BitConverter]::ToInt16($b, $dataOff + ($j*$ch + $c)*2) }
    $m[$j] = $acc / $ch
  }

  $pk = 0.0; $sum = 0.0
  for ($j = 0; $j -lt $m.Length; $j++) {
    $a = [Math]::Abs($m[$j])
    if ($a -gt $pk) { $pk = $a }
    $sum += $m[$j] * $m[$j]
  }
  $rms = [Math]::Sqrt($sum / [Math]::Max(1, $m.Length))

  # FFT on the loudest 4096-sample window (avoids leading silence skewing bands)
  $W = 4096
  $bestStart = 0; $bestE = -1.0
  for ($s = 0; $s + $W -lt $m.Length; $s += $W) {
    $e = 0.0
    for ($j = 0; $j -lt $W; $j += 4) { $e += $m[$s+$j] * $m[$s+$j] }
    if ($e -gt $bestE) { $bestE = $e; $bestStart = $s }
  }
  $re = New-Object 'double[]' $W
  $im = New-Object 'double[]' $W
  for ($j = 0; $j -lt $W; $j++) {
    $h = 0.5 - 0.5 * [Math]::Cos(2.0 * [Math]::PI * $j / ($W - 1))
    $re[$j] = $m[$bestStart + $j] * $h
  }
  # radix-2 FFT
  $jj = 0
  for ($i = 1; $i -lt $W; $i++) {
    $bit = $W -shr 1
    while ($jj -band $bit) { $jj = $jj -bxor $bit; $bit = $bit -shr 1 }
    $jj = $jj -bxor $bit
    if ($i -lt $jj) {
      $t = $re[$i]; $re[$i] = $re[$jj]; $re[$jj] = $t
      $t = $im[$i]; $im[$i] = $im[$jj]; $im[$jj] = $t
    }
  }
  $len = 2
  while ($len -le $W) {
    $ang = -2.0 * [Math]::PI / $len
    $wr = [Math]::Cos($ang); $wi = [Math]::Sin($ang)
    for ($i = 0; $i -lt $W; $i += $len) {
      $cr = 1.0; $ci = 0.0
      for ($k = 0; $k -lt [int]($len/2); $k++) {
        $a = $i + $k; $b2 = $i + $k + [int]($len/2)
        $xr = $re[$b2]*$cr - $im[$b2]*$ci
        $xi = $re[$b2]*$ci + $im[$b2]*$cr
        $re[$b2] = $re[$a] - $xr; $im[$b2] = $im[$a] - $xi
        $re[$a] += $xr; $im[$a] += $xi
        $ncr = $cr*$wr - $ci*$wi
        $ci = $cr*$wi + $ci*$wr
        $cr = $ncr
      }
    }
    $len = $len * 2
  }
  $tot = 0.0; $hi = 0.0; $mid = 0.0
  for ($k = 1; $k -lt [int]($W/2); $k++) {
    $f = [double]$k * $rate / $W
    $mag = $re[$k]*$re[$k] + $im[$k]*$im[$k]
    $tot += $mag
    if ($f -ge 3600.0) { $hi += $mag }
    if ($f -ge 600.0 -and $f -lt 1200.0) { $mid += $mag }
  }
  if ($tot -le 0) { $tot = 1.0 }

  return [pscustomobject]@{
    File = [System.IO.Path]::GetFileName($file)
    Dur  = [double]$m.Length / $rate
    Rms  = $rms
    Peak = $pk
    Crest = $(if ($rms -gt 0) { $pk / $rms } else { 0 })
    HiPct = 100.0 * $hi / $tot
    MidPct = 100.0 * $mid / $tot
  }
}

function Summarise([string]$label, [string[]]$files) {
  $rows = New-Object System.Collections.ArrayList
  foreach ($f in $files) { $r = Get-Metrics $f; if ($r) { [void]$rows.Add($r) } }
  if ($rows.Count -eq 0) { return @{ Label = $label; Count = 0 } }
  $hi  = ($rows | Measure-Object HiPct -Average).Average
  $mid = ($rows | Measure-Object MidPct -Average).Average
  $rmn = ($rows | Measure-Object Rms -Minimum).Minimum
  $rmx = ($rows | Measure-Object Rms -Maximum).Maximum
  $dmn = ($rows | Measure-Object Dur -Minimum).Minimum
  $dmx = ($rows | Measure-Object Dur -Maximum).Maximum
  $cr  = ($rows | Measure-Object Crest -Average).Average
  return [pscustomobject]@{
    Label = $label; Count = $rows.Count
    HiAvg = $hi; MidAvg = $mid
    RmsMin = $rmn; RmsMax = $rmx
    RmsSpread = $(if ($rmn -gt 0) { $rmx / $rmn } else { 0 })
    DurMin = $dmn; DurMax = $dmx
    Crest = $cr
  }
}

$evaFiles = @(Get-ChildItem $EvaDir -Filter "EvaUkr_*.wav" | Select-Object -ExpandProperty FullName)
$refFiles = @()
if (Test-Path $RefDir) { $refFiles = @(Get-ChildItem $RefDir -Filter "*.wav" | Select-Object -ExpandProperty FullName) }

$eva = Summarise "Ukraine EVA (shipped)" $evaFiles
$ref = $null
if ($refFiles.Count -gt 0) { $ref = Summarise "Retail GLA voice (reference)" $refFiles }

$lines = New-Object System.Collections.ArrayList
[void]$lines.Add("=== EVA / UNIT VOICE QUALITY ===")
[void]$lines.Add("")
$fmt = "{0,-32} {1,6} {2,10} {3,10} {4,12} {5,7}"
[void]$lines.Add(($fmt -f 'set','clips','>3.6kHz%','600-1200%','RMS spread','crest'))
[void]$lines.Add(($fmt -f ('-'*32),('-'*6),('-'*10),('-'*10),('-'*12),('-'*7)))
[void]$lines.Add(($fmt -f $eva.Label, $eva.Count, ('{0:F2}' -f $eva.HiAvg), ('{0:F1}' -f $eva.MidAvg), ('{0:F2}x' -f $eva.RmsSpread), ('{0:F2}' -f $eva.Crest)))
if ($ref) {
  [void]$lines.Add(($fmt -f $ref.Label, $ref.Count, ('{0:F2}' -f $ref.HiAvg), ('{0:F1}' -f $ref.MidAvg), ('{0:F2}x' -f $ref.RmsSpread), ('{0:F2}' -f $ref.Crest)))
  if ($eva.HiAvg -gt 0) {
    [void]$lines.Add("")
    [void]$lines.Add(("top-end ratio (retail / ukraine): {0:F1}x" -f ($ref.HiAvg / $eva.HiAvg)))
  }
}
[void]$lines.Add("")
[void]$lines.Add(("EVA duration range: {0:F2}s .. {1:F2}s" -f $eva.DurMin, $eva.DurMax))
if ($ref) { [void]$lines.Add(("Retail duration range: {0:F2}s .. {1:F2}s" -f $ref.DurMin, $ref.DurMax)) }

$text = $lines -join "`r`n"
Write-Output $text
$dir = Split-Path $Out -Parent
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
[System.IO.File]::WriteAllText((Join-Path (Get-Location) $Out), $text, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ""
Write-Output "wrote $Out"

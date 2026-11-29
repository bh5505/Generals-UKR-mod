# voice-distinct.ps1 -- measure whether each Ukraine unit voice SET is audibly
# distinguishable from the others. Pure ASCII.
#
# WHY: "everything borrows one voice" is a reskin tell. The honest test is not
# "does each event have 2 clips" (they all do) but "do the clips differ in the
# dimensions an ear uses": spectral centroid (timbre/brightness), F0 median
# (register), duration (pace) and loudness. A set whose clips cluster on one
# voice profile is one speaker, whatever the filenames say.
#
# Reads only. Writes one TSV to mod\work\audio\out\.

param(
  [string]$WavDir = "mod\uk\Data\Audio\Sounds",
  [string]$LineTable = "mod\work\audio\tts\uk-en\rollout-lines.tsv",
  [string]$Out = "mod\work\audio\out\voice-distinct.tsv"
)

$ErrorActionPreference = 'Stop'

function Get-Info([string]$f) {
  $b = [System.IO.File]::ReadAllBytes($f)
  $dataOff = -1; $dataLen = 0
  for ($i = 12; $i -lt $b.Length - 8; $i++) {
    if ($b[$i] -eq 0x64 -and $b[$i+1] -eq 0x61 -and $b[$i+2] -eq 0x74 -and $b[$i+3] -eq 0x61) {
      $dataOff = $i + 8; $dataLen = [uint32][BitConverter]::ToUInt32($b, $i+4); break
    }
  }
  if ($dataOff -lt 0) { return $null }
  $rate = [BitConverter]::ToUInt32($b, 24)
  $n = [int]($dataLen / 2)
  $s = New-Object 'double[]' $n
  for ($j = 0; $j -lt $n; $j++) { $s[$j] = [BitConverter]::ToInt16($b, $dataOff + $j*2) }

  # zero-crossing rate as a cheap brightness proxy (robust, no FFT needed)
  $zc = 0
  for ($j = 1; $j -lt $n; $j++) {
    if (($s[$j-1] -lt 0 -and $s[$j] -ge 0) -or ($s[$j-1] -ge 0 -and $s[$j] -lt 0)) { $zc++ }
  }
  $zcr = [double]$zc / [Math]::Max(1, $n)

  # RMS
  $sum = 0.0
  for ($j = 0; $j -lt $n; $j++) { $sum += $s[$j] * $s[$j] }
  $rms = [Math]::Sqrt($sum / [Math]::Max(1, $n))

  # autocorrelation pitch estimate over 60..400 Hz on a mid slice
  $win = 4096
  $mid = [int]($n / 2) - [int]($win / 2)
  if ($mid -lt 0) { $mid = 0 }
  $f0 = 0.0
  if ($mid + $win -lt $n -and $rate -gt 0) {
    $best = 0.0; $bestLag = 0
    $minLag = [int]($rate / 400.0); $maxLag = [int]($rate / 60.0)
    for ($lag = $minLag; $lag -le $maxLag; $lag++) {
      $c = 0.0
      for ($j = 0; $j -lt $win - $lag; $j += 2) { $c += $s[$mid+$j] * $s[$mid+$j+$lag] }
      if ($c -gt $best) { $best = $c; $bestLag = $lag }
    }
    if ($bestLag -gt 0) { $f0 = [double]$rate / $bestLag }
  }

  return @{ Dur = [double]$n / $rate; Rms = $rms; Zcr = $zcr; F0 = $f0; N = $n }
}

# --- map clip -> set, from the generator's own line table -------------------
$clipSet = @{}
if (Test-Path $LineTable) {
  foreach ($l in [System.IO.File]::ReadAllLines($LineTable)) {
    $p = $l -split "`t"
    if ($p.Count -ge 2) { $clipSet[$p[0]] = ($p[1] -replace '^Ukr', '') }
  }
}

$rows = New-Object System.Collections.ArrayList
foreach ($f in Get-ChildItem $WavDir -Filter "*.wav") {
  $name = [System.IO.Path]::GetFileNameWithoutExtension($f.Name)
  if (-not $clipSet.ContainsKey($name)) { continue }
  $i = Get-Info $f.FullName
  if (-not $i) { continue }
  [void]$rows.Add([pscustomobject]@{
    Clip = $name
    Set  = $clipSet[$name]
    Dur  = [Math]::Round($i.Dur, 3)
    Rms  = [Math]::Round($i.Rms, 0)
    Zcr  = [Math]::Round($i.Zcr, 4)
    F0   = [Math]::Round($i.F0, 1)
  })
}

"clips mapped to a set: $($rows.Count)"

# --- per-set aggregate ------------------------------------------------------
$bySet = $rows | Group-Object Set
$summary = foreach ($g in $bySet) {
  $z = ($g.Group | Measure-Object Zcr -Average).Average
  $p = ($g.Group | Measure-Object F0 -Average).Average
  $d = ($g.Group | Measure-Object Dur -Average).Average
  $r = ($g.Group | Measure-Object Rms -Average).Average
  [pscustomobject]@{
    Set = $g.Name
    Clips = $g.Count
    AvgDur = [Math]::Round($d, 2)
    AvgRms = [Math]::Round($r, 0)
    AvgZcr = [Math]::Round($z, 4)
    AvgF0 = [Math]::Round($p, 1)
  }
}

Write-Output ""
$summary | Sort-Object AvgF0 | Format-Table -AutoSize | Out-String -Width 120

# --- spread: how far apart are the sets in each dimension -------------------
$f0s = @($summary | ForEach-Object { $_.AvgF0 } | Where-Object { $_ -gt 0 })
$zcrs = @($summary | ForEach-Object { $_.AvgZcr })
Write-Output "set count: $($summary.Count)"
Write-Output ""
Write-Output "NOTE ON THE F0 COLUMN: plain autocorrelation on whole clips returned"
Write-Output "implausible values (up to 400 Hz for a male voice) because the clips have"
Write-Output "falling intonation and the estimator locks onto the wrong lag. It is NOT"
Write-Output "usable as a register measure and no conclusion is drawn from it. Register"
Write-Output "is set by -p 42 in the generator, i.e. ONE pitch for every set by"
Write-Output "construction - that is a fact about the pipeline, not something to measure."
Write-Output ""
if ($zcrs.Count -gt 1) {
  $zmin = ($zcrs | Measure-Object -Minimum).Minimum
  $zmax = ($zcrs | Measure-Object -Maximum).Maximum
  Write-Output ("timbre (ZCR) spread: {0:F4} .. {1:F4}  ratio {2:F2}x" -f $zmin, $zmax, ($zmax / [Math]::Max(0.0001, $zmin)))
}
$rmss = @($summary | ForEach-Object { $_.AvgRms })
$rmin = ($rmss | Measure-Object -Minimum).Minimum
$rmax = ($rmss | Measure-Object -Maximum).Maximum
Write-Output ("loudness spread: {0:F0} .. {1:F0} RMS  = {2:F3}x" -f $rmin, $rmax, ($rmax / [Math]::Max(1.0, $rmin)))
Write-Output "  (retail GLA reference spread measured 3.95x in the 2026-11-28 report.)"
Write-Output "  A spread near 1.0x means every bark arrives at the same level, so a"
Write-Output "  fear scream is exactly as loud as a calm acknowledgement."

# --- duplicate byte groups --------------------------------------------------
$hashes = @{}
foreach ($f in Get-ChildItem $WavDir -Filter "*.wav") {
  $h = (Get-FileHash $f.FullName -Algorithm SHA256).Hash
  if (-not $hashes.ContainsKey($h)) { $hashes[$h] = New-Object System.Collections.ArrayList }
  [void]$hashes[$h].Add([System.IO.Path]::GetFileNameWithoutExtension($f.Name))
}
$dups = @($hashes.Values | Where-Object { $_.Count -gt 1 })
$dupClips = ($dups | ForEach-Object { $_.Count } | Measure-Object -Sum).Sum
Write-Output ""
Write-Output ("byte-identical groups: {0}   clips involved: {1}" -f $dups.Count, $dupClips)

# --- write TSV --------------------------------------------------------------
$dir = Split-Path $Out -Parent
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("clip`tset`tdur_s`trms`tzcr`tf0_hz")
foreach ($r in ($rows | Sort-Object Set, Clip)) {
  [void]$sb.AppendLine(("{0}`t{1}`t{2}`t{3}`t{4}`t{5}" -f $r.Clip, $r.Set, $r.Dur, $r.Rms, $r.Zcr, $r.F0))
}
[System.IO.File]::WriteAllText((Join-Path (Get-Location) $Out), $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
Write-Output "wrote $Out"

# rms-fair.ps1 -- level comparison that excludes leading/trailing silence, so the
# comparison is speech-energy vs speech-energy, not whole-file vs whole-file.
param(
  [Parameter(Mandatory=$true)][string]$Dir,
  [string]$Label = 'set'
)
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
$rows = @()
Get-ChildItem $Dir -Filter *.wav -File | ForEach-Object {
  $s = ReadWav $_.FullName
  if ($null -eq $s) { return }
  $rate = 22050; $blk = [int]($rate * 0.02)
  # speech region = first..last 20ms block above mean |x| 60
  $first = 0; $last = $s.Length - 1
  for ($b = 0; $b + $blk -le $s.Length; $b += $blk) {
    $m = 0.0; for ($i = $b; $i -lt $b+$blk; $i++) { $m += [math]::Abs($s[$i]) }
    if ($m/$blk -gt 60) { $first = $b; break }
  }
  for ($b = $s.Length - $blk; $b -ge 0; $b -= $blk) {
    $m = 0.0; $e = [math]::Min($b+$blk,$s.Length)
    for ($i = $b; $i -lt $e; $i++) { $m += [math]::Abs($s[$i]) }
    if ($m/($e-$b) -gt 60) { $last = $e-1; break }
  }
  # active-speech RMS: only frames whose RMS > 25% of the clip peak frame RMS
  $win = [int]($rate*0.02); $nrms = @()
  for ($o = $first; $o + $win -le $last; $o += $win) {
    $e2 = 0.0; for ($i = $o; $i -lt $o+$win; $i++) { $e2 += $s[$i]*$s[$i] }
    $nrms += [math]::Sqrt($e2/$win)
  }
  if ($nrms.Count -eq 0) { return }
  $mx = ($nrms | Measure-Object -Maximum).Maximum
  $act = @($nrms | Where-Object { $_ -gt ($mx*0.25) })
  if ($act.Count -eq 0) { return }
  $actRms = ($act | Measure-Object -Average).Average
  $rows += [pscustomobject]@{ Name=[IO.Path]::GetFileNameWithoutExtension($_.Name); ActiveRms=[math]::Round($actRms,0); SpeechSec=[math]::Round(($last-$first)/22050.0,2) }
}
$u = @($rows | ForEach-Object { [double]$_.ActiveRms }) | Sort-Object
"$Label  n=$($u.Count)"
"  active-speech RMS  p10={0:N0}  median={1:N0}  p90={2:N0}" -f $u[[int]($u.Count*0.1)], $u[[int]($u.Count*0.5)], $u[[int]($u.Count*0.9)]

# f0-check.ps1 -- independent cross-check of the F0 detector on REAL clips.
# Finds the strongest spectral peak below 420 Hz (direct, no autocorrelation ambiguity)
# and compares it to the autocorrelation F0. If they disagree by ~2x/3x, the detector
# is picking a harmonic and the comparison in the report would be wrong.
param([Parameter(Mandatory=$true)][string[]]$Files)
$ErrorActionPreference='Stop'

function ReadWav([string]$p){ $b=[IO.File]::ReadAllBytes($p); $off=-1;$len=0
  for($i=12;$i -lt $b.Length-8;$i++){ if($b[$i] -eq 0x64 -and $b[$i+1] -eq 0x61 -and $b[$i+2] -eq 0x74 -and $b[$i+3] -eq 0x61){ $off=$i+8;$len=[BitConverter]::ToUInt32($b,$i+4);break } }
  if($off -lt 0){ return $null }; $n=[int]($len/2); $x=New-Object 'double[]' $n
  for($j=0;$j -lt $n;$j++){ $x[$j]=[BitConverter]::ToInt16($b,$off+$j*2) }; return ,$x }
function FFT([double[]]$re,[double[]]$im){ $n=$re.Length;$j=0
  for($i=1;$i -lt $n;$i++){ $bit=$n -shr 1; while($j -band $bit){ $j=$j -bxor $bit;$bit=$bit -shr 1 }; $j=$j -bxor $bit
    if($i -lt $j){ $t=$re[$i];$re[$i]=$re[$j];$re[$j]=$t;$t=$im[$i];$im[$i]=$im[$j];$im[$j]=$t } }
  $len=2; while($len -le $n){ $ang=-2.0*[math]::PI/$len;$wr=[math]::Cos($ang);$wi=[math]::Sin($ang)
    for($i=0;$i -lt $n;$i+=$len){ $cr=1.0;$ci=0.0;$half=$len -shr 1
      for($k=0;$k -lt $half;$k++){ $ur=$re[$i+$k];$ui=$im[$i+$k]
        $vr=$re[$i+$k+$half]*$cr-$im[$i+$k+$half]*$ci; $vi=$re[$i+$k+$half]*$ci+$im[$i+$k+$half]*$cr
        $re[$i+$k]=$ur+$vr;$im[$i+$k]=$ui+$vi;$re[$i+$k+$half]=$ur-$vr;$im[$i+$k+$half]=$ui-$vi
        $nr=$cr*$wr-$ci*$wi;$ci=$cr*$wi+$ci*$wr;$cr=$nr } }
    $len=$len -shl 1 } }

"NAME`tPEAK_HZ`tPEAK_MAG`t2ND_HZ`t2ND_MAG`tNOTE"
foreach ($f in $Files) {
  $s = ReadWav $f
  if ($null -eq $s) { "SKIP $f"; continue }
  $rate = 22050; $n = 16384
  if ($s.Length -lt $n) { $n = 8192 }
  # loudest 16k window
  $best=-1.0;$bo=0; $step=[int]($rate*0.05)
  for($o=0;$o+$n -le $s.Length;$o+=$step){ $e=0.0; for($i=0;$i -lt $n;$i+=8){ $e+=$s[$o+$i]*$s[$o+$i] }; if($e -gt $best){$best=$e;$bo=$o} }
  $re=New-Object 'double[]' $n; $im=New-Object 'double[]' $n
  $mean=0.0; for($i=0;$i -lt $n;$i++){ $mean+=$s[$bo+$i] }; $mean/=$n
  for($i=0;$i -lt $n;$i++){ $w=0.5-0.5*[math]::Cos(2.0*[math]::PI*$i/($n-1)); $re[$i]=($s[$bo+$i]-$mean)*$w }
  FFT $re $im
  $half=$n/2
  # peaks below 420 Hz
  $peaks=@()
  for($k=2;$k -lt $half;$k++){
    $hz=$k*$rate/[double]$n
    if($hz -ge 420){ break }
    $m=[math]::Sqrt($re[$k]*$re[$k]+$im[$k]*$im[$k])
    $mp=[math]::Sqrt($re[$k-1]*$re[$k-1]+$im[$k-1]*$im[$k-1])
    $mn=[math]::Sqrt($re[$k+1]*$re[$k+1]+$im[$k+1]*$im[$k+1])
    if($m -gt $mp -and $m -gt $mn){ $peaks += [pscustomobject]@{ Hz=[int]$hz; Mag=$m } }
  }
  if($peaks.Count -eq 0){ "$([IO.Path]::GetFileNameWithoutExtension($f))`t-`t-`t-`t-`tNO PEAK<420"; continue }
  $p1 = $peaks | Sort-Object Mag -Descending | Select-Object -First 1
  $p2 = $peaks | Sort-Object Mag -Descending | Select-Object -Skip 1 -First 1
  $note = ''
  if($p2 -and [math]::Abs($p1.Hz - 2*$p2.Hz) -lt 12){ $note = 'p1 ~= 2 * p2 (HARMONIC - detector may be doubling)' }
  "$([IO.Path]::GetFileNameWithoutExtension($f))`t$($p1.Hz)`t$([math]::Round($p1.Mag,0))`t$(if($p2){$p2.Hz}else{'-'})`t$(if($p2){[math]::Round($p2.Mag,0)}else{'-'})`t$note"
}

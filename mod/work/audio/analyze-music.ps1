# analyze-music.ps1 - offline musical analysis of a rendered track. Answers, with measurements:
#   * is there a real melody (monophonic pitch track), and what scale/mode is it in?
#   * what is the tempo, and is there an actual beat (onset strength periodicity)?
#   * which pitch classes carry the most energy (tonal centre)?
#   * is it harmonically static (pads/drone) or is the pitch moving?
# Pure PowerShell + in-process C#. No external DSP. Read-only on inputs.
param(
  [Parameter(Mandatory=$true)][string]$Wav,
  [int]$MaxSeconds = 0,
  [switch]$SelfTest
)

Add-Type -ReferencedAssemblies System.dll -TypeDefinition @'
using System;
public class Mic {
  public static float[] ReadWav(string path, out int rate, out int ch) {
    byte[] b = System.IO.File.ReadAllBytes(path);
    if (b[0]!='R'||b[1]!='I'||b[2]!='F'||b[3]!='F') throw new Exception("not RIFF");
    rate=0; ch=0; int dataOff=-1, dataLen=0, fmtOff=-1;
    int p=12;
    while (p+8 <= b.Length) {
      string id = ""+(char)b[p]+(char)b[p+1]+(char)b[p+2]+(char)b[p+3];
      int sz = BitConverter.ToInt32(b,p+4);
      if (id=="fmt ") fmtOff=p+8;
      else if (id=="data") { dataOff=p+8; dataLen=sz; }
      p += 8 + sz + (sz%2);
      if (dataOff>=0 && fmtOff>=0) break;
    }
    if (fmtOff<0 || dataOff<0) throw new Exception("missing fmt/data");
    ch = BitConverter.ToInt16(b,fmtOff+2);
    rate = BitConverter.ToInt32(b,fmtOff+4);
    int bits = BitConverter.ToInt16(b,fmtOff+14);
    if (bits != 16) throw new Exception("need 16-bit, got "+bits);
    int frames = dataLen / (2*ch);
    float[] mono = new float[frames];
    for (int i=0;i<frames;i++){
      double acc=0;
      for (int c=0;c<ch;c++){
        int v = BitConverter.ToInt16(b, dataOff + (i*ch+c)*2);
        acc += v/32768.0;
      }
      mono[i] = (float)(acc/ch);
    }
    return mono;
  }
  // Goertzel magnitude at one frequency over a window
  public static double Goertzel(float[] x, int off, int len, double freq, int rate){
    double w = 2.0*Math.PI*freq/rate;
    double coeff = 2.0*Math.Cos(w);
    double s0=0,s1=0,s2=0;
    for(int i=0;i<len;i++){ s0 = x[off+i] + coeff*s1 - s2; s2=s1; s1=s0; }
    double re = s1 - s2*Math.Cos(w);
    double im = s2*Math.Sin(w);
    return Math.Sqrt(re*re+im*im)/len;
  }
  public static double Rms(float[] x, int off, int len){
    double a=0; for(int i=0;i<len;i++) a += x[off+i]*(double)x[off+i];
    return Math.Sqrt(a/len);
  }
}
'@

$rate=0; $ch=0
$sig = [Mic]::ReadWav($Wav, [ref]$rate, [ref]$ch)
$dur = $sig.Length / [double]$rate
"file      : $Wav"
"rate      : $rate Hz   channels: $ch   samples: $($sig.Length)   duration: $([Math]::Round($dur,3)) s"

$use = if($MaxSeconds -gt 0){ [Math]::Min($sig.Length, $MaxSeconds*$rate) } else { $sig.Length }

if($SelfTest){
  # A synthetic A440 sine must be detected as A; a 220 Hz sine as A an octave down; silence must
  # be rejected as silence. If pitch detection cannot distinguish these it is not a check.
  $ok=$true
  function GenSine([double]$f,[int]$n,[int]$r){
    $a=New-Object float[] $n
    for($i=0;$i -lt $n;$i++){ $a[$i]=[float](0.5*[Math]::Sin(2*[Math]::PI*$f*$i/$r)) }
    return ,$a
  }
  $t = GenSine 440.0 ($rate*2) $rate
  $mp = 0.0; $best=0.0
  foreach($midi in 36..96){
    $f = 440.0*[Math]::Pow(2.0,($midi-69)/12.0)
    $m = [Mic]::Goertzel($t,0,($rate/2),$f,$rate)
    if($m -gt $best){ $best=$m; $mp=$midi }
  }
  if($mp -ne 69){ '  FAIL A: 440 Hz not detected as A4 (midi 69), got ' + $mp; $ok=$false } else { '  PASS A: 440 Hz -> midi 69 (A4)' }
  $t2 = GenSine 220.0 ($rate*2) $rate
  $mp2 = 0.0; $best=0.0
  foreach($midi in 36..96){
    $f = 440.0*[Math]::Pow(2.0,($midi-69)/12.0)
    $m = [Mic]::Goertzel($t2,0,($rate/2),$f,$rate)
    if($m -gt $best){ $best=$m; $mp2=$midi }
  }
  if($mp2 -ne 57){ '  FAIL B: 220 Hz not detected as midi 57, got ' + $mp2; $ok=$false } else { '  PASS B: 220 Hz -> midi 57 (A3)' }
  $z = New-Object float[] ($rate*2)
  $zr = [Mic]::Rms($z,0,$z.Length)
  if($zr -gt 1e-6){ '  FAIL C: silence misread as signal'; $ok=$false } else { '  PASS C: silence rejected' }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

# ---- 1. pitch-class energy over the whole file (tonal centre) ----
""
"=== 1. pitch-class energy, 12 chroma bins (whole file) ==="
$chroma = New-Object double[] 12
$win = 4096
$hop = 2048
$frames = [Math]::Floor(($use - $win)/$hop)
for($f=0;$f -lt $frames;$f++){
  $off = $f*$hop
  $e = [Mic]::Rms($sig,$off,$win)
  if($e -lt 0.01){ continue }               # skip silence
  foreach($midi in 36..95){
    $fr = 440.0*[Math]::Pow(2.0,($midi-69)/12.0)
    $m = [Mic]::Goertzel($sig,$off,$win,$fr,$rate)
    $pc = (($midi % 12) + 12) % 12
    $chroma[$pc] += $m*$m
  }
}
$tot = ($chroma | Measure-Object -Sum).Sum
$names = @('C','C#','D','D#','E','F','F#','G','G#','A','A#','B')
$rank = 0..11 | Sort-Object { -$chroma[$_] }
"  rank  pc   share"
foreach($pc in $rank){
  $share = if($tot -gt 0){ 100.0*$chroma[$pc]/$tot } else { 0 }
  "  {0,4}  {1,-3} {2,6:0.00}%" -f (++$rank),$names[$pc],$share
}

# ---- 2. most-used pitch classes = scale candidate ----
""
"=== 2. scale candidate (pitch classes above 3% of total) ==="
$inScale = New-Object System.Collections.ArrayList
for($pc=0;$pc -lt 12;$pc++){
  if($tot -gt 0 -and (100.0*$chroma[$pc]/$tot) -ge 3.0){ [void]$inScale.Add($pc) }
}
"In-scale pitch classes: " + (($inScale | ForEach-Object { $names[$_] }) -join ' ')
"count = $($inScale.Count)   (a 7-note diatonic mode has 7; 5 = pentatonic; 6 = hexatonic)"

# interval pattern from the tonic (strongest bin)
$tonic = $rank[0]
"tonic (strongest) = $($names[$tonic])"
$intervals = @()
foreach($pc in $inScale){
  $iv = (($pc - $tonic) + 12) % 12
  $intervals += $iv
}
$intervals = $intervals | Sort-Object
"intervals from tonic (semitones): " + ($intervals -join ',')

# ---- 3. monophonic melody tracking: how much does the top pitch move? ----
""
"=== 3. melody motion: frame-by-frame dominant pitch ==="
$seq = New-Object System.Collections.ArrayList
$win2 = 4096; $hop2 = 4096
$frames2 = [Math]::Floor(($use-$win2)/$hop2)
for($f=0;$f -lt $frames2;$f++){
  $off=$f*$hop2
  $e=[Mic]::Rms($sig,$off,$win2)
  if($e -lt 0.02){ continue }
  $bi=0; $bv=0.0
  foreach($midi in 48..96){
    $fr = 440.0*[Math]::Pow(2.0,($midi-69)/12.0)
    $m = [Mic]::Goertzel($sig,$off,$win2,$fr,$rate)
    if($m -gt $bv){ $bv=$m; $bi=$midi }
  }
  [void]$seq.Add($bi)
}
"frames analysed: $($seq.Count)"
if($seq.Count -gt 1){
  $lo=($seq|Measure-Object -Minimum).Minimum
  $hi=($seq|Measure-Object -Maximum).Maximum
  $distinct=($seq|Sort-Object -Unique).Count
  $changes=0
  for($i=1;$i -lt $seq.Count;$i++){ if($seq[$i] -ne $seq[$i-1]){ $changes++ } }
  "range      : midi $lo .. $hi  ($($hi-$lo) semitones, $(($hi-$lo)/12.0) octaves)"
  "distinct pitches: $distinct"
  "changes    : $changes / $($seq.Count-1) transitions  ($([Math]::Round(100.0*$changes/[Math]::Max(1,$seq.Count-1),1))%)"
  "sequence   : " + (($seq | Select-Object -First 40) -join ' ')
}

# ---- 4. onset strength / tempo ----
""
"=== 4. onset strength (energy flux) and beat periodicity ==="
$win3 = 1024; $hop3 = 512
$env = New-Object System.Collections.ArrayList
$frames3 = [Math]::Floor(($use-$win3)/$hop3)
for($f=0;$f -lt $frames3;$f++){
  [void]$env.Add([Mic]::Rms($sig,($f*$hop3),$win3))
}
$flux = New-Object double[] $env.Count
for($i=1;$i -lt $env.Count;$i++){
  $d = $env[$i]-$env[$i-1]
  $flux[$i] = if($d -gt 0){ $d } else { 0 }
}
# autocorrelation of the flux for lags 0.2s..2.0s
$fps = $rate/[double]$hop3
"flux frames: $($flux.Count)  frame rate: $([Math]::Round($fps,2)) fps"
$bestLag=0; $bestScore=-1
$minLag=[int](0.25*$fps); $maxLag=[int](2.0*$fps)
for($lag=$minLag;$lag -le $maxLag -and $lag -lt $flux.Count/2;$lag++){
  $s=0.0; $n=0
  for($i=0;$i -lt ($flux.Count-$lag);$i++){ $s += $flux[$i]*$flux[$i+$lag]; $n++ }
  if($n -gt 0){ $s/= $n }
  if($s -gt $bestScore){ $bestScore=$s; $bestLag=$lag }
}
if($bestLag -gt 0){
  $periodS = $bestLag/$fps
  "best beat lag : $bestLag frames = $([Math]::Round($periodS,3)) s  => $([Math]::Round(60.0/$periodS,1)) BPM"
  "periodicity score: $([Math]::Round($bestScore,5))"
} else { "no beat periodicity found" }

# ---- 5. stereo / band balance ----
""
"=== 5. band energy balance ==="
$bands = @(
  @{N='sub 20-60';  Lo=20;  Hi=60},
  @{N='low 60-250'; Lo=60;  Hi=250},
  @{N='mid 250-2k'; Lo=250; Hi=2000},
  @{N='presence 2k-6k'; Lo=2000; Hi=6000},
  @{N='air 6k+';    Lo=6000;Hi=16000}
)
$bw=8192; $bh=$bw
$bt=New-Object double[] $bands.Count
$bframes=[Math]::Floor(($use-$bw)/$bh)
for($f=0;$f -lt $bframes;$f++){
  $off=$f*$bh
  $e=[Mic]::Rms($sig,$off,$bw)
  if($e -lt 0.005){ continue }
  for($bi=0;$bi -lt $bands.Count;$bi++){
    $lo=$bands[$bi].Lo; $hi=$bands[$bi].Hi
    $nb=8
    for($k=0;$k -lt $nb;$k++){
      $fr=$lo*[Math]::Pow($hi/[double]$lo, ($k+0.5)/$nb)
      $m=[Mic]::Goertzel($sig,$off,$bw,$fr,$rate)
      $bt[$bi] += $m*$m
    }
  }
}
$bs=($bt|Measure-Object -Sum).Sum
for($bi=0;$bi -lt $bands.Count;$bi++){
  $pc = if($bs -gt 0){ 100.0*$bt[$bi]/$bs } else { 0 }
  "  {0,-16} {1,6:0.0}%" -f $bands[$bi].N,$pc
}
""
"RESULT: ANALYSED"

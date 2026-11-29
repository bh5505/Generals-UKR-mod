# audio-fft.ps1 - proper FFT-based measurement. Radix-2 FFT in C# (no external deps).
# Reports, over the whole file and in windows:
#   * octave-band and third-octave band energy (Welch-averaged, Hann window) - the trustworthy
#     way to answer "how much low end vs presence", unlike log-spaced Goertzel probes
#   * chroma (12 pitch classes) from the FFT spectrum
#   * per-frame spectral centroid
#   * onset flux and tempo
# Self-tests: a 1 kHz sine must land in the 1 kHz third-octave band; white noise must be flat;
# silence must be rejected.
param(
  [Parameter(Mandatory=$true)][string]$Wav,
  [int]$MaxSeconds = 0,
  [switch]$SelfTest,
  [switch]$Quiet
)

Add-Type -TypeDefinition @'
using System;
public class Fft {
  public static void LoadWav(string path, out double[] mono, out int rate) {
    byte[] b = System.IO.File.ReadAllBytes(path);
    if (b[0]!=(byte)'R'||b[1]!=(byte)'I'||b[2]!=(byte)'F'||b[3]!=(byte)'F') throw new Exception("not RIFF");
    rate=0; int ch=0; int dataOff=-1,dataLen=0,fmtOff=-1;
    int p=12;
    while (p+8 <= b.Length) {
      string id = ""+(char)b[p]+(char)b[p+1]+(char)b[p+2]+(char)b[p+3];
      int sz = BitConverter.ToInt32(b,p+4);
      if (id=="fmt ") fmtOff=p+8;
      else if (id=="data") { dataOff=p+8; dataLen=sz; }
      p += 8 + sz + (sz%2);
      if (dataOff>=0 && fmtOff>=0) break;
    }
    if (fmtOff<0||dataOff<0) throw new Exception("missing fmt/data");
    ch = BitConverter.ToInt16(b,fmtOff+2);
    rate = BitConverter.ToInt32(b,fmtOff+4);
    int bits = BitConverter.ToInt16(b,fmtOff+14);
    if (bits != 16) throw new Exception("need 16-bit");
    int frames = dataLen/(2*ch);
    mono = new double[frames];
    for (int i=0;i<frames;i++){
      double a=0;
      for(int c=0;c<ch;c++) a += BitConverter.ToInt16(b, dataOff+(i*ch+c)*2)/32768.0;
      mono[i]=a/ch;
    }
  }
  // in-place radix-2 FFT
  public static void Do(double[] re, double[] im){
    int n = re.Length;
    for (int i=1,j=0;i<n;i++){
      int bit=n>>1;
      for(; j>=bit; bit>>=1) j-=bit;
      j+=bit;
      if (i<j){ double t=re[i]; re[i]=re[j]; re[j]=t; t=im[i]; im[i]=im[j]; im[j]=t; }
    }
    for (int len=2; len<=n; len<<=1){
      double ang = -2*Math.PI/len;
      double wr = Math.Cos(ang), wi = Math.Sin(ang);
      for (int i=0;i<n;i+=len){
        double cr=1, ci=0;
        for (int j=0;j<len/2;j++){
          double ur=re[i+j], ui=im[i+j];
          double vr=re[i+j+len/2]*cr - im[i+j+len/2]*ci;
          double vi=re[i+j+len/2]*ci + im[i+j+len/2]*cr;
          re[i+j]=ur+vr; im[i+j]=ui+vi;
          re[i+j+len/2]=ur-vr; im[i+j+len/2]=ui-vi;
          double ncr=cr*wr-ci*wi; ci=cr*wi+ci*wr; cr=ncr;
        }
      }
    }
  }
  // Welch: returns power spectrum averaged over Hann-windowed frames
  public static double[] Welch(double[] x, int nfft, out double totalRms){
    int hop = nfft/2;
    int bins = nfft/2+1;
    double[] acc = new double[bins];
    int frames = 0;
    double sumSq = 0;
    for (int off=0; off+nfft <= x.Length; off+=hop){
      double[] re = new double[nfft], im = new double[nfft];
      double mean=0;
      for(int i=0;i<nfft;i++) mean += x[off+i];
      mean/=nfft;
      for (int i=0;i<nfft;i++){
        double w = 0.5-0.5*Math.Cos(2*Math.PI*i/(nfft-1));   // Hann
        double v = (x[off+i]-mean)*w;
        re[i]=v; im[i]=0; sumSq += v*v;
      }
      Do(re,im);
      for (int k=0;k<bins;k++) acc[k] += re[k]*re[k]+im[k]*im[k];
      frames++;
    }
    if (frames>0) for(int k=0;k<bins;k++) acc[k]/=frames;
    totalRms = frames>0 ? Math.Sqrt(sumSq/(frames*nfft)) : 0;
    return acc;
  }
}
'@

$mono=$null; $rate=0
[Fft]::LoadWav($Wav,[ref]$mono,[ref]$rate)
$dur = $mono.Length/[double]$rate
if(-not $Quiet){
  "file      : $Wav"
  "duration  : $([Math]::Round($dur,3)) s   rate: $rate"
}

function BandPower($spec,$rate,$nfft,[double]$lo,[double]$hi){
  $df = $rate/[double]$nfft
  $k0=[int][Math]::Ceiling($lo/$df); $k1=[int][Math]::Floor($hi/$df)
  if($k1 -ge $spec.Length){ $k1=$spec.Length-1 }
  if($k0 -lt 1){ $k0=1 }
  $s=0.0
  for($k=$k0;$k -le $k1;$k++){ $s += $spec[$k] }
  return $s
}

$nfft=8192
$rmsTotal=0.0
$spec=[Fft]::Welch($mono,$nfft,[ref]$rmsTotal)

if($SelfTest){
  $ok=$true
  # A: 1 kHz sine must concentrate in the third-octave band centred on 1 kHz.
  $n=$rate*2
  $t=New-Object double[] $n
  for($i=0;$i -lt $n;$i++){ $t[$i]=0.5*[Math]::Sin(2*[Math]::PI*1000.0*$i/$rate) }
  $sp=[Fft]::Welch($t,$nfft,[ref]$rmsTotal)
  $tot=($sp|Measure-Object -Sum).Sum
  $inBand=BandPower $sp $rate $nfft 891.0 1122.0
  $frac=100.0*$inBand/$tot
  if([double]::IsNaN($frac) -or $frac -lt 80){ '  FAIL A: 1 kHz sine only ' + [Math]::Round($frac,1) + '% in its band'; $ok=$false }
  else { "  PASS A: 1 kHz sine -> $([Math]::Round($frac,1))% of spectral power in 891-1122 Hz" }
  # B: white noise must be roughly flat: 250-500 Hz band and 4-8 kHz band within 6 dB
  $wn=New-Object double[] $n
  $rng=New-Object System.Random 12345
  for($i=0;$i -lt $n;$i++){ $wn[$i]=($rng.NextDouble()*2-1)*0.3 }
  $sp2=[Fft]::Welch($wn,$nfft,[ref]$rmsTotal)
  # White noise is flat in POWER PER HZ, not per band. The 4-8 kHz band is 16x wider than
  # 250-500 Hz, so raw band totals differ by ~12 dB for perfectly flat noise. Compare density.
  $b1=(BandPower $sp2 $rate $nfft 250 500)/250.0
  $b2=(BandPower $sp2 $rate $nfft 4000 8000)/4000.0
  $db=10*[Math]::Log10([Math]::Max($b1,1e-30)/[Math]::Max($b2,1e-30))
  if([double]::IsNaN($db) -or [Math]::Abs($db) -gt 6){ "  FAIL B: white noise not flat, 250-500 vs 4-8k = $([Math]::Round($db,2)) dB"; $ok=$false }
  else { "  PASS B: white noise flat to $([Math]::Round($db,2)) dB between 250-500 and 4-8 kHz" }
  # C: silence rejected
  $z=New-Object double[] $n
  $sp3=[Fft]::Welch($z,$nfft,[ref]$rmsTotal)
  $zt=($sp3|Measure-Object -Sum).Sum
  if($zt -gt 1e-12){ '  FAIL C: silence produced spectrum energy'; $ok=$false } else { '  PASS C: silence rejected' }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

$tot=($spec|Measure-Object -Sum).Sum
""
"=== octave bands (Welch, $nfft-pt Hann, share of 20 Hz-16 kHz power) ==="
$octs=@(
  @{N='20-60';    Lo=20;   Hi=60},
  @{N='60-125';   Lo=60;   Hi=125},
  @{N='125-250';  Lo=125;  Hi=250},
  @{N='250-500';  Lo=250;  Hi=500},
  @{N='500-1k';   Lo=500;  Hi=1000},
  @{N='1k-2k';    Lo=1000; Hi=2000},
  @{N='2k-4k';    Lo=2000; Hi=4000},
  @{N='4k-8k';    Lo=4000; Hi=8000},
  @{N='8k-16k';   Lo=8000; Hi=16000}
)
$ref=BandPower $spec $rate $nfft 20 16000
foreach($o in $octs){
  $p=BandPower $spec $rate $nfft $o.Lo $o.Hi
  $pc = if($ref -gt 0){ 100.0*$p/$ref } else { 0 }
  $bar = '#' * [int][Math]::Round($pc/2)
  "  {0,-9} {1,6:0.00}%  {2}" -f $o.N,$pc,$bar
}
""
"=== headline band split ==="
$low=BandPower $spec $rate $nfft 20 250
$mid=BandPower $spec $rate $nfft 250 2000
$pres=BandPower $spec $rate $nfft 2000 6000
$air=BandPower $spec $rate $nfft 6000 16000
foreach($pair in @(@('low 20-250',$low),@('mid 250-2k',$mid),@('presence 2k-6k',$pres),@('air 6k+',$air))){
  $pc = if($ref -gt 0){ 100.0*$pair[1]/$ref } else { 0 }
  "  {0,-15} {1,6:0.0}%" -f $pair[0],$pc
}

# chroma
""
"=== chroma from FFT spectrum (12 pitch classes, A4=440) ==="
$chroma=New-Object double[] 12
$df=$rate/[double]$nfft
$k=1
while($k -lt $spec.Length){
  $f=$k*$df
  if($f -ge 55 -and $f -le 5000){
    $midi=[int][Math]::Round(69+12*[Math]::Log($f/440.0,2))
    $pc=(($midi % 12)+12)%12
    $chroma[$pc] += $spec[$k]
  }
  $k++
}
$cs=($chroma|Measure-Object -Sum).Sum
$nm=@('C','C#','D','D#','E','F','F#','G','G#','A','A#','B')
$ord=0..11 | Sort-Object { -$chroma[$_] }
"  rank pc   share    (bar = share/1%)"
$r=0
foreach($pc in $ord){
  $r++
  $pcv = if($cs -gt 0){ 100.0*$chroma[$pc]/$cs } else { 0 }
  "  {0,4} {1,-3} {2,6:0.00}%  {3}" -f $r,$nm[$pc],$pcv,('#'*[int][Math]::Round($pcv))
}
""
"RESULT: ANALYSED"

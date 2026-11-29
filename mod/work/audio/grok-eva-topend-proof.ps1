# grok-eva-topend-proof.ps1 - is the Grok top end REAL sibilance or broadband hiss?
#
# WHY THIS EXISTS:
#   "Energy above 3.6 kHz" is the metric that justified the purchase, so it is also the metric
#   easiest to fake. A TTS model that adds steady hiss, or whose vocoder leaves a bright noise
#   floor, will score HIGH on that metric while sounding no better - arguably worse, because hiss
#   reads as bad mic rather than as missing air.
#
#   Three discriminating tests, all of which real speech passes and hiss fails:
#
#   1. HF-VAD  For real speech, HF energy COLLAPSES in pauses. Measure energy above 3.6 kHz in the
#              quietest frames vs the loudest. A hiss floor keeps the quiet frames high, so the
#              ratio stays near 1. Real speech gives a large ratio.
#
#   2. BURST   Sibilants are short. Compute the fraction of total HF energy carried by the
#              loudest 10% of frames. Hiss spreads evenly (~10% by definition). Real sibilance
#              concentrates (well above 10%).
#
#   3. CENT   Compare the spectral centroid of HF frames between the quiet and loud halves. If
#              hiss dominates, the quiet frames still show high-frequency content and the two
#              centroids converge.
param([string]$Dir = 'mod\work\audio\grok-eva-normalised', [switch]$SelfTest)
$ErrorActionPreference='Stop'
Set-Location 'C:\Users\libby\Default Project'

Add-Type -TypeDefinition @'
using System;
public class TE {
  public static double[] Read(string path, out int rate){
    byte[] b=System.IO.File.ReadAllBytes(path);
    rate=0; int ch=0,dataOff=-1,dataLen=0,fmtOff=-1,p=12;
    while(p+8<=b.Length){
      string id=""+(char)b[p]+(char)b[p+1]+(char)b[p+2]+(char)b[p+3];
      int sz=BitConverter.ToInt32(b,p+4);
      if(id=="fmt ") fmtOff=p+8;
      else if(id=="data"){ dataOff=p+8; dataLen=sz; }
      p+=8+sz+(sz%2);
      if(dataOff>=0&&fmtOff>=0) break;
    }
    ch=BitConverter.ToInt16(b,fmtOff+2);
    rate=BitConverter.ToInt32(b,fmtOff+4);
    int frames=dataLen/(2*ch);
    double[] m=new double[frames];
    for(int i=0;i<frames;i++) m[i]=BitConverter.ToInt16(b,dataOff+i*2)/32768.0;
    return m;
  }
  public static void Fft(double[] re,double[] im){
    int n=re.Length;
    for(int i=1,j=0;i<n;i++){
      int bit=n>>1; for(;j>=bit;bit>>=1) j-=bit; j+=bit;
      if(i<j){double t=re[i];re[i]=re[j];re[j]=t; t=im[i];im[i]=im[j];im[j]=t;}
    }
    for(int len=2;len<=n;len<<=1){
      double ang=-2*Math.PI/len,wr=Math.Cos(ang),wi=Math.Sin(ang);
      for(int i=0;i<n;i+=len){
        double cr=1,ci=0;
        for(int j=0;j<len/2;j++){
          double ur=re[i+j],ui=im[i+j];
          double vr=re[i+j+len/2]*cr-im[i+j+len/2]*ci;
          double vi=re[i+j+len/2]*ci+im[i+j+len/2]*cr;
          re[i+j]=ur+vr; im[i+j]=ui+vi;
          re[i+j+len/2]=ur-vr; im[i+j+len/2]=ui-vi;
          double ncr=cr*wr-ci*wi; ci=cr*wi+ci*wr; cr=ncr;
        }
      }
    }
  }
  // Per-frame: band energies. Returns frame-by-frame {totalLo, totalHi} linear power.
  public static void Frames(double[] x,int rate,int nfft,
      out double[] loE, out double[] hiE, out double[] allE, out double[] centroid){
    int hop=nfft/2;
    int nf = x.Length>=nfft ? (x.Length-nfft)/hop+1 : 0;
    loE=new double[nf]; hiE=new double[nf]; allE=new double[nf]; centroid=new double[nf];
    double df=(double)rate/nfft;
    for(int f=0;f<nf;f++){
      double[] re=new double[nfft], im=new double[nfft];
      double mean=0; for(int i=0;i<nfft;i++) mean+=x[f*hop+i]; mean/=nfft;
      for(int i=0;i<nfft;i++){ double w=0.5-0.5*Math.Cos(2*Math.PI*i/(nfft-1)); re[i]=(x[f*hop+i]-mean)*w; }
      Fft(re,im);
      double pl=0, ph=0, pa=0, cnum=0;
      for(int k=1;k<=nfft/2;k++){
        double p=re[k]*re[k]+im[k]*im[k];
        double fr=k*df;
        if(fr>12000) break;
        pa+=p; cnum+=fr*p;
        if(fr>=3600) ph+=p; else pl+=p;
      }
      loE[f]=pl; hiE[f]=ph; allE[f]=pa;
      centroid[f]= pa>0 ? cnum/pa : 0;
    }
  }
}
'@

# reuse canonical BandShare for the headline % so it stays comparable
$canonical=Join-Path 'mod\work\audio' 'verify-audio-claims.ps1'
$txt=[IO.File]::ReadAllText((Resolve-Path $canonical).Path)
$m="Add-Type -TypeDefinition @'"
if($txt.IndexOf($m) -ge 0){
  $i=$txt.IndexOf($m)+$m.Length; $j=$txt.IndexOf("'@",$i)
  $csBlock=$txt.Substring($i,$j-$i)
}
# TE already provides an FFT; only need BandShare's maths, re-implemented identically inline
function BandShare2([double[]]$spec,[int]$rate,[int]$nfft,[double]$lo,[double]$hi){
  $df=$rate/[double]$nfft; $tot=0.0; $in=0.0
  for($k=1;$k -lt $spec.Length;$k++){ $f=$k*$df; if($f -gt 12000){break}; $tot+=$spec[$k]; if($f -ge $lo -and $f -lt $hi){$in+=$spec[$k]} }
  if($tot -le 0){return 0.0}
  return 100.0*$in/$tot
}

function Analyse([string]$path){
  $rate=0
  $x=[TE]::Read($path,[ref]$rate)
  $nfft=512
  $lo=New-Object double[] 0; $hi=New-Object double[] 0; $al=New-Object double[] 0; $ce=New-Object double[] 0
  [TE]::Frames($x,$rate,$nfft,[ref]$lo,[ref]$hi,[ref]$al,[ref]$ce)
  $nf=$al.Length
  if($nf -lt 10){ return $null }
  # sort frames by broad-band energy
  $idx = 0..($nf-1) | Sort-Object { $al[$_] }
  $q10 = [int]($nf*0.10); $q90=[int]($nf*0.90)
  $quiet = $idx[0..([Math]::Max(0,$q10-1))]
  $loud  = $idx[$q90..($nf-1)]
  $qHi = ($quiet | ForEach-Object { $hi[$_] } | Measure-Object -Average).Average
  $lHi = ($loud  | ForEach-Object { $hi[$_] } | Measure-Object -Average).Average
  $qLo = ($quiet | ForEach-Object { $lo[$_] } | Measure-Object -Average).Average
  $lLo = ($loud  | ForEach-Object { $lo[$_] } | Measure-Object -Average).Average
  $vadRatio = if($qHi -gt 0){ $lHi/$qHi } else { 999 }
  $vadRatioLo = if($qLo -gt 0){ $lLo/$qLo } else { 999 }
  # burst concentration: share of HF energy in the loudest 10% of HF frames
  $hiIdx = 0..($nf-1) | Sort-Object { $hi[$_] }
  $top = $hiIdx[$q90..($nf-1)]
  $totHi = ($hi | Measure-Object -Sum).Sum
  $topHi = ($top | ForEach-Object { $hi[$_] } | Measure-Object -Sum).Sum
  $burst = if($totHi -gt 0){ 100.0*$topHi/$totHi } else { 0 }
  # centroid in quiet vs loud frames
  $qC = ($quiet | ForEach-Object { $ce[$_] } | Measure-Object -Average).Average
  $lC = ($loud  | ForEach-Object { $ce[$_] } | Measure-Object -Average).Average
  [pscustomobject]@{
    Name=[IO.Path]::GetFileNameWithoutExtension($path)
    VADratio=[Math]::Round($vadRatio,1)
    VADratioLo=[Math]::Round($vadRatioLo,1)
    Burst=[Math]::Round($burst,1)
    CentQuiet=[Math]::Round($qC,0)
    CentLoud=[Math]::Round($lC,0)
  }
}

if($SelfTest){
  $ok=$true
  $rate=22050; $n=$rate
  # REAL-ish: syllables - HF bursts only during loud bursts
  $syn=New-Object double[] $n
  $hiss=New-Object double[] $n
  $rnd=New-Object System.Random 7
  for($i=0;$i -lt $n;$i++){
    $t=$i/$rate
    $env = if(($t % 0.10) -lt 0.004){ 0.5 } else { 0.0 }   # 4 ms burst every 100 ms: 4% duty, like a sibilant
    $syn[$i] = $env*[Math]::Sin(2*[Math]::PI*5200.0*$t)
    $hiss[$i] = 0.08*($rnd.NextDouble()*2-1)              # steady hiss
  }
  $tmpA=Join-Path $env:TEMP 'te-speechish.wav'
  $tmpB=Join-Path $env:TEMP 'te-hiss.wav'
  function WriteW($path,$signal,$rate){
    $data=New-Object byte[] ($signal.Length*2)
    for($i=0;$i -lt $signal.Length;$i++){ $v=[int][Math]::Round($signal[$i]*32767); if($v -gt 32767){$v=32767}; if($v -lt -32767){$v=-32767}; $bb=[BitConverter]::GetBytes([int16]$v); $data[$i*2]=$bb[0]; $data[$i*2+1]=$bb[1] }
    $ms=New-Object System.IO.MemoryStream; $bw=New-Object System.IO.BinaryWriter($ms)
    $bw.Write([char[]]'RIFF'); $bw.Write([uint32](36+$data.Length)); $bw.Write([char[]]'WAVE')
    $bw.Write([char[]]'fmt '); $bw.Write([uint32]16); $bw.Write([uint16]1); $bw.Write([uint16]1)
    $bw.Write([uint32]$rate); $bw.Write([uint32]($rate*2)); $bw.Write([uint16]2); $bw.Write([uint16]16)
    $bw.Write([char[]]'data'); $bw.Write([uint32]$data.Length); $bw.Write($data)
    $bw.Flush(); [IO.File]::WriteAllBytes($path,$ms.ToArray()); $bw.Close(); $ms.Close()
  }
  WriteW $tmpA $syn $rate
  WriteW $tmpB $hiss $rate
  $a=Analyse $tmpA
  $b=Analyse $tmpB
  Write-Host ("  bursty HF signal : VADratio {0,6:N1}  burst {1,5:N1}%" -f $a.VADratio,$a.Burst)
  Write-Host ("  steady hiss      : VADratio {0,6:N1}  burst {1,5:N1}%" -f $b.VADratio,$b.Burst)
  if($a.Burst -gt 40 -and $b.Burst -lt 20){ Write-Host "  PASS A: burst test separates bursty HF from hiss" } else { Write-Host "  FAIL A"; $ok=$false }
  if($a.VADratio -gt ($b.VADratio*2)){ Write-Host "  PASS B: VAD ratio separates speech-like from hiss" } else { Write-Host "  FAIL B"; $ok=$false }
  Remove-Item $tmpA,$tmpB -Force -ErrorAction SilentlyContinue
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

$rows=@()
foreach($f in (Get-ChildItem $Dir -Filter *.wav | Sort-Object Name)){ $r=Analyse $f.FullName; if($r){$rows+=$r} }
Write-Host "=== Is the top end real sibilance or hiss? ==="
$rows | Format-Table Name,VADratio,VADratioLo,Burst,CentQuiet,CentLoud -AutoSize
Write-Host "  VADratio  = HF energy in loudest 10% of frames / quietest 10%. Speech: large. Hiss: ~1."
Write-Host "  Burst     = % of HF energy in the loudest 10% of HF frames. Speech: >>10%. Even hiss: ~10%."
Write-Host ""
$bAvg=($rows.Burst|Measure-Object -Average).Average
$vAvg=($rows.VADratio|Measure-Object -Average).Average
Write-Host ("  MEAN burst {0:N1}% (even spread would be 10%)   MEAN VAD ratio {1:N1}x" -f $bAvg,$vAvg)
Write-Host ""
Write-Host "=== same test on the espeak clips being replaced, for comparison ==="
$e=@()
foreach($f in (Get-ChildItem 'mod\work\audio\pre-grok-eva' -Filter *.wav | Sort-Object Name)){ $r=Analyse $f.FullName; if($r){$e+=$r} }
$e | Format-Table Name,VADratio,VADratioLo,Burst,CentQuiet,CentLoud -AutoSize
Write-Host ("  espeak MEAN burst {0:N1}%   MEAN VAD ratio {1:N1}x" -f (($e.Burst|Measure-Object -Average).Average),(($e.VADratio|Measure-Object -Average).Average))
"RESULT: PROBED"

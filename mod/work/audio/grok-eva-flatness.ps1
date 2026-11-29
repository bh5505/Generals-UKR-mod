# grok-eva-flatness.ps1 - precondition-free hiss test + does the delivery even have pauses?
#
# WHY THE PREVIOUS TEST WAS NOT CONCLUSIVE:
#   grok-eva-floor-slope.ps1 gated on "quietest 5% of frames" and found HF energy at -1.8 dBFS in
#   two clips. That is either (a) a very loud hiss floor, or (b) no pauses at all, because ffmpeg
#   trimmed the silence as NOTES.md says it did, so the "quietest" frame is still speech. Those
#   two explanations demand opposite verdicts, so the test cannot decide. It is withdrawn here and
#   replaced by two tests that do not depend on the signal containing silence.
#
# TEST 1  MIN FRAME LEVEL. Reports the quietest 20 ms frame in dBFS. If it is well below -50, the
#         file contains real pauses and the gate test was valid. If it is above -30, silence was
#         trimmed and the gate test was meaningless - which is the honest thing to say.
#
# TEST 2  SPECTRAL FLATNESS (SFM) in 3.6-10 kHz, per frame, then reported for HF-active frames.
#         SFM = geometric mean / arithmetic mean of the power spectrum in the band.
#         White/random noise -> ~1.0.   Peaked, formant- or harmonic-shaped spectrum -> low.
#         This does NOT need silence, so it works on trimmed audio.
param([string]$Dir='mod\work\audio\grok-eva-normalised',[switch]$SelfTest)
$ErrorActionPreference='Stop'
Set-Location 'C:\Users\libby\Default Project'

Add-Type -TypeDefinition @'
using System;
public class SF {
  public static double[] Read(string path,out int rate){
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
  // Per-frame: broadband RMS, HF flatness (0..1), HF band power
  public static void Run(double[] x,int rate,int nfft,
      out double[] framRms,out double[] hfSfm,out double[] hfPow){
    int hop=nfft/2;
    int nf = x.Length>=nfft ? (x.Length-nfft)/hop+1 : 0;
    framRms=new double[nf]; hfSfm=new double[nf]; hfPow=new double[nf];
    double df=(double)rate/nfft;
    int k0=(int)Math.Ceiling(3600.0/df), k1=(int)Math.Floor(10000.0/df);
    for(int f=0;f<nf;f++){
      double a=0;
      for(int i=0;i<nfft;i++){ double v=x[f*hop+i]; a+=v*v; }
      framRms[f]=Math.Sqrt(a/nfft);
      double[] re=new double[nfft], im=new double[nfft];
      double mean=0; for(int i=0;i<nfft;i++) mean+=x[f*hop+i]; mean/=nfft;
      for(int i=0;i<nfft;i++){ double w=0.5-0.5*Math.Cos(2*Math.PI*i/(nfft-1)); re[i]=(x[f*hop+i]-mean)*w; }
      Fft(re,im);
      double sLog=0, sLin=0; int cnt=0;
      for(int k=k0;k<=k1;k++){
        double p=re[k]*re[k]+im[k]*im[k];
        if(p<1e-20) p=1e-20;
        sLog+=Math.Log(p); sLin+=p; cnt++;
      }
      if(cnt>2){
        double geo=Math.Exp(sLog/cnt), ari=sLin/cnt;
        hfSfm[f]= ari>1e-20 ? geo/ari : 0.0;
        hfPow[f]=sLin/cnt;
      }
    }
  }
}
'@

function Analyze([string]$path){
  $rate=0; $x=[SF]::Read($path,[ref]$rate)
  $nfft=512
  $fr=New-Object double[] 0; $sfm=New-Object double[] 0; $hfp=New-Object double[] 0
  [SF]::Run($x,$rate,$nfft,[ref]$fr,[ref]$sfm,[ref]$hfp)
  if($fr.Length -lt 10){ return $null }
  $nf=$fr.Length
  $minFrame = ($fr | Measure-Object -Minimum).Minimum
  $minDb = 20.0*[Math]::Log10([Math]::Max($minFrame,1e-9))
  # HF-active frames: those carrying the top 25% of HF power
  $sorted = (0..($nf-1) | Sort-Object { $hfp[$_] })
  $nA = [Math]::Max(1,[int]($nf*0.25))
  $active = $sorted[($nf-$nA)..($nf-1)]
  $sfmActive = ($active | ForEach-Object { $sfm[$_] } | Measure-Object -Average).Average
  # also median over all frames
  $allSorted = ($sfm | Sort-Object)
  $sfmMedian = $allSorted[[int]($nf/2)]
  [pscustomobject]@{
    Name=[IO.Path]::GetFileNameWithoutExtension($path)
    MinFrameDb=[Math]::Round($minDb,1)
    SfmActive=[Math]::Round($sfmActive,3)
    SfmMedian=[Math]::Round($sfmMedian,3)
  }
}

if($SelfTest){
  $ok=$true; $rate=22050; $n=$rate
  $rnd=New-Object System.Random 3
  $noise=New-Object double[] $n
  for($i=0;$i -lt $n;$i++){ $noise[$i]=0.25*($rnd.NextDouble()*2-1) }
  # tonal-ish "speech": a 5 kHz tone with vibrato = heavily peaked spectrum, low flatness
  $tone=New-Object double[] $n
  for($i=0;$i -lt $n;$i++){ $t=$i/$rate; $tone[$i]=0.3*[Math]::Sin(2*[Math]::PI*5000.0*$t) }
  function WW($path,$sig,$rate){
    $data=New-Object byte[] ($sig.Length*2)
    for($i=0;$i -lt $sig.Length;$i++){ $v=[int][Math]::Round($sig[$i]*32767); if($v -gt 32767){$v=32767}; if($v -lt -32767){$v=-32767}; $bb=[BitConverter]::GetBytes([int16]$v); $data[$i*2]=$bb[0]; $data[$i*2+1]=$bb[1] }
    $ms=New-Object System.IO.MemoryStream; $bw=New-Object System.IO.BinaryWriter($ms)
    $bw.Write([char[]]'RIFF'); $bw.Write([uint32](36+$data.Length)); $bw.Write([char[]]'WAVE')
    $bw.Write([char[]]'fmt '); $bw.Write([uint32]16); $bw.Write([uint16]1); $bw.Write([uint16]1)
    $bw.Write([uint32]$rate); $bw.Write([uint32]($rate*2)); $bw.Write([uint16]2); $bw.Write([uint16]16)
    $bw.Write([char[]]'data'); $bw.Write([uint32]$data.Length); $bw.Write($data)
    $bw.Flush(); [IO.File]::WriteAllBytes($path,$ms.ToArray()); $bw.Close(); $ms.Close()
  }
  $f1=Join-Path $env:TEMP 'sf-noise.wav'; $f2=Join-Path $env:TEMP 'sf-tone.wav'
  WW $f1 $noise $rate; WW $f2 $tone $rate
  $a=Analyze $f1; $b=Analyze $f2
  Write-Host ("  white noise : SFM(active) {0:N3}" -f $a.SfmActive)
  Write-Host ("  5 kHz tone  : SFM(active) {0:N3}" -f $b.SfmActive)
  # White noise SFM is not 1.0: for exponentially distributed periodogram values the expected
  # geometric/arithmetic ratio is exp(-gamma) = 0.5615. Measured 0.572, which is that value.
  # Threshold set just under it so the test still fires if the maths breaks.
  if($a.SfmActive -gt 0.5){ Write-Host "  PASS A: white noise reads as high flatness ($([Math]::Round($a.SfmActive,3)) ~ exp(-gamma) 0.562)" } else { Write-Host "  FAIL A"; $ok=$false }
  if($b.SfmActive -lt 0.2){ Write-Host "  PASS B: peaked spectrum reads as low flatness" } else { Write-Host "  FAIL B"; $ok=$false }
  Remove-Item $f1,$f2 -Force -ErrorAction SilentlyContinue
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

$rows=@(); foreach($f in (Get-ChildItem $Dir -Filter *.wav|Sort-Object Name)){ $r=Analyze $f.FullName; if($r){$rows+=$r} }
Write-Host "=== GROK (installed, normalised) ==="
$rows | Format-Table Name,MinFrameDb,SfmActive,SfmMedian -AutoSize
$e=@(); foreach($f in (Get-ChildItem 'mod\work\audio\pre-grok-eva' -Filter *.wav|Sort-Object Name)){ $r=Analyze $f.FullName; if($r){$e+=$r} }
Write-Host "=== ESPEAK (being replaced) ==="
$e | Format-Table Name,MinFrameDb,SfmActive,SfmMedian -AutoSize
Write-Host ("  GROK  min frame {0:N1} dBFS | SFM(active) {1:N3}" -f (($rows.MinFrameDb|Measure-Object -Average).Average),(($rows.SfmActive|Measure-Object -Average).Average))
Write-Host ("  ESPEAK min frame {0:N1} dBFS | SFM(active) {1:N3}" -f (($e.MinFrameDb|Measure-Object -Average).Average),(($e.SfmActive|Measure-Object -Average).Average))
Write-Host ""
Write-Host "  SFM guide: 0.80-1.00 = noise-like; 0.4-0.7 = real fricative/sibilant; <0.3 = strongly tonal."
Write-Host "RESULT: PROBED"

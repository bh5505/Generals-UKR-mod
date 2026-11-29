# grok-eva-limiter-compare.ps1 - choose a peak-control method by MEASURING its distortion,
# not by assuming either is inaudible.
#
# Two ways to fit a crest-7.5 signal into a crest-6.1 loudness target:
#   SHAPE  per-sample soft knee (tanh). Simple, but it is a static non-linearity: it bends the
#          waveform of every loud sample and therefore adds harmonic distortion to the peaks.
#   LIMIT  lookahead limiter. Computes a gain envelope from the peak envelope, smooths it with
#          attack/release, and scales whole short regions. Preserves waveform shape; the only
#          by-product is very low-frequency gain modulation around the peak.
#
# Distortion is measured as the residual between the processed signal and the ideal gain-scaled
# original, after both are aligned: a pure gain has residual 0 by construction.
#
#   residual_dB = 20*log10( rms(processed - reference) / rms(reference) )
#   where reference = original * (the gain that would have produced the same gated RMS)
#
# A method that costs -30 dB residual on 2% of samples is inaudible on a 1 s announcer line.
# A method at -15 dB over the whole line is audible crunch. This tells us which we have.
param([string]$InDir = 'mod\work\incoming\grok-20261129\delivery\eva')
$ErrorActionPreference = 'Stop'
Set-Location 'C:\Users\libby\Default Project'

Add-Type -TypeDefinition @'
using System;
public class LX {
  public static short[] Read(string path, out int rate){
    byte[] b = System.IO.File.ReadAllBytes(path);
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
    short[] m=new short[frames];
    for(int i=0;i<frames;i++) m[i]=BitConverter.ToInt16(b,dataOff+i*2);
    return m;
  }
  public static double Gated(short[] s,int rate){
    int fl=rate/50; if(fl<32) fl=32;
    int nf=s.Length/fl; if(nf<1) return 0;
    double[] fr=new double[nf]; double maxE=0;
    for(int f=0;f<nf;f++){
      double a=0;
      for(int i=0;i<fl;i++){ double v=s[f*fl+i]/32768.0; a+=v*v; }
      fr[f]=Math.Sqrt(a/fl); if(fr[f]>maxE) maxE=fr[f];
    }
    if(maxE<=0) return 0;
    double thr=maxE*0.03162, acc=0; int cnt=0;
    for(int f=0;f<nf;f++) if(fr[f]>=thr){ acc+=fr[f]*fr[f]; cnt++; }
    return cnt>0?Math.Sqrt(acc/cnt):0;
  }
  public static int MaxAbs(short[] s){ int m=0; for(int i=0;i<s.Length;i++){ int a=Math.Abs((int)s[i]); if(a>m)m=a; } return m; }

  // Static soft knee. Same as the experiment script, so numbers are comparable.
  public static short[] Shape(short[] s,double g,double kneeFrac,double ceilFrac){
    double knee=32767.0*kneeFrac, ceil=32767.0*ceilFrac, span=ceil-knee;
    short[] o=new short[s.Length];
    for(int i=0;i<s.Length;i++){
      double v=s[i]*g; double a=Math.Abs(v), sg=v<0?-1.0:1.0; double r;
      if(a<=knee) r=a;
      else { r=knee+span*Math.Tanh((a-knee)/span); if(r>ceil)r=ceil; }
      long q=(long)Math.Round(sg*r);
      if(q>32767)q=32767; if(q<-32767)q=-32767;
      o[i]=(short)q;
    }
    return o;
  }

  // Lookahead limiter. lookahead in samples, attack/release as gain-slews per sample.
  public static short[] Limit(short[] s,double g,double ceilFrac,int look,int attackSamp,int releaseSamp){
    int n=s.Length;
    double ceil=32767.0*ceilFrac;
    // required gain reduction per sample so |x*g| <= ceil
    double[] need=new double[n];
    for(int i=0;i<n;i++){
      double a=Math.Abs(s[i]*g);
      need[i] = a>ceil ? ceil/a : 1.0;
    }
    // lookahead: the gain must already be down when the peak arrives -> take the MIN over the
    // forward window, then smooth backwards. A simple two-pass min + smoothing is enough.
    double[] env=new double[n];
    for(int i=0;i<n;i++){
      double m=1.0;
      int lo=Math.Max(0,i-look), hi=Math.Min(n-1,i+look);
      for(int k=lo;k<=hi;k++) if(need[k]<m) m=need[k];
      env[i]=m;
    }
    // smooth: attack fast (gain falls), release slow (gain recovers) -- applied as a one-pole
    double[] sm=new double[n];
    double cur=1.0;
    for(int i=0;i<n;i++){
      double target=env[i];
      if(target<cur) cur += (target-cur)*(1.0/attackSamp);   // 1/attackSamp ~ fast
      else            cur += (target-cur)*(1.0/releaseSamp);  // slower recovery
      sm[i]=cur;
    }
    short[] o=new short[n];
    for(int i=0;i<n;i++){
      double v=s[i]*g*sm[i];
      long q=(long)Math.Round(v);
      if(q>32767)q=32767; if(q<-32767)q=-32767;
      o[i]=(short)q;
    }
    return o;
  }

  // Residual vs the pure-gain reference, in dB. Also returns the reference sample count used.
  public static double ResidualDb(short[] proc, short[] orig, double gainThatMatches){
    double num=0, den=0;
    for(int i=0;i<orig.Length;i++){
      double refv = orig[i]*gainThatMatches;
      double d = proc[i]-refv;
      num += d*d; den += refv*refv;
    }
    if(den<=0) return -200;
    return 10.0*Math.Log10(num/den);
  }
  // Total gain reduction applied, peak dB (vs the requested flat gain).
  public static double MaxGrDb(short[] proc, short[] orig, double g){
    double mx=0;
    for(int i=0;i<orig.Length;i++){
      double want=Math.Abs(orig[i]*g);
      double got=Math.Abs((double)proc[i]);
      // only meaningful where the signal is above the ceiling region
      if(want>0 && got<want && want>32767*0.6){ double c=20*Math.Log10(want/Math.Max(got,1e-9)); if(c>mx)mx=c; }
    }
    return mx;
  }
}
'@

$fs=32767.0
$target=0.20098
$rows=@()
foreach($f in (Get-ChildItem $InDir -Filter *.wav | Sort-Object Name)){
  $rate=0; $s=[LX]::Read($f.FullName,[ref]$rate)
  $rows+=[pscustomobject]@{Name=[IO.Path]::GetFileNameWithoutExtension($f.Name);Rate=$rate;S=$s;Gated=[LX]::Gated($s,$rate);Peak=[LX]::MaxAbs($s)}
}
$grokGated=($rows.Gated|Measure-Object -Average).Average
$eq=@{}; foreach($r in $rows){ $eq[$r.Name]=$grokGated/$r.Gated }
$G=$target/$grokGated
$gDb=20*[Math]::Log10($G)

function Judge($proc,$r,$gain){
  $gd=[LX]::Gated($proc,$r.Rate)
  $pk=100.0*[LX]::MaxAbs($proc)/$fs
  # gain that would have hit the target gated RMS with pure scaling
  $gMatch=$gain*($target/$gd)
  $res=[LX]::ResidualDb($proc,$r.S,$gMatch)
  $gr=[LX]::MaxGrDb($proc,$r.S,$gain)
  [pscustomobject]@{Gated=$gd;Peak=$pk;Residual=$res;MaxGr=$gr}
}

$look=[int](0.0015*22050)   # 1.5 ms lookahead
$att=[int](0.0005*22050); if($att -lt 1){$att=1}
$rel=[int](0.020*22050)     # 20 ms release

Write-Host ("target gatedRMS {0:N5}; flat gain {1:N2} dB; lookahead {2} samp; release {3} samp" -f $target,$gDb,$look,$rel)
Write-Host ""
Write-Host "=== SHAPE (per-sample tanh knee 60% -> 97.66%) vs LIMIT (lookahead @97.66%) ==="
Write-Host ("  {0,-26} {1,9} {2,9} {3,11} {4,9} {5,9}" -f 'clip','SHpeak','SHres_dB','SHmaxGR','LMres_dB','LMmaxGR')

$agg=@{SHres=@();LMres=@();SHpk=@();LMpk=@();SHgd=@();LMgd=@()}
foreach($r in $rows){
  $g=$eq[$r.Name]*$G
  $sh=[LX]::Shape($r.S,$g,0.60,0.9766)
  $lm=[LX]::Limit($r.S,$g,0.9766,$look,$att,$rel)
  $js=Judge $sh $r $g
  $jl=Judge $lm $r $g
  $agg.SHres+=$js.Residual; $agg.LMres+=$jl.Residual
  $agg.SHpk+=$js.Peak;     $agg.LMpk+=$jl.Peak
  $agg.SHgd+=$js.Gated;    $agg.LMgd+=$jl.Gated
  Write-Host ("  {0,-26} {1,9:N2} {2,9:N2} {3,11:N2} {4,9:N2} {5,9:N2}" -f $r.Name,$js.Peak,$js.Residual,$js.MaxGr,$jl.Residual,$jl.MaxGr)
}
function Mean($a){ ($a|Measure-Object -Average).Average }
Write-Host ""
Write-Host ("  MEAN SHAPE : peak {0:N2}%  residual {1:N2} dB  gatedRMS {2:N4}" -f (Mean $agg.SHpk),(Mean $agg.SHres),(Mean $agg.SHgd))
Write-Host ("  MEAN LIMIT : peak {0:N2}%  residual {1:N2} dB  gatedRMS {2:N4}" -f (Mean $agg.LMpk),(Mean $agg.LMres),(Mean $agg.LMgd))
Write-Host ""
Write-Host "Reading: residual is the deviation from a pure gain, so lower (more negative) is cleaner."
Write-Host "RESULT: COMPARED"

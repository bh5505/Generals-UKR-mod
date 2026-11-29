# grok-eva-build.ps1 - produce the final normalised set and prove it did not cost the top end.
#
# METHOD (decided by measurement, see grok-eva-level-experiment.ps1 / grok-eva-limiter-compare.ps1):
#   1. Sibling equalisation on GATED RMS so the 5 stay matched to each other.
#   2. Global gain to the espeak loudness (gated RMS 0.20098) - the set these 5 replace.
#   3. Per-sample soft knee (60% -> 97.66% of FS) so the extra crest Grok delivered
#      (6.45-8.32 vs espeak's 6.10) costs a bend at the peaks instead of a hard clip.
#      Measured cost: ~2% of samples touched, max 3.5 dB reduction, residual -22.8 dB.
#   4. VERIFY: zero samples at full scale, and top-end energy re-measured and compared with the
#      unprocessed delivery - if the shaping dulled the sibilance the improvement would be void.
param(
  [string]$InDir  = 'mod\work\incoming\grok-20261129\delivery\eva',
  [string]$OutDir = 'mod\work\audio\grok-eva-normalised',
  [double]$Target = 0.20098,
  [double]$Knee   = 0.60,
  [double]$Ceil   = 0.9766
)
$ErrorActionPreference = 'Stop'
Set-Location 'C:\Users\libby\Default Project'

Add-Type -TypeDefinition @'
using System;
public class BD {
  public static short[] Read(string path, out int rate, out int ch){
    byte[] b = System.IO.File.ReadAllBytes(path);
    rate=0; ch=0; int dataOff=-1,dataLen=0,fmtOff=-1,p=12;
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
    short[] m=new short[frames*ch];
    for(int i=0;i<m.Length;i++) m[i]=BitConverter.ToInt16(b,dataOff+i*2);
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
  public static int AtFs(short[] s){ int c=0; for(int i=0;i<s.Length;i++) if(Math.Abs((int)s[i])>=32767) c++; return c; }
  public static double MeanAbs(short[] s){ double a=0; for(int i=0;i<s.Length;i++) a+=Math.Abs((double)s[i]); return s.Length>0?a/s.Length:0; }
  public static short[] Shape(short[] s,double g,double kneeFrac,double ceilFrac,out int touched,out double maxCutDb){
    touched=0; maxCutDb=0;
    double knee=32767.0*kneeFrac, ceil=32767.0*ceilFrac, span=ceil-knee;
    short[] o=new short[s.Length];
    for(int i=0;i<s.Length;i++){
      double v=s[i]*g; double a=Math.Abs(v), sg=v<0?-1.0:1.0; double r;
      if(a<=knee) r=a;
      else {
        touched++;
        r=knee+span*Math.Tanh((a-knee)/span);
        if(r>ceil) r=ceil;
        if(a>r){ double cut=20.0*Math.Log10(a/r); if(cut>maxCutDb) maxCutDb=cut; }
      }
      long q=(long)Math.Round(sg*r);
      if(q>32767)q=32767; if(q<-32767)q=-32767;
      o[i]=(short)q;
    }
    return o;
  }
  // Same 16-bit PCM mono writer as the rest of the pipeline.
  public static void Write(string path, short[] s, int rate){
    byte[] data=new byte[s.Length*2];
    for(int i=0;i<s.Length;i++){ data[i*2]=(byte)(s[i]&0xFF); data[i*2+1]=(byte)((s[i]>>8)&0xFF); }
    using(var ms=new System.IO.MemoryStream()){
      using(var bw=new System.IO.BinaryWriter(ms)){
        bw.Write(new char[]{'R','I','F','F'}); bw.Write((uint)(36+data.Length));
        bw.Write(new char[]{'W','A','V','E'});
        bw.Write(new char[]{'f','m','t',' '}); bw.Write((uint)16);
        bw.Write((ushort)1); bw.Write((ushort)1); bw.Write((uint)rate);
        bw.Write((uint)(rate*2)); bw.Write((ushort)2); bw.Write((ushort)16);
        bw.Write(new char[]{'d','a','t','a'}); bw.Write((uint)data.Length); bw.Write(data);
        bw.Flush();
      }
      System.IO.File.WriteAllBytes(path, ms.ToArray());
    }
  }
}
'@

# reuse the project's canonical FFT + BandShare so top-end stays comparable to the 10.88x figure
$canonical = Join-Path 'mod\work\audio' 'verify-audio-claims.ps1'
$txt = [IO.File]::ReadAllText((Resolve-Path $canonical).Path)
$m = "Add-Type -TypeDefinition @'"
$i = $txt.IndexOf($m) + $m.Length
$j = $txt.IndexOf("'@", $i)
Add-Type -TypeDefinition $txt.Substring($i, $j-$i)
$bsStart = $txt.IndexOf('function BandShare'); $bsEnd = $txt.IndexOf('function MeasureSet')
Invoke-Expression $txt.Substring($bsStart, $bsEnd-$bsStart)

function TopEnd([int16[]]$s,[int]$rate){
  $d = New-Object double[] $s.Length
  for($k=0;$k -lt $s.Length;$k++){ $d[$k]=$s[$k]/32768.0 }
  $nfft = 2048
  $sp=[WavM]::Spec($d,$nfft)
  return [Math]::Round((BandShare $sp $rate $nfft 3600 12000),4)
}

$fs=32767.0
$rows=@()
foreach($f in (Get-ChildItem $InDir -Filter *.wav | Sort-Object Name)){
  $rate=0;$ch=0
  $s=[BD]::Read($f.FullName,[ref]$rate,[ref]$ch)
  $rows+=[pscustomobject]@{Name=[IO.Path]::GetFileNameWithoutExtension($f.Name);Rate=$rate;Ch=$ch;S=$s;Gated=[BD]::Gated($s,$rate);Peak=[BD]::MaxAbs($s);TopPre=(TopEnd $s $rate)}
}
$grokGated=($rows.Gated|Measure-Object -Average).Average
$eq=@{}; foreach($r in $rows){ $eq[$r.Name]=$grokGated/$r.Gated }
$G=$Target/$grokGated

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$results=@()
foreach($r in $rows){
  $g=$eq[$r.Name]*$G
  $t=0;$mc=0.0
  $o=[BD]::Shape($r.S,$g,$Knee,$Ceil,[ref]$t,[ref]$mc)
  $outPath=Join-Path $OutDir ($r.Name+'.wav')
  [BD]::Write($outPath,$o,$r.Rate)
  $results+=[pscustomobject]@{
    Name=$r.Name; GainDb=[Math]::Round(20*[Math]::Log10($g),2)
    PeakPct=[Math]::Round(100.0*[BD]::MaxAbs($o)/$fs,2)
    AtFs=[BD]::AtFs($o)
    GatedPre=[Math]::Round($r.Gated,5); GatedPost=[Math]::Round([BD]::Gated($o,$r.Rate),5)
    MeanAbs=[Math]::Round([BD]::MeanAbs($o),0)
    TopPre=$r.TopPre; TopPost=(TopEnd $o $r.Rate)
    TouchPct=[Math]::Round(100.0*$t/$r.S.Length,3); MaxCut=[Math]::Round($mc,2)
  }
}

Write-Host ("sibling eq + global gain {0:N2} dB, knee {1:P0} -> {2:P2}, out: {3}" -f (20*[Math]::Log10($G)),$Knee,$Ceil,$OutDir)
Write-Host ""
$results | Format-Table Name,GainDb,PeakPct,AtFs,GatedPre,GatedPost,MeanAbs,TopPre,TopPost,TouchPct,MaxCut -AutoSize

$totalFs = ($results.AtFs | Measure-Object -Sum).Sum
$maxPeak = ($results.PeakPct | Measure-Object -Maximum).Maximum
$meanPost= ($results.GatedPost | Measure-Object -Average).Average
$meanPre = ($results.GatedPre | Measure-Object -Average).Average
$topPreM = ($results.TopPre | Measure-Object -Average).Average
$topPostM= ($results.TopPost| Measure-Object -Average).Average
Write-Host ""
Write-Host ("FULL-SCALE SAMPLES ACROSS SET : {0}" -f $totalFs)
Write-Host ("MAX PEAK                      : {0:N2}% FS" -f $maxPeak)
Write-Host ("GATED RMS  pre {0:N5} -> post {1:N5}  ({2:+0.00} dB)" -f $meanPre,$meanPost,(20*[Math]::Log10($meanPost/$meanPre)))
Write-Host ("TOP END >3.6kHz  pre {0:N3}% -> post {1:N3}%  ({2:+0.00} dB)   <-- must not fall" -f $topPreM,$topPostM,(20*[Math]::Log10($topPostM/$topPreM)))
Write-Host ("TOP END ratio vs espeak 5 (0.1709 avg) : {0:N2}x" -f ($topPostM/0.1709))
Write-Host ("TOP END ratio vs retail GLA (1.719%)    : {0:N2}x BELOW" -f (1.719/$topPostM))
if($totalFs -ne 0){ Write-Host "RESULT: FAIL (full-scale samples present)"; exit 1 }
"RESULT: BUILT"

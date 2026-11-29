# grok-eva-final.ps1 - FINAL normalisation: solve each clip's gain so that, AFTER peak shaping,
# every clip lands on the same target gated RMS. Then verify.
#
# WHY A SOLVE AND NOT A SINGLE GLOBAL GAIN:
#   The brief requires the five to be matched to EACH OTHER before any global level is applied.
#   A single global gain does not achieve that here, because peak shaping removes different
#   amounts of energy from each clip (crest 6.45..8.32 means different peak-to-body ratios).
#   Measured residual after one global pass: 1.136x spread (1.13 dB) - a real, audible per-clip
#   difference, and exactly the thing the brief warned would get baked in.
#
#   Instead: the peak shaping curve is fixed (knee 60%, ceiling 97.66% FS), and each clip's
#   input gain is solved by bisection until its POST-SHAPING gated RMS equals the target. That
#   makes the set matched to each other by construction and matched to the target by construction.
param(
  [string]$InDir  = 'mod\work\incoming\grok-20261129\delivery\eva',
  [string]$OutDir = 'mod\work\audio\grok-eva-normalised',
  [double]$Target = 0.20098,
  [double]$Knee   = 0.60,
  [double]$Ceil   = 0.9766
)
$ErrorActionPreference='Stop'
Set-Location 'C:\Users\libby\Default Project'

Add-Type -TypeDefinition @'
using System;
public class FN {
  public static short[] Read(string path,out int rate,out int ch){
    byte[] b=System.IO.File.ReadAllBytes(path);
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
  public static int MaxAbs(short[] s){ int m=0; for(int i=0;i<s.Length;i++){ int a=Math.Abs((int)s[i]); if(a>m)m=a; } return m; }
  public static int AtFs(short[] s){ int c=0; for(int i=0;i<s.Length;i++) if(Math.Abs((int)s[i])>=32767) c++; return c; }
  public static double MeanAbs(short[] s){ double a=0; for(int i=0;i<s.Length;i++) a+=Math.Abs((double)s[i]); return s.Length>0?a/s.Length:0; }
  public static void Write(string path,short[] s,int rate){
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
      System.IO.File.WriteAllBytes(path,ms.ToArray());
    }
  }
}
'@

$files = Get-ChildItem $InDir -Filter *.wav | Sort-Object Name
$rows=@()
foreach($f in $files){
  $rate=0;$ch=0
  $s=[FN]::Read($f.FullName,[ref]$rate,[ref]$ch)
  $rows += [pscustomobject]@{ Name=[IO.Path]::GetFileNameWithoutExtension($f.Name); Rate=$rate; S=$s; GatedPre=[FN]::Gated($s,$rate); Peak=[FN]::MaxAbs($s) }
}

$results=@()
foreach($r in $rows){
  # bisection on input gain so post-shaping gated RMS == Target
  $lo=0.1; $hi=40.0
  $best=1.0; $bestErr=[double]::MaxValue
  for($it=0;$it -lt 60;$it++){
    $mid=($lo+$hi)/2
    $t=0;$mc=0.0
    $o=[FN]::Shape($r.S,$mid,$Knee,$Ceil,[ref]$t,[ref]$mc)
    $gd=[FN]::Gated($o,$r.Rate)
    $err=$gd-$Target
    if([Math]::Abs($err) -lt [Math]::Abs($bestErr)){ $bestErr=$err; $best=$mid }
    if([Math]::Abs($err) -lt 1e-7){ break }
    if($err -lt 0){ $lo=$mid } else { $hi=$mid }
    if(($hi-$lo) -lt 1e-9){ break }
  }
  $t2=0;$mc2=0.0
  $final=[FN]::Shape($r.S,$best,$Knee,$Ceil,[ref]$t2,[ref]$mc2)
  $outPath=Join-Path $OutDir ($r.Name+'.wav')
  New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
  [FN]::Write($outPath,$final,$r.Rate)
  $results += [pscustomobject]@{
    Name=$r.Name
    GainDb=[Math]::Round(20*[Math]::Log10($best),2)
    PeakPct=[Math]::Round(100.0*[FN]::MaxAbs($final)/32767.0,2)
    AtFs=[FN]::AtFs($final)
    GatedPost=[Math]::Round([FN]::Gated($final,$r.Rate),5)
    MeanAbs=[Math]::Round([FN]::MeanAbs($final),0)
    TouchPct=[Math]::Round(100.0*$t2/$r.S.Length,2)
    MaxCutDb=[Math]::Round($mc2,2)
  }
}

Write-Host ("target gated RMS {0:N5}; solved per clip; knee {1:P0} ceiling {2:P2}" -f $Target,$Knee,$Ceil)
Write-Host ""
$results | Format-Table Name,GainDb,PeakPct,AtFs,GatedPost,MeanAbs,TouchPct,MaxCutDb -AutoSize

$g=($results.GatedPost|Measure-Object -Average).Average
$spread=($results.GatedPost|Measure-Object -Maximum).Maximum/($results.GatedPost|Measure-Object -Minimum).Minimum
Write-Host ("  post-solve sibling spread : {0:N4}x  ({1:N3} dB)   [was 1.136x after a single global pass]" -f $spread,(20*[Math]::Log10($spread)))
Write-Host ("  set gated RMS             : {0:N5}  (target {1:N5}, err {2:+0.000}%)" -f $g,$Target,(100.0*($g-$Target)/$Target))
Write-Host ("  total full-scale samples  : {0}" -f (($results.AtFs|Measure-Object -Sum).Sum))
Write-Host ("  max peak                  : {0:N2}% FS" -f (($results.PeakPct|Measure-Object -Maximum).Maximum))
Write-Host ("  gain range applied        : {0:N2} .. {1:N2} dB" -f (($results.GainDb|Measure-Object -Minimum).Minimum),(($results.GainDb|Measure-Object -Maximum).Maximum))
"RESULT: SOLVED"

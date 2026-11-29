# eva-pace.ps1 - the honest, defensible measurement of "does it sound like a robot".
#
# Why not spectral shape: formant-synthesised speech has a spectral envelope very close to a human
# saying the same words - it is built from formant models. That is exactly why spectral metrics
# UNDERSTATE how robotic it sounds. The cue a listener actually uses is PROSODY: how speech rate,
# pitch and loudness move. espeak is famous for being flat and evenly paced.
#
# Measured here:
#   * articulation time  = duration of the voiced region (>= 10% of peak envelope), i.e. how long
#     the words actually take, excluding leading/trailing silence. This is directly comparable to a
#     human saying the same phrase.
#   * syllables/sec      = an independent estimate from envelope peaks, no text needed.
#   * F0 range           = 5th-95th percentile of the frame-wise pitch, in semitones. A human
#     speaking a short imperative moves 4-8 semitones; formant synthesis with fixed pitch moves ~0.
#
# Self-test proves the F0-range probe and the articulation probe can each fire.
param([switch]$SelfTest)
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent

Add-Type -TypeDefinition @'
using System;
public class Pace {
  public static double[] Read(string path, out int rate){
    byte[] b = System.IO.File.ReadAllBytes(path);
    rate=0; int ch=0; int dataOff=-1,dataLen=0,fmtOff=-1,p=12;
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
    for(int i=0;i<frames;i++){
      double a=0;
      for(int c=0;c<ch;c++) a+=BitConverter.ToInt16(b,dataOff+(i*ch+c)*2)/32768.0;
      m[i]=a/ch;
    }
    return m;
  }
  // amplitude envelope at 5 ms
  public static double[] Env(double[] x,int rate){
    int w=(int)(0.005*rate); if(w<4) w=4;
    int n=x.Length/w;
    double[] e=new double[n];
    for(int k=0;k<n;k++){
      double a=0;
      for(int i=0;i<w;i++) a+=x[k*w+i]*x[k*w+i];
      e[k]=Math.Sqrt(a/w);
    }
    return e;
  }
  // articulation span: first..last index where envelope >= 10% of its max
  public static double[] Span(double[] env,int rate){
    int w=(int)(0.005*rate); if(w<1) w=1;
    double mx=0; for(int i=0;i<env.Length;i++) if(env[i]>mx) mx=env[i];
    if(mx<=0) return new double[]{0,0};
    double th=mx*0.10;
    int a=-1,b=-1;
    for(int i=0;i<env.Length;i++){ if(env[i]>=th){ a=i; break; } }
    for(int i=env.Length-1;i>=0;i--){ if(env[i]>=th){ b=i; break; } }
    if(a<0||b<0) return new double[]{0,0};
    return new double[]{ a*(double)w/rate, (b+1)*(double)w/rate };
  }
  // syllable estimate: peaks in the smoothed envelope above 40% of max, min gap 90 ms
  public static int Peaks(double[] env,int rate){
    int w=(int)(0.005*rate); if(w<1) w=1;
    double mx=0; for(int i=0;i<env.Length;i++) if(env[i]>mx) mx=env[i];
    if(mx<=0) return 0;
    double th=mx*0.40;
    int minGap=(int)(0.09*rate/w);
    int count=0, last=-999;
    for(int i=1;i<env.Length-1;i++){
      if(env[i]>=th && env[i]>=env[i-1] && env[i]>env[i+1]){
        if(i-last>=minGap){ count++; last=i; }
      }
    }
    return count;
  }
  // frame-wise autocorrelation pitch, 25 ms / 10 ms hop, 70-400 Hz
  // frame-wise autocorrelation pitch, 25 ms / 10 ms hop, 70-400 Hz.
  // OCTAVE FIX: a raw argmax picks 2*period as often as period (a 150 Hz tone reads as 75 Hz, an
  // error of exactly 12 semitones). We take the SHORTEST lag whose normalised correlation reaches
  // 85% of the best peak, which resolves the octave correctly without a floating threshold.
  public static double[] F0(double[] x,int rate){
    int w=(int)(0.025*rate), hop=(int)(0.010*rate);
    int lo=(int)(rate/400.0), hi=(int)(rate/70.0);
    var list=new System.Collections.Generic.List<double>();
    if(hi+w > x.Length) return list.ToArray();
    double[] ac=new double[hi+2];
    for(int off=0; off+w+hi < x.Length; off+=hop){
      double e=0; for(int i=0;i<w;i++) e+=x[off+i]*x[off+i];
      double rmsOff=Math.Sqrt(e/w);
      if(rmsOff < 1e-3) continue;
      double best=0;
      for(int lag=lo;lag<=hi;lag++){
        double s=0, e1=0, e2=0;
        for(int i=0;i<w;i++){
          s+=x[off+i]*x[off+i+lag];
          e1+=x[off+i]*x[off+i];
          e2+=x[off+i+lag]*x[off+i+lag];
        }
        double denom=Math.Sqrt(e1*e2);
        double n = denom>0 ? s/denom : 0;
        ac[lag]=n;
        if(n>best) best=n;
      }
      if(best<=0.3) continue;                 // unvoiced / noise
      int chosen=0;
      for(int lag=lo;lag<=hi;lag++){
        if(ac[lag] >= 0.85*best && ac[lag]>=ac[lag-1] && ac[lag]>=ac[lag+1]){ chosen=lag; break; }
      }
      if(chosen==0){
        for(int lag=lo;lag<=hi;lag++){ if(ac[lag]==best){ chosen=lag; break; } }
      }
      if(chosen>0) list.Add(rate/(double)chosen);
    }
    return list.ToArray();
  }
}
'@

function Semis([double]$f1,[double]$f2){
  if($f1 -le 0 -or $f2 -le 0){ return 0.0 }
  return 12.0*[Math]::Log($f2/$f1,2)
}

if($SelfTest){
  $ok=$true
  $rate=22050
  # A: flat-pitch tone -> F0 range ~0 semitones. A pitch-swept tone -> clearly non-zero.
  $n=$rate
  $flat=New-Object double[] $n
  for($i=0;$i -lt $n;$i++){ $flat[$i]=0.3*[Math]::Sin(2*[Math]::PI*150.0*$i/$rate) }
  $sweep=New-Object double[] $n
  $ph=0.0
  for($i=0;$i -lt $n;$i++){
    $f = 150.0 + 60.0*[Math]::Sin(2*[Math]::PI*2.0*$i/$rate)
    $ph += 2*[Math]::PI*$f/$rate
    $sweep[$i]=0.3*[Math]::Sin($ph)
  }
  $f1=[Pace]::F0($flat,$rate)
  $f2=[Pace]::F0($sweep,$rate)
  $r1=0.0; $r2=0.0
  if($f1.Length -gt 5){
    $s1=$f1|Sort-Object
    $r1=Semis $s1[[int]($s1.Count*0.05)] $s1[[int]($s1.Count*0.95)]
  }
  if($f2.Length -gt 5){
    $s2=$f2|Sort-Object
    $r2=Semis $s2[[int]($s2.Count*0.05)] $s2[[int]($s2.Count*0.95)]
  }
  if($r1 -gt 1.5){ "  FAIL A: flat 150 Hz tone measured $([Math]::Round($r1,2)) semitones of pitch movement"; $ok=$false }
  else { "  PASS A: flat tone F0 range = $([Math]::Round($r1,2)) semitones" }
  if($r2 -lt 1.5){ "  FAIL B: pitch sweep not detected ($([Math]::Round($r2,2)) semitones)"; $ok=$false }
  else { "  PASS B: pitch sweep F0 range = $([Math]::Round($r2,2)) semitones" }
  # C: articulation span excludes leading silence
  $pad=New-Object double[] ($rate*2)
  for($i=[int]($rate*0.5);$i -lt [int]($rate*1.0);$i++){ $pad[$i]=0.3*[Math]::Sin(2*[Math]::PI*200.0*$i/$rate) }
  $env=[Pace]::Env($pad,$rate)
  $sp=[Pace]::Span($env,$rate)
  $dur=$sp[1]-$sp[0]
  if([Math]::Abs($dur-0.5) -gt 0.05){ "  FAIL C: 0.5 s burst measured $([Math]::Round($dur,3)) s"; $ok=$false }
  else { "  PASS C: 0.5 s burst inside 2 s of silence measured $([Math]::Round($dur,3)) s" }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

$ourDir = Join-Path $root 'mod\uk\Data\Audio\Speech\English'
$refDir = Join-Path $root 'mod\work\audio\exv-ref\Data\Audio\Sounds\English'

function Stat1([string]$path){
  $rate=0
  $x=[Pace]::Read($path,[ref]$rate)
  $env=[Pace]::Env($x,$rate)
  $sp=[Pace]::Span($env,$rate)
  $art=$sp[1]-$sp[0]
  $peaks=[Pace]::Peaks($env,$rate)
  $f0=[Pace]::F0($x,$rate)
  $rng=0.0
  if($f0.Length -gt 5){
    $s=$f0|Sort-Object
    $rng=Semis $s[[int]($s.Count*0.05)] $s[[int]($s.Count*0.95)]
  }
  $rate2 = if($art -gt 0.05){ $peaks/$art } else { 0 }
  return [pscustomobject]@{ Total=[Math]::Round($x.Length/[double]$rate,2); Art=[Math]::Round($art,2); Syl=$peaks; SylRate=[Math]::Round($rate2,2); F0r=[Math]::Round($rng,2) }
}

function Report([string]$label,[string]$dir){
  Write-Host ""
  Write-Host "=== $label ==="
  $rows=New-Object System.Collections.ArrayList
  foreach($f in (Get-ChildItem $dir -Filter *.wav)){ [void]$rows.Add((Stat1 $f.FullName)) }
  Write-Host ("  clips: {0}" -f $rows.Count)
  Write-Host ("  articulation time  mean {0:0.00}s   median {1:0.00}s" -f (($rows|Measure-Object Art -Average).Average), (($rows|Sort-Object Art)[[int]($rows.Count/2)].Art))
  Write-Host ("  syllables/sec      mean {0:0.00}" -f (($rows|Measure-Object SylRate -Average).Average))
  Write-Host ("  F0 range (p5-p95)  mean {0:0.00} semitones" -f (($rows|Measure-Object F0r -Average).Average))
  $fr = $rows | Sort-Object F0r
  Write-Host ("  F0 range  p10/p50/p90: {0:0.00} / {1:0.00} / {2:0.00}#" -f $fr[[int]($fr.Count*0.1)].F0r,$fr[[int]($fr.Count*0.5)].F0r,$fr[[int]($fr.Count*0.9)].F0r)
}

Write-Host "=== PACE / PROSODY ==="
Report 'Ukraine EVA (ours)' $ourDir
Report 'Retail GLA EVA (reference)' $refDir
Write-Host ""
Write-Host "RESULT: MEASURED"

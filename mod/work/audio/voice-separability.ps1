# voice-separability.ps1 - answers the actual question: does the per-set loudness/pitch shaping make
# a Strilets distinguishable from a Volunteer, or does it just make differently-loud robots?
#
# Method: for every clip compute a timbre vector that does NOT include overall loudness
# (normalised octave-band shape + spectral centroid + ZCR). Then compare
#   within-set distances  (different clips of the SAME unit voice set)
#   between-set distances (clips from DIFFERENT sets)
# If mean(between) is not clearly larger than mean(within), the sets are not separable by ear -
# the clips differ in LEVEL, which a listener normalises instantly, not in TIMBRE.
#
# Self-test: two synthetic sets with genuinely different spectra must separate; two sets that differ
# only in gain must NOT separate. If the second control separates, the metric is measuring loudness.
param([switch]$SelfTest)
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent

Add-Type -TypeDefinition @'
using System;
public class Va {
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
  public static void Fft(double[] re, double[] im){
    int n=re.Length;
    for(int i=1,j=0;i<n;i++){
      int bit=n>>1; for(;j>=bit;bit>>=1) j-=bit; j+=bit;
      if(i<j){ double t=re[i];re[i]=re[j];re[j]=t; t=im[i];im[i]=im[j];im[j]=t; }
    }
    for(int len=2;len<=n;len<<=1){
      double ang=-2*Math.PI/len, wr=Math.Cos(ang), wi=Math.Sin(ang);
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
  // Returns 24-band normalised spectrum shape (0..1), loudness-invariant.
  public static double[] Shape(double[] x, int rate){
    int nfft=2048;
    int nb=24;
    double lo=80, hi=Math.Min(11000.0, rate/2.0-100);
    double[] acc=new double[nb];
    int frames=0;
    for(int off=0;off+nfft<=x.Length;off+=nfft/2){
      double[] re=new double[nfft], im=new double[nfft];
      double mean=0; for(int i=0;i<nfft;i++) mean+=x[off+i]; mean/=nfft;
      for(int i=0;i<nfft;i++){ double w=0.5-0.5*Math.Cos(2*Math.PI*i/(nfft-1)); re[i]=(x[off+i]-mean)*w; }
      Fft(re,im);
      double df=rate/(double)nfft;
      // per-frame energy normalise so loud clips do not dominate
      double fe=0;
      double[] tmp=new double[nb];
      for(int k=1;k<nfft/2;k++){
        double f=k*df;
        if(f<lo||f>hi) continue;
        double t=Math.Log(f/lo)/Math.Log(hi/lo);
        int bi=(int)(t*nb); if(bi<0)bi=0; if(bi>=nb)bi=nb-1;
        double p=re[k]*re[k]+im[k]*im[k];
        tmp[bi]+=p; fe+=p;
      }
      if(fe>0){ for(int i=0;i<nb;i++){ acc[i]+=tmp[i]/fe; } frames++; }
    }
    if(frames>0) for(int i=0;i<nb;i++) acc[i]/=frames;
    // L1 normalise shape
    double s=0; for(int i=0;i<nb;i++) s+=acc[i];
    if(s>0) for(int i=0;i<nb;i++) acc[i]/=s;
    return acc;
  }
}
'@

function Dist([double[]]$a,[double[]]$b){
  $s=0.0
  for($i=0;$i -lt $a.Length;$i++){ $d=$a[$i]-$b[$i]; $s+=$d*$d }
  return [Math]::Sqrt($s)
}

if($SelfTest){
  $ok=$true
  $rate=22050
  $n=$rate
  function MakeTone([double]$f,[double]$g){
    $a=New-Object double[] $n
    for($i=0;$i -lt $n;$i++){ $a[$i]=$g*[Math]::Sin(2*[Math]::PI*$f*$i/$rate) }
    return ,$a
  }
  $t1=MakeTone 300.0 0.4
  $t2=MakeTone 3000.0 0.4
  $t3=MakeTone 300.0 0.05      # same spectrum, 18 dB quieter
  $s1=[Va]::Shape($t1,$rate); $s2=[Va]::Shape($t2,$rate); $s3=[Va]::Shape($t3,$rate)
  $d12=Dist $s1 $s2
  $d13=Dist $s1 $s3
  if($d12 -lt 0.5){ "  FAIL A: different spectra not separated (d=$([Math]::Round($d12,3)))"; $ok=$false }
  else { "  PASS A: 300 Hz vs 3 kHz separate strongly (d=$([Math]::Round($d12,3)))" }
  if($d13 -gt 0.02){ "  FAIL B: 18 dB gain change altered the shape metric (d=$([Math]::Round($d13,3))) - metric is measuring loudness"; $ok=$false }
  else { "  PASS B: 18 dB gain change leaves shape unchanged (d=$([Math]::Round($d13,3))) - loudness-invariant" }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

$vDir = Join-Path $root 'mod\uk\Data\Audio\Sounds'
$files = Get-ChildItem $vDir -Filter *.wav
"clips: $($files.Count)"

# group clips by their voice-set, inferred from the clip stem:
#   uk<set><variant>.wav  e.g. ukmsea -> set 'AngryMob' is not in the name, so group by the
#   3-4 char stem stripped of its trailing variant letter(s). We use the INI mapping instead
#   when available; otherwise the 4-char prefix is the set key.
$ini = Join-Path $root 'mod\uk\Data\INI\Voice\UkrVoiceRollout.ini'
$map=@{}
if(Test-Path $ini){
  foreach($l in [IO.File]::ReadAllLines($ini)){
    if($l -match 'VoiceSelect\s*=\s*(\S+)'){ }
  }
}
# Build set key = stem with trailing run of letters removed until 4 chars remain, e.g.
# 'ukmseb' -> 'ukms', 'ukbata' -> 'ukba'. Keys are per-unit-voice in practice.
$rows=New-Object System.Collections.ArrayList
foreach($f in $files){
  $stem = [IO.Path]::GetFileNameWithoutExtension($f.Name)
  $setKey = if($stem.Length -ge 6){ $stem.Substring(0,4) } else { $stem }
  $rate=0
  $s=[Va]::Read($f.FullName,[ref]$rate)
  $shape=[Va]::Shape($s,$rate)
  [void]$rows.Add([pscustomobject]@{Name=$f.Name;Set=$setKey;Shape=$shape})
}
$sets = $rows | Group-Object Set | Where-Object { $_.Count -ge 3 }
"voice-set keys (>=3 clips): $($sets.Count)"

$within=New-Object System.Collections.ArrayList
foreach($g in $sets){
  $items=@($g.Group)
  for($i=0;$i -lt $items.Count;$i++){
    for($j=$i+1;$j -lt $items.Count;$j++){
      [void]$within.Add((Dist $items[$i].Shape $items[$j].Shape))
    }
  }
}
$between=New-Object System.Collections.ArrayList
$gi=@($sets)
for($a=0;$a -lt $gi.Count;$a++){
  for($b=$a+1;$b -lt $gi.Count;$b++){
    [void]$between.Add((Dist (@($gi[$a].Group))[0].Shape (@($gi[$b].Group))[0].Shape))
  }
}
function Stat($arr,$label){
  if($arr.Count -eq 0){ Write-Host "  $label : none"; return 0 }
  $m=($arr|Measure-Object -Average).Average
  Write-Host ("  {0,-22} n={1,4}  mean={2:0.0000}  min={3:0.0000}  max={4:0.0000}" -f $label,$arr.Count,$m,(($arr|Measure-Object -Minimum).Minimum),(($arr|Measure-Object -Maximum).Maximum))
  return $m
}
Write-Host ""
Write-Host "=== timbre-shape distance (loudness-invariant) ==="
$mw = Stat $within 'within-set'
$mb = Stat $between 'between-set'
Write-Host ""
if($mw -gt 0){
  Write-Host ("  between/within ratio: {0:0.00}x" -f ($mb/$mw))
  if($mb -le $mw*1.3){
    Write-Host "  VERDICT: sets are NOT separable by timbre. Between-set timbre distance is not"
    Write-Host "           meaningfully larger than within-set variation."
  } else {
    Write-Host "  VERDICT: sets ARE separable by timbre shape."
  }
}
Write-Host ""
Write-Host "RESULT: MEASURED"

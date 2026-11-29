# voice-separability2.ps1 - the same separability question, but grouped by the AUTHORITATIVE mapping:
# the AudioEvent names in UkrVoiceRollout.ini. 'UkrStriletsVoiceSelect' vs 'UkrVolunteerVoiceSelect'
# is a real distinction between units; my earlier 4-char stem guess was not.
#
# Metric: loudness-invariant 24-band spectral shape distance.
#   within-set  = different clips of the SAME unit's voice (e.g. uksta vs ukstb)
#   between-set = clips from different UNITS, compared within the SAME event class
#                 (Select-vs-Select), so we are not measuring "attack is louder than select".
# This is the test that decides distinguishable vs differently-loud robots.
param([switch]$SelfTest)
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent

Add-Type -TypeDefinition @'
using System;
public class Vb {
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
  public static double[] Shape(double[] x, int rate){
    int nfft=2048, nb=24;
    double lo=80, hi=Math.Min(11000.0, rate/2.0-100);
    double[] acc=new double[nb]; int frames=0;
    for(int off=0;off+nfft<=x.Length;off+=nfft/2){
      double[] re=new double[nfft], im=new double[nfft];
      double mean=0; for(int i=0;i<nfft;i++) mean+=x[off+i]; mean/=nfft;
      for(int i=0;i<nfft;i++){ double w=0.5-0.5*Math.Cos(2*Math.PI*i/(nfft-1)); re[i]=(x[off+i]-mean)*w; }
      Fft(re,im);
      double df=rate/(double)nfft;
      double[] tmp=new double[nb]; double fe=0;
      for(int k=1;k<nfft/2;k++){
        double f=k*df;
        if(f<lo||f>hi) continue;
        double t=Math.Log(f/lo)/Math.Log(hi/lo);
        int bi=(int)(t*nb); if(bi<0)bi=0; if(bi>=nb)bi=nb-1;
        double p=re[k]*re[k]+im[k]*im[k];
        tmp[bi]+=p; fe+=p;
      }
      if(fe>0){ for(int i=0;i<nb;i++) acc[i]+=tmp[i]/fe; frames++; }
    }
    if(frames>0) for(int i=0;i<nb;i++) acc[i]/=frames;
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
  $rate=22050; $n=$rate
  function Tone([double]$f,[double]$g){
    $a=New-Object double[] $n
    for($i=0;$i -lt $n;$i++){ $a[$i]=$g*[Math]::Sin(2*[Math]::PI*$f*$i/$rate) }
    return ,$a
  }
  $t1=Tone 300.0 0.4; $t2=Tone 3000.0 0.4; $t3=Tone 300.0 0.04
  $s1=[Vb]::Shape($t1,$rate); $s2=[Vb]::Shape($t2,$rate); $s3=[Vb]::Shape($t3,$rate)
  if((Dist $s1 $s2) -lt 0.5){ '  FAIL A: spectra not separated'; $ok=$false } else { "  PASS A: 300 Hz vs 3 kHz d=$([Math]::Round((Dist $s1 $s2),3))" }
  if((Dist $s1 $s3) -gt 0.02){ '  FAIL B: metric tracks loudness'; $ok=$false } else { "  PASS B: 20 dB gain change d=$([Math]::Round((Dist $s1 $s3),3)) - loudness-invariant" }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

# --- authoritative mapping: AudioEvent -> clip list ---
$ini = Join-Path $root 'mod\uk\Data\INI\Voice\UkrVoiceRollout.ini'
if(-not (Test-Path $ini)){ throw "no $ini" }
$ev=New-Object System.Collections.ArrayList
$cur=$null
foreach($l in [IO.File]::ReadAllLines($ini)){
  if($l -match '^AudioEvent\s+(\S+)'){ $cur=$Matches[1]; continue }
  if($cur -and $l -match '^\s+Sounds\s*=\s*(.+)$'){
    $clips = ($Matches[1].Trim() -split '\s+') | Where-Object { $_ }
    [void]$ev.Add([pscustomobject]@{Event=$cur;Clips=$clips})
    $cur=$null
  }
}
Write-Host "AudioEvents with Sounds: $($ev.Count)"

$vDir = Join-Path $root 'mod\uk\Data\Audio\Sounds'
$cache=@{}
function GetShape([string]$name){
  if($script:cache.ContainsKey($name)){ return $script:cache[$name] }
  $p = Join-Path $vDir ($name + '.wav')
  if(-not (Test-Path $p)){ return $null }
  $rate=0
  $s=[Vb]::Read($p,[ref]$rate)
  $sh=[Vb]::Shape($s,$rate)
  $script:cache[$name]=$sh
  return $sh
}

# unit key = event name with the Voice<Class> suffix and Ukr prefix removed
$within=New-Object System.Collections.ArrayList
$between=New-Object System.Collections.ArrayList
$byClass=@{}
foreach($e in $ev){
  if($e.Clips.Count -lt 2){ continue }
  $shapes=@()
  foreach($c in $e.Clips){ $sh=GetShape $c; if($sh){ $shapes += ,$sh } }
  for($i=0;$i -lt $shapes.Count;$i++){
    for($j=$i+1;$j -lt $shapes.Count;$j++){ [void]$within.Add((Dist $shapes[$i] $shapes[$j])) }
  }
}
# between-unit: same event CLASS (Select/Move/Attack/Fear), different unit
foreach($e in $ev){
  if($e.Event -match '^Ukr(.+?)Voice(\w+)$'){
    $unit=$Matches[1]; $cls=$Matches[2]
    if(-not $byClass.ContainsKey($cls)){ $byClass[$cls]=New-Object System.Collections.ArrayList }
    $sh=GetShape $e.Clips[0]
    if($sh){ [void]$byClass[$cls].Add([pscustomobject]@{Unit=$unit;Shape=$sh}) }
  }
}
foreach($cls in $byClass.Keys){
  $arr=@($byClass[$cls])
  for($a=0;$a -lt $arr.Count;$a++){
    for($b=$a+1;$b -lt $arr.Count;$b++){
      [void]$between.Add((Dist $arr[$a].Shape $arr[$b].Shape))
    }
  }
}
Write-Host ""
Write-Host "=== timbre-shape distance (loudness-invariant, authoritative grouping) ==="
function Stat2($arr,$label){
  if($arr.Count -eq 0){ Write-Host "  $label : none"; return 0.0 }
  $m=($arr|Measure-Object -Average).Average
  Write-Host ("  {0,-30} n={1,4}  mean={2:0.0000}" -f $label,$arr.Count,$m)
  return $m
}
$mw = Stat2 $within 'within a voice (same event)'
$mb = Stat2 $between 'between units (same event class)'
Write-Host ""
if($mw -gt 0){
  $ratio = $mb/$mw
  Write-Host ("  between/within ratio: {0:0.00}x" -f $ratio)
  if($ratio -lt 1.3){
    Write-Host "  VERDICT: NOT separable by timbre. Different units sit closer together than two"
    Write-Host "           takes of the same line. The difference a player hears is loudness and"
    Write-Host "           pace, not voice character."
  } else {
    Write-Host "  VERDICT: separable by timbre shape."
  }
}
Write-Host ""
Write-Host "RESULT: MEASURED"

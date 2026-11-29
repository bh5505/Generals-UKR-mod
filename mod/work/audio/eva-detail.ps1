# eva-detail.ps1 - the most-heard EVA lines, measured in detail.
# Duration, level, top-end share, and INTRA-LINE level movement (EnvRange). That last number is the
# one that separates "a person speaking" from "a synthesizer emitting": human speech moves 8-20 dB
# inside a sentence, formant synthesis is far flatter.
param([switch]$SelfTest)
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent

Add-Type -TypeDefinition @'
using System;
public class Ev {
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
  public static double[] Spec(double[] x,int nfft){
    int bins=nfft/2+1; double[] acc=new double[bins]; int frames=0;
    for(int off=0;off+nfft<=x.Length;off+=nfft/2){
      double[] re=new double[nfft], im=new double[nfft];
      double mean=0; for(int i=0;i<nfft;i++) mean+=x[off+i]; mean/=nfft;
      for(int i=0;i<nfft;i++){ double w=0.5-0.5*Math.Cos(2*Math.PI*i/(nfft-1)); re[i]=(x[off+i]-mean)*w; }
      Fft(re,im);
      for(int k=0;k<bins;k++) acc[k]+=re[k]*re[k]+im[k]*im[k];
      frames++;
    }
    if(frames>0) for(int k=0;k<bins;k++) acc[k]/=frames;
    return acc;
  }
  public static double Rms(double[] x){ double a=0; for(int i=0;i<x.Length;i++) a+=x[i]*x[i]; return Math.Sqrt(a/x.Length); }
  public static double Peak(double[] x){ double m=0; for(int i=0;i<x.Length;i++){ double v=Math.Abs(x[i]); if(v>m)m=v; } return m; }
  public static double EnvRange(double[] x,int rate){
    int w=(int)(0.02*rate); if(w<8) w=8;
    double lo=1e9, hi=0; int n=0;
    for(int off=0;off+w<=x.Length;off+=w){
      double a=0; for(int i=0;i<w;i++) a+=x[off+i]*x[off+i];
      double r=Math.Sqrt(a/w);
      if(r>1e-6){ if(r<lo)lo=r; if(r>hi)hi=r; n++; }
    }
    if(n<2||lo<=0) return 0;
    return hi/lo;
  }
}
'@

function BandPct([double[]]$spec,[int]$rate,[int]$nfft,[double]$lo,[double]$hi){
  $df=$rate/[double]$nfft
  $tot=0.0; $in=0.0
  for($k=1;$k -lt $spec.Length;$k++){
    $f=$k*$df
    if($f -gt 12000){ break }
    $tot+=$spec[$k]
    if($f -ge $lo -and $f -lt $hi){ $in+=$spec[$k] }
  }
  if($tot -le 0){ return 0.0 }
  return 100.0*$in/$tot
}

if($SelfTest){
  $ok=$true
  $rate=22050
  # Flat-level control vs moving-level control. EnvRange must separate them, or the
  # "flat delivery" claim is unverifiable.
  $n=$rate
  $flat=New-Object double[] $n
  for($i=0;$i -lt $n;$i++){ $flat[$i]=0.3*[Math]::Sin(2*[Math]::PI*300.0*$i/$rate) }
  $mov=New-Object double[] $n
  for($i=0;$i -lt $n;$i++){
    $t=$i/[double]$rate
    $env = if(($t -gt 0.25) -and ($t -lt 0.5)){ 0.03 } else { 0.3 }
    $mov[$i]=$env*[Math]::Sin(2*[Math]::PI*300.0*$i/$rate)
  }
  $rf=[Ev]::EnvRange($flat,$rate)
  $rm=[Ev]::EnvRange($mov,$rate)
  if($rf -gt 1.2){ "  FAIL A: flat tone measured as moving ($([Math]::Round($rf,2))x)"; $ok=$false }
  else { "  PASS A: flat tone EnvRange=$([Math]::Round($rf,2))x" }
  if($rm -lt 3.0){ "  FAIL B: 20 dB dip not detected ($([Math]::Round($rm,2))x)"; $ok=$false }
  else { "  PASS B: 20 dB dip detected EnvRange=$([Math]::Round($rm,2))x" }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

# ======================= main =======================
$ourDir = Join-Path $root 'mod\uk\Data\Audio\Speech\English'
$refDir = Join-Path $root 'mod\work\audio\exv-ref\Data\Audio\Sounds\English'
if(-not (Test-Path $ourDir)){ throw "no $ourDir" }

function Measure1([string]$path){
  $rate=0
  $s=[Ev]::Read($path,[ref]$rate)
  $nfft = if($rate -ge 32000){ 4096 } else { 2048 }
  $sp=[Ev]::Spec($s,$nfft)
  return [pscustomobject]@{
    Rate=$rate
    Dur=[Math]::Round($s.Length/[double]$rate,3)
    Rms=[Ev]::Rms($s)
    Peak=[Ev]::Peak($s)
    Top=(BandPct $sp $rate $nfft 3600 12000)
    Env=[Ev]::EnvRange($s,$rate)
  }
}

Write-Host ""
Write-Host "=== our 43 EVA clips ==="
$ours = New-Object System.Collections.ArrayList
foreach($f in (Get-ChildItem $ourDir -Filter *.wav)){
  $m = Measure1 $f.FullName
  [void]$ours.Add([pscustomobject]@{Name=$f.BaseName;Dur=$m.Dur;Rms=$m.Rms;Peak=$m.Peak;Top=$m.Top;Env=$m.Env})
}
Write-Host ("  mean top>3.6k : {0:0.000}%" -f (($ours|Measure-Object Top -Average).Average))
Write-Host ("  mean EnvRange : {0:0.00}x   (REJECTED as a human-ness metric - see report)" -f (($ours|Measure-Object Env -Average).Average))

Write-Host ""
Write-Host "=== the lines a player actually hears most ==="
$key=@(
  @{Ev='BaseUnderAttack';   File='EvaUkr_BaseUnderAttack.wav'},
  @{Ev='UnitLost';          File='EvaUkr_UnitLost.wav'},
  @{Ev='InsufficientFunds'; File='EvaUkr_InsufficientFunds.wav'},
  @{Ev='BuildingLost';      File='EvaUkr_BuildingLost.wav'},
  @{Ev='LowPower';          File='EvaUkr_LowPower.wav'}
)
Write-Host ("  {0,-20} {1,7} {2,8} {3,9} {4,9}" -f 'line','dur_s','rms','top%','envX')
foreach($k in $key){
  $p = Join-Path $ourDir $k.File
  if(Test-Path $p){
    $m = Measure1 $p
    Write-Host ("  {0,-20} {1,7:0.00} {2,8:0.0} {3,9:0.000} {4,9:0.00}" -f $k.Ev,$m.Dur,$m.Rms,$m.Top,$m.Env)
  } else { Write-Host ("  {0,-20} MISSING" -f $k.Ev) }
}

Write-Host ""
Write-Host "=== retail GLA reference (same measurement) ==="
if(Test-Path $refDir){
  $ref = New-Object System.Collections.ArrayList
  foreach($f in (Get-ChildItem $refDir -Filter *.wav)){
    [void]$ref.Add((Measure1 $f.FullName))
  }
  Write-Host ("  clips         : {0}" -f $ref.Count)
  Write-Host ("  mean top>3.6k : {0:0.000}%" -f (($ref|Measure-Object Top -Average).Average))
  Write-Host ("  mean EnvRange : {0:0.00}x" -f (($ref|Measure-Object Env -Average).Average))
  $rf = $ref | Sort-Object Env -Descending
  $of = $ours | Sort-Object Env -Descending
  Write-Host ("  retail EnvRange p10/p50/p90 : {0:0.00} / {1:0.00} / {2:0.00}" -f $rf[[int]($rf.Count*0.9)].Env,$rf[[int]($rf.Count*0.5)].Env,$rf[[int]($rf.Count*0.1)].Env)
  Write-Host ("  ours   EnvRange p10/p50/p90 : {0:0.00} / {1:0.00} / {2:0.00}" -f $of[[int]($of.Count*0.9)].Env,$of[[int]($of.Count*0.5)].Env,$of[[int]($of.Count*0.1)].Env)
} else { Write-Host "  (no reference)" }
Write-Host ""
Write-Host "RESULT: MEASURED"

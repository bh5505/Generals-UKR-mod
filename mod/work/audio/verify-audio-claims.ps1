# verify-audio-claims.ps1 - INDEPENDENT re-measurement of the round-6 audio numbers, on the CURRENT
# shipped files, against the retail GLA reference measured the same way.
# Round 6 claimed: EVA 0.12% >3.6kHz vs retail 0.98% (8.4x); unit voices 0 duplicated, 1.607x spread.
# Every number below is re-derived here. A self-test proves the measurement can detect the difference
# it claims to measure (a 300 Hz tone vs a 5 kHz tone), so a green result means something.
param([switch]$SelfTest)
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent

Add-Type -TypeDefinition @'
using System;
public class WavM {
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
  public static double ZeroCross(double[] x){
    int c=0; for(int i=1;i<x.Length;i++){ if((x[i-1]<0&&x[i]>=0)||(x[i-1]>=0&&x[i]<0)) c++; }
    return (double)c/x.Length;
  }
}
'@

function BandShare([double[]]$spec,[int]$rate,[int]$nfft,[double]$lo,[double]$hi){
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

function MeasureSet([string]$dir,[switch]$Recurse){
  $files = if($Recurse){ Get-ChildItem $dir -Filter *.wav -Recurse -ErrorAction SilentlyContinue }
           else { Get-ChildItem $dir -Filter *.wav -ErrorAction SilentlyContinue }
  $out = New-Object System.Collections.ArrayList
  foreach($f in $files){
    $rate=0
    $s=[WavM]::Read($f.FullName,[ref]$rate)
    $nfft = if($rate -ge 32000){ 4096 } else { 2048 }
    $sp=[WavM]::Spec($s,$nfft)
    [void]$out.Add([pscustomobject]@{
      Name=$f.Name
      Dur=[Math]::Round($s.Length/[double]$rate,3)
      Rms=[WavM]::Rms($s)
      Zcr=[WavM]::ZeroCross($s)
      Top=(BandShare $sp $rate $nfft 3600 12000)
      Nasal=(BandShare $sp $rate $nfft 600 1200)
    })
  }
  return ,$out
}

function Summarise([string]$label,$rows){
  Write-Host ""
  Write-Host "=== $label ==="
  if($rows.Count -eq 0){ Write-Host "  (empty)"; return }
  $topAvg = ($rows | Measure-Object -Property Top -Average).Average
  $nasAvg = ($rows | Measure-Object -Property Nasal -Average).Average
  $d = $rows | Sort-Object Dur
  $rv = $rows | ForEach-Object { $_.Rms } | Where-Object { $_ -gt 0 }
  $spread = 0.0
  if($rv.Count -gt 1){ $spread = ($rv | Measure-Object -Maximum).Maximum / [Math]::Max(1e-9,($rv | Measure-Object -Minimum).Minimum) }
  Write-Host "  clips              : $($rows.Count)"
  Write-Host "  mean % above 3.6k  : $([Math]::Round($topAvg,3))"
  Write-Host "  mean 600-1200 Hz   : $([Math]::Round($nasAvg,1))%"
  Write-Host "  duration range     : $($d[0].Dur)s .. $($d[-1].Dur)s"
  Write-Host "  RMS spread         : $([Math]::Round($spread,3))x"
  return [pscustomobject]@{ Top=$topAvg; Nasal=$nasAvg; Spread=$spread; Count=$rows.Count }
}

if($SelfTest){
  $ok=$true
  # The band-share probe must separate a bright tone from a dull one. If it cannot, the whole
  # "8.4x less top end" claim is unverifiable.
  $rate=22050
  $n=$rate
  $hi=New-Object double[] $n; $lo=New-Object double[] $n
  for($i=0;$i -lt $n;$i++){
    $hi[$i]=0.4*[Math]::Sin(2*[Math]::PI*5000.0*$i/$rate)
    $lo[$i]=0.4*[Math]::Sin(2*[Math]::PI*300.0*$i/$rate)
  }
  $sh=[WavM]::Spec($hi,2048); $sl=[WavM]::Spec($lo,2048)
  $ph=BandShare $sh $rate 2048 3600 12000
  $pl=BandShare $sl $rate 2048 3600 12000
  if($ph -lt 90){ "  FAIL A: 5 kHz tone only $([Math]::Round($ph,1))% above 3.6k"; $ok=$false }
  else { "  PASS A: 5 kHz tone -> $([Math]::Round($ph,1))% above 3.6 kHz" }
  if($pl -gt 5){ "  FAIL B: 300 Hz tone leaked $([Math]::Round($pl,1))% above 3.6k"; $ok=$false }
  else { "  PASS B: 300 Hz tone -> $([Math]::Round($pl,2))% above 3.6 kHz" }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

$evaDir = Join-Path $root 'mod\uk\Data\Audio\Speech'
$evRows = MeasureSet $evaDir -Recurse
$u = Summarise 'Ukraine EVA (current shipped files)' $evRows

$refDir = Join-Path $root 'mod\work\audio\exv-ref\Data\Audio\Sounds\English'
if(Test-Path $refDir){ $refRows = MeasureSet $refDir -Recurse } else { $refRows = @() }
$r = Summarise 'Retail GLA voice reference (same measurement)' $refRows

if($r.Count -gt 0 -and $u.Top -gt 0){
  Write-Host ""
  "  TOP-END RATIO (retail / ukraine, both >3.6 kHz): $([Math]::Round($r.Top/$u.Top,2))x"
}

$vDir = Join-Path $root 'mod\uk\Data\Audio\Sounds'
$vox = Get-ChildItem $vDir -Filter *.wav -ErrorAction SilentlyContinue
$byHash=@{}
foreach($f in $vox){
  $h=(Get-FileHash $f.FullName -Algorithm SHA256).Hash
  if(-not $byHash.ContainsKey($h)){ $byHash[$h]=New-Object System.Collections.ArrayList }
  [void]$byHash[$h].Add($f.Name)
}
$dups = @($byHash.GetEnumerator() | Where-Object { $_.Value.Count -gt 1 })
$dupClips=0
foreach($d in $dups){ $dupClips += $d.Value.Count }
$vRows = MeasureSet $vDir
$v = Summarise 'Unit voices (current shipped files)' $vRows
"  byte-identical groups: $($dups.Count)   clips involved: $dupClips"
$zc = $vRows | ForEach-Object { $_.Zcr } | Where-Object { $_ -gt 0 }
if($zc.Count -gt 1){
  $zs = ($zc | Measure-Object -Maximum).Maximum / [Math]::Max(1e-9,($zc | Measure-Object -Minimum).Minimum)
  "  timbre (ZCR) spread  : $([Math]::Round($zs,3))x"
}
$near = @($vRows | Where-Object { $_.Rms -lt 0.005 }).Count
"  near-silent clips    : $near"
""
"RESULT: MEASURED"

# grok-eva-floor-slope.ps1 - the two tests that cannot be faked by a bright noise floor.
#
# TEST 1  NOISE FLOOR (dBFS). Measure the HF band level in the frames where broad-band energy is
#         lowest (the pauses). Real speech has near-silence in pauses; a hiss floor does not.
#         Anything below about -55 dBFS is inaudible under the game mix.
#
# TEST 2  SPECTRAL SLOPE above 3.6 kHz. Real voiced speech and real sibilance both fall off with
#         frequency. White-ish hiss is FLAT (slope ~0 dB/oct). A strongly negative slope means the
#         top end is programme material, not noise.
param([string]$Dir='mod\work\audio\grok-eva-normalised',[switch]$SelfTest)
$ErrorActionPreference='Stop'
Set-Location 'C:\Users\libby\Default Project'

Add-Type -TypeDefinition @'
using System;
public class FS {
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
  // Returns per-frame broadband power and per-frame HF power, plus a long-term averaged spectrum.
  public static void Run(double[] x,int rate,int nfft,
      out double[] allE,out double[] hfE,out double[] avgSpec){
    int hop=nfft/2;
    int nf = x.Length>=nfft ? (x.Length-nfft)/hop+1 : 0;
    allE=new double[nf]; hfE=new double[nf];
    avgSpec=new double[nfft/2+1];
    double df=(double)rate/nfft;
    for(int f=0;f<nf;f++){
      double[] re=new double[nfft], im=new double[nfft];
      double mean=0; for(int i=0;i<nfft;i++) mean+=x[f*hop+i]; mean/=nfft;
      for(int i=0;i<nfft;i++){ double w=0.5-0.5*Math.Cos(2*Math.PI*i/(nfft-1)); re[i]=(x[f*hop+i]-mean)*w; }
      Fft(re,im);
      double pa=0,ph=0;
      for(int k=1;k<=nfft/2;k++){
        double p=re[k]*re[k]+im[k]*im[k];
        double fr=k*df;
        if(fr>12000) break;
        pa+=p; avgSpec[k]+=p;
        if(fr>=3600) ph+=p;
      }
      allE[f]=pa; hfE[f]=ph;
    }
    if(nf>0) for(int k=0;k<avgSpec.Length;k++) avgSpec[k]/=nf;
  }
}
'@

function Probe([string]$path){
  $rate=0
  $x=[FS]::Read($path,[ref]$rate)
  $nfft=512
  $al=New-Object double[] 0; $hf=New-Object double[] 0; $sp=New-Object double[] 0
  [FS]::Run($x,$rate,$nfft,[ref]$al,[ref]$hf,[ref]$sp)
  if($al.Length -lt 10){ return $null }
  $ans=$al.Table($path,$rate,$nfft,$al,$hf,$sp)
  return $ans
}

function Measure-File([string]$path){
  $rate=0
  $x=[FS]::Read($path,[ref]$rate)
  $nfft=512
  $al=New-Object double[] 0; $hf=New-Object double[] 0; $sp=New-Object double[] 0
  [FS]::Run($x,$rate,$nfft,[ref]$al,[ref]$hf,[ref]$sp)
  if($al.Length -lt 10){ return $null }
  $nf=$al.Length
  $sorted = (0..($nf-1) | Sort-Object { $al[$_] })
  $nQ = [Math]::Max(1,[int]($nf*0.05))
  $quiet = $sorted[0..($nQ-1)]
  # mean HF power in the quietest 5% frames, converted to dBFS
  $qHfPower = ($quiet | ForEach-Object { $hf[$_] } | Measure-Object -Average).Average
  $qHfDb = if($qHfPower -gt 0){ 10.0*[Math]::Log10($qHfPower) } else { -200 }
  # spectral slope above 3.6 kHz, in dB per octave, using log-frequency averaged band powers
  $df=[double]$rate/$nfft
  $pts=@()
  foreach($f in @(4000,5000,6300,8000,10000)){
    $k=[int][Math]::Round($f/$df)
    if($k -ge 1 -and $k -lt $sp.Length -and $sp[$k] -gt 0){
      $pts += [pscustomobject]@{ F=$f; Db=10.0*[Math]::Log10($sp[$k]) }
    }
  }
  $slope=$null
  if($pts.Count -ge 3){
    # least squares on log2(f) vs dB
    $n=$pts.Count
    $sx=0.0;$sy=0.0;$sxx=0.0;$sxy=0.0
    foreach($p in $pts){ $lx=[Math]::Log($p.F,2); $sx+=$lx; $sy+=$p.Db; $sxx+=$lx*$lx; $sxy+=$lx*$p.Db }
    $den=$n*$sxx-$sx*$sx
    if([Math]::Abs($den) -gt 1e-12){ $slope=($n*$sxy-$sx*$sy)/$den }
  }
  [pscustomobject]@{
    Name=[IO.Path]::GetFileNameWithoutExtension($path)
    QuietsHf=[Math]::Round($qHfDb,1)
    Slope=[Math]::Round($slope,1)
  }
}

if($SelfTest){
  $ok=$true; $rate=22050; $n=$rate
  $rnd=New-Object System.Random 11
  # white hiss at a steady level: flat slope, loud-ish floor
  $hiss=New-Object double[] $n
  for($i=0;$i -lt $n;$i++){ $hiss[$i]=0.15*($rnd.NextDouble()*2-1) }
  # a signal with real programme top end: HF bursts decaying, near-silence between
  $prog=New-Object double[] $n
  for($i=0;$i -lt $n;$i++){
    $t=$i/$rate
    $e = if(($t % 0.10) -lt 0.004){ 0.35 } else { 0.0 }
    $prog[$i]=$e*[Math]::Sin(2*[Math]::PI*5000.0*$t)
  }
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
  $fh=Join-Path $env:TEMP 'fs-hiss.wav'; $fp=Join-Path $env:TEMP 'fs-prog.wav'
  WW $fh $hiss $rate; WW $fp $prog $rate
  $h=Measure-File $fh; $p=Measure-File $fp
  Write-Host ("  hiss : quiet-frame HF {0,7:N1} dB   slope {1,6:N1} dB/oct" -f $h.QuietsHf,$h.Slope)
  Write-Host ("  prog : quiet-frame HF {0,7:N1} dB   slope {1,6:N1} dB/oct" -f $p.QuietsHf,$p.Slope)
  if($p.QuietsHf -lt ($h.QuietsHf-25)){ Write-Host "  PASS A: quiet-frame HF separates programme from a hiss floor" } else { Write-Host "  FAIL A"; $ok=$false }
  if($p.QuietsHf -lt -60){ Write-Host "  PASS B: gated programme top end reads as silence in pauses" } else { Write-Host "  FAIL B"; $ok=$false }
  Remove-Item $fh,$fp -Force -ErrorAction SilentlyContinue
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

$rows=@(); foreach($f in (Get-ChildItem $Dir -Filter *.wav|Sort-Object Name)){ $r=Measure-File $f.FullName; if($r){$rows+=$r} }
Write-Host "=== GROK (normalised, installed) ==="
$rows | Format-Table Name,QuietsHf,Slope -AutoSize
$e=@(); foreach($f in (Get-ChildItem 'mod\work\audio\pre-grok-eva' -Filter *.wav|Sort-Object Name)){ $r=Measure-File $f.FullName; if($r){$e+=$r} }
Write-Host "=== ESPEAK (being replaced) ==="
$e | Format-Table Name,QuietsHf,Slope -AutoSize
Write-Host ("  GROK  mean quiet-frame HF {0:N1} dBFS, mean slope {1:N1} dB/oct" -f (($rows.QuietsHf|Measure-Object -Average).Average),(($rows.Slope|Measure-Object -Average).Average))
Write-Host ("  ESPEAK mean quiet-frame HF {0:N1} dBFS, mean slope {1:N1} dB/oct" -f (($e.QuietsHf|Measure-Object -Average).Average),(($e.Slope|Measure-Object -Average).Average))
Write-Host ""
Write-Host "  Interpretation: quiet-frame HF well below -55 dBFS = no audible hiss floor."
Write-Host "                  Slope around -6 to -12 dB/oct = natural programme top end;"
Write-Host "                  slope near 0 dB/oct would indicate white hiss."
"RESULT: PROBED"

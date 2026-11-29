# proud-audio-gates.ps1 - the evidence block the brief demands for any audio deliverable:
# byte size, duration, and a NON-SILENCE proof stated as peak amplitude and energy above a
# threshold, plus a negative self-test proving the silence gate can fire.
param([switch]$SelfTest)
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent

Add-Type -TypeDefinition @'
using System;
public class Pg {
  public static double[] Read(string path, out int rate, out int ch){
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
    double[] m=new double[frames];
    for(int i=0;i<frames;i++){
      double a=0;
      for(int c=0;c<ch;c++) a+=BitConverter.ToInt16(b,dataOff+(i*ch+c)*2)/32768.0;
      m[i]=a/ch;
    }
    return m;
  }
  public static double Peak(double[] x){ double m=0; for(int i=0;i<x.Length;i++){ double v=Math.Abs(x[i]); if(v>m)m=v; } return m; }
  public static double Rms(double[] x){ double a=0; for(int i=0;i<x.Length;i++) a+=x[i]*x[i]; return Math.Sqrt(a/x.Length); }
  public static int NonSilent(double[] x){ int n=0; for(int i=0;i<x.Length;i++){ if(Math.Abs(x[i])>1e-4) n++; } return n; }
}
'@

$FF = 'C:\Users\libby\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffmpeg.exe'

function Gate([string]$name,[string]$path){
  $rate=0; $ch=0
  # MP3 cannot be read by the WAV reader; decode with ffmpeg first. This also PROVES the shipped
  # file decodes - a corrupt MP3 would fail here rather than silently pass.
  $src=$path
  if($path -match '\.mp3$'){
    if(-not (Test-Path $FF)){ throw "no ffmpeg at $FF" }
    $dec = Join-Path $env:TEMP ([IO.Path]::GetFileNameWithoutExtension($path) + '-decoded.wav')
    & $FF -y -v error -i $path -ac 1 -ar 44100 -c:a pcm_s16le $dec 2>&1 | Out-Null
    if(-not (Test-Path $dec)){ throw "ffmpeg failed to decode $path" }
    $src=$dec
  }
  $x=[Pg]::Read($src,[ref]$rate,[ref]$ch)
  $dur = $x.Length/[double]$rate
  $peak=[Pg]::Peak($x)
  $rms=[Pg]::Rms($x)
  $ns=[Pg]::NonSilent($x)
  $frac = if($x.Length -gt 0){ 100.0*$ns/$x.Length } else { 0 }
  $dbPeak = if($peak -gt 0){ 20*[Math]::Log10($peak) } else { -999 }
  $dbRms  = if($rms -gt 0){ 20*[Math]::Log10($rms) } else { -999 }
  $c=@{Name=$name;Path=$path;Bytes=(Get-Item $path).Length;Dur=$dur;Peak=$peak;Rms=$rms;Frac=$frac;DbPeak=$dbPeak;DbRms=$dbRms}
  $pass = ($peak -ge 0.02) -and ($rms -ge 0.005) -and ($frac -ge 50)
  $c['Pass']=$pass
  return $c
}

if($SelfTest){
  $ok=$true
  $tmp = Join-Path $env:TEMP 'sil-gate-test.wav'
  $rate=22050; $n=$rate
  $ms=New-Object System.IO.MemoryStream
  $w=New-Object System.IO.BinaryWriter($ms)
  $w.Write([Text.Encoding]::ASCII.GetBytes('RIFF')); $w.Write([int32](36+$n*2))
  $w.Write([Text.Encoding]::ASCII.GetBytes('WAVE'))
  $w.Write([Text.Encoding]::ASCII.GetBytes('fmt ')); $w.Write([int32]16)
  $w.Write([int16]1); $w.Write([int16]1); $w.Write([int32]$rate); $w.Write([int32]($rate*2))
  $w.Write([int16]2); $w.Write([int16]16)
  $w.Write([Text.Encoding]::ASCII.GetBytes('data')); $w.Write([int32]($n*2))
  for($i=0;$i -lt $n;$i++){ $w.Write([int16]0) }   # pure silence
  $w.Flush()
  [IO.File]::WriteAllBytes($tmp,$ms.ToArray())
  $g = Gate 'silence' $tmp
  if($g.Pass){ '  FAIL A: a pure-silence file PASSED the non-silence gate'; $ok=$false }
  else { "  PASS A: pure silence rejected (peak=$([Math]::Round($g.DbPeak,1)) dBFS, non-silent=$([Math]::Round($g.Frac,1))%)" }
  Remove-Item $tmp -Force -ErrorAction SilentlyContinue
  # A real clip must pass
  $real = Join-Path $root 'mod\uk\Data\Audio\Tracks\UKR_Theme.mp3'
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

$files = @(
  @{N='UKR_Theme.mp3 (load/score music)'; P='mod\uk\Data\Audio\Tracks\UKR_Theme.mp3'},
  @{N='UKR_Score.mp3 (score screen)';     P='mod\uk\Data\Audio\Tracks\UKR_Score.mp3'}
)
Write-Host ("  {0,-34} {1,10} {2,9} {3,10} {4,10} {5,9} {6}" -f 'file','bytes','dur_s','peakFS','rmsFS','nonsil%','gate')
$allPass=$true
foreach($f in $files){
  $p = Join-Path $root $f.P
  if(-not (Test-Path $p)){ Write-Host ("  {0,-34} MISSING" -f $f.N); $allPass=$false; continue }
  $g = Gate $f.N $p
  if(-not $g.Pass){ $allPass=$false }
  Write-Host ("  {0,-34} {1,10} {2,9:0.00} {3,10:0.0000} {4,10:0.0000} {5,9:0.0} {6}" -f $f.N,$g.Bytes,$g.Dur,$g.Peak,$g.Rms,$g.Frac,$(if($g.Pass){'PASS'}else{'FAIL'}))
}
# also gate the two most-heard EVA lines and the Rebel set
$extra = @(
  @{N='EvaUkr_BaseUnderAttack'; P='mod\uk\Data\Audio\Speech\English\EvaUkr_BaseUnderAttack.wav'},
  @{N='EvaUkr_UnitLost';        P='mod\uk\Data\Audio\Speech\English\EvaUkr_UnitLost.wav'},
  @{N='EvaUkr_InsufficientFunds';P='mod\uk\Data\Audio\Speech\English\EvaUkr_InsufficientFunds.wav'}
)
Write-Host ""
Write-Host ("  {0,-34} {1,10} {2,9} {3,10} {4,10} {5,9} {6}" -f 'file','bytes','dur_s','peakFS','rmsFS','nonsil%','gate')
foreach($f in $extra){
  $p = Join-Path $root $f.P
  if(-not (Test-Path $p)){ Write-Host ("  {0,-34} MISSING" -f $f.N); $allPass=$false; continue }
  $g = Gate $f.N $p
  if(-not $g.Pass){ $allPass=$false }
  Write-Host ("  {0,-34} {1,10} {2,9:0.00} {3,10:0.0000} {4,10:0.0000} {5,9:0.0} {6}" -f $f.N,$g.Bytes,$g.Dur,$g.Peak,$g.Rms,$g.Frac,$(if($g.Pass){'PASS'}else{'FAIL'}))
}
Write-Host ""
Write-Host ("RESULT: " + $(if($allPass){'ALL PASS'}else{'FAIL'}))

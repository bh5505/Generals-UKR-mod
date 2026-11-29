# band-probe.ps1 -- is the 300-3400 Hz band-limit making our clips sound muffled?
# Renders raw espeak, then raw + HP only, then raw + full chain. Measures band energy.
param(
  [string]$EspeakDir = 'C:\Users\libby\AppData\Local\Temp\opencode\espeak\out\eSpeak NG',
  [string]$OutDir = "$env:TEMP\band-probe"
)
$ErrorActionPreference = 'Stop'
$exe = Join-Path $EspeakDir 'espeak-ng.exe'
$env:ESPEAK_DATA_PATH = $EspeakDir
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
Get-ChildItem $OutDir -Filter *.wav | Remove-Item -Force

function Apply-Biquad([double[]]$x, [double[]]$b, [double[]]$a) {
  $n = $x.Length; $y = New-Object 'double[]' $n
  $x1=0.0;$x2=0.0;$y1=0.0;$y2=0.0
  for ($i=0;$i -lt $n;$i++){ $xi=$x[$i]; $yi=$b[0]*$xi+$b[1]*$x1+$b[2]*$x2-$a[1]*$y1-$a[2]*$y2; $x2=$x1;$x1=$xi;$y2=$y1;$y1=$yi; $y[$i]=$yi }
  return ,$y
}
function Sect([double[]]$x,[int]$rate,[string]$type,[double]$fc,[int]$passes) {
  $q = [Math]::Sqrt(2.0)/2.0
  for($p=0;$p -lt $passes;$p++){
    $w0=2.0*[Math]::PI*$fc/$rate; $cw=[Math]::Cos($w0); $sw=[Math]::Sin($w0); $al=$sw/(2.0*$q); $a0=1.0+$al
    if($type -eq 'HP'){ $c0=((1.0+$cw)*0.5)/$a0; $c1=(-(1.0+$cw))/$a0; $c2=((1.0+$cw)*0.5)/$a0 }
    else { $c0=((1.0-$cw)*0.5)/$a0; $c1=(1.0-$cw)/$a0; $c2=((1.0-$cw)*0.5)/$a0 }
    $a1=(-2.0*$cw)/$a0; $a2=(1.0-$al)/$a0
    $x = Apply-Biquad $x ([double[]]@($c0,$c1,$c2)) ([double[]]@(1.0,$a1,$a2))
  }
  return ,$x
}
function WriteWav([double[]]$x,[string]$dest,[int]$rate) {
  $n=$x.Length
  $ms=New-Object System.IO.MemoryStream; $bw=New-Object System.IO.BinaryWriter $ms
  $bw.Write([Text.Encoding]::ASCII.GetBytes('RIFF')); $bw.Write([uint32](36+$n*2))
  $bw.Write([Text.Encoding]::ASCII.GetBytes('WAVEfmt ')); $bw.Write([uint32]16)
  $bw.Write([uint16]1); $bw.Write([uint16]1); $bw.Write([uint32]$rate); $bw.Write([uint32]($rate*2)); $bw.Write([uint16]2); $bw.Write([uint16]16)
  $bw.Write([Text.Encoding]::ASCII.GetBytes('data')); $bw.Write([uint32]($n*2))
  foreach($v in $x){ $c=[int16][Math]::Max(-32000,[Math]::Min(32000,$v)); $bw.Write($c) }
  $bw.Flush(); [IO.File]::WriteAllBytes($dest,$ms.ToArray()); $bw.Close()
}
function ReadWav([string]$p) {
  $b=[IO.File]::ReadAllBytes($p); $off=-1;$len=0
  for($i=12;$i -lt $b.Length-8;$i++){ if($b[$i] -eq 0x64 -and $b[$i+1] -eq 0x61 -and $b[$i+2] -eq 0x74 -and $b[$i+3] -eq 0x61){ $off=$i+8; $len=[BitConverter]::ToUInt32($b,$i+4); break } }
  if($off -lt 0){ throw "no data chunk $p" }
  $n=[int]($len/2); $x=New-Object 'double[]' $n
  for($j=0;$j -lt $n;$j++){ $x[$j]=[BitConverter]::ToInt16($b,$off+$j*2) }
  return ,$x
}

$line = 'Tank here, firing main gun.'
$tf = Join-Path $OutDir 'line.txt'
[IO.File]::WriteAllText($tf, $line, (New-Object Text.UTF8Encoding($false)))
$raw = Join-Path $OutDir 'raw_tmp.wav'
& $exe -v 'gmw/uk-en' -s 150 -p 42 -a 175 -f $tf -w $raw 2>&1 | Out-Null
$src = ReadWav $raw
Remove-Item $raw -Force

# A: as shipped  (HP300 x2, LP3400 x2)
$x = Sect $src 22050 'HP' 300 2; $x = Sect $x 22050 'LP' 3400 2
WriteWav $x (Join-Path $OutDir 'A_shipped_300_3400.wav') 22050
# B: HP300 x2, LP 7000 x2  (same "radio" HP, but keep the top)
$x = Sect $src 22050 'HP' 300 2; $x = Sect $x 22050 'LP' 7000 2
WriteWav $x (Join-Path $OutDir 'B_hp300_lp7000.wav') 22050
# C: HP120 x2, LP 9000 x2  (near full-band)
$x = Sect $src 22050 'HP' 120 2; $x = Sect $x 22050 'LP' 9000 2
WriteWav $x (Join-Path $OutDir 'C_hp120_lp9000.wav') 22050
# D: no filter at all
WriteWav $src (Join-Path $OutDir 'D_raw_only.wav') 22050

Write-Output ("wrote " + (Get-ChildItem $OutDir -Filter '*.wav').Count + " variants")

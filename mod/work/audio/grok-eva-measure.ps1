# grok-eva-measure.ps1 -- measure Grok EVA delivery against the espeak clips it replaces.
#
# WHY THIS EXISTS: the round-7 finding was "Ukraine EVA 0.158% energy above 3.6 kHz vs retail
# 1.719% = 10.88x deficit". That number decided a purchase. It is only comparable if the NEW
# measurement uses the SAME analyser. So this script does NOT reimplement anything: it extracts
# the WavM class and BandShare function verbatim from mod\work\audio\verify-audio-claims.ps1 and
# calls them. If the canonical file changes, this file changes with it.
#
# Usage:
#   powershell -File grok-eva-measure.ps1 -Path a.wav[,b.wav] ...
#   powershell -File grok-eva-measure.ps1 -Path 'dir1,dir2'      (directories recurse)
#   powershell -File grok-eva-measure.ps1 -SelfTest
param(
  [string[]]$Path = @(),
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'

$canonical = Join-Path $PSScriptRoot 'verify-audio-claims.ps1'
if (-not (Test-Path $canonical)) { throw "grok-eva-measure: canonical analyser not found: $canonical" }

# --- lift the C# class out of the canonical script, byte for byte -------------------------
$txt = [IO.File]::ReadAllText($canonical)
$startMarker = "Add-Type -TypeDefinition @'"
$i = $txt.IndexOf($startMarker)
if ($i -lt 0) { throw "grok-eva-measure: no Add-Type here-string in $canonical" }
$i += $startMarker.Length
$j = $txt.IndexOf("'@", $i)
if ($j -lt 0) { throw "grok-eva-measure: unterminated here-string in $canonical" }
$cs = $txt.Substring($i, $j - $i)
if ($cs.Length -lt 1500) { throw "grok-eva-measure: extracted class only $($cs.Length) chars -- refusing" }
Add-Type -TypeDefinition $cs

# --- lift BandShare verbatim, so the band normalisation cannot drift ----------------------
$bsStart = $txt.IndexOf('function BandShare')
$bsEnd   = $txt.IndexOf('function MeasureSet')
if ($bsStart -lt 0 -or $bsEnd -lt 0) { throw "grok-eva-measure: cannot locate BandShare in $canonical" }
$bsSrc = $txt.Substring($bsStart, $bsEnd - $bsStart)
Invoke-Expression $bsSrc

# --- extra: 16-bit integer metrics the brief quotes (mean |x| in sample units) ------------
Add-Type -TypeDefinition @'
using System;
public class WavS {
  // Mean absolute amplitude in 16-bit sample units, and absolute peak in sample units.
  // The brief quotes espeak ~2317 and Grok ~1098 on exactly this metric.
  public static void Stats(string path, out double meanAbs, out int maxAbs, out int atFs, out int nSamp){
    byte[] b = System.IO.File.ReadAllBytes(path);
    int ch=0, dataOff=-1, dataLen=0, fmtOff=-1, p=12;
    while(p+8<=b.Length){
      string id=""+(char)b[p]+(char)b[p+1]+(char)b[p+2]+(char)b[p+3];
      int sz=BitConverter.ToInt32(b,p+4);
      if(id=="fmt ") fmtOff=p+8;
      else if(id=="data"){ dataOff=p+8; dataLen=sz; }
      p+=8+sz+(sz%2);
      if(dataOff>=0&&fmtOff>=0) break;
    }
    ch=BitConverter.ToInt16(b,fmtOff+2);
    int frames=dataLen/(2*ch);
    double sum=0; int mx=0; int fs=0;
    for(int i=0;i<frames;i++){
      for(int c=0;c<ch;c++){
        int v=BitConverter.ToInt16(b,dataOff+(i*ch+c)*2);
        int a=v<0?-v:v;
        sum+=a; if(a>mx) mx=a; if(a>=32767) fs++;
      }
    }
    nSamp=frames*ch;
    meanAbs = nSamp>0 ? sum/nSamp : 0;
    maxAbs = mx;
    atFs = fs;
  }
}
'@

function MeasureOne([string]$file){
  $rate = 0
  $s = [WavM]::Read($file, [ref]$rate)
  $nfft = if ($rate -ge 32000) { 4096 } else { 2048 }
  $sp = [WavM]::Spec($s, $nfft)
  $meanAbs = 0.0; $maxAbs = 0; $atFs = 0; $nSamp = 0
  [WavS]::Stats($file, [ref]$meanAbs, [ref]$maxAbs, [ref]$atFs, [ref]$nSamp)
  [pscustomobject]@{
    Name    = Split-Path $file -Leaf
    Dur     = [Math]::Round($s.Length / [double]$rate, 3)
    Rate    = $rate
    Rms     = [Math]::Round([WavM]::Rms($s), 5)
    Zcr     = [Math]::Round([WavM]::ZeroCross($s), 4)
    MeanAbs = [Math]::Round($meanAbs, 1)
    PeakPct = [Math]::Round(100.0 * $maxAbs / 32767.0, 2)
    AtFs    = $atFs
    Top     = [Math]::Round((BandShare $sp $rate $nfft 3600 12000), 4)
    Nasal   = [Math]::Round((BandShare $sp $rate $nfft 600 1200), 2)
  }
}

function Expand-Inputs([string[]]$paths){
  # Array CLI args arrive comma-JOINED on this build (AGENTS.md trap), so split them back out.
  $flat = @($paths | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
  $out = @()
  foreach ($p in $flat) {
    if ([string]::IsNullOrWhiteSpace($p)) { continue }
    if (Test-Path -LiteralPath $p -PathType Container) {
      $out += @(Get-ChildItem -LiteralPath $p -Filter *.wav -Recurse | Select-Object -ExpandProperty FullName)
    } else {
      $out += (Resolve-Path -LiteralPath $p).Path
    }
  }
  return ,$out
}

if ($SelfTest) {
  $ok = $true
  $rate = 22050; $n = $rate
  $hi = New-Object double[] $n; $lo = New-Object double[] $n
  for ($i = 0; $i -lt $n; $i++) {
    $hi[$i] = 0.4 * [Math]::Sin(2 * [Math]::PI * 5000.0 * $i / $rate)
    $lo[$i] = 0.4 * [Math]::Sin(2 * [Math]::PI * 300.0 * $i / $rate)
  }
  $sh = [WavM]::Spec($hi, 2048); $sl = [WavM]::Spec($lo, 2048)
  $ph = BandShare $sh $rate 2048 3600 12000
  $pl = BandShare $sl $rate 2048 3600 12000
  if ($ph -lt 90) { "  FAIL A: 5 kHz tone only $([Math]::Round($ph,1))% above 3.6k"; $ok = $false }
  else { "  PASS A: 5 kHz tone -> $([Math]::Round($ph,1))% above 3.6 kHz" }
  if ($pl -gt 5) { "  FAIL B: 300 Hz tone leaked $([Math]::Round($pl,1))% above 3.6k"; $ok = $false }
  else { "  PASS B: 300 Hz tone -> $([Math]::Round($pl,2))% above 3.6 kHz" }

  # Prove the 16-bit metric really reads 16-bit units: a file of constant +16384 must report 16384.
  $tmp = Join-Path $env:TEMP 'gem-flat.wav'
  $nz = 500; $data = New-Object byte[] ($nz * 2)
  for ($i = 0; $i -lt $nz; $i++) { $b = [BitConverter]::GetBytes([Int16]16384); $data[$i*2] = $b[0]; $data[$i*2+1] = $b[1] }
  $ms = New-Object System.IO.MemoryStream
  $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write([char[]]'RIFF'); $bw.Write([uint32](36 + $data.Length))
  $bw.Write([char[]]'WAVE'); $bw.Write([char[]]'fmt '); $bw.Write([uint32]16)
  $bw.Write([uint16]1); $bw.Write([uint16]1); $bw.Write([uint32]22050)
  $bw.Write([uint32]44100); $bw.Write([uint16]2); $bw.Write([uint16]16)
  $bw.Write([char[]]'data'); $bw.Write([uint32]$data.Length); $bw.Write($data)
  $bw.Flush(); [System.IO.File]::WriteAllBytes($tmp, $ms.ToArray()); $bw.Close(); $ms.Close()
  $ma = 0.0; $mx = 0; $fs = 0; $ns = 0
  [WavS]::Stats($tmp, [ref]$ma, [ref]$mx, [ref]$fs, [ref]$ns)
  if ([Math]::Abs($ma - 16384.0) -gt 1.0) { "  FAIL C: meanAbs read $ma for a flat 16384 signal"; $ok = $false }
  else { "  PASS C: meanAbs -> $([Math]::Round($ma,1)) for a flat +16384 signal" }
  if ($fs -ne 0) { "  FAIL D: flat 16384 signal counted $fs full-scale samples"; $ok = $false }
  else { "  PASS D: full-scale counter does not fire at 16384" }

  # Test D alone only proves the counter stays quiet. Prove it CAN fire, or a permanently-zero
  # counter would pass D and then certify every clipped file in the project as clean.
  $tmpE = Join-Path $env:TEMP 'gem-flatE.wav'
  $dataE = New-Object byte[] ($nz * 2)
  for ($i = 0; $i -lt $nz; $i++) { $b = [BitConverter]::GetBytes([Int16]32767); $dataE[$i*2] = $b[0]; $dataE[$i*2+1] = $b[1] }
  $msE = New-Object System.IO.MemoryStream
  $bwE = New-Object System.IO.BinaryWriter($msE)
  $bwE.Write([char[]]'RIFF'); $bwE.Write([uint32](36 + $dataE.Length))
  $bwE.Write([char[]]'WAVE'); $bwE.Write([char[]]'fmt '); $bwE.Write([uint32]16)
  $bwE.Write([uint16]1); $bwE.Write([uint16]1); $bwE.Write([uint32]22050)
  $bwE.Write([uint32]44100); $bwE.Write([uint16]2); $bwE.Write([uint16]16)
  $bwE.Write([char[]]'data'); $bwE.Write([uint32]$dataE.Length); $bwE.Write($dataE)
  $bwE.Flush(); [System.IO.File]::WriteAllBytes($tmpE, $msE.ToArray()); $bwE.Close(); $msE.Close()
  $maE = 0.0; $mxE = 0; $fsE = 0; $nsE = 0
  [WavS]::Stats($tmpE, [ref]$maE, [ref]$mxE, [ref]$fsE, [ref]$nsE)
  if ($fsE -ne $nz) { "  FAIL E: full-scale 32767 signal counted $fsE of $nz samples"; $ok = $false }
  else { "  PASS E: full-scale counter fires on all $nz samples of a 32767 signal" }
  Remove-Item $tmpE -Force -ErrorAction SilentlyContinue
  Remove-Item $tmp -Force -ErrorAction SilentlyContinue
  "SELFTEST RESULT: " + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

$files = Expand-Inputs $Path
if ($files.Count -eq 0) { throw "grok-eva-measure: no WAVs matched" }
$rows = @()
foreach ($f in $files) { $rows += MeasureOne $f }

$rows | Format-Table Name, Dur, Rate, Rms, Zcr, MeanAbs, PeakPct, AtFs, Top, Nasal -AutoSize
"RESULT: MEASURED ($($rows.Count) clips)"

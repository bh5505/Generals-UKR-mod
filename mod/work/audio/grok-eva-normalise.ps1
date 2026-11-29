# grok-eva-normalise.ps1 - match the 5 Grok EVA clips to each other, then to the shipped
# espeak set's loudness, without clipping. Writes to an output dir; never touches mod\uk.
#
# WHY GATED RMS AND NOT MEAN |x|:
#   The brief quotes mean |x| (espeak 2317, Grok 1098). mean |x| over the WHOLE file is
#   contaminated by silence: a 1.7 s clip with 0.4 s of lead-in reads "quieter" than a 1.0 s
#   clip saying the same syllable at the same level. Matching siblings on mean |x| would then
#   bake a real level error in. So sibling matching uses gated RMS (active-speech frames only),
#   which is the standard speech-loudness measure. mean |x| is still reported because the
#   brief quotes it and you should be able to check my work against the same number.
param(
  [string]$InDir  = 'mod\work\incoming\grok-20261129\delivery\eva',
  [string]$OutDir = 'mod\work\audio\grok-eva-normalised',
  [string]$RefDir = 'mod\uk\Data\Audio\Speech\English',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
Set-Location $root

Add-Type -TypeDefinition @'
using System;
public class Wv {
  public static short[] Read(string path, out int rate, out int ch){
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
    short[] m=new short[frames*ch];
    for(int i=0;i<m.Length;i++) m[i]=BitConverter.ToInt16(b,dataOff+i*2);
    return m;
  }
  // Gated RMS: frame RMS over 20 ms frames whose energy is within 30 dB of the loudest frame.
  // Excludes lead-in/lead-out silence and intra-word gaps, which is what we want for level.
  public static double GatedRms(short[] s, int rate, int ch){
    int fl = rate/50; if(fl<32) fl=32;
    int nf = s.Length/(ch*fl); if(nf<1) return 0;
    double[] fr = new double[nf];
    double maxE = 0;
    for(int f=0;f<nf;f++){
      double a=0;
      for(int i=0;i<fl;i++) for(int c=0;c<ch;c++){ double v=s[(f*fl+i)*ch+c]/32768.0; a+=v*v; }
      fr[f]=Math.Sqrt(a/(fl*ch));
      if(fr[f]>maxE) maxE=fr[f];
    }
    if(maxE<=0) return 0;
    double thr = maxE*0.03162; // -30 dB
    double acc=0; int cnt=0;
    for(int f=0;f<nf;f++) if(fr[f]>=thr){ acc+=fr[f]*fr[f]; cnt++; }
    return cnt>0 ? Math.Sqrt(acc/cnt) : 0;
  }
  public static double MeanAbs(short[] s){ double a=0; for(int i=0;i<s.Length;i++) a+=Math.Abs((double)s[i]); return s.Length>0?a/s.Length:0; }
  public static int MaxAbs(short[] s){ int m=0; for(int i=0;i<s.Length;i++){ int a=Math.Abs((int)s[i]); if(a>m)m=a; } return m; }
  // Write 16-bit PCM mono, preserving the source sample rate. Rounds and CLAMPS to [-32767,32767].
  public static void Write(string path, short[] s, int rate, double gain, out int clipped){
    clipped=0;
    byte[] data = new byte[s.Length*2];
    for(int i=0;i<s.Length;i++){
      double v=s[i]*gain;
      long r=(long)Math.Round(v);
      if(r>32767){ r=32767; clipped++; }
      if(r<-32767){ r=-32767; clipped++; }
      short q=(short)r;
      data[i*2]=(byte)(q&0xFF); data[i*2+1]=(byte)((q>>8)&0xFF);
    }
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
      System.IO.File.WriteAllBytes(path, ms.ToArray());
    }
  }
}
'@

$files = Get-ChildItem $InDir -Filter *.wav | Sort-Object Name
$rows = @()
foreach ($f in $files) {
  $rate=0; $ch=0
  $s = [Wv]::Read($f.FullName, [ref]$rate, [ref]$ch)
  $rows += [pscustomobject]@{
    Name = [IO.Path]::GetFileNameWithoutExtension($f.Name)
    Path = $f.FullName
    Rate = $rate; Ch = $ch
    Gated = [Wv]::GatedRms($s, $rate, $ch)
    MeanAbs = [Wv]::MeanAbs($s)
    Peak = [Wv]::MaxAbs($s)
    Samp = $s
  }
}

# --- reference: the espeak clips these replace, measured the same gated way -------------
$refRows = @()
foreach ($r in $rows) {
  $rp = Join-Path 'mod\work\audio\pre-grok-eva' ($r.Name + '.wav')
  if (Test-Path $rp) {
    $rr=0; $rc=0
    $rs = [Wv]::Read((Resolve-Path $rp).Path, [ref]$rr, [ref]$rc)
    $refRows += [pscustomobject]@{ Name=$r.Name; Gated=[Wv]::GatedRms($rs,$rr,$rc); MeanAbs=[Wv]::MeanAbs($rs); Peak=[Wv]::MaxAbs($rs) }
  }
}
# --- reference: the other 38 still-shipping espeak clips, same gated measure ------------
$skip = @($rows.Name)
$setRows = @()
foreach ($f in Get-ChildItem $RefDir -Filter *.wav) {
  $leaf = [IO.Path]::GetFileNameWithoutExtension($f.Name)
  if ($skip -contains $leaf) { continue }
  $sr=0; $sc=0
  $ss = [Wv]::Read($f.FullName, [ref]$sr, [ref]$sc)
  $setRows += [pscustomobject]@{ Gated=[Wv]::GatedRms($ss,$sr,$sc); MeanAbs=[Wv]::MeanAbs($ss) }
}

$refGated  = ($refRows.Gated | Measure-Object -Average).Average
$setGated  = ($setRows.Gated | Measure-Object -Average).Average
$setMeanAbs= ($setRows.MeanAbs | Measure-Object -Average).Average
$grokGated = ($rows.Gated | Measure-Object -Average).Average

Write-Host ("=== REFERENCE ===")
Write-Host ("  espeak 5 being replaced : gatedRMS avg {0:N5}   mean|x| avg {1:N0}" -f $refGated, (($refRows.MeanAbs|Measure-Object -Average).Average))
Write-Host ("  other 38 still shipping : gatedRMS avg {0:N5}   mean|x| avg {1:N0}" -f $setGated, $setMeanAbs)
Write-Host ("  Grok incoming (5)       : gatedRMS avg {0:N5}   mean|x| avg {1:N0}" -f $grokGated, (($rows.MeanAbs|Measure-Object -Average).Average))
Write-Host ""

Write-Host "=== STEP 1: sibling equalisation (gated RMS) ==="
Write-Host ("  {0,-26} {1,10} {2,10} {3,10} {4,10}" -f 'clip','gatedRMS','rel dB','eqSlope','peak%FS')
foreach ($r in $rows) {
  $rel = 20*[Math]::Log10($r.Gated/$grokGated)
  $eq  = $grokGated/$r.Gated
  Write-Host ("  {0,-26} {1,10:N5} {2,10:N2} {3,10:N4} {4,10:N2}" -f $r.Name,$r.Gated,$rel,$eq,(100.0*$r.Peak/32767))
}
$spread = (($rows.Gated | Measure-Object -Maximum).Maximum)/(($rows.Gated | Measure-Object -Minimum).Minimum)
Write-Host ("  sibling spread: {0:N2}x  ({1:N2} dB)" -f $spread, (20*[Math]::Log10($spread)))
Write-Host ""

# --- target: the level the espeak set sits at --------------------------------------------
# Both references agree closely; use the 5 being replaced so the swap is seamless, and report
# the 38-clip figure so a reader can see it would not have mattered.
$target = $refGated
$globalGain = $target / $grokGated
Write-Host "=== STEP 2: global gain to target ==="
Write-Host ("  target gatedRMS {0:N5} (espeak 5). 38-clip set is {1:N5} ({2:+.2f} dB)." -f $target,$setGated,(20*[Math]::Log10($setGated/$target)))
Write-Host ("  global gain {0:N4} = {1:+0.00} dB" -f $globalGain,(20*[Math]::Log10($globalGain)))
Write-Host ""

Write-Host "=== STEP 3: predicted result ==="
Write-Host ("  {0,-26} {1,8} {2,9} {3,9} {4,7} {5,9}" -f 'clip','gain','peakPre','peakPost','clip?','mean|x|')
$anyClip = $false
$maxPost = 0
$predicted = @()
foreach ($r in $rows) {
  $eq = $grokGated/$r.Gated
  $g  = $eq*$globalGain
  $postPeakPct = 100.0*$r.Peak*$g/32767
  $clips = ($r.Peak*$g) -gt 32767
  if ($clips) { $anyClip = $true }
  if ($postPeakPct -gt $maxPost) { $maxPost = $postPeakPct }
  $predicted += [pscustomobject]@{ Name=$r.Name; Gain=$g; PeakPost=$postPeakPct }
  Write-Host ("  {0,-26} {1,8:N4} {2,8:N2}% {3,8:N2}% {4,7} {5,9:N0}" -f $r.Name,$g,(100.0*$r.Peak/32767),$postPeakPct,$(if($clips){'YES'}else{'no'}),($r.MeanAbs*$g))
}
Write-Host ("  max post-gain peak: {0:N2}% FS   (retail GLA peaks at 98.8%; headroom to FS {1:N2} dB)" -f $maxPost,(20*[Math]::Log10(32767/($maxPost/100*32767))))
if ($anyClip) { Write-Host "  RESULT: FAIL (gain would clip)" ; exit 1 }
Write-Host "  RESULT: headroom OK"
Write-Host ""

if ($Apply) {
  New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
  Write-Host "=== STEP 4: writing normalised files ==="
  foreach ($r in $rows) {
    $p = $predicted | Where-Object { $_.Name -eq $r.Name }
    $outPath = Join-Path $OutDir ($r.Name + '.wav')
    $clipped = 0
    [Wv]::Write($outPath, $r.Samp, $r.Rate, $p.Gain, [ref]$clipped)
    Write-Host ("  {0,-26} gain {1:N4} ({2:+0.00} dB)  clamped-samples {3}" -f $r.Name,$p.Gain,(20*[Math]::Log10($p.Gain)),$clipped)
  }
  Write-Host "  written to $OutDir"
}
""
"RESULT: OK"

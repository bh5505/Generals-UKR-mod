# grok-eva-level-experiment.ps1 - determine the loudest achievable level for the 5 Grok clips
# and the honest cost of each candidate.
#
# THE PROBLEM THIS SOLVES:
#   Matching the espeak set needs +11.05 dB on GATED RMS (active speech), not the +6.5 dB the
#   brief inferred from mean |x| (which is diluted by silence and understates the gap).
#   Applied as pure gain, +11 dB clips every clip by 18-62%, because Grok's speech has crest
#   6.45-8.32 against espeak's 6.10 at 97.66% peak. At a fixed peak a higher-crest signal is
#   necessarily quieter, so loudness can only be recovered by reducing crest - i.e. limiting.
#
# CANDIDATES (sibling equalisation applied first, in every case, so the 5 stay matched):
#   A   max clean gain  - largest common gain where no sample reaches FS. Zero distortion.
#   B1  gain to retail  - target = retail GLA gated RMS (0.1793), soft-knee limit to 97.66%.
#   B2  gain to espeak  - target = the espeak 5 being replaced (0.20098), soft-knee limit.
#   C   brief's +6.5 dB - measured for the record.
param(
  [string]$InDir  = 'mod\work\incoming\grok-20261129\delivery\eva',
  [string]$OutDir = ''
)
$ErrorActionPreference = 'Stop'
Set-Location 'C:\Users\libby\Default Project'

Add-Type -TypeDefinition @'
using System;
public class WV3 {
  public static short[] Read(string path, out int rate){
    byte[] b = System.IO.File.ReadAllBytes(path);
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
    short[] m=new short[frames];
    for(int i=0;i<frames;i++) m[i]=BitConverter.ToInt16(b,dataOff+i*2);
    return m;
  }
  public static double Gated(short[] s,int rate){
    int fl=rate/50; if(fl<32) fl=32;
    int nf=s.Length/fl; if(nf<1) return 0;
    double[] fr=new double[nf]; double maxE=0;
    for(int f=0;f<nf;f++){
      double a=0;
      for(int i=0;i<fl;i++){ double v=s[f*fl+i]/32768.0; a+=v*v; }
      fr[f]=Math.Sqrt(a/fl); if(fr[f]>maxE) maxE=fr[f];
    }
    if(maxE<=0) return 0;
    double thr=maxE*0.03162, acc=0; int cnt=0;
    for(int f=0;f<nf;f++) if(fr[f]>=thr){ acc+=fr[f]*fr[f]; cnt++; }
    return cnt>0?Math.Sqrt(acc/cnt):0;
  }
  public static int MaxAbs(short[] s){ int m=0; for(int i=0;i<s.Length;i++){ int a=Math.Abs((int)s[i]); if(a>m)m=a; } return m; }
  public static double GainDb(double g){ return 20.0*Math.Log10(g); }

  // Soft-knee peak shaper: linear below knee, tanh bend knee->ceil, hard ceiling at ceil.
  // Reports how many samples were shaped and the largest gain reduction applied (dB).
  public static short[] Limit(short[] s, double g, double kneeFrac, double ceilFrac,
                              out int touched, out double maxCutDb){
    touched=0; maxCutDb=0;
    double knee=32767.0*kneeFrac, ceil=32767.0*ceilFrac, span=ceil-knee;
    short[] o=new short[s.Length];
    for(int i=0;i<s.Length;i++){
      double v=s[i]*g;
      double a=Math.Abs(v), sg=v<0?-1.0:1.0;
      double r;
      if(a<=knee) r=a;
      else {
        touched++;
        r = knee + span*Math.Tanh((a-knee)/span);
        if(r>ceil) r=ceil;
        if(a>r){ double cut=20.0*Math.Log10(a/r); if(cut>maxCutDb) maxCutDb=cut; }
      }
      long q=(long)Math.Round(sg*r);
      if(q>32767)q=32767; if(q<-32767)q=-32767;
      o[i]=(short)q;
    }
    return o;
  }
  public static void Write(string path, short[] s, int rate){
    byte[] data=new byte[s.Length*2];
    for(int i=0;i<s.Length;i++){ data[i*2]=(byte)(s[i]&0xFF); data[i*2+1]=(byte)((s[i]>>8)&0xFF); }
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

$fs = 32767.0
$targetEsp = 0.20098   # espeak 5 being replaced
$targetRet = 0.17930   # retail GLA unit voice, same gated measure

$rows=@()
foreach($f in (Get-ChildItem $InDir -Filter *.wav | Sort-Object Name)){
  $rate=0
  $s=[WV3]::Read($f.FullName,[ref]$rate)
  $rows += [pscustomobject]@{ Name=[IO.Path]::GetFileNameWithoutExtension($f.Name); Rate=$rate; S=$s; Gated=[WV3]::Gated($s,$rate); Peak=[WV3]::MaxAbs($s) }
}
$grokGated = ($rows.Gated | Measure-Object -Average).Average
$eq=@{}; foreach($r in $rows){ $eq[$r.Name]=$grokGated/$r.Gated }

Write-Host "sibling equalisation slopes (preserve the 5-way relationship):"
foreach($r in $rows){ Write-Host ("  {0,-26} {1,6:N4}  ({2,5:N2} dB)" -f $r.Name,$eq[$r.Name],[WV3]::GainDb($eq[$r.Name])) }

# --- A: max common clean gain -------------------------------------------------------------
$gA = [double]::MaxValue
foreach($r in $rows){
  $g = $fs/($r.Peak*$eq[$r.Name])
  if($g -lt $gA){ $gA=$g; $bind=$r.Name }
}

# --- produce a table for a given global gain, optionally limited -------------------------
function Evaluate([double]$G, [switch]$Limit, [double]$knee=0.60, [double]$ceil=0.9766){
  $out=@()
  foreach($r in $rows){
    $g = $eq[$r.Name]*$G
    if($Limit){
      $t=0; $mcut=0.0
      $o = [WV3]::Limit($r.S,$g,$knee,$ceil,[ref]$t,[ref]$mcut)
      $out += [pscustomobject]@{ Name=$r.Name; Gain=$g; PeakPct=100.0*[WV3]::MaxAbs($o)/$fs; Gated=[WV3]::Gated($o,$r.Rate); TouchPct=100.0*$t/$r.S.Length; MaxCut=$mcut }
    } else {
      $out += [pscustomobject]@{ Name=$r.Name; Gain=$g; PeakPct=100.0*$r.Peak*$g/$fs; Gated=$r.Gated*$g; TouchPct=0.0; MaxCut=0.0 }
    }
  }
  return ,$out
}
function ShowTable($label,$tbl){
  Write-Host ""
  Write-Host "=== $label ==="
  Write-Host ("  {0,-26} {1,7} {2,7} {3,9} {4,10} {5,9}" -f 'clip','gainDb','peak%','gatedRMS','vsEsp_db','shaped%')
  foreach($x in $tbl){
    Write-Host ("  {0,-26} {1,7:N2} {2,7:N2} {3,9:N4} {4,10:+0.00;-0.00} {5,9:N3}" -f $x.Name,[WV3]::GainDb($x.Gain),$x.PeakPct,$x.Gated,(20*[Math]::Log10($x.Gated/$targetEsp)),$x.TouchPct)
  }
  $meanG = ($tbl.Gated | Measure-Object -Average).Average
  $mx = ($tbl.PeakPct | Measure-Object -Maximum).Maximum
  $tp = ($tbl.TouchPct | Measure-Object -Average).Average
  $mc = ($tbl.MaxCut | Measure-Object -Maximum).Maximum
  Write-Host ("  SET mean gatedRMS {0:N4} | vs espeak {1:+0.00;-0.00} dB | vs retail {2:+0.00;-0.00} dB | max peak {3:N2}% | mean shaped {4:N3}% | max cut {5:N2} dB" -f `
    $meanG,(20*[Math]::Log10($meanG/$targetEsp)),(20*[Math]::Log10($meanG/$targetRet)),$mx,$tp,$mc)
  return $meanG
}

ShowTable ("A  max clean gain (binding clip: {0}) - zero shaping" -f $bind) (Evaluate $gA) | Out-Null

# target gains
$gEsp = $targetEsp/$grokGated
$gRet = $targetRet/$grokGated
$g65  = [Math]::Pow(10,6.5/20)

ShowTable "C  brief's literal +6.5 dB, no shaping" (Evaluate $g65) | Out-Null
$t1 = Evaluate $gRet -Limit
ShowTable ("B1 gain to RETAIL level ({0:N2} dB) + soft-knee limit" -f [WV3]::GainDb($gRet)) $t1 | Out-Null
$t2 = Evaluate $gEsp -Limit
ShowTable ("B2 gain to ESPEAK level ({0:N2} dB) + soft-knee limit" -f [WV3]::GainDb($gEsp)) $t2 | Out-Null

if($OutDir -ne ''){
  New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
  $t=0; $m=0.0
  foreach($r in $rows){
    $g = $eq[$r.Name]*$gEsp
    $o = [WV3]::Limit($r.S,$g,0.60,0.9766,[ref]$t,[ref]$m)
    [WV3]::Write((Join-Path $OutDir ($r.Name+'.wav')),$o,$r.Rate)
  }
  Write-Host ""
  Write-Host "B2 written to $OutDir"
}
"RESULT: EXPERIMENTED"

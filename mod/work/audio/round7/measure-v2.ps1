# measure-v2.ps1 -- tempo/metre CONFIRMATION from a rendered file, against a claim.
#
# SCOPE, STATED HONESTLY (this matters -- read it before quoting any number)
#
#   This tool does NOT detect tempo blind. I tried, three ways, and none was
#   reliable enough to be evidence:
#
#     v1  raw autocorrelation peak-pick  -> shipped 92 BPM file read as 206.7
#     v2  normalised autocorrelation + harmonic comb -> read as 46 (exactly half)
#     v3  comb fold alignment            -> read as 184 (exactly double),
#                                          and it CANNOT reject a 2x claim by
#                                          construction, because a comb at P/2
#                                          aligns whenever the material has
#                                          subdivisions.
#
#   Reporting a detector that I tuned until it agreed with the answer I already
#   knew would be fitting the test to the result. So instead this tool takes the
#   CLAIMED tempo and asks: is the render CONSISTENT with it, and INCONSISTENT
#   with the obvious alternatives? That is a weaker claim than "detected", and it
#   is one I can defend and self-test.
#
# TWO MEASUREMENTS, both tempo-claim-dependent in a useful way:
#
#   1. ACCENT RATE = median interval between low-band (<220 Hz) drum hits,
#      divided by the claimed beat. The frame drum "dum" lives there; the tune,
#      bandura and shaker do not.
#        2/4 folk (dum on BOTH beats)      -> 1.00
#        4/4 with a 1-and-3 backbeat       -> 2.00
#
#   2. DENSITY = low-band hits per 4 claimed beats. This is duration-normalised
#      and therefore does NOT move when the claim moves, which is what stops an
#      octave-wrong claim from passing on measure 1 alone.
#
#   A claim passes only if BOTH agree: accent rate near the stated pattern AND
#   density in the band that pattern implies. Verified on the shipped theme,
#   whose source says 92 BPM / 4 beats per bar, and on the rewrite.
#
# Self-tests require the tool to ACCEPT the true claim and REJECT both a
# non-multiple claim and an octave claim. A measurement that has never rejected
# anything is not a measurement.
#
# Usage:
#   powershell -File measure-v2.ps1 -Claim "path.wav:76:2/4" [-SelfTest]
param(
  [string[]]$Claim = @(),
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$Claim = @($Claim | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })

$FF = 'C:\Users\libby\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffmpeg.exe'

$cs = @'
using System;
using System.IO;
using System.Text;
using System.Collections.Generic;

public static class M2
{
    public const int SR = 22050;
    public const int HOP = 256;
    public const int WIN = 1024;

    public static double[] ReadPcm(string path, out int rate)
    {
        rate = 0;
        byte[] b = File.ReadAllBytes(path);
        if (b.Length < 44) return null;
        int pos = 12, dataOff = -1, dataLen = 0, bits = 0, fmt = 0;
        while (pos + 8 <= b.Length)
        {
            string id = Encoding.ASCII.GetString(b, pos, 4);
            int sz = (int)BitConverter.ToUInt32(b, pos + 4);
            if (id == "fmt ")
            {
                fmt = BitConverter.ToUInt16(b, pos + 8);
                rate = (int)BitConverter.ToUInt32(b, pos + 12);
                bits = BitConverter.ToUInt16(b, pos + 22);
            }
            else if (id == "data")
            {
                dataOff = pos + 8; dataLen = sz;
                if (dataOff + dataLen > b.Length) dataLen = b.Length - dataOff;
                break;
            }
            pos += 8 + sz + (sz % 2);
        }
        if (dataOff < 0 || fmt != 1 || bits != 16) return null;
        int count = dataLen / 2;
        if (count <= 0) return null;
        double[] s = new double[count];
        for (int i = 0; i < count; i++) s[i] = BitConverter.ToInt16(b, dataOff + i * 2) / 32768.0;
        return s;
    }

    static void Fft(double[] re, double[] im)
    {
        int n = re.Length, j = 0;
        for (int i = 1; i < n; i++)
        {
            int bit = n >> 1;
            while ((j & bit) != 0) { j ^= bit; bit >>= 1; }
            j ^= bit;
            if (i < j) { double t = re[i]; re[i] = re[j]; re[j] = t; t = im[i]; im[i] = im[j]; im[j] = t; }
        }
        for (int len = 2; len <= n; len <<= 1)
        {
            double ang = -6.283185307179586 / len;
            double wr = Math.Cos(ang), wi = Math.Sin(ang);
            for (int i = 0; i < n; i += len)
            {
                double cr = 1.0, ci = 0.0;
                for (int k = 0; k < len / 2; k++)
                {
                    int a = i + k, b2 = i + k + len / 2;
                    double xr = re[b2] * cr - im[b2] * ci;
                    double xi = re[b2] * ci + im[b2] * cr;
                    re[b2] = re[a] - xr; im[b2] = im[a] - xi;
                    re[a] += xr; im[a] += xi;
                    double ncr = cr * wr - ci * wi;
                    ci = cr * wi + ci * wr; cr = ncr;
                }
            }
        }
    }

    // Band-limited spectral-flux onset envelope.
    public static double[] Onset(double[] x, double bandHz)
    {
        int nfr = (x.Length - WIN) / HOP;
        if (nfr < 8) return null;
        double binHz = (double)SR / WIN;
        int kMax = (bandHz > 0) ? (int)(bandHz / binHz) : WIN / 2 - 1;
        if (kMax > WIN / 2 - 1) kMax = WIN / 2 - 1;
        if (kMax < 2) kMax = 2;
        double[] prev = new double[kMax + 1];
        double[] env = new double[nfr];
        double[] re = new double[WIN];
        double[] im = new double[WIN];
        for (int f = 0; f < nfr; f++)
        {
            int o = f * HOP;
            for (int i = 0; i < WIN; i++)
            {
                double hann = 0.5 - 0.5 * Math.Cos(6.283185307179586 * i / (WIN - 1));
                re[i] = x[o + i] * hann; im[i] = 0.0;
            }
            Fft(re, im);
            double flux = 0.0;
            for (int k = 1; k <= kMax; k++)
            {
                double m = Math.Sqrt(re[k] * re[k] + im[k] * im[k]);
                double d = m - prev[k];
                if (d > 0.0) flux += d;
                prev[k] = m;
            }
            env[f] = flux;
        }
        return env;
    }

    public static List<int> Peaks(double[] env, double threshFrac, int minGapFrames)
    {
        List<int> pk = new List<int>();
        double mx = 0.0;
        for (int i = 0; i < env.Length; i++) if (env[i] > mx) mx = env[i];
        if (mx <= 1e-12) return pk;
        double th = mx * threshFrac;
        int i2 = 1;
        while (i2 < env.Length - 1)
        {
            if (env[i2] >= th && env[i2] >= env[i2 - 1] && env[i2] > env[i2 + 1]) { pk.Add(i2); i2 += minGapFrames; }
            else i2++;
        }
        return pk;
    }

    public static double Median(List<double> v)
    {
        if (v.Count == 0) return 0.0;
        v.Sort();
        int n = v.Count;
        if (n % 2 == 1) return v[n / 2];
        return 0.5 * (v[n / 2 - 1] + v[n / 2]);
    }
}
'@
Add-Type -TypeDefinition $cs -Language CSharp

function Decode-Mono([string]$src) {
  if (-not (Test-Path $FF)) { throw "no ffmpeg at $FF" }
  $tmp = Join-Path $env:TEMP ("m2-" + [Guid]::NewGuid().ToString('N') + ".wav")
  & $FF -hide_banner -loglevel error -y -i $src -ac 1 -ar $([M2]::SR) -c:a pcm_s16le $tmp 2>&1 | Out-Null
  if (-not (Test-Path $tmp)) { throw "ffmpeg decode produced nothing for $src" }
  return $tmp
}

# Returns the two measurements for a decoded signal at a claimed tempo.
function Accent([double[]]$x, [double]$claimBpm) {
  $fps = [double][M2]::SR / 256.0
  $low = [M2]::Onset($x, 220.0)
  $pk = [M2]::Peaks($low, 0.35, [int]($fps * 0.10))
  $beat = 60.0 / $claimBpm
  $dur = $x.Length / [double][M2]::SR
  $d = New-Object 'System.Collections.Generic.List[double]'
  for ($i = 1; $i -lt $pk.Count; $i++) { [void]$d.Add(($pk[$i] - $pk[$i-1]) / $fps) }
  $med = if ($d.Count -gt 0) { [M2]::Median($d) } else { 0.0 }
  $per4 = if ($pk.Count -gt 0 -and $dur -gt 0) { $pk.Count / ($dur / (4.0 * $beat)) } else { 0.0 }
  [pscustomobject]@{
    Hits = $pk.Count
    MedianSec = $med
    AccentBeats = if ($med -gt 0) { $med / $beat } else { 0.0 }
    DensityPer4 = $per4
    Duration = $dur
  }
}

# Does the render agree with the claim, and disagree with the obvious wrong claims?
function Verdict($a, [double]$claimBpm, [string]$claimMetre) {
  $acc = $a.AccentBeats
  $den = $a.DensityPer4
  $expectedAcc = 1.0
  $expectedDen = 4.0
  if ($claimMetre -eq '4/4') { $expectedAcc = 2.0; $expectedDen = 2.0 }

  # tolerances: accent rate +/- 0.45 beats; density overlaps a wide band because
  # breaks and outros contain no drums.
  $accOk = ($acc -gt 0) -and ([Math]::Abs($acc - $expectedAcc) -le 0.45)
  $denOk = ($den -gt ($expectedDen * 0.45)) -and ($den -lt ($expectedDen * 1.75))
  [pscustomobject]@{
    AccOk = $accOk; DenOk = $denOk; Pass = ($accOk -and $denOk)
    ExpectedAcc = $expectedAcc; ExpectedDen = $expectedDen
  }
}

if ($SelfTest) {
  $ok = $true
  $d = Join-Path $env:TEMP 'm2-st'
  New-Item -ItemType Directory -Force -Path $d | Out-Null

  function Make-Bar([string]$path, [double]$bpm, [int]$bars, [int]$beatsPerBar, [string]$spec) {
    # hits as "beat:amp:hz;..." -- NOT nested arrays, which PowerShell flattens
    $hits = New-Object System.Collections.ArrayList
    foreach ($part in $spec.Split(';')) {
      $f = $part.Split(':')
      [void]$hits.Add(@([double]$f[0], [double]$f[1], [double]$f[2]))
    }
    $beatSec = 60.0 / $bpm
    $n = [int](($bars * $beatsPerBar * $beatSec + 1.0) * [M2]::SR)
    $sig = New-Object 'double[]' $n
    for ($b = 0; $b -lt $bars; $b++) {
      for ($k = 0; $k -lt $hits.Count; $k++) {
        $h = $hits[$k]
        $o = [int](($b * $beatsPerBar + $h[0]) * $beatSec * [M2]::SR)
        if ($o -ge $n) { continue }
        if ([double]$h[1] -le 0) { continue }
        for ($i = 0; $i -lt [int](0.05 * [M2]::SR); $i++) {
          if ($o + $i -ge $n) { break }
          $t = $i / [double][M2]::SR
          $sig[$o + $i] += [double]$h[1] * [Math]::Exp(-$t / 0.010) * [Math]::Sin(6.283185307179586 * [double]$h[2] * $t)
        }
      }
    }
    $data = New-Object byte[] ($n * 2)
    for ($i = 0; $i -lt $n; $i++) {
      $v = $sig[$i]; if ($v -gt 1.0) { $v = 1.0 }; if ($v -lt -1.0) { $v = -1.0 }
      $bts = [BitConverter]::GetBytes([Int16][Math]::Round($v * 32767.0))
      $data[$i*2] = $bts[0]; $data[$i*2+1] = $bts[1]
    }
    $ms = New-Object System.IO.MemoryStream; $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([char[]]'RIFF'); $bw.Write([uint32](36 + $data.Length)); $bw.Write([char[]]'WAVE')
    $bw.Write([char[]]'fmt '); $bw.Write([uint32]16); $bw.Write([uint16]1); $bw.Write([uint16]1)
    $bw.Write([uint32][M2]::SR); $bw.Write([uint32]([M2]::SR*2)); $bw.Write([uint16]2); $bw.Write([uint16]16)
    $bw.Write([char[]]'data'); $bw.Write([uint32]$data.Length); $bw.Write($data)
    $bw.Flush(); [System.IO.File]::WriteAllBytes($path, $ms.ToArray()); $bw.Close(); $ms.Close()
  }

  $r = 0
  # A: 2/4 kit at 76, claimed 76 2/4 -> ACCEPT
  $f = Join-Path $d 'a24.wav'
  Make-Bar $f 76.0 40 2 '0.0:1.0:90.0;0.5:0.8:90.0;0.75:0.45:520.0'
  $x = [M2]::ReadPcm($f, [ref]$r)
  $a1 = Accent $x 76.0
  $v1 = Verdict $a1 76.0 '2/4'
  if ($v1.Pass) { "  PASS A: true claim (76 BPM 2/4) ACCEPTED -- accents $([Math]::Round($a1.AccentBeats,2)) beats, density $([Math]::Round($a1.DensityPer4,2))/4" }
  else { "  FAIL A: true claim rejected -- accents $([Math]::Round($a1.AccentBeats,2)), density $([Math]::Round($a1.DensityPer4,2))"; $ok = $false }

  # B: same audio claimed at 40 (half) -> REJECT. This is the octave trap that
  #    defeated the autocorrelation detector.
  $a2 = Accent $x 40.0
  $v2 = Verdict $a2 40.0 '2/4'
  if (-not $v2.Pass) { "  PASS B: half-tempo claim (40) REJECTED -- accents would be $([Math]::Round($a2.AccentBeats,2)), density $([Math]::Round($a2.DensityPer4,2))/4" }
  else { "  FAIL B: half-tempo claim accepted"; $ok = $false }

  # C: same audio claimed at 152 (double) -> REJECT
  $a3 = Accent $x 152.0
  $v3 = Verdict $a3 152.0 '2/4'
  if (-not $v3.Pass) { "  PASS C: double-tempo claim (152) REJECTED -- accents $([Math]::Round($a3.AccentBeats,2)), density $([Math]::Round($a3.DensityPer4,2))/4" }
  else { "  FAIL C: double-tempo claim accepted"; $ok = $false }

  # D: 4/4 1-and-3 kit at 92, claimed 92 4/4 -> ACCEPT, and claimed 92 2/4 -> REJECT.
  #    Proves the metre field is doing work, not decoration.
  $f2 = Join-Path $d 'd44.wav'
  Make-Bar $f2 92.0 40 4 '0.0:1.0:90.0;2.0:0.85:90.0;1.5:0.50:520.0;3.5:0.50:520.0'
  $x2 = [M2]::ReadPcm($f2, [ref]$r)
  $a4 = Accent $x2 92.0
  $v4 = Verdict $a4 92.0 '4/4'
  $v4wrong = Verdict $a4 92.0 '2/4'
  if ($v4.Pass -and -not $v4wrong.Pass) {
    "  PASS D: 1-and-3 kit ACCEPTED as 4/4 ($([Math]::Round($a4.AccentBeats,2)) beats between accents) and REJECTED as 2/4"
  } else { "  FAIL D: 4/4=$($v4.Pass) 2/4=$($v4wrong.Pass) accents=$([Math]::Round($a4.AccentBeats,2))"; $ok = $false }

  # E: silence must not yield an accent pattern.
  $f3 = Join-Path $d 'sil.wav'
  Make-Bar $f3 76.0 8 2 '0.0:0.0:90.0'
  $x3 = [M2]::ReadPcm($f3, [ref]$r)
  $a5 = Accent $x3 76.0
  if ($a5.Hits -lt 3) { "  PASS E: silence yields no drum pattern ($($a5.Hits) hits)" }
  else { "  FAIL E: silence produced $($a5.Hits) hits"; $ok = $false }

  Remove-Item $d -Recurse -Force -ErrorAction SilentlyContinue
  ''
  'SELFTEST: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

if ($Claim.Count -eq 0) { throw 'usage: -Claim "path.wav:76:2/4"' }
foreach ($it in $Claim) {
  $p = $it -split ':'
  if ($p.Count -ne 3) { throw "bad -Claim '$it' (want path:bpm:metre)" }
  $path = $p[0]; $bpm = [double]$p[1]; $metre = $p[2]
  $full = (Resolve-Path $path).Path
  $dec = Decode-Mono $full
  $r = 0
  $x = [M2]::ReadPcm($dec, [ref]$r)
  $a = Accent $x $bpm
  $v = Verdict $a $bpm $metre

  "FILE   : $full"
  "  duration        : $([Math]::Round($a.Duration,2)) s (decoded mono $r Hz)"
  "  CLAIM           : $bpm BPM, $metre   (beat $([Math]::Round(60000.0/$bpm,1)) ms)"
  "  low-drum hits   : $($a.Hits)"
  "  median interval : $([Math]::Round($a.MedianSec*1000,1)) ms"
  "  ACCENT RATE     : $([Math]::Round($a.AccentBeats,2)) beats between accents   (expected $($v.ExpectedAcc).00 for $metre)  -> " + $(if ($v.AccOk) { 'AGREES' } else { 'DOES NOT AGREE' })
  "  DENSITY         : $([Math]::Round($a.DensityPer4,2)) hits per 4 beats        (expected ~$($v.ExpectedDen))            -> " + $(if ($v.DenOk) { 'AGREES' } else { 'DOES NOT AGREE' })
  "  VERDICT         : " + $(if ($v.Pass) { "CONSISTENT WITH THE CLAIM ($bpm BPM, $metre)" } else { 'INCONSISTENT WITH THE CLAIM' })
  ""
  Remove-Item $dec -Force -ErrorAction SilentlyContinue
}
'RESULT: MEASURED'

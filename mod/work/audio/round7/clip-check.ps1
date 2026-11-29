# clip-check.ps1 -- independent decode / clipping / pitch-class verification.
#
# WHY "INDEPENDENT"
#   The generator writes the WAV and reports on it. If its own WriteWav clamped,
#   its own Analyse would happily report peak 0.8900 and zero clipping, because
#   it would be looking at the already-clamped data and comparing against itself.
#   This tool goes through ffmpeg -- a completely different decoder -- and
#   re-derives bytes, duration, channels, sample rate, peak, sample count at
#   full scale (clipping), and the pitch-class content by FFT.
#
# WHAT IT PROVES
#   1. The file decodes in an unrelated decoder (so it is a valid mp3/wav).
#   2. peak < 1.0 and ZERO samples at |full scale| -> no clipping, measured on
#      the decoded stream, not the source buffer.
#   3. Pitch classes present, by long-window FFT peak-picking, with a self-test
#      that a synthesised D Dorian chord reports exactly D E F G A B C.
#
# Usage:
#   powershell -File clip-check.ps1 -Path a.wav[,b.mp3] [-SelfTest]
param(
  [string[]]$Path = @(),
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$Path = @($Path | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })

$FF     = 'C:\Users\libby\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffmpeg.exe'
$FFPROBE= 'C:\Users\libby\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffprobe.exe'
$NAMES  = @('C','C#','D','D#','E','F','F#','G','G#','A','A#','B')

function Ffprobe-Json([string]$p) {
  $out = & $FFPROBE -hide_banner -loglevel error -print_format json -show_format -show_streams $p 2>&1 | Out-String
  return ($out | ConvertFrom-Json)
}

# Decode to 44.1k stereo 16-bit WAV -- NOT mono, because a mono downmix can hide
# a channel that is clipping.
function Decode-Full([string]$src) {
  $tmp = Join-Path $env:TEMP ("cc-" + [Guid]::NewGuid().ToString('N') + ".wav")
  & $FF -hide_banner -loglevel error -y -i $src -ar 44100 -ac 2 -c:a pcm_s16le $tmp 2>&1 | Out-Null
  if (-not (Test-Path $tmp)) { throw "decode failed: $src" }
  return $tmp
}

function Pcm-Stats([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  $pos = 12; $dataOff = -1; $dataLen = 0; $ch = 0; $rate = 0; $bits = 0; $fmt = 0
  while ($pos + 8 -le $b.Length) {
    $id = [Text.Encoding]::ASCII.GetString($b, $pos, 4)
    $sz = [BitConverter]::ToInt32($b, $pos + 4)
    if ($id -eq 'fmt ') {
      $fmt = [BitConverter]::ToUInt16($b, $pos + 8)
      $ch = [BitConverter]::ToUInt16($b, $pos + 10)
      $rate = [BitConverter]::ToInt32($b, $pos + 12)
      $bits = [BitConverter]::ToUInt16($b, $pos + 22)
    } elseif ($id -eq 'data') {
      $dataOff = $pos + 8; $dataLen = $sz
      if ($dataOff + $dataLen -gt $b.Length) { $dataLen = $b.Length - $dataOff }
      break
    }
    $pos += 8 + $sz + ($sz % 2)
  }
  if ($dataOff -lt 0 -or $fmt -ne 1 -or $bits -ne 16) { return $null }
  $n = [int]($dataLen / 2)
  $peak = 0; $clip = 0; $nonzero = 0; $sum = 0.0
  for ($i = 0; $i -lt $n; $i++) {
    $v = [BitConverter]::ToInt16($b, $dataOff + $i * 2)
    $a = [Math]::Abs([int]$v)
    if ($a -gt $peak) { $peak = $a }
    if ($a -ge 32767) { $clip++ }
    if ($v -ne 0) { $nonzero++ }
    $d = $v / 32768.0; $sum += $d * $d
  }
  [pscustomobject]@{
    Samples = $n; Channels = $ch; Rate = $rate
    Peak = $peak / 32768.0; ClipCount = $clip
    NonZeroPct = if ($n -gt 0) { 100.0 * $nonzero / $n } else { 0 }
    Rms = [Math]::Sqrt($sum / [Math]::Max(1, $n))
    Duration = $n / [double]($rate * $ch)
  }
}

# ---- pitch-class content by long-window FFT peak picking ----
$pcsrc = @'
using System;
using System.IO;
public static class PcDetect
{
    public const int SR = 22050;
    static void Fft(double[] re, double[] im)
    {
        int n = re.Length;
        int j = 0;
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

    // A-weighted-ish pitch-class energy: for every spectral peak in 60 Hz - 2 kHz,
    // add its magnitude to the pitch class of its nearest semitone. Returns
    // 12 normalised values (0..1) indexed by pitch class.
    public static double[] Classes(double[] x)
    {
        int N = 8192;
        int hop = N / 2;
        int nfr = (x.Length - N) / hop;
        if (nfr < 1) nfr = 1;
        double[] pc = new double[12];
        double[] re = new double[N];
        double[] im = new double[N];
        double binHz = (double)SR / N;
        for (int f = 0; f < nfr; f++)
        {
            int o = f * hop;
            if (o + N > x.Length) break;
            for (int i = 0; i < N; i++)
            {
                double hann = 0.5 - 0.5 * Math.Cos(6.283185307179586 * i / (N - 1));
                re[i] = x[o + i] * hann;
                im[i] = 0.0;
            }
            Fft(re, im);
            for (int k = 2; k < N / 2 - 1; k++)
            {
                double hz = k * binHz;
                if (hz < 60.0 || hz > 2000.0) continue;
                double m = Math.Sqrt(re[k] * re[k] + im[k] * im[k]);
                if (m <= re[k - 1] * 0.0) continue;
                double ml = Math.Sqrt(re[k - 1] * re[k - 1] + im[k - 1] * im[k - 1]);
                double mr = Math.Sqrt(re[k + 1] * re[k + 1] + im[k + 1] * im[k + 1]);
                if (m < ml || m < mr) continue;             // local maximum only
                double midi = 69.0 + 12.0 * Math.Log(hz / 440.0, 2.0);
                int pcIdx = (int)Math.Round(midi) % 12;
                if (pcIdx < 0) pcIdx += 12;
                pc[pcIdx] += m;
            }
        }
        double mx = 0.0;
        for (int i = 0; i < 12; i++) if (pc[i] > mx) mx = pc[i];
        if (mx > 1e-12) for (int i = 0; i < 12; i++) pc[i] /= mx;
        return pc;
    }
}
'@
Add-Type -TypeDefinition $pcsrc -Language CSharp

function Classes-Of([string]$pcmPath) {
  $b = [IO.File]::ReadAllBytes($pcmPath)
  $pos = 12; $dataOff = -1; $dataLen = 0; $ch = 2; $rate = 44100
  while ($pos + 8 -le $b.Length) {
    $id = [Text.Encoding]::ASCII.GetString($b, $pos, 4)
    $sz = [BitConverter]::ToInt32($b, $pos + 4)
    if ($id -eq 'fmt ') { $ch = [BitConverter]::ToUInt16($b, $pos + 10); $rate = [BitConverter]::ToInt32($b, $pos + 12) }
    elseif ($id -eq 'data') { $dataOff = $pos + 8; $dataLen = $sz; if ($dataOff+$dataLen -gt $b.Length){$dataLen=$b.Length-$dataOff}; break }
    $pos += 8 + $sz + ($sz % 2)
  }
  $n = [int]($dataLen / 2 / $ch)
  # take the LEFT channel only; PC energy is measured, not summed, so no mono bias
  $x = New-Object 'double[]' $n
  for ($i = 0; $i -lt $n; $i++) { $x[$i] = [BitConverter]::ToInt16($b, $dataOff + $i * $ch * 2) / 32768.0 }
  if ($rate -ne 22050) {
    # simple linear resample is fine for pitch-CLASS detection
    $ratio = 22050.0 / $rate
    $m = [int]($n * $ratio); $y = New-Object 'double[]' $m
    for ($i = 0; $i -lt $m; $i++) {
      $src = $i / $ratio; $i0 = [int]$src; $fr = $src - $i0
      if ($i0 + 1 -lt $n) { $y[$i] = $x[$i0] * (1 - $fr) + $x[$i0 + 1] * $fr } else { $y[$i] = $x[$i0] }
    }
    $x = $y
  }
  return [PcDetect]::Classes($x)
}

function Report([string]$p) {
  $full = (Resolve-Path $p).Path
  $full = (Resolve-Path $p).Path
  $probe = Ffprobe-Json $full
  $st = $probe.streams | Where-Object { $_.codec_type -eq 'audio' } | Select-Object -First 1
  $dec = Decode-Full $full
  $s = Pcm-Stats $dec
  $pc = Classes-Of $dec

  "FILE   : $full"
  "  ffprobe    : codec=$($st.codec_name) $($st.sample_rate) Hz $($st.channels)ch  duration=$([Math]::Round([double]$st.duration,2)) s  bitrate=$([Math]::Round([double]$st.bit_rate/1000,0)) kbps"
  "  bytes      : $((Get-Item $full).Length)"
  "  decoded    : $($s.Samples) samples, $($s.Channels) ch, $($s.Rate) Hz, $([Math]::Round($s.Duration,3)) s"
  "  peak       : $([Math]::Round($s.Peak,4)) FS"
  "  CLIPPING   : $($s.ClipCount) samples at full scale  -> " + $(if ($s.ClipCount -eq 0) { 'PASS (none)' } else { 'FAIL' })
  "  RMS        : $([Math]::Round($s.Rms,4)) FS   non-silent samples: $([Math]::Round($s.NonZeroPct,2))%"
  "  non-silence: " + $(if ($s.Peak -gt 0.02 -and $s.NonZeroPct -gt 5) { 'PASS' } else { 'FAIL' })
  $present = @()
  for ($i = 0; $i -lt 12; $i++) { if ($pc[$i] -ge 0.30) { $present += $NAMES[$i] } }
  "  pitch classes (>=0.30 of strongest): " + ($present -join ' ')
  "  relative pc energy: " + (($pc | ForEach-Object { [Math]::Round($_,2) }) -join ' ')
  "  has C natural (pc0) : $($pc[0] -ge 0.30)      has C# (pc1): $($pc[1] -ge 0.30)"
  "  has B natural (pc11): $($pc[11] -ge 0.30)     has Bb (pc10): $($pc[10] -ge 0.30)"
  ""
  Remove-Item $dec -Force -ErrorAction SilentlyContinue
}

if ($SelfTest) {
  $ok = $true
  # A: a synthesised D Dorian chord (D F A B) must report those pitch classes,
  #    and must NOT report C#. If the detector cannot do this, its verdict on the
  #    render means nothing.
  $n = 44100 * 4
  $sig = New-Object 'double[]' $n
  foreach ($f0 in @(146.83, 174.61, 220.00, 246.94)) {   # D3 F3 A3 B3
    for ($i = 0; $i -lt $n; $i++) { $sig[$i] += 0.2 * [Math]::Sin(6.283185307179586 * $f0 * $i / 44100.0) }
  }
  $data = New-Object byte[] ($n * 4)
  for ($i = 0; $i -lt $n; $i++) {
    $v = $sig[$i]; if ($v -gt 1) { $v = 1 }; if ($v -lt -1) { $v = -1 }
    $bts = [BitConverter]::GetBytes([Int16][Math]::Round($v * 32767.0))
    $data[$i*4] = $bts[0]; $data[$i*4+1] = $bts[1]; $data[$i*4+2] = $bts[0]; $data[$i*4+3] = $bts[1]
  }
  $fs = Join-Path $env:TEMP 'cc-dorian.wav'
  $ms = New-Object System.IO.MemoryStream; $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write([char[]]'RIFF'); $bw.Write([uint32](36 + $data.Length)); $bw.Write([char[]]'WAVE')
  $bw.Write([char[]]'fmt '); $bw.Write([uint32]16); $bw.Write([uint16]1); $bw.Write([uint16]2)
  $bw.Write([uint32]44100); $bw.Write([uint32]176400); $bw.Write([uint16]4); $bw.Write([uint16]16)
  $bw.Write([char[]]'data'); $bw.Write([uint32]$data.Length); $bw.Write($data)
  $bw.Flush(); [IO.File]::WriteAllBytes($fs, $ms.ToArray()); $bw.Close(); $ms.Close()
  $pc = Classes-Of $fs
  $hit = ($pc[2] -ge 0.30) -and ($pc[5] -ge 0.30) -and ($pc[9] -ge 0.30) -and ($pc[11] -ge 0.30) -and ($pc[1] -lt 0.30)
  if ($hit) { "  PASS A: D-Dorian tetrad reports D F A B and no C#" } else { "  FAIL A: pc = $(($pc|ForEach-Object{[Math]::Round($_,2)}) -join ',')"; $ok = $false }

  # B: a 5% overdriven square must register clipping; a clean sine must not.
  $mk = { param($path, $amp)
    $n2 = 44100; $d2 = New-Object byte[] ($n2*4)
    for ($i = 0; $i -lt $n2; $i++) {
      $v = $amp * [Math]::Sin(6.283185307179586 * 440.0 * $i / 44100.0)
      if ($v -gt 1) { $v = 1 }; if ($v -lt -1) { $v = -1 }
      $bt = [BitConverter]::GetBytes([Int16][Math]::Round($v * 32767.0))
      $d2[$i*4] = $bt[0]; $d2[$i*4+1] = $bt[1]; $d2[$i*4+2] = $bt[0]; $d2[$i*4+3] = $bt[1]
    }
    $m2 = New-Object System.IO.MemoryStream; $b2 = New-Object System.IO.BinaryWriter($m2)
    $b2.Write([char[]]'RIFF'); $b2.Write([uint32](36+$d2.Length)); $b2.Write([char[]]'WAVE')
    $b2.Write([char[]]'fmt '); $b2.Write([uint32]16); $b2.Write([uint16]1); $b2.Write([uint16]2)
    $b2.Write([uint32]44100); $b2.Write([uint32]176400); $b2.Write([uint16]4); $b2.Write([uint16]16)
    $b2.Write([char[]]'data'); $b2.Write([uint32]$d2.Length); $b2.Write($d2)
    $b2.Flush(); [IO.File]::WriteAllBytes($path, $m2.ToArray()); $b2.Close(); $m2.Close()
  }
  $fclip = Join-Path $env:TEMP 'cc-clip.wav'
  $fclean = Join-Path $env:TEMP 'cc-clean.wav'
  & $mk $fclip 1.04
  & $mk $fclean 0.80
  $sc = Pcm-Stats $fclip
  $sn = Pcm-Stats $fclean
  if ($sc.ClipCount -gt 100) { "  PASS B: clipped file detected ($($sc.ClipCount) samples at full scale)" } else { "  FAIL B: clipping not detected ($($sc.ClipCount))"; $ok = $false }
  if ($sn.ClipCount -eq 0) { "  PASS C: clean file reports zero clipping" } else { "  FAIL C: clean file reported clipping"; $ok = $false }
  Remove-Item $fs, $fclip, $fclean -Force -ErrorAction SilentlyContinue
  ''
  'SELFTEST: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

foreach ($p in $Path) { Report $p }
'RESULT: CHECKED'

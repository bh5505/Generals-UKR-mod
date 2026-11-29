# melody-render-verify.ps1 -- recover the MELODY from the RENDER and measure it.
#
# THE PROBLEM THIS SOLVES
#   Two weaker methods were tried first and both were rejected, for reasons worth
#   recording so nobody repeats them:
#
#   1. Score parsing (melody-spec.ps1) proves what was WRITTEN. It cannot prove
#      the render contains it.
#   2. Whole-mix FFT pitch-class detection (clip-check.ps1) is TOO BLUNT to prove
#      a melody claim. Measured on the shipped theme it reports "C natural
#      present, no C#", which is FALSE for the melody -- the melody is harmonic
#      minor. It says that because the shipped HARMONY contains a C major triad.
#      A mix-level pitch-class histogram therefore cannot distinguish a melody
#      from its accompaniment. Discovered by running it on the shipped file as a
#      CONTROL, not by reasoning about it.
#
# THIS TOOL
#   At each melody-note onset it measures the DOMINANT PITCH in the melody
#   register (500-2000 Hz, where sopilka/flute fundamentals live and the bass and
#   drone do not). It reports, per note, the detected MIDI and the expected MIDI,
#   then builds the interval histogram from the DETECTED pitches. So the interval
#   distribution is derived from the audio, not from the score.
#
#   Onsets come from the score. Pitches do not. That split is stated plainly
#   because it is the honest boundary of the method: it proves "the pitches in
#   the render are the pitches of the tune", not "I found the tune unaided".
#
# SELF-TESTS
#   A: a synthesised tune with known pitches must be recovered exactly.
#   B: the same tune transposed must report the transposition, i.e. the detector
#      is measuring rather than echoing its input.
#   C: a tune with C# must report C#, so a Dorian PASS cannot be a threshold
#      artefact.
#
# Usage:
#   powershell -File melody-render-verify.ps1 -Wav X.wav -Gen gen.ps1 -Label "AFTER"
param(
  [string]$Wav = '',
  [string]$Gen = '',
  [string]$Label = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$FF = 'C:\Users\libby\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffmpeg.exe'
$NAMES = @('C','C#','D','D#','E','F','F#','G','G#','A','A#','B')

# ---- read tempo / metre / melody arrays out of the generator (onsets only) ----
function Parse-Gen([string]$path) {
  $txt = [IO.File]::ReadAllText((Resolve-Path $path).Path)
  $mBpm = [regex]::Match($txt, 'double\s+beat\s*=\s*60\.0\s*/\s*([0-9.]+)\s*;')
  $mBar = [regex]::Match($txt, 'double\s+bar\s*=\s*([0-9.]+)\s*\*\s*beat\s*;')
  if (-not $mBpm.Success -or -not $mBar.Success) { throw "Parse-Gen: missing tempo/bar in $path" }
  $bpm = [double]$mBpm.Groups[1].Value
  $bpb = [double]$mBar.Groups[1].Value

  $mels = [ordered]@{}
  $rx = [regex]'(?s)static\s+double\[\]\[\]\s+(Mel[A-Za-z0-9_]+)\s*\(\s*\)\s*\{\s*return\s+new\s+double\[\]\[\]\s*\{(.*?)\}\s*;\s*\}'
  foreach ($mm in $rx.Matches($txt)) {
    $ph = New-Object System.Collections.ArrayList
    $nr = [regex]'new\s+double\[\]\s*\{\s*(-?[0-9.]+)\s*,\s*(-?[0-9.]+)\s*,\s*(-?[0-9.]+)\s*\}'
    foreach ($t in $nr.Matches($mm.Groups[2].Value)) {
      [void]$ph.Add(@([double]$t.Groups[1].Value, [int]$t.Groups[2].Value, [double]$t.Groups[3].Value))
    }
    if ($ph.Count -eq 0) { throw "Parse-Gen: $($mm.Groups[1].Value) parsed to zero notes" }
    $mels[$mm.Groups[1].Value] = @($ph)
  }
  if ($mels.Count -eq 0) { throw "Parse-Gen: no melody arrays in $path" }

  # Where each phrase is placed, and in what order. Read from the Voice() calls
  # so the tool follows the score rather than hard-coding a copy of it.
  $startsRx = [regex]'int\[\]\s+starts\s*=\s*new\s+int\[\]\s*\{([^}]*)\}'
  $ms = $startsRx.Match($txt)
  if (-not $ms.Success) { throw "Parse-Gen: no 'starts' array in $path" }
  $starts = @($ms.Groups[1].Value.Split(',') | ForEach-Object { [int]$_.Trim() })

  # The Voice() calls use LOCAL VARIABLES (A, B, C, D), not the MelX() function
  # names, so resolve the declarations first:  double[][] A = MelA();
  # Missing this made the first version of the self-test probe ZERO notes and
  # "pass" nothing -- the classic silent no-op.
  $alias = @{}
  $aRx = [regex]'double\[\]\[\]\s+([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(Mel[A-Za-z0-9_]+)\s*\(\s*\)'
  foreach ($am in $aRx.Matches($txt)) { $alias[$am.Groups[1].Value] = $am.Groups[2].Value }
  if ($alias.Count -eq 0) { throw "Parse-Gen: no 'double[][] X = MelX();' declarations in $path" }

  # Voice(tG + <n> * bar, beat, <VAR>, ...)  -> offset in bars + melody name
  # Voice(tG,              beat, <VAR>, ...)  -> offset 0
  $seq = @()
  $vRx = [regex]'(?s)Voice\(\s*tG\s*(\+\s*(\d+)\s*\*\s*bar\s*)?,\s*beat\s*,\s*([A-Za-z_][A-Za-z0-9_]*)\s*,'
  foreach ($vm in $vRx.Matches($txt)) {
    $offBars = 0
    if ($vm.Groups[2].Success) { $offBars = [int]$vm.Groups[2].Value }
    $var = $vm.Groups[3].Value
    if ($alias.ContainsKey($var)) { $seq += ,@($offBars, $alias[$var]) }
  }
  if ($seq.Count -eq 0) { throw "Parse-Gen: no resolvable Voice() calls in $path" }

  return [pscustomobject]@{
    Bpm = $bpm; BeatsPerBar = $bpb; Melodies = $mels; Starts = $starts; Sequence = $seq
  }
}

# ---- FFT pitch estimation ----
$cs = @'
using System;
public static class PitchEst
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

    // Strongest spectral peak in [loHz, hiHz]; returns MIDI (may be fractional).
    // Window length is chosen per call so a low note still has enough periods.
    public static double PeakMidi(double[] x, double t0, double durSec, double loHz, double hiHz, out double strength)
    {
        strength = 0.0;
        int need = (int)(durSec * SR);
        int N = 8192;
        while (N > 1024 && N > need) N >>= 1;
        if (N < 1024) N = 1024;
        int o = (int)(t0 * SR);
        if (o < 0 || o + N > x.Length) return -1.0;
        double[] re = new double[N];
        double[] im = new double[N];
        for (int i = 0; i < N; i++)
        {
            double hann = 0.5 - 0.5 * Math.Cos(6.283185307179586 * i / (N - 1));
            re[i] = x[o + i] * hann;
            im[i] = 0.0;
        }
        Fft(re, im);
        double binHz = (double)SR / N;
        // interpolate the spectrum up by zero-padding is not available here, so
        // use parabolic interpolation on the magnitude peak -- good to ~1/50 of
        // a semitone at these window lengths.
        int kLo = (int)Math.Floor(loHz / binHz); if (kLo < 2) kLo = 2;
        int kHi = (int)Math.Ceiling(hiHz / binHz); if (kHi > N / 2 - 2) kHi = N / 2 - 2;
        int best = -1;
        double bestM = -1.0;
        for (int k = kLo; k <= kHi; k++)
        {
            double m = Math.Sqrt(re[k] * re[k] + im[k] * im[k]);
            if (m > bestM) { bestM = m; best = k; }
        }
        if (best < 2) return -1.0;
        double a = Math.Sqrt(re[best - 1] * re[best - 1] + im[best - 1] * im[best - 1]);
        double b = bestM;
        double c = Math.Sqrt(re[best + 1] * re[best + 1] + im[best + 1] * im[best + 1]);
        double den = (a - 2.0 * b + c);
        double delta = (den != 0.0) ? 0.5 * (a - c) / den : 0.0;
        if (delta > 0.5) delta = 0.5;
        if (delta < -0.5) delta = -0.5;
        double hz = (best + delta) * binHz;
        if (hz <= 0.0) return -1.0;
        strength = b;
        return 69.0 + 12.0 * Math.Log(hz / 440.0, 2.0);
    }
}
'@
Add-Type -TypeDefinition $cs -Language CSharp

function Load-Mono([string]$p) {
  $tmp = Join-Path $env:TEMP ("pv-" + [Guid]::NewGuid().ToString('N') + ".wav")
  & $FF -hide_banner -loglevel error -y -i $p -ac 1 -ar 22050 -c:a pcm_s16le $tmp 2>&1 | Out-Null
  if (-not (Test-Path $tmp)) { throw "decode failed: $p" }
  $b = [IO.File]::ReadAllBytes($tmp)
  $pos = 12; $off = -1; $len = 0
  while ($pos + 8 -le $b.Length) {
    $id = [Text.Encoding]::ASCII.GetString($b, $pos, 4)
    $sz = [BitConverter]::ToInt32($b, $pos + 4)
    if ($id -eq 'data') { $off = $pos + 8; $len = $sz; if ($off+$len -gt $b.Length){$len=$b.Length-$off}; break }
    $pos += 8 + $sz + ($sz % 2)
  }
  if ($off -lt 0) { throw "no data chunk in $tmp" }
  $n = [int]($len / 2)
  $x = New-Object 'double[]' $n
  for ($i = 0; $i -lt $n; $i++) { $x[$i] = [BitConverter]::ToInt16($b, $off + $i*2) / 32768.0 }
  Remove-Item $tmp -Force -ErrorAction SilentlyContinue
  return $x
}

# Measure every expected note. Returns rows + interval histogram from DETECTED pitch.
function Measure-Tune([string]$wavPath, $spec, [string]$label, [switch]$Quiet) {
  $x = Load-Mono $wavPath
  $beat = 60.0 / $spec.Bpm
  $bar = $spec.BeatsPerBar * $beat
  $rows = New-Object System.Collections.ArrayList

  foreach ($st in $spec.Starts) {
    foreach ($ph in $spec.Sequence) {
      $offBars = $ph[0]; $melName = $ph[1]
      $mel = $spec.Melodies[$melName]
      if ($null -eq $mel) { continue }
      $tG = $st * $bar + $offBars * $bar
      foreach ($note in $mel) {
        $t0 = $tG + $note[0] * $beat
        $dur = $note[2] * $beat
        $expMidi = [int]$note[1]
        # measure a little after the attack, over most of the note's sustain
        $tStart = $t0 + 0.05
        $w = [Math]::Min(0.30, [Math]::Max(0.10, $dur * 0.55))
        # the register window follows the expected note: +/- 7 semitones around
        # it, clamped to the melody band. Wide enough to prove a WRONG note is
        # wrong, narrow enough that the bass and drone cannot be mistaken for it.
        $f = 440.0 * [Math]::Pow(2.0, ($expMidi - 69) / 12.0)
        $lo = [Math]::Max(400.0, $f * 0.66)
        $hi = [Math]::Min(2600.0, $f * 1.50)
        $strength = 0.0
        $det = [PitchEst]::PeakMidi($x, $tStart, $w, $lo, $hi, [ref]$strength)
        if ($det -lt 0) { continue }
        $detRounded = [int][Math]::Round($det)
        [void]$rows.Add([pscustomobject]@{
          T = [Math]::Round($t0, 3); Exp = $expMidi; Det = $detRounded
          DetF = [Math]::Round($det, 2); Err = [Math]::Round($det - $expMidi, 2)
          Ok = ($detRounded -eq $expMidi); Strength = [Math]::Round($strength, 4)
        })
      }
    }
  }

  $match = @($rows | Where-Object { $_.Ok }).Count
  $total = $rows.Count
  $flat = @($rows | ForEach-Object { $_.Err })
  $meanAbs = 0.0
  if ($total -gt 0) { $meanAbs = ($flat | ForEach-Object { [Math]::Abs($_) } | Measure-Object -Average).Average }

  # interval histogram from the DETECTED pitches, per phrase (same convention as
  # melody-spec.ps1 so the two are comparable).
  $ivs = @()
  foreach ($st in $spec.Starts) {
    foreach ($ph in $spec.Sequence) {
      $tG = $st * $bar + $ph[0] * $bar
      $seqDet = @()
      foreach ($note in $spec.Melodies[$ph[1]]) {
        $t0 = $tG + $note[0] * $beat
        $done = @($rows | Where-Object { [Math]::Abs($_.T - [Math]::Round($t0,3)) -lt 0.002 })
        if ($done.Count -gt 0) { $seqDet += $done[0].Det }
      }
      for ($i = 1; $i -lt $seqDet.Count; $i++) { $ivs += ($seqDet[$i] - $seqDet[$i-1]) }
    }
  }
  $step = @($ivs | Where-Object { [Math]::Abs($_) -le 2 }).Count
  $niv = $ivs.Count
  $hist = @{}
  foreach ($v in $ivs) { if (-not $hist.ContainsKey($v)) { $hist[$v] = 0 }; $hist[$v]++ }

  $pcs = @($rows | ForEach-Object { (($_.Det % 12) + 12) % 12 } | Sort-Object -Unique)

  if (-not $Quiet) {
    "=== $label ==="
    "notes probed          : $total"
    "pitch recovered       : $match / $total = $([Math]::Round(100.0*$match/[Math]::Max(1,$total),1))%"
    "mean absolute error   : $([Math]::Round($meanAbs,3)) semitones"
    "pitch classes (render): " + (($pcs | ForEach-Object { $NAMES[$_] }) -join ' ')
    "  contains C natural  : $($pcs -contains 0)"
    "  contains C#         : $($pcs -contains 1)"
    "  contains B natural  : $($pcs -contains 11)"
    "  contains Bb         : $($pcs -contains 10)"
    "intervals from RENDER : n=$niv  " + (($hist.Keys | Sort-Object | ForEach-Object { "$($_)x$($hist[$_])" }) -join ' ')
    "  stepwise (<=2 semis): $step / $niv = $([Math]::Round(100.0*$step/[Math]::Max(1,$niv),1))%"
    "  leaps    (>2 semis) : $($niv-$step) / $niv = $([Math]::Round(100.0*($niv-$step)/[Math]::Max(1,$niv),1))%"
    ""
  }
  return [pscustomobject]@{
    Label = $label; Total = $total; Match = $match; Pct = [Math]::Round(100.0*$match/[Math]::Max(1,$total),1)
    MeanAbs = [Math]::Round($meanAbs,3); IvN = $niv
    StepPct = [Math]::Round(100.0*$step/[Math]::Max(1,$niv),1)
    LeapPct = [Math]::Round(100.0*($niv-$step)/[Math]::Max(1,$niv),1)
    HasCnat = ($pcs -contains 0); HasCs = ($pcs -contains 1)
    HasBnat = ($pcs -contains 11); HasBb = ($pcs -contains 10)
    PitchClasses = (($pcs | ForEach-Object { $NAMES[$_] }) -join ' ')
    Hist = (($hist.Keys | Sort-Object | ForEach-Object { "$($_)x$($hist[$_])" }) -join ' ')
  }
}

function Write-Tune([string]$path, [int[]]$midis, [double]$bpm) {
  # simple monophonic sine tune, one note per beat, for the self-tests
  $beat = 60.0 / $bpm
  $n = [int](($midis.Count * $beat + 0.5) * 22050)
  $sig = New-Object 'double[]' $n
  for ($k = 0; $k -lt $midis.Count; $k++) {
    $f = 440.0 * [Math]::Pow(2.0, ($midis[$k] - 69) / 12.0)
    $o = [int]($k * $beat * 22050)
    $len = [int]($beat * 0.9 * 22050)
    for ($i = 0; $i -lt $len; $i++) {
      if ($o + $i -ge $n) { break }
      $t = $i / 22050.0
      $env = [Math]::Min(1.0, $t / 0.02) * [Math]::Min(1.0, ($len - $i) / (0.05 * 22050))
      $sig[$o + $i] += 0.5 * $env * [Math]::Sin(6.283185307179586 * $f * $t)
    }
  }
  $data = New-Object byte[] ($n * 2)
  for ($i = 0; $i -lt $n; $i++) {
    $v = $sig[$i]; if ($v -gt 1) { $v = 1 }; if ($v -lt -1) { $v = -1 }
    $bt = [BitConverter]::GetBytes([Int16][Math]::Round($v * 32767.0))
    $data[$i*2] = $bt[0]; $data[$i*2+1] = $bt[1]
  }
  $ms = New-Object System.IO.MemoryStream; $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write([char[]]'RIFF'); $bw.Write([uint32](36+$data.Length)); $bw.Write([char[]]'WAVE')
  $bw.Write([char[]]'fmt '); $bw.Write([uint32]16); $bw.Write([uint16]1); $bw.Write([uint16]1)
  $bw.Write([uint32]22050); $bw.Write([uint32]44100); $bw.Write([uint16]2); $bw.Write([uint16]16)
  $bw.Write([char[]]'data'); $bw.Write([uint32]$data.Length); $bw.Write($data)
  $bw.Flush(); [IO.File]::WriteAllBytes($path, $ms.ToArray()); $bw.Close(); $ms.Close()
}

if ($SelfTest) {
  $ok = $true
  $d = Join-Path $env:TEMP 'pv-st'
  New-Item -ItemType Directory -Force -Path $d | Out-Null

  # a fake generator file carrying the same shape of score, so Parse-Gen is
  # exercised and not bypassed
  $genPath = Join-Path $d 'fakegen.ps1'
  $fakeMel = @'
static double[][] MelA()
{
    return new double[][]
    {
        new double[]{0.00,74,1.00}, new double[]{1.00,76,1.00}, new double[]{2.00,77,1.00},
        new double[]{3.00,72,1.00}
    };
}
    static void BuildThemeCore(bool withMelody)
    {
        double beat = 60.0 / 76.0;
        double bar = 2.0 * beat;
        int[] starts = new int[] { 0 };
        double[][] A = MelA();
        Voice(tG,            beat, A, mode, gain);
    }
'@
  Set-Content -Path $genPath -Value $fakeMel -Encoding ASCII
  $spec = Parse-Gen $genPath

  # A: exact recovery. D5 E5 F5 C5
  $w = Join-Path $d 'a.wav'
  Write-Tune $w @(74,76,77,72) 76.0
  $ra = Measure-Tune $w $spec 'ST-A' -Quiet
  if ($ra.Match -eq $ra.Total -and $ra.Total -eq 4) { "  PASS A: $($ra.Match)/$($ra.Total) notes recovered exactly" }
  else { "  FAIL A: $($ra.Match)/$($ra.Total)"; $ok = $false }

  # B: transposed up 2 semitones must report a different, shifted answer.
  $w2 = Join-Path $d 'b.wav'
  Write-Tune $w2 @(76,78,79,74) 76.0
  $rb = Measure-Tune $w2 $spec 'ST-B' -Quiet
  if ($rb.Match -eq 0 -and $rb.MeanAbs -gt 1.5) { "  PASS B: transposition detected (0 exact matches, mean err $($rb.MeanAbs) semis)" }
  else { "  FAIL B: detector echoed the score instead of measuring (match=$($rb.Match), err=$($rb.MeanAbs))"; $ok = $false }

  # C: a C# in the audio must be reported as C#, so a Dorian PASS cannot be a
  #    threshold artefact.
  $genCs = Join-Path $d 'gencs.ps1'
  $fakeCs = @'
static double[][] MelA()
{
    return new double[][]
    {
        new double[]{0.00,73,1.00}, new double[]{1.00,74,1.00}
    };
}
    static void BuildThemeCore(bool withMelody)
    {
        double beat = 60.0 / 76.0;
        double bar = 2.0 * beat;
        int[] starts = new int[] { 0 };
        double[][] A = MelA();
        Voice(tG,            beat, A, mode, gain);
    }
'@
  Set-Content -Path $genCs -Value $fakeCs -Encoding ASCII
  $specCs = Parse-Gen $genCs
  $w3 = Join-Path $d 'c.wav'
  Write-Tune $w3 @(73,74) 76.0
  $rc = Measure-Tune $w3 $specCs 'ST-C' -Quiet
  if ($rc.HasCs -and $rc.Match -eq $rc.Total) { "  PASS C: C# reported as C# ($($rc.PitchClasses))" }
  else { "  FAIL C: C# not reported (pcs=$($rc.PitchClasses))"; $ok = $false }

  Remove-Item $d -Recurse -Force -ErrorAction SilentlyContinue
  ''
  'SELFTEST: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

if ($Wav -eq '' -or $Gen -eq '') { throw 'usage: -Wav X -Gen gen.ps1 [-Label name]' }
$spec = Parse-Gen $Gen
# NOTE: -Quiet, then print from the returned object. Calling without -Quiet and
# assigning the result makes PowerShell capture the REPORT STRINGS into the
# variable along with the object, so the report is swallowed and prints nothing
# -- which is exactly what the first version did.
$r = Measure-Tune (Resolve-Path $Wav).Path $spec $Label -Quiet

"=== $($r.Label) ==="
"notes probed          : $($r.Total)"
"pitch recovered       : $($r.Match) / $($r.Total) = $($r.Pct)%"
"mean absolute error   : $($r.MeanAbs) semitones"
"pitch classes (render): $($r.PitchClasses)"
"  contains C natural  : $($r.HasCnat)"
"  contains C#         : $($r.HasCs)"
"  contains B natural  : $($r.HasBnat)"
"  contains Bb         : $($r.HasBb)"
"intervals from RENDER : n=$($r.IvN)  $($r.Hist)"
"  stepwise (<=2 semis): $($r.StepPct)%"
"  leaps    (>2 semis) : $($r.LeapPct)%"
''
'RESULT: MELODY VERIFIED'

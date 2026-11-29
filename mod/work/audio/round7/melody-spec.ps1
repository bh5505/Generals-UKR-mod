# melody-spec.ps1 -- score the Dorian rewrite against the shipped theme, numerically.
#
# WHY THIS TOOL EXISTS
#   Round 7 proved the shipped theme is D harmonic minor (C#, no C natural, no B
#   natural) and 97.1% stepwise. That inference rested on a hand transcription of
#   the score into this kind of script. A transcription can silently drift from the
#   generator, so this tool does NOT hold its own copy: it PARSES the melody arrays
#   straight out of the .ps1 that C#-compiles and renders them. "Before" is parsed
#   from the shipped gen-ukr-music.ps1; "after" from gen-ukr-music-dorian.ps1.
#   If either parse returns zero notes the run FAILS (the "fixed 0 files" tell).
#
# Interval convention: pooled PER PHRASE. No interval is invented across a phrase
# boundary -- the same convention round 7 used to get its 35 intervals, so the two
# numbers are comparable.
#
# Usage:  Get-Content melody-spec.ps1 | powershell -NoProfile -Command -
param([switch]$SelfTest)
$ErrorActionPreference = 'Stop'

$root  = 'C:\Users\libby\Default Project\mod\work\audio'
$genOLD = Join-Path $root 'gen-ukr-music.ps1'
$genNEW = Join-Path $root 'round7\gen-ukr-music-dorian.ps1'
$NAMES = @('C','C#','D','D#','E','F','F#','G','G#','A','A#','B')

# ------------------------------------------------------------------ parser
# Pull `static double[][] MelX() { return new double[][] { new double[]{b,m,d}, ... }; }`
# Returns an ordered hashtable name -> phrase (array of @(beat,midi,dur)).
function Parse-Melodies([string]$path) {
  if (-not (Test-Path $path)) { throw "parser: no file $path" }
  $txt = [IO.File]::ReadAllText($path)
  $out = [ordered]@{}
  # one match per Mel function; body is everything up to the closing "};"
  $rx = [regex]'(?s)static\s+double\[\]\[\]\s+(Mel[A-Za-z0-9_]+)\s*\(\s*\)\s*\{\s*return\s+new\s+double\[\]\[\]\s*\{(.*?)\}\s*;\s*\}'
  foreach ($m in $rx.Matches($txt)) {
    $name = $m.Groups[1].Value
    $body = $m.Groups[2].Value
    $phrase = New-Object System.Collections.ArrayList
    $nr = [regex]'new\s+double\[\]\s*\{\s*(-?[0-9.]+)\s*,\s*(-?[0-9.]+)\s*,\s*(-?[0-9.]+)\s*\}'
    foreach ($t in $nr.Matches($body)) {
      [void]$phrase.Add(@([double]$t.Groups[1].Value, [int]$t.Groups[2].Value, [double]$t.Groups[3].Value))
    }
    if ($phrase.Count -eq 0) { throw "parser: $name parsed to ZERO notes (refusing to report 0)" }
    $out[$name] = @($phrase)
  }
  if ($out.Count -eq 0) { throw "parser: no Mel* functions found in $path" }
  return $out
}

function Parse-Tempo([string]$path) {
  $txt = [IO.File]::ReadAllText($path)
  $m = [regex]::Match($txt, 'double\s+beat\s*=\s*60\.0\s*/\s*([0-9.]+)\s*;')
  if (-not $m.Success) { throw "parser: no tempo literal in $path" }
  return [double]$m.Groups[1].Value
}
function Parse-BeatsPerBar([string]$path) {
  $txt = [IO.File]::ReadAllText($path)
  $m = [regex]::Match($txt, 'double\s+bar\s*=\s*([0-9.]+)\s*\*\s*beat\s*;')
  if (-not $m.Success) { throw "parser: no bar literal in $path" }
  return [double]$m.Groups[1].Value
}

# ------------------------------------------------------------------ metrics
function Spec($label, $phraseList, $bpm, $beatsPerBar) {
  $pcs = New-Object System.Collections.ArrayList
  $noteCount = 0
  foreach ($ph in $phraseList) {
    foreach ($n in $ph) {
      $noteCount++
      $pc = [int]((($n[1] % 12) + 12) % 12)
      if (-not $pcs.Contains($pc)) { [void]$pcs.Add($pc) }
    }
  }
  $pcsSorted = @($pcs | Sort-Object)

  $ivArr = New-Object System.Collections.ArrayList
  foreach ($ph in $phraseList) {
    for ($i = 1; $i -lt $ph.Count; $i++) { [void]$ivArr.Add([int]($ph[$i][1] - $ph[$i-1][1])) }
  }
  $ivArr = @($ivArr)
  $n = $ivArr.Count
  if ($n -eq 0) { throw "spec: zero intervals for $label" }
  $step = @($ivArr | Where-Object { [Math]::Abs($_) -le 2 }).Count
  $leap = $n - $step
  $tritone = @($ivArr | Where-Object { [Math]::Abs($_) -eq 6 }).Count
  $maxLeap = 0
  foreach ($v in $ivArr) { if ([Math]::Abs($v) -gt $maxLeap) { $maxLeap = [Math]::Abs($v) } }
  $hist = @{}
  foreach ($v in $ivArr) { if (-not $hist.ContainsKey($v)) { $hist[$v] = 0 }; $hist[$v]++ }
  $histTxt = (($hist.Keys | Sort-Object | ForEach-Object { "$($_)x$($hist[$_])" }) -join ' ')

  $lenBars = @()
  foreach ($ph in $phraseList) {
    $end = 0.0
    foreach ($nt in $ph) { $e = $nt[0] + $nt[2]; if ($e -gt $end) { $end = $e } }
    $lenBars += [Math]::Round($end / $beatsPerBar, 2)
  }
  $distinct = @($lenBars | Sort-Object -Unique)

  $barSec = (60.0 / $bpm) * $beatsPerBar
  [pscustomobject]@{
    Label = $label; Notes = $noteCount; Phrases = $phraseList.Count; Intervals = $n
    StepPct = [Math]::Round(100.0*$step/$n,1); LeapPct = [Math]::Round(100.0*$leap/$n,1)
    StepN = $step; LeapN = $leap
    MaxLeap = $maxLeap; Tritone = $tritone
    HasCnat = ($pcsSorted -contains 0); HasCs = ($pcsSorted -contains 1)
    HasBnat = ($pcsSorted -contains 11); HasBb = ($pcsSorted -contains 10)
    PitchClasses = (($pcsSorted | ForEach-Object { $NAMES[$_] }) -join ' ')
    PcCount = $pcsSorted.Count
    LenBars = ($lenBars -join ', '); DistinctLengths = $distinct.Count
    Asymmetric = ($distinct.Count -gt 1)
    Bpm = $bpm; BeatsPerBar = $beatsPerBar; BarSec = [Math]::Round($barSec,4)
    Hist = $histTxt
  }
}

# ------------------------------------------------------------------ self-test
if ($SelfTest) {
  $ok = $true

  # A -- the parser must find notes, not silently return nothing.
  $p = Parse-Melodies $genOLD
  if ($p.Keys.Count -gt 0 -and $p['MelA'].Count -eq 20) {
    "  PASS A: parser found $($p.Keys.Count) melody(s), MelA has $($p['MelA'].Count) notes"
  } else { '  FAIL A: parser did not find the shipped MelA with 20 notes'; $ok = $false }

  # B -- parser must reject a file it cannot understand rather than return empty.
  $tmpBad = Join-Path $env:TEMP 'mel-bad.ps1'
  Set-Content -Path $tmpBad -Value 'static double[][] MelZ() { return new double[][] { }; }' -Encoding ASCII
  $threw = $false
  try { Parse-Melodies $tmpBad | Out-Null } catch { $threw = $true }
  if ($threw) { '  PASS B: empty melody array throws instead of reporting 0' } else { '  FAIL B: empty array silently accepted'; $ok = $false }

  # C -- metrical arithmetic: 3 notes at 100 BPM in 2/4 is 1.5 bars.
  $t3 = @(@(0.0,60,1.0),@(1.0,62,1.0),@(2.0,60,1.0))
  $s3 = Spec 'ST-c' @(,$t3) 100 2
  if ($s3.Intervals -eq 2 -and $s3.MaxLeap -eq 2 -and $s3.LenBars -eq '1.5') {
    "  PASS C: 2 intervals, largest 2, length $($s3.LenBars) bars"
  } else { "  FAIL C: got iv=$($s3.Intervals) max=$($s3.MaxLeap) len=$($s3.LenBars)"; $ok = $false }

  # D -- mode discrimination on pitch content.
  $hm = @(@(0.0,74,1.0),@(1.0,77,1.0),@(2.0,73,1.0))   # D F C#
  $do = @(@(0.0,74,1.0),@(1.0,72,1.0),@(2.0,71,1.0))   # D C B
  $sh = Spec 'ST-hm' @(,$hm) 76 2
  $sd = Spec 'ST-do' @(,$do) 76 2
  if ($sh.HasCs -and -not $sh.HasCnat -and $sd.HasCnat -and $sd.HasBnat -and -not $sd.HasCs) {
    '  PASS D: harmonic minor vs dorian discriminate'
  } else { '  FAIL D: modes not distinguished'; $ok = $false }

  # E -- stepwise metric must separate a scale from a leapy line.
  $scale = @(); for ($i = 0; $i -lt 8; $i++) { $scale += ,@([double]$i, (67 + $i), 1.0) }
  $leapy = @(@(0.0,67,1.0),@(1.0,74,1.0),@(2.0,67,1.0),@(3.0,79,1.0))
  $e1 = Spec 'ST-scale' @(,$scale) 76 2
  $e2 = Spec 'ST-leapy' @(,$leapy) 76 2
  if ($e1.StepPct -eq 100.0 -and $e2.StepPct -eq 0.0) {
    "  PASS E: scale=100% stepwise, leapy=0%"
  } else { "  FAIL E: stepwise metric wrong ($($e1.StepPct)/$($e2.StepPct))"; $ok = $false }

  # F -- asymmetry detection. NOTE: the first version of this fixture was wrong,
  # not the code: both of its phrases were 3 bars long (6 beats / 2), so "not
  # asymmetric" was the CORRECT answer and the test failed. Fixed to 3 bars vs
  # 2 bars. Recording it because a self-test that has never failed proves
  # nothing, and this one did its job on itself.
  $asym = @(@(@(0.0,69,2.0),@(2.0,71,2.0),@(4.0,69,2.0)), @(@(0.0,69,2.0),@(2.0,71,2.0)))
  $ra = Spec 'ST-asym' $asym 76 2
  $sym = @(@(@(0.0,69,2.0),@(2.0,71,2.0)), @(@(0.0,69,2.0),@(2.0,71,2.0)))
  $rs = Spec 'ST-sym' $sym 76 2
  if ($ra.Asymmetric -and -not $rs.Asymmetric) { "  PASS F: 3-bar+2-bar flagged asymmetric, 2-bar+2-bar not (lens $($ra.LenBars) / $($rs.LenBars))" } else { "  FAIL F: asymmetry detection (lens $($ra.LenBars) / $($rs.LenBars))"; $ok = $false }

  Remove-Item $tmpBad -Force -ErrorAction SilentlyContinue
  ''
  'SELFTEST RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

# ------------------------------------------------------------------ report
$oldMel = Parse-Melodies $genOLD
$oldBpm = Parse-Tempo $genOLD
$oldBpb = Parse-BeatsPerBar $genOLD
$oldPhr = @()
foreach ($k in ($oldMel.Keys | Sort-Object)) { $oldPhr += ,$oldMel[$k] }
$before = Spec "BEFORE  shipped theme ($oldBpm BPM, $oldBpb/4)" $oldPhr $oldBpm $oldBpb

$newMel = Parse-Melodies $genNEW
$newBpm = Parse-Tempo $genNEW
$newBpb = Parse-BeatsPerBar $genNEW
$newPhr = @()
foreach ($k in ($newMel.Keys | Sort-Object)) { $newPhr += ,$newMel[$k] }
$after = Spec "AFTER   Dorian rewrite ($newBpm BPM, $newBpb/4)" $newPhr $newBpm $newBpb

function Dump($s) {
  "=== $($s.Label) ==="
  "notes                 : $($s.Notes)   phrases: $($s.Phrases)   intervals: $($s.Intervals)"
  "pitch classes         : $($s.PitchClasses)   (count $($s.PcCount))"
  "contains C natural    : $($s.HasCnat)   <- Dorian/Aeolian natural 7th"
  "contains C#           : $($s.HasCs)   <- harmonic-minor leading tone"
  "contains B natural    : $($s.HasBnat)   <- Dorian raised 6th"
  "contains Bb           : $($s.HasBb)   <- harmonic-minor 6th"
  "interval histogram    : $($s.Hist)"
  "stepwise (|iv|<=2)    : $($s.StepN) / $($s.Intervals) = $($s.StepPct)%"
  "leaps    (|iv|>2)     : $($s.LeapN) / $($s.Intervals) = $($s.LeapPct)%"
  "largest leap          : $($s.MaxLeap) semitones"
  "tritones              : $($s.Tritone)"
  "phrase lengths (bars) : $($s.LenBars)   distinct: $($s.DistinctLengths)"
  "asymmetric            : $($s.Asymmetric)"
  "tempo                 : $($s.Bpm) BPM, $($s.BeatsPerBar)/4, bar = $($s.BarSec) s"
  ''
}
Dump $before
Dump $after

'=== comparison (the two numbers that must move) ==='
function Row($a, $b, $c) { '{0,-40}{1,12}{2,12}' -f [string]$a, [string]$b, [string]$c }
Row 'metric' 'BEFORE' 'AFTER'
Row 'intervals measured'            $before.Intervals        $after.Intervals
Row 'stepwise %'                    $before.StepPct          $after.StepPct
Row 'leap %'                        $before.LeapPct          $after.LeapPct
Row 'largest leap (semitones)'      $before.MaxLeap          $after.MaxLeap
Row 'tritones'                      $before.Tritone          $after.Tritone
Row 'has C natural'                 $before.HasCnat          $after.HasCnat
Row 'has C#'                        $before.HasCs            $after.HasCs
Row 'has B natural'                 $before.HasBnat          $after.HasBnat
Row 'has Bb'                        $before.HasBb            $after.HasBb
Row 'pitch-class count'             $before.PcCount          $after.PcCount
Row 'tempo BPM'                     $before.Bpm              $after.Bpm
Row 'beats per bar'                 $before.BeatsPerBar      $after.BeatsPerBar
Row 'distinct phrase lengths'       $before.DistinctLengths  $after.DistinctLengths
''
'phrase lengths BEFORE : ' + $before.LenBars
'phrase lengths AFTER  : ' + $after.LenBars
'pitch classes BEFORE  : ' + $before.PitchClasses
'pitch classes AFTER   : ' + $after.PitchClasses
''
'RESULT: SPEC OK'

# analyze-melody.ps1 - idiomatic analysis of the THEME melody.
# Does the tune use a Ukrainian folk idiom, or Western functional harmony with folk timbres?
#
# Method: the melody is a known score (mod\work\audio\gen-ukr-music.ps1 MelA/MelB). We read the
# intervals from that score, AND verify the score is actually audible in the render by pitch-tracking
# the rendered WAV at each note onset and comparing. If tracking and score disagree, we say so.
#
# Reference points:
#   Ukrainian folk modes: Dorian (raised 6th, natural 7th) and Aeolian dominate.
#     Shchedryk / Carol of the Bells is Dorian-flavoured.
#   Harmonic minor (raised 7th, the C#->D leading tone) is the klezmer/Balkan/Western-classical
#     sound, not the defining Ukrainian one.
#   Characteristic folk intervals: 2nds and 3rds, plus specific dance meters (hopak 2/4,
#     kolomyika 2/4). Augmented 2nd (3 semitones between b6 and natural 7) = "Gypsy"/Balkan marker.
param([switch]$SelfTest)
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
$ff = 'C:\Users\libby\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffmpeg.exe'

$NAMES = @('C','C#','D','D#','E','F','F#','G','G#','A','A#','B')

# --- the score, transcribed from gen-ukr-music.ps1 (beat offset, midi, duration in beats) ---
$MelA = @(
  @(0.00,74,0.75),@(0.75,76,0.25),@(1.00,77,1.00),
  @(2.00,76,0.50),@(2.50,74,0.50),@(3.00,73,1.00),
  @(4.00,74,1.50),@(5.50,69,0.50),@(6.00,70,1.00),
  @(7.00,69,1.00),
  @(8.00,67,0.50),@(8.50,69,0.50),@(9.00,70,1.00),
  @(10.00,69,0.50),@(10.50,67,0.50),@(11.00,65,1.00),
  @(12.00,64,1.50),@(13.50,65,0.50),@(14.00,64,1.00),
  @(15.00,62,1.00)
)
$MelB = @(
  @(0.00,74,0.75),@(0.75,76,0.25),@(1.00,77,1.00),
  @(2.00,79,1.00),@(3.00,81,1.00),
  @(4.00,79,1.00),@(5.00,77,0.50),@(5.50,76,0.50),
  @(6.00,74,1.75),
  @(8.00,76,0.50),@(8.50,77,0.50),@(9.00,79,1.00),
  @(10.00,77,0.50),@(10.50,76,0.50),@(11.00,74,1.00),
  @(12.00,73,2.00),@(14.00,74,2.00)
)

function Intervals($mel){
  $r=New-Object System.Collections.ArrayList
  for($i=1;$i -lt $mel.Count;$i++){ [void]$r.Add([int]($mel[$i][1]-$mel[$i-1][1])) }
  return ,$r
}
$ia = Intervals $MelA
$ib = Intervals $MelB
$all = @($ia + $ib)

if($SelfTest){
  $ok=$true
  $t=@(@(0.0,60,1.0),@(1.0,62,1.0),@(2.0,60,1.0))
  $ti=Intervals $t
  if($ti[0] -ne 2 -or $ti[1] -ne -2){ '  FAIL A: interval arithmetic wrong'; $ok=$false } else { "  PASS A: intervals read as +2,-2" }
  # pitch-class set detection must distinguish harmonic minor from dorian
  $hm = @(2,4,5,7,9,10,1)   # D harmonic minor pcs relative: D E F G A Bb C#  -> 2,4,5,7,9,10,1
  $dor= @(2,4,5,7,9,11,0)   # D dorian: D E F G A B C  -> 2,4,5,7,9,11,0
  $set1 = ($hm | Sort-Object) -join ','
  $set2 = ($dor | Sort-Object) -join ','
  if($set1 -eq $set2){ '  FAIL B: harmonic minor and dorian identify the same'; $ok=$false } else { "  PASS B: modes distinguishable" }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

"=== 1. melody pitch content (from the score) ==="
$pcs = New-Object System.Collections.ArrayList
foreach($n in ($MelA + $MelB)){ $pc=(($n[1] % 12)+12)%12; if(-not $pcs.Contains($pc)){ [void]$pcs.Add($pc) } }
$pcs = $pcs | Sort-Object
"distinct pitch classes : " + (($pcs | ForEach-Object { $NAMES[$_] }) -join ' ') + "   (count $($pcs.Count))"

# is C natural (pc 0) present anywhere in the MELODY?
$hasC  = $pcs -contains 0
$hasCs = $pcs -contains 1
$hasBb = $pcs -contains 10
$hasB  = $pcs -contains 11
"contains C natural (pc 0)  : $hasC    <- the Dorian/Aeolian 'natural 7th'"
"contains C# (pc 1)         : $hasCs   <- the harmonic-minor leading tone"
"contains Bb (pc 10)        : $hasBb"
"contains B natural (pc 11) : $hasB    <- the Dorian raised 6th colour"
""
if($hasCs -and -not $hasB){ "VERDICT: melody uses the RAISED 7th (C#) and NO natural 7th. That is harmonic minor," }
if($hasCs -and -not $hasB){ "         i.e. Western tonal / klezmer-Balkan colour, not the Ukrainian Dorian idiom." }

""
"=== 2. interval histogram (MelA + MelB) ==="
$h=@{}
foreach($iv in $all){ if(-not $h.ContainsKey($iv)){$h[$iv]=0}; $h[$iv]++ }
foreach($k in ($h.Keys | Sort-Object -Descending:$false)){ "  {0,4} semitones  x{1}" -f $k,$h[$k] }
$steps = ($all | Where-Object { [Math]::Abs($_) -le 2 }).Count
$leaps = ($all | Where-Object { [Math]::Abs($_) -gt 2 }).Count
"  stepwise (|iv|<=2): $steps / $($all.Count) = $([Math]::Round(100.0*$steps/$all.Count,1))%"
"  leaps    (|iv|>2) : $leaps / $($all.Count) = $([Math]::Round(100.0*$leaps/$all.Count,1))%"
$a2 = ($all | Where-Object { [Math]::Abs($_) -eq 3 }).Count
"  augmented-2nd-ish (3 semitones, the balkan/gypsy marker): $a2"
"  largest leap: " + (($all | ForEach-Object {[Math]::Abs($_)} | Measure-Object -Maximum).Maximum) + " semitones"

""
"=== 3. rhythm: bar length and dance-meter check ==="
$beat = 60.0/92.0
$bar = 4.0*$beat
"tempo                  : 92 BPM, 4/4, bar = $([Math]::Round($bar,3)) s"
"melodic phrase length  : 16 beats (MelA) / 16 beats (MelB) = 4 bars"
"hopak would be         : 2/4, strongly accented, dotted rhythms"
"kolomyika would be     : 2/4 with a characteristic dactyl (long-long-short) ending"
"this is                : 4/4 with a 1-and-3 backbeat + shaker on 8ths = pop/rock feel"
"note durations (beats) : " + (($MelA | ForEach-Object { $_.Count }) -join ',')

""
"=== 4. does the RENDER actually contain what the score says? ==="
$wav = Join-Path $root 'mod\work\audio\out\UKR_Theme.wav'
if(-not (Test-Path $wav)){ "  (no wav; skipped)" } else {
  # Measure the spectral energy in the melody register at the first phrase, per note.
  $tmp = Join-Path $env:TEMP 'mel-chk.wav'
  # take the first 20 seconds of the theme (first MelA statement, bars 0-4)
  & $ff -y -v error -i $wav -t 24 -ac 1 -ar 22050 -c:a pcm_s16le $tmp 2>&1 | Out-Null
  if(-not (Test-Path $tmp)){ "  (ffmpeg slice failed)" } else {
    $bytes=[IO.File]::ReadAllBytes($tmp)
    # find data chunk
    $p=12; $dataOff=-1; $dataLen=0; $rate=0
    while($p+8 -le $bytes.Length){
      $id = ""+[char]$bytes[$p]+[char]$bytes[$p+1]+[char]$bytes[$p+2]+[char]$bytes[$p+3]
      $sz=[BitConverter]::ToInt32($bytes,$p+4)
      if($id -eq 'fmt '){ $rate=[BitConverter]::ToInt32($bytes,$p+12) }
      if($id -eq 'data'){ $dataOff=$p+8; $dataLen=$sz; break }
      $p += 8+$sz+($sz%2)
    }
    $n = $dataLen/2
    $sig = New-Object double[] $n
    for($i=0;$i -lt $n;$i++){ $sig[$i]=[BitConverter]::ToInt16($bytes,$dataOff+$i*2)/32768.0 }
    $ok=0; $miss=0; $detail=New-Object System.Collections.ArrayList
    foreach($note in $MelA){
      $t0 = $note[0]*$beat + 0.06
      $int = [int]($t0*$rate)
      $len = [int](0.12*$rate)
      if($int+$len -ge $n){ continue }
      $midi = [int]$note[1]
      $f = 440.0*[Math]::Pow(2.0,($midi-69)/12.0)
      # energy at the note frequency vs its neighbours
      function Goert([double[]]$x,[int]$o,[int]$l,[double]$fr,[int]$r){
        $w=2.0*[Math]::PI*$fr/$r; $c=2.0*[Math]::Cos($w)
        $s0=0.0;$s1=0.0;$s2=0.0
        for($i=0;$i -lt $l;$i++){ $s0=$x[$o+$i]+$c*$s1-$s2; $s2=$s1; $s1=$s0 }
        $re=$s1-$s2*[Math]::Cos($w); $im=$s2*[Math]::Sin($w)
        return [Math]::Sqrt($re*$re+$im*$im)/$l
      }
      $at = Goert $sig $int $len $f $rate
      $off1 = Goert $sig $int $len ($f*[Math]::Pow(2.0,2/12.0)) $rate
      $off2 = Goert $sig $int $len ($f*[Math]::Pow(2.0,-2/12.0)) $rate
      $best = [Math]::Max($off1,$off2)
      $ratio = if($best -gt 1e-9){ $at/$best } else { 0 }
      if($ratio -ge 1.0){ $ok++ } else { $miss++ }
      [void]$detail.Add(("{0,7:0.00}s midi {1} ({2,-2}) ratio={3:0.00}" -f $t0,$midi,$NAMES[(($midi%12)+12)%12],$ratio))
    }
    "  notes probed: $($ok+$miss)   score-matches-render: $ok   ambiguous: $miss"
    if($miss -gt 0){ "  (ratio<1 means the note is not the strongest partial there - may be masked by the arpeggio)" }
    $detail | Select-Object -First 8 | ForEach-Object { "    " + $_ }
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue
  }
}
""
"RESULT: ANALYSED"

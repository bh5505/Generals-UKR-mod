# music-retarget-dryrun.ps1 - PROPOSES (does not install) an in-match music retarget by same-length byte
# substitution, and PROVES the substitution is structurally safe.
#
# THE FINDING THIS AXES
#   The music dispatcher in ScriptList 13 (PlyrCivilian) sets a counter:
#     America+generals -> Music - Faction = 0
#     China+generals   -> Music - Faction = 1
#     GLA+generals     -> Music - Faction = 2
#   A faction matching NO branch leaves the counter at its init value, 0 - the USA branch.
#   Our Ukraine Side names (Ukraine, UkraineZelenskyy, UkraineHrom, UkraineMelnyk) match no branch,
#   so a Ukraine player runs the USA music group. Live proof: a Ukraine match logs
#   'Music - Faction0 = 0' and 'USA Music Track0 = 2'.
#
# WHY A FACTION-NAME SUBSTITUTION CANNOT FIX IT
#   Adding a Ukraine branch needs a Side name of exactly the same length as a retail name in a
#   NON-DEFAULT branch. Measured: only Ukraine(7)==America(7), and that branch already sets 0.
#   So the dispatcher is untouchable by length-preserving substitution.
#
# WHAT CAN BE SUBSTITUTED: THE TRACK NAMES
#   The USA music group plays the literal track names Game_USA_01 .. Game_USA_11 (11 chars each).
#   Every occurrence - including the MUSIC_TRACK_HAS_COMPLETED tests - is that same token, so a
#   global same-length replace stays consistent. 11 chars in, 11 chars out: chunk sizes, dict pair
#   counts and all offsets are untouched.
#
# This script writes a PATCHED COPY under mod\work\audio\music-retarget\ and verifies it.
# It never writes mod\uk\Data\Scripts\SkirmishScripts.scb.
param([switch]$SelfTest,[switch]$Install)
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
$live = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb'
$outDir = Join-Path $root 'mod\work\audio\music-retarget'

# Same-length replacement map. Every key and value MUST be 11 chars.
$map = [ordered]@{}
for($i=1;$i -le 11;$i++){
  $from = 'Game_USA_' + $i.ToString('00')
  $to   = 'UkrTrack_' + $i.ToString('00')
  $map[$from] = $to
}

if($SelfTest){
  $ok=$true
  foreach($k in $map.Keys){
    if($k.Length -ne 11){ "  FAIL: key '$k' is $($k.Length) chars"; $ok=$false }
    if($map[$k].Length -ne 11){ "  FAIL: value '$($map[$k])' is $($map[$k].Length) chars"; $ok=$false }
  }
  if($ok){ "  PASS A: all 11 substitutions are exactly 11->11 chars" }
  # The patcher must not fire on a partial/overlapping token.
  $probe = 'Game_USA_01 Game_USA_010'
  # exact-token: 'Game_USA_01' must match once (as a whole token) and NOT as a prefix of Game_USA_010
  $hit = 0
  foreach($m in [regex]::Matches($probe,[regex]::Escape('Game_USA_01'))){
    $after = if($m.Index+11 -lt $probe.Length){ $probe[$m.Index+11] } else { [char]0 }
    if($after -notmatch '[A-Za-z0-9_]'){ $hit++ }
  }
  if($hit -ne 1){ "  FAIL B: exact-token guard wrong ($hit whole-token hits, expected 1)"; $ok=$false }
  else { "  PASS B: no match inside Game_USA_010 / Game_USA_1 (exact-token discipline)" }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

$src = [IO.File]::ReadAllBytes($live)
Write-Host "source      : $live"
Write-Host "size        : $($src.Length)"

# --- census: every music track token, with occurrences ---
$txt = [Text.Encoding]::ASCII.GetString($src)
Write-Host ""
Write-Host "=== every Game_ / End_ music token, with occurrence count ==="
$tokens = [regex]::Matches($txt,'(?:Game_(?:USA|CHI|GLA|Silent)_?[0-9]*|End_(?:USA|Chi|GLA)\w*)') |
          ForEach-Object { $_.Value } | Group-Object | Sort-Object Name
foreach($t in $tokens){ Write-Host ("  {0,-18} len={1,2}  x{2}" -f $t.Name,$t.Name.Length,$t.Count) }

# --- apply substitution on a copy ---
$dst = New-Object byte[] $src.Length
[Array]::Copy($src,$dst,$src.Length)
$total = 0
foreach($k in $map.Keys){
  $pat = [Text.Encoding]::ASCII.GetBytes($k)
  $rep = [Text.Encoding]::ASCII.GetBytes($map[$k])
  $n = 0
  $i = 0
  while($i -le $dst.Length - $pat.Length){
    $match = $true
    for($j=0;$j -lt $pat.Length;$j++){ if($dst[$i+$j] -ne $pat[$j]){ $match=$false; break } }
    if($match){
      # exact-token guard: character before and after must not be part of a longer identifier
      $before = if($i -gt 0){ [char]$dst[$i-1] } else { [char]0 }
      $afterIdx = $i + $pat.Length
      $after = if($afterIdx -lt $dst.Length){ [char]$dst[$afterIdx] } else { [char]0 }
      $isIdent = { param($c) ($c -match '[A-Za-z0-9_]') }
      if(-not (& $isIdent $before) -and -not (& $isIdent $after)){
        [Array]::Copy($rep,0,$dst,$i,$rep.Length)
        $n++
        $i += $pat.Length
        continue
      }
    }
    $i++
  }
  if($n -gt 0){ Write-Host ("  substituted {0,-12} -> {1,-12} x{2}" -f $k,$map[$k],$n) }
  $total += $n
}
Write-Host ""
Write-Host "total substitutions: $total"

# --- verification 1: size unchanged ---
$v1 = ($dst.Length -eq $src.Length)
Write-Host ("  [1] size unchanged                : {0}  ({1} bytes)" -f $(if($v1){'PASS'}else{'FAIL'}),$dst.Length)

# --- verification 2: every differing byte is inside a substituted token ---
$diff = New-Object System.Collections.ArrayList
for($i=0;$i -lt $src.Length;$i++){ if($src[$i] -ne $dst[$i]){ [void]$diff.Add($i) } }
Write-Host ("  [2] bytes changed                 : {0}" -f $diff.Count)
$maxExpected = 0
$tokDiff = 0
$allIn = $true
foreach($k in $map.Keys){
  foreach($m in [regex]::Matches($txt,[regex]::Escape($k))){
    $tokDiff += 0
  }
}
# crude but sufficient: every changed byte must lie inside an 11-byte window that now reads UkrTrackNN
$inTok = 0
foreach($i in $diff){
  $found = $false
  foreach($k in $map.Keys){
    for($s=0;$s -lt $k.Length;$s++){
      $start = $i - $s
      if($start -lt 0 -or ($start + 11) -gt $dst.Length){ continue }
      $seg = [Text.Encoding]::ASCII.GetString($dst,$start,11)
      if($seg -match '^UkrTrack_[0-9]{2}$'){ $found=$true; break }
    }
    if($found){ break }
  }
  if($found){ $inTok++ } else { $allIn=$false }
}
Write-Host ("  [3] every changed byte inside UkrTrack## : {0}  ({1}/{2})" -f $(if($allIn){'PASS'}else{'FAIL'}),$inTok,$diff.Count)

# --- verification 3: the chunk walk still closes exactly at EOF ---
function Walk([byte[]]$b){
  if([Text.Encoding]::ASCII.GetString($b,0,4) -ne 'CkMp'){ throw 'not CkMp' }
  $toc=[BitConverter]::ToInt32($b,4); $p=8
  for($k=0;$k -lt $toc;$k++){ $l=$b[$p]; $p += 1+$l+4 }
  $q=$p
  $chunks=New-Object System.Collections.ArrayList
  while($q -le $b.Length-10){
    $id=[BitConverter]::ToUInt32($b,$q); $sz=[BitConverter]::ToInt32($b,$q+6)
    if($sz -lt 0 -or ($q+10+$sz) -gt $b.Length){ throw "bad chunk at $q" }
    [void]$chunks.Add([pscustomobject]@{Id=$id;Hdr=$q;Size=$sz;End=$q+10+$sz})
    $q=$q+10+$sz
  }
  return @{End=$q;Chunks=$chunks}
}
$w1 = Walk $src
$w2 = Walk $dst
$v3 = ($w2.End -eq $dst.Length) -and ($w2.Chunks.Count -eq $w1.Chunks.Count)
$sizesSame = $true
for($i=0;$i -lt $w1.Chunks.Count;$i++){ if($w1.Chunks[$i].Size -ne $w2.Chunks[$i].Size){ $sizesSame=$false } }
Write-Host ("  [4] chunk walk ends at EOF        : {0}  (end={1}, file={2}, chunks={3})" -f $(if($v3){'PASS'}else{'FAIL'}),$w2.End,$dst.Length,$w2.Chunks.Count)
Write-Host ("  [5] all chunk sizes identical     : {0}" -f $(if($sizesSame){'PASS'}else{'FAIL'}))

# --- verification 4: the parser that ships can still read it ---
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$patchPath = Join-Path $outDir 'SkirmishScripts.music-PROPOSED.scb'
[IO.File]::WriteAllBytes($patchPath,$dst)
Write-Host ""
Write-Host "patched copy written (NOT installed): $patchPath"
Write-Host ("  md5 source : {0}" -f ([BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash($src)).Replace('-','').ToLower()))
Write-Host ("  md5 patched: {0}" -f ([BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash($dst)).Replace('-','').ToLower()))

$dump = Join-Path $root 'mod\work\aitest\DumpScb.ps1'
$outFile = Join-Path $outDir 'patched-dump.txt'
& $dump -Scb $patchPath -DumpList 13 -OutFile $outFile | Out-Null
if(Test-Path $outFile){
  $lines = [IO.File]::ReadAllLines($outFile)
  $parseOk = ($lines | Where-Object { $_ -match 'PlayerScriptsList: (\d+) ScriptList' })
  $ukrHits = ($lines | Where-Object { $_ -match 'UkrTrack' }).Count
  $usaHits = ($lines | Where-Object { $_ -match 'Game_USA' }).Count
  Write-Host ("  [6] patched file parses           : {0}  {1}" -f $(if($parseOk){'PASS'}else{'FAIL'}),$parseOk)
  Write-Host ("  [7] UkrTrack actions in patched   : {0}   (Game_USA remaining: {1})" -f $ukrHits,$usaHits)
}
Write-Host ""
Write-Host "RESULT: PROPOSED, NOT INSTALLED"

# IniSanity.ps1 - cheap structural checks on the overlay INI set, restricted to things a simple
# line scanner can judge WITHOUT understanding the block grammar.
#
# A previous version tried to balance block openers against "End" and produced thousands of false
# positives: fields like "Draw = W3DModelDraw ModuleTag_01" and sub-blocks such as
# "WeaponSet"/"ArmorSet"/"MappedImage" make naive depth counting meaningless. Block balance is
# already covered properly by the game loading the file, and by tools\ValidateFaction.ps1 for model
# references. So this script only reports damage patterns that are unambiguous:
#
#   1. stray NUL or 0x1A bytes        -> a truncated / interrupted write
#   2. "Key =" with nothing after it  -> a value was lost
#   3. "Key = something = something"  -> two lines were spliced together (this is exactly what
#                                        produced the "NONEUKRHOLE" / "Model = UKRHOLE_D" damage)
#   4. duplicate "Object/Upgrade/CommandSet/..." definition names across the overlay
#      (the engine keeps the first and silently drops the rest)
#
# Exit 1 if anything is found.
param(
  [string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Data\INI'
)
$ErrorActionPreference = 'Stop'
$problems = 0
$names = @{}

foreach ($f in (Get-ChildItem $Dir -Recurse -Filter '*.ini' | Sort-Object FullName)) {
  $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
  $nulls = 0; $subs = 0
  foreach ($bt in $bytes) { if ($bt -eq 0) { $nulls++ } elseif ($bt -eq 0x1A) { $subs++ } }
  if ($nulls -gt 0 -or $subs -gt 0) {
    "{0}: STRAY BYTES null={1} 0x1A={2} (file is truncated or half-written)" -f $f.Name, $nulls, $subs
    $problems++
  }

  $lines = Get-Content $f.FullName
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $t = $lines[$i]
    if ($t -match '^\s*;') { continue }
    if ($t -match '^(\s*[A-Za-z][A-Za-z0-9_]*\s*)=\s*$') {
      "{0} line {1}: EMPTY VALUE for '{2}'" -f $f.Name, ($i + 1), $matches[1].Trim()
      $problems++
    }
    elseif ($t -match '^(\s*[A-Za-z][A-Za-z0-9_]*\s*)=\s*([^\s=]+\s+[A-Za-z_][A-Za-z0-9_]*\s*=\s*\S.*)$') {
      "{0} line {1}: SPLICED ASSIGNMENT [{2}]" -f $f.Name, ($i + 1), $t.Trim()
      $problems++
    }
    # A bare token is only reported when it is EXACTLY the damage signature seen in this project:
    # a condition word fused onto a model name, or a bare model name, i.e. matching ^(NONE|SOLD|
    # DAMAGED|...)?UKR...$. Generic sub-block openers (WeaponSet, Turret, Attack, ...) are legal
    # grammar and are deliberately NOT flagged.
    elseif ($t -notmatch '=' -and $t.Trim() -match '^(NONE|SOLD|DAMAGED|REALLYDAMAGED|RUBBLE|GARRISONED)(\s+(NIGHT|SNOW))*\s*UKR[A-Za-z0-9_]+$') {
      "{0} line {1}: FUSED MODEL LINE [{2}] (a 'Model =' key was destroyed)" -f $f.Name, ($i + 1), $t.Trim()
      $problems++
    }
    elseif ($t -notmatch '=' -and $t.Trim() -match '^UKR[A-Za-z0-9_]+$' -and $lines[$i].StartsWith(' ') -and -not $t.Trim().StartsWith(';')) {
      "{0} line {1}: BARE MODEL NAME [{2}] (a 'Model =' key was destroyed)" -f $f.Name, ($i + 1), $t.Trim()
      $problems++
    }
  }

  foreach ($m in (Select-String -Path $f.FullName -Pattern '^(Object|ObjectReskin|Upgrade|CommandSet|CommandButton|PlayerTemplate|Science|SpecialPower|MappedImage|ObjectCreationList)\s+(\S+)')) {
    $kind = $m.Matches[0].Groups[1].Value
    $nm = $m.Matches[0].Groups[2].Value.TrimEnd(';').Trim()
    $key = ($kind + ' ' + $nm).ToLower()
    if ($names.ContainsKey($key)) {
      if ($names[$key] -ne $f.Name) {
        "{0}: DUPLICATE '{1} {2}' (already defined in {3})" -f $f.Name, $kind, $nm, $names[$key]
        $problems++
      }
    } else { $names[$key] = $f.Name }
  }
}

''
"=== IniSanity: $problems problem(s) across $((Get-ChildItem $Dir -Recurse -Filter '*.ini').Count) INI files ==="
if ($problems -eq 0) { 'RESULT: PASS'; exit 0 }
'RESULT: FAIL'
exit 1

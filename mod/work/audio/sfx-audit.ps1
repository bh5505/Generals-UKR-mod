# sfx-audit.ps1 -- audit that every FireSound / Sound* / InitiateSound referenced by the
# Ukraine faction resolves to a defined AudioEvent, and report which are retail-world vs voice.
param([string]$Root = "C:\Users\libby\Default Project")
$objDir = Join-Path $Root 'mod\uk\Data\INI\Object'
$wpnIni = Join-Path $Root 'mod\uk\Data\INI\Weapon\UkraineWeapon.ini'
$upgIni = Join-Path $Root 'mod\uk\Data\INI\Upgrade\UkraineUpgrade.ini'

# every AudioEvent / DialogEvent / MusicTrack name available in retail + mod
$defined = @{}
$searchDirs = @(
  (Join-Path $Root 'mod\work\inizzh\Data\INI'),
  (Join-Path $Root 'mod\uk\Data\INI')
)
foreach ($d in $searchDirs) {
  if (-not (Test-Path $d)) { continue }
  Get-ChildItem $d -Recurse -Include '*.ini','*.INI' -File | ForEach-Object {
    foreach ($l in (Get-Content $_.FullName)) {
      if ($l -match '^\s*(AudioEvent|DialogEvent|MusicTrack)\s+(\S+)') { $defined[$Matches[2]] = 1 }
    }
  }
}
"Defined audio names (retail+mod): $($defined.Count)"
""

# collect every audio-ish reference in our faction
$refs = @()
$pat = '^\s+(\w*(?:Sound|Voice|Initiate|Ambient|Audio)\w*)\s*=\s*([^\s;]+)'
foreach ($dir in @($objDir, (Split-Path $wpnIni), (Split-Path $upgIni))) {
  Get-ChildItem $dir -Filter *.ini -File | Where-Object { $_.Name -match 'Ukr|Ukraine' } | ForEach-Object {
    $file = $_.Name
    foreach ($l in (Get-Content $_.FullName)) {
      if ($l -match $pat) {
        $f = $Matches[1]; $v = $Matches[2]
        if ($v -match '^NoSound' -or $v -match '^\d' -or $v -match '^(Yes|No)$') { continue }
        $refs += [pscustomobject]@{ File=$file; Field=$f; Val=$v }
      }
    }
  }
}
"Audio-ish references in the faction: $($refs.Count)"
""

$undef = @($refs | Where-Object { -not $defined.ContainsKey($_.Val) })
"DANGLING references (defined nowhere -> silently silent): $($undef.Count)"
$undef | Sort-Object Val | ForEach-Object { "  DANGLING  {0,-26} {1,-34} {2}" -f $_.Field, $_.Val, $_.File }
""

"### References that resolve, grouped by whether they are OUR clips or retail world SFX ###"
$refs | Where-Object { $defined.ContainsKey($_.Val) } | ForEach-Object {
  $kind = if ($_.Val -match '^Ukr|^EvaUkr') { 'OUR-voice' }
          elseif ($_.Val -match '^(uk|ukr)[a-z0-9]+$') { 'OUR-clip' }
          else { 'RETAIL-SFX' }
  [pscustomobject]@{ Kind=$kind; Val=$_.Val }
} | Group-Object Kind | ForEach-Object { "  {0,-12} {1} references" -f $_.Name, $_.Count }
""
"### Distinct RETAIL world-SFX names still used (these are shared engine sounds, not GLA voice) ###"
$refs | Where-Object { $defined.ContainsKey($_.Val) -and $_.Val -notmatch '^Ukr|^EvaUkr|^(uk|ukr)[a-z0-9]+$' } |
  Select-Object -ExpandProperty Val | Sort-Object -Unique | ForEach-Object { "  $_" }

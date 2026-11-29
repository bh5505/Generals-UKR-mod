# mismatch.ps1 -- does each unit's spoken line match what the unit actually IS?
# This is the "Shilka says quad cannon" class of defect. Read-only.
param([string]$Root = "C:\Users\libby\Default Project")

$objDir = Join-Path $Root 'mod\uk\Data\INI\Object'
$lineTsv = Join-Path $Root 'mod\work\audio\tts\uk-en\rollout-lines.tsv'

# clip -> spoken text
$clipText = @{}
foreach ($l in (Get-Content $lineTsv)) {
  $p = $l -split "`t"
  if ($p.Count -ge 3) { $clipText[$p[0]] = $p[2] }
}
# also the pilot set
$pilot = Join-Path $Root 'mod\work\audio\tts\uk-en\uk-lines.tsv'
if (Test-Path $pilot) {
  foreach ($l in (Get-Content $pilot)) {
    $p = $l -split "`t"
    if ($p.Count -ge 3 -and $p[2] -notmatch '^IPA:') { if (-not $clipText.ContainsKey($p[0])) { $clipText[$p[0]] = $p[2] } }
  }
}

# event -> sound list, from the two Voice INIs
$eventSounds = @{}
foreach ($f in (Get-ChildItem (Join-Path $Root 'mod\uk\Data\INI\Voice') -Filter *.ini -File)) {
  $cur = $null
  foreach ($raw in (Get-Content $f.FullName)) {
    $l = $raw.Trim()
    if ($l -match '^AudioEvent\s+(\S+)') { $cur = $Matches[1]; $eventSounds[$cur] = @(); continue }
    if ($null -ne $cur) {
      if ($l -match '^Sounds\s*=\s*(.+)$') { $eventSounds[$cur] = ($Matches[1] -split '\s+') }
      if ($l -eq 'End') { $cur = $null }
    }
  }
}

# object -> display name, kindof, voice fields
$rows = @()
Get-ChildItem $objDir -Filter *.ini -File | ForEach-Object {
  $obj = $null; $dn = ''; $kind = ''; $voices = @()
  foreach ($raw in (Get-Content $_.FullName)) {
    if ($raw -match '^Object\s+(\S+)\s*$') { $obj = $Matches[1]; continue }
    if ($raw -match '^\s+DisplayName\s*=\s*(\S+)') { $dn = $Matches[1] }
    if ($raw -match '^\s+KindOf\s*=\s*(.+)$') { $kind = $Matches[1] }
    if ($raw -match '^\s+(Voice\w+)\s*=\s*(\S+)') { $voices += $Matches[2] }
  }
  if ($obj -and $voices.Count -gt 0) {
    $says = @()
    foreach ($v in ($voices | Select-Object -Unique)) {
      if ($eventSounds.ContainsKey($v)) {
        foreach ($s in $eventSounds[$v]) { if ($clipText.ContainsKey($s)) { $says += $clipText[$s] } }
      }
    }
    $rows += [pscustomobject]@{
      Obj      = $obj
      Display  = ($dn -replace '^OBJECT:','')
      KindOf   = $kind.Trim()
      Distinct = ($says | Select-Object -Unique).Count
      Says     = (($says | Select-Object -Unique) -join ' | ')
    }
  }
}
$rows | Sort-Object Obj | ForEach-Object {
  "OBJ: $($_.Obj)   [display=$($_.Display)]"
  "  KindOf: $($_.KindOf)"
  "  speaks ($($_.Distinct)): $($_.Says)"
  ""
}

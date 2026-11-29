# audio-audit.ps1 -- read-only. Per-object voice field audit + wav<->event cross ref.
# Pure ASCII.
param(
  [string]$Root = "C:\Users\libby\Default Project"
)
$objDir = Join-Path $Root 'mod\uk\Data\INI\Object'
$voiceDir = Join-Path $Root 'mod\uk\Data\INI\Voice'
$sndDir = Join-Path $Root 'mod\uk\Data\Audio\Sounds'

# --- 1. all AudioEvent names in mod Voice INIs -> sound refs
$events = @{}
Get-ChildItem $voiceDir -File | ForEach-Object {
  $f = $_.Name
  $cur = $null
  foreach ($raw in (Get-Content $_.FullName)) {
    $l = $raw.Trim()
    if ($l -match '^;') { continue }
    if ($l -match '^AudioEvent\s+(\S+)') {
      $cur = $Matches[1]
      if (-not $events.ContainsKey($cur)) { $events[$cur] = @{ File = $f; Sounds = (New-Object System.Collections.ArrayList); Raw = '' } }
      continue
    }
    if ($null -ne $cur) {
      if ($l -match '^Sounds\s*=\s*(.+)$') {
        foreach ($s in ($Matches[1] -split '\s+')) { [void]$events[$cur].Sounds.Add($s) }
        $events[$cur].Raw = $Matches[1]
      }
      if ($l -eq 'End') { $cur = $null }
    }
  }
}
"# EVENTS_DEFINED=" + $events.Count | Write-Output

# --- 2. wav files present
$wavs = @{}
Get-ChildItem $sndDir -Filter *.wav -File | ForEach-Object { $wavs[[IO.Path]::GetFileNameWithoutExtension($_.Name)] = $_.Length }

# --- 3. referenced sounds that have no wav
$missing = @()
foreach ($k in $events.Keys) {
  foreach ($s in $events[$k].Sounds) {
    if (-not $wavs.ContainsKey($s)) { $missing += "$k`t$s`t$($events[$k].File)" }
  }
}
"# MISSING_WAV_FOR_EVENT_SOUND=" + $missing.Count | Write-Output
$missing | Sort-Object | Write-Output

# --- 4. orphan wavs (present, unreferenced)
$referenced = @{}
foreach ($k in $events.Keys) { foreach ($s in $events[$k].Sounds) { $referenced[$s] = $true } }
$orphan = @($wavs.Keys | Where-Object { -not $referenced.ContainsKey($_) })
"# ORPHAN_WAVS=" + $orphan.Count | Write-Output
$orphan | Sort-Object | Write-Output

# --- 5. per-object voice field table
$rows = @()
Get-ChildItem $objDir -File | ForEach-Object {
  $file = $_.Name
  $obj = $null
  foreach ($raw in (Get-Content $_.FullName)) {
    $l = $raw.Trim()
    if ($l -match '^Object\s+(\S+)') { $obj = $Matches[1]; continue }
    if ($l -match '^(Voice\w+)\s*=\s*(\S+)') {
      $field = $Matches[1]; $val = $Matches[2]
      $rows += [pscustomobject]@{ File = $file; Obj = $obj; Field = $field; Val = $val }
    }
  }
}
$rows | Export-Csv (Join-Path $env:TEMP 'voice-audit.csv') -NoTypeInformation
"# OBJECT_VOICE_FIELDS=" + $rows.Count | Write-Output

# --- 6. undefined event references (value not in events, not NoSound*)
$undef = @($rows | Where-Object { $_.Val -notmatch '^NoSound' -and -not $events.ContainsKey($_.Val) })
"# UNDEFINED_EVENT_REFS=" + $undef.Count | Write-Output
$undef | ForEach-Object { "UNDEF`t$($_.Obj)`t$($_.Field)`t$($_.Val)`t$($_.File)" }

# --- 7. which objects are fully silent
$byObj = $rows | Group-Object Obj
"# OBJECTS_WITH_VOICE_FIELDS=" + $byObj.Count | Write-Output
foreach ($g in $byObj) {
  $noSound = @($g.Group | Where-Object { $_.Val -match '^NoSound' }).Count
  if ($noSound -eq $g.Count) { "ALLSILENT`t$($g.Name)`t$($g.Count)" }
}

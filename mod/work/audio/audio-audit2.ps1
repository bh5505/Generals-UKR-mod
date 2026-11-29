# audio-audit2.ps1 -- read-only. Block-aware per-object voice field audit.
# Only "Object <name>" at column 0 starts a ThingTemplate block. Pure ASCII.
param(
  [string]$Root = "C:\Users\libby\Default Project"
)
$objDir   = Join-Path $Root 'mod\uk\Data\INI\Object'
$voiceDir = Join-Path $Root 'mod\uk\Data\INI\Voice'
$sndDir   = Join-Path $Root 'mod\uk\Data\Audio\Sounds'

$events = @{}
Get-ChildItem $voiceDir -File | ForEach-Object {
  $f = $_.Name; $cur = $null
  foreach ($raw in (Get-Content $_.FullName)) {
    $l = $raw.Trim()
    if ($l -match '^;') { continue }
    if ($l -match '^AudioEvent\s+(\S+)') {
      $cur = $Matches[1]
      if (-not $events.ContainsKey($cur)) { $events[$cur] = @{ File = $f; Sounds = (New-Object System.Collections.ArrayList) } }
      continue
    }
    if ($null -ne $cur) {
      if ($l -match '^Sounds\s*=\s*(.+)$') { foreach ($s in ($Matches[1] -split '\s+')) { [void]$events[$cur].Sounds.Add($s) } }
      if ($l -eq 'End') { $cur = $null }
    }
  }
}

$rows = @()
Get-ChildItem $objDir -File | ForEach-Object {
  $file = $_.Name; $obj = $null
  foreach ($raw in (Get-Content $_.FullName)) {
    if ($raw -match '^Object\s+(\S+)\s*$') { $obj = $Matches[1]; continue }
    if ($raw -match '^\s+(Voice\w+)\s*=\s*(\S+)') {
      $rows += [pscustomobject]@{ File = $file; Obj = $obj; Field = $Matches[1]; Val = $Matches[2] }
    }
  }
}
$rows | Export-Csv (Join-Path $env:TEMP 'voice-audit2.csv') -NoTypeInformation
"# OBJECT_VOICE_FIELDS=" + $rows.Count | Write-Output
"# OBJECTS_WITH_VOICE=" + (@($rows | Group-Object Obj).Count) | Write-Output

$undef = @($rows | Where-Object { $_.Val -notmatch '^NoSound' -and -not $events.ContainsKey($_.Val) })
"# UNDEFINED_EVENT_REFS=" + $undef.Count | Write-Output
$undef | ForEach-Object { "UNDEF`t$($_.Obj)`t$($_.Field)`t$($_.Val)`t$($_.File)" }

"# --- PER OBJECT ---"
foreach ($g in ($rows | Group-Object Obj | Sort-Object Name)) {
  $ns = @($g.Group | Where-Object { $_.Val -match '^NoSound' }).Count
  "OBJ`t$($g.Name)`tfields=$($g.Count)`tsilent=$ns`t$($g.Group[0].File)"
}

"# --- FIELD COVERAGE per object type ---"
$rows | Group-Object Field | Sort-Object Count -Descending | ForEach-Object { "FIELD`t$($_.Name)`t$($_.Count)" }

"# --- WAV DURATIONS (bytes/44100 -> sec, 16-bit mono 22050Hz = 44100 B/s) ---"
Get-ChildItem $sndDir -Filter *.wav -File | Sort-Object Name | ForEach-Object {
  $sec = [math]::Round($_.Length / 44100.0, 2)
  "WAV`t$([IO.Path]::GetFileNameWithoutExtension($_.Name))`t$($_.Length)`t$sec"
}

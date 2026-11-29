# FixGenerator.ps1 - replace the broken hole-INSERT section in mod\tweaks.tsv with the
# correct base-object pattern (see mapping.tsv OBJ GLAHole rows).
# ObjectReskin can only override Draw/Geometry-family fields (s_objectReskinFieldParseTable),
# so Side/Prerequisites/RebuildHoleBehavior must live on the base hole Objects.
$ErrorActionPreference = 'Stop'
$t = 'C:\Users\libby\Default Project\mod\tweaks.tsv'
$lines = [System.IO.File]::ReadAllLines($t)

$start = -1; $end = -1
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($start -lt 0 -and $lines[$i] -match '^;\s*=+ holes \(ObjectReskin of GLAHole') { $start = $i }
  elseif ($start -ge 0 -and $lines[$i] -match '^INSERT\s+Ukr_GLAHoleHimars\s') { $end = $i }
}
if ($start -lt 0 -or $end -le $start) { throw "hole section not found (start=$start end=$end)" }
$removed = $end - $start + 1
Write-Output ("removing lines {0}..{1} ({2} lines)" -f ($start+1), ($end+1), $removed)

$new = @(
  '; ============ hole bases (full Objects cloned from GLAHole, one per side) ============',
  '; WHY: ObjectReskin is parsed against s_objectReskinFieldParseTable (Draw, Geometry*,',
  ';      FenceWidth/XOffset, MaxSimultaneous*) ONLY. Side/Prerequisites/Behavior lines in a',
  ';      reskin are unknown fields: the first End after the Draw blocks terminates the',
  ';      reskin and the leftover sub-section lines become stray top-level tokens',
  ';      (INI::load throws INI_UNKNOWN_TOKEN -> crash during init). So the side-specific',
  ';      Side/Prerequisites/RebuildHoleBehavior live on these base Objects (vanilla pattern:',
  ';      Chem_GLAHole / Demo_GLAHole) and the per-building holes are appearance-only reskins.',
  '; Generic base: name engine already sets Prereq -> Ukr_GLACommandCenter and',
  ';      Worker -> Ukr_GLAInfantryWorker; the OBJ Side auto-rewrite sets Side = Ukraine.',
  '; General bases: LINE tweaks set their own side/prereq/worker.',
  'LINE	Ukr_Zel_GLAHoleBase	^\s*Side\s*=.*$	  Side              = UkraineZelenskyy',
  'LINE	Ukr_Zel_GLAHoleBase	^\s*Object\s*=.*$	    Object = Ukr_Zel_UkraineCommandCenter',
  'LINE	Ukr_Zel_GLAHoleBase	^\s*WorkerObjectName\s*=.*$	    WorkerObjectName          = Ukr_Zel_GLAInfantryWorker',
  'LINE	Ukr_Hrom_GLAHoleBase	^\s*Side\s*=.*$	  Side              = UkraineHrom',
  'LINE	Ukr_Hrom_GLAHoleBase	^\s*Object\s*=.*$	    Object = Ukr_Hrom_UkraineCommandCenter',
  'LINE	Ukr_Hrom_GLAHoleBase	^\s*WorkerObjectName\s*=.*$	    WorkerObjectName          = Ukr_Hrom_GLAInfantryWorker',
  'LINE	Ukr_Melnik_GLAHoleBase	^\s*Side\s*=.*$	  Side              = UkraineMelnyk',
  'LINE	Ukr_Melnik_GLAHoleBase	^\s*Object\s*=.*$	    Object = Ukr_Melnik_UkraineCommandCenter',
  'LINE	Ukr_Melnik_GLAHoleBase	^\s*WorkerObjectName\s*=.*$	    WorkerObjectName          = Ukr_Melnik_GLAInfantryWorker',
  '; ============ holes (appearance-only ObjectReskins; base carries Side/Prereq/Worker) ============',
  '; The name engine points every reskin header at the shared default base (Ukr_GLAHoleBase,',
  '; first OBJ GLAHole mapping row); OVERRIDE re-points the general holes to their own base.',
  'OVERRIDE	Ukr_Zel_GLAHoleCommandCenter	Ukr_GLAHoleBase	Ukr_Zel_GLAHoleBase',
  'OVERRIDE	Ukr_Hrom_GLAHoleCommandCenter	Ukr_GLAHoleBase	Ukr_Hrom_GLAHoleBase',
  'OVERRIDE	Ukr_Melnik_GLAHoleCommandCenter	Ukr_GLAHoleBase	Ukr_Melnik_GLAHoleBase',
  'OVERRIDE	Ukr_Melnik_GLAHoleBarracks	Ukr_GLAHoleBase	Ukr_Melnik_GLAHoleBase',
  'OVERRIDE	Ukr_Zel_GLAHoleArmsDealer	Ukr_GLAHoleBase	Ukr_Zel_GLAHoleBase',
  'OVERRIDE	Ukr_Hrom_GLAHoleArmsDealer	Ukr_GLAHoleBase	Ukr_Hrom_GLAHoleBase'
)

$out = New-Object System.Collections.Generic.List[string]
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($i -eq $start) { foreach ($nl in $new) { $out.Add([string]$nl) } }
  if ($i -ge $start -and $i -le $end) { continue }
  $out.Add([string]$lines[$i])
}
[System.IO.File]::WriteAllLines($t, $out)
Write-Output ("tweaks.tsv: {0} -> {1} lines" -f $lines.Count, $out.Count)

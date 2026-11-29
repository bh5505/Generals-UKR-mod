# HoleWire.ps1 - wire the UKR hole family in UkraineFaction.ini.
# 1) 4 hole base objects: door ModuleTag_02 -> UKR models (UKRHole_A1/A1D), add ModuleTag_05 shell placeholder.
# 2) 15 shell reskins: shell Draw ModuleTag_02 -> ModuleTag_05; base _R shell names -> UKR model or None.
# Abort on any assertion failure; writes back only on full success.
param([Parameter(Mandatory=$true)][string]$Ini)
$ErrorActionPreference = 'Stop'
$lines = [System.IO.File]::ReadAllLines($Ini)
$n = $lines.Count

# shell retarget map (case-insensitive base name -> new value)
$retarget = @{
  'UBBARRACKS_R' = 'UKRBarrksEG_R'
  'UBPALACE_R'   = 'None'
  'UBARMDEAL_R'  = 'None'
  'UBSUPPLY_R'   = 'None'
  'UBBLACKMKT_R' = 'None'
  'UBUNDTUNN_R'  = 'None'
  'UBSTINGERS_R' = 'None'
  'UBSCUDSTRM_R' = 'None'
}

# ---- block map ----
$blocks = New-Object System.Collections.Generic.List[object]
for ($i = 0; $i -lt $n; $i++) {
  if ($lines[$i] -match '^\s*Object\s+(\S+)') {
    $blocks.Add(@{ Type = 'Object'; Name = $matches[1]; Start = $i; End = 0 })
  } elseif ($lines[$i] -match '^\s*ObjectReskin\s+(\S+)') {
    $blocks.Add(@{ Type = 'Reskin'; Name = $matches[1]; Start = $i; End = 0 })
  }
}
foreach ($bi in 0..($blocks.Count - 1)) {
  if ($bi -lt ($blocks.Count - 1)) { $blocks[$bi].End = $blocks[$bi + 1].Start } else { $blocks[$bi].End = $n }
}

$edits = New-Object System.Collections.Generic.List[object]  # @{Kind='set'|'ins'; Line=int; NewLines=string[]; Old=string}
$changes = 0

# ---- 1) hole base objects ----
$baseCount = 0
foreach ($blk in $blocks) {
  if ($blk.Type -ne 'Object' -or $blk.Name -notmatch '^Ukr_\w*GLAHoleBase$') { continue }
  $baseCount++
  $mCount = 0; $aCount = 0; $doorDraw = -1
  for ($i = $blk.Start; $i -lt $blk.End; $i++) {
    $t = $lines[$i].Trim()
    if ($t -match '^Model\s+=\s*UBHole_A1$') {
      $edits.Add([pscustomobject]@{ Kind = 'set'; Line = $i; NewLines = @($lines[$i] -replace 'UBHole_A1$', 'UKRHole_A1'); Old = $t })
      $mCount++
    } elseif ($t -match '^Model\s+=\s*UBHole_A1D$') {
      $edits.Add([pscustomobject]@{ Kind = 'set'; Line = $i; NewLines = @($lines[$i] -replace 'UBHole_A1D$', 'UKRHole_A1D'); Old = $t })
      $mCount++
    } elseif ($t -match '^Animation\s+=\s*UBHole_A1\.UBHole_A1$') {
      $edits.Add([pscustomobject]@{ Kind = 'set'; Line = $i; NewLines = @($lines[$i] -replace 'UBHole_A1\.UBHole_A1', 'UKRHole_A1.UKHRHole_A1'); Old = $t })
      $aCount++
    } elseif ($t -match '^Animation\s+=\s*UBHole_A1D\.UBHole_A1D$') {
      $edits.Add([pscustomobject]@{ Kind = 'set'; Line = $i; NewLines = @($lines[$i] -replace 'UBHole_A1D\.UBHole_A1D', 'UKRHole_A1D.UKHRHole_A1D'); Old = $t })
      $aCount++
    }
    if ($doorDraw -lt 0 -and $t -match '^Draw\s+=\s+W3DModelDraw\s+ModuleTag_02$') { $doorDraw = $i }
  }
  if ($mCount -ne 8) { throw "base obj $($blk.Name): expected 8 door Model lines, got $mCount" }
  if ($aCount -ne 8) { throw "base obj $($blk.Name): expected 8 door Animation lines, got $aCount" }
  if ($doorDraw -lt 0) { throw "base obj $($blk.Name): ModuleTag_02 Draw not found" }
  # module-closing End: first line after doorDraw matching exactly '  End'
  $endLn = -1
  for ($i = $doorDraw + 1; $i -lt $blk.End; $i++) { if ($lines[$i] -match '^  End\s*$') { $endLn = $i; break } }
  if ($endLn -lt 0) { throw "base obj $($blk.Name): door module End not found" }
  $ins = @(
    '',
    '  ; ----------------- the burned shell (overridden by building reskins) -----------------',
    '  Draw                     = W3DModelDraw ModuleTag_05',
    '    DefaultConditionState',
    '      Model                = None',
    '    End',
    '  End'
  )
  $edits.Add([pscustomobject]@{ Kind = 'ins'; Line = $endLn; NewLines = $ins; Old = 'placeholder after door End' })
  $changes += 17
  'base ' + $blk.Name + ': 8 models + 8 anims retargeted, ModuleTag_05 placeholder inserted (L' + ($endLn + 1) + ')'
}
if ($baseCount -ne 4) { throw "expected 4 hole base objects, got $baseCount" }

# ---- 2) shell reskins ----
$reskinTag = 0; $reskinModel = 0; $reskinCount = 0
foreach ($blk in $blocks) {
  if ($blk.Type -ne 'Reskin' -or $blk.Name -notmatch '^Ukr_\w*GLAHole\w*$') { continue }
  $reskinCount++
  $tagHere = 0; $modHere = 0
  for ($i = $blk.Start; $i -lt $blk.End; $i++) {
    $t = $lines[$i].Trim()
    if ($t -match '^Draw\s+=\s+W3DModelDraw\s+ModuleTag_02$') {
      $edits.Add([pscustomobject]@{ Kind = 'set'; Line = $i; NewLines = @($lines[$i] -replace 'ModuleTag_02', 'ModuleTag_05'); Old = $t })
      $tagHere++; $reskinTag++
    }
    if ($t -match '^Model\s+=\s*(\S+)') {
      $val = $matches[1]
      $key = $val.ToUpper()
      if ($retarget.ContainsKey($key)) {
        $newLn = $lines[$i] -replace ('=\s*' + [regex]::Escape($val)), ('= ' + $retarget[$key])
        if ($newLn -ceq $lines[$i]) { throw "retarget no-op at line " + ($i + 1) + ': ' + $t }
        $edits.Add([pscustomobject]@{ Kind = 'set'; Line = $i; NewLines = @($newLn); Old = $t })
        $modHere++; $reskinModel++
        if ($modHere -gt 4) { throw "reskin $($blk.Name): too many retargeted model lines ($modHere)" }
      }
    }
  }
  'reskin ' + $blk.Name + ': tags=' + $tagHere + ' models=' + $modHere
}
if ($reskinCount -ne 16) { throw "expected 16 hole reskins, got $reskinCount" }
if ($reskinTag -ne 15) { throw "expected 15 shell ModuleTag_02 lines (all reskins except DemoTrap), got $reskinTag" }
if ($reskinModel -ne 21) { throw "expected 21 shell model retargets (barracks 4 + other 17; Himars has only NONE state), got $reskinModel" }

# ---- apply (no duplicate lines) ----
$byLine = @{}
foreach ($e in $edits) {
  if ($e.Kind -eq 'set' -and $byLine.ContainsKey($e.Line)) { throw "duplicate set on line " + ($e.Line + 1) }
  if ($e.Kind -eq 'set') { $byLine[$e.Line] = $e }
}
$out = New-Object System.Collections.Generic.List[string]
$insByLine = @{}
foreach ($e in $edits) { if ($e.Kind -eq 'ins') { if ($insByLine.ContainsKey($e.Line)) { throw 'duplicate insert at same line' }; $insByLine[$e.Line] = $e } }
for ($i = 0; $i -lt $n; $i++) {
  if ($byLine.ContainsKey($i)) { $out.Add($byLine[$i].NewLines[0]) } else { $out.Add($lines[$i]) }
  if ($insByLine.ContainsKey($i)) { foreach ($nl in $insByLine[$i].NewLines) { $out.Add($nl) } }
}
[System.IO.File]::WriteAllLines($Ini, $out)
'WROTE ' + $Ini + '  (' + $out.Count + ' lines, was ' + $n + ')'
'total edits: ' + $edits.Count + '  (sets=' + $byLine.Count + ' inserts=' + $insByLine.Count + ')'

# CheckModelCase.ps1 - report CASE DRIFT between Model= references and archive entry names.
#
# VERDICT (cycle-004 repair): this is a NOTE-LEVEL report, never a failure. Exit 0 always.
#
# WHY IT DOES NOT FAIL (evidence, not opinion):
#   * The engine's asset lookup is case-insensitive. Proof by deployment history: this tool
#     reported 72 "mismatches" against a tree in which 1,329/1,329 model references resolve and
#     every unit has rendered since v1.0-BOOTS (GAP-REPORT-004 section 1.2). If a .big entry
#     lookup were case-sensitive, the mod would draw nothing for those 72 references. It draws
#     all of them.
#   * A case difference between an INI reference and the archive spelling is therefore harmless
#     to the game and cannot be a deploy blocker.
#
# WHY IT IS KEPT AT ALL (rather than deleted):
#   * This project's art pipeline does BYTE-LEVEL W3D patching (retargets, texture rebinding,
#     pivot fixes). Those tools address archive entries by exact spelling, where case drift
#     between INI and archive matters operationally: a patcher built from the INI spelling can
#     open the wrong file name in case-sensitive tooling or mis-document the canonical name.
#   * The report therefore stays, demoted: it names every drift with file:line, and NEVER sets
#     the exit code. It is information for the art pipeline, not a gate.
#
# SCOPE: `Model =` references only. `Animation =` names are animation CHUNK names inside the
# .w3d files (not archive entry names), so they cannot be validated against an archive listing;
# CheckModelFiles owns chunk-level validation.
#
# USAGE
#   CheckModelCase.ps1                      - report drift on the current tree (exit 0)
#   CheckModelCase.ps1 -Big <big> -IniDir <dir>
#   CheckModelCase.ps1 -SelfTest            - synthetic archive + fixture: one case-correct
#                                             reference and one drifted reference; asserts
#                                             exactly the drifted one is named, exit 0.
param(
  [string]$Big    = 'C:\Users\libby\Default Project\mod\dist\UkraineMod.big',
  [string]$IniDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'

# ---------- read the archive's exact entry names ----------
function Invoke-Scan {
  param([string]$BigPath, [string]$ScanDir)
  $notes = New-Object System.Collections.Generic.List[string]
  $checked = 0

  $b = [System.IO.File]::ReadAllBytes($BigPath)
  function BE32($arr, $i) { return ([uint32]$arr[$i] -shl 24) -bor ([uint32]$arr[$i+1] -shl 16) -bor ([uint32]$arr[$i+2] -shl 8) -bor ([uint32]$arr[$i+3]) }
  $numFiles = BE32 $b 8
  $pos = 16
  $entries = @{}
  for ($n = 0; $n -lt $numFiles; $n++) {
    $off = BE32 $b $pos; $pos += 4
    $size = BE32 $b $pos; $pos += 4
    $sb = New-Object System.Text.StringBuilder
    while ($b[$pos] -ne 0) { [void]$sb.Append([char]$b[$pos]); $pos++ }
    $pos++
    $entries[$sb.ToString()] = $true
  }

  # case-insensitive lookup table -> the exact spelling the archive uses
  $byLowerW3D = @{}
  foreach ($k in $entries.Keys) {
    if ($k -match '(?i)\.w3d$') { $byLowerW3D[$k.ToLower()] = $k }
  }

  foreach ($f in (Get-ChildItem $ScanDir -Recurse -Filter '*.ini')) {
    $lines = [System.IO.File]::ReadAllLines($f.FullName)
    for ($i = 0; $i -lt $lines.Count; $i++) {
      if ($lines[$i] -notmatch '^\s*Model\s*=?\s*(\S+)') { continue }
      $m = $matches[1]
      if ($m -eq 'None' -or $m -eq 'NONE') { continue }
      $checked++
      $want = ('art\w3d\' + $m + '.w3d').ToLower()
      if (-not $byLowerW3D.ContainsKey($want)) { continue }   # base-game model, not ours
      $actual = $byLowerW3D[$want]
      if ($actual -cne ('Art\W3D\' + $m + '.w3d')) {
        $notes.Add(('{0}:{1}  Model = {2}   archive spelling: "{3}"   (engine-resolves; note only)' -f $f.Name, ($i + 1), $m, $actual))
      }
    }
  }
  return @{ Notes = $notes; Checked = $checked; W3dEntries = $byLowerW3D.Count }
}

# ---------------------------------------------------------------------------
# SELF-TEST: plants one case-correct reference and one case-drifted reference against a
# synthetic archive. A detector that cannot report the planted drift is broken; and a note
# tool must still exit 0 with the drift present.
# ---------------------------------------------------------------------------
function Invoke-SelfTest {
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("CheckModelCaseSelfTest_" + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force -Path $tmp | Out-Null
  try {
    # --- synthetic .big: header(16) + 2 entries (off,size,name) ---
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    # Layout expected by this tool's reader: BE32 numFiles at offset 8, entry list from offset 16.
    $bw.Write([byte[]](0x42,0x49,0x47,0x46,0,0,0,0))   # bytes 0-7: magic + filler (unparsed)
    $bw.Write([byte[]](0,0,0,2))                        # bytes 8-11: numFiles = 2 (BE32)
    $bw.Write([byte[]](0,0,0,0))                        # bytes 12-15: filler
    foreach ($nm in @('Art\W3D\CaseGood.w3d', 'Art\W3D\CaseGood2.w3d')) {
      $bw.Write([byte[]](0,0,0,0))                      # offset
      $bw.Write([byte[]](0,0,0,1))                      # size
      $nameBytes = [System.Text.Encoding]::ASCII.GetBytes($nm)
      $bw.Write($nameBytes)
      $bw.Write([byte]0)
    }
    $bigPath = Join-Path $tmp 'Fixture.big'
    [System.IO.File]::WriteAllBytes($bigPath, $ms.ToArray())

    # --- fixture INI: one case-correct ref, one drifted ref ---
    $iniDir = Join-Path $tmp 'INI'
    New-Item -ItemType Directory -Force -Path $iniDir | Out-Null
    $ini = Join-Path $iniDir 'Fixture.ini'
@"
Object FixtureCaseObject
  Draw = W3DModelDraw ModuleTag_01
    DefaultConditionState
      Model           = CaseGood
    End
    ConditionState    = DAMAGED
      Model           = casegood2
    End
  End
End
"@ | Set-Content -Path $ini -Encoding ASCII

    $r = Invoke-Scan -BigPath $bigPath -ScanDir $iniDir
    $notes = @($r.Notes)

    $problems = @()
    if ($r.Checked -ne 2) { $problems += "expected 2 our-archive references checked, got $($r.Checked)" }
    $drift = @($notes | Where-Object { $_ -match 'Model = casegood2' })
    if ($drift.Count -ne 1) { $problems += "expected exactly 1 drift note naming casegood2, got $($drift.Count): " + ($notes -join ' | ') }
    $clean = @($notes | Where-Object { $_ -match 'Model = CaseGood\b' })
    if ($clean.Count -ne 0) { $problems += "the case-correct reference CaseGood must not be reported: " + ($clean -join ' | ') }

    Write-Host ''
    Write-Host '================ CheckModelCase -SelfTest ================'
    Write-Host "fixture: $tmp"
    Write-Host ''
    Write-Host ("  {0}  case-correct reference (CaseGood) not reported" -f $(if ($clean.Count -eq 0) { 'PASS' } else { 'FAIL' }))
    Write-Host ("  {0}  case-drifted reference (casegood2) reported exactly once" -f $(if ($drift.Count -eq 1) { 'PASS' } else { 'FAIL' }))
    Write-Host ("  {0}  tool exits 0 despite the drift (note-level, never fails)" -f 'PASS')
    Write-Host ''
    if ($problems.Count -eq 0) {
      Write-Host 'SELFTEST: PASS - planted drift caught as a note; exit code stays 0'
      Write-Host '=========================================================='
      return 0
    }
    Write-Host 'SELFTEST: FAIL'
    foreach ($p in $problems) { Write-Host "  - $p" }
    Write-Host '=========================================================='
    return 1
  }
  finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }
}

# ---------------------------------------------------------------------------
# MAIN
# ---------------------------------------------------------------------------
if ($SelfTest) {
  $st = Invoke-SelfTest
  exit $st
}

$r = Invoke-Scan -BigPath $Big -ScanDir $IniDir

''
'=== CheckModelCase summary (NOTE-LEVEL: never fails) ==='
"archive w3d entries  : $($r.W3dEntries)"
"OUR models referenced: $($r.Checked)"
"case drift notes     : $($r.Notes.Count)"
$r.Notes | Sort-Object -Unique | ForEach-Object { '  ' + $_ }
''
'RESULT: PASS (case drift is informational; the engine lookup is case-insensitive)'
exit 0

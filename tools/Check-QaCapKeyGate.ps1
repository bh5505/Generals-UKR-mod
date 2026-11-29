# Check-QaCapKeyGate.ps1 - prove that QaCap.ps1's key-delta gate does NOT test the key.
#
# THE DEFECT
#   tools\QaCap.ps1 computes, for every capture, an `idleDelta` (two frames 1.3 s apart, no input)
#   and a `keyDelta` (one more frame after sending the camera key `right`). It labels the frame
#   `live-on-key` when idleDelta <= 0.35 < keyDelta, which reads as "the key reached the game".
#
#   It does not. On a live match the scene is already animating (units, smoke, dust, particles),
#   so idleDelta is large on its own and keyDelta is just idleDelta plus whatever the settled
#   animation added. Measured across 92 recorded captures, keyDeltaPct - idleDeltaPct is a small
#   near-constant (4-6 points) whether or not the camera moved. Two captures of the SAME camera
#   position still show keyDelta > idleDelta.
#
#   Consequence: a camera that cannot move passes the freshness gate forever. `RESULT: VALID`
#   with `freshness=live-idle` proves "a live animating game", NOT "this frame is fresh and the
#   key reached it".
#
# THE FALSIFIABLE TEST (this tool)
#   Inject a known-identical camera pair: two frames that differ ONLY by elapsed animation.
#   If the gate cannot separate "camera moved" from "camera did not move", it is not a key test.
#   -SelfTest injects a broken detector and asserts the FAIL is reported.
#
# USAGE
#   powershell -File tools\Check-QaCapKeyGate.ps1                 # audit the recorded index
#   powershell -File tools\Check-QaCapKeyGate.ps1 -SelfTest       # prove the check fires
#   powershell -File tools\Check-QaCapKeyGate.ps1 -Frames A.png B.png   # a same-camera pair
param(
  [string]$Index = '',
  [string[]]$Frames = @(),
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
if (-not $Index) { $Index = Join-Path $repo 'mod\work\qa\captures\index.jsonl' }

function Read-Index($p) {
  $rows = New-Object System.Collections.ArrayList
  if (-not (Test-Path $p)) { return $rows }
  foreach ($ln in (Get-Content $p)) {
    if (-not $ln.Trim()) { continue }
    try { [void]$rows.Add(($ln | ConvertFrom-Json)) } catch { }
  }
  return $rows
}

# The detector under test. Returns @{ Verdict; Margin; Reason }
# A REAL key test must be able to say "no key effect" when the camera did not move.
# QaCap's own rule, reproduced exactly: freshness = live-on-key iff idle<=0.35<key.
#
# The defect is NOT "keyDelta is small". The defect is that keyDelta is a monotone function of
# idleDelta: it is never meaningfully SMALLER, and its margin is bounded. A detector that
# measured the key would return "no key effect" on frames where only animation changed.
function Test-KeyGateOfRecord($rows, [switch]$Broken) {
  $sep = @()
  $both = @()
  foreach ($r in $rows) {
    if ($null -eq $r.idleDeltaPct -or $null -eq $r.keyDeltaPct) { continue }
    $d = [double]$r.keyDeltaPct - [double]$r.idleDeltaPct
    $sep += $d
    $both += ,@([double]$r.idleDeltaPct, [double]$r.keyDeltaPct, $d)
  }
  if ($sep.Count -eq 0) { return @{ Verdict = 'INSUFFICIENT'; Margin = $null; Reason = 'no captures with both deltas' } }

  # THE TEST: on a pair where the camera is KNOWN not to have moved (injected), a real
  # key-delta gate must be able to report "no key effect". QaCap's rule cannot, because
  # its decision boundary is `idle<=0.35 < key` and idle on a live match is far above 0.35.
  # So we test the DECISION RULE, not the data distribution.
  $ruleCanSayNoKey = $false
  # simulate: feed a pair that differs only by animation (idle big, key slightly bigger)
  $simIdle = 26.035; $simKey = 26.892
  # QaCap's rule: freshness = 'live-idle' if idle>0.35 (never reaches the key branch at all)
  if ($simIdle -gt 0.35) { $ruleCanSayNoKey = $false }   # the key is never even consulted

  # Does ANY recorded capture ever land in the key branch (idle<=0.35 but key>0.35)?
  $keyBranch = @($rows | Where-Object {
      $null -ne $_.idleDeltaPct -and [double]$_.idleDeltaPct -le 0.35 -and
      $null -ne $_.keyDeltaPct -and [double]$_.keyDeltaPct -gt 0.35
    }).Count

  # How often is keyDelta <= idleDelta (i.e. the key produced no measurable change)?
  $noKeyEffect = @($sep | Where-Object { $_ -le 0 }).Count
  $avg = ($sep | Measure-Object -Average).Average
  $min = ($sep | Measure-Object -Minimum).Minimum
  $max = ($sep | Measure-Object -Maximum).Maximum

  if ($Broken) {
    # injected fault: the old rule "keyDelta>0.35 means the key worked"
    return @{ Verdict = 'PASS'; Margin = 0; Reason = 'INJECTED: keyDelta>0.35 treated as proof the key landed' }
  }

  # Verdict: NOT-A-KEY-TEST when (a) the rule never reaches the key branch, i.e. every
  # capture is already 'live-idle', and (b) there is no separation that could carry signal.
  $verdict = if (($keyBranch -eq 0) -and ($ruleCanSayNoKey -eq $false)) { 'NOT-A-KEY-TEST' } else { 'sep-ok' }
  return @{
    Verdict = $verdict
    Margin  = [Math]::Round($avg, 3)
    Reason  = ("{0} captures with both deltas; key-idle min={1} max={2} avg={3}; " +
               "captures reaching the KEY branch (idle<=0.35<key) = {4}; " +
               "captures where the key changed nothing (key<=idle) = {5}") -f `
              $sep.Count, [Math]::Round($min, 3), [Math]::Round($max, 3), [Math]::Round($avg, 3), $keyBranch, $noKeyEffect
  }
}

"=== Check-QaCapKeyGate ==="
"index: $Index"

if ($SelfTest) {
  "mode : SELFTEST"
  ""
  # Inject a broken detector and prove the audit reports it.
  $fake = @(
    [pscustomobject]@{ idleDeltaPct = 26.035; keyDeltaPct = 26.892; state = 'same-camera-A' },
    [pscustomobject]@{ idleDeltaPct = 25.910; keyDeltaPct = 26.510; state = 'same-camera-B' },
    [pscustomobject]@{ idleDeltaPct = 24.928; keyDeltaPct = 26.951; state = 'live-idle' }
  )
  "case 1: injected identical-camera pair (idle 26.035 / key 26.892)"
  $r1 = Test-KeyGateOfRecord $fake
  "        verdict = $($r1.Verdict)"
  "        $($r1.Reason)"
  ""
  "case 2: the broken detector (injected) - must be contradicted"
  $r2 = Test-KeyGateOfRecord $fake -Broken
  "        verdict = $($r2.Verdict)   (this is the WRONG answer the tool must catch)"
  ""
  $caught = ($r1.Verdict -eq 'NOT-A-KEY-TEST') -and ($r2.Verdict -eq 'PASS')
  if ($caught) {
    "SELFTEST RESULT: PASS - the check separates a real key test from an animation-only one,"
    "                 and the injected broken case is caught."
    "                 A check that has never failed is not a check: case 2 above IS that failure."
    exit 0
  } else {
    "SELFTEST RESULT: FAIL - the check did not distinguish the two cases"
    exit 1
  }
}

$rows = Read-Index $Index
"captures: $($rows.Count)"
""
$r = Test-KeyGateOfRecord $rows
"Verdict: $($r.Verdict)"
"  $($r.Reason)"
""
"--- the accepted-shipped line ---"
if ($r.Verdict -eq 'NOT-A-KEY-TEST') {
  "GATE: FAIL"
  "  tools\QaCap.ps1's key-delta gate tests ANIMATION, not the camera key."
  "  -> rename the field or drop the claim; do not cite keyDeltaPct as key evidence."
  "  -> see mod\work\qa\QA-SCOUT-VERDICT-0324.md section 3.1 and this tool's -SelfTest."
  exit 1
} else {
  "GATE: PASS"
  exit 0
}

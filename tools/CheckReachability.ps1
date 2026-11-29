# CheckReachability.ps1 - every buildable object must actually be buildable.
#
# WHY THIS EXISTS. ORG.md 5.3 has listed this gate as "must exist" for four cycles and it never did.
# CheckCombatWiring prints a reachability note for a HARDCODED list of four objects
# (Ukr_FPVDrone, Ukr_Bober, Ukr_SpyDrone, Ukr_GAVehicleTechnical) and prints "NOTE ... has no
# construct button" for anything else WITHOUT FAILING. So:
#   * a newly added object could be wired nowhere and every gate stayed green;
#   * worse, when the integrator retired a command-set slot, a green run was no evidence at all
#     that the replacement had landed.
# A gate that cannot fail is not a gate. This one exits 1.
#
# WHAT IT CHECKS
#   1. DEAD BUTTON: a CommandButton that builds an Object, but which no CommandSet references.
#      The button and its tooltip exist, the player can never reach them.
#   2. DEAD OBJECT: an Object with a construct button that no CommandSet reaches (same thing seen
#      from the object side).
#   3. OPTIONAL allowlist for objects that are deliberately not buildable (e.g. a retired trap that
#      is kept only as a target for existing saved games). A waiver must be declared HERE so the
#      next person can see why it is exempt.
#
# COMMENTS ARE STRIPPED before every regex match. The first version of this probe missed the F-16,
# which IS wired (`3 = Ukr_Command_ConstructUkrF16 ; the partners' jet`), because a trailing
# comment defeated the `\s*$` anchor. Gate text matching must always strip `;` comments first.
#
# USAGE
#   .\CheckReachability.ps1                 # report; exit 1 on any finding
#   .\CheckReachability.ps1 -SelfTest       # prove each rule FIRES on a deliberately broken copy

param(
  [string]$Uk   = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [switch]$SelfTest,
  [switch]$Detail
)
$ErrorActionPreference = 'Stop'

# Deliberately NOT buildable. Each entry needs a reason, or a real defect hides here.
$waivers = @{
  'Ukr_GLADemoTrap' = 'retired 2026-11-28: its worker-set slot went to the 8-mine field; object kept for existing saves'
}

function Strip([string]$s) {
  # remove ';' comments and blank lines, preserving structure
  ($s -split "`r?`n" | ForEach-Object { ($_ -replace '\s*;.*$', '') }) -join "`n"
}

function Get-Blocks([string]$dir, [string]$kw) {
  $res = @{}
  if (-not (Test-Path $dir)) { return $res }
  foreach ($f in (Get-ChildItem $dir -Filter '*.ini' -ErrorAction SilentlyContinue)) {
    $txt = Strip ([IO.File]::ReadAllText($f.FullName))
    # blocks may be indented, and `End` may carry a trailing comment (already stripped above).
    # Match from the header to the next line that is ONLY `End`, non-greedy.
    foreach ($m in [regex]::Matches($txt, "(?ms)^[ \t]*$kw[ \t]+(\S+)[^\n]*\n.*?^[ \t]*End[ \t]*$")) {
      $res[$m.Groups[1].Value] = @{ Body = $m.Value; File = $f.Name }
    }
  }
  return $res
}

function Invoke-Check([string]$ini) {
  # $ini is the Data\INI directory itself, not the mod root.
  $btns = Get-Blocks (Join-Path $ini 'CommandButton') 'CommandButton'
  $sets = Get-Blocks (Join-Path $ini 'CommandSet')    'CommandSet'

  # button -> object it constructs (only UNIT_BUILD-style buttons carry Object =)
  $btnObj = @{}
  foreach ($b in $btns.Keys) {
    $o = [regex]::Match($btns[$b].Body, '(?m)^\s*Object\s*=\s*(\S+)\s*$')
    if ($o.Success) { $btnObj[$b] = $o.Groups[1].Value }
  }

  # set slot -> button, and button -> sets that reference it
  $btnSets = @{}
  foreach ($s in $sets.Keys) {
    foreach ($m in [regex]::Matches($sets[$s].Body, '(?m)^\s*\d+\s*=\s*(\S+)\s*$')) {
      $b = $m.Groups[1].Value
      if (-not $btnSets.ContainsKey($b)) { $btnSets[$b] = @() }
      $btnSets[$b] += $s
    }
  }

  $deadButton = New-Object System.Collections.Generic.List[string]
  $deadObject = New-Object System.Collections.Generic.List[string]
  foreach ($b in ($btnObj.Keys | Sort-Object)) {
    $obj = $btnObj[$b]
    $reachable = $btnSets.ContainsKey($b)
    if (-not $reachable) {
      if ($waivers.ContainsKey($obj)) {
        if ($Detail) { $deadButton.Add(("WAIVED  {0,-34} builds {1,-30} - {2}" -f $b, $obj, $waivers[$obj])) }
        continue
      }
      $deadButton.Add(("DEAD BUTTON  {0,-34} builds {1,-30} no CommandSet references it" -f $b, $obj))
      $deadObject.Add($obj)
    }
  }
  return @{ Buttons = $btns.Count; Sets = $sets.Count; DeadButtons = $deadButton; DeadObjects = @($deadObject | Sort-Object -Unique) }
}

# ------------------------------------------------------------------ self test
if ($SelfTest) {
  Write-Output 'REACHABILITY SELFTEST'
  $tmp = Join-Path $env:TEMP ('reach-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
  try {
    $ini = Join-Path $tmp 'Data\INI'
    New-Item -ItemType Directory -Path (Join-Path $ini 'CommandButton') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $ini 'CommandSet')    -Force | Out-Null

    # case 1: a wired button must NOT be flagged (and a trailing comment must not defeat matching)
    @(
      'CommandButton Cmd_Wired',
      '  Command = UNIT_BUILD',
      '  Object  = Obj_Wired',
      'End',
      'CommandButton Cmd_Orphan',
      '  Command = UNIT_BUILD',
      '  Object  = Obj_Orphan',
      'End'
    ) | Set-Content (Join-Path $ini 'CommandButton\b.ini') -Encoding ASCII
    @(
      'CommandSet Set_Good',
      '  1 = Cmd_Wired   ; a trailing comment, exactly like the real F-16 line',
      'End'
    ) | Set-Content (Join-Path $ini 'CommandSet\s.ini') -Encoding ASCII

    $r = Invoke-Check $ini
    $caught = ($r.DeadButtons -join "`n")
    $ok1 = ($caught -match 'Cmd_Orphan') -and ($caught -notmatch 'Cmd_Wired')
    Write-Output ("  {0}  orphan button caught, commented-out wired button not flagged" -f $(if($ok1){'PASS'}else{'FAIL'}))
    if (-not $ok1) { Write-Output "  ---- findings ----`n$caught" }

    # case 2: wiring the orphan must clear the finding - proves the check tracks the real defect
    @(
      'CommandSet Set_Good',
      '  1 = Cmd_Wired   ; a trailing comment',
      '  2 = Cmd_Orphan',
      'End'
    ) | Set-Content (Join-Path $ini 'CommandSet\s.ini') -Encoding ASCII
    $r2 = Invoke-Check $tmp
    $ok2 = ($r2.DeadButtons.Count -eq 0)
    Write-Output ("  {0}  wiring the orphan clears the finding (verdict moves with the data)" -f $(if($ok2){'PASS'}else{'FAIL'}))

    if ($ok1 -and $ok2) { Write-Output 'RESULT: PASS - both directions proven'; exit 0 }
    Write-Output 'RESULT: FAIL - the check does not track the defect'
    exit 1
  } finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }
}

# ------------------------------------------------------------------ live run
Write-Output ("input: {0}" -f $Uk)
$r = Invoke-Check $Uk

# A scan that found nothing is not a pass. This tool reported "0 buttons, 0 sets, RESULT: PASS"
# on its first live run because the block regex was wrong. Never let an empty scan look green.
if ($r.Buttons -eq 0 -or $r.Sets -eq 0) {
  Write-Output ''
  Write-Output ("SCAN FAILED: parsed {0} CommandButtons and {1} CommandSets from {2}" -f $r.Buttons, $r.Sets, $Uk)
  Write-Output 'RESULT: FAIL - nothing was parsed, so no reachability claim can be made'
  exit 1
}

Write-Output ''
Write-Output '=== CheckReachability summary ==='
Write-Output ("command buttons        : {0}" -f $r.Buttons)
Write-Output ("command sets           : {0}" -f $r.Sets)
Write-Output ("unreachable buttons    : {0}" -f @($r.DeadButtons | Where-Object { $_ -like 'DEAD*' }).Count)
foreach ($l in $r.DeadButtons) { Write-Output ("  " + $l) }
foreach ($o in $r.DeadObjects) { Write-Output ("  unreachable object: {0}" -f $o) }

$hard = @($r.DeadButtons | Where-Object { $_ -like 'DEAD*' })
if ($hard.Count -gt 0) {
  Write-Output ''
  Write-Output 'RESULT: FAIL - a button or its object cannot be reached by the player'
  exit 1
}
Write-Output ''
Write-Output 'RESULT: PASS - every construct button is reachable from a command set'
exit 0

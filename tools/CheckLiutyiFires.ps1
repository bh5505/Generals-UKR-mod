# CheckLiutyiFires.ps1 - can an object that carries SpectreGunshipUpdate ever fire its howitzer?
#
# WHY THIS GATE EXISTS
#   On 2026-11-29 the Liutyi orbit was claimed fixed by adding ONE line to
#   Data\INI\Object\Ukr-065_Ukr_Liutyi.ini:
#       GattlingTemplateName = SpectreGunshipGattlingCannon
#   The reasoning was sound as far as it went (the only increment of
#   m_okToFireHowitzerCounter sits inside `if (gattling && ...)`,
#   SpectreGunshipUpdate.cpp:623 -> :639), but it is INCOMPLETE. The engine needs
#   three separate things and the working tree has only one of them.
#
#   Engine facts this gate encodes (TheSuperHackers / GeneralsGameCode source):
#
#   L1  GattlingTemplateName must be SET.
#       :237  const ThingTemplate *gattlingTemplate =
#                TheThingFactory->findTemplate( data->m_gattlingTemplateName );
#       :243  if ( gattlingTemplate ) { :245 newObject(...); :248 m_gattlingID = ... }
#       No name -> no gunner object -> m_gattlingID stays INVALID_ID.
#
#   L2  The HOST OBJECT must have a Contain module.
#       :232  ContainModuleInterface *shipContain = gunShip->getContain();
#       :233  if ( shipContain ) {   <-- the ENTIRE gunner spawn is inside this
#       Object.cpp:193  m_contain(nullptr)            // no module -> nullptr
#       Object.cpp:427  m_contain = contain;          // only a *Contain module sets it
#       So an object with L1 but no Contain module spawns NOTHING and is just as
#       silent as before. Retail's SpectreGunship has:
#           Behavior = HelixContain ModuleTag_09   (AmericaAir.ini, INIZH.big)
#       and AllowInsideKindOf = PORTABLE_STRUCTURE, which matches the gunner's
#       KindOf = PRELOAD PORTABLE_STRUCTURE CAN_ATTACK ...
#
#   L3  GattlingStrafeFXParticleSystem must be SET when built with
#       RETAIL_COMPATIBLE_CRC (BaseDefines.h:22 -> (1), the source default and the
#       Community Patch's stated purpose):
#       :620  const ParticleSystemTemplate *tmp = data->m_gattlingStrafeFXParticleSystem;
#       :621  if (tmp && gattling && gattling->testStatus(OBJECT_STATUS_IS_FIRING_WEAPON))
#       The counter increment at :639 is inside that test, so with an empty
#       particle-system field the howitzer is gated off a second time.
#       Retail sets: GattlingStrafeFXParticleSystem = SpectreGattlingArmsSmoke
#
#   MEASURED (see mod\work\qa\QA-LIUTYI-FIRES.md):
#     working tree  : L1 yes, L2 NO, L3 NO   -> CANNOT FIRE
#     deployed pack : L1 NO (comment only), L2 NO, L3 NO -> CANNOT FIRE
#
# THE BUG THIS GATE WAS BORN FROM (and must never repeat)
#   A probe matched the string "GattlingTemplateName" inside a COMMENT -
#       ; GattlingTemplateName deliberately OMITTED: no gunner object required
#   - and would have reported "field present". This gate STRIPS COMMENTS FIRST, and
#   its -SelfTest injects exactly that comment-only case. A check that has never
#   failed is not a check: run -SelfTest before trusting any verdict here.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckLiutyiFires.ps1 -SelfTest
#   powershell ... -File tools\CheckLiutyiFires.ps1                       # working tree, all objects
#   powershell ... -File tools\CheckLiutyiFires.ps1 -Big <path.big> -Want 'Data\INI\Object\...'
#
# EXIT  0 = every SpectreGunshipUpdate object can fire (or none present)
#       1 = at least one cannot fire
#       2 = environment / argument error
#       8 = self-test failure
param(
  [string]$File,
  [string]$Big,
  [string]$Want = 'Data\INI\Object\Ukr-065_Ukr_Liutyi.ini',
  [string]$ObjectDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object',
  [string]$RetailBig = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\INIZH.big',
  [switch]$SelfTest,
  [switch]$Quiet
)
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------- helpers
function BE32([byte[]]$a, [int]$i) {
  return ([uint32](([uint32]$a[$i] -shl 24) -bor ([uint32]$a[$i+1] -shl 16) -bor ([uint32]$a[$i+2] -shl 8) -bor [uint32]$a[$i+3]))
}

# Read ONE named entry out of a BIGF archive. Never byte-grep a .big: BigPack packs
# *.bak* too, so a grep can match a stale backup (documented project trap).
function Get-BigEntryText([string]$bigPath, [string]$entry) {
  $b = [System.IO.File]::ReadAllBytes($bigPath)
  if ([System.Text.Encoding]::ASCII.GetString($b, 0, 4) -ne 'BIGF') { throw "not a BIGF archive: $bigPath" }
  $n = [int](BE32 $b 8)
  $i = 16
  $hit = $null
  for ($k = 0; $k -lt $n; $k++) {
    $off = [int](BE32 $b $i); $sz = [int](BE32 $b ($i + 4)); $i += 8
    $j = $i; while ($b[$j] -ne 0) { $j++ }
    $nm = [System.Text.Encoding]::ASCII.GetString($b, $i, $j - $i); $i = $j + 1
    if ($nm -eq $entry) { $hit = @($off, $sz); break }
  }
  if ($null -eq $hit) { return $null }
  return [System.Text.Encoding]::ASCII.GetString($b, $hit[0], $hit[1])
}

# Strip ; and // comments BEFORE any field test. This is the whole point of the gate:
# a field that exists only inside a comment does not exist.
function Strip-IniComments([string]$text) {
  $out = New-Object System.Collections.Generic.List[string]
  foreach ($l in ($text -split "`r?`n")) {
    $c = $l
    $p = $c.IndexOf(';'); if ($p -ge 0) { $c = $c.Substring(0, $p) }
    $p = $c.IndexOf('//'); if ($p -ge 0) { $c = $c.Substring(0, $p) }
    $out.Add($c)
  }
  return $out.ToArray()
}

# Audit every `Behavior = SpectreGunshipUpdate` block in a piece of INI text.
function Audit-IniText([string]$rawText, [string]$label) {
  $lines = @(Strip-IniComments $rawText)
  $results = New-Object System.Collections.Generic.List[object]
  for ($h = 0; $h -lt $lines.Count; $h++) {
    if ($lines[$h] -notmatch '^\s*Behavior\s*=\s*SpectreGunshipUpdate\b') { continue }

    # --- the block body. Its only legal nested blocks are the two RadiusDecal
    #     templates (SpectreGunshipUpdate's field parse table:118-119).
    $depth = 1; $end = -1
    for ($i = $h + 1; $i -lt $lines.Count; $i++) {
      if ($lines[$i] -match '^\s*End\b') { $depth--; if ($depth -eq 0) { $end = $i; break }; continue }
      if ($lines[$i] -match '^\s*(AttackAreaDecal|TargetingReticleDecal)\s*$') { $depth++ }
    }
    $body = ''
    if ($end -gt $h) { $body = ($lines[($h + 1)..($end - 1)] -join "`n") }

    # --- enclosing object (L2 is a property of the host, not of the block)
    $objName = ''; $objStart = -1
    for ($i = $h; $i -ge 0; $i--) {
      if ($lines[$i] -match '^Object\s+(\S+)') { $objName = $Matches[1]; $objStart = $i; break }
    }
    $objEnd = $lines.Count - 1
    if ($objStart -ge 0) {
      for ($i = $objStart + 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^End\s*$') { $objEnd = $i; break }
      }
    }
    $objBody = ''
    if ($objStart -ge 0) { $objBody = ($lines[$objStart..$objEnd] -join "`n") }

    $hasGattling = [bool]($body    -match '(?m)^\s*GattlingTemplateName\s*=\s*\S')
    $hasContain  = [bool]($objBody -match '(?im)^\s*Behavior\s*=\s*\w*Contain\b')
    $hasFx       = [bool]($body    -match '(?m)^\s*GattlingStrafeFXParticleSystem\s*=\s*\S')

    $missing = @()
    if (-not $hasGattling) { $missing += 'L1 GattlingTemplateName (no gunner spawned)' }
    if (-not $hasContain)  { $missing += 'L2 no Contain module (gunner spawn block skipped entirely)' }
    if (-not $hasFx)       { $missing += 'L3 GattlingStrafeFXParticleSystem (retail-CRC build gates the counter)' }

    $results.Add([pscustomobject]@{
      Label   = $label
      Object  = $objName
      Line    = $h + 1
      HasL1   = $hasGattling
      HasL2   = $hasContain
      HasL3   = $hasFx
      CanFire = ($hasGattling -and $hasContain -and $hasFx)
      Missing = $missing
    })
  }
  return $results.ToArray()
}

function Show-Results($res) {
  if ($res.Count -eq 0) { return }
  foreach ($r in $res) {
    $v = if ($r.CanFire) { 'FIRE-CAPABLE' } else { 'CANNOT-FIRE' }
    Write-Host ("  [{0}] {1} `{2}` (line {3})  L1={4} L2={5} L3={6}" -f `
      $v, $r.Label, $r.Object, $r.Line, $r.HasL1, $r.HasL2, $r.HasL3)
    foreach ($m in $r.Missing) { Write-Host ("      missing {0}" -f $m) }
  }
}

# ---------------------------------------------------------------- self-test
if ($SelfTest) {
  Write-Host 'SELFTEST: proving this check actually fires on known-bad input'
  $fail = 0
  $cases = 0

  # CASE 1 - the exact shape that shipped and fooled a string-match probe.
  $fx1 = @'
Object Ukr_Liutyi
  Behavior = SpectreGunshipUpdate ModuleTag_10
    SpecialPowerTemplate      = Ukr_SpecialPowerLiutyi
    HowitzerWeaponTemplate    = Ukr_LiutyiStrikeWarhead
    ; GattlingTemplateName deliberately OMITTED: no gunner object required
    RandomOffsetForHowitzer   = 20
  End
End
'@
  $cases++
  $r = @(Audit-IniText $fx1 'self-test:comment-only')
  if ($r.Count -ne 1) { Write-Host '  FAIL case1: block not found'; $fail++ }
  elseif ($r[0].HasL1) { Write-Host '  FAIL case1: comment-only GattlingTemplateName treated as PRESENT'; $fail++ }
  elseif ($r[0].CanFire) { Write-Host '  FAIL case1: comment-only block reported fire-capable'; $fail++ }
  else { Write-Host '  PASS case1: comment-only GattlingTemplateName correctly rejected' }

  # CASE 2 - field present, but no Contain module on the host (the working tree today).
  $fx2 = @'
Object Ukr_Liutyi
  Behavior = SpectreGunshipUpdate ModuleTag_10
    GattlingTemplateName      = SpectreGunshipGattlingCannon
    GattlingStrafeFXParticleSystem = SpectreGattlingArmsSmoke
  End
End
'@
  $cases++
  $r = @(Audit-IniText $fx2 'self-test:no-contain')
  if ($r.Count -ne 1) { Write-Host '  FAIL case2: block not found'; $fail++ }
  elseif ($r[0].HasL2) { Write-Host '  FAIL case2: missing Contain module not detected'; $fail++ }
  elseif ($r[0].CanFire) { Write-Host '  FAIL case2: gattling name alone reported fire-capable'; $fail++ }
  else { Write-Host '  PASS case2: missing Contain module detected' }

  # CASE 3 - L1 + L2 present, particle system absent -> retail-CRC gate holds fire.
  $fx3 = @'
Object Ukr_Liutyi
  Behavior = HelixContain ModuleTag_09
    Slots                   = 1
    AllowInsideKindOf       = PORTABLE_STRUCTURE
    PassengersAllowedToFire = Yes
  End
  Behavior = SpectreGunshipUpdate ModuleTag_10
    GattlingTemplateName      = SpectreGunshipGattlingCannon
  End
End
'@
  $cases++
  $r = @(Audit-IniText $fx3 'self-test:no-fx')
  if ($r.Count -ne 1) { Write-Host '  FAIL case3: block not found'; $fail++ }
  elseif ($r[0].HasL3) { Write-Host '  FAIL case3: absent particle system not detected'; $fail++ }
  elseif ($r[0].CanFire) { Write-Host '  FAIL case3: report fire-capable without the particle system'; $fail++ }
  else { Write-Host '  PASS case3: absent GattlingStrafeFXParticleSystem detected' }

  # CASE 4 - all three present -> must NOT be reported as broken (false-positive guard).
  $fx4 = @'
Object Ukr_Liutyi
  Behavior = HelixContain ModuleTag_09
    Slots                   = 1
    AllowInsideKindOf       = PORTABLE_STRUCTURE
    PassengersAllowedToFire = Yes
  End
  Behavior = SpectreGunshipUpdate ModuleTag_10
    GattlingTemplateName           = SpectreGunshipGattlingCannon
    GattlingStrafeFXParticleSystem = SpectreGattlingArmsSmoke
    HowitzerWeaponTemplate         = Ukr_LiutyiStrikeWarhead
  End
  Behavior = FlammableUpdate ModuleTag_21
    AflameDuration = 5000
  End
End
'@
  $cases++
  $r = @(Audit-IniText $fx4 'self-test:complete')
  if ($r.Count -ne 1) { Write-Host '  FAIL case4: block not found'; $fail++ }
  elseif (-not $r[0].CanFire) { Write-Host '  FAIL case4: complete block rejected (false positive)'; $fail++ }
  else { Write-Host '  PASS case4: complete block accepted' }

  # CASE 5 - the real retail control. A rule that fires on retail is a wrong rule.
  $cases++
  if (Test-Path $RetailBig) {
    $rt = Get-BigEntryText $RetailBig 'Data\INI\Object\AmericaAir.ini'
    if ($null -eq $rt) { Write-Host '  SKIP case5: AmericaAir.ini not in INIZH.big'; }
    else {
      $r = @(Audit-IniText $rt 'retail:AmericaAir.ini')
      $bad = @($r | Where-Object { -not $_.CanFire })
      if ($r.Count -lt 1) { Write-Host '  FAIL case5: no SpectreGunshipUpdate found in retail AmericaAir.ini'; $fail++ }
      elseif ($bad.Count -gt 0) {
        Write-Host '  FAIL case5: FALSE POSITIVE on the retail tree:'
        foreach ($b in $bad) { Write-Host ("      {0} line {1} missing {2}" -f $b.Object, $b.Line, ($b.Missing -join '; ')) }
        $fail++
      } else { Write-Host ("  PASS case5: retail SpectreGunship accepted ({0} block(s), no false positive)" -f $r.Count) }
    }
  } else { Write-Host '  SKIP case5: retail INIZH.big not found' }

  Write-Host ("SELFTEST: {0} case(s), {1} failure(s)" -f $cases, $fail)
  if ($fail -gt 0) { Write-Host 'RESULT: SELFTEST FAILED - do not trust this gate'; exit 8 }
  Write-Host 'RESULT: SELFTEST PASSED'
  exit 0
}

# ---------------------------------------------------------------- real audit
$targets = @()
if ($Big) {
  if (-not (Test-Path $Big)) { Write-Host "ERROR: no such archive: $Big"; exit 2 }
  $t = Get-BigEntryText $Big $Want
  if ($null -eq $t) { Write-Host "ERROR: entry not found in archive: $Want"; exit 2 }
  $targets += [pscustomobject]@{ Label = (Split-Path $Big -Leaf) + '!' + $Want; Text = $t }
}
elseif ($File) {
  if (-not (Test-Path $File)) { Write-Host "ERROR: no such file: $File"; exit 2 }
  $targets += [pscustomobject]@{ Label = (Split-Path $File -Leaf); Text = [IO.File]::ReadAllText($File) }
}
else {
  if (-not (Test-Path $ObjectDir)) { Write-Host "ERROR: no such directory: $ObjectDir"; exit 2 }
  foreach ($f in (Get-ChildItem $ObjectDir -Filter *.ini | Sort-Object Name)) {
    $targets += [pscustomobject]@{ Label = $f.Name; Text = [IO.File]::ReadAllText($f.FullName) }
  }
}

$all = New-Object System.Collections.Generic.List[object]
foreach ($t in $targets) {
  foreach ($r in @(Audit-IniText $t.Text $t.Label)) { $all.Add($r) }
}

Write-Host 'SPECTREGUNSHIPUPDATE AUDIT (comments stripped before every field test)'
if ($all.Count -eq 0) { Write-Host 'RESULT: PASS (no SpectreGunshipUpdate objects in scope)'; exit 0 }

$ok = @($all | Where-Object { $_.CanFire })
$bad = @($all | Where-Object { -not $_.CanFire })
if (-not $Quiet) { Show-Results $all }
Write-Host ''
Write-Host ("SUMMARY: {0} object(s), {1} fire-capable, {2} cannot fire" -f $all.Count, $ok.Count, $bad.Count)
if ($bad.Count -gt 0) {
  Write-Host 'RESULT: FAIL - the howitzer fire path is unreachable for the object(s) above'
  exit 1
}
Write-Host 'RESULT: PASS'
exit 0

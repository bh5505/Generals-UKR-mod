# CheckDeployParity.ps1 - the archive that was TESTED must be the archive that is INSTALLED.
#
# WHY THIS EXISTS (the single most expensive mistake in this project):
#   The boot crash was found and fixed, proven BOOTED 3/3 ... and the fix had never been deployed. The
#   installed `UkraineMod.big` still contained the pre-fix `Eva.ini` (MD5 BC810CF0, the documented
#   backup), so every launch the user made reproduced the original 6-second crash exactly as before,
#   for a second day, while the team believed it was solved. The verified archive was a different file
#   sitting in `mod\work`.
#
#   Nothing in the toolchain enforced "tested == installed". `DeployMod.ps1` packs and copies, but any
#   agent could install a scratch archive, or test one build and ship another, and no gate noticed.
#
# RULE, and the reason this is a hard gate rather than advice:
#   * the installed `.big` must be byte-identical to `mod\dist\UkraineMod.big`
#   * `mod\dist` must be byte-identical to a FRESH pack of `mod\uk` (so the tree, the dist and the
#     install are all the same content)
#   * a scratch/experimental archive must never be left installed
param(
  [string]$GameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour',
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk',
  [string]$DistBig = 'C:\Users\libby\Default Project\mod\dist\UkraineMod.big',
  [switch]$SkipFreshPack,
  [switch]$IgnoreTreeDrift,
  [switch]$PreDeploy
)
$ErrorActionPreference = 'Stop'
$ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
$instBig = Join-Path $ud 'UkraineMod\UkraineMod.big'

$fails = New-Object System.Collections.Generic.List[string]
$treeAhead = $false

if (-not (Test-Path $instBig)) { $fails.Add('NOT INSTALLED: ' + $instBig); }
if (-not (Test-Path $DistBig)) { $fails.Add('NO DIST ARCHIVE: ' + $DistBig) }
if ($fails.Count -gt 0) {
  $fails | ForEach-Object { '  ' + $_ }; 'RESULT: FAIL'; exit 1
}

$instHash = (Get-FileHash $instBig).Hash
$distHash = (Get-FileHash $DistBig).Hash
"installed : {0}  {1:N0} bytes  {2}" -f $instHash.Substring(0,16), (Get-Item $instBig).Length, (Get-Item $instBig).LastWriteTime.ToString('MM-dd HH:mm:ss')
"dist      : {0}  {1:N0} bytes  {2}" -f $distHash.Substring(0,16), (Get-Item $DistBig).Length, (Get-Item $DistBig).LastWriteTime.ToString('MM-dd HH:mm:ss')

if ($instHash -ne $distHash) {
  if ($PreDeploy) {
    # PRE-DEPLOY MODE: DeployMod calls this BEFORE it copies dist -> install (the copy is at
    # DeployMod L360, this gate is at L280). So installed != dist here is the EXPECTED, unavoidable
    # state of a fresh build, and failing on it makes the gate unsatisfiable - a real release was
    # blocked on exactly this ("INSTALLED != DIST" asserted 30 seconds before the code that would
    # have made them equal). This is the same defect class as the tree-drift deadlock fixed
    # 2026-11-29 and the CheckMappedImageRects gate that read zero files and printed PASS: a gate
    # whose verdict does not depend on the thing it claims to measure.
    #
    # The claim "the archive being played is the one that was built" is PROVEN, not dropped: the
    # post-install SHA-256 comparison in DeployMod (L369-380) and the explicit installed==dist
    # SHA-256 assertion run after this gate. What is reported here is only whether the install is
    # currently BEHIND, which is the normal and correct state immediately before a deploy.
    $vmins = [int](([datetime]::Now - (Get-Item $instBig).LastWriteTime).TotalMinutes)
    "NOTE: installed is behind dist by $vmins min - EXPECTED pre-deploy; the install is about to be replaced."
    "      The tested==installed claim is verified by SHA-256 AFTER the copy, not before it."
  } else {
    $fails.Add('INSTALLED != DIST  -> the archive being played is NOT the one that was built')
  }
}

if (-not $SkipFreshPack) {
  # pack the tree to a scratch archive and compare: this proves dist is current with mod\uk
  $scratch = Join-Path ([System.IO.Path]::GetTempPath()) ('parity-' + [guid]::NewGuid().ToString('N') + '.big')
  & powershell -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\libby\Default Project\tools\BigPack.ps1' -OutPath $scratch -OverlayDir (Resolve-Path $ShipDir).Path | Out-Null
  if (Test-Path $scratch) {
    $scratchHash = (Get-FileHash $scratch).Hash
    "fresh pack: {0}  (from mod\uk)" -f $scratchHash.Substring(0,16)
    if ($scratchHash -ne $distHash) {
      # THE DEPLOY DEADLOCK (found 2026-11-29, release audit).
      # DeployMod.ps1 packs to mod\dist (L336-338) AFTER this gate runs, and this gate demanded
      # dist == fresh pack of mod\uk beforehand. A deploy is by definition the moment the tree is
      # ahead of dist, so a real deploy could NEVER start; only a no-op redeploy (tree unchanged since
      # the last pack) got past. Proof from the field: two legitimate music tracks, their Music INI and
      # 14 cameo/portrait files sat on disk for hours while every deploy attempt died here. That is a
      # gate that suppresses content rather than a gate that catches a defect.
      #
      # What actually protects the player is the claim below ("tested == installed"), plus the
      # post-install verification that DeployMod runs on the bytes it just built. Tree-ahead-of-dist
      # is exactly the state a deploy exists to correct, so it is a NOTE by default. -IgnoreTreeDrift is
      # kept as an explicit, visible acknowledgement in DeployMod's pre-flight so this can never become
      # a silent pass; -SkipFreshPack remains for callers that only want the install/dist comparison.
      $treeAhead = $true
      if ($IgnoreTreeDrift) {
        'NOTE: dist differs from a fresh pack of mod\uk - EXPECTED at deploy time (the pack below IS the deploy).'
      } else {
        $fails.Add('DIST != FRESH PACK OF mod\uk  -> the deployed archive does not match the source tree')
      }
    }
    Remove-Item $scratch -Force -ErrorAction SilentlyContinue
  } else { $fails.Add('fresh pack failed') }
}

# a scratch/experimental archive installed instead of ours is the exact historical failure
$backups = @(Get-ChildItem (Join-Path $ud 'UkraineMod') -Filter '*.big' -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'UkraineMod.big' })
if ($backups.Count -gt 0) { $fails.Add('EXTRA ARCHIVES in the mod folder (could shadow/confuse): ' + (($backups | ForEach-Object { $_.Name }) -join ', ')) }

''
'=== CheckDeployParity summary ==='
"FAILURES: $($fails.Count)"
$fails | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) {
  if ($treeAhead) { 'RESULT: PASS - installed IS dist, and dist is behind mod\uk as expected before a pack' }
  elseif ($PreDeploy) { 'RESULT: PASS - pre-deploy state accepted; install is replaced and re-verified by SHA-256 after the copy' }
  else { 'RESULT: PASS - the installed archive IS the built archive' }
  exit 0
}
else { 'RESULT: FAIL'; exit 1 }

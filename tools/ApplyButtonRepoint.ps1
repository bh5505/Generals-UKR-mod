# ApplyButtonRepoint.ps1 - point every Ukrainian command button at Ukrainian art.
#
# WHY: `setControlCommand` renders ButtonImage and a tooltip. It NEVER renders the TextLabel in the
# button itself - so a power with a perfect Ukrainian name still LOOKS GLA if the icon is GLA. The
# text pass is finished and correct; the remaining "feels GLA" is entirely art, and it lives in one
# field. The UI agent authored every icon but deliberately did not edit the live INI.
#
# Source of truth: mod\work\ui\BUTTON-REPOINT.md, which has two complementary tables:
#   A. keyed by COMMAND BUTTON (five buttons share SAScout but want five different icons)
#   B. a plain ButtonImage RENAME map for everything A does not cover
#
# Every target is verified to exist as a MappedImage before anything is written.
param(
  [string]$BtnDir  = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton',
  [string]$MapDir  = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages',
  [string]$Manifest = 'C:\Users\libby\Default Project\mod\work\ui\BUTTON-REPOINT.md',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'

$defined = @{}
foreach ($m in (Select-String -Path (Join-Path $MapDir '*.INI') -Pattern '^\s*MappedImage\s+(\S+)')) { $defined[$m.Matches[0].Groups[1].Value] = $true }

$byButton = @{}
$renames  = @{}
$bad = @()
foreach ($line in (Get-Content $Manifest)) {
  if ($line -match '^\| `([A-Za-z0-9_]+)` \| `[^`]+` \| `([A-Za-z0-9_]+)` \|') {
    $byButton[$matches[1]] = $matches[2]
    if (-not $defined.ContainsKey($matches[2])) { $bad += $matches[2] }
  }
  elseif ($line -match '^\| `([A-Za-z0-9_]+)` \| `(Ukr[A-Za-z0-9_]+)` \|') {
    $renames[$matches[1]] = $matches[2]
    if (-not $defined.ContainsKey($matches[2])) { $bad += $matches[2] }
  }
}
"table A (per-button): $($byButton.Count)   table B (rename): $($renames.Count)"
if ($bad.Count -gt 0) { "ABORT: these targets do not exist as MappedImages: $(($bad | Sort-Object -Unique) -join ', ')"; exit 1 }
'every target verified to exist'

$totalA = 0; $totalB = 0
foreach ($f in (Get-ChildItem $BtnDir -Filter '*.ini')) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $cur = $null
  $changed = $false
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s*CommandButton\s+(\S+)') { $cur = $matches[1]; continue }
    if ($lines[$i] -match '^(\s*ButtonImage\s*=\s*)(\S+)(.*)$') {
      $pre = $matches[1]; $val = $matches[2]; $post = $matches[3]
      # ---- table A first: keyed on the button, beats a blanket rename ----
      if ($cur -and $byButton.ContainsKey($cur)) {
        if ($val -ne $byButton[$cur]) { $lines[$i] = $pre + $byButton[$cur] + '   ; per-button (BUTTON-REPOINT A)'; $totalA++ }
        continue
      }
      # ---- table B: rename, keeping any trailing comment ----
      if ($renames.ContainsKey($val)) {
        $lines[$i] = $pre + $renames[$val] + $post
        $totalB++
      }
    }
  }
  if ($changed) { }
  if ($Apply) {
    $bytes = [System.IO.File]::WriteAllLines($f.FullName, $lines)
  }
  if (-not $Apply) { }
}

"repointed per-button: $totalA   renamed: $totalB"
if ($Apply) { 'APPLIED'; } else { 'DRY RUN - re-run with -Apply' }

# ---- verify: how many ButtonImage values are still base-game art? ----
$still = @{}
foreach ($f in (Get-ChildItem $BtnDir -Filter '*.ini')) {
  foreach ($m in (Select-String -Path $f.FullName -Pattern '^\s*ButtonImage\s*=\s*(\S+)')) {
    $v = $m.Matches[0].Groups[1].Value
    if (-not $still.ContainsKey($v)) { $still[$v] = 0 }
    $still[$v]++
  }
}
$ours = @($still.Keys | Where-Object { $defined.ContainsKey($_) })
$base = @($still.Keys | Where-Object { -not $defined.ContainsKey($_) })
"distinct ButtonImage values now: $($still.Count)  (ours: $($ours.Count), base-game: $($base.Count))"
if ($base.Count -gt 0) { 'still base-game: ' + (($base | Sort-Object) -join ', ') }

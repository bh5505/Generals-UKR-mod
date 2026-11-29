# ValidateCommandSets.ps1 - every button named by a CommandSet must exist.
#
# WHY: ControlBar.cpp:814-822 throws INI_INVALID_DATA on an unknown command name, and that fails the
# WHOLE MOD load - a single typo bricks the faction. Also verifies that the powers sets the templates
# name actually exist and are non-empty (ControlBar.cpp:189-195: an empty/missing set renders the
# panel BLANK).
param(
  [string]$ObjIni   = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [string]$BtnFiles = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton',
  [string]$CsFile   = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini',
  [string]$TplFile  = 'C:\Users\libby\Default Project\mod\uk\Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini',
  [string]$BaseIni  = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI'
)
$ErrorActionPreference = 'Stop'

# ---- every button we define ----
$defined = @{}
foreach ($f in (Get-ChildItem $BtnFiles -Filter '*.ini')) {
  foreach ($m in (Select-String -Path $f.FullName -Pattern '^\s*CommandButton\s+(\S+)')) {
    $defined[$m.Matches[0].Groups[1].Value.ToUpper()] = 'ours'
  }
}
# ---- base-game buttons are resolved by the engine from base INI; collect their names too ----
$baseBtnCount = 0
if (Test-Path $BaseIni) {
  foreach ($f in (Get-ChildItem $BaseIni -Recurse -Filter '*.ini')) {
    foreach ($m in (Select-String -Path $f.FullName -Pattern '^\s*CommandButton\s+(\S+)')) {
      $n = $m.Matches[0].Groups[1].Value.ToUpper()
      if (-not $defined.ContainsKey($n)) { $defined[$n] = 'base' }
      $baseBtnCount++
    }
  }
}
"buttons known (ours + base): $($defined.Count)"

# ---- command sets we define ----
$sets = @{}
foreach ($m in (Select-String -Path $CsFile -Pattern '^\s*CommandSet\s+(\S+)')) {
  $sets[$m.Matches[0].Groups[1].Value.ToUpper()] = $true
}
if (Test-Path $BaseIni) {
  foreach ($f in (Get-ChildItem $BaseIni -Recurse -Filter '*.ini')) {
    foreach ($m in (Select-String -Path $f.FullName -Pattern '^\s*CommandSet\s+(\S+)')) {
      $sets[$m.Matches[0].Groups[1].Value.ToUpper()] = $true
    }
  }
}

# ---- walk every CommandSet slot ----
$fails = New-Object System.Collections.Generic.List[string]
$cur = $null
$slots = 0
foreach ($line in (Get-Content $CsFile)) {
  if ($line -match '^\s*CommandSet\s+(\S+)') { $cur = $matches[1]; continue }
  if ($cur -and $line -match '^\s*\d+\s*=\s*(\S+)') {
    $b = $matches[1]
    $slots++
    if ($b -eq 'None' -or $b -eq 'Command_None') { continue }
    if (-not $defined.ContainsKey($b.ToUpper())) {
      $fails.Add(('UNKNOWN BUTTON   {0}  slot -> {1}' -f $cur, $b))
    }
    continue
  }
  if ($line -match '^\s*(END|End)\s*$') { $cur = $null }
}
"command-set slots walked: $slots"

# ---- the powers sets named by templates must exist and be non-empty ----
$tplFails = 0
foreach ($m in (Select-String -Path $TplFile -Pattern 'PurchaseScienceCommandSetRank\d+\s*=\s*(\S+)')) {
  $s = $m.Matches[0].Groups[1].Value
  if (-not $sets.ContainsKey($s.ToUpper())) {
    $fails.Add(('MISSING POWERS SET {0} (panel will render blank)' -f $s)); $tplFails++
    continue
  }
  # non-empty: does our file or base define at least one slot for it?
  $hasSlot = $false
  $inSet = $false
  foreach ($line in (Get-Content $CsFile)) {
    if ($line -match ('^\s*CommandSet\s+' + [regex]::Escape($s) + '\s*$')) { $inSet = $true; continue }
    if ($inSet -and $line -match '^\s*\d+\s*=\s*\S+') { $hasSlot = $true; break }
    if ($inSet -and $line -match '^\s*(END|End)\s*$') { break }
  }
  if (-not $hasSlot) {
    # may be defined in base
    $inBase = $false
    if (Test-Path $BaseIni) {
      foreach ($f in (Get-ChildItem $BaseIni -Recurse -Filter '*.ini')) {
        foreach ($line in (Get-Content $f.FullName)) {
          if ($line -match ('^\s*CommandSet\s+' + [regex]::Escape($s) + '\s*$')) { $inBase = $true; $hasSlot = $true; break }
        }
        if ($hasSlot) { break }
      }
    }
    if (-not $hasSlot) { $fails.Add(('EMPTY POWERS SET  {0}' -f $s)); $tplFails++ }
  }
}

''
'=== ValidateCommandSets summary ==='
"command sets defined        : $($sets.Count)"
"FAILURES                    : $($fails.Count)"
$fails | Sort-Object -Unique | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }

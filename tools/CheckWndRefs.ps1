# CheckWndRefs.ps1 - every .wnd we ship must have all its IMAGE: references resolvable,
# and internal window-name prefixes must match the file's own name.
#
# WHY: nothing else gates WND files. CheckUiRefs scans INIs only; the shortcut-bar clone
# (Window\GenPowersShortcutBarUkr.wnd, v2.7) introduced a whole new file class that no gate
# read. A dangling IMAGE: name draws the engine's "no image" fallback silently; a name
# prefix that does not match SpecialPowerShortcutWinName makes ControlBar.cpp:3280-3294
# look up `<layoutName>:ButtonCommand%d` and get nullptr - the bar renders empty, no error.
#
# Engine facts:
#   WindowManager::winCreateLayout reads Window\<name>.wnd from the archive mount list.
#   ControlBar.cpp:3279-3294 builds lookup names as <SpecialPowerShortcutWinName>:
#     :GenPowersShortcutBarParent / :ButtonCommand%d / :ButtonParent%d.
#   WND format: WINDOW blocks with NAME = "<file>:<window>"; images via IMAGE: <Name>, lines.
param(
  [string]$WndDir = 'C:\Users\libby\Default Project\mod\uk\Window',
  [string]$OurImages = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$RetailImagesDir = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\MappedImages'
)
$ErrorActionPreference = 'Stop'

# 1. collect every defined MappedImage name (ours + retail)
$defined = @{}
foreach ($m in (Select-String -Path $OurImages -Pattern '^\s*MappedImage\s+(\S+)')) { $defined[$m.Matches[0].Groups[1].Value] = $true }
if (Test-Path $RetailImagesDir) {
  foreach ($m in (Get-ChildItem $RetailImagesDir -Recurse -Filter '*.INI' | Select-String -Pattern '^\s*MappedImage\s+(\S+)')) { $defined[$m.Matches[0].Groups[1].Value] = $true }
}
"mapped images defined: $($defined.Count)  (overlay + retail)"

$fails = New-Object System.Collections.Generic.List[string]
$wnds = @(Get-ChildItem $WndDir -Filter '*.wnd' -ErrorAction SilentlyContinue)
if ($wnds.Count -eq 0) { 'no .wnd files shipped - nothing to check'; 'RESULT: PASS'; exit 0 }

foreach ($w in $wnds) {
  $base = $w.BaseName
  $t = [System.IO.File]::ReadAllText($w.FullName)

  # 2. every non-NoImage IMAGE: reference must be defined
  $refs = @(Select-String -Path $w.FullName -Pattern 'IMAGE:\s*(\S+)\s*,')
  $bad = @()
  foreach ($r in $refs) {
    $n = $r.Matches[0].Groups[1].Value
    if ($n -eq 'NoImage') { continue }
    if (-not $defined.ContainsKey($n)) { $bad += $n }
  }
  if ($bad.Count -gt 0) { $fails.Add(('{0}: {1} undefined IMAGE refs: {2}' -f $w.Name, $bad.Count, (($bad | Sort-Object -Unique) -join ', '))) }

  # 3. internal NAME prefixes must match the file name (engine lookup rule)
  $wrong = @(Select-String -Path $w.FullName -Pattern 'NAME\s*=\s*"([^":]+):' | Where-Object { $_.Matches[0].Groups[1].Value -ne ($base + '.wnd') })
  if ($wrong.Count -gt 0) {
    $fails.Add(('{0}: {1} NAME prefixes do not match the file name (must be {2}:...): e.g. {3}' -f $w.Name, $wrong.Count, $base, $wrong[0].Matches[0].Groups[1].Value))
  }

  # 4. WINDOW/END balance (parser is strict; a torn clone boots nothing)
  $nw = @(Select-String -Path $w.FullName -Pattern '^\s*WINDOW\s*$').Count
  $ne = @(Select-String -Path $w.FullName -Pattern '^\s*END\s*;?\s*$').Count
  if ($nw -ne $ne) { $fails.Add(('{0}: WINDOW({1}) != END({2}) - unbalanced' -f $w.Name, $nw, $ne)) }

  '{0,-40} windows={1}  IMAGE refs={2}  ok={3}' -f $w.Name, $nw, $refs.Count, ($bad.Count -eq 0 -and $wrong.Count -eq 0 -and $nw -eq $ne)
}

''
'=== CheckWndRefs summary ==='
if ($fails.Count -eq 0) { 'RESULT: PASS - every shipped .wnd is name-consistent and image-resolvable'; exit 0 }
$fails | ForEach-Object { '  ' + $_ }
'RESULT: FAIL'
exit 1

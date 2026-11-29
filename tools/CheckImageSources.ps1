# CheckImageSources.ps1 - one definition per MappedImage name, and one writer per INI.
#
# WHY THIS EXISTS:
#   Three different generators each emitted MappedImage blocks for the same 29 science names
#   (ukr_sci_*, ukr_upg_*, ukr_act_*, ukr_unit_*), into two files. IniSanity caught the
#   duplicates only after they shipped; the engine would have resolved them by directory load
#   order, so the icon a player saw depended on file sorting. This gate makes the ownership
#   explicit and fails LOUDLY if a second source reappears.
#
# Checks
#   1. no MappedImage name is defined more than once anywhere under mod\uk\Data\INI\MappedImages
#   2. every MappedImage `Texture =` file exists under mod\uk\Art\Textures
#   3. every MappedImage rect is inside its declared TextureWidth x TextureHeight
#   4. the science names come from exactly ONE texture sheet
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckImageSources.ps1
param(
  [string]$ImageDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages',
  [string]$TexDir   = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'
)
$ErrorActionPreference = 'Stop'

$owners = @{}        # name -> list of "file:line"
$blocks = @{}        # name -> block fields
$fileCount = 0

foreach ($f in (Get-ChildItem $ImageDir -Recurse -Filter *.INI -File)) {
  $fileCount++
  $cur = $null; $lineNo = 0
  foreach ($line in [System.IO.File]::ReadLines($f.FullName)) {
    $lineNo++
    $t = $line -replace '\s*;.*$', ''
    if ($t -match '^\s*MappedImage\s+([A-Za-z0-9_]+)\s*$') {
      $cur = $Matches[1]
      if (-not $owners.ContainsKey($cur)) { $owners[$cur] = @() }
      $owners[$cur] += ("{0}:{1}" -f $f.Name, $lineNo)
      $blocks[$cur] = @{}
      continue
    }
    if ($t -match '^\s*End\s*$') { $cur = $null; continue }
    if ($null -eq $cur) { continue }
    if ($t -match '^\s*Texture\s*=\s*(\S+)')       { $blocks[$cur]['Tex'] = $Matches[1] }
    if ($t -match '^\s*TextureWidth\s*=\s*(\d+)')  { $blocks[$cur]['TW']  = [int]$Matches[1] }
    if ($t -match '^\s*TextureHeight\s*=\s*(\d+)') { $blocks[$cur]['TH']  = [int]$Matches[1] }
    if ($t -match '^\s*Coords\s*=\s*Left:(\d+)\s+Top:(\d+)\s+Right:(\d+)\s+Bottom:(\d+)') {
      $blocks[$cur]['L'] = [int]$Matches[1]; $blocks[$cur]['T'] = [int]$Matches[2]
      $blocks[$cur]['R'] = [int]$Matches[3]; $blocks[$cur]['B'] = [int]$Matches[4]
    }
  }
}

$fails = New-Object System.Collections.Generic.List[string]

# 1. duplicates
foreach ($nm in $owners.Keys) {
  if ($owners[$nm].Count -gt 1) {
    $fails.Add(("DUPLICATE NAME  {0}  defined {1}x: {2}" -f $nm, $owners[$nm].Count, ($owners[$nm] -join ', ')))
  }
}

# 2/3. texture existence and bounds
foreach ($nm in $blocks.Keys) {
  $b = $blocks[$nm]
  if (-not $b.ContainsKey('Tex')) { $fails.Add(("NO TEXTURE      {0}" -f $nm)); continue }
  if (-not (Test-Path (Join-Path $TexDir $b['Tex']))) {
    $fails.Add(("MISSING FILE    {0} -> {1}" -f $nm, $b['Tex']))
    continue
  }
  if ($b.ContainsKey('TW') -and $b.ContainsKey('R')) {
    if ($b['R'] -gt $b['TW'] -or $b['B'] -gt $b['TH'] -or $b['L'] -lt 0 -or $b['T'] -lt 0) {
      $fails.Add(("RECT OUT OF BOUNDS {0} {1},{2}-{3},{4} in {5}x{6}" -f $nm, $b['L'], $b['T'], $b['R'], $b['B'], $b['TW'], $b['TH']))
    }
    if ($b['R'] -le $b['L'] -or $b['B'] -le $b['T']) { $fails.Add(("EMPTY RECT      {0}" -f $nm)) }
  }
}

# 4. the science names must come from one sheet
$sciNames = @($blocks.Keys | Where-Object { $_ -match '^ukr_(sci|upg|act|unit)_' })
$sciTex = @($sciNames | ForEach-Object { $blocks[$_]['Tex'] } | Sort-Object -Unique)
if ($sciTex.Count -gt 1) {
  $fails.Add(("SCIENCE SPLIT   {0} science names across {1} sheets: {2}" -f $sciNames.Count, $sciTex.Count, ($sciTex -join ', ')))
}

''
'=== CheckImageSources summary ==='
"INI files scanned      : $fileCount"
"MappedImage names      : $($owners.Count)"
"science names          : $($sciNames.Count) from $(if ($sciTex.Count -eq 1) { $sciTex[0] } else { 'MULTIPLE SHEETS' })"
"failures               : $($fails.Count)"
$fails | Sort-Object -Unique | Select-Object -First 40 | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }

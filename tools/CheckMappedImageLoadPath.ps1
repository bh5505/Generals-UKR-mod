# CheckMappedImageLoadPath.ps1 - MappedImages must live where the engine actually looks.
#
# WHY THIS EXISTS (the blank-icon bug, 2026-11-27)
#   `GameClient.cpp:269` calls `TheMappedImageCollection->load( 512 )`. That function
#   (`Image.cpp:245-274`) reads EXACTLY two directories:
#       Data\INI\MappedImages\TextureSize_512     (selected by the texture-size argument)
#       Data\INI\MappedImages\HandCreated         (the game's own folder for hand-made images)
#   It does NOT read files sitting directly in `MappedImages\`. Retail obeys this: its tree has only
#   `TextureSize_512\` and `HandCreated\`.
#
#   We put 94 image definitions directly in `MappedImages\UkraineMappedImages.INI`, so they were never
#   parsed. Every build button then had a `ButtonImage` naming a MappedImage that did not exist: the
#   engine still creates the button and still hit-tests it, but it has no texture, so it draws BLANK.
#   That is exactly the reported symptom - "the icons were blank (didn't show up, but I was able to
#   click on the boxes still)" - and every gate passed, because the name was only ever checked against
#   our own file list, never against the load path.
param(
  [string]$MapRoot = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages',
  [string]$GameClientCpp = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc\GeneralsMD\Code\GameEngine\Source\GameClient\GameClient.cpp'
)
$ErrorActionPreference = 'Stop'
$fails = New-Object System.Collections.Generic.List[string]

# ---------- what texture size does the engine ask for? ----------
$size = 512
if (Test-Path $GameClientCpp) {
  $m = Select-String -Path $GameClientCpp -Pattern 'TheMappedImageCollection->load\(\s*(\d+)\s*\)' | Select-Object -First 1
  if ($m) { $size = [int]$m.Matches[0].Groups[1].Value }
}
"engine loads TextureSize_$size and HandCreated (Image.cpp:265-271)"

$loadable = @("TextureSize_$size", 'HandCreated')

# ---------- 1. nothing may sit loose in MappedImages\ ----------
$loose = @(Get-ChildItem $MapRoot -File -Filter '*.ini' -ErrorAction SilentlyContinue) +
         @(Get-ChildItem $MapRoot -File -Filter '*.INI' -ErrorAction SilentlyContinue)
if ($loose.Count -gt 0) {
  foreach ($f in $loose) {
    $n = (Select-String -Path $f.FullName -Pattern '^\s*MappedImage\s+').Count
    $fails.Add(('{0} is directly in MappedImages\ ({1} definitions) - the engine NEVER reads this path' -f $f.Name, $n))
  }
}

# ---------- 2. every MappedImage definition must be under a loadable directory ----------
$total = 0
foreach ($dir in (Get-ChildItem $MapRoot -Directory -ErrorAction SilentlyContinue)) {
  if ($loadable -notcontains $dir.Name) {
    $n = 0
    foreach ($f in (Get-ChildItem $dir.FullName -File -ErrorAction SilentlyContinue)) {
      $n += (Select-String -Path $f.FullName -Pattern '^\s*MappedImage\s+' -ErrorAction SilentlyContinue).Count
    }
    if ($n -gt 0) {
      $fails.Add(('directory "{0}" holds {1} definitions but is NOT loaded by Image.cpp' -f $dir.Name, $n))
    }
  } else {
    foreach ($f in (Get-ChildItem $dir.FullName -File -ErrorAction SilentlyContinue)) {
      $total += (Select-String -Path $f.FullName -Pattern '^\s*MappedImage\s+' -ErrorAction SilentlyContinue).Count
    }
  }
}
"sections reachable by the engine: $total MappedImage definitions"

# ---------- 3. every ButtonImage our command buttons use must be defined in a reachable file ----------
$defined = @{}
foreach ($dir in $loadable) {
  $p = Join-Path $MapRoot $dir
  if (-not (Test-Path $p)) { continue }
  foreach ($f in (Get-ChildItem $p -File -ErrorAction SilentlyContinue)) {
    foreach ($m in (Select-String -Path $f.FullName -Pattern '^\s*MappedImage\s+(\S+)' -ErrorAction SilentlyContinue)) {
      $defined[$m.Matches[0].Groups[1].Value] = $true
    }
  }
}
# base-game images are legitimate; collect the retail names so we only fail on OURS
$baseDefined = @{}
$retailMap = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\MappedImages'
if (Test-Path $retailMap) {
  foreach ($f in (Get-ChildItem $retailMap -Recurse -File -Filter '*.ini' -ErrorAction SilentlyContinue)) {
    foreach ($m in (Select-String -Path $f.FullName -Pattern '^\s*MappedImage\s+(\S+)' -ErrorAction SilentlyContinue)) {
      $baseDefined[$m.Matches[0].Groups[1].Value] = $true
    }
  }
}
$btnDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton'
$unresolved = @{}
foreach ($f in (Get-ChildItem $btnDir -Filter '*.ini' -ErrorAction SilentlyContinue)) {
  foreach ($m in (Select-String -Path $f.FullName -Pattern '^\s*ButtonImage\s*=\s*(\S+)' -ErrorAction SilentlyContinue)) {
    $v = $m.Matches[0].Groups[1].Value
    if ($v -match ';') { continue }
    if ($defined.ContainsKey($v) -or $baseDefined.ContainsKey($v)) { continue }
    $unresolved[$v] = $true
  }
}
if ($unresolved.Count -gt 0) {
  $fails.Add(('BUTTON IMAGE UNRESOLVED -> these draw as BLANK boxes: {0}' -f (($unresolved.Keys | Sort-Object) -join ', ')))
}

''
'=== CheckMappedImageLoadPath summary ==='
"FAILURES: $($fails.Count)"
$fails | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS - every image name resolves in a directory the engine loads'; exit 0 }
else { 'RESULT: FAIL'; exit 1 }

# UiIndexCameos.ps1 - write mod\work\ui\cameo-build.csv by reading the shipped INI.
# Deriving the index from the INI (rather than from build-time memory) means it can never
# disagree with what actually shipped.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$ini = Join-Path $w 'mod\uk\Data\INI\MappedImages\UkraineMappedImages.INI'
$t = [System.IO.File]::ReadAllText($ini)

$rows = @()
foreach ($m in [regex]::Matches($t, 'MappedImage\s+(Ukr[A-Za-z0-9_]+)\s*\r?\n(.*?)\r?\nEnd', 'Singleline')) {
  $name = $m.Groups[1].Value
  $body = $m.Groups[2].Value
  if ($body -notmatch 'Texture\s*=\s*ukr_ui_cameos\.tga') { continue }
  if ($body -match 'Coords\s*=\s*Left:(\d+)\s+Top:(\d+)\s+Right:(\d+)\s+Bottom:(\d+)') {
    $l = [int]$Matches[1]; $tp = [int]$Matches[2]; $r = [int]$Matches[3]; $b = [int]$Matches[4]
    $rows += "$name,$l,$tp,$($r-$l),$($b-$tp)"
  }
}
if ($rows.Count -eq 0) { throw "no cameo MappedImage blocks found in $ini" }
$out = @('mappedimage,left,top,w,h') + $rows
[System.IO.File]::WriteAllLines((Join-Path $w 'mod\work\ui\cameo-build.csv'), $out, (New-Object System.Text.UTF8Encoding($false)))
"wrote cameo-build.csv ($($rows.Count) cameos)"

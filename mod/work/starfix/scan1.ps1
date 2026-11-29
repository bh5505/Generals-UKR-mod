$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. "$w\tools\DdsOps.ps1"

function Hdr($p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $o = [string]::Format("{0} | type={1} bpp={2} desc=0x{3:X2} originTop={4} w={5} h={6} bytes={7}",
    (Split-Path $p -Leaf), $b[2], $b[16], $b[17], [bool]($b[17] -band 0x20), $w, $h, $b.Length)
  return $o
}

$files = @(
  "$w\mod\uk\Art\Textures\ukr_cb_logo.tga",
  "$w\mod\uk\Art\Textures\ukr_ui_factionpage.tga",
  "$w\mod\uk\Art\Textures\ukr_faction_emblem.tga"
)
foreach ($f in $files) { Hdr $f }

# also: list every TGA in ship tree with its desc/origin, to find the odd ones out
Write-Output "`n--- descriptor census of ship textures ---"
Get-ChildItem "$w\mod\uk\Art\Textures\*.tga" | ForEach-Object {
  $b = [System.IO.File]::ReadAllBytes($_.FullName)
  [string]::Format("{0}`t{1}x{2}`tbpp{3}`tdesc0x{4:X2}", $_.Name, ([int]$b[12] -bor ([int]$b[13] -shl 8)), ([int]$b[14] -bor ([int]$b[15] -shl 8)), $b[16], $b[17])
} | Group-Object { ($_ -split "`t")[3] } | ForEach-Object { "$($_.Name) : $($_.Count) files" }

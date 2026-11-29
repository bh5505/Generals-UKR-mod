# AD7-orient.ps1 -- does our atlas orientation bit match the retail sheets it replaces?
# If retail shell/UI sheets are 0x08 and ours are 0x20, the flip question is live for real art,
# not just for our tooling.
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
'=== RETAIL UI SHEETS (base game, extracted) ==='
$dirs = @(
    (Join-Path $Root 'mod\work\ui\base'),
    (Join-Path $Root 'mod\work\ui\src\gen\Art\Textures')
)
foreach ($d in $dirs) {
    if (-not (Test-Path $d)) { continue }
    "--- $d"
    Get-ChildItem $d -Filter '*.tga' -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -First 30 | ForEach-Object {
        $b = [System.IO.File]::ReadAllBytes($_.FullName)
        $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
        '{0,-40} {1,11} bpp{2,3} desc 0x{3:X2}' -f $_.Name, "${w}x${h}", $b[16], $b[17]
    }
}
''
'=== RETAIL CAMEO SHEETS (the ones our ukr_ui_cameos replaces) ==='
$g = Get-ChildItem $Root -Recurse -Filter '*.tga' -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notlike '*\mod\uk\*' -and $_.Name -match '^(SU|SN|SS|SC).*UserInterface' }
$g | Select-Object -First 12 | ForEach-Object {
    $b = [System.IO.File]::ReadAllBytes($_.FullName)
    $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
    '{0,-44} {1,11} bpp{2,3} desc 0x{3:X2}' -f $_.Name, "${w}x${h}", $b[16], $b[17]
}

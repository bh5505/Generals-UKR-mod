# ART-ListReferencedTex.ps1 - every texture the INI tree actually references, deduplicated.
param(
  [string]$IniDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'
)
$ErrorActionPreference = 'Stop'
$refs = @{}
Get-ChildItem $IniDir -Recurse -Filter *.ini -File | ForEach-Object {
  $f = $_
  Select-String -Path $f.FullName -Pattern '^\s*Texture\s*=\s*(\S+)' | ForEach-Object {
    $t = $_.Matches[0].Groups[1].Value.Trim()
    if ($t) { if (-not $refs.ContainsKey($t)) { $refs[$t] = @() }; $refs[$t] += ($f.Name) }
  }
}
Write-Output ("distinct texture names referenced by MappedImage blocks: {0}" -f $refs.Count)
$present = @(); $missing = @()
foreach ($k in ($refs.Keys | Sort-Object)) {
  $p = Join-Path $TexDir $k
  if (Test-Path $p) { $present += $k } else { $missing += $k }
}
Write-Output ("  present in mod\uk\Art\Textures : {0}" -f $present.Count)
Write-Output ("  NOT present (resolve to retail) : {0}" -f $missing.Count)
if ($missing.Count -gt 0) { Write-Output '  --- missing ---'; $missing | ForEach-Object { "    $_" } }
Write-Output ''
Write-Output 'referenced-and-present:'
$present | ForEach-Object { "  $_" }

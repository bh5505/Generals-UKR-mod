# Diagnose-CameoCellContent.ps1
# Measured, not inferred: for every 60x48 cameo cell on ukr_ui_cameos.tga, report the pixel
# content and a hash, so identical cells are identified from the SHEET ITSELF.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'

$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs=@(); $cur=$null
for ($i=0;$i -lt $lines.Count;$i++){
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)'){$cur=@{Name=$matches[1];Tex='';L=0;T=0;R=0;B=0};continue}
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){$cur.Tex=$matches[1]}
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){$cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4]}
    if($lines[$i] -match '^\s*End\s*$'){$imgs+=$cur;$cur=$null}}}

$b = [System.IO.File]::ReadAllBytes((Join-Path $texDir 'ukr_ui_cameos.tga'))
$w=[int]$b[12]+([int]$b[13]-shl 8); $h=[int]$b[14]+([int]$b[15]-shl 8)
$div=[int]($b[16]/8); $top=[bool]($b[17] -band 0x20); $off=18
if ($b[1] -ne 0) { $off += $b[0]*4 }
'sheet {0}x{1} bpp={2} div={3}' -f $w,$h,$b[16],$div
''

$rows = @()
foreach ($im in ($imgs | Where-Object { $_.Tex -eq 'ukr_ui_cameos.tga' })) {
  $cw=$im.R-$im.L; $ch=$im.B-$im.T
  if ($cw -ne 60 -or $ch -ne 48) { continue }
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $hash = New-Object System.Text.StringBuilder
  for ($y=0; $y -lt $ch; $y++) {
    $sy = if ($top) { $im.T+$y } else { $h-1-($im.T+$y) }
    for ($x=0; $x -lt $cw; $x++) {
      $o = $off + (($sy*$w)+($im.L+$x))*$div
      if ($o+2 -ge $b.Length) { continue }
      $k = ($b[$o+2] -shl 16)-bor($b[$o+1] -shl 8)-bor$b[$o]
      [void]$set.Add($k)
      [void]$hash.Append($k.ToString('X6'))
    }
  }
  $md5 = [System.BitConverter]::ToString(
    [System.Security.Cryptography.MD5]::Create().ComputeHash(
      [System.Text.Encoding]::ASCII.GetBytes($hash.ToString()))).Replace('-','')
  $rows += [pscustomobject]@{ Name=$im.Name; L=$im.L; T=$im.T; Colours=$set.Count; Hash=$md5 }
}

$rows | Sort-Object Colours, Name | ForEach-Object { '   {0,-26} {1,3} colours  @{2},{3}  {4}' -f $_.Name, $_.Colours, $_.L, $_.T, $_.Hash.Substring(0,10) }
''
'=== duplicate groups (same hash = identical pixels) ==='
$rows | Group-Object Hash | Where-Object { $_.Count -gt 1 } | Sort-Object Count -Descending | ForEach-Object {
  '   {0}x identical: {1}' -f $_.Count, (($_.Group | ForEach-Object { $_.Name }) -join ' = ')
}
''
'   cells: ' + $rows.Count + '   unique pixels: ' + (@($rows | Group-Object Hash).Count)
'   cells with <40 colours: ' + (@($rows | Where-Object { $_.Colours -lt 40 }).Count)
$rows | Export-Csv (Join-Path $root 'mod\work\art\cameo-cell-content.csv') -NoTypeInformation

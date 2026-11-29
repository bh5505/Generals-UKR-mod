# Diagnose-SameyCameos.ps1
# The user's complaint was that build icons look "pale, samey, grass-tile". B07-Verify quantifies it:
#   - our rendered cameos: mean edge contrast 123 vs retail 280
#   - 30 of 1081 pairs correlate >= 0.9
#   - TWO pairs correlate exactly 1.0 (pixel-identical)
# This proves/disproves the identical-pair claim directly by comparing cell bytes, and lists the
# worst offenders so a re-render can be targeted at them.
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

# only 60x48 cameo cells on the cameo sheet
$cells = @($imgs | Where-Object { $_.Tex -eq 'ukr_ui_cameos.tga' -and ($_.R-$_.L) -eq 60 -and ($_.B-$_.T) -eq 48 })
'cameo cells on ukr_ui_cameos.tga: ' + $cells.Count

$b = [System.IO.File]::ReadAllBytes((Join-Path $texDir 'ukr_ui_cameos.tga'))
$w = [int]$b[12]+([int]$b[13]-shl 8); $h = [int]$b[14]+([int]$b[15]-shl 8)
$div = [int]($b[16]/8); $top = [bool]($b[17] -band 0x20); $off = 18
if ($b[1] -ne 0) { $off += $b[0]*4 }
'   sheet {0}x{1} bpp={2} div={3} topOrigin={4}' -f $w,$h,$b[16],$div,$top

function Get-CellBytes($im) {
  $cw = $im.R-$im.L; $ch = $im.B-$im.T
  $out = New-Object 'System.Collections.Generic.List[int]'
  for ($y=0; $y -lt $ch; $y++) {
    $sy = if ($top) { $im.T+$y } else { $h-1-($im.T+$y) }
    for ($x=0; $x -lt $cw; $x++) {
      $o = $off + (($sy*$w) + ($im.L+$x))*$div
      if ($o+2 -ge $b.Length) { continue }
      $out.Add(($b[$o+2] -shl 16) -bor ($b[$o+1] -shl 8) -bor $b[$o])
    }
  }
  return ,$out.ToArray()
}

$sig = @{}
foreach ($c in $cells) { $sig[$c.Name] = (Get-CellBytes $c) }

''
'=== pairs that are PIXEL-IDENTICAL ==='
$ident = @()
$names = @($sig.Keys | Sort-Object)
for ($i=0; $i -lt $names.Count; $i++) {
  for ($j=$i+1; $j -lt $names.Count; $j++) {
    $a = $sig[$names[$i]]; $b2 = $sig[$names[$j]]
    if ($a.Length -ne $b2.Length) { continue }
    $same = $true
    for ($k=0; $k -lt $a.Length; $k++) { if ($a[$k] -ne $b2[$k]) { $same=$false; break } }
    if ($same) { $ident += ,@($names[$i], $names[$j]) }
  }
}
if ($ident.Count -eq 0) { '   none (the 1.0 correlation is not an exact copy)' }
else { $ident | ForEach-Object { '   *** IDENTICAL: {0}  ==  {1}' -f $_[0], $_[1] } }
'   identical pairs: ' + $ident.Count

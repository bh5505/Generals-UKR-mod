# FlagWashAudit.ps1 - find shipped ukr_*.tga textures that are dominated by the flag blue/yellow
# vertical gradient, i.e. "the building painted as a flag".
#
# WHY: the original livery pass used a vertical blue->yellow gradient keyed on luminance. On large flat
# surfaces this produces a literal flag, not a Ukrainian military look. The Barracks agent found it on
# ukr_utcloth.tga (top 62% rgb(0,85,178), bottom rgb(239,205,0)) which texture the six tarp quads -
# i.e. blue/yellow tarps on a hut. DESIGN-LAW says colour alone is not identity; this is the failure.
#
# A texture is FLAG-WASHED if, sampling by row-band:
#   * the top third is predominantly blue  (b > r+40 and b > g+30), AND
#   * the bottom third is predominantly yellow/olive-yellow (r>170 and g>140 and b<100)
param(
  [string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$Report = 'C:\Users\libby\Default Project\mod\work\flagwash-audit.txt'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$flag = New-Object System.Collections.Generic.List[string]
$rows = New-Object System.Collections.Generic.List[string]
$n = 0
foreach ($f in (Get-ChildItem $Dir -Filter 'ukr_*.tga' | Sort-Object Name)) {
  $n++
  $r = ReadTga $f.FullName
  $w = $r.W; $h = $r.H; $px = $r.Px
  function Band([int]$y0, [int]$y1) {
    $rs = 0; $gs = 0; $bs = 0; $c = 0
    for ($y = $y0; $y -lt $y1; $y++) {
      for ($x = 0; $x -lt $w; $x++) {
        $p = $px[$y * $w + $x]
        $rs += ($p -shr 16) -band 0xFF
        $gs += ($p -shr 8) -band 0xFF
        $bs += $p -band 0xFF
        $c++
      }
    }
    if ($c -eq 0) { $c = 1 }
    return @([int]($rs / $c), [int]($gs / $c), [int]($bs / $c))
  }
  $t = Band 0 ([int]($h / 3))
  $b = Band ([int]($h * 2 / 3)) $h
  $topBlue = ($t[2] -gt ($t[0] + 40)) -and ($t[2] -gt ($t[1] + 30))
  $botYellow = ($b[0] -gt 170) -and ($b[1] -gt 140) -and ($b[2] -lt 100)
  if ($topBlue -and $botYellow) {
    $flag.Add($f.Name)
    $rows.Add(('{0,-30} top rgb({1,3},{2,3},{3,3})  bottom rgb({4,3},{5,3},{6,3})' -f $f.Name, $t[0], $t[1], $t[2], $b[0], $b[1], $b[2]))
  }
}
$rows | ForEach-Object { $_ }
''
"textures scanned      : $n"
"FLAG-WASHED textures  : $($flag.Count)"
if ($flag.Count -gt 0) {
  ''
  'These are literal flag gradients. On any large flat surface they read as the flag, not as'
  'Ukrainian military equipment. Re-livery pass required (see WORKPLAN Wave 2).'
}
[System.IO.File]::WriteAllLines($Report, (@("scanned: $n", "flag-washed: $($flag.Count)") + $rows), (New-Object System.Text.UTF8Encoding($false)))

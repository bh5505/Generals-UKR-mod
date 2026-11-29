# AD7-diag.ps1 - why did the installed cells come out as horizontal streaks?
# Dumps the same cell via three independent paths and compares.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$sheetPath = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga'

$b=[System.IO.File]::ReadAllBytes($sheetPath)
"file {0:N0} B" -f $b.Length
$w=[int]$b[12] -bor ([int]$b[13] -shl 8)
$h=[int]$b[14] -bor ([int]$b[15] -shl 8)
$bpp=[int]$b[16]; $desc=[int]$b[17]
"w=$w h=$h bpp=$bpp desc=0x{0:X2}  topbit(0x20)={1}  alphaBits={2}" -f $desc, ([bool]($desc -band 0x20)), ($desc -band 0x0F)
"expected pixel bytes = {0:N0}, actual = {1:N0}" -f (18+$w*$h*4), $b.Length
$off=18
if($b[0] -ne 0){ $off += [int]$b[0] }

# cell ukr_sci_fpv = 311,151 - 371,199
$L=311; $T=151; $R=371; $B2=199
''
'--- path A: assume BOTTOM-UP storage (sy = h-1-y), i.e. ignore the desc bit ---'
for($y=0;$y -lt 6;$y++){
  $line=''
  for($x=0;$x -lt 12;$x++){
    $sy = $h-1-($T+$y)
    $i = $off + (($sy*$w)+($L+$x))*4
    $line += ('{0,4}' -f [int]$b[$i+2])
  }
  '  y{0,2}:{1}' -f $y,$line
}
''
'--- path B: assume TOP-DOWN storage (sy = y), i.e. honour the desc bit ---'
for($y=0;$y -lt 6;$y++){
  $line=''
  for($x=0;$x -lt 12;$x++){
    $sy = $T+$y
    $i = $off + (($sy*$w)+($L+$x))*4
    $line += ('{0,4}' -f [int]$b[$i+2])
  }
  '  y{0,2}:{1}' -f $y,$line
}
''
'--- is the whole sheet structured in 48-row or 60x48 cells? scan column 311 for change rows ---'
$prev=-1; $runs=0
for($y=0;$y -lt $h;$y++){
  $i=$off+(( $y*$w)+311)*4
  $v=[int]$b[$i+2]
  if($prev -ge 0 -and [Math]::Abs($v-$prev) -gt 25){ $runs++ }
  $prev=$v
}
"  abrupt changes down column 311: $runs"
''
'--- GDI+ independent read of the same rect (what the montage used) ---'
$bmp = New-Object System.Drawing.Bitmap($sheetPath)
"  GDI says {0}x{1}" -f $bmp.Width,$bmp.Height
for($y=0;$y -lt 6;$y++){
  $line=''
  for($x=0;$x -lt 12;$x++){
    $px=$bmp.GetPixel(($L+$x),($T+$y))
    $line += ('{0,4}' -f $px.R)
  }
  '  y{0,2}:{1}' -f $y,$line
}
$bmp.Dispose()
